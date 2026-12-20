# SPDX-License-Identifier: GPL-2.0-or-later
"""Blender 2.79: goods icon 091 (beer), a pewter stein with a head of foam.

The game has no 3D beer mug, and the scene of the old icon (Jana Weigel, 2016) is lost. The
stein is turned from the outline of eoc's mug drawing (eoc/gui/icons/buildmenu/mug.xcf in the
gfx repository, the mug of the tavern's build-menu icon), its handle following the drawing's,
and is put in Jana Weigel's brewery build-menu scene in place of the barrel, to be lit and
seen as her icons are. Run by compose_from_game.py before render_original_scene.py:

    blender -b brewery_buildmenuIcon.blend --python beer_stein.py --python render_original_scene.py -- OPTIONS
"""
import json
import math
import sys

import bpy

options = json.loads(sys.argv[sys.argv.index('--') + 1])
scene = bpy.context.scene

# measured on mug.xcf (400 px): the left edge of the body layer (3) per row, top rim to foot,
# and the centre line of the handle per row, top to bottom
PROFILE = [(44, 108), (56, 105), (64, 104), (72, 105), (80, 105), (88, 107), (96, 110), (112, 111),
           (128, 110), (152, 110), (176, 112), (200, 113), (224, 114), (248, 112), (264, 111), (280, 112),
           (296, 114), (312, 115), (320, 112), (328, 110), (336, 106), (344, 102), (352, 97), (360, 96),
           (368, 97), (376, 102), (382, 110)]
HANDLE = [(92, 282), (100, 330), (110, 355), (124, 368), (140, 376), (160, 381), (184, 384), (208, 383),
          (232, 378), (248, 371), (262, 355), (276, 330), (290, 290)]
PX = 100.0      # drawing pixels per Blender unit
AXIS = 200      # x of the mug's axis in the drawing
FOOT = 384      # y of the foot in the drawing
SQUASH = .91    # the drawing's heights are foreshortened by its view from above
WIDEN = 1.25    # as squat as the old icon's stein
HANDLE_RADIUS = .16
TURN = 20       # degrees, the handle a little towards the viewer
PEWTER = (.47, .47, .40)
FOAM_SHAPE = (1.15, .6, 0)    # radius over the rim, height, lift
BUBBLES = (.6, .45)           # size and depth of the foam's lumps


def z_of(y):
    return (FOOT - y) / PX / SQUASH


barrel = scene.objects['barrel']
place = barrel.matrix_world.to_translation()
place.z = 0
for obj in scene.objects:
    if obj.type in ('MESH', 'CURVE', 'META', 'SURFACE') and obj.name != 'Ground':
        obj.hide_render = True

pewter = bpy.data.materials.new('pewter')
pewter.diffuse_color = PEWTER
pewter.specular_intensity = .7
pewter.specular_hardness = 35
foam_material = bpy.data.materials.new('foam')
foam_material.diffuse_color = (.98, .96, .9)
foam_material.specular_intensity = .15
foam_material.emit = .12

# body: the outline turned round the axis, closed at the top and the foot
SEGMENTS = 48
rows = [(z_of(y), (AXIS - x) / PX * WIDEN) for y, x in PROFILE]
rows = [(rows[0][0] - .06, rows[0][1] - .1)] + rows + [(0, rows[-1][1] - .3), (0, 0)]
verts, faces = [], []
for z, r in rows:
    for i in range(SEGMENTS):
        a = 2 * math.pi * i / SEGMENTS
        verts.append((r * math.cos(a), r * math.sin(a), z))
for j in range(len(rows) - 1):
    for i in range(SEGMENTS):
        a, b = j * SEGMENTS + i, j * SEGMENTS + (i + 1) % SEGMENTS
        faces.append((a, b, b + SEGMENTS, a + SEGMENTS))
mesh = bpy.data.meshes.new('stein')
mesh.from_pydata(verts, [], faces)
mesh.materials.append(pewter)
for poly in mesh.polygons:
    poly.use_smooth = True
body = bpy.data.objects.new('stein', mesh)
scene.objects.link(body)

# handle: a round tube along the drawing's handle, in the plane through the axis
curve = bpy.data.curves.new('handle', 'CURVE')
curve.dimensions = '3D'
curve.bevel_depth = HANDLE_RADIUS
curve.bevel_resolution = 4
spline = curve.splines.new('POLY')
spline.points.add(len(HANDLE) - 1)
for point, (y, x) in zip(spline.points, HANDLE):
    point.co = ((x - AXIS) / PX * WIDEN, 0, z_of(y), 1)
spline.use_smooth = True
curve.materials.append(pewter)
handle = bpy.data.objects.new('handle', curve)
scene.objects.link(handle)

# foam: a lumpy dome swelling over the rim
top_z, top_r = rows[1]
bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=24, size=1)
foam = bpy.context.active_object
foam.name = 'foam'
radius, height, lift = FOAM_SHAPE
for v in foam.data.vertices:
    x, y, z = v.co
    z = z * height if z > 0 else z * .35   # the lower half is the edge rolled over the rim
    v.co = (x * top_r * radius, y * top_r * radius, top_z + lift + z)
for poly in foam.data.polygons:
    poly.use_smooth = True
foam.data.materials.append(foam_material)
texture = bpy.data.textures.new('bubbles', 'CLOUDS')
texture.noise_scale, strength = BUBBLES
texture.noise_type = 'SOFT_NOISE'
displace = foam.modifiers.new('bubbles', 'DISPLACE')
displace.texture = texture
displace.strength = strength
displace.mid_level = .5
foam.modifiers.new('smooth', 'SUBSURF').levels = 1

for obj in (body, handle, foam):
    obj.layers = scene.layers[:]
    obj.location = place
    obj.rotation_euler.z = math.radians(TURN)
