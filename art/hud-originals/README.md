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

## The pickaxe and the dove

The tear pickaxe and the diplomacy dove were never 3D models in Unknown Horizons, only GIMP
pixel art (`eoc/gui/icons/minimap/*.xcf`, 26 and 32 px).

- `models.py` (Blender 2.79) models the pickaxe after its picture from simple shapes, with
  tools.blend's wood and steel in the picture's colours; `place.py` fits it onto the old outline.
- `dove.py` (Blender 4.5) makes the dove anew as a dove sent with an olive sprig: the body and head
  of a CC0 white dove (`models/white-dove.glb`), the raised wings of a flying bird
  (`models/flying-bird.glb`), the sprig modelled there. The complete wing meshes are tapered to
  a dove's proportions and attached by their inner roots at the shoulders, forming a raised V.
  `place.py` fits the model into the old picture's bounds and derives the hover state.

    blender-2.79 -b --factory-startup --python art/hud-originals/models.py -- --gfx GUI --out /tmp/renders
    blender-4.5 -b --factory-startup --python art/hud-originals/dove.py -- art/hud-originals/models/white-dove.glb art/hud-originals/models/flying-bird.glb /tmp/renders/dove
    python3 art/hud-originals/place.py --renders /tmp/renders --uh ../unknown-horizons --out art/hud-originals --icon tear --icon diplomacy

The logbook's paper and the white dove are too light for the minimap's light ring: `place.py`
(`OUTLINED`) makes them a little darker and of more contrast, with a dark brown outline as the old
pictures had.
