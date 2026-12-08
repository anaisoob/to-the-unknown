# SPDX-License-Identifier: GPL-2.0-or-later
"""The Merchants' public bath (AndyMender's model, the fork's as_bath) with ground that fits
the map: its stone platform no longer fills the whole field; round it grass thins out into
the map's grass, a path of slabs leads to the door, bushes at two corners.

blender -b --factory-startup --disable-autoexec BLEND --python render.py -- OUT

BLEND: the fork's external/uh-gfx/pioneer-static/publicbath.blend (not in git). Its camera,
lights and materials are used as they are; OUT gets 45.png ... 315.png, 256x256.
"""
import math
import sys
from pathlib import Path
from random import Random

import bpy

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import ground  # noqa: E402

HALF = 1.0       # the 2x2 field in this scene's units
PLATFORM = .84   # what is left of the platform (it covered the whole field)


def main(out):
	scene = bpy.context.scene
	resources = Path(bpy.data.filepath).parent / "publicbath-resources"
	for image in bpy.data.images:
		if image.source == "FILE" and not image.packed_file:
			path = resources / Path(image.filepath).name
			if path.is_file():
				image.filepath = str(path)
				image.reload()
	platform = bpy.data.objects["Grid.007"]
	platform.scale.x *= PLATFORM
	platform.scale.y *= PLATFORM
	rng = Random(3313)
	edge = HALF * PLATFORM

	def on_path(x, y):  # the door is at -x
		return x < -edge + .02 and abs(y) < .16 + .02 * math.sin(11 * x)

	ground.slabs(rng, HALF, on_path, .8)
	ground.grass(rng, HALF, lambda x, y: (abs(x) > edge - .02 or abs(y) > edge - .02) and not on_path(x, y),
		45000, 1.0, lambda x, y: max(abs(x), abs(y)) < edge + .12)
	ground.bushes(rng, ((.86, .86, .11), (.86, -.88, .09), (-.9, .85, .1)))
	scene.render.resolution_x = scene.render.resolution_y = 256
	scene.render.resolution_percentage = 100
	scene.render.film_transparent = True
	scene.render.image_settings.file_format = "PNG"
	scene.render.image_settings.color_mode = "RGBA"
	scene.cycles.samples = 128
	scene.cycles.seed = 0
	rig = scene.camera.parent
	start = rig.rotation_euler.z
	out.mkdir(parents=True, exist_ok=True)
	for view, angle in enumerate((45, 135, 225, 315)):
		rig.rotation_euler.z = start + math.radians(view * 90)  # as the fork's render_hd_publicbath.py
		scene.render.filepath = str(out / f"{angle}.png")
		bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
	main(Path(sys.argv[sys.argv.index("--") + 1]))
