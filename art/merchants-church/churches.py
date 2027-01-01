# SPDX-License-Identifier: GPL-2.0-or-later
"""The Merchants' churches: town churches as Europeans built them overseas from the 1600s to the
middle of the 1700s, on the pavilion's 2x2 field, made with the parts, light and camera of the
Merchants' houses (README.md names the churches they follow).

blender -b --factory-startup --disable-autoexec --python churches.py -- CHURCH OUT [--views 45]
CHURCH one of CHURCHES or COLOURS below; OUT gets 45.png ... 315.png, 256x448.
"""
import argparse
import sys
from math import cos, pi, radians, sin, sqrt
from pathlib import Path
from random import Random

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "merchant-houses"))
import houses as h  # noqa: E402
from houses import FIELD, Mesh, create, glass_material, limestone, material, textured  # noqa: E402

WIDTH, HEIGHT = 256, 448
SIDES = ((1, 0), (0, -1), (-1, 0), (0, 1))   # +x, -y, -x, +y


def facet(nx, ny, cx, cy, out):
	"""Projection (along, depth, z) for a wall facing (nx, ny), out from (cx, cy)."""
	def project(u, d, z):
		return cx + nx * (out + d) + ny * u, cy + ny * (out + d) - nx * u, z
	return project


class Moved(Mesh):
	"""A mesh whose parts are put dx, dy away (houses.py's roofs stand in the middle)."""
	def __init__(self, mesh, dx, dy):
		self.mesh, self.dx, self.dy = mesh, dx, dy

	def face(self, points, shade):
		self.mesh.face(tuple((x + self.dx, y + self.dy, z) for x, y, z in points), shade)

	def box(self, lo, hi, shade, project=lambda x, y, z: (x, y, z)):
		self.mesh.box(lo, hi, shade, lambda u, d, z: (lambda p: (p[0] + self.dx, p[1] + self.dy, p[2]))(project(u, d, z)))


def arch(walls, trim, glass, project, u, width, low, top, ring=.034, bars=(2, 4), door=False, keystone=True, trim_shade=0):
	"""A round-headed window or door up to top in the cut (u, width, low, top): the wall's
	corners over the arch, a moulded surround with a keystone, a sill, glazing bars."""
	r, n = width / 2, 10
	spring = top - r
	pts = [(u + r * cos(pi * k / n), spring + r * sin(pi * k / n)) for k in range(n + 1)]
	for (a, za), (b, zb) in zip(pts, pts[1:]):
		if walls is not None:
			walls.face((project(a, 0, za), project(a, 0, top), project(b, 0, top), project(b, 0, zb)), 0)
		trim.face((project(a, .018, za), project(b, .018, zb), project(b, -.04, zb), project(a, -.04, za)), trim_shade)
	glass.face(tuple(project(x, -.03, z) for x, z in [(u - r, low), (u + r, low), *pts]), 1 if door else 0)
	for k in range(n):   # the surround
		a0, a1, o = pi * k / n, pi * (k + 1) / n, r + ring
		q = [(u + r * cos(a0), spring + r * sin(a0)), (u + o * cos(a0), spring + o * sin(a0)),
				(u + o * cos(a1), spring + o * sin(a1)), (u + r * cos(a1), spring + r * sin(a1))]
		trim.face(tuple(project(x, .024, z) for x, z in q), trim_shade)
		trim.face((project(q[1][0], .024, q[1][1]), project(q[1][0], -.01, q[1][1]), project(q[2][0], -.01, q[2][1]), project(q[2][0], .024, q[2][1])), trim_shade)
	for s in (-1, 1):
		a, b = sorted((u + s * r, u + s * (r + ring)))
		trim.box((a, -.03, low), (b, .024, spring), trim_shade, project)
	if keystone:
		trim.box((u - .022, 0, top - .012), (u + .022, .040, top + ring + .022), trim_shade, project)
	if door:
		trim.box((u - .005, -.03, low), (u + .005, -.018, spring), trim_shade, project)
		trim.box((u - r, -.03, spring - .01), (u + r, -.012, spring + .012), trim_shade, project)
		return
	trim.box((u - r - ring - .012, -.03, low - .035), (u + r + ring + .012, .045, low), trim_shade, project)
	cols, rows = bars
	for i in range(1, cols):
		x = u - r + width * i / cols
		z = spring + sqrt(max(0, r * r - (x - u) ** 2))
		trim.box((x - .006, -.03, low), (x + .006, -.016, z), trim_shade, project)
	for j in range(1, rows + 1):
		z = low + (spring - low) * j / rows
		trim.box((u - r, -.03, z - .005), (u + r, -.016, z + .005), trim_shade, project)


def disc(mesh, project, u, z, r, depth, shade, n=20):
	mesh.face(tuple(project(u + r * cos(2 * pi * k / n), depth, z + r * sin(2 * pi * k / n)) for k in range(n)), shade)


def ring_of(mesh, project, u, z, r0, r1, depth, shade, n=20):
	for k in range(n):
		a, b = 2 * pi * k / n, 2 * pi * (k + 1) / n
		mesh.face(tuple(project(u + r * cos(t), depth, z + r * sin(t)) for r, t in ((r0, a), (r1, a), (r1, b), (r0, b))), shade)
		mesh.face(tuple(project(u + r1 * cos(t), d, z + r1 * sin(t)) for d, t in ((depth, a), (-.01, a), (-.01, b), (depth, b))), shade)


def eightside(mesh, cx, cy, r0, z0, r1, z1, shade, n=8):
	"""A band of an eight-sided tower or spire, r: from the middle to a side."""
	k = 1 / cos(pi / n)
	ring = lambda r, z: [(cx + r * k * cos(pi / n + 2 * pi * i / n), cy + r * k * sin(pi / n + 2 * pi * i / n), z) for i in range(n)]  # noqa: E731
	a, b = ring(r0, z0), ring(r1, z1)
	for i in range(n):
		j = (i + 1) % n
		mesh.face((a[i], a[j], b[j], b[i]) if r1 > 0 else (a[i], a[j], b[i]), shade)


def vane(gold, cx, cy, z, tall=.34, cross=False):
	"""A gilded ball and a weathervane (or a cross)."""
	gold.box((cx - .009, cy - .009, z - .04), (cx + .009, cy + .009, z + tall), 0)
	eightside(gold, cx, cy, .012, z + .02, .034, z + .045, 0)
	eightside(gold, cx, cy, .034, z + .045, .034, z + .065, 0)
	eightside(gold, cx, cy, .034, z + .065, .012, z + .09, 0)
	if cross:
		gold.box((cx - .012, cy - .075, z + tall * .66), (cx + .012, cy + .075, z + tall * .66 + .028), 0)
		gold.box((cx - .012, cy - .014, z), (cx + .012, cy + .014, z + tall), 0)
		return
	flag = [(.05, .035), (.02, .075), (0, .05), (-.07, .07), (-.13, .085), (-.095, .05), (-.13, .01), (-.07, .02), (0, .02), (.02, -.005)]
	for d in (-.006, .006):  # a swallow-tailed pennant with its arrow, seen from both sides
		gold.face(tuple((cx + u * .8 + d, cy + u * .55 - d, z + tall * .62 + v) for u, v in flag), 0)


def gilding():
	g = material("Gilding", (.80, .56, .16))
	shader = g.node_tree.nodes["Principled BSDF"]
	shader.inputs["Metallic"].default_value, shader.inputs["Roughness"].default_value = .75, .38
	return g


def yard(rng, inside, distance, paths=(), bushes=(), paved_to=.15, count=26000):
	"""Slabs by the walls and along the paths, grass beyond, bushes (as houses.garden)."""
	def on_path(px, py):
		return any(x0 <= px <= x1 and y0 <= py <= y1 for x0, y0, x1, y1 in paths)

	paved = lambda px, py: distance(px, py) < paved_to or on_path(px, py)  # noqa: E731
	h.ground.slabs(rng, FIELD, lambda px, py: paved(px, py) and not inside(px, py), 1.3)
	h.ground.grass(rng, FIELD, lambda px, py: not paved(px, py) and not inside(px, py), count, 1.3,
			lambda px, py: distance(px, py) < .4)
	h.ground.bushes(rng, bushes)


def rects(*boxes):
	"""inside(px, py) and distance(px, py) for a plan of boxes (x0, y0, x1, y1)."""
	def distance(px, py):
		return min(sqrt(max(x0 - px, px - x1, 0) ** 2 + max(y0 - py, py - y1, 0) ** 2) for x0, y0, x1, y1 in boxes)
	return lambda px, py: any(x0 + .02 < px < x1 - .02 and y0 + .02 < py < y1 - .02 for x0, y0, x1, y1 in boxes), distance


# --- the churches -------------------------------------------------------------------------

def steeple(rng):
	"""An English colonial town church (Williamsburg 1715, Boston 1723, their steeples 1740 to 1769):
	a brick nave with tall round-headed windows in white surrounds under a white cornice, a
	square brick tower with a clock, and on it a white wooden lantern with a slender spire."""
	x, cy, y = .60, -.28, .84           # the nave: half its width, its middle, half its length
	eave, rise = 1.34, .66
	ty, t, tower = cy + y + .31, .36, 2.46
	walls, stone, white, glass, roofing, lead, gold = (Mesh() for _ in range(7))
	west = facet(0, 1, 0, cy, y)        # its end at the tower
	h.wall(walls, west, x - .002, 0, eave, [])
	h.gable(walls, west, lambda z: max(0, x * (1 - (z - eave) / rise)), eave, eave + rise, [])
	stone.box((-x - .01, -.02, 0), (x + .01, .028, .139), 0, west)
	for side, (nx, ny) in enumerate(SIDES[:3]):
		long_side = side != 1
		project = facet(nx, ny, 0, cy, x if long_side else y)
		half = y if long_side else x
		tall = [(c, .20, .44, 1.14) for c in (-.54, -.18, .18, .54)] if long_side else [(0, .30, .44, 1.20)]
		if not long_side:
			tall += [(s * .36, .15, .44, 1.02) for s in (-1, 1)]
		h.wall(walls, project, half, 0, eave, [(*o, 0) for o in tall])
		for c, w, lo, hi in tall:
			arch(walls, white, glass, project, c, w, lo, hi, bars=(3 if w > .18 else 2, 4))
		stone.box((-half - .015, -.02, 0), (half + .015, .028, .14), 0, project)
		if long_side:
			white.box((-half - .03, -.02, eave - .09), (half + .03, .045, eave - .03), 0, project)
			white.box((-half - .05, -.02, eave - .03), (half + .05, .085, eave + .02), 0, project)
		else:      # the gable over the altar, its white raking cornice and a round window
			h.gable(walls, project, lambda z: max(0, x * (1 - (z - eave) / rise)), eave, eave + rise, [])
			ring_of(white, project, 0, eave + .22, .09, .125, .022, 0)
			disc(glass, project, 0, eave + .22, .092, .006, 0)
			for s in (-1, 1):
				a, b = (s * (x + .07), eave - .06), (0, eave + rise + .015)
				up = .075
				white.face(tuple(project(u, .05, z) for u, z in (a, b, (b[0], b[1] + up), (a[0], a[1] + up))), 0)
				white.face(tuple(project(u, d, z) for (u, z), d in (((a[0], a[1] + up), .05), ((b[0], b[1] + up), .05), ((b[0], b[1] + up), -.03), ((a[0], a[1] + up), -.03))), 0)
				white.face(tuple(project(u, d, z) for (u, z), d in ((a, .05), (b, .05), (b, -.03), (a, -.03))), 0)
			white.box((-x - .06, -.02, eave - .09), (x + .06, .05, eave - .02), 0, project)
	h.roof(Moved(roofing, 0, cy), x, y, eave + .02, rise, over=.10, thick=.04, over_end=.02)
	h.ridge(roofing, 0, cy - y, cy + y, eave + rise + .02, 0, .028)
	# the tower
	for side, (nx, ny) in enumerate(SIDES):
		project = facet(nx, ny, 0, ty, t)
		front, back = side == 3, side == 1
		belfry = (0, .23, 1.84, 2.28)
		cut = [belfry]
		if front:
			cut += [(0, .28, .10, .66), (0, .18, .88, 1.24)]
		elif not back:
			cut += [(0, .17, .44, 1.06)]
		h.wall(walls, project, t, 0, tower, [(*o, 0) for o in cut])
		c, w, lo, hi = belfry
		arch(walls, white, lead, project, c, w, lo, hi, bars=(1, 9))  # louvres before the bells
		if front:
			arch(walls, white, glass, project, *cut[1], door=True)
			for s in (-1, 1):
				white.box((s * .21 - .025, 0, .10), (s * .21 + .025, .05, .70), 0, project)
			h.pediment(white, project, 0, .54, .70, .15, .09)
			h.door_steps(stone, project, 0, .34, 3)
			arch(walls, white, glass, project, *cut[2], bars=(2, 2))
		elif not back:
			arch(walls, white, glass, project, *cut[1], bars=(2, 3))
		if not back:       # the clock
			disc(lead, project, 0, 1.55, .115, .016, 1)
			ring_of(gold, project, 0, 1.55, .110, .138, .024, 0)
			gold.box((-.008, .016, 1.545), (.008, .026, 1.64), 0, project)
			gold.box((0, .016, 1.543), (.065, .026, 1.559), 0, project)
		stone.box((-t - .015, -.02, 0), (t + .015, .028, .14), 0, project)
		for zz in (.76, 1.30, 1.74):
			white.box((-t - .02, -.02, zz), (t + .02, .03, zz + .04), 0, project)
		white.box((-t - .03, -.03, tower - .06), (t + .03, .045, tower), 0, project)
		white.box((-t - .06, -.03, tower), (t + .06, .085, tower + .045), 0, project)
		for k in range(13):    # the balustrade round the lantern
			u = (-t + .02) + (2 * t - .04) * k / 12
			white.box((u - .008, -.02, tower + .045), (u + .008, -.004, tower + .17), 0, project)
		white.box((-t + .01, -.03, tower + .17), (t - .01, .004, tower + .195), 0, project)
	for sx in (-1, 1):
		for sy in (-1, 1):
			white.box((sx * t - .035, ty + sy * t - .035, tower + .045), (sx * t + .035, ty + sy * t + .035, tower + .23), 0)
			eightside(gold, sx * t, ty + sy * t, .028, tower + .23, .034, tower + .26, 0)
			eightside(gold, sx * t, ty + sy * t, .034, tower + .26, 0, tower + .31, 0)
	# the lantern: eight sides, an arch in each, a bell-shaped foot to the spire
	z = tower + .045
	r = .235
	for i in range(8):
		a = pi / 4 * i
		project = facet(cos(a), sin(a), 0, ty, r)
		half = r * sin(pi / 8) / cos(pi / 8)
		h.wall(white, project, half + .002, z, z + .52, [(0, .105, z + .10, z + .42, 0)], depth=.03)
		arch(white, white, lead, project, 0, .105, z + .10, z + .42, ring=.012, bars=(1, 7), keystone=False)
	eightside(white, 0, ty, r + .05, z + .52, r + .05, z + .56, 0)
	eightside(white, 0, ty, r, z + .50, r + .05, z + .52, 0)
	eightside(roofing, 0, ty, r + .05, z + .56, .17, z + .68, 0)
	eightside(roofing, 0, ty, .17, z + .68, 0, z + 1.84, 0)
	vane(gold, 0, ty, z + 1.82)
	create(walls, "Walls", [textured("Brick", "red_brick_03", (1.55, .86, .66))], uv=True)
	create(stone, "Stone", [limestone("Stone", (.85, .82, .75))], .003, uv=True)
	create(white, "White woodwork", [material("White paint", (.78, .77, .72), 60)], .002)
	create(glass, "Glass and doors", [glass_material("Glass"), material("Door", (.055, .10, .075), 60)])
	create(lead, "Louvres and clock", [material("Louvres", (.16, .17, .16), 60), material("Clock", (.035, .05, .09), 40)])
	create(roofing, "Roof", [textured("Roof", "roof_slates_02", (.55, .58, .64), rough=.6, scale=.7), h.FASCIA()], uv=True)
	create(gold, "Gilding", [gilding()])
	inside, distance = rects((-x, cy - y, x, cy + y), (-t, ty - t, t, ty + t))
	yard(rng, inside, distance, paths=((-.16, ty + t, .16, FIELD),), bushes=((-1.02, 1.0, .14), (1.0, 1.02, .13), (1.05, -1.05, .12), (-1.05, -1.0, .13)))


def dutch(rng):
	"""A Dutch church of the colonies after the one of Sleepy Hollow (New York, 1685 to 1699): walls
	of field stone, a gambrel roof whose lowest part flares out like a bell, and on its ridge at the
	entrance's end an open wooden belfry of eight sides with a weathervane, instead of a tower."""
	x, y = .68, .98
	eave, rise = 1.34, 1.04
	profile = ((0, 1.0), (.33, .80), (.60, .20), (.68, .065), (.77, -.005))   # out from the ridge, up from the eave
	walls, stone, white, glass, roofing, timber, lead, gold = (Mesh() for _ in range(8))

	def half_at(z):     # the gable's half width under the roof
		v = (z - eave) / rise + .025
		for (a, za), (b, zb) in zip(profile, profile[1:]):
			if zb <= v <= za:
				return min(x, a + (b - a) * (za - v) / (za - zb))
		return 0 if v > 1 else x

	for side, (nx, ny) in enumerate(SIDES):
		long_side = side % 2 == 0
		project = facet(nx, ny, 0, 0, x if long_side else y)
		half = y if long_side else x
		cut = [(c, .24, .38, 1.16) for c in (-.60, -.20, .20, .60)] if long_side else \
			[(s * .40, .18, .38, 1.10) for s in (-1, 1)] + [(0, .30, .06, .78) if side == 3 else (0, .28, .38, 1.22)]
		h.wall(walls, project, half, 0, eave, [(*o, 0) for o in cut])
		for c, w, lo, hi in cut:
			arch(walls, white, glass, project, c, w, lo, hi, bars=(3, 4), door=lo < .1)
		stone.box((-half - .02, -.02, 0), (half + .02, .03, .11), 0, project)
		h.quoins(stone, project, half, eave - .06, size=.08, shade=1)
		if long_side:
			white.box((-half - .01, -.02, eave - .07), (half + .01, .05, eave - .01), 0, project)
			continue
		if side == 3:
			h.door_steps(stone, project, 0, .36, 2)
			h.pediment(white, project, 0, .46, .84, .15, .06)
		h.gable(walls, project, half_at, eave, eave + rise, [])
		ring_of(white, project, 0, eave + .42, .11, .145, .022, 0)
		disc(glass, project, 0, eave + .42, .112, .006, 0)
		for s in (-1, 1):       # the barge boards along the roof's edge
			for (a, za), (b, zb) in zip(profile[:-1], profile[1:]):
				white.face(tuple(project(s * u, .062, eave + rise * v - d) for u, v, d in ((a, za, .0), (b, zb, .0), (b, zb, .065), (a, za, .065))), 0)
	for s in (-1, 1):
		for (a, za), (b, zb) in zip(profile, profile[1:]):
			top = [(s * a, -s * (y + .06), eave + rise * za), (s * b, -s * (y + .06), eave + rise * zb),
					(s * b, s * (y + .06), eave + rise * zb), (s * a, s * (y + .06), eave + rise * za)]
			roofing.face(tuple(top), 0)
			roofing.face(tuple((px, py, z - .04) for px, py, z in reversed(top)), 1)
		b, zb = profile[-1]
		roofing.box((min(s * b, s * (b - .01)), -y - .06, eave + rise * zb - .04), (max(s * b, s * (b - .01)), y + .06, eave + rise * zb - .001), 1)
	h.ridge(roofing, 0, -y - .05, y + .05, eave + rise, 0, .03)
	# the lantern on the ridge, over the entrance's end
	cy, z, r = .60, eave + rise - .22, .235
	for i in range(8):
		a = pi / 8 + pi / 4 * i
		px, py = r / cos(pi / 8) * cos(a), r / cos(pi / 8) * sin(a)
		timber.box((px - .020, cy + py - .020, z + .30), (px + .020, cy + py + .020, z + .78), 0)
		project = facet(cos(a + pi / 8), sin(a + pi / 8), 0, cy, r)
		half = r * sin(pi / 8) / cos(pi / 8)
		timber.box((-half, -.012, z + .30), (half, .004, z + .44), 0, project)
		n = 6
		for k in range(n):   # arched heads between the posts
			a0, a1 = pi * k / n, pi * (k + 1) / n
			timber.face(tuple(project(u, 0, v) for u, v in ((half * cos(a0), z + .70 + .07 * sin(a0)), (half * cos(a0), z + .80), (half * cos(a1), z + .80), (half * cos(a1), z + .70 + .07 * sin(a1)))), 0)
	eightside(timber, 0, cy, r + .02, z, r + .02, z + .30, 0)
	eightside(timber, 0, cy, r + .05, z + .78, r + .05, z + .82, 0)
	eightside(lead, 0, cy, r + .05, z + .82, .235, z + .90, 0)
	eightside(lead, 0, cy, .235, z + .90, .195, z + 1.04, 0)
	eightside(lead, 0, cy, .195, z + 1.04, .07, z + 1.20, 0)
	eightside(lead, 0, cy, .07, z + 1.20, 0, z + 1.50, 0)
	eightside(gold, 0, cy, .05, z + .46, .10, z + .48, 0)       # the bell
	eightside(gold, 0, cy, .10, z + .48, .055, z + .62, 0)
	vane(gold, 0, cy, z + 1.48)
	create(walls, "Walls", [textured("Field stone", "plastered_stone_wall", (3.3, 2.9, 2.35), scale=.8)], uv=True)
	create(white, "White woodwork", [material("White paint", (.76, .74, .68), 60)], .002)
	create(stone, "Stone", [limestone("Plinth", (.75, .72, .66)), limestone("Sandstone", (1.08, 1.02, .92))], .003, uv=True)
	create(glass, "Glass and doors", [glass_material("Glass"), material("Door", (.10, .16, .09), 60)])
	create(timber, "Lantern", [material("Lantern paint", (.74, .72, .64), 60)], .002)
	create(lead, "Lead", [material("Lead", (.26, .30, .33), 70)])
	create(roofing, "Roof", [textured("Roof", "weathered_plank_siding", (1.05, .84, .68), rough=.85, scale=.35), h.FASCIA()], uv=True)
	create(gold, "Gilding", [gilding()])
	inside, distance = rects((-x, -y, x, y))
	yard(rng, inside, distance, paths=((-.16, y, .16, FIELD),), bushes=((-1.0, 1.05, .14), (1.0, 1.05, .13), (1.05, -1.0, .13), (-1.05, -.9, .14)))


def spanish(rng):
	"""A Spanish colonial town church (Havana, Coamo on Puerto Rico, 1600s and 1700s): limewashed
	walls with corners of dark stone, a curved gable over a carved doorway, a square bell tower
	beside it with a small tiled dome, low roofs of curved tiles."""
	x, cy, y = .50, .06, .98
	eave, rise = 1.32, .34
	tx, ty, t, tower = -x - .17, cy - y + .262, .31, 2.72
	walls, stone, white, glass, roofing, timber, gold, dark = (Mesh() for _ in range(8))
	for side, (nx, ny) in enumerate(SIDES):
		long_side = side % 2 == 0
		project = facet(nx, ny, 0, cy, x if long_side else y)
		half = y if long_side else x
		cut = [(c, .17, .66, 1.08) for c in (-.58, -.08, .42)] if long_side else [(0, .28, .06, .68)] if side == 1 else [(0, .17, .66, 1.06)]
		h.wall(walls, project, half, 0, eave, [(*o, 0) for o in cut])
		for c, w, lo, hi in cut:
			arch(walls, stone, glass, project, c, w, lo, hi, bars=(3, 3), door=lo < .1)
		stone.box((-half - .012, -.02, 0), (half + .012, .024, .12), 0, project)
		h.quoins(stone, project, half, eave - .10, size=.08)
		if long_side:
			white.box((-half - .03, -.02, eave - .05), (half + .03, .05, eave + .01), 0, project)
			for c in (-.33, .17, .67):    # thick buttresses, as against earthquakes
				walls.box((c - .05, 0, 0), (c + .05, .09, eave - .36), 0, project)
				walls.face((project(c - .05, .09, eave - .36), project(c + .05, .09, eave - .36), project(c + .05, 0, eave - .24), project(c - .05, 0, eave - .24)), 0)
				for s in (-1, 1):
					walls.face((project(c + s * .05, .09, eave - .36), project(c + s * .05, 0, eave - .24), project(c + s * .05, 0, eave - .36)), 0)
			continue
		if side == 3:
			h.gable(walls, project, lambda z: max(0, x * (1 - (z - eave) / rise)), eave, eave + rise, [])
			continue
		# the front: a doorway with columns and a niche over it, the curved gable with its cornice
		for s in (-1, 1):
			stone.box((s * .215 - .03, 0, .06), (s * .215 + .03, .07, .78), 0, project)
		stone.box((-.28, 0, .78), (.28, .085, .84), 0, project)
		stone.box((-.13, 0, .84), (.13, .05, 1.20), 0, project)
		dark.box((-.065, .04, .90), (.065, .054, 1.10), 0, project)
		stone.box((-.17, 0, 1.20), (.17, .07, 1.24), 0, project)
		h.door_steps(stone, project, 0, .34, 2)
		stone.box((-half - .02, -.02, eave - .05), (half + .02, .06, eave + .01), 0, project)

		def width(z):   # shoulders, a hollow curve, a round head
			v = (z - eave) / .82
			if v < .16:
				return half + .01
			if v < .55:
				return .30 + (half - .30) * (1 - (v - .16) / .39) ** 2.2
			return .30 * sqrt(max(0, 1 - ((v - .55) / .45) ** 2))
		h.gable(walls, project, width, eave, eave + .82, [], depth=.10)
		edge = [(width(min(eave + .82 * k / 60, eave + .8199)) if k < 60 else 0, eave + .82 * k / 60) for k in range(61)]
		for (a, za), (b, zb) in zip(edge, edge[1:]):      # its stone edge
			for s in (-1, 1):
				outer, inner = ((a + .03, za + .028), (b + .03 * (b > 0), zb + .028)), ((max(0, b - .025), zb), (max(0, a - .025), za))
				stone.face(tuple(project(s * u, .035, v) for u, v in (*outer, *inner)), 0)
				stone.face(tuple(project(s * u, d, v) for (u, v), d in ((outer[0], .035), (outer[1], .035), (outer[1], -.12), (outer[0], -.12))), 0)
				stone.face(tuple(project(s * u, d, v) for (u, v), d in ((inner[0], .035), (inner[1], .035), (inner[1], 0), (inner[0], 0))), 0)
		ring_of(stone, project, 0, eave + .32, .09, .13, .03, 0)
		disc(glass, project, 0, eave + .32, .092, .008, 0)
		gold.box((-.012, -.05, eave + .84), (.012, -.03, eave + 1.06), 0, project)
		gold.box((-.055, -.05, eave + .96), (.055, -.03, eave + .985), 0, project)
	h.roof(Moved(roofing, 0, cy + .03), x, y - .06, eave + .01, rise, over=.10, thick=.04, over_end=.06)
	h.ridge(roofing, 0, cy - y + .08, cy + y + .06, eave + rise + .01, 0, .03)
	# the bell tower at the front's other corner
	for side, (nx, ny) in enumerate(SIDES):
		project = facet(nx, ny, tx, ty, t)
		bells = [(0, .24, 2.16, 2.56)]
		cut = bells + ([(0, .10, .80, 1.06), (0, .10, 1.52, 1.78)] if side in (1, 2) else [])
		h.wall(walls, project, t, 0, tower, [(*o, 0) for o in cut])
		for c, w, lo, hi in cut:
			arch(walls, stone, dark, project, c, w, lo, hi, bars=(1, 0))
		eightside(gold, *project(0, .0, 0)[:2], .062, 2.32, .028, 2.46, 0)
		stone.box((-t - .012, -.02, 0), (t + .012, .024, .12), 0, project)
		h.quoins(stone, project, t, 1.96, size=.08)
		stone.box((-t - .02, -.03, 1.24), (t + .02, .035, 1.28), 0, project)
		stone.box((-t - .03, -.03, 2.00), (t + .03, .05, 2.06), 0, project)
		stone.box((-t - .04, -.03, tower - .04), (t + .04, .07, tower + .03), 0, project)
	for sx in (-1, 1):
		for sy in (-1, 1):
			stone.box((tx + sx * t - .03, ty + sy * t - .03, tower + .03), (tx + sx * t + .03, ty + sy * t + .03, tower + .13), 0)
			eightside(stone, tx + sx * t, ty + sy * t, .03, tower + .13, 0, tower + .24, 0)
	eightside(walls, tx, ty, .25, tower + .03, .25, tower + .13, 0)
	last = (.27, tower + .13)
	for k in range(1, 9):       # the dome, of tiles
		a = pi / 2 * k / 8
		now = (.27 * cos(a) if k < 8 else 0, tower + .13 + .30 * sin(a))
		eightside(roofing, tx, ty, last[0], last[1], now[0], now[1], 0)
		last = now
	vane(gold, tx, ty, tower + .42, .30, cross=True)
	create(walls, "Walls", [textured("Lime", "plastered_wall_02", (1.10, 1.02, .88))], uv=True)
	create(stone, "Stone", [limestone("Stone", (.56, .50, .44))], .003, uv=True)
	create(white, "Cornice", [material("Lime white", (.74, .70, .62), 55)], .002)
	create(glass, "Glass and doors", [glass_material("Glass"), material("Door", (.13, .062, .028), 60)])
	create(dark, "Openings", [material("Shade", (.045, .04, .04)), material("Shade 2", (.045, .04, .04))])
	create(timber, "Woodwork", [material("Woodwork", (.13, .06, .026), 60)])
	create(roofing, "Roof", [textured("Curved tiles", "clay_roof_tiles_02", (.95, .62, .48), rough=.85, scale=1.4), h.FASCIA()], uv=True)
	create(gold, "Gilding", [gilding()])
	inside, distance = rects((-x, cy - y, x, cy + y), (tx - t, ty - t, tx + t, ty + t))
	yard(rng, inside, distance, paths=((-.16, -FIELD, .16, cy - y),), bushes=((1.0, -1.0, .13), (-1.0, .95, .15), (1.02, 1.0, .13)))


CHURCHES = {"steeple": steeple, "dutch": dutch, "spanish": spanish}
COLOURS = {   # as houses.VARIANTS
	"steeple_cream": ("steeple", {"Brick": ("plastered_wall_02", (1.12, 1.04, .88), 1.0), "Roof": ("roof_slates_02", (.55, .45, .36), .55)}),
	"dutch_lime": ("dutch", {"Field stone": ("plastered_wall_02", (1.08, 1.02, .90), 1.0), "Roof": ("clay_roof_tiles_02", (.95, .62, .52), 1.7)}),
	"spanish_ochre": ("spanish", {"Lime": ("plastered_wall_02", (1.12, .84, .50), 1.0)}),
}


def main():
	parser = argparse.ArgumentParser(description=__doc__)
	parser.add_argument("church", choices=sorted([*CHURCHES, *COLOURS]))
	parser.add_argument("out", type=Path)
	parser.add_argument("--views", type=int, nargs="*", default=list(h.HEADINGS))
	args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
	church, paint = COLOURS.get(args.church, (args.church, {}))
	scene = h.build_scene("georgian")   # the light, the camera and the settings of the houses ...
	for obj in [o for o in bpy.data.objects if o.type == "MESH"]:
		bpy.data.objects.remove(obj)
	for mat in list(bpy.data.materials):
		bpy.data.materials.remove(mat)
	h.PAINT.clear()
	h.PAINT.update(paint)
	CHURCHES[church](Random(4411))
	scene.render.resolution_x, scene.render.resolution_y = WIDTH, HEIGHT   # ... on a taller picture
	camera = scene.camera.data
	camera.ortho_scale = 3.61 * HEIGHT / WIDTH
	camera.shift_y = (HEIGHT / 2 - WIDTH / 4) / HEIGHT
	args.out.mkdir(parents=True, exist_ok=True)
	for index, angle in enumerate(h.HEADINGS):
		if angle in args.views:
			h.estates.position(scene.camera, -45 - 90 * index)
			scene.render.filepath = str((args.out / f"{angle}.png").resolve())
			bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
	main()
