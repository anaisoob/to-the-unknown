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
| `selected/001@2x.png` | Previous Blender HD render (`art/resource-icons/001@2x.png`) |
| `selected/002@2x.png` | Third reconstruction with irregular folds of compressed fleece |
| `selected/003@2x.png` | Revised linen with a more visible wooden core |
| `selected/004@2x.png` | Three overlapping sawn planks |
| `selected/005@2x.png` | Third reconstruction with a pink fat cap and tapered marbling |
| `selected/006@2x.png` | Previous Blender HD render (`art/resource-icons/006@2x.png`) |
| `selected/007@2x.png` | Previous Blender HD render (`art/resource-icons/007@2x.png`) |
| `selected/008@2x.png` | Stack of three sawn logs with growth rings (`render_extra.py`, 008a) |
| `selected/009@2x.png` | New reconstruction with dense folded blades on a shallow patch of earth |
| `selected/010@2x.png` | Cream yarn ball with crossed windings and a loose end |
| `selected/011@2x.png` | Weathered oak cross on a rounded stone footing |
| `selected/012@2x.png` | Revised forest forage with a broken hazelnut shell and conical raspberries |
| `selected/013@2x.png` | Red deer with light antlers and staggered legs |
| `selected/014@2x.png` | Porcelain comedy mask with a gilded rim and a red ribbon (`render_extra.py`, 014a; replaces the earlier mask) |
| `selected/015@2x.png` | Golden potato reconstruction from `render.py` |
| `selected/016@2x.png` | Second reconstruction with the slightly open book |
| `selected/017@2x.png` | Three crossed ripe cane stalks with nodes and leaves (`render_extra.py`, 017a; replaces the earlier cane) |
| `selected/018@2x.png` | Revised pile of loose amber sugar crystals |
| `selected/019@2x.png` | Market stall with a blue and white awning, crates of produce and a barrel (`render_extra.py`, 019a) |
| `selected/020@2x.png` | Clay pit in a meadow with dug lumps and a spade (`render_extra.py`, 020b) |
| `selected/021@2x.png` | Single-wheel barrow filled with clay and a leaning shovel |
| `selected/022@2x.png` | Green bottle and three cobalt glasses |
| `selected/023@2x.png` | Revised hessian sack with a rolled rim and a spill of split charcoal |
| `selected/024@2x.png` | Blue-grey iron outcrop with a rust-coloured seam and a revised forged pick |
| `selected/025@2x.png` | Red iron ore with an exposed metallic face and crossed hammers |
| `selected/026@2x.png` | Third reconstruction with the bars in a 3–2–1 stack |
| `selected/027@2x.png` | Dark ale tankard and three cobalt goblets |
| `selected/028@2x.png` | Previous Blender HD render (`art/resource-icons/028@2x.png`) |
| `selected/029@2x.png` | Revised salt barrel with a low spill and scattered crystals |
| `selected/030@2x.png` | Revised green tobacco plant with overlapping leaves and an upright young leaf |
| `selected/031@2x.png` | Narrow olive-brown bundle of dried tobacco leaves |
| `selected/032@2x.png` | Single cigar with a glowing tip and thin smoke (`render_extra.py`, 032a) |
| `selected/033@2x.png` | Head and neck of a black and white cow (`render_extra.py`, 033a; Quaternius's Cow) |
| `selected/034@2x.png` | Pig's head, cropped from the fork's own pig (`render_extra.py`, 034h) |
| `selected/035@2x.png` | Black and white cow (`render_extra.py`, 035a; Quaternius's Cow) |
| `selected/036@2x.png` | Pig, the fork's own pig in its grazing pose (`render_extra.py`, 036a) |
| `selected/037@2x.png` | Bundle of sage and rosemary tied with jute twine (`render_extra.py`, 037a) |
| `selected/038@2x.png` | Herb bundle and a tin box with a red cross (`render_extra.py`, 038a) |
| `selected/039@2x.png` | Two capped acorns on green oak leaves |
| `selected/040@2x.png` | Cannon on a wooden carriage with cannonballs (`render_extra.py`, 040b) |
| `selected/042@2x.png` | Five splayed wheat heads |
| `selected/043@2x.png` | Heap of big grain kernels, as the fork's icon (`render_extra.py`, 043c) |
| `selected/044@2x.png` | Revised flour sack shown with the third ingot reconstruction |
| `selected/045@2x.png` | Chili plant with hanging pods and white flowers in a terracotta pot (`render_extra.py`, 045b) |
| `selected/046@2x.png` | Two red chilis and a small heap of black peppercorns (`render_extra.py`, 046b) |
| `selected/047@2x.png` | Two olive wood bowls of dried green herbs and paprika (`render_extra.py`, 047b) |
| `selected/051@2x.png` | Limestone outcrop in a meadow (`render_extra.py`, 051a) |
| `selected/052@2x.png` | Three cut limestone blocks with chips (`render_extra.py`, 052a; replaces the earlier blocks) |
| `selected/053@2x.png` | Open cacao pod with loose beans |
| `selected/054@2x.png` | Heap of cocoa powder and a halved pod with beans (`render_extra.py`, 054a) |
| `selected/055@2x.png` | Ivory and chocolate confectionery with violet icing |
| `selected/056@2x.png` | Candle reconstruction from `render.py` |
| `selected/057@2x.png` | Vine trunk with a grape bunch and three leaves (`render_extra.py`, 057b) |
| `selected/058@2x.png` | Purple grape bunch with a vine leaf (`render_extra.py`, 058a; replaces the earlier grapes) |
| `selected/059@2x.png` | Second reconstruction with more bees around the skeps |
| `selected/060@2x.png` | Three domed golden comb cells, as the fork's icon (`render_extra.py`, 060a) |
| `selected/089@2x.png` | Hop sprig with three leaves and three hanging cones (`render_extra.py`, 089b) |
| `selected/090@2x.png` | Single large hop cone (`render_extra.py`, 090a) |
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
