# SPDX-License-Identifier: GPL-2.0-or-later
"""Render the minimap buttons' pictures again from their Unknown Horizons sources, in Blender
2.79: the last Blender that still renders the files' own Blender Internal materials and
procedural textures, so the pictures keep the originals' wood, brass, steel and paper.

The .blend files are Andreas Lis's (dauerflucher/gui in https://github.com/unknown-horizons/gfx).
Each part (PARTS) is rendered large (--size px) with each of its file's cameras; place.py then
fits the parts onto the fork's picture and writes the @2x files.

    blender-2.79 -b --factory-startup --python render_originals.py -- --gfx DIR --out DIR [--part tools ...]

DIR of --gfx: a copy of the gfx repository's dauerflucher/gui folder. Python 3.5 (no f-strings).
"""

import argparse
import sys
from pathlib import Path

import bpy

RED = "Material.003"  # the red plus and minus signs in magnifier.blend
# part -> (source file, layer shown (the file's layer number, from 1), which objects: all, red
# (the signs) or rest)
PARTS = {
    "tools": ("tools", 2, "all"),
    "document": ("diplomacy", 2, "all"),  # the captain's log: a sealed letter
    "compass": ("magnifier", 13, "all"),
    "rotate_left": ("magnifier", 11, "all"),
    "rotate_right": ("magnifier", 12, "all"),
    "hourglass": ("magnifier", 7, "rest"),
    "magnifier": ("magnifier", 3, "rest"),
    "plus": ("magnifier", 3, "red"),
    "minus": ("magnifier", 4, "red"),
}
# the magnifiers' rims: the file has no lens in them, the fork's pictures show a dark glass
RIMS = ("Cylinder.008", "Cylinder.013")
# the compass card's texture (compass_texture.png) is not in the gfx repository: a plain card
CARD = "Material.005"
# and its glass (a white mirror without the card's texture), left out
GLASS = "Material.001"


def lenses(scene):
    lens = bpy.data.materials.new("Dark lens")
    lens.diffuse_color = (.16, .21, .2)
    lens.specular_intensity = .8
    lens.specular_hardness = 120
    for name in RIMS:
        rim = bpy.data.objects.get(name)
        if rim is None:
            continue
        lo = [min(c[i] for c in rim.bound_box) for i in range(3)]
        hi = [max(c[i] for c in rim.bound_box) for i in range(3)]
        bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=.5, depth=1, layers=rim.layers[:])
        disc = bpy.context.object
        disc.name = name + " lens"
        disc.data.materials.append(lens)
        disc.parent = rim  # in the rim's own frame: the file moves its objects by animation
        disc.matrix_parent_inverse.identity()
        disc.location = [(lo[i] + hi[i]) / 2 for i in range(3)]
        disc.scale = ((hi[0] - lo[0]) * .9, (hi[1] - lo[1]) * .9, (hi[2] - lo[2]) * .3)


def render(name, gfx, out, size):
    source, layer, which = PARTS[name]
    bpy.ops.wm.open_mainfile(filepath=str(sorted(gfx.glob(source + "-BLENDER_v*.blend"))[0]))
    scene = bpy.context.scene
    card = bpy.data.materials.get(CARD) if source == "magnifier" else None
    if card is not None:
        for slot in card.texture_slots:
            if slot:
                slot.use = False
        card.diffuse_color = (.86, .84, .78)
    lenses(scene)
    mask = [i in (0, layer - 1) for i in range(20)]  # layer 1: the lamps and cameras
    scene.layers = mask
    for render_layer in scene.render.layers:
        render_layer.layers = mask
    for obj in scene.objects:
        if obj.type in ("MESH", "META", "CURVE") and obj.layers[layer - 1]:
            red = obj.type == "MESH" and any(m and m.name == RED for m in obj.data.materials)
            glass = name == "compass" and any(m and m.name == GLASS for m in obj.data.materials)
            obj.hide_render = (which == "red" and not red) or (which == "rest" and red) or glass
    scene.render.engine = "BLENDER_RENDER"
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.resolution_percentage = 100
    scene.render.alpha_mode = "TRANSPARENT"
    scene.render.use_antialiasing = True
    scene.render.antialiasing_samples = "16"
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    for cam in [o for o in bpy.data.objects if o.type == "CAMERA"]:
        if cam.name not in scene.objects:
            scene.objects.link(cam)
        scene.camera = cam
        scene.render.filepath = str(out / "{}~{}.png".format(name, cam.name))
        bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gfx", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--size", type=int, default=384)
    parser.add_argument("--part", action="append", choices=sorted(PARTS))
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    args.out.mkdir(parents=True, exist_ok=True)
    for name in args.part or sorted(PARTS):
        render(name, args.gfx.resolve(), args.out.resolve(), args.size)


if __name__ == "__main__":
    main()
