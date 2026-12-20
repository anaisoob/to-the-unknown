# SPDX-License-Identifier: GPL-2.0-or-later
"""Make old/new contact sheets at actual menu size and at 2x using ImageMagick."""

import argparse
import subprocess
from pathlib import Path
from tempfile import TemporaryDirectory

HERE = Path(__file__).resolve().parent


def compare(reference, output, icons):
    output.mkdir(parents=True, exist_ok=True)
    with TemporaryDirectory() as temporary:
        temp = Path(temporary)
        for size in (46, 92):
            cells = []
            for icon in icons:
                original = reference / f"{icon}.png" if icon != "150" else (
                    HERE.parents[1] / "tools/extras/chickenrun.png"
                )
                rendered = HERE / "icons/buildmenu" / f"{icon}@2x.png"
                for variant, path, resize_filter in (
                    ("old", original, "point"), ("new", rendered, "Lanczos")
                ):
                    cell = temp / f"{icon}-{variant}.png"
                    subprocess.run(
                        ["convert", str(path), "-filter", resize_filter, "-resize",
                         f"{size}x{size}", str(cell)], check=True
                    )
                    cells.extend(["-label", f"{icon} {variant}", str(cell)])
            subprocess.run(
                ["montage", *cells, "-tile", "8x", "-geometry", "+10+8",
                 "-font", "DejaVu-Sans", "-pointsize", "11",
                 "-background", "#c4b998", str(output / f"buildmenu-{size // 46}x.png")],
                check=True
            )


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--reference", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--icon", action="append")
    args = parser.parse_args()
    icons = args.icon or sorted(p.name[:3] for p in (HERE / "icons/buildmenu").glob("*@2x.png"))
    compare(args.reference, args.out, icons)


if __name__ == "__main__":
    main()
