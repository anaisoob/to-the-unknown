#!/usr/bin/env python3
"""Draws compass_texture.png, the compass dial that compass-BLENDER_v245.blend reads from
beside it and that the gfx repository lacks: a black wind rose of sixteen points on a light
grey face, as in the game's 48 px compass icon.

    uv run --no-project --with pillow python -I compass_texture.py OUT_DIR
"""
import math
import sys
from pathlib import Path

from PIL import Image, ImageDraw

N = 1024
SS = 2
img = Image.new('RGB', (N * SS, N * SS), (206, 205, 198))
d = ImageDraw.Draw(img)
c = N * SS / 2
for k, (r, w) in enumerate([(0.30, 0.055), (0.42, 0.075)]):  # the short points, then the long ones over them
	points = 8 if k == 0 else 8
	off = 22.5 / 2 if k == 0 else 0.0
	for i in range(points):
		a = math.radians(i * 360 / points + (off if k == 0 else 0) + (22.5 if k == 0 else 0))
		tip = (c + math.sin(a) * r * N * SS, c - math.cos(a) * r * N * SS)
		side = w * N * SS
		left = (c + math.sin(a - math.pi / 2) * side, c - math.cos(a - math.pi / 2) * side)
		right = (c + math.sin(a + math.pi / 2) * side, c - math.cos(a + math.pi / 2) * side)
		d.polygon([tip, left, (c, c), right], fill=(12, 12, 12))
d.ellipse((c - 0.06 * N * SS, c - 0.06 * N * SS, c + 0.06 * N * SS, c + 0.06 * N * SS), fill=(12, 12, 12))
Path(sys.argv[1]).mkdir(parents=True, exist_ok=True)
img.resize((N, N), Image.LANCZOS).save(Path(sys.argv[1]) / 'compass_texture.png')
