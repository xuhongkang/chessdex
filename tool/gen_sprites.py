#!/usr/bin/env python3
"""Generate pixel-art pieces, badges and relics from ASCII sprite sheets.

Usage: python3 tool/gen_sprites.py

Reads tool/sprites/{pieces,badges,relics,emblems,objectives,marks}.txt and writes
assets/pieces/{w,b}{P,N,B,R,Q,K}.svg, assets/badges/<name>.svg and
lib/ui/arcade/px_sprites.g.dart (ARGB pixel data the app rasterizes with
nearest-neighbor scaling so pixels stay crisp at any size).

Pieces (32x32) and relics (24x24) are "lathe shaded": each horizontal run
of pixels gets a highlight-to-deep ramp, like a turned piece lit from the
upper left, then a 1px outline and a soft ground shadow. Badges (16x16)
stay flat two-tone icons.
"""

from __future__ import annotations

import pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
SPRITES = ROOT / "tool" / "sprites"

PIECE_GRID = 32
RELIC_GRID = 24
BADGE_GRID = 16

OUTLINE = "#0E0F18"
SHADOW = "#550E0F18"  # AARRGGBB

PIECE_RAMPS = {
    "w": {
        "ramp": ["#FFFFFF", "#F4F4F4", "#DCE3EA", "#A9BCCB", "#6E829B"],
        "detail": "#333C57",
        "outline": "#1A1C2C",
    },
    "b": {
        "ramp": ["#7C8DA8", "#566C86", "#3D4866", "#2A3048", "#1C2033"],
        "detail": "#94B0C2",
        "outline": OUTLINE,
    },
}

BADGE_BG = "#1A1C2C"


# ---------------------------------------------------------------- parsing

def parse_sheet(path: pathlib.Path) -> list[tuple[str, list[str]]]:
    sprites: list[tuple[str, list[str]]] = []
    header: str | None = None
    rows: list[str] = []
    for raw in path.read_text().splitlines():
        line = raw.rstrip()
        # Art rows never contain spaces, so "# ..." is always a comment.
        if line.startswith("# ") or (
            line.startswith("#") and header is None and not rows
        ):
            continue
        if line.startswith("@"):
            if header is not None:
                sprites.append((header, rows))
            header, rows = line[1:].strip(), []
            continue
        if header is None or not line:
            continue
        rows.append(line)
    if header is not None:
        sprites.append((header, rows))
    return sprites


def place(rows: list[str], bottom: int, size: int) -> list[list[str]]:
    """Center horizontally, bottom-align at row [bottom]."""
    width = max(len(r) for r in rows)
    grid = [["." for _ in range(size)] for _ in range(size)]
    x0 = (size - width) // 2
    y0 = bottom - len(rows) + 1
    for y, row in enumerate(rows):
        for x, ch in enumerate(row.ljust(width, ".")):
            gy, gx = y0 + y, x0 + x
            if 0 <= gy < size and 0 <= gx < size and ch != ".":
                grid[gy][gx] = ch
    return grid


# ---------------------------------------------------------------- color

def rgb(hex_color: str) -> list[int]:
    h = hex_color.lstrip("#")[-6:]
    return [int(h[i : i + 2], 16) for i in (0, 2, 4)]


def mix(a: str, b: str, t: float) -> str:
    ca, cb = rgb(a), rgb(b)
    return "#" + "".join(f"{round(x + (y - x) * t):02X}" for x, y in zip(ca, cb))


def ramp_from(base: str) -> list[str]:
    return [
        mix(base, "#FFFFFF", 0.5),
        mix(base, "#FFFFFF", 0.22),
        base,
        mix(base, "#000000", 0.3),
        mix(base, "#000000", 0.52),
    ]


# ---------------------------------------------------------------- shading

def lathe_pixels(
    grid: list[list[str]],
    ramps: dict[str, list[str]],
    detail: str,
    outline: str,
    shadow: bool = True,
) -> dict[tuple[int, int], str]:
    """Shade each horizontal run like a turned surface lit from the left.

    [ramps] maps sprite chars to 5-tone ramps (highlight → deep).
    """
    size = len(grid)

    def filled(x: int, y: int) -> bool:
        return 0 <= x < size and 0 <= y < size and grid[y][x] != "."

    px: dict[tuple[int, int], str] = {}
    for y in range(size):
        x = 0
        while x < size:
            if not filled(x, y):
                x += 1
                continue
            a = x
            while x < size and filled(x, y):
                x += 1
            b = x - 1
            w = b - a + 1
            for cx in range(a, b + 1):
                ch = grid[y][cx]
                if ch == "+":
                    px[(cx, y)] = detail
                    continue
                if ch == "*":
                    px[(cx, y)] = "#FFFFFF"
                    continue
                if ch == "@":
                    px[(cx, y)] = OUTLINE
                    continue
                ramp = ramps.get(ch, ramps["#"])
                if w <= 2:
                    tone = 1 if cx == a else 3
                else:
                    t = (cx - a + 0.5) / w
                    if t < 0.16 and w >= 6:
                        tone = 0
                    elif t < 0.36:
                        tone = 1
                    elif t < 0.68:
                        tone = 2
                    elif t < 0.88:
                        tone = 3
                    else:
                        tone = 4
                if not filled(cx, y - 1):
                    tone = max(0, tone - 1)
                elif not filled(cx, y + 1):
                    tone = min(4, tone + 1)
                px[(cx, y)] = ramp[tone]

    for y in range(size):
        for x in range(size):
            if filled(x, y):
                continue
            if any(
                filled(x + dx, y + dy)
                for dx in (-1, 0, 1)
                for dy in (-1, 0, 1)
                if dx or dy
            ):
                px[(x, y)] = outline

    if shadow:
        bottom = max(y for (_, y) in px)
        xs = [x for (x, y) in px if y == bottom]
        sy = bottom + 1
        if xs and sy < size:
            for sx in range(min(xs) + 1, max(xs)):
                px.setdefault((sx, sy), SHADOW)
    return px


def mark_pixels(rows: list[str], coin: str, glyph: str) -> dict[tuple[int, int], str]:
    """A round, rim-lit coin with a centered glyph (chess.com-style grade)."""
    g = BADGE_GRID
    c = (g - 1) / 2
    px: dict[tuple[int, int], str] = {}
    for y in range(g):
        for x in range(g):
            d = ((x - c) ** 2 + (y - c) ** 2) ** 0.5
            if d > 7.7:
                continue
            if d > 6.75:
                px[(x, y)] = OUTLINE
            elif d > 5.6 and x + y < g - 2:
                px[(x, y)] = mix(coin, "#FFFFFF", 0.4)
            elif d > 5.6 and x + y > g:
                px[(x, y)] = mix(coin, "#000000", 0.3)
            else:
                px[(x, y)] = coin
    height = len(rows)
    grid = place(rows, (g - height) // 2 + height - 1, g)
    for y in range(g):
        for x in range(g):
            if grid[y][x] == "#":
                px[(x, y)] = glyph
    return px


def dim(hex_color: str) -> str:
    """Blend accent 40% over the badge background."""
    return mix(BADGE_BG, hex_color, 0.4)


def badge_pixels(rows: list[str], accent: str) -> dict[tuple[int, int], str]:
    g = BADGE_GRID
    px: dict[tuple[int, int], str] = {}
    corners = {(0, 0), (g - 1, 0), (0, g - 1), (g - 1, g - 1)}
    for y in range(g):
        for x in range(g):
            if (x, y) in corners:
                continue
            edge = x in (0, g - 1) or y in (0, g - 1)
            px[(x, y)] = accent if edge else BADGE_BG
    height = len(rows)
    bottom = 2 + (12 - height) // 2 + height - 1
    grid = place(rows, bottom, g)
    soft = dim(accent)
    for y in range(g):
        for x in range(g):
            if grid[y][x] == "#":
                px[(x, y)] = accent
            elif grid[y][x] == "+":
                px[(x, y)] = soft
    return px


# ---------------------------------------------------------------- output

def argb(color: str) -> str:
    h = color.lstrip("#").upper()
    return f"0x{h}" if len(h) == 8 else f"0xFF{h}"


def svg(px: dict[tuple[int, int], str], size: int) -> str:
    rects: list[str] = []
    for y in range(size):
        x = 0
        while x < size:
            color = px.get((x, y))
            if color is None:
                x += 1
                continue
            start = x
            while x < size and px.get((x, y)) == color:
                x += 1
            h = color.lstrip("#")
            fill = f"#{h[-6:]}"
            op = f' fill-opacity="{int(h[:2], 16) / 255:.2f}"' if len(h) == 8 else ""
            rects.append(
                f'<rect x="{start}" y="{y}" width="{x - start}" height="1" fill="{fill}"{op}/>'
            )
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {size} {size}" '
        f'width="{size * 4}" height="{size * 4}" shape-rendering="crispEdges">'
        f'{"".join(rects)}</svg>\n'
    )


def dart_table(sprites: dict[str, tuple[int, dict[tuple[int, int], str]]]) -> str:
    lines = [
        "// GENERATED by tool/gen_sprites.py. Do not edit by hand.",
        "",
        "/// Square ARGB sprites keyed by asset basename (e.g. `wN`, `trap`).",
        "/// Side length is `sqrt(length)`: pieces 32, relics 24, badges 16.",
        "const Map<String, List<int>> kPxSprites = {",
    ]
    for name, (size, px) in sprites.items():
        values = [
            "0" if px.get((x, y)) is None else argb(px[(x, y)])
            for y in range(size)
            for x in range(size)
        ]
        lines.append(f"  '{name}': [")
        for i in range(0, len(values), size):
            lines.append("    " + ", ".join(values[i : i + size]) + ",")
        lines.append("  ],")
    lines.append("};")
    return "\n".join(lines) + "\n"


def main() -> None:
    pieces_dir = ROOT / "assets" / "pieces"
    badges_dir = ROOT / "assets" / "badges"
    table: dict[str, tuple[int, dict[tuple[int, int], str]]] = {}

    for role, rows in parse_sheet(SPRITES / "pieces.txt"):
        grid = place(rows, bottom=PIECE_GRID - 3, size=PIECE_GRID)
        for side, spec in PIECE_RAMPS.items():
            px = lathe_pixels(grid, {"#": spec["ramp"]}, spec["detail"], spec["outline"])
            table[f"{side}{role}"] = (PIECE_GRID, px)
            path = pieces_dir / f"{side}{role}.svg"
            path.write_text(svg(px, PIECE_GRID))
            print("wrote", path.relative_to(ROOT))

    relic_sheets = [
        SPRITES / "relics.txt",
        SPRITES / "emblems.txt",
        SPRITES / "objectives.txt",
    ]
    for header, rows in (s for sheet in relic_sheets for s in parse_sheet(sheet)):
        name, primary, secondary = header.split()
        bottom = RELIC_GRID - 3 - (RELIC_GRID - 4 - len(rows)) // 2
        grid = place(rows, bottom=bottom, size=RELIC_GRID)
        px = lathe_pixels(
            grid,
            {"#": ramp_from(primary.upper()), "=": ramp_from(secondary.upper())},
            "#1A1C2C",
            OUTLINE,
        )
        table[name] = (RELIC_GRID, px)
        path = badges_dir / f"{name}.svg"
        path.write_text(svg(px, RELIC_GRID))
        print("wrote", path.relative_to(ROOT))

    for header, rows in parse_sheet(SPRITES / "badges.txt"):
        name, accent = header.split()
        px = badge_pixels(rows, accent.upper())
        table[name] = (BADGE_GRID, px)
        path = badges_dir / f"{name}.svg"
        path.write_text(svg(px, BADGE_GRID))
        print("wrote", path.relative_to(ROOT))

    for header, rows in parse_sheet(SPRITES / "marks.txt"):
        name, coin, glyph = header.split()
        px = mark_pixels(rows, coin.upper(), glyph.upper())
        table[name] = (BADGE_GRID, px)
        path = badges_dir / f"{name}.svg"
        path.write_text(svg(px, BADGE_GRID))
        print("wrote", path.relative_to(ROOT))

    dart = ROOT / "lib" / "ui" / "arcade" / "px_sprites.g.dart"
    dart.write_text(dart_table(table))
    print("wrote", dart.relative_to(ROOT))


if __name__ == "__main__":
    main()
