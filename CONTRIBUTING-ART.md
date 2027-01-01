# Art and music: what is there, and where you can help

To The Unknown wants to look and sound as if people made it, as Unknown Horizons did. Most of
what you see and hear is the work of the Unknown Horizons artists and composers. The rest
falls into the groups below. The last group, work made with AI assistance and no human
original, is where help is most welcome: anything there can be replaced by your work.

To offer something, open an issue on the
[issues page](https://github.com/anaisoob/to-the-unknown/issues) with a picture or a sound
sample. We can take work under CC0, CC BY or CC BY-SA. Name every author and the licence: the
game credits all of them, CC0 work too.

## In the spirit of the time

The game is set in the age of sail, when Europeans sailed out to settle new islands, roughly
1600 to 1730. Everything should look and sound as if it belonged there: timber, stone and
brick, sailing ships, clothes, tools and weapons of that time, music played on instruments
of that time or close to it. Nothing modern, and no fantasy. The tiers show the growth of a
town: the pioneers live and work plainly, the merchants and aristocrats richly. When in
doubt, look at pictures and buildings of the 17th and early 18th century.

## The groups

| Group | What it means |
| --- | --- |
| **Original** | Made by people for Unknown Horizons, used as it is or rendered again from the artist's own Blender scene |
| **Free work by others** | A model, texture or track that someone published under a free licence (OpenGameArt, Poly Pizza, Sketchfab, Poly Haven), used or adapted here |
| **Reconstruction** | Rebuilt with AI assistance after an original by a person whose source is lost or did not fit the game (the shape follows the original) |
| **New, AI-assisted** | Modelled with AI assistance, with no human original behind it. **Most wanted** |

## The art at a glance

Each picture of the game, with a band in the colour of its group (and "Original, a little
changed" for originals rendered again with small changes, such as new ground). A purple frame
marks where a new look is wanted, such as the main square for the merchants. Not every building has to change with the tiers: a farm or workshop that looks right
from the start may stay as it is, so that players still know it later on.

The houses and town buildings also have a column for the aristocrats, the tier still to come:
a question mark there means nothing is drawn for them yet, and help is wanted.

All this is a rough guide, not a fixed plan. If you think a building, house or icon should look
better, whether it is marked or not, you are welcome to open an issue with your example.

- [Houses, by tier](doc/art/houses.png)
- [Town buildings](doc/art/town.png): warehouse, storage, main square, church, school, tavern,
  doctor, fire station, bath, towers
- [Farms and fields](doc/art/farms.png)
- [Workshops and the other producers](doc/art/workshops.png)
- [Goods icons](doc/art/goods.png)
- [People, animals and ships](doc/art/units.png)

The pictures are made by `tools/art_status.py` from the game's converted art.

## Goods icons

The new high-resolution icons for the goods (64 × 64, `art/resource-icon-reconstructions/selected/`)
come from four sources:

- **Original:** rendered again from the Unknown Horizons artists' own Blender scenes, the ones
  the old small icons came from: gold (001), raw wool (002), textile (003), boards (004), tools (006), bricks
  (007), timber (008), grass (009), wool yarn (010), faith (011), forage (012), happiness (014), community
  (019), clay deposit (020), liquor (022), charcoal (023), iron deposit (024), iron ore (025),
  iron ingots (026), salt (029), tobacco plant (030), tobacco leaves (031), acorns (039), wheat (042), chili plant
  (045), spices (046), condiments (047), stone deposit (051), cocoa beans (053), cocoa (054),
  vines (057), grapes (058), hop plant (089), hops (090), fire (099). Sources and authors in
  `art/resource-icon-reconstructions/CREDITS.txt`.
- **Composed from other models of the game**, where the icon's own scene is lost: education (016,
  Andreas Lis's logbook), clay (021, the clay pit's wheelbarrow, clay and shovel), social life (027, eoc's mug
  and Matthias Dittrich's goblets), pigs (034, 036, the pigsty's pig), cannons (040, Hoehrer's
  cannon from the oldest Unknown Horizons sources), stone blocks (052, the stone
  mason's cut blocks), beer (091, a stein turned from eoc's mug drawing in Jana Weigel's
  brewery scene; the stein itself is modelled with AI assistance), beehives (059, straw skeps of
  Fabian Riedel's apiary).
- **Built on a free model by a person:** deer (013), fish (028), cattle (033, 035), plague
  (098). The models and their authors are listed in
  `art/resource-icon-reconstructions/CREDITS.txt`.
- **New, AI-assisted, after the old icon:** potatoes (015), sugarcane (017), sugar (018),
  tobacco products (032), herbs (037), medicine (038), corn
  (043), flour (044), confectionery (055), candles (056),
  honeycomb (060), soap (096), eggs (150). They are
  stand-ins until people draw better ones. **Wanted**
- **New, AI-assisted motifs:** food (005) is now a clay bowl of stew, made for the game
  to distinguish it from meat. Meat (151) and bread (152) are the separate goods of the
  new food chains, modelled for the game in `art/food-icons`. Their current pictures
  are 32 px, and the 64 px versions are still to be included in the HD set. **Wanted**

What an icon needs: a transparent PNG of 64 × 64 pixels that still reads at 32 × 32, lit from
the upper left like the others. The old small icons are in the Unknown Horizons sources
(`content/gui/icons/resources/32/`); they show what each icon has to say.

## Interface

Many interface pictures are drawn at twice their old size, so they stay sharp when the
interface is made larger. Work on the remaining pictures is ongoing.

| Group | What |
| --- | --- |
| Original | The round buttons, the build menu's button frames, the goods slots of the top bar and the town name bar, exported again from kaschte's vector drawings of the interface (`art/hud-kaschte`). The minimap buttons' pictures (build, logbook, game menu, rotate, speed, zoom), rendered again from Andreas Lis's (dauerflucher) Blender scenes (`art/hud-originals`). The build menu's icons, rendered again from the scenes of the Unknown Horizons artists, a few posed anew from the buildings' own models (`art/buildmenu-icons`) |
| Free work by others | The diplomacy dove: a CC0 model by mint.gg (itself made with AI) with the wings of Kelli Ray's bird, CC BY 3.0 (`art/hud-originals`). The chicken run's icon, from Maf'j Alvarez's chicken (CC BY 4.0, `art/buildmenu-icons`) |
| New, AI-assisted | The pickaxe of the tear-down button (`art/hud-originals`, with the materials of the original tools). The minimap's ring, the dialogs' buttons (OK, close, delete, reset), the logbook's pistols, the upgrade buttons and the other pictures of `art/hud-hd`; the trade route window's controls (`art/route-controls`). **Wanted** |

## Buildings, people and animals

| Group | What |
| --- | --- |
| Original | Nearly all buildings and ships: the Unknown Horizons artists' Blender scenes (see below), rendered again in high resolution. The public bath (AndyMender, Janexx) is drawn again with new ground (`art/publicbath`). The Main Square depth maps come from its original scenes (`art/mainsquare-depth`). The sailors' tents with a campfire are rendered again with the fire in its pit in every view (`art/sailor-tents`). The cattle run is rendered again from Jana Weigel's scene with larger cows (`art/cattle-run`). The doctor's house is rendered again from Dauerflucher's scene with a mortar on its banners (`art/doctor-sign`). riidom's pioneer house with the well is rendered again with its ground on its tiles (`art/pioneer-hut2`). The settlers' half-timbered house is the ground floor of Matthias Dittrich's (manthus) half-timbered house, made wider, set into Jana Weigel's (Janexx) settler house scene, with her thatch, materials and chimney (`art/settler-house3`). The village school from the settlers on is that house made long and low, with a board roof, a bell cote and yellow plaster, behind the yard of Terwarf's pioneers' school (`art/village-school`). A small pioneers' hut is made from Kaschte's hut scene without its side room (`art/pioneer-huts`). The paused building's ZZZ is the HD status icon with white letters and a dark outline (`art/status-icons`). Four Citizens' houses have a stone ground floor and a timber-framed upper storey, made from the game's own townhouses (`art/citizen-townhouses/timbered.py`). A building stopped for want of gold shows Andreas Lis's (dauerflucher) money sack, rendered again turning, with a red cross (`art/unpaid-icon`). The main menu's ship's wheel and its icons are dauerflucher's scenes rendered again at four times the size (`art/mainmenu-wheel`) |
| Free work by others | The people on the roads and at work, from Quaternius's CC0 figures. The wild animals (deer by Quaternius and CDmir, rabbits by Sherkiz, free models from Poly Pizza). The farm's chicken run: chickens by Maf'j Alvarez and a coop by wolfgar74, CC BY 4.0 (`art/chickenrun`) |
| Reconstruction | The Citizens' houses after Viktoria S's house (`art/citizen-house2`, `art/citizen-house3`, `art/citizen-townhouses`). The Merchants' houses after Jana Weigel's (Janexx) houses (`art/merchant-estate0`, `art/merchant-estates`) |
| New, AI-assisted | The Citizens' church (`art/citizens-church`), the Merchants' three churches in two colours each (`art/merchants-church`), six more Merchants' houses in two or three colours each (`art/merchant-houses`, textures from Poly Haven), the other roofs and walls of the Citizens' townhouses (`art/citizen-townhouses/variants.py`) |

## Wanted next

Nothing below is drawn yet, or only a little, and the designs are not final. This is the best
place to start if you want to make something new rather than replace something.

### More of the first tiers

Every game starts with the pioneers and settlers, so their town is the one seen most, and it
has the fewest looks: more looks for their houses, and for their first workshops and farms.
They are Unknown Horizons buildings, so new looks should fit beside the originals.

### People

The people on the roads and at work (carriers, farmers, fishermen, lumberjacks, the
inhabitants of every tier) are made from Quaternius's free CC0 figures. They are simple,
stylized figures, and their clothes are not of the time. They need reworking (clothes of the
17th century, different for each tier: plain for the pioneers, fine for the merchants) or new,
more realistic figures. Each walks, works and carries in eight directions.

### The aristocrats (0.5)

A sixth tier. It will need:

- their houses (several looks, like the Merchants' houses);
- a few buildings of their own, for example a workshop for a refined good, a mine on a small
  island, and a large public building such as a theatre or a cathedral;
- icons for their new goods;
- music for a grown, rich town.

### Soldiers and land battles (1.0)

Unknown Horizons had planned an army but never finished it: there is one kind of soldier
(standing, walking and fighting in eight directions) and a first drawing of the barracks and the
weaponsmith. It will need:

- a few kinds of soldiers, each walking, fighting and falling in eight directions;
- the barracks and the weaponsmith, and perhaps walls and a fort;
- icons for weapons and for the soldiers in the menus;
- battle music for land (the game has some for the sea).

## Music

| Group | Tracks |
| --- | --- |
| Original | The Unknown Horizons tracks (Main Theme, Gameplay 2-4, Golden Valley, New Frontier, Night Dream, Ireland's Coast, Beware the Ships, Battle, Sea Fight, Waves and more), and Grieg's "Morning Mood" from Musopen. Authors in `LICENSE.txt` |
| Free work by others | "Medieval Town" by syncopika (CC BY 3.0), "The Old Tower Inn" by RandomMind (CC0) and "RPG Never Go Full Bard" by Hitctrl (CC BY 3.0), all from OpenGameArt (`art/music/CREDITS.txt`) |
| New, AI-assisted | None. No music in the game is made with AI, and we want to keep it that way |

There are few tracks for a game that lasts hours. Wanted are calm tracks for building a town,
tracks for the later tiers and the aristocrats, and battle music for land. Please send Ogg Vorbis
(`.ogg`), stereo. The game evens out the loudness of all tracks, so you need not match it.

## Where the sources are

- **The new and reconstructed buildings and icons** are built from Python scripts for Blender
  4.5 (the ones that render Unknown Horizons scenes again: Blender 2.79, which still reads their
  materials). The script is the whole source: it models, textures and renders. Each `art/<name>/` folder
  holds its scripts and a README with the commands to run them. The goods icons use
  `render_originals.py`, `compose_from_game.py`, `render.py`, `render_extra.py`,
  `beer_stein.py` and `food_bowl.py` in `art/resource-icon-reconstructions/`, as well as
  `art/food-icons/render.py`. The models of other people they use are in
  `art/resource-icons/models/` or in the original Unknown Horizons scenes.
- **The original Unknown Horizons Blender scenes** (buildings, people, ships, animals, and the
  pigsty whose pig the icons use) are in the Unknown Horizons gfx repository,
  <https://github.com/unknown-horizons/gfx>, under CC BY-SA 3.0, with their authors per folder.
- **The free models of others** (the plague skull, the cow, the deer and others) come from the
  pages named in the credits; take them from there.
- **The game's own art pipeline** (how the renders become the game's images) is in
  `tools/convert_uh.py`.

All the art of To The Unknown is under CC BY-SA 3.0, as the Unknown Horizons art is. Work of
others under CC0 or CC BY keeps its own licence and credit.
