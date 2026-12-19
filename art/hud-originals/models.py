# SPDX-License-Identifier: GPL-2.0-or-later
"""Model the minimap's pickaxe (tear) in 3D, which Unknown Horizons only has as a flat GIMP
picture, and render it in Blender 2.79 under a light like the other buttons' pictures, with the
wood and steel of tools.blend (Andreas Lis), so that it matches the pictures rendered from those
files (render_originals.py). It follows the GIMP picture's shape: a crescent blade, its left end
longer, a dark binding with a wire loop, a thick shaft of orange wood. (The dove: dove.py.)

Each part is rendered with several views (part~view.png); place.py fits the best onto the old
picture.

    blender-2.79 -b --factory-startup --python art/hud-originals/models.py -- --gfx GUI --out /tmp/renders

GUI: a copy of the gfx repository's dauerflucher/gui. Python 3.5 (no f-strings).
"""

import argparse
import math
import sys
from pathlib import Path

import bpy
from mathutils import Euler, Vector

HERE = Path(__file__).resolve().parent
WOOD, STEEL, IRON = "Material.007", "Material.008", "Material"  # in tools.blend
# the GIMP picture's colours: the shaft's orange wood, the blade's light grey-brown iron
SHAFT, BLADE, BAND = (.62, .33, .13), (.74, .69, .62), (.3, .23, .18)


def mesh_object(name, verts, faces, material):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    for poly in mesh.polygons:
        poly.use_smooth = True
    mesh.use_auto_smooth = True
    mesh.auto_smooth_angle = math.radians(40)
    mesh.materials.append(material)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.objects.link(obj)
    return obj


def blade(material):
    """A crescent: an arc over the shaft's top, its ends bent down and drawn to points."""
    radius, steps = .9, 32
    verts, faces = [], []
    for i in range(steps + 1):
        t = i / steps * 2 - 1
        a = t * math.radians(70 if t < 0 else 52)
        centre = Vector((radius * math.sin(a), 0, 1.86 + radius * (math.cos(a) - 1)))
        out = Vector((math.sin(a), 0, math.cos(a)))
        taper = 1 - abs(t) ** 1.6
        high, thick = .02 + .13 * taper, .012 + .06 * taper
        for dz, dy in ((high, thick), (high, -thick), (-high * .8, -thick * .6), (-high * .8, thick * .6)):
            verts.append(tuple(centre + out * dz + Vector((0, dy, 0))))
    for i in range(steps):
        for k in range(4):
            a, b = i * 4 + k, i * 4 + (k + 1) % 4
            faces.append((a, b, b + 4, a + 4))
    faces.append((0, 3, 2, 1))
    last = steps * 4
    faces.append((last, last + 1, last + 2, last + 3))
    return mesh_object("Blade", verts, faces, material)


def pickaxe(materials):
    iron, wood, band_iron = materials[STEEL].copy(), materials[WOOD].copy(), materials[IRON].copy()
    for material, colour in ((iron, BLADE), (wood, SHAFT), (band_iron, BAND)):
        material.diffuse_color = colour
        material.diffuse_intensity = .9
        for slot in material.texture_slots:  # the grain stays, the colour is the picture's
            if slot:
                slot.diffuse_color_factor = .25
    parts = [blade(iron)]
    bpy.ops.mesh.primitive_cone_add(vertices=16, radius1=.12, radius2=.1, depth=1.95,
                                    location=(0, 0, .9))
    shaft = bpy.context.object
    shaft.data.materials.append(wood)
    parts.append(shaft)
    bpy.ops.mesh.primitive_cube_add(location=(0, 0, 1.8))
    band = bpy.context.object
    band.scale = (.15, .13, .2)
    band.data.materials.append(band_iron)
    parts.append(band)
    bpy.ops.mesh.primitive_torus_add(major_radius=.1, minor_radius=.014, location=(-.12, 0, 1.98),
                                     rotation=(math.radians(90), 0, math.radians(20)))
    loop = bpy.context.object
    loop.data.materials.append(band_iron)
    parts.append(loop)
    for obj in parts:
        if obj.type == "MESH":
            for poly in obj.data.polygons:
                poly.use_smooth = obj.name != "Cube"
    return parts


def frame(camera, objects, occupancy=.9):
    """Centre the ortho camera on the objects' outline as it sees them."""
    bpy.context.scene.update()
    rotation = camera.matrix_world.to_quaternion()
    right, up = rotation * Vector((1, 0, 0)), rotation * Vector((0, 1, 0))
    points = [o.matrix_world * Vector(c) for o in objects for c in o.bound_box]
    h = [p.dot(right) for p in points]
    v = [p.dot(up) for p in points]
    centre = right * ((min(h) + max(h)) / 2) + up * ((min(v) + max(v)) / 2)
    back = rotation * Vector((0, 0, 1))
    camera.location = centre + back * 20
    camera.data.ortho_scale = max(max(h) - min(h), max(v) - min(v)) / occupancy


def views(name, objects, out, turns, rolls, facing):
    """Render the objects from the side (-Y), raised and turned by turns, the objects rolled in
    the picture by rolls; one picture per view."""
    scene = bpy.context.scene
    data = bpy.data.cameras.new("View")
    data.type = "ORTHO"
    camera = bpy.data.objects.new("View", data)
    scene.objects.link(camera)
    scene.camera = camera
    # the light of the other pictures: from the upper left in front, and a soft fill
    for kind, energy, rotation in (("SUN", 1.3, (-50, -35, 0)), ("HEMI", .6, (0, 0, 0))):
        lamp = bpy.data.objects.new(kind, bpy.data.lamps.new(kind, kind))
        lamp.data.energy = energy
        lamp.parent = camera
        lamp.rotation_euler = Euler([math.radians(a) for a in rotation])
        scene.objects.link(lamp)
    holder = bpy.data.objects.new("Holder", None)
    scene.objects.link(holder)
    for obj in objects:
        obj.parent = holder
    for roll in rolls:
        holder.rotation_euler = Euler((0, math.radians(roll), facing))
        for raise_, turn in turns:
            camera.rotation_euler = Euler((math.radians(90 - raise_), 0, facing + math.radians(turn)))
            frame(camera, objects)
            scene.render.filepath = str(out / "{}~r{}t{}e{}.png".format(name, roll, turn, raise_))
            bpy.ops.render.render(write_still=True)


def setup(gfx):
    """magnifier.blend's world, nothing of its scene; tools.blend's materials."""
    bpy.ops.wm.open_mainfile(filepath=str(sorted(gfx.glob("magnifier-BLENDER_v*.blend"))[0]))
    scene = bpy.context.scene
    for obj in list(scene.objects):
        scene.objects.unlink(obj)
    scene.layers = [i == 0 for i in range(20)]
    for layer in scene.render.layers:
        layer.layers = scene.layers
    with bpy.data.libraries.load(str(sorted(gfx.glob("tools-BLENDER_v*.blend"))[0])) as (src, dst):
        dst.materials = [WOOD, STEEL, IRON]
    materials = {name: m for name, m in zip((WOOD, STEEL, IRON), dst.materials)}
    materials["facing"] = 0
    render = scene.render
    render.engine = "BLENDER_RENDER"
    render.resolution_percentage = 100
    render.alpha_mode = "TRANSPARENT"
    render.use_antialiasing = True
    render.antialiasing_samples = "16"
    render.image_settings.file_format = "PNG"
    render.image_settings.color_mode = "RGBA"
    return materials


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gfx", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--size", type=int, default=384)
    parser.add_argument("--part", action="append", choices=("pickaxe",))
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    args.out.mkdir(parents=True, exist_ok=True)
    for part in args.part or ("pickaxe",):
        materials = setup(args.gfx.resolve())
        bpy.context.scene.render.resolution_x = bpy.context.scene.render.resolution_y = args.size
        views(part, pickaxe(materials), args.out.resolve(),
              [(15, 0), (25, 15), (25, -15)], [-35, -45, -55], 0)


if __name__ == "__main__":
    main()
