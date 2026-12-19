# The minimap buttons' pictures, rendered again from their Unknown Horizons models

The hammer and saw (build), the sealed letter (captain's log), the compass (game menu), the
turning arrows (rotate), the hourglasses (game speed) and the magnifiers (zoom) are rendered
again, at twice the fork's size, from the Blender files they were made from: Andreas Lis's
(dauerflucher) `dauerflucher/gui` in https://github.com/unknown-horizons/gfx (`tools`,
`magnifier`, `diplomacy`). The pickaxe (tear) and the dove (diplomacy) were drawn flat in GIMP
for Unknown Horizons; they have no 3D model.

They are rendered in Blender 2.79, the last Blender with the Blender Internal renderer, so the
files' own materials and procedural textures (wood grain, brass, steel, paper) render as they
did for Unknown Horizons; only the compass card's image texture is lost (a plain card, its glass
left out), and the magnifiers get the dark lens the fork's pictures show. `render_originals.py`
renders each part large with every camera of its file. `place.py` fits each part onto its share
of the fork's picture (the red plus and minus signs onto the picture's red, the rest onto the
rest; camera, size, place and a mirror by the best overlap of the outlines), writes it at twice
the fork's size, and makes the hover (`_h`: lighter, a glow that follows the outline) and grey
(`_bw`) versions.

## Render

With a copy of the gfx repository's `dauerflucher/gui` (or its tools, magnifier and diplomacy
files) in GUI:

    blender-2.79 -b --factory-startup --python art/hud-originals/render_originals.py -- --gfx GUI --out /tmp/renders
    python3 art/hud-originals/place.py --renders /tmp/renders --uh ../unknown-horizons --out art/hud-originals

The converter (`tools/convert_uh.py`, `HD_GUI`) takes these over `art/hud-hd`'s pictures of
the same name.
