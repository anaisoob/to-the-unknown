#!/usr/bin/env python3
"""Render the trade route controls at 2x using CairoSVG, Pillow and the game's ship art."""

import argparse
import io
import json
from pathlib import Path

from cairosvg import svg2png
from PIL import Image, ImageEnhance, ImageOps

OUTPUT = Path(__file__).resolve().parent
PROJECT = OUTPUT.parents[1]
GUIDE = """
<linearGradient id="brass" x2="0" y2="1">
 <stop stop-color="#f8e4a4"/><stop offset=".45" stop-color="#b7904d"/>
 <stop offset="1" stop-color="#76512b"/>
</linearGradient>
<linearGradient id="paper" x2="0" y2="1">
 <stop stop-color="#f5ecd4"/><stop offset="1" stop-color="#c5a775"/>
</linearGradient>
<linearGradient id="sea" x2="0" y2="1">
 <stop stop-color="#86aeb2"/><stop offset="1" stop-color="#355a69"/>
</linearGradient>
<linearGradient id="green" x2="0" y2="1">
 <stop stop-color="#acc365"/><stop offset="1" stop-color="#5a8135"/>
</linearGradient>
"""


def raster(width, height, marks):
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="{width * 4}" height="{height * 4}"
        viewBox="0 0 {width} {height}"><defs>{GUIDE}</defs>{marks}</svg>'''
    output = svg2png(bytestring=svg.encode())
    with Image.open(io.BytesIO(output)) as source:
        return source.convert("RGBA").resize((width * 2, height * 2), Image.Resampling.LANCZOS)


# the pictures the game uses (tools/convert_uh.py HD_GUI); the others go to unused/ with --all
USED = {"icons/minimap/warehouse", "images/tabwidget/ship_to_warehouse", "images/tabwidget/warehouse_to_ship"}
USED |= {f"icons/ship/traderoute{s}" for s in ("", "_disabled", "_hover_to_disable", "_hover_to_enable")}
USED |= {f"images/buttons/{n}{s}" for n in ("up_15", "down_15", "delete_small") for s in ("", "_h")}
ALL = False


def save(path, image):
    if path not in USED and not ALL:
        return
    target = OUTPUT / ("" if path in USED else "unused") / f"{path}@2x.png"
    target.parent.mkdir(parents=True, exist_ok=True)
    image.save(target, optimize=True)


def state(image, brightness=1, color=1):
    alpha = image.getchannel("A")
    tone = ImageEnhance.Color(image.convert("RGB")).enhance(color)
    tone = ImageEnhance.Brightness(tone).enhance(brightness)
    tone.putalpha(alpha)
    return tone


def remove_mark(stroke):
    return f'<path d="M5 5l6 6m0-6-6 6" fill="none" stroke="{stroke}" stroke-width="2.6" stroke-linecap="round"/>'


def route_entries():
    arrow = """
    <path d="M3 11 12.5 2.6 22 11l-1 1.4H4z" fill="#523b25" stroke="#483222"
        stroke-width=".8" stroke-linejoin="round"/>
    <path d="M5.2 10.6 12.5 4l7.3 6.6z" fill="url(#brass)"/>
    <path d="m6 10 6.5-5.7 3.6 3.1" fill="none" stroke="#fae9b5" stroke-width=".55"/>
    """
    up = raster(25, 15, arrow)
    delete = raster(25, 20, """
    <rect x="3" y="2.6" width="19" height="15" rx="2" fill="url(#paper)"
        stroke="#8f7246" stroke-width=".7"/>
    <path d="M9 8.3h7l-.7 6.7h-5.6z" fill="#a96e51" stroke="#64422f" stroke-width=".9"/>
    <path d="M8.2 7.7h8.6M11 7V5.8h3V7m-2.6 2.8v3.7m2.2-3.7v3.7"
        fill="none" stroke="#61402e" stroke-width=".85" stroke-linecap="round"/>
    """)
    for name, image in (("up_15", up), ("down_15", ImageOps.flip(up)), ("delete_small", delete)):
        path = f"images/buttons/{name}"
        save(path, image)
        save(path + "_h", state(image, brightness=1.19))

    save("icons/resources/none", raster(16, 16, remove_mark("#a23223")))
    save("icons/resources/none_gray", raster(32, 32,
        f'<g opacity=".40" transform="translate(2 2) scale(1.75)">{remove_mark("#75603d")}</g>'))
    save("images/background/inv_bg", raster(49, 51, """
    <rect x=".6" y=".6" width="40" height="38.2" rx="2" fill="#a98657" fill-opacity=".08"/>
    <path d="M1 37V2.8Q1 1 3 1h35" fill="none" stroke="#846441" stroke-opacity=".42" stroke-width="1"/>
    <path d="M3 38h35q2 0 2-2V3" fill="none" stroke="#fff1cd" stroke-opacity=".38" stroke-width=".8"/>
    """))
    save("images/tabwidget/green_line", raster(7, 50, """
    <rect x="1" y=".45" width="5" height="49" rx="1" fill="#567f35" stroke="#405727" stroke-width=".8"/>
    <path d="M2.1 2v46" stroke="#a9c66c" stroke-width=".8"/>
    """))


def transfer_controls():
    for name, loading in (("warehouse_to_ship", True), ("ship_to_warehouse", False)):
        transform = "" if loading else 'transform="translate(11 0) scale(-1 1)"'
        fill, edge, highlight = ("#52b819", "#305614", "#a9e33d") if loading else (
            "#f37d13", "#824012", "#ffc24c"
        )
        save(f"images/tabwidget/{name}", raster(24, 10, f"""
        <g {transform}>
          <path d="M.6 3.2h5V.7l5 4.3-5 4.3V6.8h-5z" fill="{fill}"
            stroke="{edge}" stroke-width=".75" stroke-linejoin="round"/>
          <path d="M1.15 3.53h5V1.75L9.7 5" fill="none" stroke="{highlight}" stroke-width=".7"/>
        </g>
        <path d="M11.5 7h12l-2 2.2h-7.9z" fill="#62402a" stroke="#362820" stroke-width=".55"/>
        <path d="M17 1v6m4-4.1v4.1" stroke="#533724" stroke-width=".72"/>
        <path d="m16.6 2-3 4.2h3zm1 .4 2.1 3.8h-2.1zm3.1 1.1-1 2.8h1z"
          fill="#f3e8cb" stroke="#70513a" stroke-width=".35" stroke-linejoin="round"/>
        <path d="M14 8.5h6.9" stroke="#bd915d" stroke-width=".5"/>
        """))

    save("images/tabwidget/slider_grabber", raster(12, 18, """
    <rect x=".4" y=".4" width="11.2" height="17.2" rx="1" fill="#4a452a" stroke="#383321" stroke-width=".8"/>
    <path d="M1.3 15.9V2.3Q1.3 1.3 2.3 1.3h8.2" fill="none" stroke="#797251" stroke-width=".65"/>
    <path d="M2.2 16.4h7.6q.9 0 .9-1V2.5" fill="none" stroke="#29271a" stroke-width=".65"/>
    <path d="M3.3 7.1h5.4M3.3 10.1h5.4" fill="none" stroke="#37331f" stroke-width=".7" stroke-linecap="round"/>
    <path d="M3.3 7.7h5.4M3.3 10.7h5.4" fill="none" stroke="#776e46" stroke-width=".45" stroke-linecap="round"/>
    """))


def route_activity(gen):
    world = json.loads((gen / "world.json").read_text())
    page, x, y, width, height, *_ = world["ship"]["actions"]["idle"]["45"]["frames"][0]
    with Image.open(gen / f"atlas_{page}.png") as atlas:
        ship = atlas.crop((x, y, x + width, y + height)).convert("RGBA")
    ship = ship.crop(ship.getbbox())
    ship.thumbnail((61, 70), Image.Resampling.LANCZOS)
    badge = raster(52, 52, """
    <circle cx="26" cy="27.3" r="23.6" fill="#32271c" opacity=".27"/>
    <circle cx="26" cy="25.6" r="23.2" fill="url(#brass)" stroke="#624526" stroke-width="1.1"/>
    <circle cx="26" cy="25.6" r="19.9" fill="url(#paper)" stroke="#fff0c1" stroke-width=".85"/>
    <path d="M8.6 33Q17 31 26 33t17.4-1Q38 45.3 26 45.3q-12 0-17.4-12.3z" fill="url(#sea)"/>
    <path d="M10 34q5-2 10 0m-6 4q6-2 12 0m5 1q6-2 9-1" fill="none"
        stroke="#d6e0d1" stroke-width=".7" opacity=".74"/>
    <path d="M14 30q-5-7 1-13 4-4 12-4" fill="none" stroke="#825f39"
        stroke-width="1.15" stroke-linecap="round" stroke-dasharray="1 2.3"/>
    <path d="m13.7 28-2.5 3 3.9 1zm11.1-17.1L28 13l-3.2 2z" fill="#916f42"/>
    """)
    badge.alpha_composite(ship, (40, 77 - ship.height))
    path = "icons/ship/traderoute"
    cross = raster(52, 52, """
    <path d="m13 19 10.5 10.5m0-10.5L13 29.5" stroke="#e9d8b7" stroke-width="5.1" stroke-linecap="round"/>
    <path d="m13 19 10.5 10.5m0-10.5L13 29.5" stroke="#923d2c" stroke-width="3" stroke-linecap="round"/>
    """)
    disabled = state(badge, color=.62, brightness=.96)
    disabled.alpha_composite(cross)
    save(path, badge)
    save(path + "_disabled", disabled)
    save(path + "_hover_to_disable", state(disabled, brightness=1.12))
    save(path + "_hover_to_enable", state(badge, brightness=1.12))

    save("icons/minimap/warehouse", raster(16, 16, """
    <path d="M2.1 6.7 8 2l5.9 4.7v6.8H2.1z" fill="#e1cfa0" stroke="#563d26" stroke-width="1.1"/>
    <path d="M1 7 8 1.7 15 7" fill="none" stroke="#824e32" stroke-width="1.6"
        stroke-linecap="round" stroke-linejoin="round"/>
    <path d="M6.3 9.1h3.4v4.2H6.3z" fill="#715036"/>
    <path d="M3 12.4v-4h2.1m6 0H13v4" fill="none" stroke="#f5e5bb" stroke-width=".7"/>
    """))


def exit_buttons():
    for theme, body, outline in (
        ("light", "#e7d6ac", "#987b4d"),
        ("dark", "#705a41", "#33241b"),
    ):
        icon = raster(34, 40, f"""
        <rect x="2.8" y="3.5" width="28.4" height="30.6" rx="3.7" fill="#3c2b21" opacity=".26"/>
        <rect x="2.7" y="2.6" width="28.6" height="30.3" rx="3.7" fill="{body}"
            stroke="{outline}" stroke-width="1.15"/>
        <path d="M6 26V7.5Q6 6 8 6h18" fill="none" stroke="#fff0c5" opacity=".48"/>
        <path d="m9.3 18.1 5 5.3L25 12.3" fill="none" stroke="#314627" stroke-width="4.25"
            stroke-linejoin="round" stroke-linecap="round"/>
        <path d="m9.3 17.4 5 5.3L25 11.6" fill="none" stroke="#a6b765" stroke-width="2.3"
            stroke-linejoin="round" stroke-linecap="round"/>
        """)
        path = f"images/buttons/actions/{theme}/ok"
        save(path, icon)
        save(path + "_h", state(icon, brightness=1.15))
        save(path + "_d", state(icon, brightness=.81))
        save(path + "_bw", state(icon, color=0, brightness=.84))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gen", type=Path, default=PROJECT / "gen")
    parser.add_argument("--transfer-only", action="store_true", help="Render the arrows and amount slider thumb.")
    parser.add_argument("--all", action="store_true", help="Also the unused pictures, into unused/.")
    args = parser.parse_args()
    global ALL
    ALL = args.all
    transfer_controls()
    if args.transfer_only:
        return
    route_entries()
    route_activity(args.gen)
    exit_buttons()


if __name__ == "__main__":
    main()
