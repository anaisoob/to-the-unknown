# The pioneers' house with the well (as_hut2)

riidom's pioneer house, `uh_pioneer_house_01_A.blend` in the fork's
`external/uh-gfx/residential/riidom/extracted` (not in git), rendered again with its ground
where the other pioneer huts have theirs. The fork's render stood the house 15 px too high,
so in every view it stood on the back half of its tiles and its well outside them.
Everything else is as there: the original materials, the grass helper removed, 384x320.

```bash
B=../unknown-horizons/external/blender-2.79b-linux-glibc219-x86_64/blender
$B -b ../unknown-horizons/external/uh-gfx/residential/riidom/extracted/uh_pioneer_house_01_A.blend --python art/pioneer-hut2/render.py -- OUT
uv run --no-project --with pillow python -I art/install_views.py OUT art/pioneer-hut2/as_hut2
```

`tools/convert_uh.py` (REDRAWN) takes these images instead of the fork's. Licence: CC BY-SA
3.0 for the images, GPL 2.0 or later for the script. Credits: `CREDITS.txt`.
