# SPDX-License-Identifier: GPL-2.0-or-later
"""087, the public bath: a corner of the pool of its own Unknown Horizons scene, Jana Weigel's
andymender/buildings/publicbath_janexx.blend (gfx repository), framed close as the old icon,
with its soft oval edge.

    python3 art/buildmenu-icons/render_bath.py [--out DIR]

Blender 2.79 renders the scene (this file, run inside it), Pillow cuts the oval.
"""
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
UH = Path(os.environ.get("UH", HERE.parents[2] / "unknown-horizons"))
SCENE = UH / "external/uh-gfx/buildmenu-originals/andymender/buildings/publicbath_janexx.blend"
BLENDER = UH / "external/blender-2.79b-linux-glibc219-x86_64/blender"
KEEP = {"Cube", "Plane", "Grid.007"}  # the marble floor, the water and the stone rim (no basin, walls, roof)
RENDER = 368  # four times the icon, for a smooth oval


def in_blender(out):
    import bpy
    import mathutils
    scene = bpy.context.scene
    for obj in scene.objects:
        if obj.type == "MESH" and obj.name not in KEEP:
            obj.hide_render = True
        if obj.type == "LAMP":
            obj.layers = [True] * 20
    scene.layers = [True] * 20
    camera = scene.camera
    toward = mathutils.Vector((7.34, -7.34, 5.99)).normalized()  # the scene's own camera direction
    camera.location = mathutils.Vector((.44, -.29, .09)) + toward * 10
    camera.data.ortho_scale = .85
    scene.render.resolution_x = scene.render.resolution_y = RENDER
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.cycles.film_transparent = True
    scene.render.filepath = out
    bpy.ops.render.render(write_still=True)


def main():
    out = Path(sys.argv[sys.argv.index("--out") + 1] if "--out" in sys.argv else HERE / "icons/buildmenu")
    out.mkdir(parents=True, exist_ok=True)
    raw = out / "087-scene.png"
    subprocess.run([str(BLENDER), "-b", str(SCENE), "--python", __file__, "--", "--blender", str(raw)],
                   check=True, stdout=subprocess.DEVNULL)
    from PIL import Image, ImageChops, ImageDraw, ImageFilter
    image = Image.open(raw).convert("RGBA")
    oval = Image.new("L", image.size, 0)
    ImageDraw.Draw(oval).ellipse((184 - 169, 190 - 147, 184 + 169, 190 + 147), fill=255)
    oval = oval.filter(ImageFilter.GaussianBlur(22))
    image.putalpha(ImageChops.multiply(image.getchannel("A"), oval))
    image.resize((92, 92), Image.LANCZOS).save(out / "087@2x.png")
    raw.unlink()


if __name__ == "__main__":
    if "--blender" in sys.argv:
        in_blender(sys.argv[sys.argv.index("--blender") + 1])
    else:
        main()
