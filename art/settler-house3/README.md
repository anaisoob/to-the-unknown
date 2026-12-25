# The settlers' half-timbered house (as_house3)

A fourth settlers' house, seen half as often as each of the other three: the half-timbered
house that Matthias Dittrich (manthus) made for Unknown Horizons and that the game never used,
`manthus/tavern-half-timbered-house/Tavern2-BLENDER_v254.blend` in
https://github.com/unknown-horizons/gfx , set into Jana Weigel's (Janexx) settler house scene
`pioneer-static/settler-house-janexx-1.blend` (as_house1) so that it looks like her houses:
her camera, lamps, ground and grass, her white plaster, wood and glass, her chimney, and a
thatch roof of her reed over both slopes (the model has tiles only on the slope its camera
saw). Only its ground floor is kept, as wide as its upper storey was and 1.3 times as high,
under its roof (with both storeys it looked like the game's tavern, the same author's other
house), without the barrels at the door; 1.38 times the model's size. Both scenes stay in the fork's `external/uh-gfx` (not in git).

```bash
cd ../unknown-horizons/external/uh-gfx
B=../blender-2.79b-linux-glibc219-x86_64/blender
T=../../../to-the-unknown/art/settler-house3
$B -b pioneer-static/settler-house-janexx-1.blend --python $T/render.py -- $PWD/buildmenu-originals/manthus/tavern-half-timbered-house/Tavern2-BLENDER_v254.blend OUT
uv run --no-project --with pillow python -I $T/../install_views.py OUT $T/as_house3
```

`tools/convert_uh.py` (EXTRA_VARIANTS) adds it to the settlers' houses. Licence: CC BY-SA 3.0
for the images, GPL 2.0 or later for the script. Credits: `CREDITS.txt`.
