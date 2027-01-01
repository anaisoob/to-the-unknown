# A small pioneers' hut (as_hut3)

It is made from Kaschte's hut scene `pioneer-static/pioneer-house-02.blend` (as_hut1) in the
fork's `external/uh-gfx` (not in git), so that a pioneers' village has a hut of another shape:
the house alone, without its side room, its shingles the colour of straw; smaller than the
other huts, with more yard.

Same camera, size and grass as the fork's render of as_hut1.

```bash
B=../unknown-horizons/external/blender-2.79b-linux-glibc219-x86_64/blender
H=../unknown-horizons/external/uh-gfx/pioneer-static/pioneer-house-02.blend
$B -b $H --python art/pioneer-huts/render.py -- as_hut3 OUT3
uv run --no-project --with pillow python -I art/install_views.py OUT3 art/pioneer-huts/as_hut3
```

`tools/convert_uh.py` (EXTRA_VARIANTS) adds it to the pioneers' huts, as likely as each of
the other three. Licence: CC BY-SA 3.0 for the images, GPL 2.0 or later for the script.
Credits: `CREDITS.txt`.
