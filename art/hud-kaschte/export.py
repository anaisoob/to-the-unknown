# SPDX-License-Identifier: GPL-2.0-or-later
"""Export the top bar's and buttons' pictures again, at twice the size, from their Unknown
Horizons originals: kaschte's vector drawings of the game's interface (kaschte/icons/gui-1.svg
and gui-2.svg in https://github.com/unknown-horizons/gfx , 2009: "export elements with 90 dpi to
fit ingame"), from which the game's pictures were cut.

The drawings are rendered with resvg (which draws their blurred shadows) at the game's size and at
twice it; PICTURES gives where each game picture lies in the drawings (found by matching the game
picture against the 1x render). The 2x crop, kept within the old picture's outline, is the new
picture. Its other states (_h hover, _d
pressed, _bw unavailable), which the drawings do not have, keep the old picture's change from the
plain state, enlarged: new + (old state - old plain).

The drawings link two textures (paper and sand photos) that were never in the repository; those
<image> elements are left out (the pictures exported here do not use them).

    python3 art/hud-kaschte/export.py --svg KASCHTE_ICONS --uh ../unknown-horizons --out art/hud-kaschte

KASCHTE_ICONS: a copy of the gfx repository's kaschte/icons. Needs resvg-py, Pillow, numpy.
"""

import argparse
import re
from io import BytesIO
from pathlib import Path

import numpy
import resvg_py
from PIL import Image

STATES = ('_h', '_d', '_bw')
# game picture (under content/gui) -> (drawing, x, y of its top left corner at the game's size)
PICTURES = {
    'images/buttons/msg_button.png': ('gui-2', 141, 749),
    'images/buttons/msg_button_small.png': ('gui-2', 146, 324),
    'images/buttons/glass_big.png': ('gui-2', 148, 326),
    'images/buttons/glass_small.png': ('gui-2', 221, 377),
    'images/buttons/buildmenu_button_bg.png': ('gui-2', 89, 694),
    'images/background/widgets/res_bg.png': ('gui-1', 89, 229),
    'images/background/widgets/res_extra_bg.png': ('gui-1', 89, 295),
    'images/background/widgets/cityinfo_left.png': ('gui-1', 192, 256),
    'images/background/widgets/cityinfo_fill.png': ('gui-1', 197, 256),
    'images/background/widgets/cityinfo_right.png': ('gui-1', 132, 266),
    'images/background/widgets/resbar_stats_background.png': ('gui-2', 787, 766),
}


def render(svg, zoom):
    text = re.sub(r'<image[^>]*?/>', '', svg.read_text(encoding='utf-8', errors='ignore'), flags=re.S)
    return Image.open(BytesIO(bytes(resvg_py.svg_to_bytes(svg_string=text, zoom=zoom)))).convert('RGBA')


# drawn a little smaller in the SVG than in the old picture and 1.5 px up and left of it: the
# drawing itself, scaled onto the old picture's outline (else the build menu's icons sit
# off the middle of their frames)
FIT = {'images/buttons/buildmenu_button_bg.png'}


def fit(sheet, x, y, old, near=6):
    w, h = old.size
    area = sheet.crop((2 * (x - near), 2 * (y - near), 2 * (x + w + near), 2 * (y + h + near)))
    drawing = area.crop(area.getchannel('A').getbbox())
    left, top, right, bottom = old.getchannel('A').getbbox()
    out = Image.new('RGBA', (2 * w, 2 * h))
    out.paste(drawing.resize((2 * (right - left), 2 * (bottom - top)), Image.LANCZOS), (2 * left, 2 * top))
    return out


def soft_gloss(img, top=8, end=24):
    """The frame's glass shine (rows top..end at 2x) fades out downwards instead of ending in
    a hard line a quarter down, which looked like a fault: the gradient below it continued
    upwards, the shine laid over it fading from full at the top to nothing at its end."""
    a = pixels(img)
    out = a.copy()
    step = (a[end] - a[end + 6]) / 6.0
    for y in range(top, end):
        solid = (a[y, :, 3] == 255) & (a[end, :, 3] == 255) & (a[end + 6, :, 3] == 255)
        below = a[end, :, :3] + step[:, :3] * (end - y)
        fade = 1 - (y - top) / (end - top)
        out[y, solid, :3] = below[solid] + (a[y, solid, :3] - below[solid]) * fade
    return Image.fromarray(numpy.clip(out, 0, 255).astype('uint8'), 'RGBA')


def pixels(img):
    return numpy.asarray(img, dtype=float)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--svg', type=Path, required=True)
    parser.add_argument('--uh', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    args = parser.parse_args()
    sheets = {name: render(args.svg / f'{name}.svg', 2) for name in ('gui-1', 'gui-2')}
    gui = args.uh / 'content/gui'
    for rel, (sheet, x, y) in PICTURES.items():
        old = Image.open(gui / rel).convert('RGBA')
        w, h = old.size
        new = sheets[sheet].crop((2 * x, 2 * y, 2 * (x + w), 2 * (y + h)))
        if rel in FIT:
            new = soft_gloss(fit(sheets[sheet], x, y, old))
        # only within the old picture's outline: neighbours in the drawing (a shadow above
        # res_extra_bg) stay out
        shape = numpy.asarray(old.getchannel('A').resize((2 * w, 2 * h), Image.BILINEAR), dtype=float)
        rgba = pixels(new)
        rgba[..., 3] *= numpy.clip(shape / 64, 0, 1)
        new = Image.fromarray(rgba.astype('uint8'), 'RGBA')
        target = args.out / rel.replace('.png', '@2x.png')
        target.parent.mkdir(parents=True, exist_ok=True)
        new.save(target)
        for state in STATES:
            other = gui / rel.replace('.png', f'{state}.png')
            if not other.exists():
                continue
            change = pixels(Image.open(other).convert('RGBA')) - pixels(old)
            big = numpy.stack([numpy.asarray(Image.fromarray(change[..., c].astype('float32'), 'F')
                                             .resize((2 * w, 2 * h), Image.BICUBIC)) for c in range(4)], -1)
            out = numpy.clip(pixels(new) + big, 0, 255).astype('uint8')
            Image.fromarray(out, 'RGBA').save(target.with_name(target.name.replace('@2x', f'{state}@2x')))
        print(rel)


if __name__ == '__main__':
    main()
