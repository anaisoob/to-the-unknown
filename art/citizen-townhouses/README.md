# Citizens' townhouses with ground at their foot

`as_stonehouse1` and `as_stonehouse4`, the two Citizens' stone houses that stood on the bare
map grass. They are the fork's houses, unchanged: `townhouses.py` is the fork's
`development/render_hd_citizen_townhouses.py` as it is there (it renders the fork's images pixel
for pixel). `render.py` adds uneven ground round the foot, so the houses do not look stuck
onto the map:

- `as_stonehouse1` (house D of the fork's script): `tufts`, grass tufts, a few bushes and flowers
  by the walls;
- `as_stonehouse4` (house E): `worn`, trodden earth that comes and goes round the house,
  heaps of loose stones, clumps of weeds.

```bash
B=../unknown-horizons/external/blender-4.5.16-linux-x64/blender
$B -b --factory-startup --disable-autoexec --python art/citizen-townhouses/render.py -- d tufts OUT_D
$B -b --factory-startup --disable-autoexec --python art/citizen-townhouses/render.py -- e worn OUT_E
```

The four views (45.png ... 315.png) go to `<set>/idle/<rotation>/0@2x.png` here, without
PNG text chunks (Blender writes the path of the scene into them). `tools/convert_uh.py`
(REDRAWN) takes them instead of the fork's images.

The houses are procedurally modelled townhouses made for To The Unknown after the Unknown
Horizons Citizens' house by Viktoria S; the ground adds no outside art. Licence: CC BY-SA 3.0
for the images (the fork's `doc/LICENSE`, as_stonehouse1 and as_stonehouse4), GPL 2.0 or later
for the scripts.
