# The village school from the settlers on (as_school1)

The pioneers' school, Terwarf's plank hut in its fenced yard, stays the same through all tiers
in the fork. From the settlers on the school here is a long, low half-timbered schoolhouse:
the settlers' half-timbered house (`art/settler-house3`: Matthias Dittrich's (manthus) house
in Jana Weigel's (Janexx) settler house scene) 0.62 times as deep, 1.08 times as long and 0.78
times as high, with yellow plaster, without its chimney, at the back of the plot. In front of
its door is the pioneers' school's yard from Terwarf's `pioneer-static/school.blend` (log fence,
swing, climbing logs, water barrel, sacks and a box), turned round so that it lies before the
door, and the plank hut's bench stands by the door. The thatch is replaced by boards running
down both slopes, in the three woods of Terwarf's plank hut, with two ridge boards; a bell cote
of boards on the ridge holds the pioneers' school's bell. The ground is Janexx's house ground,
as round the settlers' houses (the pioneers' dirt yard, lit by another scene's lamps, looked
like a dark square). Both scenes stay in the fork's `external/uh-gfx` (not in git).

```bash
cd ../unknown-horizons/external/uh-gfx
B=../blender-2.79b-linux-glibc219-x86_64/blender
T=../../../to-the-unknown/art
$B -b pioneer-static/settler-house-janexx-1.blend --python $T/village-school/render.py -- \
  $PWD/buildmenu-originals/manthus/tavern-half-timbered-house/Tavern2-BLENDER_v254.blend \
  $PWD/pioneer-static/school.blend long,nodirt,boards,nochimney,bench,wall:eec040 OUT
uv run --no-project --with pillow python -I $T/install_views.py OUT $T/village-school/as_school1
```

`render.py` names the other variants that were tried (`hut`, `small`, `nofence`,
`tallwindows`, other wall colours). `tools/convert_uh.py` (EXTRA_VARIANTS) gives the school this
look from the settlers on. Licence: CC BY-SA 3.0 for the images, GPL 2.0 or later for the
script. Credits: `CREDITS.txt`.
