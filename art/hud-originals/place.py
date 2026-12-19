# SPDX-License-Identifier: GPL-2.0-or-later
"""Put the large renders of render_originals.py together into the minimap buttons' pictures:
each part is fitted onto its share of the fork's picture (size, place, camera and a mirror
found by the best overlap of the outlines; the red signs onto the picture's red), and the
picture is written at twice the fork's size, with its hover (_h) and grey (_bw) versions where
the fork has them.

    python3 place.py --renders DIR --uh UH --out DIR [--icon build ...]
"""

import argparse
from pathlib import Path

import numpy
from PIL import Image, ImageEnhance, ImageFilter

MINIMAP = 'content/gui/icons/widgets/minimap'
# picture -> its parts (render_originals.PARTS, models.py) with the share of the fork's picture each
# covers: all of it, its red (the plus and minus signs) or the rest
ICONS = {
    'build': [('tools', 'all')],
    'captainslog': [('document', 'all')],
    'gamemenu': [('compass', 'all')],
    'rotate_left': [('rotate_left', 'all')],
    'rotate_right': [('rotate_right', 'all')],
    'speed_up': [('hourglass', 'rest'), ('plus', 'red')],
    'speed_down': [('hourglass', 'rest'), ('minus', 'red')],
    'zoom_in': [('magnifier', 'rest'), ('plus', 'red')],
    'zoom_out': [('magnifier', 'rest'), ('minus', 'red')],
    # modelled anew (models.py): Unknown Horizons has them only as flat GIMP pictures
    'tear': [('pickaxe', 'all')],
    'diplomacy': [('dove', 'all')],
}
# parts not to be mirrored (the dove flies to the right, as in the old picture)
UNMIRRORED = {'dove'}
# parts whose outline is not the old picture's (a new model): one view (models.py's name for it),
# fitted into the old picture's bounds instead of onto its outline
BOXED = {'dove': 'side'}
# pictures too light for the minimap's light ring (the white dove, the logbook's paper): made a
# little darker and of more contrast, with a dark brown outline as the old pictures had
OUTLINED = {'captainslog': (70, 55, 40), 'diplomacy': (70, 55, 40)}
DARKER, CONTRAST = .9, 1.4


def alpha(img):
    return numpy.asarray(img.getchannel('A'), dtype=float) / 255


def share(original, which):
    """The fork's picture's coverage (0..1 per pixel): all, its red signs, or the rest."""
    px = numpy.asarray(original, dtype=float)
    r, g, b, a = (px[..., i] for i in range(4))
    red = ((r > 90) & (r > 1.6 * g) & (r > 1.6 * b)).astype(float)
    red = numpy.asarray(Image.fromarray((red * 255).astype('uint8')).filter(ImageFilter.MaxFilter(3)),
                        dtype=float) / 255
    return a / 255 * {'all': 1, 'red': red, 'rest': 1 - red}[which]


def fit(render, target):
    """(score, (scale, x, y)): the render made scale times smaller and put at x, y over the
    coverage target."""
    rb = render.getchannel('A').getbbox()
    ob = Image.fromarray((target * 255).astype('uint8')).getbbox()
    guess = ((ob[2] - ob[0]) / (rb[2] - rb[0]) + (ob[3] - ob[1]) / (rb[3] - rb[1])) / 2
    best = (-1, None)
    for factor in numpy.linspace(.85, 1.15, 31):
        k = guess * factor
        small = render.resize((max(1, round(render.width * k)), max(1, round(render.height * k))),
                              Image.LANCZOS)
        a = alpha(small)
        sb = small.getchannel('A').getbbox()
        for dx in range(-3, 4):
            for dy in range(-3, 4):
                x, y = ob[0] - sb[0] + dx, ob[1] - sb[1] + dy
                canvas = numpy.zeros_like(target)
                h, w = a.shape
                x0, y0, x1, y1 = max(0, x), max(0, y), min(canvas.shape[1], x + w), min(canvas.shape[0], y + h)
                if x1 <= x0 or y1 <= y0:
                    continue
                canvas[y0:y1, x0:x1] = a[y0 - y:y1 - y, x0 - x:x1 - x]
                score = numpy.minimum(canvas, target).sum() / numpy.maximum(canvas, target).sum()
                if score > best[0]:
                    best = (score, (render.width * k / render.width, x, y))
    return best


def box(render, target):
    """(1, (scale, x, y)): the render as large as fits in the coverage target's bounds, centred."""
    rb = render.getchannel('A').getbbox()
    ob = Image.fromarray((target * 255).astype('uint8')).getbbox()
    k = min((ob[2] - ob[0]) / (rb[2] - rb[0]), (ob[3] - ob[1]) / (rb[3] - rb[1]))
    x = round((ob[0] + ob[2]) / 2 - (rb[0] + rb[2]) / 2 * k)
    y = round((ob[1] + ob[3]) / 2 - (rb[1] + rb[3]) / 2 * k)
    return 1, (k, x, y)


def place(render, original, scale, x, y, times):
    w, h = original.width * times, original.height * times
    small = render.resize((round(render.width * scale * times), round(render.height * scale * times)),
                          Image.LANCZOS)
    out = Image.new('RGBA', (w, h))
    out.alpha_composite(small, (x * times, y * times)) if x >= 0 and y >= 0 else out.paste(small, (x * times, y * times), small)
    return out


def hover(img):
    """A little lighter, over a soft white glow that follows the outline."""
    a = img.getchannel('A')
    glow = a.filter(ImageFilter.GaussianBlur(img.width / 26)).point(lambda v: min(255, int(v * 1.4 * .75)))
    out = Image.new('RGBA', img.size, (255, 252, 242, 0))
    out.putalpha(glow)
    lighter = img.point(lambda v: min(255, int(v * 1.12 + 8)))
    lighter.putalpha(a)
    out.alpha_composite(lighter)
    return out


def grey(img):
    g = img.convert('L').point(lambda v: int(v * .8))
    return Image.merge('RGBA', (g, g, g, img.getchannel('A')))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--renders', type=Path, required=True)
    parser.add_argument('--uh', type=Path, required=True)
    parser.add_argument('--out', type=Path, required=True)
    parser.add_argument('--icon', action='append', choices=sorted(ICONS))
    args = parser.parse_args()
    folder = args.out / 'icons/widgets/minimap'
    folder.mkdir(parents=True, exist_ok=True)
    for name in args.icon or sorted(ICONS):
        original = Image.open(args.uh / MINIMAP / f'{name}.png').convert('RGBA')
        picture = Image.new('RGBA', (original.width * 2, original.height * 2))
        for part, which in sorted(ICONS[name], key=lambda p: p[1] == 'red'):
            target = share(original, which)
            best = (-1, None, None)
            views = sorted(args.renders.glob(f'{part}~{BOXED.get(part, "*")}.png'))
            for path in views:
                render = Image.open(path).convert('RGBA')
                for mirrored in (False,) if part in UNMIRRORED else (False, True):
                    candidate = render.transpose(Image.FLIP_LEFT_RIGHT) if mirrored else render
                    score, where = (box if part in BOXED else fit)(candidate, target)
                    if score > best[0]:
                        best = (score, candidate, where)
            score, render, (scale, x, y) = best
            print(f'{name}: {part}', 'in the bounds' if part in BOXED else f'overlap {score:.2f}')
            picture.alpha_composite(place(render, original, scale, x, y, 2))
        if name in OUTLINED:
            shape = picture.getchannel('A')
            picture = ImageEnhance.Contrast(ImageEnhance.Brightness(picture.convert('RGB')).enhance(DARKER))
            picture = picture.enhance(CONTRAST).convert('RGBA')
            picture.putalpha(shape)
            ring = Image.new('RGBA', picture.size, OUTLINED[name] + (0,))
            ring.putalpha(picture.getchannel('A').filter(ImageFilter.MaxFilter(3)).point(lambda v: v * 3 // 4))
            picture = Image.alpha_composite(ring, picture)
        picture.save(folder / f'{name}@2x.png')
        if (args.uh / MINIMAP / f'{name}_h.png').exists():
            hover(picture).save(folder / f'{name}_h@2x.png')
        if (args.uh / MINIMAP / f'{name}_bw.png').exists():
            grey(picture).save(folder / f'{name}_bw@2x.png')


if __name__ == '__main__':
    main()
