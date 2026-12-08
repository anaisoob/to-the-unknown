# SPDX-License-Identifier: GPL-2.0-or-later
"""Ground round a building that fades into the map's grass instead of ending in a square:
slabs where people walk, grass and weeds thinning out towards the edge of the field, bushes.
Used by the render scripts in art/ (Blender 4.5); units: half is half the field's side.
"""
import sys
from math import cos, sin
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent / "citizen-townhouses"))
import townhouses as th  # noqa: E402

GREENS = ((.060, .130, .028), (.095, .200, .042), (.140, .260, .055), (.190, .300, .075))
STREET = ((.22, .21, .19), (.27, .26, .23), (.32, .31, .28), (.25, .24, .22))


def slabs(rng, half, paved, scale=1.0, colors=STREET, name="Paving"):
	"""Slabs in rows over the field wherever paved(x, y)."""
	mesh = th.Mesh()
	rows = round(28 * half / 1.276 / scale * 1.276)
	step = 2 * half / rows
	for row in range(rows):
		bottom = -half + row * step
		left = -half
		while left < half:
			right = min(half, left + rng.uniform(.079, .163) * scale)
			if right - left > .024 * scale and paved((left + right) / 2, bottom + step / 2):
				mesh.stone(left + .004, right - .004, bottom + .003, bottom + step - .004, .009 * scale,
					rng.randrange(len(colors)), lambda a, b, c: (a, c, b - .004), rng)
			left = right
	mesh.create(name, [th.material(f"{name} {i}", c, 72) for i, c in enumerate(colors)], .003)


def grass(rng, half, free, count=26000, scale=1.0, tall_near=None, name="Grass"):
	"""Blades wherever free(x, y), thinner towards the field's edge; taller where tall_near(x, y)."""
	mesh = th.Mesh()
	for _ in range(count):
		px, py = rng.uniform(-half, half), rng.uniform(-half, half)
		if not free(px, py):
			continue
		if rng.random() > (half - max(abs(px), abs(py))) / (.3 * scale) + .1:
			continue
		h = rng.uniform(.015, .075) * scale * (1.2 if tall_near and tall_near(px, py) else .8)
		sz = rng.uniform(.006, .013) * scale
		a = rng.uniform(0, 3.14)
		ex, ey = sz * cos(a), sz * sin(a)
		mesh.face(((px - ex, py - ey, .003), (px + ex, py + ey, .003),
			(px + rng.uniform(-.02, .02) * scale, py + rng.uniform(-.02, .02) * scale, h)), rng.randrange(len(GREENS)))
	mesh.create(name, [th.material(f"{name} {i}", c) for i, c in enumerate(GREENS)])


def bushes(rng, spots, name="Bush"):
	import render as townhouse_ground  # art/citizen-townhouses/render.py
	for i, (cx, cy, size) in enumerate(spots):
		townhouse_ground.shrub(cx, cy, size, rng, f"{name} {i}")
