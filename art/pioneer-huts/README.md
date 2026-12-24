# Two more pioneers' huts (as_hut3, as_hut4)

Both are made from Kaschte's hut scene `pioneer-static/pioneer-house-02.blend` (as_hut1) in the
fork's `external/uh-gfx` (not in git), so that a pioneers' village has huts of other shapes:

- as_hut3: the house alone, without its side room, its shingles the colour of straw; smaller
  than the other huts, with more yard.
- as_hut4: the side room on both long sides of the house, a wide, low farmstead.

Same camera, size and grass as the fork's render of as_hut1.

```bash
B=../unknown-horizons/external/blender-2.79b-linux-glibc219-x86_64/blender
H=../unknown-horizons/external/uh-gfx/pioneer-static/pioneer-house-02.blend
$B -b $H --python art/pioneer-huts/render.py -- as_hut3 OUT3
$B -b $H --python art/pioneer-huts/render.py -- as_hut4 OUT4
uv run --no-project --with pillow python -I art/install_views.py OUT3 art/pioneer-huts/as_hut3
uv run --no-project --with pillow python -I art/install_views.py OUT4 art/pioneer-huts/as_hut4
```

`tools/convert_uh.py` (EXTRA_VARIANTS) adds them to the pioneers' huts, as likely as each of
the other three. Licence: CC BY-SA 3.0 for the images, GPL 2.0 or later for the script.
Credits: `CREDITS.txt`.
