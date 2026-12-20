# The cattle run

The farm's cattle run (as_cattlerun0, 3x3 tiles): 384x384 HD frames
`as_cattlerun0/<action>/<angle>/NNN@2x.png` (work: 150 frames a view, idle and idle_full: one),
read by `tools/convert_uh.py` (RERENDERED) with the fork's frame names and times.

Rendered by `render_cattlerun.py` (Blender 2.79) from Jana Weigel's (Janexx) original scene,
as the fork's native HD render, with three changes: the cows are 1.3 times larger
(`--cow-scale`), the standing cows' legs 1.5 times longer (`--leg-length`: the rest mesh
below the belly stretched, the hooves kept on the ground) and the meadow's hair grass 0.25 of
its height (`--grass-height`). Before, a cow was hardly larger than a hen of the chicken run
and the grass hid its short legs, so that it seemed to stand sunk in the ground.

```sh
UH=../unknown-horizons blender-2.79 -b --factory-startup --python art/cattle-run/render_cattlerun.py -- [--angles 45] [--frames 0]
```

The scene and its resources live in the fork's `external/uh-gfx/pioneer-static` (not in git).
