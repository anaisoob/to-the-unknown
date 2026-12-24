# SPDX-License-Identifier: GPL-2.0-or-later
"""Renders riidom's pioneer house (as_hut2) in Blender 2.79 Internal, its 2x2 ground where the
other pioneer huts have theirs. Writes 45.png ... 315.png (384x320) into OUT:

    blender -b uh_pioneer_house_01_A.blend --python art/pioneer-hut2/render.py -- OUT

The fork's render (development/render_hd_pioneer.py there) is the same but for the lift: it
raised the house 1.22157 instead of 0.828, which put its ground 30 px (15 on screen) above
the place the game draws the building's tiles, so the house stood on the back half of its
tiles in every view, its well outside them.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

LIFT = 0.828  # the ground at y 159..286 in the image, as in Kaschte's huts (as_hut0, as_hut1)


def main():
	out = sys.argv[sys.argv.index('--') + 1]
	assert bpy.app.version < (2, 80, 0)
	scene = bpy.context.scene
	assert scene.render.engine == 'BLENDER_RENDER'
	scene.render.resolution_x, scene.render.resolution_y = 384, 320
	scene.render.resolution_percentage = 100
	scene.camera.data.sensor_fit = 'VERTICAL'
	scene.camera.data.ortho_scale = 2.83 * 160 / 128
	scene.camera.location += scene.camera.rotation_euler.to_matrix() * Vector((0, .7075, 0))
	scene.render.image_settings.file_format = 'PNG'
	scene.render.image_settings.color_mode = 'RGBA'
	scene.render.alpha_mode = 'TRANSPARENT'
	scene.render.use_stamp = False
	scene.render.use_antialiasing = True
	scene.render.antialiasing_samples = '16'
	for obj in scene.objects:  # the grass helper's hair renders broken
		for modifier in list(obj.modifiers):
			if modifier.type == 'PARTICLE_SYSTEM' and modifier.particle_system.settings.type == 'HAIR':
				obj.modifiers.remove(modifier)
	bpy.data.objects['Plane.003'].hide_render = True
	bpy.data.materials['Material.001'].use_only_shadow = True
	objects = [obj for obj in scene.objects if obj.type == 'MESH']
	originals = {obj.name: obj.matrix_world.copy() for obj in objects}
	for obj in objects:
		obj.parent = None
		obj.matrix_world = originals[obj.name]
	for index, angle in enumerate((45, 135, 225, 315)):
		rotation = Matrix.Rotation(math.radians(90 + index * 90), 4, 'Z')
		for obj in objects:
			obj.matrix_world = rotation * originals[obj.name]
			obj.matrix_world.translation.z += LIFT
		scene.render.filepath = os.path.join(os.path.abspath(out), '%d.png' % angle)
		bpy.ops.render.render(write_still=True)


main()
