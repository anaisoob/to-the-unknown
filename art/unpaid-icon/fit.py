# SPDX-License-Identifier: CC-BY-SA-3.0
"""The game's frames of the "unpaid" icon from render.py's: all frames scaled alike so that
their joint outline has the middle of the main square icon's (the fork's HD
as_mainsquare_access) and a third more than its size, 128x128 (logical 64x64), as as_unpaid/idle/45/NNN@2x.png beside this
file, and the timing marker tm_6000 (72 frames in 6 s, as the turning icons).

  python3 fit.py RENDERED UH   (Pillow; UH: the fork, for the main square icon)
"""
import sys
from pathlib import Path

from PIL import Image

rendered, uh = Path(sys.argv[1]), Path(sys.argv[2])
SIZE = 128


def union(boxes):
	return [min(b[0] for b in boxes), min(b[1] for b in boxes), max(b[2] for b in boxes), max(b[3] for b in boxes)]


def alpha_box(im):
	return im.getchannel('A').point(lambda v: 255 if v > 32 else 0).getbbox()


square = sorted((uh / 'content/gfx/misc/status_icons/as_mainsquare_access/idle/45').glob('*@2x.png'))
want = union([alpha_box(Image.open(f)) for f in square])
# a third larger: the round sign fills its box, the sack and the cross leave its corners free
GROW = 1.35
cx, cy, half = (want[0] + want[2]) / 2, (want[1] + want[3]) / 2, (want[2] - want[0]) * GROW / 2
want = [max(0, cx - half), max(0, cy - half), min(SIZE, cx + half), min(SIZE, cy + half)]
frames = [Image.open(f).convert('RGBA') for f in sorted(rendered.glob('[0-9][0-9][0-9].png'))]
have = union([alpha_box(im) for im in frames])
scale = min((want[2] - want[0]) / (have[2] - have[0]), (want[3] - want[1]) / (have[3] - have[1]))
out = Path(__file__).resolve().parent / 'as_unpaid/idle'
(out / '45').mkdir(parents=True, exist_ok=True)
for old in (out / '45').glob('*.png'):
	old.unlink()
(out / 'tm_6000').touch()
for i, im in enumerate(frames):
	part = im.crop(have)
	part = part.resize((round(part.width * scale), round(part.height * scale)), Image.LANCZOS)
	frame = Image.new('RGBA', (SIZE, SIZE))
	x = round((want[0] + want[2]) / 2 - part.width / 2)
	y = round((want[1] + want[3]) / 2 - part.height / 2)
	frame.alpha_composite(part, (x, y))
	frame.save(out / '45' / ('%03d@2x.png' % i), optimize=True)
print('unpaid icon: %d frames, box %s -> %s' % (len(frames), have, want))
