# Build-menu icons from the original sources

Transparent 92 × 92 RGBA icons in `icons/buildmenu/`, derived from the Unknown
Horizons artwork. The 46 × 46 images in the fork's
`content/gui/icons/buildmenu/` are the visual references. The first set uses the original icon scenes and the second set isolates
original building and resource models, matching the reference composition,
view and material colours as closely as the surviving geometry allows. The render output has at least four fully transparent pixels at each
edge. Where the source covers an edge, its whole native 92px render is reduced
slightly and centred in a 92px canvas.

Blender 2.79 still understands the old Blender Internal material and texture
slots, including the 2.49 file's original wood, steel, rope and linen. Later
Cycles scenes also render in 2.79. This preserves the source appearance without a
modern renderer having to guess the lost materials. Historical external texture
paths are resolved to the recovered original files. The original source files
are kept read-only.

## Render

The project uses the existing Blender installations from the sibling Unknown
Horizons checkout. The source archive is in
`unknown-horizons/external/uh-gfx/buildmenu-originals/`, retaining the directory
structure of [unknown-horizons/gfx](https://github.com/unknown-horizons/gfx).
The local original building, road, resource, spruce and chicken models are in
the same external art collection. The second set reuses the already preserved
HD building source archives, listed in `MODEL_SOURCES` in `render.py`. `food_pack_0.blend` is from Clint Bellanger's
[Food Pack](https://opengameart.org/content/food-pack).

From the project directory:

```sh
python3 art/buildmenu-icons/render.py
python3 art/buildmenu-icons/render.py --icon 002 --icon 004
python3 art/buildmenu-icons/compare.py --reference ../unknown-horizons/content/gui/icons/buildmenu --out /tmp/buildmenu-comparison
```

Set `UH` to the absolute Unknown Horizons checkout when running from a
separate worktree. The renderer also accepts `--sources`, `--blender`,
`--reference` and `--out`. ImageMagick composites the original XCF layers and
adjusts the output framing. `render_scene.py` runs inside Blender 2.79.
`render_model.py` runs inside Blender 2.79 and isolates original building and
resource meshes, poses them, restores materials and frames them for the menu.
`render_chicken.py` runs inside Blender 4.5 using the port's original hen model.

## Source catalog

The source paths and original layer selections are recorded in the
`SOURCES` table in `render.py`. The catalog currently contains 52 icons,
including three identical storage placeholders and the port's own chicken run.

| IDs | Original source or source-model adaptation |
| --- | --- |
| 002, 003, 004, 007, 008, 011, 012, 013 | Andreas Lis's `buildmenu_icons-BLENDER_v249.blend`, layers 2, 7, 1, 6, 3, 8, 4, 5 respectively (zero-based) |
| 005 | Original simple cross in `religion_need-BLENDER_v247.blend`, without its separate plinth, proportioned and coloured like the build-menu reference |
| 017 | Fabian Riedel's `oa_tree_spruce_1.blend`, mature growth layer, original ground card with green meadow material |
| 026, 028, 029, 031 | Matthias Dittrich's distillery, mine, smeltery and charcoal source scenes |
| 030 | Andreas Lis's `tools-BLENDER_v246.blend` |
| 032 | eoc's 400 × 400 `mug.xcf` layers, tinted to match the shipped pewter mug and pale ale |
| 035, 036, 041 | orakeldel's salt pond, tobacco leaves and butchery source scenes |
| 039 | Jana Weigel's pigsty icon scene, mirrored and feathered using the original icon's alpha mask |
| 045 | eoc's original 42 × 46 layered `fire.xcf`, exported at 2x; detail is limited to the surviving raster source |
| 048 | Clint Bellanger's original SplitTopBread from Food Pack, isolated and framed with the source camera |
| 049, 050, 060, 065, 068 | Jana Weigel's spice field, condiments, cacao field, winery and brewery icon scenes |
| 051, 052, 064 | Same original storage image and render as 002 |
| 054, 055 | Jana Weigel's original quarry and stone mason icon scenes, with original stone and dirt textures restored |
| 061 | Jana Weigel's original grape bunch and leaves in the vine resource scene, framed as the grape motif |
| 071 | Jana Weigel's wooden wall scene, saved build-menu layer |
| 150 | White hen posed from the original rigged model of the port's chicken run, following `tools/extras/chickenrun.png` |

The 005, 017, 048, 061 and 150 icons use the original source objects with
framing, composition or material adaptations to match the build-menu references.
The other Blender images use their dedicated source scene or layer. The 032
and 045 icons are re-exports of the original XCF artwork.

## Additional icons from original building and resource models

| ID | Source and adaptation |
| --- | --- |
| 001 | Pioneer warehouse: original dock, landing, barrels and crates isolated and arranged like the reference |
| 006 | Original ground signal fire, logs and stone surround |
| 015 | Original dirt road AC segment and A branch with their stencils, composited over original farm grass |
| 018 | Original posed sheep with wool material, mirrored over original grass |
| 021 | Original logbook binding and pages, thickened and tinted |
| 024 | Original brickyard kiln masonry and fuel; the surviving kiln has a round plan |
| 025 | Original clay-pit wheelbarrow and shovel, repositioned and tinted |
| 038 | Original cattle-run cow head, cropped and feathered over grass |
| 043 | Original gravel road AC segment and stencil, composited over original grass |
| 044 | Original wooden tower, close-up of eaves |
| 046 | Original grain resource ear, repeated three times and coloured gold |
| 047 | Original windmill, front view with red sails |
| 053 | Original barracks training dummy and targets, repositioned |
| 066 | Original weaponsmith anvil, support, sword and hammer, repositioned |
| 067 | Original cannon foundry mould and cannon, with the original mould interior coloured as molten metal |
| 069 | Original hop field poles, fruit and leaves, isolated and framed |
| 087 | Original public bath pool and stone coping, close-up with blue water and feathered edges |

## SD icons (no source)

The following nine original 46 × 46 icons are retained. The source archive was
searched for the depicted objects and related buildings. No matching original
3D geometry for the depicted motif was found, so no `@2x` file is provided.

| ID | Status | Source search result |
| --- | --- | --- |
| 009 | no source | The hunter animation has a deer mesh without the antlers depicted in the reference |
| 019 | no source | The original potato field has leaf planes; the potato tuber is absent |
| 020 | no source | The depicted hoe is absent from the original farm scenes; related tools depict different implements |
| 022 | no source | The field source has sugar beet plants; the reference depicts cane |
| 037 | no source | No cigar mesh found in the original tobacconist scene |
| 040 | no source | Herbary contains plants; no original matching medicine tin and red cross model found |
| 042 | no source | No staff with snake model found in the original doctor scene |
| 062 | no source | Original alveary contains hives; the depicted honeycomb cells are absent |
| 063 | no source | No matching cake model found in the original pastry shop scene |

The rendered derivatives are licensed under CC BY-SA 3.0. See
[CREDITS.txt](CREDITS.txt) for the contributors and included source licenses.
