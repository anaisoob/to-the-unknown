# Blender resource icon reconstructions

`render.py` generates 64 × 64 transparent PNGs for gold (001), raw wool (002),
textile (003), boards (004), meat (005), tools (006), bricks (007), timber (008),
grass (009), wool yarn (010), faith (011), forage (012), deer (013), happiness (014),
potatoes (015), education (016), sugarcane (017), sugar (018),
community (019), clay deposit (020), clay (021), liquor (022), charcoal (023),
iron deposit (024), iron ore (025), iron ingots (026), social life (027),
fish (028), salt (029), tobacco plant (030), dried tobacco leaves (031), acorns (039),
wheat (042), flour (044), stone blocks (052), cocoa beans (053), confectionery (055),
candles (056), grapes (058) and beehives (059).
Each icon has its own Blender geometry, orthographic camera and lighting.
The 32 px references are in `content/gui/icons/resources/32/` in Unknown Horizons.

`render_extra.py` uses the helpers of `render.py` for the icons the table credits to it,
most in two variants (a, b):
`blender -b --factory-startup --python render_extra.py -- --out DIR [--icon 008a ...]`.

`compare.py` uses ImageMagick to show a pair of SD references, previous HD
renders and reconstructions at game size and enlarged.

| Selected icon | Source |
| --- | --- |
| `selected/001@2x.png` | Original coins from Dauerflucher’s money sack scene (see CREDITS.txt) |
| `selected/002@2x.png` | Third reconstruction with irregular folds of compressed fleece |
| `selected/003@2x.png` | Original Dauerflucher cloth roll (see CREDITS.txt) |
| `selected/004@2x.png` | Original Dauerflucher boards (see CREDITS.txt) |
| `selected/005@2x.png` | Third reconstruction with a pink fat cap and tapered marbling |
| `selected/006@2x.png` | Original Dauerflucher tools (see CREDITS.txt) |
| `selected/007@2x.png` | Previous Blender HD render (`art/resource-icons/007@2x.png`) |
| `selected/008@2x.png` | Original Dauerflucher timber log and stump (see CREDITS.txt) |
| `selected/009@2x.png` | Original Janexx grass scene (see CREDITS.txt) |
| `selected/010@2x.png` | Original Dauerflucher yarn ball (see CREDITS.txt) |
| `selected/011@2x.png` | Weathered oak cross on a rounded stone footing |
| `selected/012@2x.png` | Original Janexx wild animal food (see CREDITS.txt) |
| `selected/013@2x.png` | Red deer with light antlers and staggered legs |
| `selected/014@2x.png` | Original Janexx happiness mask, light grey with its shading (see CREDITS.txt) |
| `selected/015@2x.png` | Golden potato reconstruction from `render.py` |
| `selected/016@2x.png` | Second reconstruction with the slightly open book |
| `selected/017@2x.png` | Three crossed ripe cane stalks with nodes and leaves (`render_extra.py`, 017a; replaces the earlier cane) |
| `selected/018@2x.png` | Revised pile of loose amber sugar crystals |
| `selected/019@2x.png` | Market stall with a blue and white awning, crates of produce and a barrel (`render_extra.py`, 019a) |
| `selected/020@2x.png` | Original Terwarf clay deposit (see CREDITS.txt) |
| `selected/021@2x.png` | Original Terwarf clay-pit cart with its clay load and the shovel leaning into it (see CREDITS.txt) |
| `selected/022@2x.png` | Original Manthus liquor bottle and glasses (see CREDITS.txt) |
| `selected/023@2x.png` | Original Manthus charcoal sack and pieces (see CREDITS.txt) |
| `selected/024@2x.png` | Original Manthus iron deposit rocks and pickaxe (see CREDITS.txt) |
| `selected/025@2x.png` | Original Manthus iron ore and crossed hammers (see CREDITS.txt) |
| `selected/026@2x.png` | Original Manthus iron ingots, medium grey iron as in the old icon (see CREDITS.txt) |
| `selected/027@2x.png` | Dark ale tankard and three cobalt goblets |
| `selected/028@2x.png` | Previous Blender HD render (`art/resource-icons/028@2x.png`) |
| `selected/029@2x.png` | Original orakeldel salt barrel and pile (see CREDITS.txt) |
| `selected/030@2x.png` | Revised green tobacco plant with overlapping leaves and an upright young leaf |
| `selected/031@2x.png` | Original orakeldel dried tobacco leaves (see CREDITS.txt) |
| `selected/032@2x.png` | Single cigar with a glowing tip and thin smoke (`render_extra.py`, 032a) |
| `selected/033@2x.png` | Head and neck of a black and white cow (`render_extra.py`, 033a; Quaternius's Cow) |
| `selected/034@2x.png` | Pig's head, cropped from the fork's own pig (`render_extra.py`, 034h) |
| `selected/035@2x.png` | Black and white cow (`render_extra.py`, 035a; Quaternius's Cow) |
| `selected/036@2x.png` | Pig, the fork's own pig in its grazing pose (`render_extra.py`, 036a) |
| `selected/037@2x.png` | Bundle of sage and rosemary tied with jute twine (`render_extra.py`, 037a) |
| `selected/038@2x.png` | Herb bundle and a tin box with a red cross (`render_extra.py`, 038a) |
| `selected/039@2x.png` | Original Janexx acorns (see CREDITS.txt) |
| `selected/040@2x.png` | Cannon on a wooden carriage with cannonballs (`render_extra.py`, 040b) |
| `selected/042@2x.png` | Original Janexx grain (see CREDITS.txt) |
| `selected/043@2x.png` | Heap of big grain kernels, as the fork's icon (`render_extra.py`, 043c) |
| `selected/044@2x.png` | Revised flour sack shown with the third ingot reconstruction |
| `selected/045@2x.png` | Original Janexx spice plants (see CREDITS.txt) |
| `selected/046@2x.png` | Original Janexx spices (see CREDITS.txt) |
| `selected/047@2x.png` | Original Janexx condiments (see CREDITS.txt) |
| `selected/051@2x.png` | Original Janexx stone deposit (see CREDITS.txt) |
| `selected/052@2x.png` | Three cut limestone blocks with chips (`render_extra.py`, 052a; replaces the earlier blocks) |
| `selected/053@2x.png` | Original Janexx cacao pod and beans (see CREDITS.txt) |
| `selected/054@2x.png` | Heap of cocoa powder and a halved pod with beans (`render_extra.py`, 054a) |
| `selected/055@2x.png` | Ivory and chocolate confectionery with violet icing |
| `selected/056@2x.png` | Candle reconstruction from `render.py` |
| `selected/057@2x.png` | Original Janexx vine (see CREDITS.txt) |
| `selected/058@2x.png` | Original Janexx grape bunch (see CREDITS.txt) |
| `selected/059@2x.png` | Second reconstruction with more bees around the skeps |
| `selected/060@2x.png` | Three domed golden comb cells, as the fork's icon (`render_extra.py`, 060a) |
| `selected/089@2x.png` | Original Janexx hop plants (see CREDITS.txt) |
| `selected/090@2x.png` | Original Janexx hop cone (see CREDITS.txt) |
| `selected/091@2x.png` | Glass tankard of amber beer with a foam head (`render_extra.py`, 091b) |
| `selected/096@2x.png` | Wooden wash tub with soapy water, soap and a brush (`render_extra.py`, 096a) |
| `selected/098@2x.png` | The game's plague skull in a soft green haze (`render_extra.py`, 098j) |
| `selected/099@2x.png` | Fire on crossed logs in a ring of hearth stones (`render_extra.py`, 099a) |
| `selected/150@2x.png` | Three eggs in a straw nest (`render_extra.py`, 150a) |

The original resource artwork is by the Unknown Horizons project. The new
geometry, materials and renders were made in Blender with AI assistance, after
those icons, for To The Unknown.
Both sets of images are under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/).

Deer (013) uses Quaternius's [Stag](https://poly.pizza/m/tQdzbZ1Cmw)
under [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). The
mesh in `art/resource-icons/models/quaternius-stag.glb` is reposed and given
new coat and antler materials for this render.

Fish (028) uses WeaponGuy's [Rainbow Trout](https://opengameart.org/content/rainbow-trout)
under [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The packed
model and texture are in `art/resource-icons/models/rainbowtrout.blend`.
The reconstruction adjusts the color and scale, bends one mesh and arranges
three fish to match the original icon.

Cattle (033, 035) use Quaternius's [Cow](https://poly.pizza/m/26zM1outCr) under
[CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/) (`art/resource-icons/models/cow.glb`),
given new black and white materials; the head is cropped from it.

Pigs (034, 036) use the pig of the fork's pigsty (`pigsty.blend` in the Unknown Horizons gfx
sources, under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/)); its pig model is
by an anonymous author on [Blend Swap](http://www.blendswap.com/blends/view/2122) under
[CC BY 3.0](https://creativecommons.org/licenses/by/3.0/). The posed mesh gets a new skin; the
head is cropped from it.

The plague skull (098) is "skull003" by Jake K-H on [Poly Pizza](https://poly.pizza/m/bjf0z6Qb9Tv)
under [CC BY](https://creativecommons.org/licenses/by/3.0/), the same model as the game's plague
status icon (`hd-status-icons/skull.glb` in the Unknown Horizons gfx sources); it gets a new bone
material with darkened hollows.

## Original Blender model renders

The `original-renders/` folder contains 29 transparent 64 × 64 renders from
the Unknown Horizons gfx archive. These 29 renders are selected and copied
into `selected/`, replacing their earlier reconstructions. The originals are
rendered in Blender 2.79 with their source scene lights and materials, matching
the old icons' framing.
The source catalog and selected layers are in `render_originals.py`; historical
texture paths are restored from the existing UH external source collection.
The goods 001, 024, 026 and 058 use isolated source objects, and 021 uses the
original clay-pit cart, shovel and clay surface because the dedicated clay
resource scene only depicts the deposit. The 005 meat and 099 fire are retained
in `selected/`, along with the remaining goods without an accepted source.

```sh
python3 art/resource-icon-reconstructions/render_originals.py
python3 art/resource-icon-reconstructions/render_originals.py --icon 001 --icon 058
python3 art/resource-icon-reconstructions/compare_originals.py --out /tmp/goods-originals-comparison
```

The last command (Pillow) compares the original SD, selected PNG and
source-model PNG at 32 and 64 pixels. Pass `--selected` with an earlier
selection directory to compare against the pre-selection reconstructions.
The white mask, silver shovel blade and lighter iron ingots use adjusted
materials for legibility. See CREDITS.txt for authors, source file paths,
alterations and licenses. The `selected/` folder contains the approved source
renders alongside reconstructions for goods without a chosen original model.
