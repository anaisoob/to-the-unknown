# SPDX-License-Identifier: GPL-2.0-or-later
"""Pose a flying dove from CC0 White Dove and Kelli Ray's CC BY 3.0 bird wings.

The original Unknown Horizons minimap dove is a flat XCF picture. The complete
source wing meshes retain their roots and individual flight feathers. Fit the
wing roots to the shoulders of the posed dove. The olive sprig is modelled here.
"""

import argparse
import math
import sys
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector


def import_meshes(path):
    previous = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    imported = set(bpy.context.scene.objects) - previous
    meshes = [obj for obj in imported if obj.type == 'MESH']
    transforms = {obj: obj.matrix_world.copy() for obj in meshes}
    for obj in meshes:
        obj.parent = None
        obj.data.transform(transforms[obj])
        obj.matrix_world = Matrix.Identity(4)
    for obj in imported - set(meshes):
        bpy.data.objects.remove(obj, do_unlink=True)
    return meshes


def bounds(objects):
    points = [obj.matrix_world @ vertex.co for obj in objects for vertex in obj.data.vertices]
    return (Vector(min(v[i] for v in points) for i in range(3)),
            Vector(max(v[i] for v in points) for i in range(3)))


def material(name, color, roughness=.65):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes['Principled BSDF']
    shader.inputs['Base Color'].default_value = (*color, 1)
    shader.inputs['Roughness'].default_value = roughness
    return mat


def pose(dove_path, bird_path, lean, wing_scale, spread, sweep):
    dove = import_meshes(dove_path)
    low, high = bounds(dove)
    # The original pink feet are tucked into the belly for flight. Keep tail,
    # body and all head details (including the original eye/beak texture).
    cutoff = low.z + (high.z - low.z) * .10
    for obj in dove:
        mesh = bmesh.new()
        mesh.from_mesh(obj.data)
        bmesh.ops.delete(mesh, geom=[v for v in mesh.verts if v.co.z < cutoff and v.co.y < .28],
                         context='VERTS')
        mesh.to_mesh(obj.data)
        mesh.free()
        for vertex in obj.data.vertices:
            if vertex.co.y > .38:
                spread_tail = min(1.0, (vertex.co.y - .38) / .48)
                vertex.co.x *= 1 + .55 * spread_tail
                vertex.co.z += .06 * spread_tail
    # Source model faces -Y. Pitch its chest forward around the shoulder line.
    shoulder = Vector((0, -.28, .18))
    pitch = Matrix.Translation(shoulder) @ Matrix.Rotation(math.radians(lean), 4, 'X') @ Matrix.Translation(-shoulder)
    for obj in dove:
        obj.data.transform(pitch)
    imported = import_meshes(bird_path)
    wings = [obj for obj in imported if obj.name.startswith(('rwing', 'lwing'))]
    for obj in imported:
        if obj not in wings:
            bpy.data.objects.remove(obj, do_unlink=True)
    feathers = material('Ivory flight feathers', (.90, .89, .85))
    for obj in wings:
        side = -1 if obj.name.startswith('rwing') else 1
        # Locate the actual hinge in the original wing mesh, at the narrow
        # inner end. It lies well forward and above the source bird's centre.
        inner = [v.co for v in obj.data.vertices if abs(v.co.x) < 20]
        root = sum(inner, Vector()) / len(inner)
        # Attach inside the dove's shoulder, so the thick proximal wing
        # emerges continuously from the side of the chest.
        axis = Vector((side * .69, .06, .72)).normalized()
        for vertex in obj.data.vertices:
            offset = vertex.co - root
            along = axis * offset.dot(axis)
            across = offset - along
            # The broad source parrot wing has a short, rounded outline.
            # Extend the arm/primaries and narrow its chord for a dove.
            taper = .38 + .29 * min(1.0, max(0.0, offset.dot(axis)) / 85)
            vertex.co = root + along * 1.18 + across * taper
        anchor = pitch @ Vector((side * .10, -.29, .23))
        # Open the far wing toward the camera by twisting about its span,
        # following the natural rotation at the wing's shoulder joint.
        twist = Matrix.Rotation(math.radians(35 if side > 0 else 8), 4, axis)
        rotation = (Matrix.Rotation(math.radians(side * sweep), 4, 'Z') @
                    Matrix.Rotation(math.radians(side * spread), 4, 'Y') @ twist)
        transform = Matrix.Translation(anchor) @ rotation @ Matrix.Scale(wing_scale, 4) @ Matrix.Translation(-root)
        obj.data.transform(transform)
        mesh = bmesh.new()
        mesh.from_mesh(obj.data)
        bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
        mesh.to_mesh(obj.data)
        mesh.free()
        obj.data.materials.clear()
        obj.data.materials.append(feathers)
        for face in obj.data.polygons:
            face.use_smooth = True
    # The beak is the forwardmost point of the original head before pitching.
    head = [v.co for obj in dove for v in obj.data.vertices if (pitch.inverted() @ v.co).z > high.z - .53]
    beak = min(head, key=lambda v: (pitch.inverted() @ v).y).copy()
    return dove + wings, beak


def olive_sprig(beak):
    bark = material('Olive twig', (.18, .115, .052))
    leaf = material('Olive leaves', (.19, .30, .055))
    # The sprig extends forward and down from the beak, held by its stem.
    points = [beak + Vector((0, -.02 - .34*t, -.12*t - .14*t*t)) for t in (0, .25, .5, .75, 1)]
    for start, end in zip(points, points[1:]):
        bpy.ops.mesh.primitive_cylinder_add(vertices=10, radius=.013, depth=(end-start).length,
                                           location=(start+end)/2)
        obj = bpy.context.object
        obj.rotation_euler = (end-start).to_track_quat('Z', 'Y').to_euler()
        obj.data.materials.append(bark)
    for i, point in enumerate(points[1:]):
        for side in (-1, 1) if i < 3 else (0,):
            direction = Vector((.035 * side, -.12, .08 * side + .02))
            bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, location=point+direction*.55)
            obj = bpy.context.object
            obj.scale = (.018, .043, .115)
            obj.rotation_euler = direction.to_track_quat('Z', 'Y').to_euler()
            obj.data.materials.append(leaf)
            for face in obj.data.polygons:
                face.use_smooth = True


def render(output, yaws, elevation):
    scene = bpy.context.scene
    scene.render.engine = 'CYCLES'
    scene.cycles.samples = 64
    scene.render.resolution_x = scene.render.resolution_y = 384
    scene.render.film_transparent = True
    scene.render.image_settings.color_mode = 'RGBA'
    scene.view_settings.view_transform = 'Standard'
    world = bpy.data.worlds.new('Soft daylight')
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes['Background'].inputs[1].default_value = .78
    key = bpy.data.objects.new('Upper left daylight', bpy.data.lights.new('Upper left daylight', 'SUN'))
    key.data.energy = 2.0
    key.data.angle = .22
    scene.collection.objects.link(key)
    fill = bpy.data.objects.new('Soft reflected light', bpy.data.lights.new('Soft reflected light', 'SUN'))
    fill.data.energy = .80
    fill.data.angle = .55
    scene.collection.objects.link(fill)
    objects = [obj for obj in scene.objects if obj.type == 'MESH']
    low, high = bounds(objects)
    centre = (low+high)/2
    span = max(high-low) * 1.15
    camera = bpy.data.objects.new('Icon camera', bpy.data.cameras.new('Icon camera'))
    camera.data.type = 'ORTHO'
    camera.data.ortho_scale = span
    scene.collection.objects.link(camera)
    scene.camera = camera
    for yaw in yaws:
        angle = math.radians(yaw)
        direction = Vector((math.cos(angle), math.sin(angle), elevation)).normalized()
        camera.location = centre + direction * span * 5
        camera.rotation_euler = (-direction).to_track_quat('-Z', 'Y').to_euler()
        light_direction = direction + Vector((-.5, .1, 1.0))
        key.rotation_euler = (-light_direction).to_track_quat('-Z', 'Y').to_euler()
        fill.rotation_euler = (-(direction + Vector((0, 0, -.30)))).to_track_quat('-Z', 'Y').to_euler()
        suffix = 'side' if len(yaws) == 1 else str(yaw)
        scene.render.filepath = str(output) + '~' + suffix + '.png'
        bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('dove', type=Path)
    parser.add_argument('bird', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--lean', type=float, default=38)
    parser.add_argument('--wing-scale', type=float, default=.0068)
    parser.add_argument('--spread', type=float, default=0)
    parser.add_argument('--sweep', type=float, default=6)
    parser.add_argument('--yaws', type=int, nargs='+', default=[220])
    parser.add_argument('--elevation', type=float, default=.12)
    args = parser.parse_args(sys.argv[sys.argv.index('--')+1:])
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _, beak = pose(args.dove, args.bird, args.lean, args.wing_scale, args.spread, args.sweep)
    olive_sprig(beak)
    render(args.output, args.yaws, args.elevation)


if __name__ == '__main__':
    main()
