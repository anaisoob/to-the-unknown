# The Citizens' church

`as_chapel_bordertown0`, the pavilion's look at the Citizens' tier: a small stone church
(nave, a lower choir, a tower with a spire) on the pavilion's 2x2 field. It is built with the
townhouses' own masonry, roof, window trim, light and camera (`art/citizen-townhouses`), so
it looks put up by the same masons as the houses round it; the roof has the flat red clay
tiles of their variants. The fork's chapel, a model of another style, stood out among them.

```bash
B=../unknown-horizons/external/blender-4.5.16-linux-x64/blender
$B -b --factory-startup --disable-autoexec --python art/citizens-church/render.py -- OUT clay
uv run --no-project --with pillow python -I art/install_views.py OUT art/citizens-church/as_chapel_bordertown0
```

`clay` (the default) or `slate` chooses the roof. The images are 256x416 at @2x; the game
anchors them like any 2x2 building. `tools/convert_uh.py` (REDRAWN) takes them instead of
the fork's chapel. Credits: `CREDITS.txt` (added to `LICENSE.txt`). Licence: CC BY-SA 3.0 for
the images, GPL 2.0 or later for the script.
