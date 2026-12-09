# Citizens' stone house with arched windows (as_stonehouse2, as_stonehouse5)

Viktoria S's second Citizens house as the fork rebuilt it (`house2.py`, the fork's
`development/render_hd_citizen_house2.py` with its imports pointed at
`../citizen-townhouses/townhouses.py`), in its two roofs: dark slate (`as_stonehouse2`) and
warm slate (`as_stonehouse5`). The fork's dark glass and dark glazing bars read as black holes
at the game's size, and the house stood on a paved square. `render.py` gives it the windows of
the other Citizens' houses (`../citizen-townhouses/windows.py`: glass that catches the sky,
white frames and bars, a white rim in the arches) and the ground of `as_stonehouse1` and
`as_stonehouse4` instead of the paving:

| Set | Slate | Ground | Windows |
|---|---|---|---|
| as_stonehouse2 | dark | tufts (grass, bushes, flowers) | shutters (ground floor) |
| as_stonehouse5 | warm | worn (trodden earth, stones, weeds) | frames |

```bash
B=../unknown-horizons/external/blender-4.5.16-linux-x64/blender
$B -b --factory-startup --disable-autoexec --python art/citizen-house2/render.py -- dark tufts shutters OUT2
$B -b --factory-startup --disable-autoexec --python art/citizen-house2/render.py -- warm worn frames OUT5
uv run --no-project --with pillow python -I art/install_views.py OUT2 art/citizen-house2/as_stonehouse2
uv run --no-project --with pillow python -I art/install_views.py OUT5 art/citizen-house2/as_stonehouse5
```

`tools/convert_uh.py` (REDRAWN) takes these images instead of the fork's. Licence: CC BY-SA
3.0 for the images, GPL 2.0 or later for the scripts. Credits: `CREDITS.txt`.
