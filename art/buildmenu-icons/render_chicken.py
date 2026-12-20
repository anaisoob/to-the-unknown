# SPDX-License-Identifier: GPL-2.0-or-later
"""Render the port's own hen from its original rigged source model (Blender 4.5)."""

import importlib.util
import sys
from math import radians
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
spec = importlib.util.spec_from_file_location(
    "resource_icons", HERE.parent / "resource-icon-reconstructions/render.py"
)
rc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rc)
material = rc.material


def normalize(objects, width=3, ground=0):
    """Scale posed animals into icon units and centre their footprint."""
    bpy.context.view_layer.update()
    points = [obj.matrix_world @ v.co for obj in objects for v in obj.data.vertices]
    low = Vector(min(v[i] for v in points) for i in range(3))
    high = Vector(max(v[i] for v in points) for i in range(3))
    centre = Vector(((low.x + high.x) / 2, (low.y + high.y) / 2, low.z))
    factor = width / max(high - low)
    transform = Matrix.Translation(Vector((0, 0, ground))) @ Matrix.Scale(factor, 4) @ Matrix.Translation(-centre)
    for obj in objects:
        obj.matrix_world = transform @ obj.matrix_world


def turf(radius=1.5, shade="3e6527", pale="7f9d42"):
    """Low, softly feathered grass patch matching the legacy ground motifs."""
    mat = material("Grass and earth patch", shade, .94, pale, 18, .35)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes["Principled BSDF"]
    coords = nodes.new("ShaderNodeTexCoord")
    dist = nodes.new("ShaderNodeVectorMath")
    dist.operation = "DISTANCE"
    dist.inputs[1].default_value = (.5, .5, 0)
    flatten = nodes.new("ShaderNodeVectorMath")
    flatten.operation = "MULTIPLY"
    flatten.inputs[1].default_value = (1, 1, 0)
    links.new(coords.outputs["Generated"], flatten.inputs[0])
    links.new(flatten.outputs["Vector"], dist.inputs[0])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = .34
    ramp.color_ramp.elements[0].color = (1, 1, 1, 1)
    ramp.color_ramp.elements[1].position = .50
    ramp.color_ramp.elements[1].color = (0, 0, 0, 1)
    links.new(dist.outputs["Value"], ramp.inputs[0])
    links.new(ramp.outputs["Color"], shader.inputs["Alpha"])
    bpy.ops.mesh.primitive_circle_add(vertices=96, radius=radius, fill_type="NGON", location=(0, 0, -.035))
    obj = bpy.context.object
    obj.name = "Feathered grass"
    obj.data.materials.append(mat)
    return obj


def chicken(source, yaw):
    bpy.ops.import_scene.gltf(filepath=str(source))
    rig = bpy.data.objects["Object_5"]
    rig.animation_data_create()
    for track in rig.animation_data.nla_tracks:
        track.mute = True
    rig.animation_data.action = bpy.data.actions["chicken-rig|idle"]
    if rig.animation_data.action_slot is None:
        rig.animation_data.action_slot = rig.animation_data.action.slots[0]
    bpy.context.scene.frame_set(0)
    bpy.context.view_layer.update()
    depsgraph = bpy.context.evaluated_depsgraph_get()
    parts = []
    imported = list(bpy.context.scene.objects)
    palette = {
        "white": material("White hen feathers", "c8c6ba", .88, "e6e3d8", 19),
        "pale_grey": material("Grey wing feathers", "77766b", .92, "a8a699", 18),
        "mid_grey": material("Shadowed feathers", "4c4a43", .94, "77756a", 18),
        "pale_red": material("Red comb", "b7251e", .69, "e34e3b", 16),
        "gold": material("Yellow beak", "dba63e", .68),
        "black": material("Dark eye and feather markings", "262521", .76),
        "buttermilk": material("Yellow chicken legs", "ac8038", .85),
    }
    for obj in imported:
        if obj.type != "MESH" or not obj.data.materials:
            continue
        evaluated = obj.evaluated_get(depsgraph)
        mesh = bpy.data.meshes.new_from_object(evaluated, depsgraph=depsgraph)
        mesh.transform(evaluated.matrix_world)
        hen = bpy.data.objects.new("Hen " + obj.name, mesh)
        bpy.context.collection.objects.link(hen)
        original = obj.data.materials[0].name.replace(" ", "_")
        mesh.materials.clear()
        mesh.materials.append(palette[original])
        if original in {"pale_red", "gold"}:
            centre = sum((vertex.co for vertex in mesh.vertices), Vector()) / len(mesh.vertices)
            for vertex in mesh.vertices:
                vertex.co = centre + (vertex.co - centre) * 1.18
        for face in mesh.polygons:
            face.use_smooth = True
        parts.append(hen)
    for obj in imported:
        bpy.data.objects.remove(obj, do_unlink=True)
    for obj in parts:
        obj.rotation_euler.z = radians(yaw)
    normalize(parts, 2.65, .05)
    meadow = turf(1.54, "405e21", "81993c")
    meadow.scale.y = 1.13


def main():
    args = sys.argv[sys.argv.index("--") + 1:]
    source, output = map(Path, args[:2])
    yaw = float(args[2]) if len(args) > 2 else 258
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    chicken(source, yaw)
    rc.camera_for(scene, Vector((.25, -1, .95)).normalized(), 82 / 92, 0)
    rc.light(scene, "Warm daylight from upper left", (-3.4, -4.5, 6.2), 565, 3.0)
    scene.world = bpy.data.worlds.new("Soft ambient daylight")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (.78, .78, .78, 1)
    background.inputs["Strength"].default_value = .18
    scene.view_settings.view_transform = "Standard"
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.render.resolution_x = scene.render.resolution_y = 92
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(output)
    bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
