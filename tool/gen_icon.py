#!/usr/bin/env python3
"""Draw the ChessDex app icon (a pixel handheld dex with a chessboard on its
screen) and export it for every platform. Run from the repo root:

    python3 tool/gen_icon.py

There are two drawings. Below 128 px the icon is a minimal 32-cell dex that
is little more than a centred board and pawn, drawn one cell per pixel so it
stays crisp in docks, taskbars and launchers. From 128 px up (and on the
landing page) it is a detailed 128-cell dex with shading, glass and
hardware.
"""

import glob
import math
import os
import re

from PIL import Image

VOID = (14, 15, 24)
INK = (26, 28, 44)
INK_LIGHT = (51, 56, 84)
PLUM = (93, 39, 93)
RED_DARK = (132, 44, 74)
RED = (177, 62, 83)
RED_LIGHT = (208, 86, 96)
ORANGE_DARK = (227, 109, 76)
ORANGE = (239, 125, 87)
ORANGE_LIGHT = (246, 142, 102)
PEACH = (255, 196, 160)
COIN_DARK = (212, 114, 74)
COIN = (255, 205, 117)
COIN_LIGHT = (255, 236, 182)
LIME = (167, 240, 112)
LIME_LIGHT = (220, 255, 180)
GREEN = (56, 183, 100)
BLUE_DARK = (36, 52, 140)
BLUE = (59, 93, 201)
SKY = (65, 166, 246)
CYAN = (115, 239, 247)
WHITE = (244, 244, 244)
MIST_DARK = (100, 124, 148)
MIST = (148, 176, 194)
MIST_LIGHT = (196, 212, 224)
CREAM = (230, 220, 195)
TEAL = (58, 127, 134)

SIZE = 1024
SMALL = 128


class Canvas:
    def __init__(self, grid, color):
        self.grid = grid
        self.cells = {(x, y): color for x in range(grid) for y in range(grid)}

    def put(self, x, y, color):
        if (x, y) in self.cells:
            self.cells[(x, y)] = color

    def fill(self, mask, color):
        for x, y in mask:
            self.put(x, y, color)

    def tint(self, mask, color, a):
        """Blends [color] over the cells at strength [a]."""
        for x, y in mask:
            if (x, y) in self.cells:
                old = self.cells[(x, y)]
                self.cells[(x, y)] = tuple(
                    round(o + (n - o) * a) for o, n in zip(old, color))

    def image(self):
        im = Image.new('RGB', (self.grid, self.grid))
        px = im.load()
        for (x, y), color in self.cells.items():
            px[x, y] = color
        return im


def rect(x0, y0, x1, y1):
    return {(x, y) for x in range(x0, x1) for y in range(y0, y1)}


def disc(cx, cy, r):
    """Cells whose centres fall within [r] of ([cx], [cy])."""
    return {(x, y)
            for x in range(math.floor(cx - r) - 1, math.ceil(cx + r) + 1)
            for y in range(math.floor(cy - r) - 1, math.ceil(cy + r) + 1)
            if (x + 0.5 - cx) ** 2 + (y + 0.5 - cy) ** 2 <= r * r}


def sprite(canvas, x0, y0, rows, palette):
    """Hand-drawn pixels; '.' leaves the cell as it is."""
    for y, row in enumerate(rows):
        for x, ch in enumerate(row):
            if ch != '.':
                canvas.put(x0 + x, y0 + y, palette[ch])


def grow(cells, n=1):
    out = set(cells)
    for _ in range(n):
        out |= {(x + dx, y + dy) for x, y in out
                for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    return out


def shift(cells, dx, dy):
    return {(x + dx, y + dy) for x, y in cells}


def edge(cells, dx, dy, depth=1):
    """Cells within [depth] of the side of [cells] facing ([dx], [dy])."""
    return {(x, y) for x, y in cells
            if any((x + dx * k, y + dy * k) not in cells
                   for k in range(1, depth + 1))}


def shell(left, right, top, low, bottom, step, corner):
    """The dex's stepped lid: high on the left, low on the right, joined by
    a 45 degree slope, with the corners clipped by [corner] cells."""
    cells = set()
    for x in range(left, right):
        if x < step:
            start = top
        elif x < step + (low - top):
            start = top + (x - step) + 1
        else:
            start = low
        cells |= {(x, y) for y in range(start, bottom)}
    for cx, cy, sx, sy in ((left, top, 1, 1), (left, bottom - 1, 1, -1),
                           (right - 1, low, -1, 1),
                           (right - 1, bottom - 1, -1, -1)):
        for i in range(corner):
            for j in range(corner - i):
                cells.discard((cx + sx * i, cy + sy * j))
    return cells


def small():
    """32 cells, one per pixel at 32 px: the device outline, the screen, the
    board and a bold pawn, all centred. Nothing else survives that size."""
    c = Canvas(32, ORANGE)
    body = shell(3, 28, 3, 5, 28, 19, 1)
    outline = grow(body)
    c.fill(shift(outline, 1, 1) - outline, PLUM)
    c.fill(outline, VOID)
    c.fill(body, RED)
    c.fill(edge(body, 0, -1) | edge(body, -1, 0), PEACH)
    c.fill(edge(body, 0, 1) | edge(body, 1, 0), PLUM)
    c.fill(rect(5, 4, 7, 6), SKY)

    c.fill(rect(5, 7, 27, 26), VOID)
    for x, y in rect(6, 8, 26, 25):
        light = ((x - 4) // 4 + (y - 8) // 4) % 2 == 0
        c.put(x, y, CREAM if light else TEAL)
    rows = [2, 4, 6, 6, 4, 2, 8, 4, 4, 4, 6, 8, 10, 12, 12]
    pawn = {(x, 9 + i) for i, w in enumerate(rows)
            for x in range(16 - w // 2, 16 + w // 2)}
    c.fill(grow(pawn) - pawn, VOID)
    c.fill(pawn, COIN)
    c.fill(edge(pawn, 1, 0), ORANGE)
    return c.image()


def pawn_rows():
    """Half widths of the large pawn, top to bottom: a round head, a pinched
    neck, a collar, a slim stem flaring into the base, then the plate."""
    rows = []
    for r in range(19):
        rows.append(math.sqrt(max(0, 10 ** 2 - (r + 0.5 - 9.5) ** 2)))
    rows += [5, 5]
    rows += [11, 13, 13, 13, 11]
    rows += [7, 7, 7, 7.5, 7.5, 8]
    rows += [8 + 10 * ((r + 1) / 8) ** 2 for r in range(8)]
    rows += [19, 20, 20, 20]
    return rows


def large():
    """128 cells (8 px each at 1024): the full dex with lit edges, a lid
    seam, a ringed lens, glowing lights, a screwed bezel, a bevelled board
    under glass, a shaded pawn and detailed controls."""
    c = Canvas(128, ORANGE)
    # A soft pool of light behind the dex, stepped like the rest.
    for x, y in rect(0, 0, 128, 128):
        d = math.hypot(x + 0.5 - 52, y + 0.5 - 48)
        if d < 44:
            c.put(x, y, ORANGE_LIGHT)
        elif d > 84:
            c.put(x, y, ORANGE_DARK)
    frame = rect(0, 0, 128, 128) - rect(2, 2, 126, 126)
    c.fill(frame, VOID)

    body = shell(12, 112, 12, 24, 112, 64, 3)
    outline = grow(body, 2)
    c.fill(shift(outline, 4, 4) - outline, PLUM)
    c.fill(outline, VOID)
    c.fill(body, RED)
    lit = edge(body, 0, -1, 2) | edge(body, -1, 0, 2)
    shade = edge(body, 0, 1, 2) | edge(body, 1, 0, 2)
    c.fill(lit, RED_LIGHT)
    c.fill(edge(body, 0, -1) | edge(body, -1, 0), PEACH)
    c.fill(shade - lit, RED_DARK)
    c.fill(edge(body, 0, 1) | edge(body, 1, 0), PLUM)
    # A faint sheen down the upper left of the shell.
    c.tint({(x, y) for x, y in body - lit - shade
            if 14 <= x + y - 24 <= 18 and y < 100}, PEACH, 0.18)
    # The seam where the lid closes.
    seam = {(x, y) for x, y in body if y in (29, 30)} - lit - shade
    c.fill({(x, y) for x, y in seam if y == 29}, RED_DARK)
    c.fill({(x, y) for x, y in seam if y == 30}, RED_LIGHT)

    # The lens: a black ring, a white rim shaded on its lower right, a blue
    # eye with a darker crescent, a lighter core and two glints.
    lx, ly = 25, 20
    c.fill(disc(lx, ly, 7.6), VOID)
    rim = disc(lx, ly, 6.4)
    c.fill(rim, WHITE)
    c.fill({(x, y) for x, y in rim
            if (x + 0.5 - lx) + (y + 0.5 - ly) > 3.5}, MIST)
    c.fill(disc(lx, ly, 4.8), BLUE_DARK)
    c.fill(disc(lx - 0.6, ly - 0.6, 4.1), BLUE)
    c.fill(disc(lx - 1.2, ly - 1.2, 2.8), SKY)
    c.fill(disc(lx - 1.6, ly - 1.6, 1.4), CYAN)
    c.fill(rect(lx - 3, ly - 3, lx - 1, ly - 1), WHITE)
    c.put(lx + 2, ly + 2, CYAN)

    # Three status lights in a recessed strip, each with a glint.
    c.fill(rect(37, 15, 61, 23), VOID)
    c.fill(rect(38, 16, 60, 22), INK)
    c.fill(rect(38, 16, 60, 17), INK_LIGHT)
    for x, color, light in ((40, RED, PEACH), (47, COIN, COIN_LIGHT),
                            (54, GREEN, LIME_LIGHT)):
        c.fill(rect(x, 17, x + 4, 21), color)
        c.put(x, 17, light)
        c.put(x + 3, 20, tuple(v * 3 // 4 for v in color))

    # The bezel: a lit top and left, shaded bottom and right, and a screw in
    # each corner.
    c.fill(rect(16, 32, 108, 96), VOID)
    bezel = rect(18, 34, 106, 94)
    c.fill(bezel, MIST)
    c.fill(edge(bezel, 0, -1) | edge(bezel, -1, 0), MIST_LIGHT)
    c.fill(rect(18, 34, 106, 35), WHITE)
    c.fill(edge(bezel, 0, 1) | edge(bezel, 1, 0), MIST_DARK)
    for x, y in ((19, 35), (103, 35), (19, 91), (103, 91)):
        c.fill(rect(x, y, x + 2, y + 2), MIST_DARK)
        c.put(x, y, WHITE)
    c.fill(rect(22, 38, 102, 90), VOID)
    c.fill(rect(23, 39, 101, 40), INK_LIGHT)

    # The board: 8-cell squares, each lit along its top and shaded along
    # its bottom.
    board = rect(24, 40, 100, 88)
    for x, y in board:
        fx, fy = x - 22, y - 40
        light = (fx // 8 + fy // 8) % 2 == 0
        color = CREAM if light else TEAL
        c.put(x, y, color)
        if fy % 8 == 0:
            c.tint({(x, y)}, WHITE, 0.25)
        elif fy % 8 == 7:
            c.tint({(x, y)}, VOID, 0.18)

    # The pawn, lit from the upper left, casting a shadow to its right.
    cx = 62
    pawn = set()
    for i, half in enumerate(pawn_rows()):
        h = round(half)
        pawn |= {(x, 42 + i) for x in range(cx - h, cx + h)}
    body_outline = grow(pawn, 2)
    c.tint((shift(body_outline, 3, 2) & board) - body_outline, VOID, 0.22)
    c.fill(body_outline & board, VOID)
    c.fill(pawn, COIN)
    for y in range(42, 86):
        xs = sorted(x for x, yy in pawn if yy == y)
        if not xs:
            continue
        lo, hi = xs[0], xs[-1]
        w = hi - lo + 1
        c.fill({(x, y) for x in xs if x < lo + max(1, w * 0.28)}, COIN_LIGHT)
        c.fill({(x, y) for x in xs if x > hi - max(2, w * 0.3)}, ORANGE)
        c.fill({(x, y) for x in xs if x > hi - max(1, w * 0.1)}, COIN_DARK)
    # The underside of the collar and of the head, and the plate's lip.
    for y in (61, 81):
        c.fill({(x, yy) for x, yy in pawn if yy == y}, ORANGE)
    c.fill({(x, 79) for x, yy in pawn if yy == 79}, COIN_DARK)
    c.fill({(x, 82) for x, yy in pawn if yy == 82 and x < cx + 12},
           COIN_LIGHT)
    # A glint on the head.
    c.fill(rect(cx - 6, 46, cx - 3, 48), WHITE)
    c.fill(rect(cx - 7, 48, cx - 5, 51), WHITE)

    # Glass: two diagonal glare bands over the upper left of the screen.
    glass = rect(22, 38, 102, 90)
    c.tint({(x, y) for x, y in glass
            if 6 <= (x - 22) + (y - 38) <= 13 and x < 70}, WHITE, 0.16)
    c.tint({(x, y) for x, y in glass
            if 17 <= (x - 22) + (y - 38) <= 18 and x < 70}, WHITE, 0.12)

    # Controls: a round button, two slots, a grille and a d-pad, all lit
    # from the upper left.
    c.fill(disc(26, 104, 5.2), VOID)
    c.fill(disc(26, 104, 4.0), INK)
    c.fill(disc(25.2, 103.2, 2.6), INK_LIGHT)
    c.fill(rect(23, 101, 25, 102), MIST)

    for x0, color, light in ((38, LIME, LIME_LIGHT), (54, SKY, CYAN)):
        c.fill(rect(x0, 101, x0 + 12, 107), VOID)
        c.fill(rect(x0 + 1, 102, x0 + 11, 106), color)
        c.fill(rect(x0 + 1, 102, x0 + 11, 103), light)
        c.fill(rect(x0 + 1, 105, x0 + 11, 106),
               tuple(v * 3 // 4 for v in color))

    for x in range(72, 84, 3):
        c.fill(rect(x, 101, x + 1, 108), RED_DARK)
        c.put(x + 1, 107, RED_LIGHT)

    dx, dy = 96, 104
    arm = rect(dx - 2, dy - 6, dx + 2, dy + 6) | rect(dx - 6, dy - 2, dx + 6,
                                                       dy + 2)
    c.fill(grow(arm), VOID)
    c.fill(arm, INK)
    c.fill(edge(arm, 0, -1) | edge(arm, -1, 0), INK_LIGHT)
    c.fill(rect(dx - 1, dy - 1, dx + 1, dy + 1), VOID)
    return c.image()


def tiny():
    """16 cells for the smallest sizes: just the framed board and the pawn,
    centred."""
    c = Canvas(16, ORANGE)
    c.fill(rect(1, 1, 15, 15), VOID)
    for x, y in rect(2, 2, 14, 14):
        light = ((x - 2) // 3 + (y - 2) // 3) % 2 == 0
        c.put(x, y, CREAM if light else TEAL)
    rows = [2, 4, 4, 2, 6, 2, 2, 4, 6, 8]
    pawn = {(x, 3 + i) for i, w in enumerate(rows)
            for x in range(8 - w // 2, 8 + w // 2)}
    c.fill(grow(pawn) - pawn, VOID)
    c.fill(pawn, COIN)
    c.fill(edge(pawn, 1, 0), ORANGE)
    return c.image()


TINY_ART = None
SMALL_ART = None
LARGE_ART = None


def pixel(art, n):
    """[art] at [n] px, kept crisp: whole-number scales stay hard edged and
    the rest are scaled up hard then smoothed down."""
    if n % art.size[0] == 0:
        return art.resize((n, n), Image.NEAREST)
    big = art.resize((n * 4, n * 4), Image.NEAREST)
    return big.resize((n, n), Image.LANCZOS)


def icon(n):
    """The icon at [n] px: the bare board up to 24 px, the minimal dex
    below [SMALL], the detailed one from there up."""
    if n < 32:
        return pixel(TINY_ART, n)
    if n < SMALL:
        return pixel(SMALL_ART, n)
    if SIZE % n == 0 and n >= 256:
        return LARGE_ART.resize((n, n), Image.NEAREST)
    return LARGE_ART.resize((n, n), Image.LANCZOS)


def main():
    global TINY_ART, SMALL_ART, LARGE_ART
    TINY_ART = tiny()
    SMALL_ART = small()
    LARGE_ART = large().resize((SIZE, SIZE), Image.NEAREST)
    LARGE_ART.save('assets/branding/chessdex_icon_1024.png')
    LARGE_ART.save('docs/assets/icon.png')
    for f in glob.glob('macos/Runner/Assets.xcassets/AppIcon.appiconset/*.png'):
        n = int(re.search(r'_(\d+)\.png$', f).group(1))
        icon(n).save(f)
    for f in glob.glob('ios/Runner/Assets.xcassets/AppIcon.appiconset/*.png'):
        m = re.search(r'-(\d+(?:\.\d+)?)x\1@(\d)x\.png$', f)
        icon(round(float(m.group(1)) * int(m.group(2)))).save(f)
    for f in glob.glob('android/app/src/main/res/mipmap-*/ic_launcher.png'):
        with Image.open(f) as old:
            n = old.size[0]
        icon(n).save(f)
    ico = 'windows/runner/resources/app_icon.ico'
    if os.path.exists(ico):
        sizes = (16, 24, 32, 48, 64, 128, 256)
        icon(256).save(ico, sizes=[(n, n) for n in sizes],
                       append_images=[icon(n) for n in sizes[:-1]])


if __name__ == '__main__':
    main()
