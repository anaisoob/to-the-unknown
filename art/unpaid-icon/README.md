# The "unpaid" status icon

Shown over a building that stopped because its owner's gold did not cover the running costs
(`sim._unpaid_month`). The money sack of the Unknown Horizons interface (Andreas Lis,
`dauerflucher/gui/moneysack-BLENDER_v248.blend` in https://github.com/unknown-horizons/gfx)
with the coins in its opening (the heap of coins beside it is left out), rendered with the
scene's own materials and lamps. It turns once round in 6 s (72 frames, as the main square
icon); a red cross of two bevelled bars stays in front of it, at its lower right.

Made again from the project root (Blender 2.79b; Pillow):

```sh
blender-2.79 -b <uh-gfx>/dauerflucher/gui/moneysack-BLENDER_v248.blend \
  --python art/unpaid-icon/render.py -- /tmp/unpaid 72
python3 art/unpaid-icon/fit.py /tmp/unpaid ../unknown-horizons
```

`render.py` writes 512x512 frames; `fit.py` scales them all alike to the place of the main
square icon (a third larger) and writes `as_unpaid/idle/45/NNN@2x.png` (128x128) and the
timing marker `tm_6000`. `tools/convert_uh.py` packs them as the status `unpaid`.
