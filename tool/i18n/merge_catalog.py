"""Merge translated chunks into the shipped catalogs.

    python3 tool/i18n/merge_catalog.py [lang ...]

Reads build/i18n/out/<lang>/<area>.<n>.json and writes
assets/i18n/<lang>/<area>.json (sorted keys, one entry per line). Keys no
longer in build/i18n/source (run extract.py first) are dropped.
"""
import glob
import json
import os
import re
import sys

LANGS = ['zh_Hans', 'zh_Hant', 'fr', 'ru', 'es']


def live_keys():
    keys = set()
    for path in glob.glob('build/i18n/source/*.json'):
        keys |= set(json.load(open(path, encoding='utf-8')))
    return keys


def merge(lang):
    live = live_keys()
    areas = {}
    for path in sorted(glob.glob(f'build/i18n/out/{lang}/*.json')):
        m = re.fullmatch(r'(\w+)\.\d+\.json', os.path.basename(path))
        if not m:
            continue
        table = json.load(open(path, encoding='utf-8'))
        areas.setdefault(m[1], {}).update(
            {k: v for k, v in table.items() if k in live})
    for area, table in areas.items():
        out = f'assets/i18n/{lang}/{area}.json'
        with open(out, 'w', encoding='utf-8') as f:
            json.dump(dict(sorted(table.items())), f, ensure_ascii=False, indent=1)
            f.write('\n')
        print(f'{out}: {len(table)}')


if __name__ == '__main__':
    for lang in sys.argv[1:] or LANGS:
        merge(lang)
