# The Merchants' churches

The pavilion's looks at the Merchants' tier: three town churches as Europeans built them overseas,
each in two colours, so that the churches of a town are not all alike. They are made with the parts,
textures, light and camera of the Merchants' houses (`art/merchant-houses/houses.py`).

| Sets | Church | After |
| --- | --- | --- |
| `as_cathedral_gnemegorl0`, `as_church_english1` | English: brick or stucco, tall round-headed windows, a square tower with a clock, a wooden lantern and a slender spire | Bruton Parish Church, Williamsburg (1715: brick, round-headed windows; 1769: a brick tower with a wooden octagon); Old North Church, Boston (1723; wooden spire and swallow-tailed vane 1740); steeple clocks are known from 1741 (Guilford, Connecticut) |
| `as_church_dutch0`, `as_church_dutch1` | Dutch: field stone or limewash, a flaring gambrel roof, an open eight-sided belfry on the ridge | The Old Dutch Church of Sleepy Hollow, New York (1685 to 1699); its three-sided end is a plain gable here |
| `as_church_spanish0`, `as_church_spanish1` | Spanish: limewashed walls with corners of dark stone, a curved gable, a bell tower, low tiled roofs | San Blas, Coamo, Puerto Rico (1661, its curved front 1784); the tower of Espiritu Santo, Havana (early 1700s); tiled timber roofs (Potosi chapel, Guanabacoa, 1644). The small dome on the tower is ours |

The English and Dutch ones are as likely, the Spanish a little rarer (`MERCHANT_CHURCHES` in
`tools/convert_uh.py`).

The Unknown Horizons archive has no such church: its own are the wooden chapel and the clinker church
of the lower tiers. Before 0.4 this was a white gothic church of ours, which looked like the 1800s,
and before that the fork's cathedral, far too big for the pavilion's 2x2 field.

```bash
B=../unknown-horizons/external/blender-4.5.16-linux-x64/blender
$B -b --factory-startup --disable-autoexec --python art/merchants-church/churches.py -- steeple OUT
uv run --no-project --with pillow python -I art/install_views.py OUT art/merchants-church/as_cathedral_gnemegorl0
```

`steeple` and `steeple_cream` are the English sets, `dutch` and `dutch_lime`, `spanish` and
`spanish_ochre` the others, in the table's order. It needs the textures of
`art/merchant-houses` (its README). The images are 256x448 at @2x; the game anchors them like any
2x2 building. Credits: `CREDITS.txt` (added to `LICENSE.txt`). Licence: CC BY-SA 3.0 for the images,
GPL 2.0 or later for the script.
