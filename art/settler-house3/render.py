# SPDX-License-Identifier: GPL-2.0-or-later
"""Renders the settlers' half-timbered house (as_house3) in Blender 2.79 Internal: manthus's
half-timbered house (Tavern2-BLENDER_v254.blend) set into Janexx's settler house scene,
whose camera, lamps, ground and thatch it takes, so that it looks like the other settlers'
houses. Run in Janexx's scene from the fork's external/uh-gfx folder; writes 45.png ...
315.png (256x256) into OUT:

    cd ../unknown-horizons/external/uh-gfx
    blender -b pioneer-static/settler-house-janexx-1.blend --python render.py -- TAVERN2 OUT

What changes in manthus's house: its upper storey goes (as two storeys it looked like the
game's tavern, the same author's other house), the roof comes down onto the ground floor,
whose walls go out to where the upper storey's were and are 1.3 times as high; it is 1.38
times as big (the size of Janexx's houses); the barrels at the door go; its plaster, timbers and windows get Janexx's white, wood and glass; its tile roof, of
which the model has only the slope its own camera saw, becomes a thatch roof over both slopes
(the hull of one slope and of its mirror image, with Janexx's reed, the straws running down
the slope); and it gets Janexx's chimney on its ridge.
"""
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

SCALE = 1.38
Z1, Z2 = 0.44, 0.83  # the upper storey (its windows, beams and walls) in the model
JETTY = 0.385        # below it the ground floor
WIDEN = 1.19         # the ground floor's walls out to the upper storey's (0.37 -> 0.44)
TALL = 1.3           # the ground floor's height
GROW = 1.03  # the thatch a little thicker than the tiles it covers
STRAW = 0.6  # the size of the reed picture on the roof, in Blender units
MATERIALS = {'Material': 'white', 'wood.001': 'wood', 'glass': 'glass', 'wood.002': 'wood'}


def thatch(scene, slope, mirror):
	"""A thatch roof over one slope of tiles (mirror -1: over the other side of the ridge)."""
	tiles = bmesh.new()
	tiles.from_mesh(slope.to_mesh(scene, True, 'RENDER'))
	bmesh.ops.transform(tiles, matrix=Matrix.Scale(mirror, 4, (1, 0, 0)) * slope.matrix_world, verts=tiles.verts)
	hull = bmesh.ops.convex_hull(tiles, input=tiles.verts)
	roof = bmesh.new()
	new_verts = {}
	for face in (g for g in hull['geom'] if isinstance(g, bmesh.types.BMFace)):
		verts = [new_verts.setdefault(v, roof.verts.new(v.co)) for v in face.verts]
		try:
			roof.faces.new(verts)
		except ValueError:  # the same face twice
			pass
	tiles.free()
	centre = sum((v.co for v in roof.verts), Vector()) / len(roof.verts)
	for v in roof.verts:
		v.co = centre + (v.co - centre) * GROW
	bmesh.ops.recalc_face_normals(roof, faces=roof.faces)
	mesh = bpy.data.meshes.new('thatch %d' % mirror)
	roof.to_mesh(mesh)
	roof.free()
	mesh.materials.append(bpy.data.materials['reed'])
	mesh.uv_textures.new('thatch')
	uvs = mesh.uv_layers['thatch']
	for poly in mesh.polygons:  # each face on its own plane, the picture's v down the slope
		down = Vector((0, 0, -1)) - poly.normal * -poly.normal.z
		down = down.normalized() if down.length > 1e-4 else Vector((1, 0, 0))
		across = poly.normal.cross(down)
		for loop in poly.loop_indices:
			co = mesh.vertices[mesh.loops[loop].vertex_index].co
			uvs.data[loop].uv = (co.dot(across) / STRAW, co.dot(down) / STRAW)
	obj = bpy.data.objects.new(mesh.name, mesh)
	scene.objects.link(obj)
	obj.layers = [i == 0 for i in range(20)]
	return obj


def one_storey(objects):
	"""What lies wholly in the upper storey goes, what is above it comes down by its height
	(the walls through it get shorter); the ground floor gets wider and taller."""
	h = Z2 - Z1
	for obj in list(objects):
		if obj.type != 'MESH' or obj.name == 'Plane':
			continue
		m = obj.matrix_world
		zs = [(m * v.co).z for v in obj.data.vertices]
		if obj.name == 'barrel' or (zs and min(zs) >= Z1 - 0.07 and max(zs) <= Z2 + 0.01):
			objects.remove(obj)
			bpy.data.objects.remove(obj, do_unlink=True)
			continue
		inv = m.inverted()
		for v in obj.data.vertices:  # (the model is a quarter, mirrored about x = 0, y = 0)
			w = m * v.co
			if w.z >= Z2:
				w.z -= h
			elif w.z > Z1:
				w.z = Z1
			if w.z < JETTY:
				w.x *= WIDEN
				w.y *= WIDEN
			w.z = w.z * TALL if w.z <= Z1 else w.z + Z1 * (TALL - 1)
			v.co = inv * w


def main():
	tavern, out = sys.argv[sys.argv.index('--') + 1:][:2]
	build(tavern)
	render(out)


def build(tavern):
	"""The house in Janexx's scene (art/village-school builds on it)."""
	assert bpy.app.version < (2, 80, 0)
	scene = bpy.context.scene
	resources = os.path.abspath('pioneer-static/settler-houses-resources')
	for image in bpy.data.images:  # Janexx's pictures (reed, ground, chimney) by their names
		path = os.path.join(resources, os.path.basename(image.filepath))
		if image.source == 'FILE' and not image.packed_file and os.path.isfile(path):
			image.filepath = path
			image.reload()
	for obj in list(scene.objects):  # Janexx's house goes, its ground and chimney stay
		if obj.type == 'MESH' and obj.name not in ('Ground', 'chimney'):
			bpy.data.objects.remove(obj, do_unlink=True)
	with bpy.data.libraries.load(tavern) as (source, loaded):
		loaded.objects = [n for n in source.objects if n not in ('Plane', 'Lamp', 'Camera')]
	one_storey(loaded.objects)
	for obj in loaded.objects:
		scene.objects.link(obj)
		obj.layers = [i == 0 for i in range(20)]
		if obj.parent is None:
			obj.matrix_world = Matrix.Scale(SCALE, 4) * obj.matrix_world
		for slot in obj.material_slots if obj.type == 'MESH' else ():
			if slot.material and slot.material.name in MATERIALS:
				slot.material = bpy.data.materials[MATERIALS[slot.material.name]]
	for material in bpy.data.materials:  # the hair grass as thick at twice the size
		if not material.strand.use_blender_units:
			material.strand.root_size *= 2
			material.strand.tip_size *= 2
	for slot in bpy.data.materials['reed'].texture_slots:
		if slot:
			slot.uv_layer = ''
	for obj in scene.objects:
		if obj.name.startswith('roof'):
			obj.hide_render = True
	slope = scene.objects['roof tile2A.001']
	roofs = [thatch(scene, slope, 1), thatch(scene, slope, -1)]
	points = [o.matrix_world * v.co for o in roofs for v in o.data.vertices]
	top = max(p.z for p in points)
	ridge = [p for p in points if p.z > top - 0.03]
	ys = [p.y for p in ridge]
	scene.objects['chimney'].location = (sum(p.x for p in ridge) / len(ridge),
			min(ys) + 0.7 * (max(ys) - min(ys)), top - 0.12)


def render(out):
	scene = bpy.context.scene
	scene.render.resolution_x = scene.render.resolution_y = 256
	scene.render.resolution_percentage = 100
	scene.render.image_settings.file_format = 'PNG'
	scene.render.image_settings.color_mode = 'RGBA'
	scene.render.alpha_mode = 'TRANSPARENT'
	scene.render.use_antialiasing = True
	scene.render.antialiasing_samples = '16'
	rig = scene.objects['Empty']  # Janexx's scene turns everything on it
	start = rig.rotation_euler.z
	for angle in (45, 135, 225, 315):
		rig.rotation_euler.z = start - math.radians(angle - 45)
		scene.update()
		scene.render.filepath = os.path.join(os.path.abspath(out), '%d.png' % angle)
		bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
	main()
