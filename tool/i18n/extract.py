"""Collects translatable English text from lib/ and checks translations.

  python3 tool/i18n/extract.py            # writes build/i18n/source/<area>.json
  python3 tool/i18n/extract.py check      # reports gaps in assets/i18n/<code>/

Sources:
- the first argument of tr(...) and the second and third of trn(...);
- every prose literal in files marked with a `// i18n: content` line.

Areas group keys for translators and name the shipped files
(assets/i18n/<code>/<area>.json).
"""
import json
import os
import re
import sys

LIB = 'lib'
OUT = 'build/i18n/source'
LANGS = ['zh_Hans', 'zh_Hant', 'fr', 'ru', 'es']

AREAS = [
    ('objectives', ('lib/objectives/',)),
    ('coach', ('lib/coach/', 'lib/practice/')),
    ('content', ('lib/keywords/', 'lib/history/famous_games.dart')),
    ('traps', ('assets/openings/',)),
]


def area_of(path):
    for name, prefixes in AREAS:
        if any(path.startswith(p) for p in prefixes):
            return name
    return 'ui'


ESC = {'n': '\n', 't': '\t', 'r': '\r', 'b': '\b', 'f': '\f', 'v': '\v'}


def tokens(src):
    """Yields ('str', value, has_interp, start) and ('ch', c, start)."""
    i, n = 0, len(src)
    while i < n:
        c = src[i]
        if src.startswith('//', i):
            j = src.find('\n', i)
            i = n if j < 0 else j
            continue
        if src.startswith('/*', i):
            j = src.find('*/', i + 2)
            i = n if j < 0 else j + 2
            continue
        raw = False
        if c in 'rR' and i + 1 < n and src[i + 1] in '\'"' and (
            i == 0 or not (src[i - 1].isalnum() or src[i - 1] == '_')
        ):
            raw = True
            i += 1
            c = src[i]
        if c in '\'"':
            start = i
            q = src[i:i + 3] if src[i:i + 3] in ("'''", '"""') else c
            i += len(q)
            out, interp = [], False
            while i < n and not src.startswith(q, i):
                ch = src[i]
                if ch == '\\' and not raw:
                    e = src[i + 1]
                    if e == 'u':
                        if src[i + 2] == '{':
                            j = src.index('}', i)
                            out.append(chr(int(src[i + 3:j], 16)))
                            i = j + 1
                        else:
                            out.append(chr(int(src[i + 2:i + 6], 16)))
                            i += 6
                        continue
                    out.append(ESC.get(e, e))
                    i += 2
                    continue
                if ch == '$' and not raw:
                    interp = True
                    if src[i + 1] == '{':
                        depth, j = 1, i + 2
                        while depth:
                            if src[j] == '{':
                                depth += 1
                            elif src[j] == '}':
                                depth -= 1
                            j += 1
                        out.append(src[i:j])
                        i = j
                        continue
                out.append(ch)
                i += 1
            i += len(q)
            yield ('str', ''.join(out), interp, start)
            continue
        yield ('ch', c, i)
        i += 1


def merged(src):
    """Tokens with adjacent string literals joined."""
    toks = list(tokens(src))
    out = []
    for t in toks:
        if t[0] == 'ch' and t[1].isspace():
            continue
        if t[0] == 'str' and out and out[-1][0] == 'str':
            p = out[-1]
            out[-1] = ('str', p[1] + t[1], p[2] or t[2], p[3])
        else:
            out.append(t)
    return out


def is_prose(s):
    if len(s) < 2 or not re.search(r'[A-Za-z]', s):
        return False
    if re.fullmatch(r'[a-z0-9_.\-/:]+', s):  # ids, paths, keys
        return False
    if re.fullmatch(r'[a-zA-Z]+[A-Z][a-zA-Z]*', s) and ' ' not in s:
        return False  # camelCase ids
    if re.search(r'[\[\]\\^|]', s) and ' ' not in s:
        return False  # regular expressions
    if s.startswith(('assets/', 'package:', 'http')):
        return False
    if re.fullmatch(r'[a-h][1-8]([a-h][1-8][qrbn]?)?( [a-h][1-8][a-h][1-8][qrbn]?)*', s):
        return False  # squares / UCI
    if re.fullmatch(r'([KQRBN]?[a-h]?[1-8]?x?[a-h][1-8](=[QRBN])?[+#]?|O-O(-O)?)', s):
        return False  # one SAN move
    if re.match(r'1\.\s*\S', s) and re.search(r'\b2\.\s*\S', s):
        return False  # PGN movetext
    if re.fullmatch(r'[1-8KQRBNPkqrbnp/]+ [wb] \S+ \S+ \d+ \d+', s):
        return False  # FEN
    return True


# Whitespace is dropped when tokens merge, so `return tr(` reads `returntr`.
KEYWORD_PREFIX = r'^(return|await|else|case|yield|throw|in)'


def collect():
    keys, problems = {}, []

    def add(key, path, plural=None):
        e = keys.setdefault(key, {'files': set(), 'area': area_of(path)})
        e['files'].add(path)
        if plural:
            e['plural'] = plural

    for root, _, files in os.walk(LIB):
        for f in files:
            if not f.endswith('.dart'):
                continue
            path = os.path.join(root, f)
            src = open(path, encoding='utf-8').read()
            content = '// i18n: content' in src
            toks = merged(src)
            for i, t in enumerate(toks):
                if t[0] != 'str':
                    continue
                # Identifier right before '(' that precedes this literal.
                call = None
                if i >= 1 and toks[i - 1][:2] == ('ch', '('):
                    j, name = i - 2, ''
                    while j >= 0 and toks[j][0] == 'ch' and (
                        toks[j][1].isalnum() or toks[j][1] == '_'
                    ):
                        name = toks[j][1] + name
                        j -= 1
                    call = re.sub(KEYWORD_PREFIX, '', name)
                if call == 'tr':
                    if t[2]:
                        problems.append(f'{path}: interpolation in tr key {t[1]!r}')
                    add(t[1], path)
                    continue
                if call == 'trn':
                    # trn(n, 'one', 'other') - literals follow the count.
                    continue
                if (
                    i >= 2
                    and toks[i - 1][:2] == ('ch', ',')
                    and _trn_one(toks, i)
                ):
                    one = toks[i]
                    other = toks[i + 2] if i + 2 < len(toks) else None
                    if other and other[0] == 'str':
                        add(other[1], path, {'one': one[1], 'other': other[1]})
                    continue
                if content and not t[2] and is_prose(t[1]):
                    add(t[1], path)
                elif (
                    path.endswith('keyword_registry.dart')
                    and i >= 2
                    and toks[i - 1][:2] == ('ch', ':')
                    and toks[i - 2][:2] == ('ch', 'd')
                    and toks[i - 3][:2] == ('ch', 'i')
                ):
                    add(t[1], path)  # keyword ids are shown as names
    _collect_traps(add)
    return keys, problems


TRAP_FILES = ['assets/openings/book_tree.json', 'assets/openings/tags_overlay.json']
OPENINGS_SOURCE = 'build/i18n/openings_source.json'


def _collect_traps(add):
    """Trap rationales and the trap-name parts openings.json doesn't cover."""
    known = set()
    if os.path.exists(OPENINGS_SOURCE):
        known = set(json.load(open(OPENINGS_SOURCE, encoding='utf-8')))
    book = json.load(open(TRAP_FILES[0], encoding='utf-8'))
    overlay = json.load(open(TRAP_FILES[1], encoding='utf-8'))
    traps = [(TRAP_FILES[0], t) for t in book['traps']] + [
        (TRAP_FILES[1], v['trap']) for v in overlay.values()
        if isinstance(v.get('trap'), dict)
    ]
    for path, t in traps:
        if t.get('rationale'):
            add(t['rationale'], path)
        name = t.get('name') or ''
        parts = re.split(r'[:,]', name)
        for p in (p.strip() for p in parts):
            if p and p not in known:
                add(p, path)


def _trn_one(toks, i):
    """True when toks[i] is the `one` literal of trn(count, 'one', 'other')."""
    depth, j = 0, i - 2
    while j >= 0:
        t = toks[j]
        if t[0] == 'ch':
            if t[1] in ')]}':
                depth += 1
            elif t[1] in '([{':
                if depth == 0:
                    if t[1] != '(':
                        return False
                    k, name = j - 1, ''
                    while k >= 0 and toks[k][0] == 'ch' and (
                        toks[k][1].isalnum() or toks[k][1] == '_'
                    ):
                        name = toks[k][1] + name
                        k -= 1
                    return re.sub(KEYWORD_PREFIX, '', name) == 'trn'
                depth -= 1
            elif t[1] == ',' and depth == 0:
                return False
        j -= 1
    return False


def placeholders(s):
    return sorted(set(re.findall(r'\{(\w+)\}', s)))


def write():
    keys, problems = collect()
    os.makedirs(OUT, exist_ok=True)
    by_area = {}
    for k, e in sorted(keys.items()):
        item = {'files': sorted(e['files'])}
        if 'plural' in e:
            item['plural'] = e['plural']
        by_area.setdefault(e['area'], {})[k] = item
    for area, items in by_area.items():
        with open(f'{OUT}/{area}.json', 'w', encoding='utf-8') as f:
            json.dump(items, f, ensure_ascii=False, indent=1)
        print(area, len(items))
    for p in problems:
        print('problem', p)
    return keys


def check():
    keys, problems = collect()
    bad = len(problems)
    for p in problems:
        print('problem', p)
    for lang in LANGS:
        table = {}
        folder = f'assets/i18n/{lang}'
        for f in sorted(os.listdir(folder)) if os.path.isdir(folder) else []:
            if f.endswith('.json') and f != 'openings.json':
                table.update(json.load(open(f'{folder}/{f}', encoding='utf-8')))
        missing = [k for k in keys if k not in table]
        for k, v in table.items():
            forms = v.values() if isinstance(v, dict) else [v]
            for form in forms:
                if k in keys and placeholders(form) != placeholders(k) and not (
                    'plural' in keys[k] and set(placeholders(form)) <= set(placeholders(k)) | {'n'}
                ):
                    print(f'{lang}: placeholders differ {k!r} -> {form!r}')
                    bad += 1
                if '\u2026' in form or '...' in form:
                    print(f'{lang}: ellipsis in {k!r}')
                    bad += 1
        stale = [k for k in table if k not in keys]
        print(f'{lang}: {len(keys) - len(missing)}/{len(keys)} translated, '
              f'{len(stale)} unused')
        bad += len(missing)
    return bad


if __name__ == '__main__':
    if len(sys.argv) > 1 and sys.argv[1] == 'check':
        sys.exit(1 if check() else 0)
    write()
