# SPDX-License-Identifier: GPL-2.0-or-later
"""Warmer looks for the Citizens' townhouses: the same houses (townhouses.py) with other roofs
and walls, so a town of Citizens is not all grey stone under grey and blue slate.

blender -b --factory-startup --disable-autoexec --python variants.py -- HOUSE GROUND ROOF WALLS OUT [WINDOWS]
HOUSE d or e, GROUND as render.py; ROOF slate, plain (flat clay tiles) or pantile (curved
clay tiles, the Merchants' roof made smaller; gable roofs only); WALLS stone, sandstone or
limewash (whitewashed rubble); WINDOWS dark (as the fork's), frames, shutters or curtains
(windows.py).
"""
import sys
from pathlib import Path
from random import Random

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent))
import render as base  # noqa: E402
import townhouses as th  # noqa: E402
import windows  # noqa: E402

CLAY = ((.185, .046, .020), (.33, .100, .041), (.42, .144, .055),
        (.37, .112, .046), (.47, .169, .067), (.30, .084, .036))
PLAIN = ((.16, .060, .030), (.30, .110, .050), (.36, .140, .065), (.27, .095, .045),
         (.40, .160, .075), (.33, .120, .055), (.24, .090, .042))
WALLS = {
	'sandstone': ((.38, .30, .20), (.45, .36, .25), (.50, .40, .27), (.36, .31, .23),
	              (.53, .43, .30), (.42, .33, .22), (.40, .35, .27)),
	'limewash': ((.56, .55, .50), (.62, .61, .56), (.66, .64, .58), (.52, .52, .49),
	             (.70, .68, .62), (.59, .57, .52), (.60, .59, .55)),
}
# STONES: the masonry's courses. "rubble" is the fork's (rows 0.079 high, stones 0.12-0.23
# long with cut corners); "blocks" larger squarer stones, "ashlar" big squared blocks laid
# in even courses with fine joints.
STONES = {
	'blocks': {'row': 0.105, 'widths': (0.15, 0.27), 'half': 0.11, 'cut': (0.12, 0.45), 'joint': 0.006},
	'ashlar': {'row': 0.13, 'widths': (0.20, 0.30), 'half': 0.15, 'cut': (0.05, 0.16), 'joint': 0.005},
}
TILE = .081 / 1.372  # the Merchants' tile, in the townhouses' units


def pantile_roof(ax, ay, eave, rise, hip, materials, rng, shift=(0, 0, 0)):
	"""The Merchants' curved clay tiles (render_hd_merchant_houses.roof_clay) on a gable roof."""
	x0, y0, z0 = shift
	tiles = [th.material(f"Fired roof clay {i}", c, 96) for i, c in enumerate(CLAY)]
	mesh = th.Mesh()
	cols = max(6, round(ay * 2 / TILE))
	rows = max(6, round(12 * rise / .54))
	s = 1 / 1.372
	for sign in (-1, 1):
		mesh.face(tuple((x0 + sign * ax * (1 - u), y0 + v * ay, z0 + eave + rise * u)
		                for u, v in ((0, -1), (0, 1), (1, 1), (1, -1))), 0)
		for row in range(rows):
			start, end = row / rows, min(.999, (row + 1.09) / rows)
			for column in range(cols):
				a = -ay + column * 2 * ay / cols
				width = 2 * ay / cols
				color = rng.randrange(1, len(tiles))
				profile = [(0.0, .003), (.23, .019), (.49, .027), (.73, .021), (.97, .003)]
				for (u, d), (v, nd) in zip(profile, profile[1:]):
					d, nd = d * s, nd * s
					mesh.face((
						(x0 + sign * ax * (1 - start), y0 + a + u * width, z0 + eave + rise * start + d + .007),
						(x0 + sign * ax * (1 - start), y0 + a + v * width, z0 + eave + rise * start + nd + .007),
						(x0 + sign * ax * (1 - end), y0 + a + v * width, z0 + eave + rise * end + nd * .61),
						(x0 + sign * ax * (1 - end), y0 + a + u * width, z0 + eave + rise * end + d * .61),
					), color)
	for col in range(cols):
		left = -ay + col * 2 * ay / cols
		right = left + 2 * ay / cols - .002
		points = ((-.03, 0), (-.018, .02), (0, .03), (.018, .02), (.03, 0))
		for (x, z), (xx, zz) in zip(points, points[1:]):
			mesh.face(((x0 + x, y0 + left, z0 + eave + rise + z), (x0 + xx, y0 + left, z0 + eave + rise + zz),
			           (x0 + xx, y0 + right, z0 + eave + rise + zz), (x0 + x, y0 + right, z0 + eave + rise + z)), 3)
	mesh.create("Curved clay tiles", tiles)


def use_stones(kind):
	"""Larger, squarer stones in the walls (th.masonry and Mesh.stone with STONES[kind])."""
	k = STONES[kind]

	def stone(self, left, right, bottom, top, depth, shade, project, rng):
		rise = min((top - bottom) / 3, (right - left) / 4)
		c = [rise * rng.uniform(*k['cut']) for _ in range(8)]
		rim = ((left + c[0], bottom), (right - c[1], bottom), (right, bottom + c[2]), (right, top - c[3]),
		       (right - c[4], top), (left + c[5], top), (left, top - c[6]), (left, bottom + c[7]))
		for i in range(len(rim)):
			u, v = rim[i]
			x, z = rim[(i + 1) % len(rim)]
			self.face((project(u, -0.025, v), project(x, -0.025, z), project(x, depth, z), project(u, depth, v)), shade)
		self.face(tuple(project(u, depth, v) for u, v in reversed(rim)), shade)

	def masonry(mesh, project, length, eave, openings, rng, shade_count, gable=0):
		row_height, joint = k['row'], k['joint']
		for row in range(int((eave + gable) / row_height) + 1):
			bottom = row * row_height + joint / 2
			top = bottom + row_height - joint
			if bottom >= eave and not gable:
				break
			half = length / 2
			if top > eave and gable:
				half *= max(0, 1 - (top - eave) / gable)
			if half < 0.02:
				continue
			top = min(top, eave + gable)
			left = -half
			for width in ([k['half']] if row % 2 else []) + [rng.uniform(*k['widths']) for _ in range(18)]:
				right = min(half, left + width)
				intervals = [(left + joint / 2, right - joint / 2)]
				for center, opening_width, low, high, _ in openings:
					if max(bottom, low) >= min(top, high):
						continue
					start, end = center - opening_width / 2, center + opening_width / 2
					intervals = [part for a, b in intervals for part in ((a, min(b, start)), (max(a, end), b))
					             if part[1] - part[0] > 0.013]
				for a, b in intervals:
					mesh.stone(a, b, bottom, top, rng.uniform(0.016, 0.030), rng.randrange(shade_count), project, rng)
				left = right
				if left >= half:
					break

	th.Mesh.stone = stone
	th.masonry = masonry


def recolour(prefix, colours):
	for mat in bpy.data.materials:
		if mat.name.startswith(prefix):
			i = int(mat.name.split()[-1].split('.')[0])
			mat.node_tree.nodes["Principled BSDF"].inputs["Base Color"].default_value = (*colours[i % len(colours)], 1)


if __name__ == "__main__":
	house, ground, roof, walls, out, *rest = sys.argv[sys.argv.index('--') + 1:]
	windows.use(rest[0] if rest else None)
	if len(rest) > 1:
		use_stones(rest[1])
	base.choice, base.ground, base.out = house.upper(), ground, Path(out)
	if roof == 'pantile':
		assert house == 'e', 'curved tiles only on the gable roof (house e)'
		th.slate_roof = pantile_roof
	original = th.house

	def styled(choice):
		original(choice)
		if roof == 'plain':
			recolour("Slate shade", PLAIN)
		if walls in WALLS:
			recolour("Weathered masonry", WALLS[walls])
		windows.finish()
	th.house = styled
	base.render()
