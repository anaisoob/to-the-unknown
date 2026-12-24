# SPDX-License-Identifier: GPL-2.0-or-later
"""Renders two more pioneers' huts from Kaschte's hut scene pioneer-house-02.blend (as_hut1) in
Blender 2.79 Internal, with the fork's camera for it (development/render_hd_pioneer_houses.py
there): 384x320, the hair grass twice as thick. Writes 45.png ... 315.png into OUT:

    blender -b pioneer-house-02.blend --python art/pioneer-huts/render.py -- as_hut3 OUT
    blender -b pioneer-house-02.blend --python art/pioneer-huts/render.py -- as_hut4 OUT

as_hut3: the house alone, without its side room, its shingles the colour of straw.
as_hut4: the side room on both long sides of the house (a copy turned half round the house's
middle), the stones and the barrel that stood there taken away.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HOUSE_MIDDLE = Vector((0.0, 0.16, 0.0))  # the middle of the house's roof, seen from above


def middle(obj):
	points = [obj.matrix_world * Vector(c) for c in obj.bound_box]
	return sum(points, Vector()) / 8, points


def side_room(objects):
	"""The side room in front of the house's door side, its stones on the ground left out."""
	room = []
	for obj in objects:
		m, points = middle(obj)
		materials = {s.material.name for s in obj.material_slots if s.material}
		on_ground = max(p.z for p in points) < -0.7 and 'stone' in materials
		if -0.85 < m.x < 0.1 and -1.1 < m.y < -0.2 and not on_ground:
			room.append(obj)
	return room


def main():
	kind, out = sys.argv[sys.argv.index('--') + 1:][:2]
	assert bpy.app.version < (2, 80, 0)
	scene = bpy.context.scene
	scene.render.resolution_x, scene.render.resolution_y = 384, 320
	scene.render.resolution_percentage = 100
	camera = scene.camera.data
	camera.sensor_fit = 'VERTICAL'
	camera.ortho_scale *= 160 / 128
	camera.shift_y *= 128 / 160
	for material in bpy.data.materials:
		if not material.strand.use_blender_units:
			material.strand.root_size *= 2
			material.strand.tip_size *= 2
	scene.render.image_settings.file_format = 'PNG'
	scene.render.image_settings.color_mode = 'RGBA'
	scene.render.alpha_mode = 'TRANSPARENT'
	scene.render.use_antialiasing = True
	scene.render.antialiasing_samples = '16'
	objects = [o for o in scene.objects if o.type in ('MESH', 'CURVE')]
	for obj in objects:  # free of their parents, to be turned as one
		world = obj.matrix_world.copy()
		obj.parent = None
		obj.matrix_world = world
	room = side_room(objects)
	if kind == 'as_hut3':
		for obj in room:
			obj.hide_render = True
		shingles = bpy.data.materials['rough_wood']
		straw = (1.25, 1.1, 0.8)
		shingles.diffuse_color = [c * t for c, t in zip(shingles.diffuse_color, straw)]
		for slot in shingles.texture_slots:
			if slot and slot.texture and slot.texture.type == 'IMAGE':
				slot.texture.factor_red, slot.texture.factor_green, slot.texture.factor_blue = straw
	elif kind == 'as_hut4':
		for obj in objects:  # the stones and barrel behind the house make room for the copy
			m, _ = middle(obj)
			materials = {s.material.name for s in obj.material_slots if s.material}
			if m.x > 0.35 and m.y > 0.25 and materials <= {'stone', 'Material.010', 'Material.011'}:
				obj.hide_render = True
		turn = Matrix.Translation(HOUSE_MIDDLE) * Matrix.Rotation(math.pi, 4, 'Z') * Matrix.Translation(-HOUSE_MIDDLE)
		for obj in room:
			copy = obj.copy()
			scene.objects.link(copy)
			copy.layers = obj.layers[:]
			copy.matrix_world = turn * obj.matrix_world
			objects.append(copy)
	else:
		raise SystemExit('as_hut3 or as_hut4')
	originals = {obj.name: obj.matrix_world.copy() for obj in objects}
	for index, angle in enumerate((45, 135, 225, 315)):  # the fork's turns for this scene
		rotation = Matrix.Rotation(math.radians(index * 90), 4, 'Z')
		for obj in objects:
			obj.matrix_world = rotation * originals[obj.name]
		scene.render.filepath = os.path.join(os.path.abspath(out), '%d.png' % angle)
		bpy.ops.render.render(write_still=True)


main()
