# SPDX-License-Identifier: GPL-2.0-or-later
"""as_estate0, the Merchants' house, rebuilt as close as can be to Janexx's original renders
(the Blender scene is lost; the four 192x192 renders of a6aa9e1aa are the reference).

blender -b --factory-startup --disable-autoexec --python render.py -- OUT

A tall yellow stuccoed house of two floors under a steep red tile roof, gables at the short
ends, white cornices, red shutters upstairs, flower boxes at the ground floor windows, a one-
storey entrance wing with its own gable, steps and rails, on a yard of grey cobbles.
"""
import sys
from math import cos, pi, radians, sin, sqrt
from pathlib import Path
from random import Random

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / 'citizen-townhouses'))
from townhouses import Mesh, facade_project, lighting, material  # noqa: E402

OUT = Path(sys.argv[sys.argv.index('--') + 1])
HEADINGS = (45, 135, 225, 315)
# sizes fitted to the original's outline in all four views (simple shapes, mean IoU .95)
HX, HY = .94, .70        # half the body: along the ridge (gables at +-x), across
CX, CY = .01, .36        # the body's centre: the entrance wing on -y keeps the whole on the tiles
F1, EAVE, RISE = .78, 1.54, .95    # first floor, eaves, ridge above the eaves
OVER = .12               # roof overhang (the outline fit: walls .98 x .74 with .10)
rng = Random(4511)

YELLOW = (.62, .45, .075)
WHITE = ((.70, .69, .64), (.80, .79, .74))
CLAY = ((.16, .020, .006), (.31, .040, .011), (.37, .050, .013), (.28, .034, .010), (.41, .060, .016))
SHUTTER = ((.46, .085, .022), (.52, .11, .03))


def mats(name, colors, grain=60):
	return [material(f'{name} {i}', c, grain) for i, c in enumerate(colors)]


def cut(left, right, low, high, openings):
	parts = [(left, right)]
	for c, w, lo, hi, _ in openings:
		if max(low, lo) >= min(high, hi):
			continue
		a, b = c - w / 2, c + w / 2
		parts = [p for x, y in parts for p in ((x, min(a, y)), (max(b, x), y)) if p[1] - p[0] > .005]
	return parts


def wall(mesh, project, length, top, openings, bottom=0.0):
	levels = sorted({bottom, top, *(v for o in openings for v in o[2:4] if bottom < v < top)})
	for lo, hi in zip(levels, levels[1:]):
		for a, b in cut(-length / 2 - .05, length / 2 + .05, lo, hi, openings):
			mesh.box((a, -.05, lo), (b, 0, hi), 0, project)


def opening(trim, glass, wood, project, o, shutters):
	c, w, lo, hi, kind = o
	a, b = c - w / 2, c + w / 2
	if kind == 'door':
		wood.box((a, -.030, lo), (b, -.018, hi), 0, project)
		for i in range(1, 4):
			u = a + i * w / 4
			wood.box((u - .004, -.018, lo + .02), (u + .004, -.010, hi - .02), 1, project)
		trim.box((a - .03, -.03, hi), (b + .03, .03, hi + .03), 1, project)
		return
	glass.box((a, -.032, lo), (b, -.022, hi), 0, project)
	# white frame and cross
	for u in (a, b):
		trim.box((u - .020, -.030, lo), (u + .004 if u == a else u + .020, .022, hi), 1, project) if u == b else \
			trim.box((u - .020, -.030, lo), (u, .022, hi), 1, project)
	if kind == 'a':  # a segmental arch over the ground floor windows
		for i in range(7):
			u0, u1 = a - .02 + i * (w + .04) / 7, a - .02 + (i + 1) * (w + .04) / 7
			m = ((u0 + u1) / 2 - c) / (w / 2 + .02)
			rise = .045 * (1 - m * m)
			trim.box((u0, -.030, hi + rise - .005), (u1, .024, hi + rise + .028), 1, project)
			glass.box((max(u0, a), -.032, hi), (min(u1, b), -.022, hi + rise), 0, project)
	else:
		trim.box((a - .020, -.030, hi), (b + .020, .024, hi + .030), 1, project)
	trim.box((a - .035, -.030, lo - .030), (b + .035, .040, lo), 0, project)
	trim.box((c - .008, -.028, lo), (c + .008, -.016, hi), 1, project)
	trim.box((a, -.028, lo + .62 * (hi - lo)), (b, -.016, lo + .62 * (hi - lo) + .014), 1, project)
	if shutters:
		for side in (-1, 1):
			x0, x1 = sorted((c + side * (w / 2 + .022), c + side * (w / 2 + .022 + w * .48)))
			wood.box((x0, .005, lo - .005), (x1, .026, hi + .005), 2, project)
			for i in range(1, 8):
				z = lo + (hi - lo) * i / 8
				wood.box((x0 + .006, .026, z), (x1 - .006, .031, z + .008), 3, project)


def flower_box(plants, project, c, z, w):
	plants.box((c - w / 2, .02, z - .09), (c + w / 2, .12, z - .01), 0, project)
	for _ in range(60):
		u = c + rng.uniform(-w * .48, w * .48)
		y = rng.uniform(.04, .115)
		h = z + rng.uniform(-.01, .05)
		s = rng.uniform(.010, .020)
		plants.face((project(u - s, y, h - .03), project(u + s, y, h - .03), project(u, y + .01, h + .012)),
			rng.choice((1, 1, 2, 3, 3)))


def roof(ax, ay, eave, rise, tiles, offset=(0, 0, 0), along_x=True, rows=11, name='Roof'):
	"""Clay pantiles in rows; ridge along x (slopes to +-y) or along y."""
	ox, oy, oz = offset

	def P(u, v, z):  # u across the slope (to the eaves), v along the ridge
		return (ox + v, oy + u, oz + z) if along_x else (ox + u, oy + v, oz + z)

	half_across, half_along = (ay, ax) if along_x else (ax, ay)
	mesh = Mesh()
	cols = max(4, round(half_along * 2 / .11))
	for sign in (-1, 1):
		mesh.face(tuple(P(sign * half_across * (1 - t), v * half_along, eave + rise * t)
			for t, v in ((0, -1), (0, 1), (1, 1), (1, -1))), 0)
		for row in range(rows):
			t0, t1 = row / rows, min(.999, (row + 1.18) / rows)
			for col in range(cols):
				v0 = -half_along + col * 2 * half_along / cols
				wd = 2 * half_along / cols
				shade = rng.randrange(1, len(tiles))
				prof = [(0, .006), (.25, .030), (.5, .042), (.75, .030), (1, .006)]
				for (p, d), (q, e) in zip(prof, prof[1:]):
					mesh.face((
						P(sign * half_across * (1 - t0), v0 + p * wd, eave + rise * t0 + d + .01),
						P(sign * half_across * (1 - t0), v0 + q * wd, eave + rise * t0 + e + .01),
						P(sign * half_across * (1 - t1), v0 + q * wd, eave + rise * t1 + e * .6),
						P(sign * half_across * (1 - t1), v0 + p * wd, eave + rise * t1 + d * .6)), shade)
	# ridge tiles and the verge (tiles turned over the gable edge)
	for col in range(cols):
		v0 = -half_along + col * 2 * half_along / cols
		v1 = v0 + 2 * half_along / cols - .003
		pts = ((-.045, 0), (-.028, .03), (0, .045), (.028, .03), (.045, 0))
		for (a, z), (b, zz) in zip(pts, pts[1:]):
			mesh.face((P(a, v0, eave + rise + z), P(b, v0, eave + rise + zz),
				P(b, v1, eave + rise + zz), P(a, v1, eave + rise + z)), 1)
	for end in (-1, 1):
		for sign in (-1, 1):
			for t0 in [i / 10 for i in range(10)]:
				t1 = t0 + .1
				v = end * half_along
				mesh.face((P(sign * half_across * (1 - t0), v - end * .03, eave + rise * t0 + .045),
					P(sign * half_across * (1 - t1), v - end * .03, eave + rise * t1 + .045),
					P(sign * half_across * (1 - t1), v + end * .015, eave + rise * t1),
					P(sign * half_across * (1 - t0), v + end * .015, eave + rise * t0)), 1)
	mesh.create(name, tiles)


def gable(mesh, project, half, base, rise):
	mesh.face(tuple(project(h, -.012, z) for h, z in ((-half, base), (half, base), (0, base + rise))), 0)


def chimney(mesh, x, y, bottom, top):
	mesh.box((x - .075, y - .075, bottom), (x + .075, y + .075, top), 0)
	mesh.box((x - .095, y - .095, top - .05), (x + .095, y + .095, top), 1)
	mesh.box((x - .055, y - .055, top - .01), (x + .055, y + .055, top + .005), 2)


def cobbles(rng):
	"""Grey cobbles round the house, the yard's edge uneven."""
	stones = mats('Cobble', ((.11, .11, .105), (.16, .16, .15), (.21, .205, .19), (.085, .085, .08)), 80)
	m = Mesh()
	waves = [(k, rng.uniform(0, 2 * pi), rng.uniform(.4, 1) / k) for k in (2, 3, 5, 8)]
	step = .052
	y = -1.27
	while y < 1.27:
		x = -1.27 + rng.uniform(0, step)
		while x < 1.27:
			from math import atan2
			ang = atan2(y, x)
			r = max(abs(x) / 1.27, abs(y) / 1.27)
			edge = .95 + .05 * sum(a * sin(k * ang + p) for k, p, a in waves)
			if r < edge and not (abs(x - CX) < HX - .02 and abs(y - CY) < HY - .02):
				s = rng.uniform(.018, .027)
				h = rng.uniform(.004, .014)
				pts = []
				for i in range(6):
					a = i * pi / 3 + rng.uniform(-.25, .25)
					pts.append((x + s * cos(a) * rng.uniform(.8, 1.1), y + s * sin(a) * rng.uniform(.8, 1.1)))
				top = [(px, py, h) for px, py in pts]
				m.face(tuple(top), rng.randrange(4))
				for i in range(6):
					(ax_, ay_), (bx, by) = pts[i], pts[(i + 1) % 6]
					m.face(((ax_, ay_, 0), (bx, by, 0), (bx, by, h), (ax_, ay_, h)), 3)
			x += step * rng.uniform(.85, 1.15)
		y += step * .9
	m.create('Cobbled yard', stones)


def house():
	plaster, trim, glass, wood, plants, stacks = (Mesh() for _ in range(6))
	# openings per face: (center, width, low, high, kind); faces 0:+x 1:-y 2:-x 3:+y
	g1 = (.16, .60)   # ground floor windows
	u1 = (.96, 1.38)  # first floor
	att = (1.72, 2.02)
	ww = .17
	gw = .19
	faces = {
		0: ([(-.32, gw, *g1, 'a'), (.32, gw, *g1, 'a')],
			[(-.40, ww, *u1, 'w'), (0, ww, *u1, 'w'), (.40, ww, *u1, 'w')], [(0, ww * .9, *att, 'w')]),
		1: ([(.05, gw, *g1, 'a'), (.48, gw, *g1, 'a')],
			[(-.66, ww, *u1, 'w'), (-.22, ww, *u1, 'w'), (.22, ww, *u1, 'w'), (.66, ww, *u1, 'w')], []),
		2: ([(-.32, gw, *g1, 'a'), (.32, gw, *g1, 'a')],
			[(-.40, ww, *u1, 'w'), (0, ww, *u1, 'w'), (.40, ww, *u1, 'w')], [(0, ww * .9, *att, 'w')]),
		3: ([(-.55, gw, *g1, 'a'), (0, gw, *g1, 'a'), (.55, gw, *g1, 'a')],
			[(-.66, ww, *u1, 'w'), (-.22, ww, *u1, 'w'), (.22, ww, *u1, 'w'), (.66, ww, *u1, 'w')], []),
	}
	boxes = {0: (0, 1), 1: (1,), 2: (0,), 3: (0, 2)}  # which ground floor windows have flowers
	for side, (ground, upper, attic) in faces.items():
		offset, half = (HX, HY) if side % 2 == 0 else (HY, HX)
		project = facade_project(side, offset)
		openings = ground + upper
		wall(plaster, project, 2 * half, EAVE, openings)
		for o in ground:
			opening(trim, glass, wood, project, o, False)
		for i in boxes[side]:
			flower_box(plants, project, ground[i][0], g1[0], .30)
		for o in upper:
			opening(trim, glass, wood, project, o, True)
		# white cornices: over the ground floor, at the eaves; a low plinth
		trim.box((-half - .03, -.06, F1 - .035), (half + .03, .045, F1 + .02), 0, project)
		trim.box((-half - .03, -.06, EAVE - .10), (half + .03, .04, EAVE - .04), 0, project)
		trim.box((-half - .01, -.055, 0), (half + .01, .012, .06), 0, project)
		if side % 2 == 0:  # the gable with its window
			gable(plaster, project, half + .0, EAVE, RISE)
			for o in attic:
				glass.box((o[0] - o[1] / 2, -.03, o[2]), (o[0] + o[1] / 2, -.02, o[3]), 0, project)
				opening(trim, glass, wood, project, o, True)
				plaster.box((-.30, -.02, EAVE), (.30, 0, o[2]), 0, project)
	# the entrance wing on the -y side at the -x end, its gable to -y
	wx, wd, wl, wh, wr = -.62, .30, .46, .70, .38  # center x, half width, length out, eaves, rise
	y0, y1 = -HY - wl, -HY + .02
	front = facade_project(1, -y0)

	def wing_front(h, depth, z):
		x, y, z = front(h, depth, z)
		return x + wx, y, z
	door = (.0, .20, .10, .52, 'door')
	wall(plaster, wing_front, 2 * wd, wh, [door])
	opening(trim, glass, wood, wing_front, door, False)
	gable(plaster, wing_front, wd, wh, wr)
	for side_x in (-1, 1):
		x = wx + side_x * wd
		plaster.box((min(x, x - side_x * .05), y0, 0), (max(x, x - side_x * .05), y1, wh), 0)
	trim.box((wx - wd - .01, y0 - .01, 0), (wx + wd + .01, y1, .06), 0)
	roof(wd + .12, (wl + .14) / 2, wh, wr, tiles, (wx, (y0 + y1) / 2 - .07, 0), along_x=False, rows=7, name='Wing roof')
	# steps and the two hand rails before the door
	stone = trim
	for i in range(3):
		stone.box((wx - .16, y0 - .06 * (3 - i) - .04, 0), (wx + .16, y0, .035 * (i + 1)), 0)
	iron = Mesh()
	for side_x in (-1, 1):
		x = wx + side_x * .17
		for k in range(4):
			yy = y0 - .03 - k * .07
			iron.box((x - .007, yy - .007, .03), (x + .007, yy + .007, .30), 0)
		iron.box((x - .008, y0 - .26, .27), (x + .008, y0, .30), 0)
	iron.create('Hand rails', [material('Black iron', (.03, .03, .03), 50)])
	for x, y, top in ((.64, -.41, 2.37), (-.59, .39, 2.37)):  # fitted to the original
		chimney(stacks, x, y, EAVE + .2, top)
	plaster.create('Yellow lime stucco', [material('Stucco', YELLOW, 50)])
	trim.create('White cornices and window frames', mats('White trim', WHITE, 70), .004)
	glass.create('Window panes and recesses', mats('Glass', ((.05, .065, .08), (.09, .11, .13))))
	wood.create('Doors and shutters', mats('Wood', ((.17, .05, .02), (.12, .035, .015), *SHUTTER), 70), .002)
	plants.create('Flower boxes', mats('Flowers', ((.22, .10, .035), (.05, .13, .025), (.62, .10, .03), (.75, .55, .06)), 30))
	stacks.create('Chimneys', mats('Chimney', ((.36, .30, .20), (.30, .25, .17), (.04, .035, .03)), 70), .004)
	roof(HX + OVER, HY + OVER, EAVE, RISE + OVER * RISE / HY, tiles, (0, 0, -OVER * RISE / HY), along_x=True)
	for ob in bpy.context.scene.objects:
		ob.location.x += CX
		ob.location.y += CY
	cobbles(rng)


tiles = None


def main():
	global tiles
	bpy.ops.object.select_all(action='SELECT')
	bpy.ops.object.delete(use_global=False)
	tiles = mats('Roof clay', CLAY, 90)
	house()
	scene = bpy.context.scene
	lighting(scene)
	scene.world.node_tree.nodes['Background'].inputs['Strength'].default_value = .58
	scene.render.engine = 'CYCLES'
	scene.cycles.samples = 32
	scene.cycles.use_denoising = True
	scene.cycles.seed = 0
	scene.render.resolution_x = scene.render.resolution_y = 256
	scene.render.image_settings.color_mode = 'RGBA'
	scene.render.film_transparent = True
	scene.view_settings.view_transform = 'AgX'
	scene.view_settings.look = 'AgX - Medium High Contrast'
	data = bpy.data.cameras.new('Isometric')
	data.type = 'ORTHO'
	data.ortho_scale = 3.61
	data.shift_y = .245
	camera = bpy.data.objects.new('Isometric', data)
	scene.collection.objects.link(camera)
	scene.camera = camera
	OUT.mkdir(parents=True, exist_ok=True)
	for index, angle in enumerate(HEADINGS):
		a = radians(-45 - 90 * index)
		camera.location = (8 * cos(a), 8 * sin(a), 8 / sqrt(3))
		camera.rotation_euler = (-camera.location).to_track_quat('-Z', 'Y').to_euler()
		scene.render.filepath = str(OUT / f'{angle}.png')
		bpy.ops.render.render(write_still=True)


main()
