#!/usr/bin/env python3
"""The mouse cursors at twice the fork's size, drawn anew following the fork's pictures.

The arrow and the tearing tool's arrow with the bomb (content/gui/images/cursors/cursor.png and
cursor_tear.png, 18x25) were drawn by greyghost in 2008 as stand-ins and retouched by
dauerflucher in 2009; only these PNGs exist, no source file in Unknown Horizons' gfx
repository or history, and no game model holds a bomb. So they are drawn here as shapes, in
the fork's coordinates (1 unit = 1 pixel of the fork's picture) and colours.
The text cursor follows the fork's development/make_text_cursor.py at twice the size.

    uv run --no-project --with pillow python3 art/cursors/make.py [--compare DIR --uh UH]
"""

import argparse
import math
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFilter

HERE = Path(__file__).resolve().parent
OUT = HERE / 'images' / 'cursors'
SCALE = 2          # the result: twice the fork's size
SS = 16            # drawn at SS times the result, then reduced (smooth edges)
U = SCALE * SS     # pixels of the drawing per unit

DARK = (50, 45, 21, 255)       # the fork's outline and shadow
GOLD = (190, 175, 100, 255)    # its face
LIGHT = (205, 193, 135, 255)   # its highlight
RIM = (150, 136, 66, 255)      # the face's lit edge
BOMB = (24, 23, 15, 255)
BOMB_LIGHT = (196, 194, 182, 255)

# the arrow's face, in the fork's pixels: tip, wing, notch, foot
ARROW = [(0.0, 0.0), (18.2, 16.9), (10.0, 16.9), (7.3, 23.4), (5.7, 23.4)]
SHADOW_SHIFT = (-1.6, 2.0)     # its dark edge lies left of it and below the wing


def canvas(w, h):
    return Image.new('RGBA', (w * U, h * U), (0, 0, 0, 0))


def pts(points, shift=(0.0, 0.0)):
    return [((x + shift[0]) * U, (y + shift[1]) * U) for x, y in points]


def mask(points, w, h, shift=(0.0, 0.0)):
    m = Image.new('L', (w * U, h * U), 0)
    ImageDraw.Draw(m).polygon(pts(points, shift), fill=255)
    return m


def fill(img, m, colour):
    layer = Image.new('RGBA', img.size, colour)
    img.alpha_composite(Image.composite(layer, Image.new('RGBA', img.size, (0, 0, 0, 0)), m))


def arrow(w=18, h=25):
    img = canvas(w, h)
    face = mask(ARROW, w, h)
    shadow = ImageChops.lighter(face, mask(ARROW, w, h, SHADOW_SHIFT))
    fill(img, shadow, DARK)
    # the lit edge, then the face inside it
    fill(img, face, RIM)
    inner = face.filter(ImageFilter.MinFilter(int(U * 0.7) | 1))
    fill(img, inner, GOLD)
    # the highlight: a line along the wing's edge, inside the face
    hl = Image.new('L', img.size, 0)
    d = ImageDraw.Draw(hl)
    d.line(pts([(3.6, 4.6), (8.6, 9.4)]), fill=255, width=int(U * 0.9))
    d.line(pts([(2.3, 4.8), (3.4, 9.6)]), fill=255, width=int(U * 0.8))
    fill(img, ImageChops.multiply(hl, inner), LIGHT)
    return img


def tear():
    img = arrow()
    w, h = 18, 25
    # the bomb's fuse: from its neck up to the top right
    d = ImageDraw.Draw(img)
    fuse = [(10.6, 8.6), (11.6, 6.6), (13.4, 4.6), (14.9, 2.6), (15.6, 0.2)]
    d.line(pts(fuse), fill=DARK, width=int(U * 1.3), joint='curve')
    # the ball, black with its shine, whole inside the picture (the fork's lost its left edge)
    cx, cy, r = 5.6, 14.0, 5.5
    d.ellipse([(cx - r) * U, (cy - r) * U, (cx + r) * U, (cy + r) * U], fill=BOMB)
    shine = Image.new('L', img.size, 0)
    ImageDraw.Draw(shine).ellipse([(cx + 1.4) * U, (cy - 2.8) * U, (cx + 4.4) * U, (cy + 0.6) * U], fill=255)
    shine = shine.filter(ImageFilter.GaussianBlur(U * 0.8))
    fill(img, shine, BOMB_LIGHT)
    # the neck where the fuse goes in
    neck = [(8.6, 8.8), (10.8, 7.3), (12.2, 9.6), (10.0, 11.1)]
    d.polygon(pts(neck), fill=(70, 66, 52, 255))
    return img


def text_cursor():
    """make_text_cursor.py at twice the size: an I-beam, gold with a dark outline."""
    width, height = 11, 21
    img = Image.new('RGBA', ((width + 2) * U, (height + 2) * U), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    mid = (width // 2 + 1.5) * U
    def shape(grow, colour):
        g = grow * U
        d.rectangle([mid - 0.5 * U - g, 1 * U - g, mid + 0.5 * U + g, (height + 1) * U + g], fill=colour)
        for y in (1, height):
            d.rectangle([mid - 3.5 * U - g, y * U - g, mid + 3.5 * U + g, (y + 1) * U + g], fill=colour)
    shape(1.0, DARK)
    shape(0.0, GOLD)
    return img


def reduce(img):
    return img.resize((img.width // SS, img.height // SS), Image.LANCZOS)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--compare', type=Path, help='write a sheet: the fork\'s, new at 1x, new at 2x')
    parser.add_argument('--uh', type=Path, default=HERE.parent.parent.parent / 'unknown-horizons')
    a = parser.parse_args()
    OUT.mkdir(parents=True, exist_ok=True)
    made = {'cursor': arrow(), 'cursor_tear': tear(), 'cursor_text': text_cursor()}
    for name, img in made.items():
        reduce(img).save(OUT / f'{name}@2x.png', optimize=True)
    if a.compare:
        rows = []
        for name in made:
            old = Image.open(a.uh / 'content/gui/images/cursors' / f'{name}.png').convert('RGBA')
            new2 = Image.open(OUT / f'{name}@2x.png')
            new1 = new2.resize(old.size, Image.LANCZOS)
            z = 6
            cells = [old.resize((old.width * z, old.height * z), Image.NEAREST),
                     new1.resize((old.width * z, old.height * z), Image.NEAREST),
                     new2.resize((old.width * z, old.height * z), Image.NEAREST)]
            rows.append(cells)
        cw = max(c.width for r in rows for c in r) + 20
        ch = max(c.height for r in rows for c in r) + 20
        sheet = Image.new('RGBA', (cw * 3, ch * len(rows)), (122, 153, 136, 255))
        for i, r in enumerate(rows):
            for j, c in enumerate(r):
                sheet.alpha_composite(c, (j * cw + 10, i * ch + 10))
        a.compare.mkdir(parents=True, exist_ok=True)
        sheet.save(a.compare / 'cursors-old-new1x-new2x.png')


if __name__ == '__main__':
    main()
