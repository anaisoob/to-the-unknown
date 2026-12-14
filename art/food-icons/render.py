# SPDX-License-Identifier: GPL-2.0-or-later
"""Resource icons for meat (151) and bread (152), the port's own goods.

Run with Blender 4.5:
  blender -b -P art/food-icons/render.py -- OUT_DIR
Renders meat and bread at 256 px, transparent, lit from the upper left as the fork's resource
icons; then (ImageMagick, see README.md) trimmed to 64 px (151@2x.png, 152@2x.png), 32 px
(tools/extras/meat.png, bread.png) and their greyscale (meat_grey.png, bread_grey.png).
"""

import sys
from math import radians
from pathlib import Path

import bpy
from mathutils import Vector


def linear(hex_color):
    return tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
                 for c in (b / 255 for b in bytes.fromhex(hex_color)))


def material(name, color, roughness=.6, alternate=None, scale=8.0, bump=.25):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*linear(color), 1)
    shader.inputs["Roughness"].default_value = roughness
    if alternate:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = scale
        noise.inputs["Detail"].default_value = 3.0
        coords = nodes.new("ShaderNodeTexCoord")
        links.new(coords.outputs["Object"], noise.inputs["Vector"])
        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = .3
        ramp.color_ramp.elements[0].color = (*linear(color), 1)
        ramp.color_ramp.elements[1].position = .75
        ramp.color_ramp.elements[1].color = (*linear(alternate), 1)
        links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], shader.inputs["Base Color"])
        b = nodes.new("ShaderNodeBump")
        b.inputs["Strength"].default_value = bump
        links.new(noise.outputs["Fac"], b.inputs["Height"])
        links.new(b.outputs["Normal"], shader.inputs["Normal"])
    return mat


def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def sphere(loc, scale, mat, rot=(0, 0, 0), segments=48):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segments, ring_count=segments // 2, location=loc)
    o = bpy.context.object
    o.scale = scale
    o.rotation_euler = [radians(a) for a in rot]
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return o


def cylinder(loc, radius, depth, mat, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=radius, depth=depth, location=loc)
    o = bpy.context.object
    o.rotation_euler = [radians(a) for a in rot]
    o.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return o


def stage(target=(0, 0, 0), distance=6.0, ortho=3.2):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.cycles.device = "CPU"
    scene.render.film_transparent = True
    scene.render.resolution_x = scene.render.resolution_y = 256
    scene.view_settings.view_transform = "Standard"
    world = bpy.data.worlds.new("w")
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs["Color"].default_value = (.55, .55, .6, 1)
    world.node_tree.nodes["Background"].inputs["Strength"].default_value = .7
    scene.world = world
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    t = Vector(target)
    cam.location = t + Vector((0, -distance * .82, distance * .57))
    cam.rotation_euler = (t - cam.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam
    sun = bpy.data.lights.new("sun", "SUN")
    sun.energy = 4.0
    sun.angle = radians(25)
    so = bpy.data.objects.new("sun", sun)
    so.rotation_euler = (radians(40), radians(-35), radians(-30))  # from the upper left
    scene.collection.objects.link(so)


def meat():
    """A ham with its bone and a short chain of sausages before it."""
    fat = material("fat", "f0dcc8", .5)
    bone = material("bone", "eee6d2", .55)
    crust = material("crust", "8a3a22", .5, alternate="b4583a", scale=10)
    sphere((0, .15, .1), (1.05, .78, .72), crust, rot=(0, 0, -25))
    sphere((.86, -.25, .14), (.1, .62, .56), fat, rot=(0, 0, -25))
    cylinder((1.25, -.45, .16), .13, .7, bone, rot=(0, 90, -25))
    sphere((1.58, -.6, .26), (.16, .16, .16), bone)
    sphere((1.58, -.6, .06), (.16, .16, .16), bone)
    sausage = material("sausage", "a03a26", .35, alternate="c8603e", scale=14, bump=.1)
    for i, (x, y) in enumerate(((-1.0, -.75), (-.35, -.95), (.3, -1.05))):
        sphere((x, y, -.45), (.34, .17, .17), sausage, rot=(0, 0, -15 - 5 * i))


def bread():
    """A scored loaf and a round roll."""
    crust = material("crust", "a8622a", .55, alternate="d29848", scale=7, bump=.35)
    inner = material("inner", "f3d89c", .75)
    sphere((.15, .25, 0), (1.25, .62, .5), crust, rot=(0, 0, 15))
    for i in (-1, 0, 1):
        sphere((.15 + i * .55, .25 + i * .15, .44 - abs(i) * .08), (.07, .4, .09), inner, rot=(0, 0, 15 + 55))
    sphere((-.85, -.8, -.25), (.48, .48, .34), crust)
    sphere((-.85, -.8, .07), (.3, .06, .05), inner, rot=(0, 0, 30))


def render(build, out: Path, target, ortho):
    clear()
    build()
    stage(target=target, ortho=ortho)
    bpy.context.scene.render.filepath = str(out)
    bpy.ops.render.render(write_still=True)


out_dir = Path(sys.argv[sys.argv.index("--") + 1])
out_dir.mkdir(parents=True, exist_ok=True)
render(meat, out_dir / "meat_256.png", (.2, -.25, 0), 3.6)
render(bread, out_dir / "bread_256.png", (-.15, -.15, 0), 3.3)
