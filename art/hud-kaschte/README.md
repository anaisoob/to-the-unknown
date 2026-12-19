# Top bar and buttons from kaschte's vector originals

`export.py` exports the pictures listed in its `PICTURES` at twice the size from
`kaschte/icons/gui-1.svg` and `gui-2.svg` of https://github.com/unknown-horizons/gfx , the
drawings the Unknown Horizons interface was cut from. See the script's docstring for how.

    uv run --no-project --with resvg-py --with pillow --with numpy python art/hud-kaschte/export.py \
        --svg ../unknown-horizons/external/uh-gfx/kaschte/icons --uh ../unknown-horizons --out art/hud-kaschte

`tools/convert_uh.py` takes these over `art/hud-hd` (and `art/hud-originals` over these).
Pictures not in the drawings (the minimap ring, the action buttons, the pistol arrows, the
upgrade buttons) stay as `art/hud-hd` draws them.
