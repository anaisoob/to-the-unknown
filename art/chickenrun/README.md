# The chicken run

The port's own field of the farm (as_chickenrun0, 3x3 tiles): 384x384 HD frames
`a_<angle>_<frame>.png`, 96 frames a view at 12 a second, read by `tools/convert_uh.py`.

Rendered by `render_chickens.py` (Blender 4.5, variant a) from "Chicken - rigged" by Maf'j
Alvarez (https://sketchfab.com/blujay) and "Chicken Coop (Free)" by wolfgar74
(https://sketchfab.com/wolfgar74), both CC BY 4.0, with Poly Haven's CC0 textures. The models
live in the fork's `external/uh-gfx/chicken` (not in git). Authors, changes and licences: the
chicken run entry of the fork's `doc/LICENSE` (shipped as `LICENSE.txt`).

The hens are 0.22 tiles tall (`HEN_HEIGHT`; 0.30 before, when they came half way up the fence
and were nearly as large as the cows of the cattle run).
