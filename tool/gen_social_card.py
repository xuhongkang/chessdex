#!/usr/bin/env python3
"""Draw the landing page's link-preview card (1200x630, the Open Graph and
Twitter size): the icon and wordmark beside a live game screenshot, on the
app's navy screen. Run from the repo root after gen_icon.py and the visual
screenshots:

    python3 tool/gen_social_card.py
"""

from PIL import Image, ImageDraw, ImageFont

W, H = 1200, 630
NAVY = (41, 54, 111)
VOID = (14, 15, 24)
PLUM = (93, 39, 93)
COIN = (255, 205, 117)
ORANGE = (239, 125, 87)
MIST = (148, 176, 194)
RED = (177, 62, 83)

DISPLAY = 'assets/fonts/PressStart2P-Regular.ttf'


def text(draw, xy, s, font, face, drop=None, step=0):
    x, y = xy
    if drop:
        draw.text((x + step, y + step), s, font=font, fill=drop)
    draw.text((x, y), s, font=font, fill=face)


def main():
    card = Image.new('RGB', (W, H), NAVY)
    draw = ImageDraw.Draw(card)
    # The app's sparse dither: 2px dots on an 8px lattice.
    for y in range(0, H, 8):
        for x in range(4 if (y // 8) % 2 else 0, W, 8):
            draw.rectangle((x, y, x + 1, y + 1), fill=(51, 64, 120))
    # A red dex rim around the card.
    draw.rectangle((0, 0, W - 1, H - 1), outline=RED, width=12)
    draw.rectangle((12, 12, W - 13, H - 13), outline=MIST, width=4)

    icon = Image.open('assets/branding/chessdex_icon_1024.png')
    card.paste(icon.resize((192, 192), Image.NEAREST), (64, 72))

    title = ImageFont.truetype(DISPLAY, 48)
    text(draw, (64, 314), 'Chess', title, COIN, PLUM, 6)
    text(draw, (64 + 5 * 48, 314), 'Dex', title, ORANGE, PLUM, 6)
    small = ImageFont.truetype(DISPLAY, 18)
    for i, line in enumerate((
        'PIXEL CHESS ARCADE',
        '',
        'Train with coaches.',
        'Play real people.',
        'Study openings.',
        'Free for desktop',
        'and Android.',
    )):
        text(draw, (64, 404 + i * 26), line, small, MIST if i else COIN)

    shot = Image.open('docs/screens/game_desktop.png').convert('RGB')
    shot = shot.resize((560, round(560 * shot.height / shot.width)),
                       Image.LANCZOS)
    x, y = W - 64 - shot.width, (H - shot.height) // 2
    draw.rectangle((x - 4 + 10, y - 4 + 10, x + shot.width + 3 + 10,
                    y + shot.height + 3 + 10), fill=PLUM)
    draw.rectangle((x - 4, y - 4, x + shot.width + 3, y + shot.height + 3),
                   fill=VOID)
    card.paste(shot, (x, y))
    card.save('docs/assets/social-card.png', optimize=True)


if __name__ == '__main__':
    main()
