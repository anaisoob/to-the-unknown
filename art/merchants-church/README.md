# The Merchants' church

`as_cathedral_gnemegorl0`, the pavilion's look at the Merchants' tier, drawn again: the
fork's gothic cathedral is far too big for the pavilion's 2x2 field and, shrunk onto it,
looks like a toy beside the Merchants' houses. This is a gothic town church on that field:
a buttressed nave with tall pointed windows, a choir of half an octagon under a hipped
roof, a west tower with a portal in three orders and a rose window, four pinnacles round a
tall octagonal slate spire, a gilt cross. Slabs along its walls (an uneven edge) and to the
portal, grass beyond thinning out into the map's grass (`GROUND = 'apron'`; `paved` and
`green` are the other choices).

It is modelled stone by stone and slate by slate with the townhouses' helpers
(`art/citizen-townhouses/townhouses.py`: stones, materials, light), at the scale and with the
camera of the Merchants' houses.

```bash
B=../unknown-horizons/external/blender-4.5.16-linux-x64/blender
$B -b --factory-startup --disable-autoexec --python art/merchants-church/render.py -- OUT
uv run --no-project --with pillow python -I art/install_views.py OUT art/merchants-church/as_cathedral_gnemegorl0
```

The images are 256x448 at @2x; the game anchors them like any 2x2 building.
`tools/convert_uh.py` (REDRAWN) takes them instead of the fork's cathedral. Credits:
`CREDITS.txt` (added to `LICENSE.txt`). Licence: CC BY-SA 3.0 for the images, GPL 2.0 or
later for the script.
