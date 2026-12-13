#!/usr/bin/env python3
"""Draw the ChessDex app icon (a pixel handheld dex with a chessboard on its
screen) and export it for every platform. Run from the repo root:

    python3 tool/gen_icon.py
"""

import glob
import os
import re

from PIL import Image

VOID = (14, 15, 24)
INK = (26, 28, 44)
PLUM = (93, 39, 93)
RED = (177, 62, 83)
ORANGE = (239, 125, 87)
COIN = (255, 205, 117)
LIME = (167, 240, 112)
GREEN = (56, 183, 100)
BLUE = (59, 93, 201)
SKY = (65, 166, 246)
CYAN = (115, 239, 247)
WHITE = (244, 244, 244)
MIST = (148, 176, 194)
CREAM = (230, 220, 195)
TEAL = (58, 127, 134)

GRID = 64
CELL = 1024 // GRID


class Canvas:
    def __init__(self):
        self.cells = {}

    def put(self, x, y, color):
        if 0 <= x < GRID and 0 <= y < GRID:
            self.cells[(x, y)] = color

    def fill(self, mask, color):
        for x, y in mask:
            self.put(x, y, color)

    def image(self, background):
        im = background.copy()
        px = im.load()
        for (x, y), color in self.cells.items():
            for yy in range(y * CELL, (y + 1) * CELL):
                for xx in range(x * CELL, (x + 1) * CELL):
                    px[xx, yy] = color
        return im


def rect(x0, y0, x1, y1):
    return {(x, y) for x in range(x0, x1) for y in range(y0, y1)}


def disc(cx, cy, r):
    return {(x, y) for x in range(GRID) for y in range(GRID)
            if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r}


def grow(cells, n=1):
    out = set(cells)
    for _ in range(n):
        out |= {(x + dx, y + dy) for x, y in out
                for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    return out


def body():
    """Tall handheld with the dex's stepped lid: high on the left, low on
    the right, joined by a slope."""
    left, right, top, low, bottom = 11, 53, 5, 11, 59
    cells = set()
    for x in range(left, right):
        if x < 37:
            start = top
        elif x < 37 + (low - top):
            start = top + (x - 37) + 1
        else:
            start = low
        cells |= {(x, y) for y in range(start, bottom)}
    corners = {(left, top), (left, bottom - 1), (right - 1, low),
               (right - 1, bottom - 1)}
    return cells - corners


def background():
    """Plain teal, so the only board is the one on the dex's screen."""
    im = Image.new('RGB', (1024, 1024), VOID)
    im.paste(TEAL, (CELL, CELL, 1024 - CELL, 1024 - CELL))
    return im


def draw():
    c = Canvas()
    shell = body()
    outline = grow(shell)
    c.fill({(x + 2, y + 2) for x, y in outline} - outline, PLUM)
    c.fill(outline, VOID)
    c.fill(shell, RED)
    # Light along the top and left edges, shade along the bottom and right.
    c.fill({(x, y) for x, y in shell if (x, y - 1) not in shell
            or (x - 1, y) not in shell}, ORANGE)
    c.fill({(x, y) for x, y in shell if (x, y + 1) not in shell
            or (x + 1, y) not in shell}, PLUM)

    # The big lens, with its status lights.
    c.fill(disc(19.5, 13.5, 6.5), VOID)
    c.fill(disc(19.5, 13.5, 5.5), WHITE)
    c.fill(disc(19.5, 13.5, 4.5), BLUE)
    c.fill(disc(19.0, 13.0, 3.5), SKY)
    c.fill(rect(16, 10, 18, 12), CYAN)
    for x, color in ((28, RED), (31, COIN), (34, GREEN)):
        c.fill(rect(x - 1, 7, x + 2, 10), VOID)
        c.fill(rect(x, 8, x + 1, 9), color)

    # The screen: a bezel and a chessboard with a pawn on it.
    c.fill(rect(15, 22, 49, 48), VOID)
    c.fill(rect(16, 23, 48, 47), MIST)
    c.fill(rect(16, 23, 48, 24), WHITE)
    c.fill(rect(18, 25, 46, 45), VOID)
    for row in range(5):
        for col in range(7):
            color = CREAM if (row + col) % 2 == 0 else TEAL
            c.fill(rect(19 + col * 4, 25 + row * 4, 23 + col * 4,
                        29 + row * 4) & rect(19, 26, 45, 45), color)
    # Fills the screen top to bottom: a round head pinched off by the neck,
    # a collar, then a flared base, so it still reads as a pawn when tiny.
    rows = [4, 6, 8, 8, 8, 6, 4, 10, 4, 4, 6, 6, 8, 10, 12, 14]
    pawn = {(x, 28 + i) for i, w in enumerate(rows)
            for x in range(32 - w // 2, 32 + w // 2)}
    c.fill(grow(pawn) - pawn, VOID)
    c.fill(pawn, COIN)
    c.fill({(x, y) for x, y in pawn if (x + 1, y) not in pawn}, ORANGE)

    # Controls: a round button, two slots and a d-pad.
    c.fill(disc(18.5, 53.5, 2.5), VOID)
    c.fill(rect(18, 52, 20, 54), INK)
    c.fill(rect(24, 52, 30, 54), VOID)
    c.fill(rect(25, 52, 29, 53), LIME)
    c.fill(rect(32, 52, 38, 54), VOID)
    c.fill(rect(33, 52, 37, 53), SKY)
    c.fill(rect(43, 50, 46, 57) | rect(41, 52, 48, 55), VOID)
    c.fill(rect(44, 51, 45, 56) | rect(42, 53, 47, 54), INK)
    return c.image(background())


def sized(im, n):
    if n >= 256:
        return im.resize((n, n), Image.NEAREST)
    return im.resize((n, n), Image.LANCZOS)


def main():
    im = draw()
    im.save('assets/branding/chessdex_icon_1024.png')
    im.save('docs/assets/icon.png')
    for f in glob.glob('macos/Runner/Assets.xcassets/AppIcon.appiconset/*.png'):
        n = int(re.search(r'_(\d+)\.png$', f).group(1))
        sized(im, n).save(f)
    for f in glob.glob('ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png'):
        m = re.search(r'-(\d+(?:\.\d+)?)x\1@(\d)x\.png$', f)
        sized(im, round(float(m.group(1)) * int(m.group(2)))).save(f)
    for f in glob.glob('android/app/src/main/res/mipmap-*/ic_launcher.png'):
        with Image.open(f) as old:
            n = old.size[0]
        sized(im, n).save(f)
    ico = 'windows/runner/resources/app_icon.ico'
    if os.path.exists(ico):
        im.save(ico, sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])


if __name__ == '__main__':
    main()
