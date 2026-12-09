# SPDX-License-Identifier: GPL-2.0-or-later
"""The Citizens' house as_stonehouse2 (dark slate) and as_stonehouse5 (warm slate) with
windows that read as windows and ground that fades into the grass.

blender -b --factory-startup --disable-autoexec --python render.py -- SLATE GROUND WINDOWS OUT
SLATE dark or warm; GROUND courtyard (the fork's paved square), tufts or worn (as
art/citizen-townhouses); WINDOWS dark (the fork's), frames or shutters (art/citizen-townhouses/
windows.py; the arched upper windows get light glass and white bars, shutters only below);
OUT a folder for 45.png ... 315.png.

The house is house2.py, the fork's development/render_hd_citizen_house2.py.
"""
import random
import sys
from math import cos, pi, radians, sin, sqrt
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
# the townhouses' folder first: its render.py is the one imported here, not this file
sys.path.insert(0, str(HERE))
sys.path.insert(0, str(HERE.parent / "citizen-townhouses"))
import windows  # noqa: E402

import house2 as h2  # noqa: E402
import render as townhouse  # noqa: E402  (the townhouses' ground)

# the townhouses' camera frames the field as +-0.93; this house's camera is 3.55 wide, not sqrt(8)/1.075
HALF = 0.93 * 3.55 / (sqrt(8) / 1.075)
_original_recess = h2.recess


def light_recess(glass, trim, timber, project, opening):
	"""The arched windows: the fork's sandstone surround, white bars and a white rim inside."""
	center, width, low, high, door = opening
	if windows.STYLE is None or door or low < 0.4:
		return _original_recess(glass, trim, timber, project, opening)
	scratch = h2.Mesh()  # the fork's dark bars go nowhere
	_original_recess(glass, trim, scratch, project, opening)
	frames = windows._frames
	f, d0, d1 = 0.016, 0.004, 0.016
	radius = width / 2
	spring = high - radius
	frames.box((center - 0.006, d0, low), (center + 0.006, d1, high), 0, project)
	frames.box((center - radius, d0, spring - 0.006), (center + radius, d1, spring + 0.006), 0, project)
	frames.box((center - radius, d0, low), (center + radius, d1, low + f), 0, project)
	for sign in (-1, 1):
		a, b = sorted((center + sign * radius, center + sign * (radius - f)))
		frames.box((a, d0, low), (b, d1, spring), 0, project)
	arc = [(center + radius * cos(i * pi / 8), spring + radius * sin(i * pi / 8)) for i in range(9)]
	inner = [(center + (radius - f) * cos(i * pi / 8), spring + (radius - f) * sin(i * pi / 8)) for i in range(9)]
	for i in range(8):
		frames.face(tuple(project(u, d1, z) for u, z in (arc[i], arc[i + 1], inner[i + 1], inner[i])), 0)


def soft_ground(kind):
	"""The townhouses' tufts or worn earth, on this house's larger field."""
	townhouse.HALF = HALF
	rng = random.Random(23 if kind == "tufts" else 29)
	x, y = h2.X, h2.Y
	greens = ((0.060, 0.130, 0.028), (0.095, 0.200, 0.042), (0.140, 0.260, 0.055), (0.190, 0.300, 0.075))
	if kind == "worn":
		townhouse.worn_ground(x, y, (x + 0.12, 0.0), rng)
		townhouse.shrub(-HALF + 0.17, HALF - 0.2, 0.14, rng, "Bush")
		return
	townhouse.blades(20000, rng, max(x, y) - 0.02, HALF + 0.02, 0.08, greens, "Grass tufts")
	spots = [(-x - 0.12, y + 0.08, 0.17), (-x - 0.10, -y - 0.12, 0.16), (x + 0.12, -y - 0.10, 0.13),
	         (x + 0.10, y + 0.12, 0.12)]
	for i, (cx, cy, s) in enumerate(spots):
		townhouse.shrub(max(-HALF + s, min(HALF - s, cx)), max(-HALF + s, min(HALF - s, cy)), s, rng, f"Bush {i}")
	points = []
	for _ in range(260):
		side = rng.randrange(4)
		t = rng.uniform(-0.75, 0.75)
		off = rng.uniform(0.05, 0.13)
		if side == 0 and abs(t) < 0.25:  # not in front of the door
			continue
		points.append({0: (x + off, t), 1: (-x - off, t), 2: (t, y + off), 3: (t, -y - off)}[side])
	townhouse.flowers(points, rng, "Flowers")


def render(slate, ground, style, out):
	bpy.ops.object.select_all(action="SELECT")
	bpy.ops.object.delete(use_global=False)
	windows.use(style)
	h2.trim_opening = windows.opening  # the ground floor's square windows and the door
	h2.recess = light_recess
	if ground != "courtyard":
		h2.courtyard = lambda rng, stone, grass: None
	h2.house(slate == "warm")
	if windows.STYLE:
		glass = bpy.data.materials["Dark window recesses"]
		bsdf = glass.node_tree.nodes["Principled BSDF"]
		bsdf.inputs["Base Color"].default_value = (0.055, 0.075, 0.095, 1)
		bsdf.inputs["Roughness"].default_value = 0.08
		bsdf.inputs["Specular IOR Level"].default_value = 0.9
	windows.finish()
	if ground != "courtyard":
		soft_ground(ground)
	scene = bpy.context.scene
	h2.lighting(scene)
	scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = 0.60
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
	data.ortho_scale = 3.55
	data.shift_y = 0.238
	camera = bpy.data.objects.new("Isometric", data)
	scene.collection.objects.link(camera)
	scene.camera = camera
	out.mkdir(parents=True, exist_ok=True)
	for index, heading in enumerate(h2.HEADINGS):
		a = radians(-45 - 90 * index)
		camera.location = (8 * cos(a), 8 * sin(a), 8 / sqrt(3))
		camera.rotation_euler = (-camera.location).to_track_quat("-Z", "Y").to_euler()
		scene.render.filepath = str(out / f"{heading}.png")
		bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
	slate, ground, style, out = sys.argv[sys.argv.index("--") + 1:]
	render(slate, ground, style, Path(out))
