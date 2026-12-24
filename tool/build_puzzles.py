#!/usr/bin/env python3
"""Builds assets/puzzles/puzzles.csv: a few thousand Lichess puzzles.

The Lichess puzzle database is CC0 (https://database.lichess.org/#puzzles).
Its rows come sorted by random puzzle id, so the first few hundred thousand
are a fair sample; this streams only those and stops downloading.

Kept: well-tested, popular puzzles, stratified by rating (600-2400, 100-point
bands) so every level gets the same choice, with themes cut to the ones the
app offers.

Output columns: id,fen,moves,rating,themes. As on Lichess, fen is the
position before the opponent's move; moves[0] is that move and the solver
plays moves[1], moves[3], ...

Needs curl and zstd on PATH. Usage: python3 tool/build_puzzles.py
"""

import csv
import io
import os
import random
import subprocess
import sys
from collections import defaultdict

URL = "https://database.lichess.org/lichess_db_puzzle.csv.zst"
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "puzzles", "puzzles.csv")

LOW, HIGH, BAND = 600, 2400, 100
PER_BAND = 260
SCAN = 900_000

THEMES = {
    "mateIn1", "mateIn2", "mateIn3", "backRankMate", "smotheredMate",
    "fork", "pin", "skewer", "discoveredAttack", "doubleCheck",
    "hangingPiece", "trappedPiece", "sacrifice", "deflection", "attraction",
    "clearance", "interference", "xRayAttack", "zugzwang", "quietMove",
    "promotion", "advancedPawn", "defensiveMove", "capturingDefender",
    "endgame", "middlegame", "opening",
    "rookEndgame", "pawnEndgame", "queenEndgame", "bishopEndgame",
    "knightEndgame", "short", "long", "oneMove",
}


def main() -> None:
    curl = subprocess.Popen(["curl", "-sL", URL], stdout=subprocess.PIPE)
    zstd = subprocess.Popen(
        ["zstd", "-dc"], stdin=curl.stdout, stdout=subprocess.PIPE
    )
    curl.stdout.close()
    bands: dict[int, list[list[str]]] = defaultdict(list)
    scanned = 0
    try:
        rows = csv.reader(io.TextIOWrapper(zstd.stdout, encoding="utf-8"))
        next(rows)
        for r in rows:
            scanned += 1
            if scanned > SCAN:
                break
            pid, fen, moves, rating, rd, pop, plays, themes = r[:8]
            rating, rd, pop, plays = int(rating), int(rd), int(pop), int(plays)
            if not LOW <= rating < HIGH or rd > 90 or pop < 85 or plays < 300:
                continue
            n = len(moves.split())
            if n < 2 or n > 8:
                continue
            band = (rating - LOW) // BAND
            if len(bands[band]) >= PER_BAND * 3:
                continue
            kept = " ".join(t for t in themes.split() if t in THEMES)
            bands[band].append([pid, fen, moves, str(rating), kept])
    finally:
        zstd.kill()
        curl.kill()

    rng = random.Random(2026)
    out = []
    for band in sorted(bands):
        pool = bands[band]
        rng.shuffle(pool)
        out.extend(pool[:PER_BAND])
    out.sort(key=lambda r: int(r[3]))

    os.makedirs(os.path.dirname(OUT), exist_ok=True)
    with open(OUT, "w", newline="") as f:
        w = csv.writer(f, lineterminator="\n")
        w.writerow(["id", "fen", "moves", "rating", "themes"])
        w.writerows(out)
    size = os.path.getsize(OUT)
    print(f"scanned {scanned} rows, kept {len(out)} puzzles, {size / 1e6:.2f} MB")
    for band in sorted(bands):
        lo = LOW + band * BAND
        print(f"  {lo}-{lo + BAND - 1}: {min(len(bands[band]), PER_BAND)}")


if __name__ == "__main__":
    sys.exit(main())
