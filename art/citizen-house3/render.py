# SPDX-License-Identifier: GPL-2.0-or-later
"""The Citizens' sandstone house as_stonehouse3 with windows that read as windows and ground
that fades into the grass.

blender -b --factory-startup --disable-autoexec --python render.py -- GROUND WINDOWS OUT
GROUND paved (the fork's square of sandstone paving), tufts or worn (as art/citizen-townhouses);
WINDOWS dark (the fork's) or frames (light glass, white frames); OUT a folder for 45.png ... 315.png.

The house is the fork's external/uh-gfx/citizen-house3-review/stonehouse3-sandstone.blend
(rendered there by development/render_hd_citizen_house3.py), opened and changed here.
"""
import random
import sys
from math import cos, radians, sin, sqrt
from pathlib import Path

import bpy

HERE = Path(__file__).resolve().parent
sys.path.insert(0, str(HERE.parent / "citizen-townhouses"))
import render as townhouse  # noqa: E402  (the townhouses' ground)

BLEND = HERE.parents[2] / "unknown-horizons/external/uh-gfx/citizen-house3-review/stonehouse3-sandstone.blend"
HEADINGS = (45, 135, 225, 315)
X, Y = 0.92, 0.88  # the walls, from the ashlar's extent
GREENS = ((0.060, 0.130, 0.028), (0.095, 0.200, 0.042), (0.140, 0.260, 0.055), (0.190, 0.300, 0.075))


def shade(name, color, roughness=None, specular=None):
	bsdf = bpy.data.materials[name].node_tree.nodes["Principled BSDF"]
	bsdf.inputs["Base Color"].default_value = (*color, 1)
	if roughness is not None:
		bsdf.inputs["Roughness"].default_value = roughness
	if specular is not None:
		bsdf.inputs["Specular IOR Level"].default_value = specular


def soft_ground(kind, half):
	townhouse.HALF = half
	rng = random.Random(31 if kind == "tufts" else 37)
	if kind == "worn":
		townhouse.worn_ground(X, Y, (X + 0.12, 0.0), rng)
		townhouse.shrub(-half + 0.17, half - 0.2, 0.14, rng, "Bush")
		return
	townhouse.blades(20000, rng, max(X, Y) - 0.02, half + 0.02, 0.08, GREENS, "Grass tufts")
	spots = [(-X - 0.12, Y + 0.08, 0.17), (-X - 0.10, -Y - 0.12, 0.16), (X + 0.12, -Y - 0.10, 0.13),
	         (X + 0.10, Y + 0.12, 0.12)]
	for i, (cx, cy, s) in enumerate(spots):
		townhouse.shrub(max(-half + s, min(half - s, cx)), max(-half + s, min(half - s, cy)), s, rng, f"Bush {i}")


def render(ground, style, out):
	bpy.ops.wm.open_mainfile(filepath=str(BLEND), load_ui=False)
	scene = bpy.context.scene
	camera = scene.camera
	if style == "frames":
		shade("Glazing and oak 1", (0.055, 0.075, 0.095), 0.08, 0.9)
		shade("Joinery 3", (0.62, 0.60, 0.55), 0.6)  # the window frames (1 and 2: the door)
	if ground != "paved":
		scene.objects["Weathered sandstone paving"].hide_render = True
		soft_ground(ground, 0.93 * camera.data.ortho_scale / (sqrt(8) / 1.075))
	scene.cycles.seed = 0
	out.mkdir(parents=True, exist_ok=True)
	for index, heading in enumerate(HEADINGS):
		a = radians(-45 - 90 * index)
		camera.location = (8 * cos(a), 8 * sin(a), 8 / sqrt(3))
		camera.rotation_euler = (-camera.location).to_track_quat("-Z", "Y").to_euler()
		scene.render.filepath = str(out / f"{heading}.png")
		bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
	ground, style, out = sys.argv[sys.argv.index("--") + 1:]
	render(ground, style, Path(out))
