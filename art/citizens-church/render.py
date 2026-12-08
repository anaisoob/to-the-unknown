# SPDX-License-Identifier: GPL-2.0-or-later
"""The Citizens' church: a small stone church built like the Citizens' townhouses.

blender -b --factory-startup --disable-autoexec --python render.py -- OUT [ROOF]

It uses the townhouses' own masonry (stone by stone), slate roof, window trim, light and
camera (art/citizen-townhouses), so it looks built by the same masons. On the 2x2 field of
the pavilion: nave, a lower choir and a west tower with a slate spire. OUT gets 45.png ...
315.png, 256x416 (the ground's middle at 128, 352, as the game anchors a 2x2 building).
ROOF: clay (flat red clay tiles, the default) or slate.
"""
import random
import sys
from math import cos, pi, radians, sin, sqrt
from pathlib import Path

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "citizen-townhouses"))
import render as ground  # noqa: E402
import townhouses as th  # noqa: E402

WIDTH, HEIGHT = 256, 416
ROOF = 'clay'
CLAY = ((.16, .060, .030), (.30, .110, .050), (.36, .140, .065), (.27, .095, .045),
        (.40, .160, .075), (.33, .120, .055), (.24, .090, .042))  # as variants.py PLAIN


def shifted(project, dx, dy):
	def moved(h, depth, z):
		x, y, z = project(h, depth, z)
		return x + dx, y + dy, z
	return moved


def prism(mesh, outline, front, back, shade, project):
	"""A stone cut to outline (h, z points) from depth back to depth front."""
	n = len(outline)
	mesh.face(tuple(project(h, front, z) for h, z in outline), shade)
	mesh.face(tuple(project(h, back, z) for h, z in reversed(outline)), shade)
	for i in range(n):
		(h0, z0), (h1, z1) = outline[i], outline[(i + 1) % n]
		mesh.face((project(h0, back, z0), project(h1, back, z1), project(h1, front, z1), project(h0, front, z0)), shade)


def arch_window(trim, glass, project, opening, round_window=False):
	"""A round-headed window (or an oculus) with a ring of wedge stones and a sill."""
	h, width, lo, hi, _ = opening
	r = width / 2
	if round_window:
		cz = (lo + hi) / 2
		circle = [(h + r * cos(a * pi / 8), cz + r * sin(a * pi / 8)) for a in range(16)]
		glass.face(tuple(project(x, 0.002, z) for x, z in reversed(circle)), 0)
		start, stop, stones = 0, 2 * pi, 10
	else:
		cz = hi - r
		outline = [(h - r, lo), (h + r, lo)] + [(h + r * cos(a * pi / 8), cz + r * sin(a * pi / 8)) for a in range(9)]
		glass.face(tuple(project(x, 0.002, z) for x, z in reversed(outline)), 0)
		start, stop, stones = 0, pi, 5
		for side in (-1, 1):  # jambs
			x = h + side * r
			trim.box((min(x, x + side * 0.03), -0.012, lo), (max(x, x + side * 0.03), 0.045, cz), 0, project)
		trim.box((h - r - 0.045, -0.011, lo - 0.032), (h + r + 0.045, 0.070, lo + 0.008), 0, project)
	ring = r + 0.045
	for i in range(stones):
		a0 = start + (stop - start) * i / stones + 0.02
		a1 = start + (stop - start) * (i + 1) / stones - 0.02
		outline = [(h + r * cos(a0), cz + r * sin(a0)), (h + ring * cos(a0), cz + ring * sin(a0)),
				(h + ring * cos(a1), cz + ring * sin(a1)), (h + r * cos(a1), cz + r * sin(a1))]
		prism(trim, outline[::-1], 0.048, -0.012, 1, project)


def block(parts, rng, cx, cy, hx, hy, eave, openings, gables, roof):
	"""Walls of a rectangular block centred at cx, cy: openings and gables per side
	(+x, -y, -x, +y), roof (rise, hip) or None."""
	wall, trim, glass, timber, core, stones = parts
	core.box((cx - hx + 0.035, cy - hy + 0.035, 0), (cx + hx - 0.035, cy + hy - 0.035, eave - 0.006), 0)
	rise = roof[0] if roof else 0
	if roof and not roof[1]:
		for yy in (cy - hy + 0.012, cy + hy - 0.012):
			core.face(((cx - hx + 0.014, yy, eave - 0.012), (cx + hx - 0.014, yy, eave - 0.012),
					(cx, yy, eave + rise + 0.015)), 0)
	for i, (offset, length) in enumerate(((hx, 2 * hy), (hy, 2 * hx), (hx, 2 * hy), (hy, 2 * hx))):
		if openings[i] is None:
			continue
		project = shifted(th.facade_project(i, offset), cx, cy)
		gable = rise - 0.056 if i in gables else 0
		cut = [(h, w + 0.07, lo, hi + 0.05, door) for h, w, lo, hi, door in openings[i]]
		th.masonry(wall, project, length, eave, cut, rng, len(stones), gable)
		for opening in openings[i]:
			if opening[4]:
				th.trim_opening(trim, glass, timber, project, opening)
			else:
				arch_window(trim, glass, project, opening, opening[3] - opening[2] < opening[1] * 1.3)
		trim.box((-length / 2 - 0.022, -0.03, eave - 0.046), (length / 2 + 0.022, 0.053, eave + 0.014), 0, project)
		trim.box((-length / 2 - 0.01, -0.02, 0), (length / 2 + 0.01, 0.045, 0.07), 0, project)  # plinth


def church():
	rng = random.Random(1717)
	stones = [th.material(f"Weathered masonry {i}", c, 82) for i, c in enumerate((
		(0.250, 0.226, 0.188), (0.298, 0.274, 0.233), (0.322, 0.286, 0.225), (0.207, 0.212, 0.194),
		(0.348, 0.313, 0.247), (0.266, 0.237, 0.196), (0.257, 0.251, 0.234)))]
	trim_materials = [th.material("Dressed sandy limestone", (0.445, 0.404, 0.325), 65),
		th.material("Dressed lintels", (0.490, 0.448, 0.360), 65)]
	slate = [th.material(f"Roof shade {i}", c, 100) for i, c in enumerate(CLAY if ROOF == 'clay' else (
		(0.145, 0.156, 0.158), (0.206, 0.224, 0.226), (0.235, 0.253, 0.259), (0.268, 0.282, 0.281),
		(0.197, 0.214, 0.216), (0.219, 0.236, 0.241), (0.248, 0.263, 0.276)))]
	timber_materials = [th.material("Weathered oak door", (0.139, 0.078, 0.041), 70),
		th.material("Dark stained framing", (0.095, 0.070, 0.045), 80)]
	panes = [th.material("Dark glazed recess", (0.039, 0.049, 0.053))]
	core_material = [th.material("Mortar and lintel recesses", (0.200, 0.183, 0.157), 56)]
	iron = [th.material("Wrought iron", (0.05, 0.05, 0.05))]
	wall, trim, glass, timber, core = th.Mesh(), th.Mesh(), th.Mesh(), th.Mesh(), th.Mesh()
	parts = (wall, trim, glass, timber, core, stones)

	win = lambda h: (h, 0.14, 0.42, 0.92, False)  # noqa: E731
	# nave: long along y, its door on the +x side (seen from the default view)
	nave = dict(cx=0.0, cy=-0.13, hx=0.56, hy=0.43, eave=1.06)
	block(parts, rng, **nave, openings=(
		[win(-0.28), (0.02, 0.26, 0.023, 0.58, True), win(0.28)],
		[],
		[win(-0.27), win(0.0), win(0.27)],
		None), gables=(1, 3), roof=(0.66, 0))
	# choir, lower, at -y
	choir = dict(cx=0.0, cy=-0.73, hx=0.38, hy=0.17, eave=0.80)
	block(parts, rng, **choir, openings=(
		[win(0.0)], [(0.0, 0.18, 0.86, 1.04, False)], [win(0.0)], None), gables=(1,), roof=(0.48, 0))
	# tower at +y
	tower = dict(cx=0.0, cy=0.60, hx=0.30, hy=0.30, eave=2.10)
	bell = lambda h: (h, 0.085, 1.66, 1.95, False)  # noqa: E731
	block(parts, rng, **tower, openings=tuple(
		[bell(-0.08), bell(0.08), (0.0, 0.09, 1.05, 1.24, False)] for _ in range(4)), gables=(), roof=None)
	for i in range(4):  # a string course under the bells
		project = shifted(th.facade_project(i, 0.30), 0.0, 0.60)
		trim.box((-0.322, -0.02, 1.52), (0.322, 0.05, 1.56), 0, project)

	core.create("Mortared wall core", core_material)
	wall.create("Individual masonry courses", stones, 0.008)
	glass.create("Glazing", panes)
	trim.create("Dressed stone trim", trim_materials, 0.008)
	timber.create("Door", timber_materials, 0.003)
	th.slate_roof(0.56 + 0.066, 0.43 + 0.04, 1.06 + 0.027, 0.66, 0, slate, rng, (0.0, -0.13, 0))
	th.slate_roof(0.38 + 0.06, 0.17 + 0.03, 0.80 + 0.027, 0.48, 0, slate, rng, (0.0, -0.76, 0))
	th.slate_roof(0.30 + 0.05, 0.30 + 0.05, 2.10 + 0.02, 1.05, 0.35, slate, rng, (0.0, 0.60, 0))
	top = 2.10 + 0.02 + 1.05
	cross = th.Mesh()
	cross.box((-0.012, 0.588, top - 0.03), (0.012, 0.612, top + 0.22), 0)
	cross.box((-0.012, 0.54, top + 0.12), (0.012, 0.66, top + 0.145), 0)
	cross.create("Iron cross", iron)
	th.add_ivy(bpy.context.scene)
	th.plant_border(0.56, 0.56, rng)

	greens = ((0.060, 0.130, 0.028), (0.095, 0.200, 0.042), (0.140, 0.260, 0.055), (0.190, 0.300, 0.075))
	grng = random.Random(23)
	ground.blades(14000, grng, 0.30, ground.HALF + 0.02, 0.07, greens, "Grass tufts")
	for i, (cx, cy, s) in enumerate(((-0.70, 0.60, 0.14), (0.68, -0.74, 0.12), (-0.68, -0.70, 0.13))):
		ground.shrub(cx, cy, s, grng, f"Bush {i}")


def render(out):
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.object.delete(use_global=False)
	scene = bpy.context.scene
	church()
	th.lighting(scene)
	scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.58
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
	data.ortho_scale = sqrt(8) / 1.075 * HEIGHT / WIDTH  # the townhouses' scale; it spans the height
	data.shift_y = (HEIGHT / 2 - WIDTH / 4) / HEIGHT  # the ground's middle WIDTH / 4 above the bottom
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
	ROOF = args[1] if len(args) > 1 else ROOF
	render(Path(args[0]))
