# SPDX-License-Identifier: GPL-2.0-or-later
"""Render original UH goods models into a separate 64px candidate collection."""

import argparse
import json
import os
import re
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
UH = Path(os.environ.get("UH", HERE.parents[2] / "unknown-horizons"))
# Paths relative to the recovered original source archive at external/uh-gfx.
SOURCES = {
    '001': 'dauerflucher/gui/moneysack-BLENDER_v248.blend',
    '002': 'buildmenu-originals/dauerflucher/gui/buildmenu_icons/buildmenu_icons-BLENDER_v249.blend',
    '003': 'dauerflucher/gui/cloth-BLENDER_v247.blend',
    '004': 'buildmenu-originals/dauerflucher/gui/boards-BLENDER_v246.blend',
    '006': 'dauerflucher/gui/tools-BLENDER_v246.blend',
    '007': 'greyghost/bricks-BLENDER_v246.blend',
    '008': 'dauerflucher/gui/wood-BLENDER_v247.blend',
    '009': 'buildmenu-originals/janexx/gui/ressources/grass/gras-BLENDER-v276.blend',
    '010': 'buildmenu-originals/dauerflucher/gui/resource_icons-BLENDER_v246.blend',
    '011': 'buildmenu-originals/dauerflucher/gui/religion_need-BLENDER_v247.blend',
    '012': 'buildmenu-originals/janexx/gui/ressources/wild_animals_food/wild_animal_food-BLENDER-v276.blend',
    '014': 'janexx/gui/ressources/happiness/hapiness-BLENDER-v276.blend',
    '019': 'buildmenu-originals/dauerflucher/gui/buildmenu_icons/buildmenu_icons-BLENDER_v249.blend',
    '020': 'buildmenu-originals/terwarf/resources/clay/uh_clay_res-BLENDER_v249.blend',
    '022': 'buildmenu-originals/manthus/destillery/GUI-BLENDER_v256.blend',
    '023': 'buildmenu-originals/manthus/charcoal-pile/gui-BLENDER_v256.blend',
    '024': 'buildmenu-originals/manthus/mountain-mine/GUI-BLENDER_v256.blend',
    '025': 'buildmenu-originals/manthus/mountain-mine/GUI-BLENDER_v256.blend',
    '026': 'buildmenu-originals/manthus/smeltery/resource1-BLENDER_v256.blend',
    '029': 'buildmenu-originals/orakeldel/ressource_icons/salt/salt_icon-BLENDER-v259.blend',
    '030': 'buildmenu-originals/orakeldel/ressource_icons/tobacco/tobacco_leaves-BLENDER-v259.blend',
    '031': 'buildmenu-originals/orakeldel/ressource_icons/tobacco/tobacco_leaves-BLENDER-v259.blend',
    '039': 'janexx/gui/ressources/acorn/acorn-BLENDER-v276.blend',
    '040': 'hoehrer-cannon/cannon_10-BLENDER_v237.blend',  # gfx old_source/hoehrer/cannon
    '042': 'buildmenu-originals/janexx/gui/ressources/grain/grain_res-BLENDER-v276.blend',
    '045': 'buildmenu-originals/janexx/gui/ressources/spice plants/spice_plants_BLENDER-v272.blend',
    '046': 'buildmenu-originals/janexx/gui/ressources/spices/spices_BLENDER-v272.blend',
    '047': 'buildmenu-originals/janexx/gui/ressources/condiments/condiments-BLENDER-v272.blend',
    '051': 'buildmenu-originals/janexx/gui/ressources/stone deposit/stonedeposit_resicon-BLENDER-v277_cycles.blend',
    '052': 'pioneer-static/stonemason.blend',  # gfx janexx/buildings/stone mason/stone_mason-BLENDER-v277.blend
    '053': 'buildmenu-originals/janexx/gui/ressources/cacao/cacao-BLENDER-v276.blend',
    '054': 'buildmenu-originals/janexx/gui/ressources/cacao/cacao-BLENDER-v276.blend',
    '059': 'alvearies/alvearies.blend',  # gfx kaschte/buildings/fields/alvearies.blend
    '057': 'buildmenu-originals/janexx/gui/ressources/vine/vines_grapes_BLENDER-276.blend',
    '058': 'buildmenu-originals/janexx/gui/ressources/vine/vines_grapes_BLENDER-276.blend',
    '089': 'buildmenu-originals/janexx/gui/ressources/hopfield/hopfield_res_icon-BLENDER-v276.blend',
    '090': 'buildmenu-originals/janexx/gui/ressources/hopfield/hops_res_icon-BLENDER-v276.blend',
}

# Layer indices are zero-based. Unspecified scenes retain their saved layer
# selection and camera. Explicit selections isolate the original icon variants.
OPTIONS = {
    "001": {"coins": True},
    "002": {"layers": [0, 2], "frame_visible": True,  # the wool bale of the storage icon scene
            "hide": ["Cylinder.042", "Cylinder.041", "Cube.556", "Cube.031", "Cube.030", "Cube.029",
                     "Cylinder.030", "Cylinder.025"]},
    "007": {"frame_visible": True},
    "011": {"layers": [0, 3]},  # the wooden cross on its round footing
    "014": {"layers": [0], "white_mask": True},
    "019": {"layers": [0, 1]},  # the market stall of the build-menu icon scene
    "020": {"layers": [0, 1, 2, 3], "clay_deposit": True},
    "023": {"layers": [0]},
    "024": {"layers": [0, 2], "iron_deposit": True},
    "025": {"layers": [0, 1]},
    "026": {"hide": ["furnace"], "frame_visible": True, "light_ingots": True},
    "030": {"layers": [0, 1]},  # the green leaves (its render was saved as tobacco_plant.png)
    "031": {"layers": [0, 2]},
    "040": {"frame_visible": True, "view": [-0.52, 0.8, 0.34],  # turned a little towards the viewer
            "hide": ["Sphere", "Sphere.001", "Cube.003"],  # the cannonballs and their board
            "stretch": [[["Cube"], [0, -3.3, 1.6], [1, 1.15, 1]]],  # a longer barrel, as the old icon
            "rotate": [[["Cube", "Cube.001", "Cube.004"], [0, -3.3, 1.6], [12, 0, 0]]],  # barrel raised
            "recolour": {name: [[.66, .47, .33], [.9, .7, .52]] for name in ("Wood", "Wood.001")}},
    "052": {"layers": [1], "frame_visible": True,  # the cut blocks of the stone mason's build-menu layer
            "hide": ["Ground.001", "stone_big_buildmenu", "rockd02_buildmenu"]},
    "054": {"layers": [0]},  # the cocoa powder, its crumbs and the open pod
    "059": {"layers": [0, 11], "frame_visible": True,  # the hidden layer of straw skeps; lamps on layer 0
            "hide": ["Sphere.002", "Sphere.003", "Sphere.004", "Sphere.005", "Sphere.007",
                     "Sphere.008", "Sphere.009", "Icosphere", "Icosphere.001",
                     "Icosphere.002", "Icosphere.003", "Icosphere.004", "Icosphere.005",
                     "Icosphere.006", "Icosphere.007", "Icosphere.008", "BezierCircle",
                     "BezierCircle.001", "BezierCircle.002", "table", "table.001",
                     "table.002", "Cube.000", "Cube.001", "Cube.002", "maddow_addgras",
                     "path"]},  # two skeps without their table and bees
    "057": {"layers": [0]},
    "058": {"grapes": True},
}


def texture_paths(root):
    """Known original maps shared by the historical resource scenes."""
    original = root / "buildmenu-originals"
    janexx = original / "janexx/gui"
    stone = root / "deposits/stone/textures"
    cocoa = janexx / "buildmenu_icons/cocoa_field/textures"
    winery = janexx / "buildmenu_icons/winery/textures"
    return {
        "ground Tex.png": janexx / "ressources/grass/textures/ground Tex.png",
        "Unbenannt-1.jpg": root / "pioneer-static/cattlerun-resources/Unbenannt-1.jpg",
        "earth2.png": root / "pioneer-static/spicefield-resources/earth2.png",
        "earth.png": root / "pioneer-static/earth.png",
        "salt.png": root / "salt-ponds/salt.png",
        "dirt_texture-coal.png": root / "charcoal/resources/dirt_texture-coal.png",
        "Rooftiles.jpg": root / "charcoal/resources/Rooftiles.jpg",
        "Rooftiles1.jpg": root / "charcoal/resources/Rooftiles1.jpg",
        "texture-rotation2.png": root / "charcoal/resources/texture-rotation2.png",
        "hopleaf_janexx.png": root / "pioneer-static/hopfield-resources/hopleaf_janexx.png",
        "ground_alpha.jpg": stone / "ground_alpha.jpg",
        "hole_alpha.png": stone / "hole_alpha.png",
        "stonedepositground_janexx.png": stone / "stonedepositground_janexx.png",
        **{name: stone / "stone_pattern_70" / name for name in ("diffus.tga", "normal.tga", "specular.tga")},
        **{name: cocoa / name for name in ("cocoa_paint.png", "cocoa_N.png")},
        **{name: winery / name for name in ("mini_diffus.tga", "mini_normal.tga", "dirt.png")},
        "stone1512.jpg": root / "pioneer-static/winery-resources/stone1512.jpg",
    }



def alpha_bounds(path):
    bounds = subprocess.check_output(
        ["magick", str(path), "-alpha", "extract", "-threshold", "5%", "-format", "%@", "info:"],
        text=True,
    )
    width, height, x, y = map(int, re.fullmatch(r"(\d+)x(\d+)\+(\d+)\+(\d+)", bounds).groups())
    if not width or not height:
        raise ValueError(f"Empty image: {path}")
    return width, height, x, y


def frame_to_reference(raw, reference, output):
    """Keep the source view and match its visible size to the shipped icon."""
    width, height, x, y = alpha_bounds(raw)
    old_width, old_height, old_x, old_y = alpha_bounds(reference)
    scale = min(2 * old_width / width, 2 * old_height / height)
    offset_x = round(2 * old_x + old_width - scale * (x + width / 2))
    offset_y = round(2 * old_y + old_height - scale * (y + height / 2))
    resized = raw.with_name("resized.png")
    size = max(1, round(128 * scale))
    subprocess.run(["magick", str(raw), "-filter", "Lanczos", "-resize", f"{size}x{size}!", str(resized)], check=True)
    subprocess.run(["magick", "-size", "64x64", "xc:none", str(resized), "-gravity", "northwest",
                    "-geometry", f"{offset_x:+d}{offset_y:+d}", "-compose", "Over", "-composite", "-strip",
                    "PNG32:" + str(output)], check=True)


def render(icon, root, blender, reference, output):
    source = root / SOURCES[icon]
    if not source.is_file():
        raise FileNotFoundError(source)
    with TemporaryDirectory() as directory:
        raw = Path(directory) / "raw.png"
        options = dict(OPTIONS.get(icon, {}), output=str(raw),
                       textures={name: str(path) for name, path in texture_paths(root).items() if path.is_file()})
        subprocess.run([str(blender), "-b", "-noaudio", "--disable-autoexec", "-t", "4", str(source),
                        "--python-exit-code", "1", "--python", str(HERE / "render_original_scene.py"),
                        "--", json.dumps(options)], check=True)
        frame_to_reference(raw, reference / f"{icon}.png", output / f"{icon}@2x.png")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sources", type=Path, default=UH / "external/uh-gfx")
    parser.add_argument("--blender", type=Path, default=UH / "external/blender-2.79b-linux-glibc219-x86_64/blender")
    parser.add_argument("--reference", type=Path, default=UH / "content/gui/icons/resources/32")
    parser.add_argument("--out", type=Path, default=HERE / "original-renders")
    parser.add_argument("--icon", action="append", choices=SOURCES)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    for icon in args.icon or SOURCES:
        render(icon, args.sources.resolve(), args.blender.resolve(), args.reference.resolve(), args.out.resolve())


if __name__ == "__main__":
    main()
