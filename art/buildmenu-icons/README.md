# Build-menu icons

92 × 92 transparent PNGs in `icons/buildmenu/`, used by the game as `@2x` build-menu icons. The
46 × 46 references are the fork's `content/gui/icons/buildmenu/`. How each icon is made (layers,
camera, pose, materials) is in its script and the `SOURCES` table of `render.py`; authors, source
files and licences are in [CREDITS.txt](CREDITS.txt).

| Kind | IDs |
| --- | --- |
| Original: rendered from the icon's own Unknown Horizons scene | 002, 003, 004, 007, 008, 011, 012, 013, 026, 028, 029, 030, 031, 035, 036, 039, 041, 049, 050, 051, 052, 054, 055, 060, 064, 065, 068, 071 |
| Original: the icon's own GIMP drawing exported at 2x | 032, 045 |
| Original object, framed or recoloured to match the old icon | 005 (cross), 017 (spruce), 048 (bread), 061 (grapes) |
| Composed from other models of the game, the icon's own scene being lost | 001, 006, 015, 018, 021, 024, 025, 038, 043, 044, 046, 047, 053, 066, 067, 069, 150 |
| Original: rendered close from the building's own scene, the icon's own render being lost | 087 (a corner of the pool, `render_bath.py`) |
| The same picture as a goods icon, as in Unknown Horizons: that goods' new motif at 92 px | 019 (= goods 015), 022 (017), 037 (032), 040 (038), 062 (060), 063 (055) |
| New, the icon's source being lost and no model of the game holding it | 009 (the goods deer cut to a head), 020 (hoe), 042 (staff of Asclepius) |

051, 052 and 064 are the same storage picture as 002. 150 (chicken run) is the port's own
building; its hen is the port's chicken model.

## Render

Needs Blender 2.79 (it still reads the old materials and textures), Blender 4.5 for 150, and the
Unknown Horizons checkout with `external/uh-gfx` (set `UH` when not `../unknown-horizons`):

```sh
python3 art/buildmenu-icons/render.py [--icon 002]
python3 art/buildmenu-icons/compare.py --reference ../unknown-horizons/content/gui/icons/buildmenu --out /tmp/buildmenu-comparison
```

```sh
blender-4.5 -b --factory-startup --python art/buildmenu-icons/render_goods_motifs.py -- --out art/buildmenu-icons/icons/buildmenu
python3 art/buildmenu-icons/render_bath.py
```

`render_goods_motifs.py` (Blender 4.5) makes 009, 019, 020, 022, 037, 040, 042, 062 and 063 with
the goods icons' scripts in `art/resource-icon-reconstructions`; `render_bath.py` (Blender 2.79
and Pillow) makes 087. `render.py` runs `render_scene.py` (icon scenes), `render_model.py` (building and resource models),
`render_posed.py` (018, 038, 053, 066) and `render_chicken.py` (150). 025 is the goods icon
021's composition (`art/resource-icon-reconstructions/compose_from_game.py`).

The renders are under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/).
