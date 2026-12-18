# Blender resource icons

The standalone set contains all 65 numbered SD resource images and the fallback
crate. It uses transparent 64 × 64 PNG canvases, except the plague symbol 098,
which is 52 × 64 to preserve its 26 × 32 logical size. Each icon uses the
merchant buildings' orthographic angle, lighting and AgX Medium High Contrast.
No generative image tools were used. The six initial review renders were preserved.

The eight revision candidates render into `review/` with `-- --review`.
Their model credits and mesh edits are in [CREDITS.txt](CREDITS.txt). Each
candidate uses the same upper-left light and a thin rendered outline.
The existing catalog stays in this directory while the candidates are reviewed.

From the project root, render the full set with the Blender 4.5 binary in the
sibling checkout. Append `-- --icon 006 --icon 015` to render a subset, or
`-- --out /path/to/output` to change the destination.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 --python art/resource-icons/render.py
```

## Source models

The public source pages were checked for NoAI markings on 2026-12-12. None of
the listed model pages showed a NoAI marking. The source files are in `models/`.
The trout is the CC BY original behind the project's fish deposit. The stag
and its separate antlers are the project's existing CC0 stag. The cane,
tobacco, cacao and hops use the documented mesh adaptations below.

| Local model | Source | Author | Licence | Icons |
| --- | --- | --- | --- | --- |
| `acorn.glb` | [Acorn](https://poly.pizza/m/cQ-FnrdHHVw) | Poly by Google | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 012, 039 |
| `bamboo.glb` | [Bamboo](https://poly.pizza/m/xBPj13w3JQ) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 017 |
| `bean.glb` | [Coffee bean](https://poly.pizza/m/7ONZQTx9Tuz) | Poly by Google | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 053, 054 |
| `bonfire.glb` | [Bonfire](https://poly.pizza/m/Azj9hJwwwG) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 099 |
| `chili.glb` | [Chili Pepper](https://poly.pizza/m/2x3UVYE7D-R) | jeremy | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 045, 046 |
| `coal.glb` | [Coal](https://poly.pizza/m/cOPSP0iKuju) | Mark Steelman | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 023 |
| `coconut.glb` | [Coconut Half](https://poly.pizza/m/ufT2tXnLFc) | Kenney | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 053, 054 |
| `cone.glb` | [Pine cone](https://poly.pizza/m/06dagPn-QYn) | Poly by Google | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 089, 090 |
| `cornseed.glb` | [Corn Seed](https://poly.pizza/m/2wLZeYBSfsH) | apelab | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 043 |
| `cow.glb` | [Cow](https://poly.pizza/m/26zM1outCr) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 033, 035 |
| `egg.glb` | [Egg](https://poly.pizza/m/ngjyRi84lk) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 150 |
| `grapes.glb` | [Grapes](https://poly.pizza/m/csU4Smr2_aV) | jeremy | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 057, 058 |
| `grass.glb` | [Grass](https://poly.pizza/m/UGTOzcO3P2) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 009, 020 |
| `leaf.glb` | [Leaf](https://poly.pizza/m/ekFiuxhSR2i) | jeremy | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 030, 031, 037, 038, 057, 089 |
| `log.glb` | [Wood Log](https://poly.pizza/m/L4E32Wee6C) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 008 |
| `pig.glb` | [Pig](https://poly.pizza/m/TNvG3QUFlp) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 034, 036 |
| `plant.glb` | [Small Plant](https://poly.pizza/m/MZdeiQApSb) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 045 |
| `potato.glb` | [Potato](https://poly.pizza/m/acwBoZQNdm) | Kay Lousberg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 015 |
| `quaternius-stag.glb` | [Stag](https://poly.pizza/m/tQdzbZ1Cmw) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 013 |
| `rainbowtrout.blend` | [Rainbow Trout](https://opengameart.org/content/rainbow-trout) | WeaponGuy | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 028 |
| `raspberry.glb` | [Raspberry](https://poly.pizza/m/fnuWrFddqLb) | jeremy | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | 012 |
| `rock.glb` | [Rock](https://poly.pizza/m/RtLRqYjfMs) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 024, 025, 051 |
| `skull.glb` | [Skull](https://poly.pizza/m/7clFQGz5jH) | Kay Lousberg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 098 |
| `steak.glb` | [Raw steak](https://poly.pizza/m/cPqpljOHjk) | Kay Lousberg | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 005 |
| `wheat.glb` | [Wheat](https://poly.pizza/m/lPspzfC8Pu) | Quaternius | [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) | 042 |

## Motifs

| ID | Icon | Construction or adaptation |
| --- | --- | --- |
| 001 | Gold | Stacked and stamped gold coins |
| 002 | Raw wool | Tied bale with rounded fleece tufts and hemp binding |
| 003 | Textile | Two linen rolls and a folded cloth edge |
| 004 | Boards | Three beveled boards with procedural oak grain |
| 005 | Meat | Raw steak mesh angled to show the cut surface |
| 006 | Tools | Beveled claw hammer and handsaw cut from extruded profiles |
| 007 | Bricks | Tiered pile of beveled terracotta bricks |
| 008 | Timber | Large and small copies of the Wood Log mesh |
| 009 | Grass | Three copies of the Grass mesh's large tuft on an earth base |
| 010 | Wool | Loose fleece made from a mottled core and small tufts |
| 011 | Faith | Oak cross and turned foot |
| 012 | Forage | Raspberry and Acorn meshes arranged as foraged foods |
| 013 | Deer | Stag mesh with its separately modeled antlers |
| 014 | Happiness | Glazed comedy mask from an extruded outline |
| 015 | Potatoes | Potato mesh with mottled skin and shallow eyes |
| 016 | Education | Bound book with a rounded leather spine |
| 017 | Sugarcane | Stalks cut from the Bamboo mesh and arranged as a sugarcane motif |
| 018 | Sugar | Amber sugar grains arranged around a low pile |
| 019 | Community | Timber stall with a striped canvas awning |
| 020 | Clay deposit | Clay on a low turf patch with tufts from the Grass mesh |
| 021 | Clay | Two-wheeled cart with a modeled clay load |
| 022 | Liquor | Turned green bottle and cobalt stemware |
| 023 | Charcoal | Gathered burlap sack with rematerialed Coal meshes |
| 024 | Iron deposit | Rock mesh with a forged pickaxe |
| 025 | Iron ore | Recolored Rock mesh with two crossed hammers |
| 026 | Iron ingots | Beveled bars of cast iron |
| 027 | Social life | Turned pewter tankard and cobalt stemware |
| 028 | Fish | Two posed Rainbow Trout meshes with the original packed texture |
| 029 | Salt | Oak barrel heaped with salt crystals |
| 030 | Tobacco plant | Green copies of Leaf proposed as fresh tobacco |
| 031 | Tobacco leaves | Recolored narrow copies of Leaf proposed as dried tobacco |
| 032 | Cigar | Rolled cigar with ash and a small smoke curl |
| 033 | Cattle | Cow mesh cropped to the head and neck |
| 034 | Pig head | Pig mesh cropped to the head |
| 035 | Cow | Full Cow mesh |
| 036 | Pig | Full Pig mesh |
| 037 | Herbs | Leaf meshes on three herb stems |
| 038 | Medical herbs | Leaf meshes and a small red-cross tin |
| 039 | Acorns | Cluster of Acorn meshes |
| 040 | Cannon | Turned cannon barrel on an oak carriage |
| 041 | Sword | Beveled blade with bronze crossguard and leather handle |
| 042 | Wheat | Four bundled Wheat meshes |
| 043 | Corn | Maize kernels from the Corn Seed mesh with its sprout removed |
| 044 | Flour | Gathered flour sack and a flour spill |
| 045 | Spice plant | Chili Pepper and Small Plant meshes arranged as a spice plant |
| 046 | Peppers | Three Chili Pepper meshes |
| 047 | Spices | Green and red granular spice piles |
| 051 | Stone deposit | Three copies of the Rock mesh |
| 052 | Stone blocks | Three cut stone blocks |
| 053 | Cocoa beans | Reshaped Coconut Half and Coffee bean meshes for the open cacao pod and beans |
| 054 | Ground cocoa | Reshaped Coconut Half and Coffee bean meshes with a pile of ground cocoa |
| 055 | Confectionery | Iced layer cake with berry glaze |
| 056 | Candles | Two wax candles with a brass saucer |
| 057 | Vine | Grapes and Leaf meshes on a modeled vine branch |
| 058 | Grapes | Grapes mesh with its foliage |
| 059 | Beehives | Two straw skeps with dark entrances |
| 060 | Honeycomb | Three hexagonal cells filled with honey |
| 070 | Coffee plants | No icon: the good is unused (the SD file was a copy of 022). A coffee shrub draft is in `review/070@2x.png` (`coffee_plant`) for when coffee comes in |
| 089 | Hop vine | Recolored Pine cone and Leaf meshes on a vine for the hop plant |
| 090 | Hops | Recolored and rescaled Pine cone mesh to suggest hop bracts |
| 091 | Beer | Turned pewter tankard with a foam crown |
| 096 | Hygiene | Wooden crate, matching the motif shared with the placeholder in SD |
| 098 | Plague | Skull mesh on a soft green halo |
| 099 | Fire | Bonfire base mesh with a modeled flame effect |
| 150 | Eggs | Egg meshes with matte ivory and tan shells in a straw ring |
| placeholder | Placeholder | Crate made from wood slats and braces |
