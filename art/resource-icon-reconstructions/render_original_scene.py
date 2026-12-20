# SPDX-License-Identifier: GPL-2.0-or-later
"""Render a preserved Unknown Horizons resource scene in Blender 2.79."""

import json
import math
import os
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

options = json.loads(sys.argv[sys.argv.index("--") + 1])
scene = bpy.context.scene

# Repair only paths to recovered historical textures. Packed images and
# working relative paths still come straight from the original scene.
for image in bpy.data.images:
    if image.source != "FILE" or image.packed_file:
        continue
    if os.path.isfile(bpy.path.abspath(image.filepath)):
        continue
    name = os.path.basename(image.filepath.replace("\\", "/"))
    replacement = options.get("textures", {}).get(name)
    if replacement:
        image.filepath = replacement
        image.reload()

if "layers" in options:
    mask = [i in options["layers"] for i in range(20)]
    scene.layers = mask
    for layer in scene.render.layers:
        layer.layers = mask
        layer.layers_exclude = [False] * 20
if "frame" in options:
    scene.frame_set(options["frame"])
if "hide" in options:
    for name in options["hide"]:
        scene.objects[name].hide_render = True
if "show" in options:
    for name in options["show"]:
        scene.objects[name].hide_render = False


def visible_meshes():
    return [obj for obj in scene.objects if obj.type in ("MESH", "CURVE")
            and not obj.hide_render and any(a and b for a, b in zip(obj.layers, scene.layers))]


def isolate(objects):
    names = {obj.name for obj in objects}
    for obj in scene.objects:
        if obj.type in ("MESH", "CURVE", "META", "SURFACE"):
            obj.hide_render = obj.name not in names
    scene.layers = [True] * 20
    for layer in scene.render.layers:
        layer.layers = [True] * 20
        layer.layers_exclude = [False] * 20
    scene.update()


def frame_objects(objects, direction=None):
    """Recenter the original orthographic camera without changing its angle."""
    scene.update()
    camera = scene.camera
    rotation = ((-Vector(direction)).to_track_quat("-Z", "Y") if direction else camera.matrix_world.to_quaternion())
    right = rotation * Vector((1, 0, 0))
    up = rotation * Vector((0, 1, 0))
    points = [obj.matrix_world * Vector(corner) for obj in objects for corner in obj.bound_box]
    horizontal = [v.dot(right) for v in points]
    vertical = [v.dot(up) for v in points]
    centre = right * ((min(horizontal)+max(horizontal))/2) + up * ((min(vertical)+max(vertical))/2)
    view = rotation * Vector((0, 0, 1))
    depths = [v.dot(view) for v in points]
    centre += view * ((min(depths)+max(depths))/2)
    distance = max(10, max(depths)-min(depths)+2)
    camera.parent = None
    camera.animation_data_clear()
    for constraint in list(camera.constraints):
        camera.constraints.remove(constraint)
    camera.matrix_world = Matrix.Translation(centre + view * distance) * rotation.to_matrix().to_4x4()
    camera.data.type = "ORTHO"
    camera.data.shift_x = camera.data.shift_y = 0
    camera.data.clip_start = .001
    camera.data.clip_end = distance * 10
    camera.data.ortho_scale = max(max(horizontal)-min(horizontal), max(vertical)-min(vertical))/.88
    scene.update()


def bake(obj):
    scene.update()
    mesh = obj.to_mesh(scene, True, "RENDER")
    mesh.transform(obj.matrix_world)
    copy = bpy.data.objects.new(obj.name + " isolated", mesh)
    scene.objects.link(copy)
    obj.hide_render = True
    return copy


def move_group(objects, centre, scale=1, rotation=None):
    points = [obj.matrix_world * vertex.co for obj in objects for vertex in obj.data.vertices]
    midpoint = Vector([(min(v[i] for v in points)+max(v[i] for v in points))/2 for i in range(3)])
    transform = Matrix.Translation(Vector(centre))
    if rotation is not None:
        transform *= rotation
    transform *= Matrix.Scale(scale, 4) * Matrix.Translation(-midpoint)
    for obj in objects:
        obj.matrix_world = transform * obj.matrix_world
    scene.update()


if options.get("coins"):
    # Use the original bag scene's individual coins. Reposition a tall
    # stack, short stack and two loose coins to match the shipped coin motif.
    stacks = [
        ["Cylinder.001"] + ["Cylinder.%03d" % i for i in range(43, 48)],
        ["Cylinder.042", "Cylinder.051", "Cylinder.052"],
        ["Cylinder.037"], ["Cylinder.041"],
    ]
    groups = [[bake(scene.objects[name]) for name in names] for names in stacks]
    rotation = scene.camera.matrix_world.to_quaternion()
    right = rotation * Vector((1, 0, 0))
    right.z = 0
    right.normalize()
    view = rotation * Vector((0, 0, 1))
    view.z = 0
    view.normalize()
    for group, across, forward in zip(groups, (.51, -.51, -.21, .53), (-.28, -.16, .64, .75)):
        pts = [v.co for obj in group for v in obj.data.vertices]
        height = max(v.z for v in pts)-min(v.z for v in pts)
        position = right * across + view * forward + Vector((0, 0, height/2))
        move_group(group, position)
    coins = [obj for group in groups for obj in group]
    isolate(coins)
    frame_objects(coins)

if options.get("iron_deposit"):
    # Layer 2 shows several minerals and two tools. The deposit icon needs
    # only the original grey/iron oxide rocks and the pickaxe.
    rocks = [bake(scene.objects[name]) for name in ("Cube.002", "Cube.001")]
    pick = bake(scene.objects["hammer.001"])
    mesh = bmesh.new()
    mesh.from_mesh(pick.data)
    remaining = set(mesh.verts)
    discard = []
    while remaining:
        first = remaining.pop()
        stack = [first]
        component = [first]
        while stack:
            vertex = stack.pop()
            for edge in vertex.link_edges:
                neighbour = edge.other_vert(vertex)
                if neighbour in remaining:
                    remaining.remove(neighbour)
                    stack.append(neighbour)
                    component.append(neighbour)
        if sum(v.co.y for v in component)/len(component) < -.009:
            discard.extend(component)
    bmesh.ops.delete(mesh, geom=discard, context=1)
    mesh.to_mesh(pick.data)
    mesh.free()
    move_group([rocks[0]], (-.062, -.125, -.048), 3.0)
    move_group([rocks[1]], (-.021, -.120, -.05), 1.8)
    camera_right = scene.camera.matrix_world.to_quaternion() * Vector((1, 0, 0))
    pick.location += camera_right * .035
    isolate(rocks + [pick])
    frame_objects(rocks + [pick])

if options.get("wheelbarrow"):
    # The dedicated clay resource scene contains the clay deposit, not the
    # wheelbarrow. The original clay-pit building contains the cart and shovel.
    parts = [obj for obj in scene.objects if obj.name.startswith("wheelbarrow") and obj.type == "MESH"]
    spade_names = ["spade_03", "spade_01.006", "spade_01.007"]
    tools = [scene.objects[name] for name in spade_names]
    clay_source = scene.objects["clay pit"]
    isolate(parts + tools + [clay_source])
    cart = [bake(obj) for obj in parts]
    shovel = [bake(obj) for obj in tools]
    # Present the broad face of the steel blade to the camera. Keep all
    # three original pieces together so the long shaft and grip read as one
    # tool beside the cart, and increase its size for the 32px button.
    view = Vector((.8, -1, 1.2)).normalized()
    camera_rotation = (-view).to_track_quat("-Z", "Y")
    right = camera_rotation * Vector((1, 0, 0))
    up = camera_rotation * Vector((0, 1, 0))
    blade = shovel[0]
    blade_centre = sum((v.co for v in blade.data.vertices), Vector()) / len(blade.data.vertices)
    handle_centre = sum((v.co for v in shovel[2].data.vertices), Vector()) / len(shovel[2].data.vertices)
    axis = (handle_centre-blade_centre).normalized()
    # Align the shovel on a diagonal in the screen plane, then turn its
    # broad original scoop towards the viewer around the shaft axis.
    desired_axis = (up * .88 + right * .46).normalized()
    align = axis.rotation_difference(desired_axis)
    normal = align * axis.cross(Vector((0, 1, 0))).normalized()
    desired_normal = (view - desired_axis * view.dot(desired_axis)).normalized()
    if normal.dot(desired_normal) < 0:
        desired_normal = -desired_normal
    rotation = normal.rotation_difference(desired_normal).to_matrix().to_4x4() * align.to_matrix().to_4x4()
    for vertex in blade.data.vertices:
        offset = vertex.co-blade_centre
        vertex.co += Vector((0, offset.y*.30, 0)) + axis * offset.dot(axis) * .12
    # leaning into the cart, as in the old icon, so both read at 32 px
    move_group(shovel, (.10, -.86, .22), 1.30, rotation)
    material = blade.data.materials[0].copy()
    material.name = "Clean original shovel blade"
    blade.data.materials[0] = material
    material.diffuse_color = (.42, .44, .46)
    material.diffuse_intensity = .94
    material.specular_intensity = .27
    material.emit = 0
    for slot in material.texture_slots:
        if slot and slot.texture and slot.use_map_color_diffuse:
            slot.color = (.45, .47, .49)
            slot.diffuse_color_factor = .30
    bowl = next(obj for obj in cart if obj.name.startswith("wheelbarrow isolated"))
    clay = bpy.data.materials["Clay"]
    bowl.data.materials.append(clay)
    for face in bowl.data.polygons:
        if face.normal.z > .25:
            face.material_index = len(bowl.data.materials)-1
    # The clay pit's own clay surface is turned into a small load inside
    # the original tray, using the original clay geometry and material.
    load = bake(clay_source)
    move_group([load], (.158, -.75, .155), 1, Matrix.Rotation(math.pi, 4, "X"))
    pts = [load.matrix_world * v.co for v in load.data.vertices]
    extent = [max(v[i] for v in pts)-min(v[i] for v in pts) for i in range(3)]
    stretch = Matrix.Identity(4)
    for index, size in enumerate((.19, .145, .045)):
        stretch[index][index] = size / extent[index]
    centre = Vector((.158, -.75, .155))
    load.matrix_world = Matrix.Translation(centre) * stretch * Matrix.Translation(-centre) * load.matrix_world
    isolate(cart + shovel + [load])
    frame_objects(cart + shovel + [load], (.8, -1, 1.2))

if options.get("clay_deposit"):
    # The shipped deposit is a compact, nearly square ground patch. Retain
    # the complete original surface and stones, with a higher view.
    view = scene.camera.matrix_world.to_quaternion() * Vector((0, 0, 1))
    view.z = 0
    view.normalize()
    view.z = 1.6
    frame_objects(visible_meshes(), view)

if options.get("grapes"):
    grapes = [scene.objects[name] for name in ("wine.000", "vine_wood.001")]
    isolate(grapes)
    frame_objects(grapes)


if options.get("white_mask"):
    material = bpy.data.materials["maskmaterial"]
    # light grey rather than white, so the mask's shading shows as in the old icon
    material.diffuse_color = (.80, .81, .80)
    material.diffuse_intensity = .85
    material.emit = 0
    for slot in material.texture_slots:
        if slot and slot.texture and slot.use_map_color_diffuse:
            slot.color = (.62, .63, .64)
            slot.diffuse_color_factor = .55

if options.get("light_ingots"):
    material = bpy.data.materials["Iron"]
    # medium grey iron, as in the old icon (not silver)
    material.diffuse_color = (.70, .71, .75)
    material.diffuse_intensity = .85
    material.emit = .10
    for slot in material.texture_slots:
        if slot and slot.texture and slot.use_map_color_diffuse:
            slot.color = (.56, .58, .63)
            slot.diffuse_color_factor = .50

for names, pivot, factors in options.get("stretch", []):  # objects, pivot, scale along x, y, z
    scale = Matrix.Identity(4)
    for axis, factor in enumerate(factors):
        scale[axis][axis] = factor
    for name in names:
        scene.objects[name].matrix_world = (Matrix.Translation(pivot) * scale * Matrix.Translation([-c for c in pivot])
                                            * scene.objects[name].matrix_world)
for names, pivot, degrees in options.get("rotate", []):  # objects, pivot, Euler degrees
    turn = (Matrix.Translation(pivot) * Euler([math.radians(d) for d in degrees]).to_matrix().to_4x4()
            * Matrix.Translation([-c for c in pivot]))
    for name in names:
        scene.objects[name].matrix_world = turn * scene.objects[name].matrix_world
for name, (colour, grain) in options.get("recolour", {}).items():  # material: base colour, grain colour
    mat = bpy.data.materials[name]
    mat.diffuse_color = colour
    for slot in mat.texture_slots:  # procedural textures blend in their own colour
        if slot and slot.use_map_color_diffuse:
            slot.color = grain
if options.get("frame_visible"):
    frame_objects(visible_meshes(), options.get("view"))  # view: towards the camera

if options.get("direct"):
    scene.use_nodes = False
    for index, layer in enumerate(scene.render.layers):
        layer.use = index == 0
scene.render.resolution_x = scene.render.resolution_y = 128
scene.render.resolution_percentage = 100
scene.render.use_border = False
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.alpha_mode = "TRANSPARENT"
scene.render.use_stamp = False
if scene.render.engine == "CYCLES":
    scene.cycles.device = "CPU"
    scene.cycles.samples = 64
    scene.cycles.film_transparent = True
scene.render.filepath = options["output"]
bpy.ops.render.render(write_still=True)
