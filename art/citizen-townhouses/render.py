# SPDX-License-Identifier: GPL-2.0-or-later
"""The Citizens' townhouses as_stonehouse1 (D) and as_stonehouse4 (E) with grass at their foot.

blender -b --factory-startup --disable-autoexec --python render.py -- HOUSE GROUND OUT
HOUSE d or e; GROUND none (as the fork), lawn, garden, tufts or worn; OUT a folder for 45.png ... 315.png
In the game (chosen 2026-12-07): d tufts -> as_stonehouse1, e worn -> as_stonehouse4; see README.md

The house itself is townhouses.py, the fork's development/render_hd_citizen_townhouses.py
unchanged; this adds the ground around it.
"""
import random
import sys
from math import cos, radians, sin, sqrt
from pathlib import Path

import bpy
from mathutils import Vector

sys.path.insert(0, str(Path(__file__).resolve().parent))
import townhouses as th  # noqa: E402

HALF = 0.93  # half the 2x2 footprint in these units (the camera frames +-1/1.075)


def grass_material(name, feather):
	"""Meadow greens in patches; with feather the edge fades into the map's own grass."""
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	nodes, link = mat.node_tree.nodes, mat.node_tree.links.new
	shader = nodes["Principled BSDF"]
	shader.inputs["Roughness"].default_value = 0.9
	coords = nodes.new("ShaderNodeTexCoord")
	noise = nodes.new("ShaderNodeTexNoise")
	noise.inputs["Scale"].default_value = 9
	noise.inputs["Detail"].default_value = 8
	link(coords.outputs["Object"], noise.inputs["Vector"])
	ramp = nodes.new("ShaderNodeValToRGB")
	ramp.color_ramp.elements[0].color = (0.075, 0.165, 0.035, 1)
	ramp.color_ramp.elements[1].color = (0.170, 0.290, 0.065, 1)
	link(noise.outputs["Fac"], ramp.inputs["Fac"])
	link(ramp.outputs["Color"], shader.inputs["Base Color"])
	bump = nodes.new("ShaderNodeBump")
	bump.inputs["Strength"].default_value = 0.5
	fine = nodes.new("ShaderNodeTexNoise")
	fine.inputs["Scale"].default_value = 160
	link(coords.outputs["Object"], fine.inputs["Vector"])
	link(fine.outputs["Fac"], bump.inputs["Height"])
	link(bump.outputs["Normal"], shader.inputs["Normal"])
	if feather:
		# alpha: 1 inside, 0 at the footprint's edge, ragged by noise
		sep = nodes.new("ShaderNodeSeparateXYZ")
		link(coords.outputs["Object"], sep.inputs["Vector"])
		ax, ay = (nodes.new("ShaderNodeMath") for _ in range(2))
		for m, c in ((ax, "X"), (ay, "Y")):
			m.operation = "ABSOLUTE"
			link(sep.outputs[c], m.inputs[0])
		mx = nodes.new("ShaderNodeMath")
		mx.operation = "MAXIMUM"
		link(ax.outputs[0], mx.inputs[0])
		link(ay.outputs[0], mx.inputs[1])
		rag = nodes.new("ShaderNodeMath")
		rag.operation = "MULTIPLY_ADD"
		link(noise.outputs["Fac"], rag.inputs[0])
		rag.inputs[1].default_value = 0.16
		link(mx.outputs[0], rag.inputs[2])
		edge = nodes.new("ShaderNodeMapRange")
		edge.inputs["From Min"].default_value = HALF - 0.12
		edge.inputs["From Max"].default_value = HALF + 0.07
		edge.inputs["To Min"].default_value = 1
		edge.inputs["To Max"].default_value = 0
		link(rag.outputs[0], edge.inputs["Value"])
		link(edge.outputs["Result"], shader.inputs["Alpha"])
	return mat


def plate(feather):
	bpy.ops.mesh.primitive_plane_add(size=2 * HALF + 0.1, location=(0, 0, 0.002))
	obj = bpy.context.active_object
	obj.name = "Lawn"
	obj.data.materials.append(grass_material("Lawn", feather))


def blades(count, rng, inner, outer, tall, colors, name):
	"""Short grass and weed blades between inner and outer (distance from the house wall)."""
	mats = [th.material(f"{name} {i}", c) for i, c in enumerate(colors)]
	mesh = th.Mesh()
	for _ in range(count):
		px, py = rng.uniform(-HALF, HALF), rng.uniform(-HALF, HALF)
		d = max(abs(px), abs(py))
		if not inner <= d <= outer:
			continue
		h = rng.uniform(0.012, tall) * (1.15 - 0.6 * (d - inner) / max(outer - inner, 0.01))
		s = rng.uniform(0.005, 0.011)
		a = rng.uniform(0, 3.14)
		dx, dy = s * cos(a), s * sin(a)
		tip = (px + rng.uniform(-0.015, 0.015), py + rng.uniform(-0.015, 0.015), h)
		mesh.face(((px - dx, py - dy, 0.003), (px + dx, py + dy, 0.003), tip), rng.randrange(len(mats)))
	mesh.create(name, mats)


def shrub(cx, cy, size, rng, name):
	"""A round bush of small leaves."""
	leaves = [th.material(f"{name} leaf {i}", c) for i, c in enumerate(
		((0.035, 0.070, 0.020), (0.055, 0.105, 0.028), (0.080, 0.140, 0.035), (0.120, 0.185, 0.050)))]
	mesh = th.Mesh()
	for _ in range(int(900 * size / 0.12)):
		v = Vector((rng.gauss(0, 1), rng.gauss(0, 1), abs(rng.gauss(0, 1)))).normalized()
		r = size * rng.uniform(0.55, 1.0)
		c = Vector((cx, cy, size * 0.8)) + Vector((v.x * r, v.y * r, v.z * r * 0.9 - size * 0.25))
		if c.z < 0.004:
			continue
		s = rng.uniform(0.010, 0.020)
		a = rng.uniform(0, 6.28)
		u = Vector((cos(a), sin(a), rng.uniform(-0.5, 0.5))).normalized() * s
		w = v.cross(u).normalized() * s * 0.7
		mesh.face((c - u, c + w, c + u, c - w), min(3, int((v.z + 1) * 2)) if rng.random() < .8 else rng.randrange(4))
	mesh.create(name, leaves)


def flowers(points, rng, name):
	mats = [th.material(f"{name} {i}", c) for i, c in enumerate(
		((0.70, 0.62, 0.20), (0.75, 0.75, 0.70), (0.55, 0.12, 0.10), (0.35, 0.20, 0.55)))]
	mesh = th.Mesh()
	for (x, y) in points:
		h = rng.uniform(0.025, 0.06)
		s = 0.013
		col = rng.randrange(len(mats))
		mesh.face(((x - s, y, h), (x, y - s, h + 0.004), (x + s, y, h), (x, y + s, h + 0.004)), col)
	mesh.create(name, mats)


def dirt_material(name):
	"""Trodden earth that thins out into the map's grass: alpha by noise, strongest by the walls."""
	mat = bpy.data.materials.new(name)
	mat.use_nodes = True
	nodes, link = mat.node_tree.nodes, mat.node_tree.links.new
	shader = nodes["Principled BSDF"]
	shader.inputs["Roughness"].default_value = 0.95
	coords = nodes.new("ShaderNodeTexCoord")
	noise = nodes.new("ShaderNodeTexNoise")
	noise.inputs["Scale"].default_value = 6
	noise.inputs["Detail"].default_value = 10
	link(coords.outputs["Object"], noise.inputs["Vector"])
	ramp = nodes.new("ShaderNodeValToRGB")
	ramp.color_ramp.elements[0].color = (0.165, 0.120, 0.072, 1)
	ramp.color_ramp.elements[1].color = (0.300, 0.235, 0.150, 1)
	link(noise.outputs["Fac"], ramp.inputs["Fac"])
	link(ramp.outputs["Color"], shader.inputs["Base Color"])
	# the object's vertex colour (red) says how much earth shows; noise frays it
	attr = nodes.new("ShaderNodeVertexColor")
	attr.layer_name = "Wear"
	grain = nodes.new("ShaderNodeTexNoise")
	grain.inputs["Scale"].default_value = 28
	grain.inputs["Detail"].default_value = 6
	link(coords.outputs["Object"], grain.inputs["Vector"])
	mix = nodes.new("ShaderNodeMath")
	mix.operation = "MULTIPLY_ADD"
	link(grain.outputs["Fac"], mix.inputs[0])
	mix.inputs[1].default_value = 0.9
	link(attr.outputs["Color"], mix.inputs[2])
	edge = nodes.new("ShaderNodeMapRange")
	edge.inputs["From Min"].default_value = 0.45
	edge.inputs["From Max"].default_value = 0.75
	link(mix.outputs[0], edge.inputs["Value"])
	link(edge.outputs["Result"], shader.inputs["Alpha"])
	bump = nodes.new("ShaderNodeBump")
	bump.inputs["Strength"].default_value = 0.6
	link(grain.outputs["Fac"], bump.inputs["Height"])
	link(bump.outputs["Normal"], shader.inputs["Normal"])
	return mat


def worn_ground(x, y, door, rng):
	"""Earth worn bare round the house, loose stones and weeds: in uneven patches that come
	and go along the walls (here up to the wall grass, there earth reaching out), not a band."""
	from math import atan2, exp, pi
	waves = [(k, rng.uniform(0, 2 * pi), rng.uniform(0.5, 1.0) / k) for k in (2, 3, 5, 7, 11)]

	def reach(angle):  # how far the earth reaches out from the wall in that direction
		v = sum(a * sin(k * angle + ph) for k, ph, a in waves)
		return 0.10 + 0.13 * v

	blobs = []  # patches of earth further out
	for _ in range(5):
		a = rng.uniform(-pi, pi)
		r = rng.uniform(0.85, 1.25)
		blobs.append((r * x * cos(a) * 1.1, r * y * sin(a) * 1.1, rng.uniform(0.07, 0.15)))
	dx, dy = door
	blobs.append((dx + 0.10, dy + rng.uniform(-0.05, 0.05), 0.20))  # trodden in front of the door
	n = 64
	bpy.ops.mesh.primitive_grid_add(x_subdivisions=n, y_subdivisions=n, size=2 * HALF + 0.1, location=(0, 0, 0.002))
	obj = bpy.context.active_object
	obj.name = "Worn earth"
	mesh = obj.data
	layer = mesh.color_attributes.new("Wear", "FLOAT_COLOR", "POINT")
	for i, v in enumerate(mesh.vertices):
		px, py = v.co.x, v.co.y
		wall = max(abs(px) - x, abs(py) - y, 0)
		w = max(0.0, 1 - wall / max(reach(atan2(py, px)), 0.001)) if reach(atan2(py, px)) > 0 else 0.0
		for bx, by, br in blobs:
			w = max(w, exp(-((px - bx) ** 2 + (py - by) ** 2) / (br * br)))
		w *= max(0.0, min(1.0, (HALF + 0.02 - max(abs(px), abs(py))) / 0.06))
		layer.data[i].color = (w, w, w, 1)
	mesh.materials.append(dirt_material("Worn earth"))
	stones = [th.material(f"Loose stone {i}", c, 70) for i, c in enumerate(
		((0.240, 0.225, 0.195), (0.290, 0.270, 0.230), (0.205, 0.200, 0.185)))]
	loose = th.Mesh()
	for _ in range(4):  # a few heaps of stones and pebbles, not a row
		a = rng.uniform(-pi, pi)
		cx0, cy0 = (x + 0.06) * cos(a) * 1.15, (y + 0.06) * sin(a) * 1.15
		for _ in range(rng.randrange(6, 20)):
			cx, cy = cx0 + rng.gauss(0, 0.05), cy0 + rng.gauss(0, 0.05)
			if max(abs(cx), abs(cy)) > HALF - 0.03 or (abs(cx) < x + 0.01 and abs(cy) < y + 0.01):
				continue
			size = rng.uniform(0.008, 0.03)
			loose.box((cx - size, cy - size * rng.uniform(0.6, 1), 0),
				(cx + size, cy + size, size * rng.uniform(0.6, 1.2)), rng.randrange(3))
	loose.create("Loose stones", stones, 0.004)
	greens = ((0.060, 0.130, 0.028), (0.095, 0.200, 0.042), (0.140, 0.260, 0.055))
	mats = [th.material(f"Weeds {i}", c) for i, c in enumerate(greens)]
	weeds = th.Mesh()
	for _ in range(9):  # clumps of weeds and tall grass at the walls, here and there
		a = rng.uniform(-pi, pi)
		cx0 = max(-x - 0.05, min(x + 0.05, 1.3 * x * cos(a)))
		cy0 = max(-y - 0.05, min(y + 0.05, 1.3 * y * sin(a)))
		size = rng.uniform(0.05, 0.13)
		for _ in range(int(2500 * size)):
			px, py = cx0 + rng.gauss(0, size), cy0 + rng.gauss(0, size)
			if max(abs(px), abs(py)) > HALF or (abs(px) < x - 0.01 and abs(py) < y - 0.01):
				continue
			h = rng.uniform(0.02, 0.08)
			sz = rng.uniform(0.005, 0.011)
			b = rng.uniform(0, 3.14)
			ex, ey = sz * cos(b), sz * sin(b)
			tip = (px + rng.uniform(-0.015, 0.015), py + rng.uniform(-0.015, 0.015), h)
			weeds.face(((px - ex, py - ey, 0.003), (px + ex, py + ey, 0.003), tip), rng.randrange(3))
	weeds.create("Weeds", mats)

def ground_items(kind):
	rng = random.Random(7 if choice == "D" else 11)
	greens = ((0.060, 0.130, 0.028), (0.095, 0.200, 0.042), (0.140, 0.260, 0.055), (0.190, 0.300, 0.075))
	x, y = (0.72, 0.68) if choice == "D" else (0.68, 0.73)
	wall = max(x, y)
	if kind in ("lawn", "garden"):
		plate(feather=True)
		blades(9000, rng, 0.0, HALF - 0.03, 0.05, greens, "Grass blades")
	if kind == "worn":
		door = (x, 0.23) if choice == "D" else (x + 0.24, -0.34)
		worn_ground(x, y, door, rng)
		shrub(-HALF + 0.13, HALF - 0.16, 0.11, rng, "Bush")
	if kind == "tufts":
		blades(12000, rng, wall - 0.02, HALF + 0.02, 0.07, greens, "Grass tufts")
	if kind in ("garden", "tufts"):
		# bushes at the corners that are free of the door, flowers along the walls
		spots = [(-x - 0.10, y + 0.06, 0.15), (x + 0.10, y + 0.10, 0.12), (-x - 0.08, -y - 0.10, 0.14), (x + 0.12, -y + 0.25, 0.10)]
		for i, (cx, cy, s) in enumerate(spots):
			shrub(max(-HALF + s, min(HALF - s, cx)), max(-HALF + s, min(HALF - s, cy)), s, rng, f"Bush {i}")
		pts = []
		for _ in range(220):
			side = rng.randrange(4)
			t = rng.uniform(-0.6, 0.6)
			off = rng.uniform(0.04, 0.11)
			pts.append({0: (x + off, t), 1: (-x - off, t), 2: (t, y + off), 3: (t, -y - off)}[side])
		flowers(pts, rng, "Flowers")


def render():
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.object.delete(use_global=False)
	scene = bpy.context.scene
	th.house(choice)
	if ground != "none":
		ground_items(ground)
	th.lighting(scene)
	scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.58
	scene.render.engine = "CYCLES"
	scene.cycles.samples = 32
	scene.cycles.use_denoising = True
	scene.cycles.seed = 0
	scene.render.resolution_x = scene.render.resolution_y = 256
	scene.render.resolution_percentage = 100
	scene.render.image_settings.color_mode = "RGBA"
	scene.render.film_transparent = True
	scene.view_settings.view_transform = "AgX"
	scene.view_settings.look = "AgX - Medium High Contrast"
	data = bpy.data.cameras.new("Isometric")
	data.type = "ORTHO"
	data.ortho_scale = sqrt(8) / 1.075
	data.shift_y = 0.25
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
	choice, ground, out = args[0].upper(), args[1], Path(args[2])
	render()
