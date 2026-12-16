"""Subset the Fusion Pixel fonts to the characters ChessDex can show.

    python3 tool/i18n/subset_fonts.py <full-SC.otf> <full-TC.otf>

Keeps Latin, Cyrillic, general punctuation, every character in the shipped
catalogs and dialogue, plus the common character sets (GB2312 for SC, Big5
level 1 for TC) so AI coach replies still render. Writes
assets/fonts/FusionPixel-{SC,TC}.otf.
"""
import glob
import sys

from fontTools import subset


def charset(encoding, ranges):
    out = set()
    for hi in range(ranges[0][0], ranges[0][1] + 1):
        for lo in range(ranges[1][0], ranges[1][1] + 1):
            try:
                out.add(bytes([hi, lo]).decode(encoding))
            except UnicodeDecodeError:
                pass
    return out


def shipped_text():
    chars = set()
    for path in glob.glob('assets/i18n/*/*.json') + glob.glob('assets/famous/*.json'):
        chars |= set(open(path, encoding='utf-8').read())
    for path in glob.glob('lib/**/*.dart', recursive=True):
        chars |= set(open(path, encoding='utf-8').read())
    return chars


def base():
    chars = {chr(c) for c in range(0x20, 0x250)}  # Latin
    chars |= {chr(c) for c in range(0x400, 0x530)}  # Cyrillic
    chars |= {chr(c) for c in range(0x2000, 0x2070)}  # punctuation
    chars |= {chr(c) for c in range(0x2190, 0x2200)}  # arrows
    chars |= {chr(c) for c in range(0x3000, 0x3040)}  # CJK punctuation
    chars |= {chr(c) for c in range(0xFF00, 0xFFF0)}  # full-width forms
    return chars


def run(src, dst, extra):
    text = ''.join(sorted(base() | shipped_text() | extra))
    options = subset.Options()
    options.layout_features = ['*']
    options.name_IDs = ['*']
    options.notdef_outline = True
    font = subset.load_font(src, options)
    sub = subset.Subsetter(options)
    sub.populate(text=text)
    sub.subset(font)
    subset.save_font(font, dst, options)
    print(dst, len(text), 'chars')


if __name__ == '__main__':
    sc_src, tc_src = sys.argv[1:3]
    gb2312 = charset('gb2312', [(0xB0, 0xF7), (0xA1, 0xFE)])
    big5 = charset('big5', [(0xA4, 0xC6), (0x40, 0xFE)])
    run(sc_src, 'assets/fonts/FusionPixel-SC.otf', gb2312)
    run(tc_src, 'assets/fonts/FusionPixel-TC.otf', big5)
