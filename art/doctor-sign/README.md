# The doctor's sign

`as_doctor0` is Dauerflucher's original doctor's house (Unknown Horizons gfx archive,
`dauerflucher/buildings/uh_doctor.blend`) with another sign. The model has a banner with a red
cross on both gables: an emblem of 1863, more than a century after the game's time, and protected
by the Geneva Conventions. In its place the same white cloth, made wider, shows a mortar and pestle,
the sign of apothecaries from the 1600s on (the Science Museum Group keeps one from Amsterdam, 1650
to 1800).

Large and plain on purpose: the house is small on the map. Everything else, the materials, light and
camera are the original's.

```sh
B=../unknown-horizons/external/blender-2.79b-linux-glibc219-x86_64/blender
$B -b ../unknown-horizons/external/uh-gfx/pioneer-static/doctor.blend --disable-autoexec --python art/doctor-sign/render.py -- OUT
uv run --no-project --with pillow python -I art/install_views.py OUT art/doctor-sign/as_doctor0
```

`tools/convert_uh.py` (REDRAWN) takes these pictures instead of the fork's. The medicine's icon
(goods 038, build menu 040) shows a brass mortar for the same reason
(`art/resource-icon-reconstructions/render_extra.py`, `038d`).
