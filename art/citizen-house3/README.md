# Citizens' sandstone house (as_stonehouse3)

The fork's sandstone residence, `external/uh-gfx/citizen-house3-review/stonehouse3-sandstone.blend`
in the fork (made after the original Citizens house by Viktoria S; the scene stays there, like
Blender and the other sources). `render.py` opens it and changes two things: the windows get
glass that catches the sky and white frames (the fork's dark glass read as black holes at the
game's size), and the square of sandstone paving gives way to trodden earth, loose stones and weeds, as at
`as_stonehouse4`.

```bash
B=../unknown-horizons/external/blender-4.5.16-linux-x64/blender
$B -b --factory-startup --disable-autoexec --python art/citizen-house3/render.py -- worn frames OUT
uv run --no-project --with pillow python -I art/install_views.py OUT art/citizen-house3/as_stonehouse3
```

`tools/convert_uh.py` (REDRAWN) takes these images instead of the fork's. Licence: CC BY-SA
3.0 for the images, GPL 2.0 or later for the script. Credits: `CREDITS.txt`.
