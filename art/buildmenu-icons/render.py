# SPDX-License-Identifier: GPL-2.0-or-later
"""Render the surviving Unknown Horizons build-menu sources at 92 x 92."""

import argparse
import json
import os
import re
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent
PROJECT = HERE.parents[1]
UH = Path(os.environ.get("UH", PROJECT.parent / "unknown-horizons"))
MASTER = "dauerflucher/gui/buildmenu_icons/buildmenu_icons-BLENDER_v249.blend"
JANEXX = "janexx/gui/buildmenu_icons/"
ORA = "orakeldel/ressource_icons/"
DEFAULT_BLENDER = UH / "external/blender-2.79b-linux-glibc219-x86_64/blender"

# Source paths are relative to external/uh-gfx/buildmenu-originals, except the
# already preserved stonemason and wall files. Layer indices are zero-based.
SOURCES = {
    "002": (MASTER, {"layers": [0, 2]}),
    "003": (MASTER, {"layers": [0, 7]}),
    "004": (MASTER, {"layers": [0, 1]}),
    "005": ("dauerflucher/gui/religion_need-BLENDER_v247.blend", {"layers": [0, 1], "cross": True}),
    "007": (MASTER, {"layers": [0, 6]}),
    "008": (MASTER, {"layers": [0, 3]}),
    "011": (MASTER, {"layers": [0, 8]}),
    "012": (MASTER, {"layers": [0, 4]}),
    "013": (MASTER, {"layers": [0, 5]}),
    "017": ("../trees/oa_tree_spruce_1.blend", {"layers": [4], "spruce": True}),
    "026": ("manthus/destillery/GUI-BLENDER_v256.blend", {}),
    "028": ("manthus/mountain-mine/GUI-BLENDER_v256.blend", {"layers": [0, 2]}),
    "029": ("manthus/smeltery/resource1-BLENDER_v256.blend", {}),
    "030": ("dauerflucher/gui/tools-BLENDER_v246.blend", {}),
    "031": ("manthus/charcoal-pile/gui-BLENDER_v256.blend", {"layers": [0]}),
    "032": ("eoc/gui/icons/buildmenu/mug.xcf", {}),
    "035": (ORA + "salt_pondds/icon_salt_ponds-BLENDER-v259.blend", {}),
    "036": (ORA + "tobacco/tobacco_leaves-BLENDER-v259.blend", {}),
    "039": (JANEXX + "pigsty/pigsty_buildmenuicon-BLENDER-v277.blend", {}),
    "041": (ORA + "butchery/icon_butchery-BLENDER-v259.blend", {}),
    "045": ("eoc/gui/icons/buildmenu/fire.xcf", {}),
    "048": ("food_pack_0.blend", {"bread": True}),
    "049": (JANEXX + "spice_field/spice_field_buildmenu_BLENDER-v272.blend", {}),
    "050": (JANEXX + "Blender/condiments-BLENDER-v272.blend", {}),
    "051": (MASTER, {"layers": [0, 2]}),
    "052": (MASTER, {"layers": [0, 2]}),
    "054": (JANEXX + "stone pit/stonepit_buildmenu-BLENDER-v277_cycles.blend", {}),
    "055": ("../pioneer-static/stonemason.blend", {}),
    "060": (JANEXX + "cocoa_field/cacao_field_buildmenu_icon-BLENDER-v276.blend", {}),
    "061": ("janexx/gui/ressources/vine/vines_grapes_BLENDER-276.blend", {"grapes": True}),
    "064": (MASTER, {"layers": [0, 2]}),
    "065": (JANEXX + "winery/winery_buildmenuIcon.blend", {}),
    "068": (JANEXX + "Brewery/brewery_buildmenuIcon.blend", {}),
    "071": ("../pioneer-static/wall-wooden.blend", {}),
    "150": ("../chicken/hen/scene.gltf", {}),
}


# Original building and resource scenes used when no dedicated icon scene survives.
MODEL_SOURCES = {
    "001": "../pioneer-static/warehouse-pioneers.blend",
    "006": "../signalfire-ground/signalfire-II-BLENDER_v248.blend",
    "015": "unknownscribe/buildings/road/dirt_road-BLENDER_v263a.blend",
    "018": "../pioneer-static/pasture.blend",
    "021": "../dauerflucher/gui/logbook-BLENDER_v245.blend",
    "024": "../pioneer-static/brickyard.blend",
    "025": "../pioneer-static/clay-pit.blend",
    "038": "../pioneer-static/cattlerun.blend",
    "043": "unknownscribe/buildings/road/gravel_road-BLENDER_v263a.blend",
    "044": "../pioneer-static/woodentower.blend",
    "046": "janexx/gui/ressources/grain/grain_res-BLENDER-v276.blend",
    "047": "../pioneer-static/windmill.blend",
    "053": "../pioneer-static/barracks.blend",
    "066": "../pioneer-static/weaponsmith.blend",
    "067": "../cannon-foundry/cannonfoundry_BLENDER-v276.blend",
    "069": "../pioneer-static/hopfield.blend",
    "087": "../pioneer-static/publicbath.blend",
}
SOURCES.update({icon: (source, {"model": True, "icon": icon})
                for icon, source in MODEL_SOURCES.items()})


def run(*args):
    subprocess.run([str(arg) for arg in args], check=True)


def texture_paths(icon, root):
    """Repair known broken historical texture paths using the preserved originals."""
    external = root.parent
    market = root / "egore"
    stone = external / "deposits/stone/textures"
    repairs = {
        "001": {name: external / "pioneer-static/warehouse-pioneers-resources" / name
                for name in ("Unbenannt-1.jpg", "dirt.png")},
        "006": {name: external / "signalfire/resources" / name
                for name in ("stones.png", "stones_bump.png", "planks_a.png")},
        "024": {"Unbenannt-1.jpg": external / "lumberjack/Unbenannt-1.jpg"},
        "025": {"Unbenannt-1.jpg": external / "lumberjack/Unbenannt-1.jpg"},
        "043": {"gravel3.psd": root / "unknownscribe/buildings/road/textures/gravel3.png"},
        "047": {name: external / "pioneer-static/windmill-resources" / name
                for name in ("sails.png", "sails_N.png")},
        "066": {name: external / "pioneer-static/weaponsmith-resources" / name
                for name in ("base_texture.png", "normalmap.png", "specularmap.png")},
        "069": {"hopleaf_janexx.png": external / "pioneer-static/hopfield-resources/hopleaf_janexx.png"},
        "087": {"paving.png": external / "pioneer-static/publicbath-resources/paving.png"},
        "017": {"dirt_texture3.png": external / "trees/dirt_texture3.png"},
        "004": {
            "marktstand_Cube.tga": market / "marktstand_Cube.tga",
            "marktstand_Plane.tga": market / "marktstand_Plane.tga",
        },
        "035": {"salt.png": external / "salt-ponds/salt.png"},
        "041": {"dirt.png": external / "tobacconist/dirt.png"},
        "054": {"ground_alpha.jpg": stone / "ground_alpha.jpg"},
        "055": {
            "dirt_texture1.png": external / "pioneer-static/stonemason-resources/dirt_texture1.png",
            "dirt.png": external / "pioneer-static/stonemason-resources/dirt.png",
            **{name: stone / "stone_pattern_70" / name
               for name in ("diffus.tga", "normal.tga", "specular.tga")},
        },
    }
    return {name: str(path) for name, path in repairs.get(icon, {}).items() if path.is_file()}


def margin(image, output):
    """Preserve the original projection; only shrink a composition if it reaches the edge."""
    bounds = subprocess.check_output(
        ["convert", str(image), "-alpha", "extract", "-threshold", "0", "-format", "%@", "info:"],
        text=True,
    )
    width, height, x, y = map(int, re.fullmatch(r"(\d+)x(\d+)\+(\d+)\+(\d+)", bounds).groups())
    if width == 0 or height == 0:
        raise ValueError(f"Empty render: {image}")
    if min(x, y, 92 - x - width, 92 - y - height) < 4:
        run("convert", image, "+repage", "-filter", "Lanczos", "-resize", "82x82!", "-background", "none",
            "-gravity", "center", "-extent", "92x92", "-strip", "PNG32:" + str(output))
    else:
        run("convert", image, "-strip", "PNG32:" + str(output))


def xcf(icon, source, image):
    if icon == "032":
        # Composite the original 400px line art and filled mug. The old icon's
        # brown pewter body and pale gold drink correspond to separate XCF layers.
        with TemporaryDirectory() as temp:
            temp = Path(temp)
            run("convert", str(source) + "[3]", "-colorspace", "sRGB",
                "-fill", "#79694a", "-colorize", "32%", temp / "body.png")
            run("convert", str(source) + "[0]", "-colorspace", "sRGB",
                "-channel", "R", "-evaluate", "multiply", "1.85", "+channel",
                "-channel", "G", "-evaluate", "multiply", "1.48", "+channel",
                "-channel", "B", "-evaluate", "multiply", ".65", "+channel",
                "-fill", "#d0b886", "-colorize", "28%", temp / "drink.png")
            run("convert", "-background", "none", temp / "body.png", temp / "drink.png",
                "-flatten", "-trim", "+repage", "-filter", "Lanczos", "-resize", "75x75",
                "-gravity", "center", "-extent", "92x92", image)
    else:
        # Keep the source's compositing and pixel proportions.
        with TemporaryDirectory() as temp:
            composite = Path(temp) / "composite.png"
            run("convert", "-background", "none", source, "-flatten", composite)
            run("convert", composite, "+repage", "-filter", "Lanczos", "-resize", "92x92",
                "+repage", "-background", "none", "-gravity", "center", "-extent", "92x92", image)



def model_composite(icon, root, reference, raw, temp):
    """Restore the original meadow texture and the shipped edge feathering."""
    if icon not in {"015", "018", "038", "043", "087"}:
        return raw
    mask = temp / "reference-alpha.png"
    run("convert", reference / f"{icon}.png", "-alpha", "extract",
        "-filter", "Lanczos", "-resize", "92x92!", mask)
    if icon != "087":
        grass = root.parent / "pioneer-static/grass_4.png"
        patch = temp / "grass.png"
        if icon in {"015", "043"}:
            ground_alpha = mask
            run("convert", grass, "-resize", "92x92!", "-modulate", "95,76,100", patch)
        else:
            ground_alpha = temp / "ground-alpha.png"
            source = root / "janexx/gui/ressources/grass/textures/ground Tex.png"
            height = 66 if icon == "018" else 48
            run("convert", source, "-alpha", "extract", "-resize", f"82x{height}!",
                "-background", "black", "-gravity", "south", "-extent", "92x88",
                "-gravity", "north", "-extent", "92x92", ground_alpha)
            run("convert", grass, "-resize", "92x92!", "-modulate", "83,75,100", patch)
        run("convert", patch, "-alpha", "off", ground_alpha,
            "-compose", "CopyOpacity", "-composite", patch)
        foreground = temp / "foreground.png"
        if icon == "018":
            run("convert", raw, "-flop", foreground)
        else:
            foreground = raw
        composite = temp / "composite.png"
        run("convert", patch, foreground, "-compose", "Over", "-composite", composite)
        raw = composite
    if icon in {"038", "087"}:
        faded = temp / "faded.png"
        run("convert", mask, "-alpha", "copy", mask)
        run("convert", raw, mask, "-compose", "DstIn", "-composite", faded)
        raw = faded
    return raw


def render(icon, root, blender, reference, output):
    name, options = SOURCES[icon]
    source = (root / name).resolve()
    if not source.is_file():
        raise FileNotFoundError(source)
    with TemporaryDirectory() as temp:
        temp = Path(temp)
        raw = temp / "raw.png"
        if source.suffix == ".xcf":
            xcf(icon, source, raw)
        elif icon == "150":
            modern = root.parent.parent / "blender-4.5.16-linux-x64/blender"
            run(modern, "-b", "--factory-startup", "--disable-autoexec", "-t", "6",
                "--python-exit-code", "1", "--python", HERE / "render_chicken.py", "--", source, raw)
        else:
            config = dict(options, output=str(raw), textures=texture_paths(icon, root))
            script = "render_model.py" if options.get("model") else "render_scene.py"
            run(blender, "-b", "-noaudio", "--disable-autoexec", "-t", "6", source,
                "--python-exit-code", "1", "--python", HERE / script,
                "--", json.dumps(config))
        if icon == "026":
            straight = temp / "straight.png"
            run("convert", raw, "-background", "none", "-rotate", "6",
                "+repage", "-gravity", "center", "-extent", "92x92", straight)
            raw = straight
        if icon == "048":
            crust = temp / "crust.png"
            run("convert", raw, "-modulate", "86,100,100", crust)
            raw = crust
        if icon == "036":
            green = temp / "green.png"
            run("convert", raw, "-modulate", "112,108,100", green)
            raw = green
        if icon == "039":
            # The shipped XCF flipped the pig and feathered the background.
            # Reuse its resulting alpha mask at double resolution over the new
            # native render, keeping the HD colours of the original Blender mesh.
            mask = temp / "mask.png"
            run("convert", reference / "039.png", "-alpha", "extract",
                "-filter", "Lanczos", "-resize", "92x92!", mask)
            flipped = temp / "flipped.png"
            run("convert", raw, "-flop", "-alpha", "off", mask,
                "-compose", "CopyOpacity", "-composite", flipped)
            raw = flipped
        if options.get("model"):
            raw = model_composite(icon, root, reference, raw, temp)
        margin(raw, output / f"{icon}@2x.png")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sources", type=Path, default=UH / "external/uh-gfx/buildmenu-originals")
    parser.add_argument("--blender", type=Path, default=DEFAULT_BLENDER)
    parser.add_argument("--reference", type=Path, default=UH / "content/gui/icons/buildmenu")
    parser.add_argument("--out", type=Path, default=HERE / "icons/buildmenu")
    parser.add_argument("--icon", action="append", choices=SOURCES)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    for icon in args.icon or SOURCES:
        render(icon, args.sources.resolve(), args.blender.resolve(), args.reference.resolve(),
               args.out.resolve())


if __name__ == "__main__":
    main()
