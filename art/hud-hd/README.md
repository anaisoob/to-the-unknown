# HUD controls at 2x

The permanent HUD and related buttons redrawn at twice the dimensions of the corresponding
original GUI images, following the vector approach of `art/route-controls`. Output PNG file
names mirror `content/gui` with an `@2x.png` suffix. The render script checks the exact canvas
size against the original for every file.

The new artwork is drawn from vector paths, gradients, highlights and shadows. For background
plates and button frames, the original alpha channel provides the exact silhouette, cutouts,
translucent shadows and disabled-state opacity; the new colours and surface details are drawn
at double resolution. The small pictograms are vector redraws. The minimap uses a new engraved
bronze rim around the original diamond-shaped opening. The city strip's centre tile has a
continuous vertical gradient, allowing it to repeat without visible seams.

## Contents

| Part | PNGs | Contents |
| --- | ---: | --- |
| Top | 9 | Currency and resource plates, balance and cost plates, city-info strip and people icon |
| Dialogs | 32 | Light and dark OK, close, delete and reset in normal, hover, pressed and disabled states |
| Minimap | 29 | Map frame, two glass buttons, eleven pictograms and all existing hover and disabled variants |
| Extra | 19 | Page arrows, message buttons, build menu tile, and four inhabitant upgrade states |
| Total | 89 | All requested images |

Resource icons are taken from the existing game in the comparison images. They are unchanged.
The dark action button originals are read from the generated GUI of the ui-scale worktree.
Other originals come from the Unknown Horizons fork. The converter and game code are intentionally
left for integration by the maintainer.

## Render

Install Pillow and CairoSVG in a Python environment, then from the repository root:

```sh
python3 art/hud-hd/render_hud.py
```

The default renders all four parts. To regenerate only one use `--part top`, `--part dialogs`,
`--part minimap` or `--part extra`. The default original GUI paths are
`../unknown-horizons/content/gui` and `../to-the-unknown/gen/gui`. Override these with
`--source` and `--dark-source` if necessary.

## Comparison sheets

The comparison utility draws old and new artwork at the same logical dimensions, including the
composed top bar and minimap. At 1x, the new images are downsampled to the original dimensions.
At 2x, the old images are scaled by bilinear filtering and the new PNGs are drawn at native size.
The top and minimap compositions use the HUD's layout coordinates, with sample quantities and a
sample island map. These are comparison sheets generated directly from the artwork, so the game
need not have the new controls installed to inspect them.

```sh
python3 art/hud-hd/compare_hud.py --part top --out dist/gui-hd-hud/screenshots
python3 art/hud-hd/compare_hud.py --part dialogs --out dist/gui-hd-hud/screenshots
python3 art/hud-hd/compare_hud.py --part minimap --out dist/gui-hd-hud/screenshots
python3 art/hud-hd/compare_hud.py --part extra --out dist/gui-hd-hud/screenshots
```

## Licensing

The artwork is licensed under CC BY-SA 3.0 Unported. See `CREDITS.txt` for attribution and original
source paths. The original pixel colours are not used in the new drawings. The scripts use
Pillow and CairoSVG to generate images from self-contained vector artwork without additional texture downloads.
