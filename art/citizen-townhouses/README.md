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

## Other roofs and walls

`variants.py` renders the same two houses with clay roofs and other walls, nine more looks
for the Citizens (EXTRA_VARIANTS in `tools/convert_uh.py`, weight 6 each; the fork's blue
roof `as_stonehouse3` goes down to 5), so a town is not all grey stone and slate:

| Set | House | Ground | Roof | Walls | Windows |
|---|---|---|---|---|---|
| as_stonehouse1 | d | tufts | slate | stone | shutters |
| as_stonehouse4 | e | worn | slate | stone | frames |
| as_stonehouse6 | d | tufts | plain (flat clay tiles) | stone | frames |
| as_stonehouse7 | d | tufts | plain | limewash | shutters |
| as_stonehouse8 | e | worn | pantile (curved clay tiles) | stone | shutters |
| as_stonehouse9 | e | worn | pantile | sandstone | frames |
| as_stonehouse10 | e | tufts | slate | limewash | shutters |
| as_stonehouse11 | d | tufts | slate | stone, corner stones | shutters |
| as_stonehouse12 | e | worn | slate | stone, corner stones | frames |
| as_stonehouse13 | d | tufts | plain | limewash, corner stones | shutters |
| as_stonehouse14 | e | worn | pantile | sandstone, corner stones | frames |
| as_stonehouse15 | e | worn | slate | stone below, timber frame with white plaster above | frames |
| as_stonehouse16 | e | worn | slate | the same, corner stones below | frames |
| as_stonehouse17 | e | worn | slate | stone below, timber frame with ochre plaster above | frames |
| as_stonehouse18 | d | tufts | slate | stone below with corner stones, white plaster above | shutters |

Windows (`windows.py`): the fork's dark glass and dark glazing bars read as black holes at
the game's size; `frames` gives glass that catches the sky and white frames and bars,
`shutters` adds open wooden shutters at about half the windows. as_stonehouse1 and 4 are
rendered with `variants.py` too since then (slate, stone).

```bash
$B -b --factory-startup --disable-autoexec --python art/citizen-townhouses/variants.py -- d tufts plain stone OUT frames
uv run --no-project --with pillow python -I art/install_views.py OUT art/citizen-townhouses/as_stonehouse6
```

A seventh argument chooses larger stones for the walls (`use_stones`, STONES in
`variants.py`): `blocks`, larger squarer stones in rows 0.105 high, or `ashlar`, big squared
blocks with fine joints, or `quoins`, the fork's rubble with squared corner stones two
courses high, long and short by turns, in a lighter dressed stone (QUOIN). Without it the
walls keep the fork's rubble courses.

```bash
$B -b --factory-startup --disable-autoexec --python art/citizen-townhouses/variants.py -- e worn slate stone OUT frames ashlar
```

`timbered.py` takes the arguments of `variants.py` and keeps the stone only up to the ground
floor (FLOOR); above it the walls are lime plaster between a dark oak sill, top plate, posts
(at the corners, beside the windows, at most 0.26 apart) and braces in the panels without a
window, and the gable of house e is plaster with a king post, a collar and two braces. The
plaster's colour comes from `PLASTER` (white or ochre):

```bash
PLASTER=white $B -b --factory-startup --disable-autoexec --python art/citizen-townhouses/timbered.py -- e worn slate stone OUT15 frames
PLASTER=white $B -b --factory-startup --disable-autoexec --python art/citizen-townhouses/timbered.py -- e worn slate stone OUT16 frames quoins
PLASTER=ochre $B -b --factory-startup --disable-autoexec --python art/citizen-townhouses/timbered.py -- e worn slate stone OUT17 frames
PLASTER=white $B -b --factory-startup --disable-autoexec --python art/citizen-townhouses/timbered.py -- d tufts slate stone OUT18 shutters quoins
uv run --no-project --with pillow python -I art/install_views.py OUT15 art/citizen-townhouses/as_stonehouse15
```

Credits: `CREDITS.txt` (added to `LICENSE.txt`).
