#!/usr/bin/env python3
"""Build assets/openings/book_tree.json: every sound, commonly played
opening move, by position.

Usage: python3 tool/build_book_tree.py [--stockfish PATH] [--max-nodes N]

Moves come from the Lichess masters opening explorer (public). A move is
kept when masters play it often enough (at least MIN_GAMES games and
RARE_SHARE of the position's games, plus either MIN_SHARE or POPULAR_GAMES) and Stockfish
doesn't call it a mistake (at most MAX_LOSS centipawns worse than the best
move). A line stops growing once both sides have castled, past MAX_PLY, or
when it gets rare (fewer than EXPAND_GAMES games).

Traps come from tool/openings/traps.txt (curated), each checked by
Stockfish: the trap move must lose at least TRAP_LOSS, and the punishing
reply must be the engine's best.

Positions are keyed by the first three FEN fields (placement, side to
move, castling) so transpositions share their moves. Explorer replies are
cached in build/explorer_cache (resumable, never committed).
"""

from __future__ import annotations

import argparse
import json
import re
import subprocess
import time
from collections import deque
from pathlib import Path

import chess
import chess.engine

ROOT = Path(__file__).resolve().parents[1]
CACHE = ROOT / 'build' / 'explorer_cache'
OUT = ROOT / 'assets' / 'openings' / 'book_tree.json'
TRAPS = ROOT / 'tool' / 'openings' / 'traps.txt'
API = 'https://explorer.lichess.ovh/masters'

MIN_GAMES = 20
MIN_SHARE = 0.02
POPULAR_GAMES = 500
RARE_SHARE = 0.003
EXPAND_GAMES = 250
MAX_PLY = 24
MAX_LOSS = 150
TRAP_LOSS = 150


def key_of(board: chess.Board) -> str:
    return ' '.join(board.fen().split()[:3])


def fetch(board: chess.Board, play: list[str]) -> dict:
    CACHE.mkdir(parents=True, exist_ok=True)
    name = (','.join(play) or 'start').replace('/', '_')
    path = CACHE / f'{name}.json'
    if path.exists():
        return json.loads(path.read_text())
    url = f'{API}?moves=20&topGames=0&play={",".join(play)}'
    for attempt in range(6):
        r = subprocess.run(
            ['curl', '-s', '-m', '30', '-w', '\n%{http_code}', url],
            capture_output=True,
            text=True,
        )
        body, _, code = r.stdout.rpartition('\n')
        if code == '200':
            path.write_text(body)
            time.sleep(0.4)
            return json.loads(body)
        if code == '429':
            print('  rate limited, waiting 60s', flush=True)
            time.sleep(60)
            continue
        print(f'  explorer {code or r.returncode}, retrying', flush=True)
        time.sleep(5 * (attempt + 1))
    raise RuntimeError(f'explorer failed for {play}')


def both_castled(board: chess.Board) -> bool:
    return not board.has_castling_rights(chess.WHITE) and not board.has_castling_rights(
        chess.BLACK
    ) and all(
        board.king(c) not in (chess.E1, chess.E8) for c in (chess.WHITE, chess.BLACK)
    )


def score(engine, board: chess.Board, depth: int) -> int:
    info = engine.analyse(board, chess.engine.Limit(depth=depth))
    return info['score'].pov(board.turn).score(mate_score=10000)


def load_traps() -> list[dict]:
    """traps.txt blocks: name / for / moves (SAN, trap move marked with ?,
    punish move with !) / rationale."""
    traps = []
    block: dict = {}
    for raw in TRAPS.read_text().splitlines():
        line = raw.strip()
        if not line or line.startswith('#'):
            if block:
                traps.append(block)
                block = {}
            continue
        k, _, v = line.partition(':')
        block[k.strip()] = v.strip()
    if block:
        traps.append(block)
    return traps


def curated_trap(engine, t: dict) -> dict | None:
    board = chess.Board()
    trap = punish = None
    for token in t['moves'].split():
        token = re.sub(r'^\d+\.+', '', token).rstrip('#+')
        if not token:
            continue
        mark = token[-1] if token[-1] in '?!' else ''
        san = token.rstrip('?!')
        move = board.parse_san(san)
        if mark == '?':
            before = score(engine, board, 18)
            board.push(move)
            after = -score(engine, board, 18)
            board.pop()
            if before - after < TRAP_LOSS:
                print(f'  SKIP {t["name"]}: {san} only loses {before - after}cp')
                return None
            trap = [key_of(board), move.uci(), san]
            victim = 'white' if board.turn == chess.WHITE else 'black'
        if mark == '!':
            best = engine.play(board, chess.engine.Limit(depth=18)).move
            if best != move:
                b2 = board.copy()
                b2.push(move)
                mine = -score(engine, b2, 18)
                b2 = board.copy()
                b2.push(best)
                theirs = -score(engine, b2, 18)
                if theirs - mine > 100:
                    print(f'  SKIP {t["name"]}: {board.san(best)} punishes harder than {san}')
                    return None
            punish = [key_of(board), move.uci(), san]
        board.push(move)
    if not trap or not punish:
        print(f'  SKIP {t["name"]}: needs one ? and one !')
        return None
    return {
        'name': t['name'],
        'victim': victim,
        'rationale': t['rationale'],
        'trap': trap,
        'punish': punish,
    }


def curated_traps(engine) -> list[dict]:
    out = []
    for t in load_traps():
        try:
            hit = curated_trap(engine, t)
        except ValueError as e:
            print(f'  SKIP {t.get("name")}: {e}')
            continue
        if hit:
            out.append(hit)
    print(f'{len(out)} curated traps verified', flush=True)
    return out


VALUES = {chess.PAWN: 1, chess.KNIGHT: 3, chess.BISHOP: 3, chess.ROOK: 5, chess.QUEEN: 9}
NAMES = {chess.PAWN: 'pawn', chess.KNIGHT: 'knight', chess.BISHOP: 'bishop', chess.ROOK: 'rook', chess.QUEEN: 'queen'}
MINED_LOSS = 250


def line_names() -> dict[str, str]:
    """Position key -> name of the deepest named line through it."""
    names: dict[str, tuple[int, str]] = {}
    for line in json.loads((ROOT / 'assets/openings/eco.json').read_text()):
        board = chess.Board()
        for u in line['uci']:
            board.push_uci(u)
        k = key_of(board)
        depth = len(line['uci'])
        if k not in names or names[k][0] < depth:
            names[k] = (depth, line['name'])
    return {k: v[1] for k, v in names.items()}


def mined_traps(engine, book: dict, skip: set[str]) -> list[dict]:
    """Captures in book positions that look free but lose to one reply."""
    names = line_names()
    out = []
    for k, moves in book.items():
        if k in skip:
            continue
        board = chess.Board(f'{k} - 0 1')
        named = names.get(k)
        if not named:
            continue
        known = {m[0] for m in moves}
        bait = []
        for move in board.legal_moves:
            if move.uci() in known or not board.is_capture(move):
                continue
            victim = board.piece_type_at(move.to_square)
            if victim is None:
                continue
            attacker = board.piece_type_at(move.from_square)
            free = not board.is_attacked_by(not board.turn, move.to_square)
            if not free and VALUES[victim] <= VALUES[attacker]:
                continue
            bait.append((move, victim))
        if not bait:
            continue
        info = engine.analyse(board, chess.engine.Limit(depth=14))
        best = info['score'].pov(board.turn).score(mate_score=10000)
        for move, victim in bait:
            bait_san = board.san(move)
            board.push(move)
            reply = engine.analyse(board, chess.engine.Limit(depth=14))
            after = -reply['score'].pov(board.turn).score(mate_score=10000)
            punish = reply.get('pv', [None])[0]
            if best - after >= MINED_LOSS and punish is not None:
                piece = NAMES[victim]
                grabber = 'black' if board.turn == chess.WHITE else 'white'
                out.append({
                    'name': f'{named}: poisoned {piece}',
                    'victim': grabber,
                    'mined': True,
                    'rationale': f'The {piece} on {chess.square_name(move.to_square)} '
                    f'looks free, but {board.san(punish)} wins back more than it cost.',
                    'trap': [k, move.uci(), bait_san],
                    'punish': [key_of(board), punish.uci(), board.san(punish)],
                })
                board.pop()
                break
            board.pop()
    print(f'{len(out)} poisoned captures mined', flush=True)
    return out


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument('--stockfish', default='/opt/homebrew/bin/stockfish')
    ap.add_argument('--max-nodes', type=int, default=20000)
    ap.add_argument('--depth', type=int, default=12)
    ap.add_argument(
        '--traps-only',
        action='store_true',
        help='Keep the existing move tree; re-check tool/openings/traps.txt',
    )
    args = ap.parse_args()

    engine = chess.engine.SimpleEngine.popen_uci(args.stockfish)
    engine.configure({'Threads': 4, 'Hash': 256})

    book: dict[str, list] = {}
    if args.traps_only:
        book = json.loads(OUT.read_text())['moves']
    queue = deque([] if args.traps_only else [[]])
    seen: set[str] = set()
    nodes = 0
    dropped = 0
    while queue and nodes < args.max_nodes:
        play = queue.popleft()
        board = chess.Board()
        for u in play:
            board.push_uci(u)
        k = key_of(board)
        if k in seen:
            continue
        seen.add(k)
        nodes += 1
        data = fetch(board, play)
        total = data['white'] + data['draws'] + data['black']
        if total == 0:
            continue
        best = score(engine, board, args.depth)
        kept = []
        for m in data['moves']:
            games = m['white'] + m['draws'] + m['black']
            if games < MIN_GAMES:
                continue
            share = games / total
            if share < RARE_SHARE or (share < MIN_SHARE and games < POPULAR_GAMES):
                continue
            move = chess.Move.from_uci(m['uci'])
            if move not in board.legal_moves:
                continue
            board.push(move)
            after = -score(engine, board, args.depth - 2)
            expand = (
                games >= EXPAND_GAMES
                and len(play) + 1 < MAX_PLY
                and not both_castled(board)
            )
            board.pop()
            if best - after > MAX_LOSS:
                dropped += 1
                continue
            share = round(1000 * games / total)
            kept.append([m['uci'], m['san'], share])
            if expand:
                queue.append(play + [m['uci']])
        if kept:
            book[k] = kept
        if nodes % 100 == 0:
            print(f'{nodes} positions, {len(book)} in book, queue {len(queue)}, dropped {dropped}', flush=True)

    traps = curated_traps(engine)
    traps += mined_traps(engine, book, {t['trap'][0] for t in traps})
    engine.quit()

    OUT.write_text(json.dumps({'moves': book, 'traps': traps}, separators=(',', ':')))
    print(f'wrote {OUT.relative_to(ROOT)}: {len(book)} positions, {len(traps)} traps')


if __name__ == '__main__':
    main()
