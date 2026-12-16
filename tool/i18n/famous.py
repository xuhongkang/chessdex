"""Split assets/famous/dialogue.json into per-game work files and merge
translated ones back into assets/famous/dialogue.<code>.json.

  python3 tool/i18n/famous.py split          # writes build/i18n/famous/en/<game>.json
  python3 tool/i18n/famous.py merge <code>   # checks and writes the asset
"""
import json
import os
import re
import sys

SRC = 'assets/famous/dialogue.json'

# Squares written in capitals ("D4") read as piece moves; lowercase them.
SQUARE = re.compile(r'(?<![A-Za-z0-9])([A-H])([1-8])(?![0-9A-Za-z])')
WORK = 'build/i18n/famous'


def split():
    data = json.load(open(SRC, encoding='utf-8'))
    os.makedirs(f'{WORK}/en', exist_ok=True)
    for game, coaches in data.items():
        with open(f'{WORK}/en/{game}.json', 'w', encoding='utf-8') as f:
            json.dump({game: coaches}, f, ensure_ascii=False, indent=1)
    print(len(data), 'games')


def merge(code):
    data = json.load(open(SRC, encoding='utf-8'))
    out, missing, bad = {}, [], []
    for game, coaches in data.items():
        path = f'{WORK}/{code}/{game}.json'
        if not os.path.exists(path):
            missing.append(game)
            continue
        tr = json.load(open(path, encoding='utf-8')).get(game, {})
        out[game] = {}
        for coach, lines in coaches.items():
            got = tr.get(coach)
            if not isinstance(got, list) or len(got) != len(lines):
                bad.append(f'{game}/{coach}: line count')
                continue
            merged = []
            for en, t in zip(lines, got):
                if t[0] != en[0] or t[1] != en[1] or not str(t[2]).strip():
                    bad.append(f'{game}/{coach}: ply {en[0]}')
                    t = en
                if '…' in t[2] or '...' in t[2]:
                    bad.append(f'{game}/{coach}: ellipsis at ply {en[0]}')
                text = SQUARE.sub(lambda m: m[1].lower() + m[2], t[2])
                merged.append([en[0], en[1], text])
            out[game][coach] = merged
    if missing:
        print('missing', code, missing)
    for b in bad:
        print('bad', code, b)
    with open(f'assets/famous/dialogue.{code}.json', 'w', encoding='utf-8') as f:
        json.dump(out, f, ensure_ascii=False, separators=(',', ':'))
    print(code, len(out), 'games merged', len(bad), 'problems')


if __name__ == '__main__':
    split() if sys.argv[1] == 'split' else merge(sys.argv[2])
