# SPDX-License-Identifier: CC-BY-SA-3.0
"""Render the "unpaid" status icon: the money sack of the fork's GUI (Andreas Lis,
uh-gfx dauerflucher/gui/moneysack-BLENDER_v248.blend) with the coins in its opening, turning
once round, and a red cross that stays in front of it. Blender 2.79 (Blender Internal, the
scene's own materials and lamps):

  blender-2.79 -b <uh-gfx>/dauerflucher/gui/moneysack-BLENDER_v248.blend --python render.py -- OUT FRAMES

writes OUT/NNN.png (512x512); fit.py makes the 128x128 frames of the game from them.
"""
import math
import sys

import bpy
from mathutils import Matrix, Vector

out, frames = sys.argv[sys.argv.index('--') + 1:][:2]
frames = int(frames)
scene = bpy.context.scene
scene.render.engine = 'BLENDER_RENDER'
scene.render.resolution_x = scene.render.resolution_y = 512
scene.render.resolution_percentage = 100
scene.render.alpha_mode = 'TRANSPARENT'
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.use_antialiasing = True
scene.render.antialiasing_samples = '16'
scene.layers = [True] * 20  # every layer (the lamps sit on others)

bag = bpy.data.objects['Cylinder']
coins = [o for o in bpy.data.objects if o.name.startswith('Cylinder.')]
top = [o for o in coins if o.location.z > 2.5]  # the coins in the opening; the heap beside it goes
for o in coins:
	o.hide_render = o not in top
# the camera of the scene, a little wider: the sack turns and the cross needs room
camera = scene.camera
if camera.data.type == 'ORTHO':
	camera.data.ortho_scale *= 1.6
else:
	camera.data.lens /= 1.6

# the sack and its coins turn round the middle of the sack
corners = [bag.matrix_world * Vector(c) for c in bag.bound_box]
middle = sum(corners, Vector()) / 8
pivot = bpy.data.objects.new('pivot', None)
scene.objects.link(pivot)
pivot.location = (middle.x, middle.y, 0)
scene.update()
for o in [bag] + top:
	world = o.matrix_world.copy()
	o.parent = pivot
	o.matrix_parent_inverse = pivot.matrix_world.inverted()
	o.matrix_world = world

# the cross: two bevelled red bars in a plane facing the camera, at the sack's lower right
red = bpy.data.materials.new('cross red')
red.diffuse_color = (0.55, 0.035, 0.035)
red.diffuse_intensity = 0.75
red.specular_color = (1, 0.8, 0.8)
red.specular_intensity = 0.35
red.specular_hardness = 40
cam = camera.matrix_world
right = (cam.to_3x3() * Vector((1, 0, 0))).normalized()
up = (cam.to_3x3() * Vector((0, 1, 0))).normalized()
toward = (cam.to_3x3() * Vector((0, 0, 1))).normalized()  # from the scene to the camera
centre = Vector((middle.x, middle.y, min(c.z for c in corners))) + right * 1.45 + up * 0.6 + toward * 2.2
facing = Matrix((right, up, toward)).transposed().to_4x4()
for angle in (45, -45):
	bpy.ops.mesh.primitive_cube_add(location=centre)
	bar = bpy.context.active_object
	bar.matrix_world = Matrix.Translation(centre) * facing * Matrix.Rotation(math.radians(angle), 4, "Z")

	bar.scale = (1.3, 0.25, 0.25)
	bevel = bar.modifiers.new('bevel', 'BEVEL')
	bevel.width = 0.07
	bevel.segments = 3
	bar.data.materials.append(red)
	for poly in bar.data.polygons:
		poly.use_smooth = True
	bar.data.use_auto_smooth = True

for i in range(frames):
	pivot.rotation_euler.z = 2 * math.pi * i / frames
	scene.render.filepath = '%s/%03d.png' % (out, i)
	bpy.ops.render.render(write_still=True)
