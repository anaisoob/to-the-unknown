"""The paused building's ZZZ (as_decommissioned) made easier to see: the letters of the
fork's HD frames turned white and given a dark outline, so that they stand out on grey,
brown and green roofs alike. Each frame keeps its size, place and timing.

Run from the project root (Pillow, NumPy), with UH the Unknown Horizons fork:
  python3 art/status-icons/outline.py ../unknown-horizons
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter

SET = 'as_decommissioned'
OUTLINE_PX = 2                    # at 2x: one logical pixel
OUTLINE = (30, 25, 20, 235)       # dark brown, nearly opaque
WHITE_GAIN = 1.25                 # the letters' shading kept, brightened to white


def whiten(im):
	arr = np.array(im).astype(float)
	lum = arr[..., :3].mean(axis=2, keepdims=True) / 255
	arr[..., :3] = np.clip(lum * 255 * WHITE_GAIN, 0, 255)
	return Image.fromarray(arr.astype('uint8'))


def outlined(im):
	alpha = im.getchannel('A').filter(ImageFilter.MaxFilter(OUTLINE_PX * 2 + 1))
	out = Image.new('RGBA', im.size, OUTLINE)
	out.putalpha(alpha.point(lambda a: a * OUTLINE[3] // 255))
	out.alpha_composite(whiten(im))
	return out


def main(uh):
	src = Path(uh) / 'content/gfx/misc/status_icons' / SET / 'idle/45'
	dest = Path(__file__).resolve().parent / SET / 'idle/45'
	dest.mkdir(parents=True, exist_ok=True)
	frames = sorted(src.glob('*@2x.png'))
	assert frames, src
	for f in frames:
		outlined(Image.open(f).convert('RGBA')).save(dest / f.name)
	print(len(frames), 'frames ->', dest)


if __name__ == '__main__':
	main(sys.argv[1] if len(sys.argv) > 1 else '../unknown-horizons')
