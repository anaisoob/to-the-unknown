# Goods icons

64 × 64 transparent PNGs in `selected/`, used by the game as `@2x` goods icons. The 32 px
references are Unknown Horizons' `content/gui/icons/resources/32/`. How each icon is made
(camera, pose, materials) is in its script; authors, source files and licences are in
[CREDITS.txt](CREDITS.txt).

| Kind | IDs | Script |
| --- | --- | --- |
| Original: re-rendered from the icon's own Unknown Horizons scene | 001, 002, 003, 004, 006, 007, 008, 009, 010, 011, 012, 014, 019, 020, 022, 023, 024, 025, 026, 029, 030, 031, 039, 042, 045, 046, 047, 051, 053, 054, 057, 058, 089, 090; 099 (a frame of the original on-fire animation, kept as it is) | `render_originals.py` |
| Composed from other models of the game, the original scene being lost | 016 (the logbook, as the build menu's school), 021 (clay pit), 027 (eoc's mug and the distillery's goblets, as the old icon), 034, 036 (the pigsty's pig), 040 (Hoehrer's cannon from the oldest sources), 052 (the stone mason's cut blocks), 091 (a stein turned from eoc's mug drawing, modelled with AI assistance, in Jana Weigel's brewery scene), 059 (two straw skeps of a hidden layer of the apiary) | `compose_from_game.py`, `beer_stein.py`, `render_originals.py`, `render_extra.py` |
| New, made after the old icon with AI assistance | 013, 015, 017, 018, 028, 032, 033, 035, 037, 038, 043, 044, 055, 056, 060, 096, 098, 150 | `render.py`, `render_extra.py` |
| New, a different picture than the old icon, made with AI assistance | 005 (food: a clay bowl of stew with a spoon; the old raw steak was taken for meat, 151) | `food_bowl.py` |

The new goods meat (151) and bread (152) currently use 32 px icons from `tools/extras/`.
Their render script is documented in `art/food-icons/README.md`. The 64 px variants are
still to be added to this selection.

Some new icons use free models by others: deer (013, Quaternius's Stag), fish (028,
WeaponGuy's Rainbow Trout), cattle (033, 035, Quaternius's Cow), plague (098, Jake K-H's skull,
the same model as the port's plague status icon); see CREDITS.txt.
028 is an earlier render kept from `art/resource-icons/`.

## Render

The originals and the composed icons need Blender 2.79 (it still reads the old materials) and
the Unknown Horizons checkout with `external/uh-gfx` (set `UH` when not `../unknown-horizons`):

```sh
python3 art/resource-icon-reconstructions/render_originals.py [--icon 001]
python3 art/resource-icon-reconstructions/compose_from_game.py [--icon 021]
blender -b --factory-startup --python art/resource-icon-reconstructions/render_extra.py -- --out DIR [--icon 008a]
python3 art/resource-icon-reconstructions/compare_originals.py --out /tmp/goods-comparison
```

The first two match the old icon's framing. `compare.py` and `compare_originals.py` show the old
icon, the selected one and other renders side by side at 32 and 64 px.

The original artwork is by the Unknown Horizons project; the renders and new icons are under
[CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/).
