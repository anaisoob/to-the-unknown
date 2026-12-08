# The public bath

`as_bath`, the Merchants' public bath: AndyMender's model (the fork's
`external/uh-gfx/pioneer-static/publicbath.blend`, not in git) with its own camera, lights and
materials, drawn again in Blender 4.5 with ground that fits the map: the stone platform no
longer fills the whole field, grass thins out round it into the map's grass, a path of slabs
leads to the door, bushes at three corners (`art/ground.py`).

```bash
B=../unknown-horizons/external/blender-4.5.16-linux-x64/blender
$B -b --factory-startup --disable-autoexec ../unknown-horizons/external/uh-gfx/pioneer-static/publicbath.blend \
	--python art/publicbath/render.py -- OUT
uv run --no-project --with pillow python -I art/install_views.py OUT art/publicbath/as_bath
```

`tools/convert_uh.py` (REDRAWN) takes them instead of the fork's images. Credits:
`CREDITS.txt`. Licence: CC BY-SA 3.0 for the images, GPL 2.0 or later for the script.
