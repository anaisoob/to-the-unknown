# The main menu's ship's wheel in HD

The ship's wheel of Unknown Horizons' first main menu and its button icons, rendered again
from dauerflucher's Blender scenes (https://github.com/unknown-horizons/gfx, `dauerflucher/gui`)
with their own cameras, lamps and materials, four times the game's size: the icons 192 px
(48 before), the wheel 1200 px (600). `icons/<name>_bw.png` are their grey copies, for the
buttons not under the mouse (the luminance, as the game's grey icons).

| Picture | Scene, layers |
|---|---|
| wheel.png | `gui-BLENDER_v249.blend`, layer 2 (layer 3 holds a porthole, unused) |
| compass (Singleplayer) | `compass-BLENDER_v245.blend` |
| multiplayer (pistols) | `multiplayer-BLENDER_v247.blend` |
| gears (Settings) | `logbook-BLENDER_v245.blend`, layer 3 |
| log (Credits) | `logbook-BLENDER_v245.blend`, layer 2, the cover red as the game's icon (grey in the scene) |
| help | `help-BLENDER_v247.blend`, its font Gentium Alt Italic 1.02 (SIL OFL, `GentiumAlt-I.ttf` of Debian's fonts-sil-gentium 1.03) |
| door (Quit) | `door-BLENDER_v245.blend` |
| continue | `load-save-BLENDER_v247.blend`, layer 2 (the floppy) |
| load | the same with layer 3's arrow, green as the game's icon (red in the scene) |
| editor | `boards-BLENDER_v246.blend` with the hammer of `tools-BLENDER_v246.blend` put on the boards (the game's icon, a pipette over grass, has no original) |
| mainmenu_button_bg.png | drawn anew by `button_ring.py` (no original found): the brass ring with the pale glass, 412x400 (103x100 before) |

Two textures the scenes read are not in the gfx repository. The compass's dial
`compass_texture.png`: `compass_texture.py` draws it anew (a black wind rose on a light grey
face, after the game's 48 px icon). The wheel's `fine_wood.png`: `fine_wood.py` makes it from
Jana Weigel's (Janexx) `janexx/buildings/cannonfoundry/textures/wood1.png`, its grain softened
and tinted to the weathered grey-brown of the game's 600 px wheel. 

```bash
cd ../unknown-horizons/external/uh-gfx   # mainmenu-originals: the scenes, GentiumAlt-I.ttf, wood1.png
B=../blender-2.79b-linux-glibc219-x86_64/blender
T=../../../to-the-unknown/art/mainmenu-wheel
uv run --no-project --with pillow python -I $T/compass_texture.py mainmenu-originals
uv run --no-project --with pillow --with numpy python -I $T/fine_wood.py mainmenu-originals/wood1.png mainmenu-originals
$B -b --python $T/render.py -- $PWD/mainmenu-originals OUT
uv run --no-project --with pillow python -I $T/finish.py OUT
uv run --no-project --with pillow --with numpy python -I $T/button_ring.py $T/mainmenu_button_bg.png
```
