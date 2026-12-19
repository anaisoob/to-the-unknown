#!/usr/bin/env python3
"""Make pixel-size old/new comparison sheets without changing the game or its converter."""

import argparse
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont
from render_hud import DIALOGS, EXTRA, MINIMAP, OUTPUT, PROJECT, TOP, Renderer

BG = "#506459"
INK = "#f6edd6"


def font(size, serif=False):
    if serif:
        return ImageFont.truetype(
            str(PROJECT.parent / "unknown-horizons/content/fonts/LinLibertineBI.ttf"),
            size,
        )
    return ImageFont.load_default(size=size)


def asset(renderer, path, new, scale):
    if new:
        with Image.open(OUTPUT / f"{path}@2x.png") as im:
            image = im.convert("RGBA")
        if scale == 1:
            image = image.resize(
                (image.width // 2, image.height // 2), Image.Resampling.LANCZOS
            )
    else:
        image = renderer.original(path)
        if scale == 2:
            image = image.resize(
                (image.width * 2, image.height * 2), Image.Resampling.BILINEAR
            )
    return image


def sheet(renderer, paths, name, scale, out, columns=3):
    # Each control is composited at its true logical size (1x) or native 2x size.
    max_w = max(renderer.original(p).width for p in paths) * scale
    max_h = max(renderer.original(p).height for p in paths) * scale
    cell_w = max(220, max_w * 2 + 45)
    cell_h = max_h + 55
    rows = (len(paths) + columns - 1) // columns
    canvas = Image.new("RGB", (columns * cell_w + 24, rows * cell_h + 54), BG)
    draw = ImageDraw.Draw(canvas)
    draw.text(
        (12, 12),
        f"{name} - {scale}x | original (left), HD (right)",
        fill=INK,
        font=font(18),
    )
    for i, path in enumerate(paths):
        x = 12 + (i % columns) * cell_w
        y = 44 + (i // columns) * cell_h
        title = Path(path).name
        if "/actions/" in path:
            title = f"{Path(path).parent.name}/{title}"
        draw.text((x + 4, y), title, fill=INK, font=font(12))
        for new in (False, True):
            image = asset(renderer, path, new, scale)
            pos = (
                x + 5 + int(new) * (cell_w // 2) + (cell_w // 2 - image.width) // 2,
                y + 21 + (max_h - image.height) // 2,
            )
            canvas.paste(image, pos, image)
    canvas.save(out / f"{name}-{scale}x.png")


def top_comparison(renderer, scale, out):
    logical_w, logical_h = 690, 118
    canvas = Image.new(
        "RGB", (logical_w * scale + 24, (logical_h * scale + 30) * 2 + 38), BG
    )
    d = ImageDraw.Draw(canvas)
    d.text(
        (12, 9),
        f"Top bar - {scale}x | same HUD geometry and resource icons",
        fill=INK,
        font=font(18),
    )
    for new in (False, True):
        offset = 37 + int(new) * (logical_h * scale + 30)
        d.text((12, offset), "HD" if new else "Original", fill=INK, font=font(13))
        row = compose_top(renderer, new, scale, logical_w, logical_h)
        canvas.paste(row, (12, offset + 20), row)
    canvas.save(out / f"top-hud-{scale}x.png")


def compose_top(renderer, new, scale, logical_w, logical_h):
    gen = renderer.dark_source
    row = Image.new("RGBA", (logical_w * scale, logical_h * scale), BG)

    def put(path, x, y):
        row.alpha_composite(
            asset(renderer, path, new, scale), (int(x * scale), int(y * scale))
        )

    def unchanged(path, x, y, w=None, h=None):
        with Image.open(gen / path) as src:
            image = src.convert("RGBA")
        target = (int((w or image.width) * scale), int((h or image.height) * scale))
        row.alpha_composite(
            image.resize(target, Image.Resampling.LANCZOS),
            (int(x * scale), int(y * scale)),
        )

    def label(text, x, y, size, center=False):
        ImageDraw.Draw(row).text(
            (int(x * scale), int(y * scale)),
            text,
            fill="#392d1b",
            font=font(size * scale, True),
            anchor="mt" if center else "lt",
        )

    root = "images/background/widgets/"
    put(root + "resbar_stats_bottom", 14, 83)
    put("images/resbar_stats/scales_icon", 19, 84)
    put(root + "res_mon_bg", 10, 10)
    unchanged("icons/resources/32/001@2x.png", 37, 22, 32, 32)
    label("30000", 52, 62, 16, True)
    label("+72", 58, 85, 14, True)
    for i, (r, num) in enumerate(
        (("004", "42"), ("006", "25"), ("007", "36"), ("005", "89"), ("003", "17"))
    ):
        x = 100 + i * 52
        put(root + "res_bg", x, 17)
        unchanged("icons/resources/32/" + r + "@2x.png", x + 12, 29, 24, 24)
        label(num, x + 24.5, 62, 16, True)
        if i == 0:
            put(root + "res_extra_bg", x, 83)
            label("-3", x + 24.5, 85, 15, True)
    x = 412
    put(root + "cityinfo_left", x, 25)
    for i in range(24):
        put(root + "cityinfo_fill", x + 6 + i * 10, 25)
    put(root + "cityinfo_right", x + 246, 25)
    unchanged("emblems/settlement_blue.png", x + 2, 11)
    put("icons/widgets/cityinfo/inhabitants", x + 180, 19)
    label("Rivanabia", x + 45, 29, 15)
    label("384", x + 224, 29, 15, True)
    return row


def minimap_comparison(renderer, scale, out):
    width, height = 230, 239
    canvas = Image.new(
        "RGB", ((width * 2 + 30) * scale + 24, (height + 14) * scale + 55), BG
    )
    draw = ImageDraw.Draw(canvas)
    draw.text((12, 10), f"Minimap and HUD controls - {scale}x", fill=INK, font=font(18))
    for new in (False, True):
        x = 12 + int(new) * (width + 30) * scale
        draw.text((x + 4, 35), "HD" if new else "Original", fill=INK, font=font(13))
        panel = compose_minimap(renderer, new, scale, width, height)
        canvas.paste(panel, (x, 55), panel)
    canvas.save(out / f"minimap-hud-{scale}x.png")


def compose_minimap(renderer, new, scale, width, height):
    panel = Image.new("RGBA", (width * scale, height * scale), BG)
    d = ImageDraw.Draw(panel)

    def poly(points, fill):
        d.polygon([(round(a * scale), round(b * scale)) for a, b in points], fill=fill)

    poly(((24, 104), (104, 44), (184, 104), (104, 164)), "#bfb39a")
    poly(
        ((74, 76), (95, 67), (111, 75), (115, 88), (104, 98), (82, 102), (67, 91)),
        "#8d7b56",
    )
    poly(
        ((128, 107), (155, 110), (151, 129), (130, 145), (116, 134), (114, 123)),
        "#8d7b56",
    )
    poly(((48, 102), (65, 105), (72, 119), (60, 130), (44, 116)), "#8d7b56")
    poly(((85, 106), (105, 103), (106, 119), (90, 123)), "#a70e16")

    def put(path, x, y):
        panel.alpha_composite(
            asset(renderer, path, new, scale), (int(x * scale), int(y * scale))
        )

    put("images/background/widgets/map_bg", 0, 0)
    buttons = "icons/widgets/minimap/"
    for name, xpos, ypos in (
        ("speed_up", 55, 23),
        ("speed_down", 20, 55),
        ("zoom_in", 120, 25),
        ("zoom_out", 152, 55),
        ("rotate_left", 53, 1),
        ("rotate_right", 107, 1),
    ):
        put(buttons + name, xpos, ypos)
    for name, xpos, ypos in (
        ("glass_small", 0, 0),
        ("glass_small", 35, 28),
        ("glass_big", 77, 38),
        ("glass_small", 126, 28),
        ("glass_small", 157, 0),
    ):
        put("images/buttons/" + name, 8 + xpos, 149 + ypos)
    for name, xpos, ypos in (
        ("tear", 3, 2),
        ("captainslog", 39, 32),
        ("build", 82, 42),
        ("diplomacy", 130, 32),
        ("gamemenu", 160, 0),
    ):
        put(buttons + name, 8 + xpos, 149 + ypos)
    ImageDraw.Draw(panel).text(
        (40 * scale, 40 * scale), "1x", fill="#3d3427", font=font(13 * scale, True)
    )
    return panel


def main():
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument(
        "--source", type=Path, default=PROJECT.parent / "unknown-horizons/content/gui"
    )
    p.add_argument(
        "--dark-source", type=Path, default=PROJECT.parent / "to-the-unknown/gen/gui"
    )
    p.add_argument("--out", type=Path, required=True)
    p.add_argument(
        "--part", choices=("top", "dialogs", "minimap", "extra"), default="top"
    )
    a = p.parse_args()
    a.out.mkdir(parents=True, exist_ok=True)
    r = Renderer(a.source, a.dark_source)
    for scale in (1, 2):
        if a.part == "top":
            sheet(r, TOP, "top-assets", scale, a.out)
            top_comparison(r, scale, a.out)
        elif a.part == "dialogs":
            for theme in ("light", "dark"):
                sheet(
                    r,
                    [path for path in DIALOGS if f"/{theme}/" in path],
                    f"dialogs-{theme}",
                    scale,
                    a.out,
                    columns=4,
                )
        elif a.part == "minimap":
            sheet(r, MINIMAP[1:], "minimap-assets", scale, a.out, columns=4)
            minimap_comparison(r, scale, a.out)
        else:
            sheet(r, EXTRA, "extra-buttons", scale, a.out, columns=4)


if __name__ == "__main__":
    main()
