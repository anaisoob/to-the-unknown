#!/usr/bin/env python3
"""Puts the four views a render script wrote (45.png ... 315.png in SRC) where
tools/convert_uh.py reads them, art/<folder>/<set>/idle/<rotation>/0@2x.png, without the
PNG text chunks (Blender writes the path of its scene into them):

    uv run --no-project --with pillow python -I art/install_views.py SRC art/<folder>/<set>
"""
import sys
from pathlib import Path

from PIL import Image

src, dest = Path(sys.argv[1]), Path(sys.argv[2])
for rotation in (45, 135, 225, 315):
	out = dest / 'idle' / str(rotation) / '0@2x.png'
	out.parent.mkdir(parents=True, exist_ok=True)
	Image.open(src / f'{rotation}.png').convert('RGBA').save(out, optimize=True)
	print(out)
