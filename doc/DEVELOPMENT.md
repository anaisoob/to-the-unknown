# Development notes (the port, part by part)

A first look at the game in Godot 4.7: one map of the FIFE version (`development`),
its ground tiles, the open sea, trees with forest litter, ambient objects, trails, the
warehouse and the storage tent, converted from the UH checkout, in all four camera
rotations. The start of the simulation, ported from the Python code: ticks, the settlement with
its storage, gold and running costs, the lumberjack, settlers in tents (happiness, taxes,
inhabitants, ruins), the main square, the fisherman with his boat, and the collectors.

    uv run --no-project --with pillow --with pyyaml python tools/convert_uh.py <uh checkout>
    godot --headless --path . --import   # after converting
    godot --path .

The game opens with the main menu (as UH's): Continue (the newest saved game),
Singleplayer (a new game), Load game, Quit. In the game Esc cancels the tool or the
selection, then opens the pause menu: Return to game, Save game (with a name), Load
game, Cancel game (asks whether to save first; that save is what Continue loads).
Any `-- --option` skips the menu (tests and previews).

The game starts with the ship and its goods: sail to the coast (select the ship, right
click on the sea) and build the warehouse from it (W), then unload the goods in the
ship's panel (it also loads goods from the warehouse). `-- --quickstart` starts with the warehouse instead.

Controls: arrow keys / WASD, the screen edge (only in full screen: the user's wish) or middle mouse to scroll, wheel to zoom, comma / period
(or the arrow buttons) to rotate, L the captain's log (F2-F4 its statistics), the
trail button (or R) to build trails by dragging, the buildings: tent (build menu), main square (build menu),
build menu B, lumberjack (build menu), fisherman F, hunter's tent (deer, rabbits and foxes live
in the forests, eat from the trees and have young), pavilion (build menu), C chat, trees (build menu, drag an area), demolish X, T translucent trees, G grid; the
pioneers' buildings (clay pit on a clay deposit, brickyard, village school, farm,
pasture, potato field, weaver's hut, sugar cane field, distillery, boat builder: a huker or a frigate per order, from
its panel) appear in a second toolbar row once the inhabitants are pioneers;
a farm harvests the wool of the pastures and the potatoes (food) of the potato
fields within 3 tiles, the weaver turns it into the
textile pioneers need; happy pioneers with 2 boards and 2 bricks become settlers (houses;
a third toolbar row has their buildings: salt ponds on the coast, tobacco fields (the farm
turns the plants into leaves), the tobacconist and the tavern (get-together from the
liquor of the pioneers' distillery, which takes the sugar a farm makes from sugar cane
fields), and the tools chain: an iron mine on a mountain, a charcoal burner (boards ->
charcoal), a smeltery (ore and charcoal -> iron) and a toolmaker); happy settlers with
2 boards and 2 bricks become citizens (stone houses; roads, main square and warehouse
take each tier's look: trail, gravel path, cobblestone street); citizens' buildings: a
stone pit on a stone deposit and a stonemason (stone tops -> bricks), corn fields, a
windmill and a bakery (food), vineyards and a winery (liquor), cocoa fields, alvearies and
a pastry shop (confectionery, candles), hop fields and a brewery (beer); the farm's tab
lists only the lines it has fields for; new maps have
mountains and stone deposits like UH's (add_resource_deposits); right click or Esc to stop, left
click on a building shows its panel; while placing a building comma / period (or the side mouse buttons) turn it
(coast buildings face the sea by themselves); a selected building shows its range in
yellow; while placing, white tiles show where it fits, yellow the ranges of related
buildings (other lumberjacks, farms for a pasture), green the related buildings in
range; the minimap (top right) moves the view on a left click or drag and
sends the selected ship on a right click; the free trader's ship sails the sea and visits the warehouse: its panel has three trade
slots (a good, buy or sell, and the stock limit); F5 saves, F9 loads (one quick save); every 10 minutes the game saves
itself (not while paused) and keeps the last 10 autosaves in `user://autosave/`; P or space pauses, + and - change the speed.

Combat at sea (our fork's weapon.py, weaponholder.py, fightingship.py): a frigate carries
7 cannons (more from its hold: click the cannons in its cargo, fewer: click its weapon
slot); with the frigate selected a right click on an enemy ship attacks it: it sails up
to 9 tiles, turns its side to it and fires a broadside every 3 s (each ball falls
somewhere around the point aimed at, the ship nearest to where it falls takes the
damage, those around it a third). By itself (hold ground) it attacks enemies within 20
tiles and sails back afterwards. Damaged ships sail slower and are mended next to the
owner's warehouse, the pirate's at sea; a destroyed ship goes under (in real time).
The fork's cursors: the sword over an enemy ship while a warship is selected, the tearing
cursor with the demolish tool, the normal one over the GUI. Smoke, splashes, hits and health bars (over the selected ship and for 10 s over one
that was hit). Rare animations (sinking, broadsides, cannon fire) are on atlas pages of
their own, loaded the first time one is shown. Test: `--combat=duel` (a frigate and a
pirate ship), `--combat=hunt` (the pirate ship attacks the huker), `--combat=far` (only
an order starts the attack), `:SECONDS` after the name, `--combat=watch` in a loaded game.

The pirate (Captain Blackbeard, our fork's pirate.py and PirateCombatManager): his home is
on a coast, his ship sails to random points away from the settlements and back home, again
and again; after the first 10 minutes he chases lone trading ships (none within 15 tiles
of a warehouse or near a warship of the player) for at most a minute, then spares that
ship for two; he fights a warship back only while it is alone and he is at half health
or more, else he flees home and mends; a lost ship is replaced, far from the player.
On the minimap his ship has the pirate icon. Tests: `--piratewatch=SECS` (what he does,
every 20 s), `--peace=SECS` (his peace time from now), `--nopirate` (a game without him).

Stances (the frigate's tab, stancewidget.xml): aggressive (attacks within 30 tiles, follows
up to 25, fires at enemies it passes), hold ground (within 20, follows up to 15), passive
(only on orders), flee (sails away from enemy warships that come within 20). A ship that
does not fight (the huker) flees when a ball hits it or falls near it: to the warehouse if
that lies away from the attacker, else 25 tiles straight away; 30 s after the last shot,
with no enemy warship near or on its way, it sails on where it was going (a move order
ends the flight). The huker is faster than a warship, so it gets away.

Shore defence (battery.py, building.py): the warehouse has two cannons of its own that
fire at enemy warships within 12 tiles (silent below 30 % of its health, until mended);
the pirate's balls damage the player's buildings where they fall (not fields, trees,
roads, ruins or the main square); a hit building mends itself (1 % every 2 s, 15 s after
the last hit), the warehouse never goes below 1 health; a building without health left is
shot down: dust, and rubble on its tiles for 5 minutes (anything may be built on it); a
shot-down mine gives its deposit back. Messages: enemy ships firing at the settlement, a
building shot down, the warehouse silenced. The defense tower (pioneers, another look for settlers and citizens; 500 gold, 12 boards, 3 tools,
2 cannons; 3000 health, 4000 for settlers, 5000 for citizens; other buildings 1000, 1250, 1500, 2000 by tier) fires its two cannons at enemy warships within 15 tiles: in our
fork only computer players build it, in the port the player may too (the user's wish),
and as further port additions powder smoke shows on the tower when it fires and its
selection shows its firing range (15 tiles, the fork shows its radius of 9). The cannon
foundry (citizens: boards, charcoal and iron -> 2 cannons in 30 s), commented out in the
fork's build menu as well, is unlocked for the player too (test: `--autotest=900 --iron
--cannons`). Test: `--nopirate --shiptest --combat=shore`
(`:SECONDS:down` also shoots the storage tent down), `--nopirate --shiptest --combat=tower`.

Sound (our fork's sound.py and ambientsoundcomponent.py, scripts/audio.gd, an autoload):
music (the menu theme first, then random in-game tracks, none of the last three again,
each evened out by its measured loudness), clicks and hovers on buttons, the building
sound, the ship's bell for messages (spoken text for a new world and a new settlement),
the buildings' own sounds now and then (gulls at the warehouse and fisherman, the main
square, the chapel bell of the pavilion, the smith, sheep, tavern, windmill, stonemason),
the lumberjack's axe, cannon shots, hits, splashes, sinking, collapses, the alarm bell and
the attack horn. Sounds on the map are full within 4 tiles of the screen centre, silent
at 25, and come from the left or right of the screen. Volumes are the fork's defaults
(music 0.2, effects 0.5), changed under Settings (main menu and pause menu: the fork's
sound box and music page: music and effects volume, enable sound, mute UI sounds, a tick
per music track; saved in `user://settings.cfg`; the music volume is heard at once while
its slider is dragged, the effects volume with the ship's bell when its slider is let go,
enable sound and mute UI sounds act at once too, so does Full screen (the fork's graphics
page, there it needs a restart; saved as fife/FullScreen), Cancel goes back: the port's addition, the fork changes them only on OK); M plays the next track, N never plays
the playing one again (the fork's keys; the main square has no key of its own now). No
sound without a window, `UH_MUTE=1` silences it, `UH_AUDIO_LOG=1` prints what plays.

Decoration of the view, as in our fork (wakes.py, seagulls.py): sailing ships push foam
aside at the bow and leave a short trail that fades (`UH_SHIP_FOAM=0` turns it off);
every minute or so a small flock of seagulls flies over the sea in view, flapping and
gliding, and calls once (the gull images carry their shadow on the water). Neither has
HD images in the fork (foam 80x40, gulls 128x128 rendered from a model).

Check the simulation without a window: `godot --path . -- --autotest=300` builds a
lumberjack, a main square with four tents and a fisherman next to the warehouse, connects
them by trails, runs 300 game seconds and prints the stock every minute.
`--shiptest --salt` builds salt ponds on the coast, `--tobacco` a farm, two tobacco fields and a tobacconist, `--tavern` a farm, two sugar fields, a distillery and a tavern, `--iron` storage tents out to the mountain, the mine, charcoal burner, smeltery and toolmaker. `--clay` adds the clay pit and brickyard, `--textile` a farm with two pastures and a
weaver; headless runs keep going after the test, add `--quit-after 5` before `--`.

## Linux and Windows builds

`tools/export.sh` exports both from Linux into `build/linux` and
`build/windows` (the program and its `.pck`; copy the whole folder). It
needs the official export templates of Godot 4.7.2: from
`Godot_v4.7.2-stable_export_templates.tpz` (a zip) only `templates/linux_release.x86_64`
and `templates/windows_release_x86_64.exe`, put into `external/godot-4.7.2-templates/` of
the UH checkout (or anywhere, with `TEMPLATES=...`; see `tools/paths.sh`). The Windows program keeps Godot's icon (setting our own needs rcedit with
Wine) and is not signed, so Windows asks once before it runs it.
