# Top bar and buttons from kaschte's vector originals

`export.py` exports the pictures listed in its `PICTURES` at twice the size from
`kaschte/icons/gui-1.svg` and `gui-2.svg` of https://github.com/unknown-horizons/gfx , the
drawings the Unknown Horizons interface was cut from. See the script's docstring for how.

    uv run --no-project --with resvg-py --with pillow --with numpy python art/hud-kaschte/export.py \
        --svg ../unknown-horizons/external/uh-gfx/kaschte/icons --uh ../unknown-horizons --out art/hud-kaschte

`tools/convert_uh.py` takes these over `art/hud-hd` (and `art/hud-originals` over these).
Pictures not in the drawings (the minimap ring, the action buttons, the pistol arrows, the
upgrade buttons) stay as `art/hud-hd` draws them.

The build menu button frame (buildmenu_button_bg) is drawn a little smaller in the SVG than
in the old picture; export.py scales the drawing itself onto the old outline (FIT), so the
icons sit in the middle of their frames.
Its glass shine ended in a hard line a quarter down, which looked like a fault: soft_gloss()
lets it fade out downwards (the user chose this of four variants, 2026-12-20).
