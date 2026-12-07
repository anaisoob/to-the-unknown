# Merchants' house 0, rebuilt after the original

`as_estate0_faithful`: one more look for the Merchants' houses, beside the fork's `as_estate0`
(which stays). It rebuilds Jana Weigel's (Janexx) original as_estate0 as closely as we could:
her Blender scene is lost, so the four 192x192 renders of Unknown Horizons commit `a6aa9e1aa`
are the reference. The sizes (body, roof, entrance wing, chimneys) were fitted to the outline of
those renders in all four views; the rest (stucco, cornices, shutters, arched windows, flower
boxes, cobbles) follows the pictures by eye.

```bash
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
	--python art/merchant-estate0/render.py -- OUT
```

The four views (45.png ... 315.png) go to `as_estate0_faithful/idle/<rotation>/0@2x.png`
without PNG text chunks. `tools/convert_uh.py` (EXTRA_VARIANTS) adds the set to the Merchants'
tier, as likely as the other two; it shows once that tier is ported.

Model and images: made for To The Unknown after the Unknown Horizons artwork by Jana Weigel
(Janexx), CC BY-SA 3.0; the script is GPL 2.0 or later. It uses the helpers of
`art/citizen-townhouses/townhouses.py`.
