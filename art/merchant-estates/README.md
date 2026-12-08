# The Merchants' houses

`as_estate0` (ochre, half-timbered) and `as_estate1` (tall, white): the fork's procedural
houses (its `development/render_hd_merchant_houses.py`, copied here as `render.py`), drawn
again so their ground fits the map: slabs along the walls with an uneven edge and a path to
the door, grass and bushes beyond, thinning out into the map's grass (`art/ground.py`). The
fork paved the whole field, a grey square under each house.

```bash
B=../unknown-horizons/external/blender-4.5.16-linux-x64/blender
$B -b --factory-startup --disable-autoexec --python art/merchant-estates/render.py -- 0 --out OUT
uv run --no-project --with pillow python -I art/install_views.py OUT art/merchant-estates/as_estate0
```

`tools/convert_uh.py` (REDRAWN) takes them instead of the fork's images. Credits:
`CREDITS.txt`. Licence: CC BY-SA 3.0 for the images, GPL 2.0 or later for the script.
