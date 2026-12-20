# The sailors' tents with a campfire

Three of the six sailors' tents have a fire pit, and its fire burns in every view:
as_tent1 (Kaschte's uh_sailor_tent_02) and as_tent4, as_tent5 (riidom's uh_sailor_tent_02_A
and _02_B). 384x320 HD frames `<set>/idle/<angle>/NNNN@2x.png`, 25 a view, a one-second loop
(`tm_1000`), read by `tools/convert_uh.py` (REDRAWN_ANIMATED). The other three tents have no
fire pit and stay the fork's stills.

Rendered by `render_tents.py` in Blender 2.79 from the original scenes in the fork's
`external/uh-gfx/residential` (not in git), with their own materials and particle fire:

    B=../unknown-horizons/external/blender-2.79b-linux-glibc219-x86_64/blender
    R=../unknown-horizons/external/uh-gfx/residential
    $B -b $R/uh_sailor_tent_02-BLENDER-v257.blend --python art/sailor-tents/render_tents.py -- --set as_tent1 --out art/sailor-tents
    $B -b $R/riidom/extracted/uh_sailor_tent_02_A.blend --python art/sailor-tents/render_tents.py -- --set as_tent4 --out art/sailor-tents
    $B -b $R/riidom/extracted/uh_sailor_tent_02_B.blend --python art/sailor-tents/render_tents.py -- --set as_tent5 --out art/sailor-tents

What changed from the fork's render (development/render_hd_residential.py there): the camera
and lamps go round the scene instead of the models, because the fire's particles are baked in
world space and stayed in the first view's place (on a tent, on a crate). The bake is freed
so riidom's tents, which came with the bake of Kaschte's scene, burn in their own pit; and
as_tent4 and as_tent5 are now animated (the fork rendered them as stills before the fire
rose). As there, the broken grass hair is removed and the canvas is the same.
