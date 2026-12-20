# SPDX-License-Identifier: GPL-2.0-or-later
"""Compare the shipped, selected, and original-source goods icons at 1x and 2x."""

import argparse
from pathlib import Path

from compare import NAMES
from PIL import Image, ImageDraw, ImageFont
from render_originals import HERE, SOURCES, UH

LABELS = dict(NAMES, **{"031": "Dried tobacco", "045": "Spice plants", "046": "Spices",
                       "047": "Condiments", "051": "Stone deposit", "057": "Vines",
                       "089": "Hop plants", "090": "Hops"})


def sheet(reference, selected, originals, output, scale):
    icons = sorted(SOURCES)
    half = (len(icons) + 1) // 2
    size = scale * 32
    row_height = size + 17
    column_width = max(96, size + 24)
    panel_width = 148 + 3 * column_width
    image = Image.new("RGBA", (panel_width * 2 + 24, 45 + half * row_height), "#c4b998")
    draw = ImageDraw.Draw(image)
    font = ImageFont.truetype("DejaVuSans.ttf", 12)
    heading = ImageFont.truetype("DejaVuSans-Bold.ttf", 12)
    for panel in range(2):
        left = panel * panel_width + 12
        for column, title in enumerate(("Old", "Ours", "Original model")):
            x = left + 130 + (column + .5) * column_width
            draw.text((x, 18), title, font=heading, fill="#382d20", anchor="mm")
        for row, icon in enumerate(icons[panel*half:(panel+1)*half]):
            y = 35 + row * row_height
            if row % 2 == 0:
                draw.rectangle((left, y-3, left+panel_width-12, y+row_height-4), fill="#d0c3a2")
            draw.text((left+5, y+size/2), f"{icon} {LABELS.get(icon, '')}", font=font,
                      fill="#382d20", anchor="lm")
            paths = [reference / f"{icon}.png", selected / f"{icon}@2x.png", originals / f"{icon}@2x.png"]
            for column, path in enumerate(paths):
                icon_image = Image.open(path).convert("RGBA")
                icon_image = icon_image.resize((size, size), Image.Resampling.NEAREST if column == 0 else Image.Resampling.LANCZOS)
                x = left + 130 + column * column_width + (column_width - size) // 2
                image.alpha_composite(icon_image, (x, y))
    image.save(output)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path, default=UH / "content/gui/icons/resources/32")
    parser.add_argument("--selected", type=Path, default=HERE / "selected")
    parser.add_argument("--originals", type=Path, default=HERE / "original-renders")
    parser.add_argument("--out", type=Path, required=True)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    for scale in (1, 2):
        sheet(args.reference, args.selected, args.originals, args.out / f"goods-originals-{scale}x.png", scale)


if __name__ == "__main__":
    main()
