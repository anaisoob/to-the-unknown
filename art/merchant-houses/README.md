# More Merchants' houses

The Merchants are the highest tier, so a grown town is mostly their houses, and there were only
two looks of them (`as_estate0`, `as_estate1`, and `as_estate0_faithful`). `houses.py` models
more, after merchants' homes of the time Europeans settled overseas (about 1600 to 1730), each
on the 2x2 field of a residence:

| House | After | Walls, roof |
|---|---|---|
| `fachwerk` | a Hanseatic town, about 1600: stone ground floor, two jettied timber-framed floors, loft door | lime plaster between oak, plain clay tiles |
| `dutch_step` | Amsterdam / New Amsterdam, about 1630: step gable to the street, hoist beam | dark brick, sandstone, slate |
| `dutch_neck` | the same about 1690: neck gable with scrolls and a pediment, sash windows | dark brick, sandstone, slate |
| `georgian` | Williamsburg / Boston, about 1720: five bays, sash windows, hipped roof with dormers, picket fence | red brick, white woodwork, shingles |
| `quebec` | Quebec, about 1700: fire walls above the roof with the chimneys, dormers, bell-cast eaves | limewash, wood shingles |
| `iberian`, `iberian_blue` | Havana / Cartagena, about 1700: covered wooden balcony, barred windows, walled patio | coloured stucco, curved tiles |

In the game (chosen 2026-12-10), weight 10 each as the other Merchants' houses
(EXTRA_VARIANTS in `tools/convert_uh.py`): `as_estate2` fachwerk, `as_estate3` dutch_step,
`as_estate4` dutch_neck, `as_estate5` georgian, `as_estate6` quebec. The Spanish house stays
a draft.

```bash
python3 art/merchant-houses/textures.py      # the Poly Haven textures (CC0), not in git
B=../unknown-horizons/external/blender-4.5.16-linux-x64/blender
$B -b --factory-startup --disable-autoexec --python art/merchant-houses/houses.py -- georgian OUT
uv run --no-project --with pillow python -I art/install_views.py OUT art/merchant-houses/as_estate2
```

Textures (all CC0, Poly Haven): red_brick_03, medieval_red_brick, plastered_stone_wall,
roof_slates_02, medieval_wood by Rob Tuytel; plastered_wall_02 by Charlotte Baglioni;
clay_roof_tiles_02 by Amal Kumar; old_sandstone_02, weathered_plank_siding by Dimitrios Savva.
