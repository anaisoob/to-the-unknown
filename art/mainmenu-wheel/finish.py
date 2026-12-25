#!/usr/bin/env python3
"""Puts render.py's pictures (in SRC) into this folder: wheel.png and icons/<name>.png with
icons/<name>_bw.png, its grey copy for the buttons not under the mouse (the luminance, as the
game's _bw icons), without the PNG text chunks Blender writes.

    uv run --no-project --with pillow python -I finish.py SRC
"""
import sys
from pathlib import Path

from PIL import Image

src = Path(sys.argv[1])
here = Path(__file__).resolve().parent
(here / 'icons').mkdir(exist_ok=True)
for f in sorted(src.glob('*.png')):
	im = Image.open(f).convert('RGBA')
	if f.stem == 'wheel':
		im.save(here / 'wheel.png', optimize=True)
		continue
	im.save(here / 'icons' / f.name, optimize=True)
	grey = Image.merge('RGBA', (*[im.convert('L')] * 3, im.getchannel('A')))
	grey.save(here / 'icons' / (f.stem + '_bw.png'), optimize=True)
	print(f.stem)
