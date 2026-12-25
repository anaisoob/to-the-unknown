# SPDX-License-Identifier: GPL-2.0-or-later
"""Village schools for the higher tiers, composed from the game's own models (the gfx
repository has only Terwarf's pioneers' school): the pioneers' school's yard (Terwarf's
school.blend: log fence, swing, climbing logs, water barrel, dirt yard, the bell on its post)
with, in place of its plank hut, the settlers' half-timbered house (art/settler-house3:
manthus's house in Janexx's scene) made into a schoolhouse. Blender 2.79, in Janexx's scene,
from the fork's external/uh-gfx:

    blender -b pioneer-static/settler-house-janexx-1.blend --python render.py -- TAVERN2 SCHOOL VARIANT OUT

VARIANT, the school house:
  hut   the house 0.72 times as big where the plank hut stood, the bell on its post, the
        yard as in the pioneers' school (behind the house in the first view)
  small the house 0.72 times as big at the back, the yard turned round to the front, before
        its door; the bell in a cote on its ridge
  long  as small, but a long, low schoolhouse (one big classroom with wide windows)
Then, comma separated: nofence (no log fence), nodirt (no dirt yard: the ground of the map
shows, as round the houses), boards (a roof of boards running down the slopes, in the plank
hut's three woods, in place of the thatch), nochimney, bench (the plank hut's bench outside
by the door), tallwindows (the long walls' windows 1.15 times as tall), wall:RRGGBB (the
plaster in that colour, as a hex code).
"""
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'settler-house3'))
import render as house  # noqa: E402

TO_JANEXX = Matrix.Scale(1 / 1.5, 4)  # school.blend shows 1.5 units a tile, Janexx's scene 1
# the plank hut, its benches and the yard's particle grass (the hut gives way to the house)
HUT = ('roof', 'wall_', 'Cube', 'Board', 'Bench', 'maddow_', 'box0')
BELL_POST = ('bell', 'Cylinder', 'Cylinder.001')
# where the house stands and how it is scaled (x across the ridge, y along it, z up)
HOUSES = {
	'hut': ((0.2, 0.33), (0.72, 0.72, 0.72)),
	'small': ((-0.4, 0.12), (0.72, 0.72, 0.72)),
	'long': ((-0.42, 0.0), (0.62, 1.08, 0.78)),
}
TURN_YARD = ('small', 'long')  # the yard things turned round the middle, to the front


def box(name, lo, hi, material):
	bpy.ops.mesh.primitive_cube_add(location=[(a + b) / 2 for a, b in zip(lo, hi)])
	obj = bpy.context.object
	obj.name = name
	obj.scale = [(b - a) / 2 for a, b in zip(lo, hi)]
	obj.data.materials.append(material)
	obj.layers = [i == 0 for i in range(20)]
	return obj


def place(obj, matrix):
	"""Move a top-level object by matrix; meshes without children take it into their data,
	so that a scale that differs by axis does not turn their parts."""
	world = matrix * obj.matrix_world
	if obj.type == 'MESH' and not obj.children:
		if any(m.type in ('MIRROR', 'ARRAY') for m in obj.modifiers):  # they work about the origin
			obj.data = obj.to_mesh(bpy.context.scene, True, 'RENDER')
			for m in [m for m in obj.modifiers if m.type in ('MIRROR', 'ARRAY')]:
				obj.modifiers.remove(m)
		obj.data = obj.data.copy()
		obj.data.transform(world)
		obj.matrix_world = Matrix.Identity(4)
	else:
		obj.matrix_world = world


def school_things(school, kind, parts):
	with bpy.data.libraries.load(school) as (source, loaded):
		loaded.objects = list(source.objects)
	scene = bpy.context.scene
	turn = Matrix.Rotation(math.pi, 4, 'Z') if kind in TURN_YARD else Matrix.Identity(4)
	for obj in loaded.objects:
		if obj.type not in ('MESH', 'CURVE') or not (obj.layers[1] or obj.layers[2]):
			continue
		if obj.name.startswith(HUT) or (obj.parent is not None and obj.parent.type == 'MESH'):
			continue  # (a child moves with its parent: the barrel's water)
		if obj.name in BELL_POST and kind != 'hut':
			continue
		if 'nofence' in parts and obj.name.startswith(('fence', 'Cylinder')) and obj.name not in BELL_POST:
			continue
		for o in [obj] + list(obj.children):
			scene.objects.link(o)
			o.layers = [i == 0 for i in range(20)]
		world = obj.matrix_world.copy()
		obj.parent = None
		obj.matrix_world = world
		if obj.name == 'tent_ground' and 'nodirt' in parts:
			scene.objects.unlink(obj)
			continue
		yard = obj.name not in BELL_POST and obj.name != 'tent_ground' and not obj.name.startswith(('fence', 'Cylinder'))
		place(obj, (turn if yard else Matrix.Identity(4)) * TO_JANEXX)


def school_woods(school):
	with bpy.data.libraries.load(school) as (source, got):
		got.materials = ['wood', 'wood.1', 'wood_dark']
	return got.materials


def board(name, start, end, width, thick, material):
	"""A board from start to end (its middle line on the surface it lies on), up from it."""
	along = (end - start).normalized()
	side = Vector((0, 1, 0)) if abs(along.y) < 0.5 else Vector((1, 0, 0))
	up = along.cross(side)
	if up.z < 0:
		up = -up
	side = up.cross(along)
	length = (end - start).length
	bpy.ops.mesh.primitive_cube_add()
	obj = bpy.context.object
	obj.name = name
	basis = Matrix((along, side, up)).transposed().to_4x4()
	obj.matrix_world = Matrix.Translation((start + end) / 2 + up * thick / 2) * basis * \
		Matrix.Scale(length / 2, 4, (1, 0, 0)) * Matrix.Scale(width / 2, 4, (0, 1, 0)) * Matrix.Scale(thick / 2, 4, (0, 0, 1))
	obj.data.materials.append(material)
	obj.layers = [i == 0 for i in range(20)]
	return obj


def board_roof(school):
	"""Boards down both slopes of the thatch (which then is not drawn but keeps its shape for
	the bell cote), a little uneven, and two along the ridge."""
	scene = bpy.context.scene
	woods = school_woods(school)
	rnd = random.Random(7)
	for roof in [o for o in scene.objects if o.name.startswith('thatch')]:
		points = [roof.matrix_world * v.co for v in roof.data.vertices]
		top = max(p.z for p in points)
		ridge_x = sum(p.x for p in points if p.z > top - 0.02) / len([p for p in points if p.z > top - 0.02])
		far = max(abs(p.x - ridge_x) for p in points)
		eave = [p for p in points if abs(p.x - ridge_x) > far - 0.02]
		eave_x, eave_z = eave[0].x, max(p.z for p in eave)
		ys = [p.y for p in points]
		y0, y1 = min(ys), max(ys)
		count = int(round((y1 - y0) / 0.055))
		width = (y1 - y0) / count
		for i in range(count):
			y = y0 + (i + 0.5) * width
			over = rnd.uniform(0.0, 0.035)
			out = Vector((eave_x - ridge_x, 0, eave_z - top)).normalized()
			start = Vector((ridge_x, y, top)) + Vector((0, 0, rnd.uniform(-0.004, 0.004)))
			end = Vector((eave_x, y, eave_z)) + out * over
			board('roof board', start, end, width * 0.96, 0.022,
			      woods[rnd.choice((0, 0, 0, 0, 0, 0, 1, 2, 2, 2))])
		roof.hide_render = True
	for side in (-1, 1):  # the ridge boards
		lean = Vector((side * 0.05, 0, -0.03))
		board('ridge board', Vector((ridge_x, y0 - 0.03, top + 0.02)) + lean / 2,
		      Vector((ridge_x, y1 + 0.03, top + 0.02)) + lean / 2, 0.08, 0.02, woods[2])


def bench(school, at):
	with bpy.data.libraries.load(school) as (source, got):
		got.objects = ['Bench out']
	obj = got.objects[0]
	bpy.context.scene.objects.link(obj)
	obj.layers = [i == 0 for i in range(20)]
	world = obj.matrix_world.copy()
	obj.parent = None
	obj.matrix_world = world
	place(obj, TO_JANEXX)
	obj.data.transform(Matrix.Translation(Vector(at) - sum((v.co for v in obj.data.vertices), Vector()) / len(obj.data.vertices)))
	obj.data.transform(Matrix.Translation((0, 0, -min(v.co.z for v in obj.data.vertices))))


def bell_cote(school):
	"""A small roofed frame on the ridge, a quarter along it, with the school's bell in it."""
	scene = bpy.context.scene
	points = [o.matrix_world * v.co for o in scene.objects if o.name.startswith('thatch') for v in o.data.vertices]
	top = max(p.z for p in points)
	ridge = [p for p in points if p.z > top - 0.03]
	x = sum(p.x for p in ridge) / len(ridge)
	ys = [p.y for p in ridge]
	y = min(ys) + 0.22 * (max(ys) - min(ys))
	wood = bpy.data.materials['wood']
	z = top - 0.06
	for dy in (-0.08, 0.08):  # posts
		box('bell post', (x - 0.025, y + dy - 0.018, z), (x + 0.025, y + dy + 0.018, z + 0.27), wood)
	box('bell beam', (x - 0.03, y - 0.1, z + 0.25), (x + 0.03, y + 0.1, z + 0.28), wood)
	for side in (-1, 1):  # a little gable roof over it
		r = box('bell roof', (x - 0.09, y - 0.13, z + 0.28), (x + 0.09, y + 0.13, z + 0.295), wood)
		r.rotation_euler.y = side * math.radians(35)
		r.location.x += side * 0.055
		r.location.z += 0.03
	with bpy.data.libraries.load(school) as (source, got):
		got.objects = ['bell']
	bell = got.objects[0]
	scene.objects.link(bell)
	bell.layers = [i == 0 for i in range(20)]
	bell.parent = None
	bell.rotation_euler = (0, 0, 0)
	bell.location = (x, y, z + 0.15)
	bell.scale = [v * 0.9 for v in bell.scale]


def main():
	tavern, school, variant, out = sys.argv[sys.argv.index('--') + 1:][:4]
	parts = variant.split(',')
	kind = parts[0]
	house.build(tavern)
	scene = bpy.context.scene
	(x, y), (sx, sy, sz) = HOUSES[kind]
	where = Matrix.Translation((x, y, 0)) * Matrix.Scale(sx, 4, (1, 0, 0)) * \
		Matrix.Scale(sy, 4, (0, 1, 0)) * Matrix.Scale(sz, 4, (0, 0, 1))
	for part in parts:
		if part.startswith('wall:'):
			hexa = part[5:]
			bpy.data.materials['white'].diffuse_color = [int(hexa[i:i + 2], 16) / 255 for i in (0, 2, 4)]
	if 'nochimney' in parts:
		scene.objects.unlink(scene.objects['chimney'])
	if 'tallwindows' in parts:
		window = scene.objects['Window.003']
		lo, hi = 0.18, 0.65
		centre = Vector((0, 0, (lo + hi) / 2))
		window.matrix_world = Matrix.Translation(centre) * Matrix.Scale(1.15, 4, (0, 0, 1)) * \
			Matrix.Translation(-centre) * window.matrix_world
	ours = [o for o in scene.objects if o.type == 'MESH' and o.name != 'Ground']
	for obj in ours:
		world = obj.matrix_world.copy()
		obj.parent = None
		obj.matrix_world = world
	for obj in ours:
		place(obj, where)
	school_things(os.path.abspath(school), kind, parts)
	if 'boards' in parts:
		board_roof(os.path.abspath(school))
	if kind != 'hut':
		bell_cote(os.path.abspath(school))
	if 'bench' in parts:  # by the door, on the yard side (the door is in the middle of it)
		wall = max(v.co.x for o in scene.objects if o.name == 'house' for v in o.data.vertices)
		bench(os.path.abspath(school), (wall + 0.07, -0.5, 0))
	house.render(out)


main()
