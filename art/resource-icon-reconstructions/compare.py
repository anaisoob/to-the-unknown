# SPDX-License-Identifier: GPL-2.0-or-later
"""Make a side-by-side resource icon sheet with ImageMagick."""

import argparse
import subprocess
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
NAMES = {
    "001": "Gold", "002": "Raw wool", "003": "Textile", "004": "Boards", "005": "Meat",
    "006": "Tools", "007": "Bricks", "008": "Timber", "009": "Grass",
    "010": "Wool yarn", "011": "Faith", "012": "Forage", "013": "Deer", "014": "Happiness", "015": "Potatoes",
    "016": "Education", "017": "Sugarcane", "018": "Sugar", "019": "Community", "020": "Clay deposit",
    "021": "Clay", "022": "Liquor", "023": "Charcoal", "024": "Iron deposit",
    "025": "Iron ore", "026": "Iron ingots", "027": "Social life", "028": "Fish",
    "029": "Salt", "030": "Tobacco plant", "031": "Dried tobacco leaves", "039": "Acorns",
    "042": "Wheat", "044": "Flour",
    "052": "Stone blocks", "053": "Cocoa beans", "055": "Confectionery", "056": "Candle",
    "058": "Grapes", "059": "Beehives",
}


def comparison(references, renders, output, icons, earlier, heading, detail):
    history = earlier or [("Previous HD", ROOT / "art/resource-icons")]
    versions = [("Original SD", references), *history, (heading, renders)]
    width = 32 + 256 * len(versions)
    height = 831 if detail else 596
    command = ["magick", "-size", f"{width}x{height}", "xc:#f1e8d6",
               "-font", "DejaVu-Sans-Bold", "-fill", "#30261b", "-pointsize", "25",
               "-annotate", "+28+40", "Resource icons",
               "-font", "DejaVu-Sans", "-pointsize", "13", "-fill", "#5a4b39",
               "-annotate", "+28+62", "Enlarged detail and 32 px game size"]
    columns = [28 + 256 * index for index in range(len(versions))]
    for x, (heading, _) in zip(columns, versions):
        command += ["-font", "DejaVu-Sans-Bold", "-pointsize", "14", "-fill", "#30261b",
                    "-annotate", f"+{x}+105", heading]
    rows = [(icons[0], None), (icons[1], None)]
    if detail:
        rows.insert(1, (icons[0], detail))
    for row, (icon, crop) in enumerate(rows):
        top = 115 + row * 235
        for index, (left, (_, folder)) in enumerate(zip(columns, versions)):
            file = Path(folder) / (f"{icon}.png" if index == 0 else f"{icon}@2x.png")
            label, zoom = crop or (f"{icon}  {NAMES[icon]}", None)
            command += [
                "-fill", "#e7dbc3", "-draw", f"roundrectangle {left},{top} {left + 232},{top + 207} 10,10",
                "-font", "DejaVu-Sans-Bold", "-pointsize", "12", "-fill", "#5a4b39",
                "-annotate", f"+{left + 13}+{top + 22}", label,
                "(", str(file), "-filter", "Point",
            ]
            if zoom:
                command += ["-resize", "128x128", "-crop", zoom, "+repage"]
            command += [
                "-resize", "160x160", ")",
                "-geometry", f"+{left + 13}+{top + 33}", "-composite",
            ]
            if not zoom:
                command += [
                    "(", str(file), "-filter", "Triangle", "-resize", "32x32", ")",
                    "-geometry", f"+{left + 186}+{top + 140}", "-composite",
                ]
    subprocess.run([*command, str(output)], check=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--references", type=Path, default=(
        ROOT.parent / "unknown-horizons/content/gui/icons/resources/32"))
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--renders", type=Path)
    parser.add_argument("--earlier", nargs=2, action="append", metavar=("LABEL", "FOLDER"))
    parser.add_argument("--heading", default="Blender reconstruction")
    parser.add_argument("--detail", nargs=2, metavar=("LABEL", "CROP"),
                        help="add a detail row for the first icon, using a crop on its 128 px canvas")
    parser.add_argument("icons", nargs=2, choices=NAMES)
    args = parser.parse_args()
    comparison(args.references, args.renders or args.out.parent, args.out, args.icons,
               args.earlier, args.heading, args.detail)


if __name__ == "__main__":
    main()
