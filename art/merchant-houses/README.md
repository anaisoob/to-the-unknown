# More Merchants' houses

The Merchants are the highest tier, so a grown town is mostly their houses, and there were only
two looks of them (`as_estate0`, `as_estate0_faithful`, and a tall white one, since replaced). `houses.py` models
more, after merchants' homes of the time Europeans settled overseas (about 1600 to 1730), each
on the 2x2 field of a residence:

| House | After | Walls, roof |
|---|---|---|
| `fachwerk` | a Hanseatic town, about 1600: stone ground floor, two jettied timber-framed floors, loft door | lime plaster between oak, plain clay tiles |
| `dutch_step` | Amsterdam / New Amsterdam, about 1630: step gable to the street, hoist beam | dark brick, sandstone, slate |
| `dutch_neck` | the same about 1690: neck gable with scrolls and a pediment, sash windows | dark brick, sandstone, slate |
| `georgian` | Williamsburg / Boston, about 1720: five bays, sash windows, hipped roof with dormers, picket fence | red brick, white woodwork, shingles |
| `quebec` | Quebec, about 1700: fire walls above the roof with the chimneys, dormers, bell-cast eaves | limewash, wood shingles |
| `canarian` | La Orotava (Canary Islands), 1632 to 1670, and like it Havana and San Juan, whose wooden balconies came from there: corner stones, brown shutters, a long covered balcony of pine | limewash, clay tiles |
| `iberian`, `iberian_blue` | Havana / Cartagena, about 1700: covered wooden balcony, barred windows, walled patio | coloured stucco, curved tiles |

In the game each house has two or three colours (`VARIANTS` in `houses.py`), which share the
weight of 10 every other Merchants' house has (MERCHANT_COLOURS in `tools/convert_uh.py`):

| House | Image sets |
|---|---|
| canarian | `as_estate1` white, `as_estate7` ochre (`canarian_ochre`) |
| fachwerk | `as_estate2`, `as_estate8` ochre, `as_estate9` slate roof |
| dutch_step | `as_estate3`, `as_estate10` red with tiles, `as_estate11` limewashed |
| dutch_neck | `as_estate4`, `as_estate12` ochre, `as_estate13` pale blue |
| georgian | `as_estate5` red brick (`georgian_red`), `as_estate14` painted boards (`georgian_cream`) |
| quebec | `as_estate6` blue shutters, `as_estate15` red shutters and roof |

The Spanish house (`iberian`) stays a draft. `as_estate1` was the fork's tall white house with
iron balconies (`art/merchant-estates/render.py`), too modern for about 1700.

```bash
python3 art/merchant-houses/textures.py      # the Poly Haven textures (CC0), not in git
B=../unknown-horizons/external/blender-4.5.16-linux-x64/blender
$B -b --factory-startup --disable-autoexec --python art/merchant-houses/houses.py -- georgian OUT
uv run --no-project --with pillow python -I art/install_views.py OUT art/merchant-houses/as_estate5
```

Textures (all CC0, Poly Haven): red_brick_03, medieval_red_brick, plastered_stone_wall,
roof_slates_02, medieval_wood by Rob Tuytel; plastered_wall_02 by Charlotte Baglioni;
clay_roof_tiles_02 by Amal Kumar; old_sandstone_02, weathered_plank_siding by Dimitrios Savva.
