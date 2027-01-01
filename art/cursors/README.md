# Mouse cursors at twice the size

`make.py` draws the normal arrow, the tearing tool's arrow with the bomb and the text cursor at
twice the fork's size (`images/cursors/<name>@2x.png`); `tools/convert_uh.py` (HD_GUI) puts them
beside the fork's pictures in gen/gui, and `scripts/cursors.gd` uses them for a larger interface.

    uv run --no-project --with pillow python3 art/cursors/make.py --compare /tmp/cursors

Originals: the arrow and the bomb arrow exist only as the fork's 18x25 PNGs (greyghost 2008,
dauerflucher 2009); no .blend, .xcf or .svg in github.com/unknown-horizons/gfx or the fork's
history, and no game model holds a bomb (the cannon scenes of hoehrer and the cannon foundry were
checked), so they are drawn as shapes in the fork's pixel coordinates and colours. The text
cursor was ours already (make_text_cursor.py). The sand cursor of the fork's editor is not used
here (the map editor makes its cursor from the ground tiles), so it is not redrawn.
The attack, pipette and rename cursors come later.
