# SPDX-License-Identifier: GPL-2.0-or-later
"""Render an original build-menu scene in Blender 2.79, preserving the legacy renderer."""

import json
import os
import sys

import bpy
from mathutils import Vector

options = json.loads(sys.argv[sys.argv.index("--") + 1])
scene = bpy.context.scene


def frame_objects(objects, occupancy):
    """Reframe an extracted source object without changing the camera orientation."""
    scene.update()
    camera = scene.camera
    rotation = camera.matrix_world.to_quaternion()
    right = rotation * Vector((1, 0, 0))
    up = rotation * Vector((0, 1, 0))
    points = [obj.matrix_world * Vector(corner) for obj in objects for corner in obj.bound_box]
    horizontally = [point.dot(right) for point in points]
    vertically = [point.dot(up) for point in points]
    centre = right * ((min(horizontally) + max(horizontally)) / 2)
    centre += up * ((min(vertically) + max(vertically)) / 2)
    world = camera.matrix_world.copy()
    world.translation += centre - right * world.translation.dot(right) - up * world.translation.dot(up)
    camera.matrix_world = world
    camera.data.ortho_scale = max(max(horizontally) - min(horizontally),
                                  max(vertically) - min(vertically)) / occupancy

if "layers" in options:
    mask = [i in options["layers"] for i in range(20)]
    scene.layers = mask
    for layer in scene.render.layers:
        layer.layers = mask
        layer.layers_exclude = [False] * 20
if "frame" in options:
    scene.frame_set(options["frame"])

# Keep the original .blend intact. Resolve only original texture files in memory.
folder = os.path.dirname(bpy.data.filepath)
for image in bpy.data.images:
    if image.source != "FILE" or image.packed_file:
        continue
    basename = os.path.basename(image.filepath.replace("\\", "/"))
    replacement = options.get("textures", {}).get(basename)
    if not replacement and not os.path.exists(bpy.path.abspath(image.filepath)):
        for directory, _, files in os.walk(folder):
            if basename in files:
                replacement = os.path.join(directory, basename)
                break
    if replacement:
        image.filepath = replacement
        image.reload()

if options.get("cross"):
    # The simple pavilion cross uses the original wooden cross geometry without
    # the separate stone pedestal of the religion icon.
    scene.objects["Cube.001"].hide_render = True
    cross = scene.objects["Cube"]
    # The build-menu cross is wider than the matching need icon. Keep its
    # original cross mesh and orientation, adapting its proportions.
    cross.scale.x *= 1.70
    mat = cross.data.materials[0]
    mat.diffuse_color = (.25, .22, .15)
    mat.diffuse_intensity = .85
    mat.specular_intensity = .08
    for slot in mat.texture_slots:
        if slot and slot.texture:
            slot.use = False
    noise = bpy.data.textures.new("Weathered wood grain", type="CLOUDS")
    noise.noise_scale = .11
    slot = mat.texture_slots.add()
    slot.texture = noise
    slot.texture_coords = "ORCO"
    slot.color = (.13, .11, .073)
    slot.diffuse_color_factor = .22
    slot.use_map_normal = True
    slot.normal_factor = .10
    # Keep the camera angle and lights. Recenter the orthographic frame on the
    # cross after omitting the pedestal, matching the original icon's framing.
    frame_objects([cross], .89)

if options.get("spruce"):
    # The original mature spruce has an existing feathered terrain card.
    # Tint that source material to the meadow green of build-menu icon 017.
    ground = bpy.data.materials["Material.001"]
    ground.diffuse_color = (.21, .46, .09)
    ground.diffuse_intensity = 1.0
    ground.emit = .17
    for slot in ground.texture_slots:
        if slot and slot.texture and slot.use_map_color_diffuse:
            slot.use_map_color_diffuse = False
    # The original stencil is a scattered dirt texture. The menu version
    # uses a continuous soft grass edge on the same terrain card.
    for slot in ground.texture_slots:
        if slot and slot.texture and slot.use_map_alpha:
            slot.use = False
    grass_edge = bpy.data.textures.new("Soft grass edge", type="BLEND")
    grass_edge.progression = "QUADRATIC_SPHERE"
    alpha = ground.texture_slots.add()
    alpha.texture = grass_edge
    alpha.texture_coords = "ORCO"
    alpha.use_map_color_diffuse = False
    alpha.use_map_alpha = True
    alpha.alpha_factor = 1.0
    card = scene.objects["Plane.007"]
    card.scale.x *= 1.40
    card.scale.y *= 1.40
    bpy.data.materials["Material"].alpha = .30
    scene.camera.data.ortho_scale *= .80

if options.get("grapes"):
    for name in ("vine_wood", "Cube"):
        scene.objects[name].hide_render = True
    scene.update()
    camera = scene.camera
    rotation = camera.matrix_world.to_quaternion()
    right = rotation * Vector((1, 0, 0))
    up = rotation * Vector((0, 1, 0))
    # The grapes menu image omits the vine branch. Keep the two original
    # leaves and their stems together, close to the bunch instead.
    for name in ("leaf.001", "leaf_shaft"):
        scene.objects[name].location -= right * .62
        scene.objects[name].location -= up * .13
    scene.objects["wine.001"].scale *= 1.25
    scene.update()
    visible = [obj for obj in scene.objects if obj.type == "MESH" and obj.layers[0] and not obj.hide_render]
    frame_objects(visible, .89)

if options.get("bread"):
    bread = scene.objects["SplitTopBread"]
    for obj in scene.objects:
        if obj.type == "MESH" and obj.name != bread.name:
            obj.hide_render = True
    bread.hide_render = False
    frame_objects([bread], 1.02)

scene.update()
scene.render.resolution_x = scene.render.resolution_y = 92
scene.render.resolution_percentage = 100
scene.render.image_settings.file_format = "PNG"
scene.render.image_settings.color_mode = "RGBA"
scene.render.alpha_mode = "TRANSPARENT"
scene.render.use_antialiasing = True
scene.render.antialiasing_samples = "16"
scene.render.use_stamp = False
if scene.render.engine == "CYCLES":
    scene.cycles.device = "CPU"
    scene.cycles.samples = max(96, scene.cycles.samples)
scene.render.filepath = options["output"]
bpy.ops.render.render(write_still=True)
