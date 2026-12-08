# SPDX-License-Identifier: GPL-2.0-or-later
"""The Merchants' church: a gothic town church (buttressed nave, a choir of half an octagon,
a west tower with a portal and a rose window, pinnacles and a tall slate spire), built stone
by stone and slate by slate like the townhouses (art/citizen-townhouses).

blender -b --factory-startup --disable-autoexec --python render.py -- OUT [GROUND]

Units and camera are the Merchants' houses' (3.61 units across 256 px, the 2x2 field is
+-1.276); OUT gets 45.png ... 315.png, 256x448, the ground's middle at (128, 384).
"""
import sys
from math import cos, pi, radians, sin, sqrt, tan
from pathlib import Path
from random import Random

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "citizen-townhouses"))
import townhouses as th  # noqa: E402

WIDTH, HEIGHT = 256, 448
HALF = 1.276

# plan: the nave along y, the tower at +y, the choir at -y
NX = .52            # half the nave's width
YN = .42            # the nave's end at the tower
YS = -.52           # the centre of the choir's octagon
T = tan(pi / 8)
EAVE, RISE = 2.0, 1.05
TX, TY, TH = .36, YN + .36, 2.95   # tower half width, centre, height
SPIRE = 1.65


def ashlar(mesh, project, length, top, openings, rng, shades, gable=0, bottom=0.0, row=.10):
	"""Courses of dressed stone over a wall face, left out where openings are."""
	z = bottom
	k = 0
	while z < top + gable - .01:
		lo, hi = z + .004, min(z + row - .006, top + gable)
		half = length / 2
		if hi > top and gable:
			half *= max(0, 1 - (hi - top) / gable)
		if half > .03:
			left = -half + (.0 if k % 2 else -.09)
			while left < half:
				right = min(half, left + rng.uniform(.17, .27))
				parts = [(max(left, -half) + .004, right - .004)]
				for c, w, a, b in openings:
					if max(lo, a) >= min(hi, b):
						continue
					s, e = c - w / 2, c + w / 2
					parts = [p for x0, x1 in parts for p in ((x0, min(x1, s)), (max(x0, e), x1)) if p[1] - p[0] > .02]
				for x0, x1 in parts:
					mesh.stone(x0, x1, lo, hi, rng.uniform(.006, .014), rng.randrange(shades), project, rng)
				left = right
		z += row
		k += 1


def prism(mesh, outline, front, back, shade, project):
	mesh.face(tuple(project(h, front, z) for h, z in outline), shade)
	mesh.face(tuple(project(h, back, z) for h, z in reversed(outline)), shade)
	for i in range(len(outline)):
		(h0, z0), (h1, z1) = outline[i], outline[(i + 1) % len(outline)]
		mesh.face((project(h0, back, z0), project(h1, back, z1), project(h1, front, z1), project(h0, front, z0)), shade)


def pointed(h, r, spring, n=6):
	left = [(h + r - 2 * r * cos(a), spring + 2 * r * sin(a)) for a in [i * (pi / 3) / n for i in range(n + 1)]]
	right = [(h - r + 2 * r * cos(a), spring + 2 * r * sin(a)) for a in [i * (pi / 3) / n for i in range(n, -1, -1)]]
	return left + right[1:]


def lancet(trim, glass, project, h, width, low, high, lights=2, depth=.05):
	"""A pointed window, its stone frame and arch; lights > 1: mullions."""
	r = width / 2
	spring = high - r * sqrt(3)
	arc = pointed(h, r, spring)
	glass.face(tuple(project(x, -depth, z) for x, z in reversed([(h - r, low)] + arc[1:-1] + [(h + r, low)])), 0)
	a, b = h - r, h + r
	half = len(arc) // 2
	# reveals: the wall's thickness round the opening
	outline = [(a, low)] + arc + [(b, low)]
	for (h0, z0), (h1, z1) in zip(outline, outline[1:]):
		trim.face((project(h0, -depth, z0), project(h1, -depth, z1), project(h1, .0, z1), project(h0, .0, z0)), 0)
	# the filled corners of the rectangular hole, round the arch
	trim.face(tuple(project(x, .0, z) for x, z in [(a - .03, spring), (a - .03, high + .03)] + arc[:half + 1][::-1]), 0)
	trim.face(tuple(project(x, .0, z) for x, z in arc[half:][::-1] + [(b + .03, high + .03), (b + .03, spring)])[::-1], 0)
	ring = pointed(h, r + .035, spring)
	for i in range(len(arc) - 1):
		prism(trim, [arc[i], ring[i], ring[i + 1], arc[i + 1]][::-1], .025, -.01, 1, project)
	for x in (a, b):
		lo, hi = sorted((x, x + (.035 if x > h else -.035)))
		trim.box((lo, -.01, low), (hi, .025, spring), 1, project)
	trim.box((a - .045, -.02, low - .035), (b + .045, .05, low + .004), 0, project)
	for i in range(1, lights):
		u = a + width * i / lights
		trim.box((u - .009, -depth, low), (u + .009, -depth + .02, high - .04), 1, project)
	if lights > 1:  # a small round light in the head
		cz = spring + r * .55
		rr = r * .32
		trim.face(tuple(project(h + rr * cos(2 * pi * i / 12), -depth + .021, cz + rr * sin(2 * pi * i / 12)) for i in range(12)), 1)
		glass.face(tuple(project(h + rr * .7 * cos(2 * pi * i / 12), -depth + .022, cz + rr * .7 * sin(2 * pi * i / 12)) for i in range(12)), 0)


def rose(trim, glass, project, h, cz, r):
	glass.face(tuple(project(h + r * cos(2 * pi * i / 24), -.03, cz + r * sin(2 * pi * i / 24)) for i in range(24))[::-1], 0)
	ring = r + .045
	for i in range(16):
		a0, a1 = 2 * pi * i / 16 + .01, 2 * pi * (i + 1) / 16 - .01
		prism(trim, [(h + r * cos(a0), cz + r * sin(a0)), (h + r * cos(a1), cz + r * sin(a1)),
			(h + ring * cos(a1), cz + ring * sin(a1)), (h + ring * cos(a0), cz + ring * sin(a0))], .03, -.03, 1, project)
	for i in range(6):  # spokes
		a = pi * i / 6
		u, v = cos(a), sin(a)
		w = .009
		trim.face((project(h - r * u - w * v, -.02, cz - r * v + w * u), project(h + r * u - w * v, -.02, cz + r * v + w * u),
			project(h + r * u + w * v, -.02, cz + r * v - w * u), project(h - r * u + w * v, -.02, cz - r * v - w * u)), 1)
	rr = r * .25
	trim.face(tuple(project(h + rr * cos(2 * pi * i / 12), -.018, cz + rr * sin(2 * pi * i / 12)) for i in range(12)), 1)


def portal(trim, wood, project, h, width, height):
	"""A pointed door in three stepped orders."""
	r = width / 2
	spring = height - r * sqrt(3)
	door = [(h - r, 0)] + pointed(h, r, spring)[1:-1] + [(h + r, 0)]
	wood.face(tuple(project(x, -.07, z) for x, z in reversed(door)), 0)
	for k in range(3):
		rin, rout = r + .035 * k, r + .035 * (k + 1)
		inner = pointed(h, rin, spring)
		outer = pointed(h, rout, spring)
		d = -.07 + .028 * (k + 1)
		for i in range(len(inner) - 1):
			prism(trim, [inner[i], outer[i], outer[i + 1], inner[i + 1]][::-1], d, d - .028, k % 2, project)
		for s in (-1, 1):
			lo, hi = sorted((h + s * rin, h + s * rout))
			trim.box((lo, d - .028, 0), (hi, d, spring), k % 2, project)
	gab = r + .14
	top = spring + 2 * gab * sin(pi / 3) + .05
	trim.face(tuple(project(x, .03, z) for x, z in ((h - gab, spring + .25), (h + gab, spring + .25), (h, top)))[::-1], 0)


def slated(mesh, A, B, C, D, rng, shades, rows=None, size=.085):
	"""Slates in courses over the quad A B (eave) C D (top); D = C makes a triangle."""
	def lerp(p, q, t):
		return tuple(a + (b - a) * t for a, b in zip(p, q))
	n = rows or max(4, round(sqrt(sum((a - b) ** 2 for a, b in zip(A, D))) / .07))
	mesh.face((A, B, C, D) if C != D else (A, B, C), 0)
	for r in range(n):
		u0, u1 = r / n, min(.999, (r + 1.2) / n)
		left0, right0 = lerp(A, D, u0), lerp(B, C, u0)
		width = sqrt(sum((a - b) ** 2 for a, b in zip(left0, right0)))
		cols = max(1, round(width / size))
		edges = [0] + [(i + .45 * (r % 2)) / cols for i in range(1, cols)] + [1]
		for v0, v1 in zip(edges, edges[1:]):
			lift = rng.uniform(.006, .012)
			pts = []
			for u, v in ((u0, v0 + .004), (u0, v1 - .004), (u1, v1 - .004), (u1, v0 + .004)):
				p = lerp(lerp(A, D, u), lerp(B, C, u), v)
				pts.append((p[0], p[1], p[2] + lift + (.008 if u == u0 else 0)))
			mesh.face(pts, rng.randrange(1, shades))


def facet(nx, ny, cx, cy, apothem):
	"""Projection (h, depth, z) for a wall facing (nx, ny) at apothem from (cx, cy)."""
	tx, ty = ny, -nx

	def project(h, d, z):
		return cx + nx * (apothem + d) + tx * h, cy + ny * (apothem + d) + ty * h, z
	return project


def buttress(trim, project, h, top, steps=((.22, .0, .8), (.16, .8, 1.45), (.10, 1.45, None))):
	"""A stepped buttress against a wall at h, each step with a sloped stone cap."""
	for out, z0, z1 in steps:
		z1 = top if z1 is None else z1
		trim.box((h - .055, -.01, z0), (h + .055, out, z1), 0, project)
		trim.face((project(h - .062, out + .015, z1), project(h + .062, out + .015, z1),
			project(h + .062, .0, z1 + out * .9), project(h - .062, .0, z1 + out * .9)), 1)
		for s in (-1, 1):
			trim.face((project(h + s * .062, out + .015, z1), project(h + s * .062, .0, z1 + out * .9),
				project(h + s * .062, .0, z1))[::s], 1)


def pinnacle(trim, roof, x, y, z, w, tall, rng, shades):
	trim.box((x - w, y - w, z), (x + w, y + w, z + tall * .45), 0)
	pts = [(x - w - .01, y - w - .01), (x + w + .01, y - w - .01), (x + w + .01, y + w + .01), (x - w - .01, y + w + .01)]
	apex = (x, y, z + tall)
	for i in range(4):
		(ax, ay), (bx, by) = pts[i], pts[(i + 1) % 4]
		slated(roof, (ax, ay, z + tall * .45), (bx, by, z + tall * .45), apex, apex, rng, shades, rows=3, size=.04)


def church(rng):
	stone_colors = ((.50, .45, .36), (.56, .50, .40), (.60, .54, .43), (.47, .43, .35), (.64, .58, .47), (.53, .48, .38))
	stones = [th.material(f"Dressed limestone {i}", c, 82) for i, c in enumerate(stone_colors)]
	trims = [th.material("Moulded limestone", (.62, .57, .46), 65), th.material("Moulded limestone, lit", (.68, .62, .50), 65)]
	slates = [th.material(f"Slate {i}", c, 100) for i, c in enumerate((
		(.145, .156, .170), (.206, .224, .236), (.235, .253, .269), (.268, .282, .291),
		(.197, .214, .226), (.219, .236, .251), (.248, .263, .286)))]
	wall, trim, glass, wood, roof, core = (th.Mesh() for _ in range(6))
	shades = len(stones)

	def walls(project, length, top, openings, gable=0, base=True):
		ashlar(wall, project, length, top, [(c, w + .08, a, b + .05) for c, w, a, b, *_ in openings], rng, shades, gable)
		trim.box((-length / 2 - .01, -.02, top - .04), (length / 2 + .01, .05, top + .015), 0, project)  # cornice
		if base:
			trim.box((-length / 2 - .01, -.015, 0), (length / 2 + .01, .05, .16), 0, project)  # plinth

	# --- nave: straight sides from the tower to the choir
	y0 = YS - NX * T
	length = YN - y0
	mid = (YN + y0) / 2
	core.box((-NX + .08, y0, 0), (NX - .08, YN, EAVE - .01), 0)
	ws = [-.34, 0.0, .34]
	for side in (0, 2):
		project = facet(1 if side == 0 else -1, 0, 0, mid, NX)
		ops = [(h, .2, .55, 1.75) for h in ws]
		walls(project, length, EAVE, ops)
		for h in ws:
			lancet(trim, glass, project, h, .2, .55, 1.75)
		for h in (-.17, .17, length / 2 - .02):
			buttress(trim, project, h, EAVE - .15)
	# the nave's gable at the tower (above the tower's sides)
	project = facet(0, 1, 0, YN, 0)
	ashlar(wall, project, 2 * NX, EAVE, [], rng, shades, RISE - .03, bottom=EAVE)
	core.face(((-NX, YN - .01, EAVE), (NX, YN - .01, EAVE), (0, YN - .01, EAVE + RISE)), 0)
	# --- the choir: three faces of an octagon round (0, YS)
	side = 2 * NX * T
	for k, a in enumerate((-pi / 4, -pi / 2, -3 * pi / 4)):
		project = facet(cos(a), sin(a), 0, YS, NX)
		walls(project, side, EAVE, [(0, .17, .62, 1.70)])
		lancet(trim, glass, project, 0, .17, .62, 1.70)
	core.face(tuple((NX / cos(pi / 8) * .85 * cos(a), YS + NX / cos(pi / 8) * .85 * sin(a), 0)
		for a in [-pi / 8 - pi / 4 * i for i in range(5)]) + ((0, YS, 0),), 0)
	for a in (-pi / 8 - pi / 4 * i for i in range(4)):  # core walls behind the stones
		r = (NX - .08) / cos(pi / 8)
		p0 = (r * cos(a), YS + r * sin(a))
		p1 = (r * cos(a - pi / 4), YS + r * sin(a - pi / 4))
		core.face(((*p0, 0), (*p1, 0), (*p1, EAVE - .01), (*p0, EAVE - .01)), 0)
	for a in (-3 * pi / 8, -5 * pi / 8):  # buttresses at the choir's corners
		project = facet(cos(a), sin(a), 0, YS, NX / cos(pi / 8) - .04)
		buttress(trim, project, 0, EAVE - .15)
	# --- roofs: the nave's two slopes, hipped round the choir
	over = .07
	drop = over * RISE / NX
	ez = EAVE - drop
	ridge0, ridge1 = (0, YS, EAVE + RISE), (0, YN + .02, EAVE + RISE)
	R = (NX + over) / cos(pi / 8)
	ring = [(R * cos(a), YS + R * sin(a), ez) for a in (-pi / 8 - pi / 4 * i for i in range(4))]
	slated(roof, (NX + over, YS - (NX + over) * T, ez), (NX + over, YN + .02, ez), ridge1, ridge0, rng, len(slates))
	slated(roof, (-NX - over, YN + .02, ez), (-NX - over, YS - (NX + over) * T, ez), ridge0, ridge1, rng, len(slates))
	for p, q in zip(ring, ring[1:]):
		slated(roof, q, p, ridge0, ridge0, rng, len(slates))
	for i in range(16):  # ridge tiles
		y = YS + (YN - YS) * i / 16
		roof.box((-.03, y, EAVE + RISE - .01), (.03, y + (YN - YS) / 16 - .004, EAVE + RISE + .025), 0)

	# --- the tower
	core.box((-TX + .11, TY - TX + .11, 0), (TX - .11, TY + TX - .11, TH), 0)
	belfry = [(-.09, .11, 2.15, 2.72), (.09, .11, 2.15, 2.72)]
	for k in range(4):
		a = -k * pi / 2
		project = facet(cos(a), sin(a), 0, TY, TX)
		ops = list(belfry)
		if k == 3:  # the west front, at +y: portal and rose
			ops += [(0, .30, 0, .82), (0, .30, 1.0, 1.38)]
		elif k != 1:
			ops += [(0, .09, 1.15, 1.55)]
		if k == 1:  # against the nave: only above its roof
			ashlar(wall, project, 2 * TX, TH, [(c, w + .08, lo, hi + .05) for c, w, lo, hi in belfry], rng, shades, 0,
				bottom=EAVE + RISE - .1)
		else:
			walls(project, 2 * TX, TH, ops)
		for h, w, lo, hi in belfry:
			lancet(trim, glass, project, h, w, lo, hi, lights=1, depth=.09)
		if k == 3:
			portal(trim, wood, project, 0, .24, .78)
			rose(trim, glass, project, 0, 1.19, .14)
		elif k != 1:
			lancet(trim, glass, project, 0, .09, 1.15, 1.55, lights=1)
		trim.box((-TX - .02, -.03, 1.88), (TX + .02, .055, 1.93), 1, project)  # string course
		trim.box((-TX - .04, -.04, TH - .02), (TX + .04, .07, TH + .07), 1, project)  # crown
		if k != 1:
			for s in (-1, 1):  # corner buttresses
				buttress(trim, project, s * (TX - .055), 1.80, ((.16, 0, .7), (.11, .7, 1.25), (.07, 1.25, None)))
	for sx in (-1, 1):
		for sy in (-1, 1):
			pinnacle(trim, roof, sx * (TX - .02), TY + sy * (TX - .02), TH + .07, .045, .42, rng, len(slates))
	# the spire: eight slated faces
	r = TX - .06
	pts = [(r / cos(pi / 8) * cos(pi / 8 + pi / 4 * i), TY + r / cos(pi / 8) * sin(pi / 8 + pi / 4 * i), TH + .07) for i in range(8)]
	apex = (0, TY, TH + .07 + SPIRE)
	for i in range(8):
		slated(roof, pts[i], pts[(i + 1) % 8], apex, apex, rng, len(slates), rows=18, size=.05)
	gold = th.Mesh()
	top = TH + .07 + SPIRE
	gold.box((-.014, TY - .014, top - .05), (.014, TY + .014, top + .27), 0)
	gold.box((-.014, TY - .075, top + .15), (.014, TY + .075, top + .18), 0)
	g = th.material("Gilding", (.75, .55, .18))
	g.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .9
	g.node_tree.nodes["Principled BSDF"].inputs["Roughness"].default_value = .35
	gold.create("Gilded cross", [g])

	core.create("Wall core", [th.material("Mortar", (.30, .27, .22), 56)])
	wall.create("Dressed limestone courses", stones, .006)
	trim.create("Mouldings", trims, .004)
	glass.create("Glass", [th.material("Leaded glass", (.035, .05, .07))])
	wood.create("Door", [th.material("Oak door", (.14, .075, .04), 70)])
	roof.create("Slates", slates)
	ground(rng)


GROUND = 'apron'  # paved: slabs over the whole field; apron: slabs by the walls and to the door,
                  # fading into grass; green: grass round it, a path of slabs to the door


def in_church(x, y, pad=0.0):
	return ((abs(x) < NX + pad and YS - NX - pad < y < YN + pad)
		or (abs(x) < TX + pad and TY - TX - pad < y < TY + TX + pad))


def ground(rng):
	from math import atan2, exp
	if GROUND == 'paved':
		return paving(HALF - .03, rng)
	waves = [(k, rng.uniform(0, 2 * pi), rng.uniform(.5, 1.) / k) for k in (2, 3, 5, 7, 11)]

	def reach(px, py):  # how far the slabs reach out from the walls there
		a = atan2(py, px)
		return (.34 if GROUND == 'apron' else .0) + .10 * sum(w * sin(k * a + ph) for k, ph, w in waves)

	def wall_distance(px, py):
		d = 9.0
		for x0, x1, y0, y1 in ((-NX, NX, YS - NX, YN), (-TX, TX, TY - TX, TY + TX)):
			dx = max(x0 - px, 0, px - x1)
			dy = max(y0 - py, 0, py - y1)
			d = min(d, sqrt(dx * dx + dy * dy))
		return d

	def paved(px, py):
		if abs(px) < .17 + .02 * sin(9 * py) and py > TY:  # the path to the portal
			return True
		if GROUND == 'green':
			return abs(px) < .32 and TY + TX < py < TY + TX + .14  # a small apron at the door
		return wall_distance(px, py) < max(.05, reach(px, py)) or exp(-((px - .9) ** 2 + (py + .8) ** 2) / .03) > .5

	slabs = th.Mesh()
	half = HALF - .02
	rows = 28
	for row in range(rows):
		bottom = -half + row * 2 * half / rows
		left = -half
		while left < half:
			right = min(half, left + rng.uniform(.079, .163))
			cx, cy = (left + right) / 2, bottom + half / rows
			if right - left > .024 and paved(cx, cy) and not in_church(cx, cy, -.03):
				slabs.stone(left + .004, right - .004, bottom + .003, bottom + 2 * half / rows - .004, .009,
					rng.randrange(4), lambda a, b, c: (a, c, b - .004), rng)
			left = right
	slabs.create("Paving", [th.material(f"Paving {i}", c, 72) for i, c in enumerate(
		((.22, .21, .19), (.27, .26, .23), (.32, .31, .28), (.25, .24, .22)))], .003)
	greens = [th.material(f"Grass {i}", c) for i, c in enumerate(
		((.060, .130, .028), (.095, .200, .042), (.140, .260, .055), (.190, .300, .075)))]
	grass = th.Mesh()
	for _ in range(26000):
		px, py = rng.uniform(-half, half), rng.uniform(-half, half)
		if paved(px, py) or in_church(px, py):
			continue
		if rng.random() > (half - max(abs(px), abs(py))) / .3 + .1:  # thinning out into the map's grass
			continue
		near = wall_distance(px, py)
		h = rng.uniform(.015, .075) * (1.2 if near < .3 else .8)
		sz = rng.uniform(.006, .013)
		a = rng.uniform(0, 3.14)
		ex, ey = sz * cos(a), sz * sin(a)
		grass.face(((px - ex, py - ey, .003), (px + ex, py + ey, .003),
			(px + rng.uniform(-.02, .02), py + rng.uniform(-.02, .02), h)), rng.randrange(4))
	grass.create("Grass", greens)
	sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "citizen-townhouses"))
	import render as tufts  # the townhouses' bushes
	for i, (cx, cy, size) in enumerate(((-.95, .95, .15), (.98, .55, .12), (-1.0, -.9, .14), (.75, -1.05, .11))):
		if not paved(cx, cy):
			tufts.shrub(cx, cy, size, rng, f"Bush {i}")


def paving(half, rng):
	"""Sandstone slabs over the whole field (as the Merchants' houses stand on)."""
	ground = th.Mesh()
	ground.box((-half, -half, -.018), (half, half, -.007), 0)
	for row in range(28):
		bottom = -half + row * 2 * half / 28
		left = -half
		while left < half:
			right = min(half, left + rng.uniform(.079, .163))
			if right - left > .024:
				ground.stone(left + .004, right - .004, bottom + .003, bottom + 2 * half / 28 - .004, .009,
					rng.randrange(4), lambda a, b, c: (a, c, b - .004), rng)
			left = right
	ground.create("Paving", [th.material(f"Paving {i}", c, 72) for i, c in enumerate(
		((.19, .177, .145), (.25, .234, .192), (.32, .299, .247), (.29, .266, .226)))], .003)


def render(out):
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.object.delete(use_global=False)
	church(Random(4411))
	scene = bpy.context.scene
	th.lighting(scene)
	scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .58
	scene.render.engine = "CYCLES"
	scene.cycles.samples = 32
	scene.cycles.use_denoising = True
	scene.cycles.seed = 0
	scene.render.resolution_x, scene.render.resolution_y = WIDTH, HEIGHT
	scene.render.resolution_percentage = 100
	scene.render.image_settings.color_mode = "RGBA"
	scene.render.film_transparent = True
	scene.view_settings.view_transform = "AgX"
	scene.view_settings.look = "AgX - Medium High Contrast"
	data = bpy.data.cameras.new("Isometric")
	data.type = "ORTHO"
	data.ortho_scale = 3.61 * HEIGHT / WIDTH  # the Merchants' houses' scale
	data.shift_y = (HEIGHT / 2 - WIDTH / 4) / HEIGHT
	camera = bpy.data.objects.new("Isometric", data)
	scene.collection.objects.link(camera)
	scene.camera = camera
	out.mkdir(parents=True, exist_ok=True)
	for index, angle in enumerate(th.HEADINGS):
		a = radians(-45 - 90 * index)
		camera.location = (8 * cos(a), 8 * sin(a), 8 / sqrt(3))
		camera.rotation_euler = (-camera.location).to_track_quat("-Z", "Y").to_euler()
		scene.render.filepath = str(out / f"{angle}.png")
		bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
	args = sys.argv[sys.argv.index('--') + 1:]
	GROUND = args[1] if len(args) > 1 else GROUND
	render(Path(args[0]))
