"""Validate a translated catalog chunk against its source chunk.

    python3 tool/i18n/validate_chunk.py <lang> <chunk>

Reads build/i18n/chunks/<chunk>.json and build/i18n/out/<lang>/<chunk>.json.
"""
import json
import re
import sys

PLURALS = {
    'zh_Hans': ['other'],
    'zh_Hant': ['other'],
    'fr': ['one', 'other'],
    'es': ['one', 'other'],
    'ru': ['one', 'few', 'many', 'other'],
}
PH = re.compile(r'\{[a-zA-Z]+\}')
CJK = re.compile(r'[\u4e00-\u9fff]')
CYR = re.compile(r'[\u0400-\u04ff]')


def main(lang, chunk):
    src = json.load(open(f'build/i18n/chunks/{chunk}.json', encoding='utf-8'))
    out = json.load(open(f'build/i18n/out/{lang}/{chunk}.json', encoding='utf-8'))
    problems = []
    for key, meta in src.items():
        if key not in out:
            problems.append(f'missing: {key!r}')
            continue
        want = sorted(set(PH.findall(key)))
        value = out[key]
        if 'plural' in meta:
            if not isinstance(value, dict):
                problems.append(f'plural must be an object: {key!r}')
                continue
            if sorted(value) != sorted(PLURALS[lang]):
                problems.append(f'plural forms {sorted(value)} != {PLURALS[lang]}: {key!r}')
            texts = list(value.values())
        else:
            if not isinstance(value, str):
                problems.append(f'must be a string: {key!r}')
                continue
            texts = [value]
        for t in texts:
            got = sorted(set(PH.findall(t)))
            if got != want:
                problems.append(f'placeholders {got} != {want}: {key!r}')
            if '…' in t or '...' in t:
                problems.append(f'ellipsis: {key!r}')
            if lang == 'ru' and re.search(r'[a-z]{4} [a-z]{3}', key) and not CYR.search(t):
                problems.append(f'not translated?: {key!r}')
            if lang == 'es' and t.strip() == key.strip() and len(key.split()) >= 4:
                problems.append(f'not translated?: {key!r}')
            if lang == 'es' and re.search(r'\bconceptos?\b', t, re.I):
                problems.append(f'concepto: {key!r}')
            if lang.startswith('zh') and re.search(r'[a-z]{4} [a-z]{3}', key) and not CJK.search(t):
                problems.append(f'not translated?: {key!r}')
    for key in out:
        if key not in src:
            problems.append(f'extra key: {key!r}')
    for p in problems:
        print(p)
    print(f'{lang} {chunk}: {len(src)} keys, {len(problems)} problems')
    return 1 if problems else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1], sys.argv[2]))
