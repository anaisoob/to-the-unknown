# Trying things out

Commands to try the game by hand, each with what it shows. Run them from the root of this
checkout after converting (see the README, "Build it yourself"). `G` below stands for

    /path/to/Godot_v4.7.2-stable_linux.x86_64 --path .

so `G -- --combat=far:0` means `/path/to/Godot_v4.7.2-stable_linux.x86_64 --path . -- --combat=far:0`.
Paths like `/tmp/x.png` are only examples.

Game options after `--` skip the main menu and start a game on the `development` map
by default, unless a map or scenario is specified.
Options can be combined. A test that "runs N seconds" computes them first (the window
stays black or still for a few seconds), then the game goes on and you can play.
`--nopirate` leaves the pirate out of the game, `--peace=0` ends his 10 minutes of peace.

## Blender resource icon samples

Render the revised tobacco plant and compare it with the original and the first pass.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
cp art/resource-icon-reconstructions/selected/031@2x.png \
python3 art/resource-icon-reconstructions/compare.py \
  --heading 'Revised plant / chosen leaves' \
```

Render the crossed iron ore hammers and tavern drinks and assemble their comparison.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

Render the revised charcoal sack and pick and compare them with the first pass.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
  --heading 'Revised sack and pick' \
```

Render the market stall and clay bank and assemble their comparison.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

Render the silver comedy mask and sugarcane and assemble their comparison.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

Render the revised forage and compare it with the original and the first pass.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
cp art/resource-icon-reconstructions/selected/013@2x.png \
python3 art/resource-icon-reconstructions/compare.py \
  --heading 'Revised forage / chosen deer' \
```

Render the wool yarn and oak cross and assemble their comparison.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

Render the crossed hand tools and tuft of grass and assemble their comparison.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

Render the revised raw wool bale and cut of meat and assemble their comparison.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
  --heading 'New HD' \
```

Render the gold coins and grape bunch and assemble their comparison.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

Render the revised loose raw sugar and compare it with the original, the
first reconstruction and the selected cocoa beans.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
cp art/resource-icon-reconstructions/selected/053@2x.png \
python3 art/resource-icon-reconstructions/compare.py \
  --heading 'Revised sugar / chosen cocoa' \
```

Render the potatoes and the clay wheelbarrow and compare them at game size.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

Render the fallen branch with the rebuilt stump and compare it with the prior
revision and the selected acorns. The sheet includes an enlarged stump crop.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
cp art/resource-icon-reconstructions/selected/039@2x.png \
python3 art/resource-icon-reconstructions/compare.py \
  --heading 'Rebuilt stump / chosen acorns' --detail 'Stump detail' 48x48+76+76 \
```

Render the unrolled linen with the exposed wooden core, and compare it and
the selected fish icon with the earlier versions.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
cp art/resource-icon-reconstructions/selected/028@2x.png \
python3 art/resource-icon-reconstructions/compare.py \
  --earlier 'Previous HD' art/resource-icons \
  --heading 'Revised textile / chosen fish' \
```

Render the boards and confectionery icons and assemble their comparison.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

Render the liquor and wheat icons and compare them at game size and enlarged.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

Render the salt barrel with a low spill of loose crystals. Compare it and the
selected stone-block PNG with the earlier versions.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
cp art/resource-icon-reconstructions/selected/052@2x.png \
python3 art/resource-icon-reconstructions/compare.py \
  --earlier 'Previous HD' art/resource-icons \
  --heading 'Revised salt / chosen stone' \
```

Render the slightly open education book and the beehives with more bees.
The comparison also shows the first reconstruction.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

From the project root, render the pyramidal iron ingot stack at 64 px and
regenerate the comparison. The sheet includes the two earlier reconstructions
and carries over the revised flour sack.

```sh
../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec \
  -t 6 --python-exit-code 1 --python art/resource-icon-reconstructions/render.py -- \
python3 art/resource-icon-reconstructions/compare.py \
```

## The game

| Command | What it shows |
|---|---|
| `G -- --scenario=tutorial_at_sea_en` (or the menu: Scenario, Tutorial 2: At sea) | The task card of Tutorial 2: ring round the ship, the gold field and an arrow at the window's edge when it is out of view; the boat builder on tab II; at the boat builder the tab and the tick beside the huker/frigate are ringed; Load/Unload and Configure trade route ringed in the ship's panel; the pirate ringed. `--tutorialbot=1.5` (minutes, fractions too) shows task 4 in the bot's game. Headless the bot exits with 1 when it did not win (or no scenario was loaded). |
| `G` (menu: Singleplayer, Scenario, Tutorial 1: Basics) | The task card at the top left: a short text, a checklist that ticks itself, a gold ring round the button to press next and a gold field with an arrow on the map where to build. Show me moves the camera there, More... opens the journal (it no longer opens by itself), Hide folds the card to its title, Open unfolds it. Task 1: the ring goes round the ship while it is not selected, round the anchor in its panel when it is. |
| `G -- --scenario=tutorial_en --settled --tutorialstep=19 --buildmenu=0` (`--tutorialstep=16..58`: that task) | The card of one task straight away, e.g. 19 the lumberjack (ring on its icon, field by the forest), 37 trade, 43 the next tier. `--lang=de --scenario=tutorial_de` in German. `--tutorialbot=3 --tutorialstep=40` shows a task in the bot's town (e.g. where the pavilion should go). |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=2 --aidiff=hard --nopirate --run=5400 --saveto=/tmp/ai90.json`, then `G -- --loadfrom=/tmp/ai90.json --oldvillages=600` (headless; stop it after the last line) | The AI towns made full towns from a version 1 save (no bath, a house on every house spot): baths are planned after loading and built within 10 minutes ("baths planned N, built M"); a house is torn down only where the bath then fits. Saves of version 2 are not migrated again. |
| `G -- --scenario=tutorial_en --settled --merchants=60 --saveto=/tmp/m.json` (headless) | Exits with 1: too short for merchants, the save does not hide the failure. |
| `G` (menu: Singleplayer, Random map) | Seed: hover it for the tooltip (the map's code, parchment box); the die beside it rolls another code and map, as a click on the map does. |
| `G` | The main menu: Continue, Singleplayer, Load game, Quit. A normal game: the ship with its goods, the pirate (he attacks only after 10 minutes). |
| `G -- --updatecheck --updatever=0.0.9` (fresh settings: `XDG_DATA_HOME=/tmp/u G -- ...`) | The update check (else only in exported builds): the first time it asks "Check for updates" (✓ yes, ✕ no; Settings, Game, "Check for updates" later); with yes the latest release on GitHub is newer than 0.0.9, so "New version of To The Unknown" with "Click to download" (opens the release page). |
| `G -- --nopirate --sinkship=2` | After 2 s your ship goes down; with no settlement the game asks "Game over": ✓ goes to the main menu, ✕ stays. In a network game only a message. |
| `G -- --nopirate --run=5 --at=0,-6 --zoom=0.6` | The edge of the sea ships may sail on: beyond it the sea darkens. Darker or lighter: `--edge=dark:0.4` (0.3 is the default); trial looks: `--edge=haze`, `--edge=line`. |
| `G -- --quickstart` | A game that starts with the warehouse already built. |
| `G -- --loadfrom=/path/save.json` | Loads a saved game (also autosaves from `~/.local/share/to-the-unknown/...`). |
| `G -- --autotest=300 --pavilion --clay --saveto=/tmp/a.json --report=200`, then `G -- --loadfrom=/tmp/a.json --report=200` | Save and load: both print the same storage after 200 s. Carriers on their way, at work or waiting go on where they were. |

## Settlement and tiers

| Command | What it shows |
|---|---|
| `G -- --autotest=900` | A lumberjack, main square, four tents and a fisherman by the warehouse, 15 minutes later. |
| `G -- --autotest=900` (by hand) | Build menu, tent: drag an area, as many as fit are built; the same with fields. Tear tool: drag an area. Tear a storage tent with something built on the land it added: a question first, then all of it goes. Pause a lumberjack (its tab): the "decommissioned" icon, it goes on where it stopped. |
| `G -- --shiptest` or any game | Drag a rectangle over ships, right click: all sail. Ctrl + 1 makes a group, 1 selects it. O, then a click on a building: build another. U, K, J, H, F10, F12, Del: see the hotkeys page. Click the gold; hover and click the goods in the top bar. Build menu: the small button on the right changes its order. |
| `G -- --autotest=900 --pavilion --clay` | As above with a pavilion, clay pit and brickyard: huts become settlers' houses. |
| `G -- --autotest=900 --pavilion --clay --tavern --textile` | Also a tavern chain and a weaver: two houses become citizens' stone houses (stone main square, cobblestone streets). |
| `G -- --autotest=1200 --pavilion --clay --tavern --textile --at=36,40` | The citizens' church (the pavilion's look from the citizens on). |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --nopirate --run=2000 --visitai` | Trial: from the pioneers on, warehouse and storage carriers pull a cart along the roads (sailors carry; empty, or loaded with sacks and boxes). Only with `local_art.json`, not to be published. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --nopirate --run=1500 --zoom=2 --atunit=SettlerCollector` (also `FieldCollector`, `LumberjackCollector`, `HunterCollector`) | HD people from CC0 models. The view starts on a walking unit of the selected type. The lumberjack swings his axe and the hunter aims at the job. |
| `G -- --autotest=900 --pavilion --clay --nopirate --atunit=StorageCollector` | Sailor storage collectors carry crates by hand. Storage collectors pull carts from the Pioneers onward. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --nopirate --run=600 --at=110,50` | Trial: wind as a light breeze, only now and then: a slow wave (first after 5-15 s, then every 25-60 s, from about one side) crosses the whole view and about 6 of 10 grown trees bend once, slowly, one after another. Only with `local_art.json`. |
| `G -- --nopirate --autotest=60 --place=storagetent@25,38 --report=20 --at=26,39` | A storage tent without a road: the crossed icon, its tooltip and the message. |
| `G -- --nopirate --autotest=60 "--place=farm@41,30;chickenrun@41,27;chickenrun@41,33;potatofield@38,27" --at=42,30 --zoom=2` | Chicken runs by a farm. In the build menu: pioneers, Animals; or the farm's second tab. |
| The same, watch the farmer at the lower chicken run, and a farm whose food store is full (an AI farm late in a game) | The farmer at the back of a run walks over it, not half under the fence or coop. Chickens (also sheep, cattle, pigs) keep walking when the run waits for the farmer, smoothly at any game speed (at most twice as fast as normal), and stand still in the pause. |
| `G -- --autotest=900 --iron` | Storage tents out to the mountain, iron mine, charcoal burner, smeltery, toolmaker. |
| `G -- --autotest=900 --iron --cannons` | The iron chain and a cannon foundry (citizens): cannons in storage grow from the 12 of the start. |
| `G -- --autotest=900 --stone` | Citizens: a stone pit on a stone deposit and a stonemason. |
| `G -- --autotest=900 --chains=bread,wine,pastry,beer` | Citizens' farm chains: corn fields, windmill, bakery; vineyards, winery; cocoa, alvearies, pastry shop; hops, brewery. Click a farm: its tab lists only the lines it has fields for. |
| `G -- --loadfrom=/path/save.json --report=300 --simprof --reportsave=/tmp/after.json` | What the simulation costs (add `--headless`): "simprof" lines per kind of call; the game after 300 s is saved, to compare two versions. |
| `G -- --autotest=600 --tobacco` | Tobacco fields and a tobacconist. |
| `G -- --autotest=900 --hunter` | A hunter's tent among the deer, rabbits and foxes. |
| `G -- --autotest=900 --meat` | A lookout, cattle run, pigsty, spice field, butchery and blender. |
| `G -- --autotest=1 --fire` | A fire breaks out in a tent as the game opens; the fire station by the main square puts it out. `--fire=ruin`: no station, the tent burns down after 30 s. `--fire=spread`: no station, it spreads to the neighbours. |
| `G -- --autotest=1 --plague` | Black death in a tent as the game opens, healed by the doctor. `--plague=nodoctor`: no doctor. `--plague=herbs`: the doctor gets herbs from a farm with herbaries. |
| `G -- --autotest=300 --buildmenu=3` | The build menu open on the citizens' tab (0 sailors ... 3 citizens). |
| `G -- --quickstart --tier=3 --buildmenu=3` (`--tier=N`: as if that tier were reached) | Citizens' tab: "Fields" brewery, hop field, pigsty; "Mining" stone pit, stonemason. The settlers' tab has no brewery any more. The stone pit's tooltip: "Gets stone from deposit." |
| `G -- --nopirate --settled --merchants=900` | Merchants: a citizens' quarter (main square, four stone houses, pavilion, school, tavern, public bath) whose goods are kept in stock. The houses become estates (merchants); the message "Your inhabitants reached level 5." and the main square gets a "Merchants" tab. Headless it prints each house's tier every 30 s. |
| `G -- --nopirate --settled --merchants=900 --zoom=1.25 --atkind=house@4` | Merchants' houses: besides the yellow and the ochre estate, six models in two or three colours each (half-timbered, Dutch step gable, Dutch neck gable, brick or boarded colonial, Quebec with a steep roof, Canary Islands with a long wooden balcony); four houses, so a few runs show different ones. A game saved by 0.3 loads with the new colours too. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --nopirate --run=5400 --visitai` | The computer player's village after 90 minutes: some of its citizens have become merchants (estates) and it has built a public bath. Headless: `--report=5400 --aitrace=600` prints its people by tier. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --nopirate --zoom=1.25 --run=3000 --atkind=house@3` | A citizens' town of the computer player: the houses with red clay roofs, limewashed and sandstone walls among the grey ones, few blue roofs. The citizens' church (pavilion) is a small stone church with a red tiled roof and a slate spire (`--atkind=pavilion@3`, while the town has no merchants yet). All citizens' houses have light windows with white frames (some with shutters), no dark holes; the stone houses with arched upper windows (dark roof on grass, brown roof on trodden earth) and the sandstone house (blue roof, on trodden earth), not on paved squares. |
| `G -- --quickstart --tier=4 --buildmenu=4` | The merchants' build menu tab: Services, the public bath ("Provides hygiene."). |
| `G -- --quickstart --nopirate --gold=40` | Gold 40 with a balance of -5: "Your gold is running low..." (once). `--gold=0`: "Your treasury is empty...". Again only after the balance or the gold has recovered. |

## Ships and trade

| Command | What it shows |
|---|---|
| `G` then right clicks with the ship selected | Next to the coast or an island it sails to the nearest reachable tile; far out (more than 10 tiles past the outermost islands) "Your crew refuses to leave this map.", on land "Cannot go here.". |
| `G -- --nopirate`, right click on the sea with the ship selected | A buoy marks where the ship sails. Click the sea (deselect): it goes; select the ship again while it sails: it is back; when the ship arrives it goes. Also for sail orders on the minimap. |
| `G -- --shiptest` | The ship sails, builds the warehouse on the coast and unloads. |
| `G -- --quickstart` | Ship's hold: at the warehouse load goods onto the huker - it takes 120 tons of all goods together (4 kinds at most), not 120 of each. |
| `G -- --shiptest --trade` | The free trader's ships visit the warehouse (its trade slots are set). |
| `G -- --shiptest --boat` | A boat builder builds a huker, then a frigate is ordered. Last line: when a ship is finished the next one in the queue starts at once, and an order given in that moment waits behind it (`race: ... true, ... true`). |
| `G` then Editor, save a map named `autosave` or `quicksave` | "Invalid filename": those names belong to the editor's own saves, which would overwrite the map. |
| `G -- --shiptest --salt` | Salt ponds on the coast. |

## Combat

| Command | What it shows |
|---|---|
| `G -- --nopirate --combat=far:0` | A frigate and a passive pirate ship far away. Select the frigate (left click): its tab shows the cannons and the four stance buttons. Hover the pirate ship: the cursor becomes a sword; right click: the frigate attacks (broadsides, smoke, splashes, health bars, the pirate sinks). |
| Frigates of several players in one game (or `G -- --nopirate --combat=duel:0 --zoom=2`) | The three flags on a frigate's masts have its owner's colour, also while it fires and sinks. |
| `G -- --nopirate --combat=duel:0` | A frigate next to a passive pirate ship: the frigate attacks by itself (hold ground) and sails back afterwards. |
| `G -- --nopirate --combat=duel:0`, zoom in on the fight | The cannon balls fly: small dark balls leave the side of the ship at deck height and fly nearly flat with a shadow on the water to where they fall, then the splash or hit. A ball in the air when a game was saved does not show after loading (it still falls). |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --combat=cross:0 --peace=0` (`:60` runs 60 s before the window shows, for the printed check) | A frigate and the pirate fight in open sea; after 6 s a second huker is sent straight across. It sails round the fight (it keeps 7 tiles off where balls fell) and arrives; the last line prints how near it came. In a game: trade ships on routes, AI traders and the free trader go round fights, unless the fight is where they start or end; with no way round they wait before it. Ships sent into a fight by a click still go. |
| `G -- --headless --map=random:6:150:50:70:70:30 --seed=6 --combat=chase:150 --peace=0` (`chase:240:full`: the pirate at full health; `chase:240:full:N`: N cannons on the frigate) | The tutorial's frigate (14 cannons) ordered after a pirate below half health that flees: both fire on the run, prints the health every 5 s and the broadsides of each; the frigate sinks him with about two thirds of its health left. From full health out at sea (6 seeds): 7 cannons lose, 14 win with 56-80 of 200 health left, 21 win with about 120 (a broadside's balls fall within 15 degrees, so every cannon counts). |
| `G -- --combat=duel:0 --peace=0` | The same with the real pirate: he fights back, below half health he flees home and mends; a warship chasing him gets his broadsides while it is in range (also at his home), and one that breaks off its attack is answered 30 s longer. Headless: `--piratewatch=240 --run=240`. |
| `G -- --nopirate --combat=hunt:0` | A pirate ship attacks the huker: the huker flees (it is faster). |
| `G -- --nopirate --combat=scare:0` | The pirate fires at the huker for 8 s, then sails away: the huker flees and afterwards sails back to where it was. With `--shiptest` (a warehouse) the damaged huker goes to the warehouse instead and is repaired there. |
| `G -- --nopirate --shiptest --combat=battery:0` | A pirate ship off the warehouse: the warehouse fires at it, the huker beside it stays (own balls do not scare it). |
| `G -- --peace=0` | A normal start without the pirate's peace time: his ship roams and may hunt your huker. |
| `G -- --nopirate --shiptest --combat=shore:0` | A pirate ship by the warehouse shoots at the huker: the warehouse's cannons fire back, stray balls hit the buildings (health bars, messages). `--combat=shore:0:down` also shoots a storage tent down (dust, rubble for 5 minutes). |
| `G -- --nopirate --shiptest --combat=tower:0` | A defense tower (wooden; other looks for settlers and citizens) on the coast fires at a pirate ship (smoke on the tower). Click it: its range of 15 tiles. The tower is in the build menu (pioneers, Services), the cannon foundry on the citizens' tab (Military). |
| `G -- --nopirate --combat=far:0` then X | The demolish tool: the tearing cursor over the map, the normal one over the panels. |

## Foam and seagulls

| Command | What it shows |
|---|---|
| `G -- --nopirate --combat=hunt:0 --gulls` | The huker flees and the pirate ship chases it: foam at their bows and a fading trail behind; a flock of seagulls flies over soon (without `--gulls` the first comes after 15-40 s, only over the sea). |
| `UH_SHIP_FOAM=0 G -- ...` | The same without the foam (to compare). |

## Sound

| Command | What it shows |
|---|---|
| `G` | The menu with its theme; a new game: the spoken "new world", clicks and hovers on buttons. |
| `G -- --autotest=1 --pavilion` | A small town: gulls at the warehouse, the main square, the chapel bell of the pavilion, the lumberjack's axe; scroll away and they fade. |
| `G -- --nopirate --combat=duel:0` | Cannon shots, hits, splashes, the sinking ship. |
| `G` then Settings, Graphics: Full screen | The window covers the screen at once (OK keeps it for the next start). Only in full screen the map scrolls when the mouse touches the screen's edge; in a window it does not. |
| `G` then Singleplayer | The new game window: your name (a click clears the default) and colour (14, as the fork), then choose a map (preview and recommended players), resource density, Free Trader, Pirates, Disasters (remembered for the next time); OK starts it. Each new game has other trees and deposits. |
| `G` then Singleplayer, Random map | A random map as in the fork (the same seed gives the same map as there): seed, map size, water, max / preferred island size, deviation (remembered); the preview follows, a click on it gives a new seed. Directly: `G -- --map=random:hello:150:50:70:70:30` (seed:size:water:max:preferred:deviation). A saved game makes its map again. |
| `G -- --quickstart --name=Tester --color=2` | A game as "Tester" in blue (colour ids 1-14: red, blue, green, orange, purple, cyan, yellow, pink, teal, lemon, bordeaux, white, gray, black): ship flags, settlement on the minimap and the town emblem. A saved game keeps them. |
| `G -- --map=triple --quickstart --twosettlements=60` then L (or the book button under the minimap) | Captain's log; the game waits while it is open. Logbook: empty in a free game (scenarios write into it). Statistics: Players (scores), My ships (a click on a name or the status looks there), My settlements (a click on the name). Chat: every game message so far, and a chat line. F2 / F3 / F4 open the three statistics directly; Esc or L closes. Also `--logbook=statistics:ships` opens it at once. The lumberjack has no key any more (L is the logbook, as in the fork). |
| `G -- --quickstart` then click the town name (top), the ship's name in its panel, a settlement's name in its main square / house / account tab, or a feather in the logbook's lists | Change name: the settlement or ship gets the new name (Enter or OK; Esc or Cancel keeps the old one). |
| `G -- --quickstart` then C | Chat (the fork's key; the pavilion is in the build menu now): the message shows as "name: text" and in the logbook's Chat page. |
| `G` then Settings, Game | Autosave interval in minutes (all the way left = off) and the number of autosaves kept. |
| `G -- --map=triple` | Another map of the fork (triple, quattro, full-house, rouver, singularity40, fight-for-res). Options: `--density=0.5` (0.5, 0.7, 1, 1.4, 2: clay, stone, mountains, fish), `--notrader`, `--nopirate`, `--nodisasters`, `--seed=N`. |
| `G -- --map=triple --quickstart --twosettlements=2` | Two settlements: the second warehouse is built from a ship on the next island. Move the mouse over each island: the resource bar and the town name show that settlement; over the sea only the gold. Click a warehouse: its own goods, taxes and trade slots. In a normal game: sail the ship to another island, "Build settlement" in the ship's panel. |
| `build-ui-scale/linux/ToTheUnknown.x86_64` in a 1024x768 window (Settings, 1024x768, not full screen), then Singleplayer | The new game window (and every other dialog too wide or tall for the window) shows smaller, whole, with its OK button reachable. Preview: `-- --newgame --menushot=/abs.png` under a 1024x768 screen. |
| `build-ui-scale/linux/ToTheUnknown.x86_64`: save a game, load it in 0.2.0 | 0.2.0 refuses it ("saved with a newer version"); a game saved by 0.2.0 loads here. Network: 0.2.0 and this build refuse each other ("another version of the game"). |
| `build-ui-scale/linux/ToTheUnknown.x86_64` Settings | "Interface size" shown in this branch (settings.gd UI_SCALE_SHOWN: false hides it, if the branch goes into main before more of the interface is drawn at 2x); Hotkeys and Music lists end on a whole row. Trying a size anyway: `-- --map=triple --quickstart --nopirate --routetest=0 --routeshow --uiscale=150 --shot=/abs.png`. |
| `build-main/linux/ToTheUnknown.x86_64 -- --map=triple --quickstart --nopirate --routetest=0 --routeshow` | The trade route window with a route set: its controls drawn anew (the round start button with the huker, up/delete/down, the load/unload arrows over the slots, the warehouse marks on its map), sharp at the size of the old ones. Same in the dark theme (Settings). |
| `G -- --map=triple --quickstart --twosettlements=2 --selectship` | Trade route: the ship's third button opens the route window. Click both settlements on its map, click an empty good slot and pick a good, set the amount with the slider, the mouse wheel over the slot (1 t, with Shift 5 t) or a click on the tons (type them, Enter), the arrow above switches load/unload; up/delete/down at the right; Wait at load/unload; the round button starts or stops the route, OK closes (a ready route that is not started is reminded with a message). A sail order of yours stops the route. In a normal game: build a second settlement first. |
| `G -- --scenario=tutorial_en` (or any game), click the warehouse, Buy/Sell tab, pick a good in a slot | The mouse wheel anywhere over the slot moves its amount by 1 t (with Shift 5 t); the slider follows. |
| `G -- --autotest=1 --select=lumberjack` | The lumberjack's panel: the tree button under the production ("Fill range with N trees"). Mouse over it: the costs in the top bar; a click plants a young tree on every free tile in its range (grey when there is no room or not enough gold). |
| `G` then Settings | The sound settings: music and effects volume (the music changes while you drag, the ship's bell rings at the new effects volume when you let go, Cancel goes back), enable sound and mute UI sounds (at once too); the Music page with a tick per track. Also in the game: Esc, Settings. M: next track, N: never this track again (menu and game). |
| `G -- --quickstart --select=claydeposit` (or `mountain`, `stonedeposit`) | The deposit's tab as in the fork: "Resource deposit", what it still holds (also a left click on a deposit). Fields, trees, ruins and rubble are not selectable, as in the fork. |
| `G -- --autotest=200`, then watch the lumberjack; T; G | When a building finishes a good, its icon and the stock rise above it for a moment (Settings, Game: Production indicators). T makes the trees, mountains and mines there are see-through (T again: solid). G shows the grid of the tiles. |
| `UH_AUDIO_LOG=1 G -- ...` | Prints every sound that plays (with its volume). `UH_MUTE=1` silences the game. |

## Without a window (prints only)

Add `--headless --quit-after 5` before `--`, e.g.
`G --headless --quit-after 5 -- --autotest=900 --pavilion --clay`
prints the stock every minute. Also `--combat=duel:120` (health every 5 s),
`--piratewatch=600 --peace=0` (what the pirate does, every 20 s), `--saveto=/path.json`
(save at the end) and `--combat=watch:60` in a loaded game.

## Builds for other computers

`tools/export.sh` makes `build/linux/ToTheUnknown.x86_64`
and `build/windows/ToTheUnknown.exe` (each with its `.pck` beside it).
Try the Windows one on Windows, or with `wine build/windows/ToTheUnknown.exe`.

The Blender resource icon set is standalone art. From the project root, render
it with the Blender binary in the sibling checkout.

    ../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --disable-autoexec -t 6 --python-exit-code 1 --python art/resource-icons/render.py

Append `-- --icon 006 --icon 015` to re-render just the tools and potatoes.
Append `-- --review` to render the eight revision candidates into
`art/resource-icons/review/`. The comparison is
`resource-icons-eight-revisions.png` in `dist/merchant-houses/screenshots/`.
The follow-up four-icon sheet is `resource-icons-material-revisions.png` in
the same directory. To render just the changed candidates, append
`-- --review --icon 002 --icon 010 --icon 003 --icon 039 --icon 150`.

With Pillow and CairoSVG installed, render the trade route window controls again
(`--transfer-only`: only the load/unload arrows and the slider handle).

    python3 art/route-controls/render_route.py

The full comparison is `resource-icons-blender-catalog.png` in
`dist/merchant-houses/screenshots/`. The same directory holds the six-icon
trial and the trade route controls comparison.

## Look and leaving the game

| Command | What to look at |
|---|---|
| `G` then Settings, Graphics: Menu theme | Light or Dark (the fork's MenuTheme): every dialog on the fork's cards with its OK / Cancel / bin buttons, at once; OK keeps it, Cancel goes back. Previews: `G -- --quickstart --theme=dark --dialog=pause` (pause, save, load, quit, rename, chat, popup, settings). |
| `G` then Singleplayer | The first time: the Scenario page with "Tutorial 1: Basics" picked, so Start begins the tutorial. Pick Random map or Free play, close, open again: it opens on that page. Multiplayer always opens on Free play. Preview: `G -- --newgame --menushot=/tmp/n.png`. |
| `G` then Settings | The fork's four pages on its wide card: Graphics (window size, full screen, menu theme; sound; mouse: scroll at the map edge, cursor centred zoom, middle button pan), Hotkeys (click a key box, press the new key; Esc clears it; a key of another action asks first), Game (autosave; uninterrupted building, auto-unload ship, scroll delay, quotes), Music. Previews: `G -- --settingsdialog=1 --menushot=/tmp/s.png` (0 Graphics ... 3 Music). |
| `G -- --quickstart`, build a tent | As in the fork: after one building the tool ends and the build menu comes back; hold Shift (or tick Settings, Game: Uninterrupted building) to place several. Roads always go on. |
| `G`, Singleplayer, build the warehouse from the ship | The ship unloads its goods into the new settlement at once (Settings, Game: Auto-unload ship). |
| `G` then Help, Credits | Help: the gameplay tips on the book card. Credits: six pages at the left (UH-Team New ... Thanks), two scrolled columns of names. Previews: `G -- --helpdialog --menushot=/tmp/h.png`, `G -- --creditsdialog --menushot=/tmp/c.png`. |
| `G -- --quickstart`, then F1 (or Esc, Help) | The gameplay tips in the game; F1 or Esc closes them, the game goes on meanwhile (as in the fork). |
| `G` then Singleplayer, OK | The loading screen: the menu picture, "Loading…" with its bar moving stage by stage, the stage at the bottom left, a gameplay tip or a quote at the right (Settings, Game: Choose a quote type). Only for games started from the menu, not with command line options. |
| In a game: Esc, Cancel game, the tick | Saved; the main menu shows "Your game has been saved." for a few seconds. The bin quits without saving, the cross goes back. |
| In a game: close the window | "Quit Game": save and quit (the game shows "Your game has been saved." and closes), quit without saving, or back. Test: `G -- --quickstart --askquit`. |

## AI players (build in build/)

| Command | What it shows |
|---|---|
| `G`, Singleplayer: "AI players" (0-7, a map sets its players - 1) | Each AI player gets a ship with the start goods in its own colour; it chooses an island (land, clay, iron, other settlements), sails there, builds a warehouse and unloads. Its land is in its colour on the minimap, the city name shows its emblem. Its village and production come next. |
| `G -- --ai=1 --nopirate --run=900 --at=30,16 --zoom=0.5` | The AI after 15 minutes: lumberjacks first (with forest planted around them and a road to its warehouse), the main square, a signal fire by the sea, fishermen on the coast, tents in the village grid, storage tents where it grows. Its people go short of food (the fish limits the fishermen; farms come with the pioneers). |
| `G -- --ai=1 --nopirate --report=3600` | Headless, an hour of the AI: taxes and upgrade rights as the fork's (first sailors upgrade one by one, then pioneers, then everybody once there is a school), pavilions and schools on the spots its village plan kept, a clay pit and brickyard (storage tents towards the clay first), tools and food bought from the free trader through its warehouse's trade slots. Expect pioneers, settlers and citizens. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --report=1500` | The fork's test map (generate_map_from_seed(6)): after 25 minutes the AI has about 34 tents, farms with pastures and potato fields, weavers, a clay pit and brickyard, two schools, and its first citizens - as the fork's AI on the same map. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --report=7200` | Two hours of the AI: at ~42 min its village runs out of room and it asks for a feeder island, founded at ~62 min (the "ai:" line shows "St. Peters@4 feeder", no tents); the feeder island builds liquor, salt, tobacco products and food chains, and the AI's ships carry them to Rivanabia ("domestic_trade island 4 -> 0"); from ~63 min Rivanabia also sends its surplus (bricks, boards, liquor...) to the feeder island once per trip ("special_domestic_trade island 0 -> 4"). Ships often sail with only a few units (as in the fork). |
| `G -- --ai=2 --nopirate --report=150` | Headless: prints each AI player's gold, settlements, ships and missions (line "ai:"). |
| `G -- --ai=1 --nopirate --run=5 --speed=320` | The minimap colours the AI's land in its colour as soon as it founds, also while you have no settlement on that island (before, its land showed only after your own land changed). |
| `G -- --ai=1 --nopirate --run=900 --select=warehouse --selectai` | Clicking another player's building shows only what the fork shows: its warehouse the settlement's name and what it sells / buys, any other building the owner's flag, name and the building's name (`--select=lumberjack --selectai`). Before, its own tabs opened (taxes, production on/off). |
| `G -- --map=triple --quickstart --nopirate --routetest=40 --reach` | A ship within reach of both warehouses of its route (test only: its reach made huge) moves the goods once a second; no crash ("Stack overflow"). |
| `G -- --map=triple --quickstart --nopirate --harbourtest` | 120 ships fill the second warehouse's bay: "harbour route note" names it (the ship cannot reach the warehouse), "harbour trader told 1 time(s)" (sent twice, told once). In a game: park many ships round your warehouse; a route ship bound there says so in its panel after 30 s, and the trader's visit brings a message. |
| `G -- --map=triple --quickstart --nopirate --routetest=60 --wait --restart` | The route is stopped and started while the ship waits for tools at the first warehouse; at the second it waits for its boards there ("waiting at St. Kitts", transfer with "4"), instead of sailing on. |
| `G -- --map=triple --quickstart --nopirate --routetest=40 --wait --amountback` | "amountback: boards unloaded at the first stop 20 (want 20)": while the ship waits for tools there, its boards to unload are lowered from 20 to 10 and raised to 20 again; it does not unload 10 more (before: 30). |
| `G -- --map=triple --quickstart --nopirate --routetest=45 --wait --addgood --window` | "route window: ... orders given 0, route unchanged true" (opening it sends nothing); at 20 s, while the ship waits for tools, 10 boards are added to the loading: the ship loads them on that visit ("4": 10). |
| `G -- --whatsnewdialog` (`--lang=de` in German); a game of the version before: start the new one without arguments | The "What's new" window of the newest release over the main menu; the "What's new" link above "Change Background" opens it too. Without arguments it comes by itself once after an update (settings.cfg [game] last_version older), also for a 0.1 player (settings or saves but no last_version); a new install (neither) sees nothing. |
| `G -- --noticedialog` (`--lang=de` in German); a new install: start without arguments with an empty data folder | The note that the game is young (bugs expected, no victory yet, how you can lose, saves kept) over the main menu. Without arguments it comes once on the first start, also for a player who updates (settings.cfg [game] early_notice); after its OK the "What's new" window follows when an update brought one. |
| `G -- --reportdialog` (`--lang=de` in German); or the main menu's small link "Report a problem" | Where to tell what went wrong: itch.io (opens the game's page), by e-mail (opens the mail program with the version in the subject), copy the address, GitHub (the issues page), the newest saved game by name, the log of slow frames (or how to get one with Show FPS), and "Open the game's folder". |
| `G -- --updatedialog` (`--lang=de` in German) | The "New version of To The Unknown" window over the main menu (as if 9.9.9 were out): text and "Click to download" in a large font, like "What's new" (wide window, large lines). |
| `G --headless -- --loadfrom=SAVE_AT_A_PATH_TASK --waycheck` | Prints the tutorial's gold path tiles and the path a drag draws between their ends, both ways, for each trail rotation: all `SAME` (exit 0). In the game: open the trail tool, the gold tiles stay the same, and a drag from either end follows them (R while dragging bends the other way). |
| `G -- --scenario=tutorial_at_sea_en`, play to "A trade route", click both warehouses and press the round start button with no goods set | The card ticks "Click both warehouses" and now points at "Choose a good to load at one stop and unload it at the other" (the tip says the route runs but carries nothing); set food to load at the first and unload at the second: the "Start route" row ticks without starting again and the task goes on. |
| `G -- --quickstart --nopirate --quicksavetwice` | Two quicksaves in one second: both files are there (the second with `_02`), the newest is the second. Then four in one second with two kept: `_03` and `_04` are left, "newest is the 4th true" (before, the 4th took the freed name of the first and was deleted at once). |
| `G -- --ai=1 --nopirate --run=900 --visitai`, then a trade route over the AI's warehouse | At another player's warehouse a ship on a trade route buys and sells through its trade post (the gold moves between you); before, it took and left goods for free. At war the route window refuses its warehouse ("You are not allowed to trade with this player"). |
| `G -- --ai=1 --nopirate --run=2700 --navytest=90:shell` and, later, shoot an AI farm down | The AI gives up the fields no other farm serves and may build on the land again. It also tears an empty clay pit, stone pit or mine, and a house on fire or with the plague when no fire station or doctor is near. |
| `G`, a village of tents with their fire and a main square, zoom all the way out | The buildings stand still, only the fire moves (before, the whole building shook a little). |
| `G`, pause a production in a building's tab (all its lines) | Its running costs fall (smeltery 50 to 15, butchery 15 to 5, distillery to 0), also in the balance at the top and the settlement's account; a boat builder without an order costs 10, not 25. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --nopirate --run=3000 --select=pavilion --selectai` | The AI's pavilions are clinker churches (from the settlers on). |
| `G -- --ai=1 --nopirate --run=900 --visitai`, then the tear tool | Over the AI's buildings, trees outside your land or the AI's roads the tear tool shows nothing and a click removes nothing; in your own settlement it tears as before. |
| `G -- --ai=1 --nopirate --run=900 --visitai` | After 15 minutes a huker of yours lies at the AI's warehouse with its Trade tab open: "Trade partner: <town> (<AI's name>)", what the AI sells (above its limits) and buys (below them). Click a good under "Selling" to buy it, a good of your ship to sell it (only what the AI buys; otherwise a message says why). Your gold and the AI's change. |
| `G -- --ai=2 --nopirate --report=3600` | Headless, two AI players trade with each other: the "ai:" line may show "international_trade ... buy 5" (one buys food or boards at the other's warehouse and brings it home). |
| `G -- --settled=3,15 --settledelay=30 --ai=1 --report=1200` | Your warehouse goes up after 30 s on the island the AI is sailing to (the nearest spot to 3,15; `--settled` alone: the start island's spot). The AI gives up the land you took (village sections, fields, roads planned there) and builds its village on the rest - before, it could keep building storage tents towards land it could never get. |
| `G` then Singleplayer: AI difficulty | Very easy (default: it stays a little behind you), Easy (the AI as in the original game), Standard (it keeps pace with you - well ahead of you it builds only every third tick and leaves taxes and upgrades, behind you it plays its best), Hard (always its best). Remembered for the next game, saved with the game. |
| `G -- --ai=1 --nopirate --aidiff=hard --report=3600` | Hard on the development map: citizens from about minute 30, after an hour ~340 people (29 citizens' houses), its own tools and over 1000 gold (`--aidiff=easy`, the default of the test options: still sailors, ~130 people, no brickyard). `--aidiff=standard` without a player of yours: it stays small (sailors, low taxes). |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --aipers=other --nopirate --run=2000 --visitai` | The AI's second personality (a village area twice as big); `--aipers=default` for the first. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --report=7200 --aitrace=600` | Hard expands: once it wants another settlement and has the gold it buys the boards and tools from the trader; the "aitrace" lines show "settlements 2" from about minute 90 (a feeder island). |
| `G -- --ai=1 --nopirate --aidiff=hard --report=7200` | Two hours: a rich Standard or Hard AI (5000 gold, +100 balance, settlers) also builds cattle runs or pigsties and butcheries - "cattlerun" and "butchery" in the "ai:" line. A poor one (seed-6) and Easy build none. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --run=4800 --saveto=/tmp/s6_80.json`, then `tools/aibench.sh /tmp/s6_80.json 600` | What the AI's ticks cost in that game (minute 80 to 90), sorted by total time; the last line is a checksum of the AI's result: unchanged after a speed-up means the AI decided the same. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --run=2400 --visitai` | The AI's settlement after 40 minutes: its main square is of stone (citizens), its storage tents are storage huts - the buildings take the tier of their owner, not yours. Its trails are cobblestone streets too (yours stay trails while you are sailors: trail, gravel path from pioneers, cobblestone from citizens). |
| `G` (any game), press P or pause from the menu | Paused: the sounds of the map (buildings, ships, cannons) stop, the music plays on; they go on when the game does. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --report=3600 --aitrace=300` | Every 5 minutes a line "aitrace" (gold, balance, people by tier, storage limit, food/textile/tools/boards/bricks) and "goldflow" (what the gold went on since the last line: taxes, running costs, buildings, buying and selling per good). |
| `G -- --ai=2 --nopirate --diplomacy` | The Diplomacy menu (the dove under the minimap) is open: a tab per AI player with its colour's flag, its name and ally / neutral / enemy. Click a box: a message tells everybody ("... have allied their forces."). `--diplomacy=enemy` starts at war with the first AI: then its warehouse does not trade with your ships (`--visitai` too: "Trade partner: none in range"). Without AI players the button says "No diplomacy possible". |
| `G -- --ai=3 --nopirate --report=7200` | Headless, two hours: the AI players change their relations by their profile (printed "diplomacy t=... s ai1 - player: neutral -> ally"); the line "diplomacy:" at the end shows each AI's profile (cautious, balanced, aggressive) and the alliances and wars. With `--ai=4` the fourth AI is aggressive and declares war on its neutral neighbours once it has a boat builder. |
| `G -- --ai=1` (a game where you have built a frigate) | Shift + right click with your frigate on an AI ship or building: you declare war on that player and attack (without Shift only enemies can be attacked). |
| `G -- --ai=1 --nopirate --run=600 --navytest=300:war` | Headless or in a window: two frigates of the AI by its warehouse, your frigate 12 tiles away, at war. Every 10 s the health of both sides and the AI's mission ("chase ... combat true"). The AI sends its idle warships after your first ship and fights; `:pirate` puts a pirate ship there instead (the AI sinks it), `:peace` nothing happens. |
| `G -- --ai=1 --nopirate --run=1500 --navytest=120:war+cannons --at=18,12 --zoom=0.7` | After 25 minutes the AI is at war with you and has 10 cannons and 5000 gold: it builds two wooden towers on its coast where they guard most (look at the left coast of its island). |
| `G -- --ai=1 --nopirate --run=600 --navytest=90:shell` | Your frigate shells the AI's warehouse (attacking a building): every 10 s the warehouse's health goes down. In a game: select your frigate and right click an AI building (Shift if you are not at war yet: that declares war). |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --report=7200` | Also the line "navy:": the AI wants 1-2 frigates (more after attacks), builds a cannon foundry once it has citizens and orders frigates at its boat builder. The "pathprof" lines: what the path searches cost (land, sea_path, sea_path_to: calls, average, longest). "cannons [N]" is the stock per settlement: it never sells below 4 (two towers' worth), so at war it can build its coastal towers. |
| `G -- --ai=2 --nopirate --run=10 --saveto=/tmp/ai.json`, then `G -- --loadfrom=/tmp/ai.json --report=140` | An AI ship saved on its way to found a settlement sails on after loading. |

| `G` (new game), then zoom with the wheel and turn with `,` / `.` | Animated sea and seamless coast (2026-11-22): watch the open sea and the surf move in step (8 s loop, as in the FIFE fork); at the default zoom no dark lines along the shallow water, also after zooming and turning the view (`,` / `.`). |
| `G`, Settings, Graphics: "Show FPS" | Frames per second, the average frame time and the longest frame of the last half second at the top of the screen (menu and game); shown at once, kept with OK, Cancel takes it back. A stutter shows as a high "max" while the FPS still look fine. |
| Settings, Graphics: "Show FPS" on, then play | The slow frame log: `perf/slow-frames.log` gets every frame over 50 ms (`-- --slowms=25`: over 25) (what took its time: simulation ticks and their costliest calls, the rest of the game, drawing, rendering) and every 10 s a summary line. |
| `G` (new game), select your ship, scroll away | The selected ship: a pulsing white ring on the minimap; off screen an arrow in its owner's colour at the screen's edge points to it. |
| `G`, Settings | Unticked check boxes have a frame (visible on the light card). |
| `G` (new game, with AI players) | No stutter in the first seconds: the first second of the game runs while the loading screen shows. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1`, 20x speed, ~15 minutes | Once the AI has settlers it plants sugar cane fields at its farms and builds distilleries and a tavern in its village, salt ponds on the coast, tobacco fields and tobacconists, and by 60 minutes an iron mine, a charcoal burner, a smeltery, a toolmaker and a boat builder on the coast (it builds ships once the AI founds more settlements). Between 60 and 90 minutes its ship fetches boards, food and tools and founds a second settlement on another island. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --speed=320` | The game starts at 20x (`--speed` = ticks per second, 16 is normal). With Show FPS on, `perf/slow-frames.log` shows where slow frames go. |
| `G` (new game), F5 several times, then Esc, Load game | Several quicksaves with date and time; the details show a picture, how often saved and the version. Settings: "Number of quicksaves". F9 loads the newest. Leave with saving: "Continue" loads it. |
| `G`, Settings, Graphics: "Frame limit" | Shown at once (look with Show FPS); Cancel takes it back. "Screen refresh rate" is the default. |
| `G`, Settings, Game: "Scroll speed", "Mouse wheel zoom speed" | 100 % is as before; scroll with the keys and (full screen) at the edge, zoom with the wheel. |
| `G` (a game with buildings), select a building | A yellow outline around it, as in the fork. |
| `G`, build a trail: press, drag diagonally, then `,` / `.` | The trail bends the other way (the view turns only while no trail is being drawn). |
| `G`, two ships, send them towards each other and one onto the other | They go around each other; onto a ship: next to it. In a channel one tile wide they wait and pass after 6 s. |
| `G`, zoom out with the wheel to the end; scroll beyond the sea | Twice as far out as before (0.25); the middle of the view stays on the map. |
| `G`, build, tear, trails, trees, taxes, trade offers, routes, ship orders | Everything as before: the orders go through one place now (preparing multiplayer). |
| `G`, butchery, charcoal burner, smeltery, toolmaker, distillery, salt ponds, tobacco field, tobacconist, vineyard, ruin, pioneers' storage tent | HD images. |
| `G`, a wild fox and a rabbit on an island (zoom in) | HD images: sharper, matte fur like the HD deer; walking and standing as before. |
| Status icons over buildings (zoom in): `G -- --autotest=1 --fire=ruin` (fire), `G -- --autotest=1 --plague=nodoctor` (plague), `G -- --autotest=900` then pause the lumberjack in its tab (zzz) and build a tent away from the main square (no main square access) | All sharp HD. The fire is the old fire, only sharper; the zzz drifts slowly up and right with rounded, slightly swaying letters. Zoomed in (up to 2x) the icons grow with the buildings; zoomed out they keep their size. |
| On Windows: copy `build/windows` and `build/replaytest` side by side, run `replaytest\run-on-windows.bat` | About a minute, no game window; it writes `replaytest\windows.json`. Bring that file back: it shows whether Windows reaches the same game as Linux (multiplayer needs that). |
| Replay test on Linux: `G --headless --quit-after 5 -- --loadfrom=notes/saves/land-taken.json --replay=record --replaylog=/tmp/r.json --replaysecs=600`, then the same with `--replay=play` | A scripted player gives orders for 10 minutes; playing them again must print `replay: SAME`. `--replayout=PATH` writes the run's own fingerprints (compare Windows: play with `--replaylog=windows.json`). |
| Same game seen from another player: the replay play command plus `--me=ai1` | Must print `replay: SAME` as well: what this computer's player is changes only messages and the interface, never the game. |
| `G`, a game: Space / P (pause), + and - (speed), the speed buttons of the HUD, chat (C or the logbook's chat) | As before; these orders go through the command list now (multiplayer). |
| `G`, Esc (pause menu) or the logbook | Pauses the game as before (in a game of several players later it will not). |
| Windows / Linux with two graphics cards (laptop): start the game, Settings: "Show FPS" | The game draws with Vulkan / Direct3D 12 now and takes the strong card itself (the log's first lines: "Using Device"). Without Vulkan it falls back to OpenGL by itself. To force the old way: `ToTheUnknown.exe --rendering-method gl_compatibility`. |
| Two or more players: main menu, Multiplayer. One player "Host a new game" (or a saved one): the lobby shows the address to join at. The others type that address and "Join": they appear in the lobby (chat there). The host presses Start; everybody gets the same game, each with a ship. Joining later works too (everybody reloads for a moment). Without the menu: host `G -- --loadfrom=SAVE --host`, the other `G -- --join=HOST_ADDRESS --name=Ana` | The second player gets a ship of his own; both games must go on alike (checkups every 10 s; a desync makes everybody load the host's game). Port 23455 (UDP) must be open on the host. |
| Lobby: the host sees the map, a Kick button beside each other player; everybody clicks their own name to change name or colour (only free colours). Join with a name or colour already there: it becomes Name2 / another colour. Join with an empty or wrong address: a hint. | Kicked: "You have been kicked from the game by the creator." A taken name or colour on changing: an error. Host leaves a running game: the others get "Fatal Network Error" and go to the main menu. Loading a game while in one of several players: "Not possible". Two quick builds on the same spot: the second is refused at once. |
| Tutorials and scenarios: main menu, Singleplayer, "Scenario"; pick Tutorial 1, Tutorial 2 or The Unknown and the language. Headless: `G -- --scenario=tutorial_en` | The logbook opens with the first task; each task done brings the next one (messages at the top left link to their logbook page); at the end "You have won!" (Cancel: back to the menu). Saving and loading keeps where you are. |
| Tutorials played through headless: `G -- --headless --scenario=tutorial_en --tutorialbot` and `G -- --headless --scenario=tutorial_at_sea_en --tutorialbot` | A bot does every task of the logbook with the player's own orders and prints each task; ends with "WON after ... of game time" (Tutorial 1 about 27 min, Tutorial 2 about 11 min) or "STUCK at task N". About 10 minutes each. |
| Tutorials played from the card alone: `xvfb-run -a -s "-screen 0 1920x1080x24" $GODOT --path . --rendering-driver opengl3 --resolution 1920x1080 -- --scenario=tutorial_en --cardbot=240` (and `tutorial_at_sea_en`; `--failshot=/path/x.png` saves the window when it fails; `--carddrain`: at Tutorial 2's warship task the boards in store are taken away, as a trade route would; `--cardfar`: at the pirate task the frigate is put 14 tiles off the warehouse; `--seed=104` or `--seed=118` in Tutorial 2: the ship starts far out at sea, over 40 tiles from a coast) | A bot that only does what the card shows, with real mouse clicks: the ringed button, the building on the gold field, a path, the ringed ship. It fails (exit 1) with the card's rows and a picture when the ring is round something hidden or disabled, a building is chosen and no gold field shows, a row is ticked but not done ("FALSE TICK"), or nothing moves for 12 minutes. Prints "CARDBOT WON after ..." (Tutorial 2 about 5 min of game time). After the win it checks that the closing pages open and the "You have won" window comes only once they are closed ("CARDBOT win window after the pages: true"). |
| Languages: main menu, Settings, Game: "Language" (System default, Deutsch, English), OK. One run in a language: `G -- --lang=de` (with any other options) | The menu comes back in the chosen language at once; "Translation 100% completed" under the list for German. A game started (or loaded) afterwards is German throughout: build menu, names and tooltips of buildings and goods, tabs, messages, logbook, pause menu, help. Changed in a running game: the menus change at once, building names from the next game. In multiplayer each computer shows its own language (lobby chat too). |
| Map editor: main menu, Editor; "Create new map" (or a map, or a saved game's map), OK. Headless: `G -- --editor=new:150`, `--editor=quattro`, `--editor=user:NAME` | Pick a ground at the right (grass, sand, shallow, deep water) and a brush size, paint with the left mouse button (drag too); the edges between grounds appear by themselves; right click or Esc stops painting. Esc: the editor menu: Save map (a name), then the map is in Singleplayer's map list and can be played; Load map; Exit editor asks if the map is not saved. The quicksave key saves it as "quicksave". |
| Turning the view on a big map: new game, map size 250 (Singleplayer, Random map), a few AI players; turn the view with comma/period or the two buttons under the minimap, several times, also after scrolling far and right after the game starts or a save loads. Show FPS on (Settings) to see it. | Each turn is quick (under about 0.05 s, also late in a game with many buildings, and in the first seconds after the start); the ground, forest litter, deep water, trails, buildings and trees all look right after the turn; scrolling right after a turn shows no missing ground, trees or buildings (far ones may appear a moment later). |
| Linux build: unpack, start `ToTheUnknown.x86_64` once | Afterwards `to-the-unknown.desktop` in that folder shows the game's icon (the game writes the icon's absolute path into it at each start, also after the folder moved). |
| On Linux with Wine: `tools/windows-installer.sh` after `tools/export.sh` | Makes build/ToTheUnknown-<version>-windows-setup.exe (about 300 MB) with Wine and Inno Setup 6 in ~/.wine-inno. On Windows: installs for the user without admin, Start menu entry, optional desktop icon, uninstall in Settings > Apps; installing over an older version keeps the saved games. |
| `G`, a town with people walking over the main square (any tier) | People on the paving are drawn over it, but go behind the houses, stalls and fountain (and in front of those nearer to you). Preview with a carrier on every tile: `G -- --settled --zoom=2 --squaretest=as_mainsquare_stone0 --shot=/tmp/sq.png` (`--hold=30` keeps the view 30 s before the shot, to watch the fire and the paving; sets: as_mainsquare0 sailors, as_mainsquare_wooden0, as_mainsquare_timberframed0, as_mainsquare_stone0; `:135` etc. for another rotation). |
| `G` (or the exported game) | While it starts: the main menu's ship picture, blurred and darkened, the logo in the middle and "Made with Godot Engine" below, instead of Godot's own picture. |
| `G`, a defense tower in a Settlers or Citizens town | The tower stands on a low round stone plinth in trodden earth with stones and grass. Preview of both looks by the warehouse: `G -- --nopirate --settled "--place=woodentower@~66,16@45@as_medievaltower0;woodentower@~60,20@45@as_castletower0" --at=61,17 --zoom=1.5 --shot=/tmp/t.png` (`--place`: `~x,y` the nearest free spot, a 4th part another tier's look). |
| README pictures "From tents to a town" | First the towns, without a window: `G --headless -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --nopirate --run=R --saveto=/tmp/R.json`, then a picture of each: `G --resolution 1920x1080 -- --loadfrom=/tmp/R.json --clean --zoom=1.25 --atkind=house@L --shot=/tmp/x.png` (in the settings file `ScreenResolution="1920x1080"`) with R:L = 300:0 sailors, 650:1 pioneers, 1500:2 settlers (half-timbered, before the stone houses), 2600:3 citizens; merchants: 6600, `--atkind=pavilion@4`. The big ones: town 6600, `--zoom=0.7 --at=95,120`, street 6600, `--zoom=2 --atkind=mainsquare@4`, harbour a game of 5400 with `--ai=2 --aidiff=hard,hard` and pirates, `--zoom=1.1 --at=86,119 --turns=1,1`. `@L` puts the view on a house (or pavilion) of that tier with most such houses round it. `--clean`: no messages, panel or dialogs ("Game over": you have no ship and no settlement there) over the picture. |
| Trailer clips (Godot's movie maker, 30 fps PNG frames + f.wav; the settings file needs `ScreenResolution="1920x1080"` and `--resolution 1920x1080`) | `G --resolution 1920x1080 --write-movie /tmp/c/f.png --fixed-fps 30 -- --map=random:6:150:50:70:70:30 --seed=6 --ai=1 --aidiff=hard --nopirate --noui --zoom=1.25 --speed=32 --follow=ai1 --film=14` (the AI's ship sails to its island and founds the settlement); `--run=4500 "--campath=104,40@0.8;118,24@1.2" --film=10` glides over its city. The first two frames have no ground yet: cut them. The movie maker records at 1280x800 even with `--resolution` (crop to 1280x720 for 16:9). |
| `G -- --scenario=tutorial_en` (or `--tutorialbot`) | Task 9/16 "Your land" after the trade task (30 tools): choose the lookout (ringed on tab I), the gold field lies at the edge of the lit land towards free land; building it claims the land round it and the pavilion task follows. |
| New game, Scenario, Tutorial 1 or 2 (or `G -- --scenario=tutorial_en`) | Always the same island: the same forest, fish and stones every time (seed 1, Tutorial 2 seed 2); `--seed=N` on the command line still tries another. |

### ai-goods test build (2026-12-17)

Build: `build-ai-goods/linux/ToTheUnknown.x86_64` (Windows: `build-ai-goods/windows/ToTheUnknown.exe`).

| Command | What to see |
| --- | --- |
| Normal game with 2-3 computer players (Hard and Easy) for 1-2 hours | Hard and Easy reach merchants; few houses move down for bread, beer or tobacco; a tobacconist makes 1 tobacco from 1 leaf. |
| Multiplayer with Standard AIs | Standard follows the strongest human player (not only the host). |
| Re-exported 2026-12-18 19:06: the Hard AI work + tax/tools fixes + pavilion fix (the tested combination) and Very easy as the default | |
| New game, Random map or Free play: "AI difficulty" has **Very easy** first (German "Sehr leicht"); play against one Very easy AI | It reaches each tier only after you (never above your tier) and builds about as many houses as you, so it stays a little behind; the last choice is remembered (old settings keep Easy/Standard/Hard). |
| `ToTheUnknown.x86_64 --headless -- --map=random:6:150:50:70:70:30 --seed=1 --ai=2 --aidiff=very_easy,easy --follow=ai2 --nopirate --run=7200 --tiertimes` | Test: ai1 (Very easy) follows ai2 (Easy, standing in for you): it reaches each tier just after ai2 and stays a little behind it in people. |
| Press T (trees see-through), then plant trees or let a lumberjack plant them; press T again | The new trees are see-through at once, like the old ones; after the second T all trees are solid. Check without playing: `ToTheUnknown.x86_64 --headless --quit-after 5 -- --autotest=1 --translucency` prints two lines ending in OK. |
| Re-exported 19:00 with the later AI fixes: an AI on a full island still builds a distillery for its sugar cane and a tavern as soon as some liquor is made; it no longer waits for farm goods when no farm fits | No AI sits at settlers for an hour with "tavern out of reach"; a full island still goes on (tavern, salt, tobacco). |
| `ToTheUnknown.x86_64 --headless -- --map=random:6:150:50:70:70:30 --seed=10 --ai=3 --aidiff=easy,standard,hard --nopirate --run=7200 --tiertimes` | One level per AI in turn; each 10-minute line ends with the decline cost (houses that moved down, score lost). |

## New game window (branch newgame-dialog, build in ../to-the-unknown-newgame)

Build: `../to-the-unknown-newgame/build-newgame-dialog/linux/ToTheUnknown.x86_64` (Windows: `build-newgame-dialog/windows/ToTheUnknown.exe`). Exported 2026-12-18 12:51.

| Try | What it shows |
| --- | --- |
| Main menu, Singleplayer | Tabs Scenario / Random map / Free play over a larger map; right of a faint upright line: You (name, colour swatch), Opponents, World. The window keeps its size whichever tab you open. |
| Click the colour swatch | The 14 colours open under it; a click picks one and closes them. |
| Scenario tab | Instead of the settings: "A scenario brings its own opponents and world." |
| Settings, Language Deutsch, then Singleplayer | Ihr / Gegner / Welt, all texts German. |
| Multiplayer, Host a new game | The same window without the Scenario tab. |
| `G -- --newgame --menushot=/tmp/ng.png` | The window as a picture (the tab last used). |

## main after the merge of ai-goods and newgame-dialog (2026-12-18)

Build: `build/linux/ToTheUnknown.x86_64` (Windows: `build/windows/ToTheUnknown.exe`).

| Try | What it shows |
| --- | --- |
| Singleplayer | The new window; AI difficulty Very easy by default (Opponents group). |
| Free play, 1-3 AI players, Very easy | The AI stays a little behind you. |

## New goods icons in the game (branch resource-icons)

Build: `build-main/linux/ToTheUnknown.x86_64` (Windows: `build-main/windows/ToTheUnknown.exe`). Exported 2026-12-18 20:08.

| Try | What it shows |
| --- | --- |
| Any game, warehouse: inventory and Buy/Sell tabs, production panels, top bar | The new goods icons (art/resource-icon-reconstructions/selected, made 32 px by tools/convert_uh.py); goods missing from the inventory greyed in the new look. Sword and coffee plants keep the old icons (unused goods). |

## HD HUD artwork (branch gui-hd-hud)

| Try | What it shows |
| --- | --- |
| `python3 art/hud-hd/render_hud.py` (Pillow and CairoSVG) | Regenerates all 89 `@2x.png` images with exactly twice the original canvas dimensions. `--part top`, `dialogs`, `minimap` or `extra` renders one group. |
| `python3 art/hud-hd/compare_hud.py --part top --out dist/gui-hd-hud/screenshots` (also `dialogs`, `minimap`, `extra`) | Original and redrawn controls at 1x and 2x, including the composed top bar and minimap. The viewer can inspect the artwork before integration into the game's converter. |

## Build-menu source artwork

`python3 art/buildmenu-icons/render.py --icon 002 --icon 004` renders the original
Blender 2.49 storage and market scenes at 92px with the preserved Blender 2.79
materials. Run without the icon selection to render all available originals.
`python3 art/buildmenu-icons/compare.py --reference ../unknown-horizons/content/gui/icons/buildmenu --out /tmp/buildmenu-comparison`
produces the old/new 1x and 2x contact sheets. See the art directory's README for
source paths and SD references without a matching source.
`python3 art/buildmenu-icons/render.py --icon 001 --icon 006` demonstrates
regeneration from the original warehouse and signal-fire building models.
`python3 art/buildmenu-icons/render.py --icon 005 --icon 150` regenerates the weathered cross and right-facing hen.
`python3 art/buildmenu-icons/render.py --icon 001 --icon 015 --icon 018 --icon 024 --icon 038 --icon 043 --icon 053 --icon 066 --icon 067` regenerates the revised second-batch icons for visual review.
`python3 art/buildmenu-icons/render.py --icon 018 --icon 038 --icon 053 --icon 066 --icon 067` regenerates the third review batch.
`python3 art/buildmenu-icons/render.py --icon 018 --icon 038 --icon 053 --icon 066` regenerates the approved posed source compositions through `render_posed.py` (Pillow and NumPy).


## Hard AI tools and interrupted voyages

| Command | Expected result |
| --- | --- |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=2 --aidiff=hard,hard --nopirate --notrader --run=7200 --tiertimes --aitrace=300` | The Hard players conserve the founding ship's tools for the first brick and iron chains, claim deposits early and build a small village until their toolmakers are ready. Repeat with each of `--nopirate` and `--notrader` omitted, then with both omitted. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=2 --aidiff=hard,standard --follow=ai1 --run=10800 --tiertimes --goaltrace=trade_guard` | Trade ships in war: each "trade guard ... turns back" line is a ship that saw an enemy warship and went back to port; "desperate, escort N" is one that waited too long and sailed anyway. Run only one such game at a time: watch its memory, it should stay near 2 GB. |
| `G -- --map=random:6:150:50:70:70:30 --seed=6 --ai=2 --aidiff=hard,hard --run=7200 --tiertimes --aitrace=300 --goaltrace=mission_recovery --saveto=/tmp/ai-voyages.json` | During the war, `mission recovery` lines show civilian missions whose ship stopped or changed course in combat. The original mission resumes as soon as the attack or flight ends. |


## Domestic trade after ship losses

| Command | Expected result |
| --- | --- |
| `G -- --map=random:6:150:50:70:70:30 --seed=3 --ai=2 --aidiff=hard,hard --nopirate --notrader --run=7200 --tiertimes --aitrace=300 --saveto=/tmp/ai-food-delivery.json` | Both players import food from their feeder settlements. Lost and cancelled voyages no longer count as incoming ships, and deliveries prioritize depleted household goods over bricks. The previously declining first AI keeps its merchant houses and recovers after shortages. |

## Small villages and iron settlements

Run two Hard opponents on the same random map and game seed, with an idle human.
For the paired comparison use seeds 11, 23, 3 and 6. Run each once with the pirate
and Free Trader, once with `--nopirate --notrader`. Seed 11 with the pirate and no
Free Trader is the original small-village reproduction.

```sh
nice -n 19 G --headless -- --map=random:11:150:50:70:70:30 --seed=11 --ai=2 --aidiff=hard,hard --notrader --run=7200 --tiertimes --aitrace=600 --saveto=/tmp/small-village.json
```

Replace `G` with the actual Godot executable and `--path .` as above, or use the
Linux release executable. A completed village with fewer houses than the next
empire-wide tier threshold can supply another settlement. If the empire cannot
make tools from local deposits, it reserves cargo for an ore settlement and
prioritizes the tool chain when Settlers unlock it. If a Hard player loses its
last ship, a smaller village with the materials for a boat builder and a new
ship can build the replacement even below the usual 16-house limit. Seed 3
reproduces this with both the pirate and Free Trader enabled. The traces show
the founding and later population, tier and production changes.

## Minimap buttons from the UH models (art/hud-originals)

| Try | What it shows |
| --- | --- |
| see art/hud-originals/README.md (render_originals.py in Blender 2.79, then place.py) | Re-renders build, captain's log, compass, rotate, speed and zoom from dauerflucher's .blend files at 2x. |
| `PYTHONPATH=art/hud-originals python3 art/hud-originals/redraw_gimp.py --xcf ../unknown-horizons/external/uh-gfx/eoc/gui/icons/minimap --uh ../unknown-horizons --out art/hud-originals` | Draws the dove and pickaxe at 2x from their GIMP sources; layers in art/hud-originals/sources/*.ora. Then convert_uh + --import. |
| `../unknown-horizons/external/blender-2.79b-linux-glibc219-x86_64/blender -b --factory-startup --python art/hud-originals/models.py -- --gfx ../unknown-horizons/external/uh-gfx/dauerflucher/gui --out /tmp/renders` then `python3 art/hud-originals/place.py --renders /tmp/renders --uh ../unknown-horizons --out art/hud-originals --icon tear --icon diplomacy` | The 3D pickaxe and dove for the minimap (see art/hud-originals/README.md). |
| `build-ui-scale/linux/ToTheUnknown.x86_64`, interface size 150 % | The minimap's buttons as UH's, sharp; the pickaxe and the dove in 3D. |
| `../unknown-horizons/external/blender-4.5.16-linux-x64/blender -b --factory-startup --python art/hud-originals/dove.py -- art/hud-originals/models/white-dove.glb art/hud-originals/models/flying-bird.glb /tmp/renders/dove` then `python3 art/hud-originals/place.py --renders /tmp/renders --uh ../unknown-horizons --out art/hud-originals --icon diplomacy` | Render the flying dove with both wings raised and derive its normal and hover icons. |
| `uv run --no-project --with resvg-py --with pillow --with numpy python art/hud-kaschte/export.py --svg ../unknown-horizons/external/uh-gfx/kaschte/icons --uh ../unknown-horizons --out art/hud-kaschte` | Exports the round message/glass buttons, build menu button frame, resource bar slots and city name bar at 2x from kaschte's original SVGs; then convert_uh + export and look at the top bar and minimap at 150 %. |

## Original goods source models

`python3 art/resource-icon-reconstructions/render_originals.py --icon 014 --icon 021 --icon 026` regenerates the light grey mask, the shovel leaning into the cart and the medium grey ingots. The 29 approved source renders are now the selected versions.


## AI combinations (exported Linux build)

| Command | Expected result / review |
| --- | --- |
| `build-ui-scale/linux/ToTheUnknown.x86_64 --headless -- --map=random:6:150:50:70:70:30 --seed=6 --ai=2 --aidiff=hard,hard --run=7200 --tiertimes --aitrace=300 --saveto=/tmp/ai-matrix.json` | Run one game at a time; repeat with `--nopirate`, `--notrader`, and both. With the Free Trader both Hard AI players reach Merchants; without it the reviewed build stalls at Pioneers, 49 inhabitants, no tools. |

## Village fixes (branch village-fixes)

| Command | Expected result / review |
| --- | --- |
| `build-village-fixes/linux/ToTheUnknown.x86_64`, a town with tents, turn the map (rotate buttons) | The campfire burns in its fire pit in all four views; half the kinds of tent (three of six) have a burning fire. |
| same, let a house lack a good of the tier below for six months | The message names the goods ("they lacked Food, ..."); a click on its icon or its text moves to the house and opens its panel. In German: "Ihnen fehlte: ...". |
| `blender-2.79b/blender -b <tent.blend> --python art/sailor-tents/render_tents.py -- --set as_tent1 --out art/sailor-tents` | Re-renders a tent with fire (see art/sailor-tents/README.md), then convert_uh + import + export. |
| `build-ui-scale/linux/ToTheUnknown.x86_64`, select a house, right click on a good under "Needed resources" | The good's card: which tiers need it, the buildings that make it with their inputs (meat: butchery, farm, pigsty and cattle run); a grey building is for a later tier, a click on an available one starts building it. Also from the goods icons of the "moved down" message. |
| `build-ui-scale/linux/ToTheUnknown.x86_64`, look at the top bar and a house's needed goods | Food shows as a clay bowl of stew, meat stays the ham with sausages. |
| `build-ui-scale/linux/ToTheUnknown.x86_64`, new game without the free trader and without AI, spend tools | At 16 tools or fewer a message: only a toolmaker makes tools, his chain takes 12; below 12 (no toolmaker) a "Game over" window says why. With AI players: a message to buy tools at their warehouse instead. |
| `build-ui-scale/linux/ToTheUnknown.x86_64`, build a cattle run and a chicken run, open the build menu tabs | Cows clearly larger than hens, legs visible over the grass; Pioneers tab: row "Animals" (pasture, chicken run), Settlers: cattle run, Citizens: pigsty. |

## Fixes after the ui-scale review (branch ui-scale-fixes)

| Try | Expected |
| --- | --- |
| `build-ui-scale/linux/ToTheUnknown.x86_64`, window 1920x1080, in a game Settings → Interface size 150 % | The minimap buttons, top bar and city bar turn sharp at once (no restart); Citizens/Merchants build menu tab fits the window and scrolls with the wheel (thin brown bar). |
| same, Settings open, change the resolution from 1280x800 to 1920x1080 | 150 % becomes selectable without reopening the settings. |
| right click on Tools under a house's needed goods | "Toolmaker: boards, charcoal and iron ingots → tools"; smeltery "iron ore and charcoal". German "und". |
| no free trader: build the toolmaker first, then spend the tools | The warning and "Game over" still come (the mine, burner and smeltery still count). |
| `build-ui-scale/linux/ToTheUnknown.x86_64`, no free trader, no AI: toolmaker with boards, charcoal and ingots in stock, mine missing, spend the warehouse's tools below the mine's need | No "Game over" while the toolmaker can still make the tools; it comes only when neither the stock nor what is being made can cover the chain. |

## Fixes of the review above (in ui-scale since 0be7bad)

(trade-rename.gd: wheel + scrolled click at 150 %; toolwatch-production.gd: `can_recover` and two
cases that must still end the game; community.gd: German).

| Try | Expected |
| --- | --- |
| no free trader: toolmaker missing, 2 tools left, ingots + charcoal + boards in stock, mine torn down | No "Game over"; build the toolmaker, it makes the tools for the mine. With 1 tool, or no ingots and no mine, "Game over" still comes. |
| a big town's warehouse, ship's Trade tab, interface 150 % in 1920x1080 (rename the town to a long name too) | The goods scroll (thin brown bar, mouse wheel), whole rows, the panel stays on the screen; a click on bread loads it. At 100 % no bar. |
| right click on Community in a house panel | "Handed out by: Main Square: the houses within its reach get it", the square's button builds it. German too. |

## Fixes of the second UI-scale review (ui-scale b213d77..5af4c22)


| Try | Expected |
| --- | --- |
| Destroy tool on, then a click on a "moved down" message | The house is selected and the tool is off: the next map click tears nothing. |
| An older "moved down" message (text gone): hover its icon, move to a goods icon, right click | The text stays while the mouse is on the icon, the text or a good; the good's card opens. |
| Click the houses, stalls and roofs of a main square (also the upper parts) | The main square is selected. |
| Tutorial 2 at 1024x768, "A trade route": open the route window | The window is smaller, right of the task card; all steps of the card readable. |

## AI with iron on a small map, no free trader (fix 4156170)

| Command | What to see |
| --- | --- |
| `G --headless -- --map=random:3:100:70:70:30:20 --seed=3 --ai=2 --aidiff=hard,hard --nopirate --notrader --run=5400 --tiertimes --aitrace=600` | ai2 (both iron islands) has 12 houses on its small start island, builds mine, charcoal burner, smeltery and toolmaker and reaches about 50 tools and 55-64 people at minute 80 (before: 16 people, 0 tools). ai1 has no iron of its own and stays at about 60 people. |
| same with `--aidiff=easy,easy` | Both Easy players reach the Settlers with about 60 people (before: 60 and 17). |
| same map with the trader, `--aidiff=hard,easy` and without `--notrader` | The Easy player reaches 64 people (before: 6, a village with room for 3 tents). |
| New game window, Random map, Free Trader off, at least one AI player | The note under World says that AI players with no iron stay small and the easier levels may stop growing. |

## Hover, pressed and greyed versions made from HD pictures (branch gui-variants)

| Command | What to see |
| --- | --- |
| `uv run --no-project --with pillow python tools/gui_variants.py check ../unknown-horizons` | Every version of the fork's GUI (`_h`, `_a`, `_d`, `_bw`, `greyscale/`) with "make" or "keep", the error and the model (same, tone, underlay). Pressed tab icons (`_d`, moved by a pixel) are kept. |
| same with `--only=<list of paths> --sheet=<out.png>` | Each made version beside the fork's, made from the fork's picture scaled to 2x: the two should look alike. |
| `tools/convert_uh.py` | No change in gen/gui today (the drawn HD pictures already have their versions drawn); once a picture such as a tab icon is drawn at 2x, its versions in gen/gui-pictures are made from it. |

## Unexplored map (branch unexplored-map, step 1: what is known, not drawn yet)

| Command | What to see |
| --- | --- |
| `G --headless --script <explore_probe.gd> -- --map=random:3:150:50:70:70:30 --seed=3 --hidden --ai=1 --nopirate` | About 350 cells known at the start (the circle round the ship), about 1900 after the ship sailed for three minutes; saved and loaded the same; the AI player sees everything. |
| `G --headless --quit-after 5 -- --autotest=300 --hidden` | The test village as without `--hidden` (the warehouse uncovers its range). |
| `G -- --map=random:3:150:50:70:70:30 --seed=3 --hidden --ai=1` (`--fog=blue` default, `black` or `paper`) | Dark sea blue everywhere except round the ship, a soft wandering edge; sailing uncovers the sea, the islands and their trees; ships and buildings in the dark are not seen. |
| same, look at the minimap and open a ship's trade route window | Only the seen part of the map, the rest dark; ships, warehouses, the trader and the pirate only where seen; a click on an unseen settlement in the route window adds nothing. |
| same, try to build where it is dark (e.g. a warehouse from the ship at an unseen coast) | Not allowed; no messages about places not seen yet. |
| Main menu, Singleplayer, Random map: tick "Unexplored map", start | The ship starts a few cells off a good island (land in sight at once); the tick stays for the next game. Scenarios and tutorials stay fully visible. |
| Multiplayer, host a new game with "Unexplored map", a second computer joins | Each player sees only his own discoveries; the two computers stay in step (a 0.3 game cannot join: network version 5). |
| Unexplored map with AI players: found your settlement quickly, then once wait without founding | The AIs found theirs right after yours; without yours they start after about two minutes (each a little later). |
| same, build a lookout at the coast | It uncovers a circle of 20 cells round it (other buildings 4 cells or their range). |
| same, look at the minimap | What is not seen yet is yellowed old paper with irregular stains (no lines) and a brown rim at the seen part; the main map stays dark blue. |
| New game window, Random map or Free play, tick "Unexplored map" | The map preview turns to old paper "Unexplored"; a click on it shows the map; untick and tick again: hidden again. |
## Building card (branch building-card)

| Command | What to see |
|---|---|
| `G -- --quickstart` | Build menu: the tooltip ends "Right click: what it makes and needs"; a right click opens the card: makes and takes a minute, about how many buildings feed it (weaver: 2.5 pastures of a farm), about how many houses it supplies, its range. A building button on the card starts building it. |
| same, build a weaver and click it | A click on the name at the top of its panel opens the same card. |
| same with `--lang=de` | The card in German. |
| same, right click on the farm in the build menu | About 8 fields fit around it (at most 10), and the example: 8 pastures give about 16 wool a minute, enough for about 3 weavers. |
| `G -- --quickstart`, press P | The map dims, "Paused" and "P: continue" in the middle; panels and the minimap still work. P again: gone. The pause menu (Esc) alone shows no "Paused". |
| same, right click on the tent | Per tier: most inhabitants and the goods they want; a right click on a good opens its card. Warehouse, main square, tower: what it does and its range. |
| Press P, save, load the save | The game comes back paused with "Paused" shown; P goes on. |
## Easy without the Free Trader, and peaceful (branch easy-ai-no-trader)

| Command | What to see |
|---|---|
| `G -- --map=random:11:150:50:70:70:30 --seed=11 --ai=2 --run=7200 --tiertimes --notrader --nopirate --aidiff=easy,easy` | Both Easy AIs first settle where iron and clay are, never declare war; about 640 people together at 110 min (263 before). |
| New game window, the AI difficulty's tooltip | Says Easy and Very easy never start a war and fight back when attacked (also in German). |
## Sharp mouse cursors (branch sd-gui)

| Command | What to see |
|---|---|
| `uv run --no-project --with pillow python3 art/cursors/make.py --compare /tmp/cursors` | Draws the arrow, the tearing arrow with the bomb and the text cursor at 2x; the sheet shows the fork's, the new at 1x and at 2x. Then convert_uh + --import. |
| Settings, interface size 150 % / 200 %, then the map, the tear tool, a text field | The cursors sharp, not blocky. Change the size twice: a warship's attack cursor keeps its size (it grew each time before). |

## Main square turns, level-up message, last build-menu icons

| Try | Expect |
|---|---|
| `G`, the view over a main square, turned left and back (or right and back) many times | The square's roofs, stalls and pole stay their size and in place (a band of the square hidden in one view and shown again in the next used to grow twice as big each time, a huge blurred roof over the screen, and the square's front looked broken under the houses). Check: `G -- --settled --zoom=1 --squaretest=as_mainsquare_timberframed0:225 --turns=-1,1,-1,1,-1,1 --shot=/tmp/t.png` (`--turns`: the view turned before the shot, -1 left, 1 right). |
| `G`, a house moves up to a new tier | The message names the tier with its number: "Your inhabitants are now Pioneers (level 2)." (German "Eure Einwohner sind jetzt Pioniere (Stufe 2).") |
| `G`, Build menu: hunter, potato field, farm, sugar cane field, tobacconist, herbary, doctor, alvearies, pastry shop, public bath | Their icons drawn anew at 2x as the rest (deer head, potatoes, hoe, sugar cane, cigar, herbs with the medicine box, staff of Asclepius, honeycombs, cake, the bath's pool corner). |

## The pioneers' house with the well on its tiles (art/pioneer-hut2)

| Command | What to see |
| --- | --- |
| `G -- --nopirate --settled "--place=tent@~60,20@45@as_hut2" --select=tent --at=60,20 --zoom=2 --shot=/tmp/h.png` (add `--turns=1`, `1,1`, `1,1,1` for the other views) | The house with two roofs and the stone well stands in the middle of its dark 2x2 square in every view, the well inside the square; before it stood on the back half, the well outside. |
| `G`, a pioneer town, turn the view | That house no longer seems to move toward the main square or the road behind it. |

## The settlers' two-storey house (art/settler-house3)

| Command | What to see |
| --- | --- |
| `G -- --nopirate --settled "--place=tent@~60,20@45@as_house3;tent@~63,20@45@as_house1;tent@~66,20@45@as_house0" --at=63,20 --zoom=2 --shot=/tmp/h3.png` (`--turns=1` etc. for the other views) | The new house (white plaster, dark timbers, thatch, chimney) beside two settlers' houses: a little bigger, on its tiles like them. |
| `G`, a town that reaches the settlers | About one settlers' house in seven is the two-storey one. |

## Review fixes on the unexplored map

| Command | What to see |
| --- | --- |
| `G -- --map=random:3:150:50:70:70:30 --seed=3 --hidden`, right-click with the ship on land in the dark or outside the map | The message that the ship cannot go there (before: no message, the ship just stayed). |
| Multiplayer with "Unexplored map": host, save and load (or a resync), then a second computer joins | The new player's ship starts by another island than the host's. |

## A small pioneers' hut (art/pioneer-huts)

| Command | What to see |
| --- | --- |
| `G`, a town that reaches the pioneers, turn the view | Four kinds of huts: besides the three, a small one with light straw-coloured shingles. |

## Short hitches in the slow frame log

| Command | What to see |
| --- | --- |
| `build-next/linux/ToTheUnknown.x86_64 -- --slowms=25`, Settings: Show FPS on, scroll the map (mouse at the edge, W/A/S/D) for a minute | `~/.local/share/to-the-unknown/perf/slow-frames.log` (a build of a checkout with notes/: its perf/) has a line for every frame of 25 ms or more (at most 5 a second), what took its time: simulation, rest of game, scripts drawing, render. The header says "frames from 25 ms". |


## Scroll hitches on a big map (top bar fix)
Load a big game (many trees), turn on Show FPS, scroll with the mouse at the edge and WASD.
Compare the log: `~/.local/share/to-the-unknown/perf/slow-frames.log` (start with `--slowms=25`).

## Long calls in the slow frame log
Start with `-- --slowms=25`, turn on Show FPS. Under a slow frame the log now has
`long call <name> <ms>: <what it was about>; parts: ...` for every simulation call over 15 ms
(a computer player's tick with its parts, a building's finished production with its listeners)
and `atlas pages loaded: ...` when pictures were loaded in that frame.

## Save question before loading
Play a little, Esc, Load, pick a game: a question asks to save first (Save and load / Load
without saving / ✕ back). Right after saving or loading, Load loads at once.

## What the player did in a slow frame
Start with `-- --slowms=25`, Show FPS on. Under each slow frame: `view: zoom, zooming,
scrolling, at, sprites in view, placing, selected, panel` and `drawing and the view's other
work: ground drawn ms, fog ms, minimap ms ...` (parts over 1 ms).

## Saving when leaving the game
Save under a name (Esc, Save), then Esc, Cancel game / Load / close the window: no question.
Play on a little and do it again: the question; ✓ opens the save dialog with your game
chosen, ✓ saves over it at once and then leaves or loads; ✕ in the dialog goes back to the game.
A game never saved under a name gets a dated name to confirm.

## Paused building and low productivity
Pause a working building (its tab, the line's button): the ZZZ is white with a dark outline.
Switch it on again: no exclamation mark for 15 s, nor for the paused time afterwards.

## Save question and field names
Save the game, close the menu and quit within a minute without giving an order: no question.
Build or give any order after saving, or wait over a minute: quitting asks again.
Hover a field (sugar, corn, potato, ...): its name shows next to the mouse; nothing under fog.

## Tavern panel
Select a tavern: its panel says what the yellow area and the green houses mean; one with no
storage tent, warehouse or distillery in its yellow area says so in red.
A tavern that has mostly lacked liquor shows the "!" above it (hover: very low productivity),
a switched-off one the ZZZ; a tavern whose drinks wait for guests shows nothing.

## Main menu: the ship's wheel (branch testing)
Start the game: the menu is the column as before; "Old menu" at the bottom left switches to
the old ship's wheel (remembered on the next start), "New menu" back. Move the mouse over each button (and its
label): its icon turns to colour and glows, the wheel turns a little toward buttons on the
left or right. "Continue" sits in the hub (only with a save). Try several window sizes.

## Slow frame log: head and saving
Turn on Show FPS and load a game: under the `==` line of the log three lines say the game's
version, system, renderer, driver, cores; window, screen, interface scale, vsync, frame limit;
map, size, tick, buildings, trees, units, ships, computer players and how long loading took.
Quicksave (F5) or wait for the autosave: that slow frame's last lines say `quicksave N ms` /
`autosave N ms`.

## Goods made and used a minute
Load a game, play a minute or two. Hover a good in the top bar: under its name "made N a
minute, used M". Warehouse, the account tab's emblem (production overview): beside each
good what it made so far and made / used a minute (red when used faster than made).

## More trade slots at higher tiers
Warehouse, Buy/Sell tab: 3 slots for sailors to settlers, 4 when the first citizens move in,
5 with merchants (a second row). They stay when houses fall back.

## Citizens' houses with corner stones
A game with citizens: as_stonehouse11-14 among their houses (squared lighter corner stones;
slate/stone, limewash with clay roof, sandstone with curved tiles).

## The doctor works all the time
A settlers' game with a doctor: its production tab shows a second line (medical herbs, 2 min)
that runs without a plague. The black death breaks out about 3x more rarely in houses a doctor
with herbs reaches, 2x more often in houses no doctor reaches.

## Storages take the farms' and workshops' goods
A game with a farm growing grain or spices: its corn and spices go to the warehouse/storage
too (Settlement inventory), and the windmill takes corn from a storage in its reach when no
farm is near it. Workshops still fetch straight from a maker in their reach.

## The village school from the settlers on (art/village-school)

| Command | What to look for |
|---|---|
| `G -- --nopirate --settled "--place=villageschool@~60,20@45@as_school1;villageschool@~64,20@45@as_school0;tent@~68,20@45@as_house3" --at=64,20 --zoom=2 --shot=/tmp/school.png` (`--turns=1` etc. for the other views) | The long yellow schoolhouse with its board roof and bell cote, its yard with swing and barrel in front, beside the pioneers' school and a settlers' house: on its tiles like them. In a game: a school built by pioneers takes this look when the settlement reaches the settlers. |

## Pavilion candles, fields without a farm, shared fish grounds

| Command | What to look for |
|---|---|
| A game at the merchants with no pastry shop | The pavilions show the "!" (hover: no candles, half the faith); build alvearies by a farm and a pastry shop: the pavilion's carrier fetches candles from the warehouse and the "!" goes. Before the merchants nothing changes. |
| Build a field far from any farm and wait a minute | The field shows the "!" (hover: no farm reaches it). |
| Click a fisherman next to another | Its panel says in red how many of its fish grounds the other one fishes too. |

## Loading with unsaved play, pastry shop panel, goods in the top bar

| Try | Expect |
|---|---|
| Save under a name, play on, Load the same game, choose Save and keep the name | "This is the game you are loading. Save under another name."; the saved game stays as it was |
| Play on after a quicksave, press F9 | The question whether to save first, as with Load in the menu |
| Select a pastry shop with a warehouse or farms in range | Its three lines (confectionery from cocoa or grapes, sugar and candles from honeycombs) |
| Top bar, click a slot to add a good | Candles, confectionery, corn, hops and the like can be chosen too |
| Top bar, add goods till the row reaches the minimap | No empty slot any more (about 24 goods on a 1600 wide window, 17 on 1280); a narrower window shows the first ones only, a wider one all again |
| Pastry shop with alvearies: pause the honeycomb → sugar line | Every honeycomb becomes a candle (one every 30 s); with both lines on, a honeycomb every 15 s as before, half to sugar, half to candles |
| Pastry shop with one alvearies field, both honeycomb lines on | Sugar and candles in turn (in 10 minutes about 20 sugar and 10 candles), not all to sugar |
| `G --headless --path . -- --map=random:6:150:50:70:70:30 --seed=6 --ai=2 --aidiff=hard,hard --run=7200 --tiertimes --airunlog=notes/ai-runs.md` | A table appended to notes/ai-runs.md: date, commit, map, then every 10 minutes each AI's tier, people and gold |

## Plague message, stalls, new track

| Try | Expect |
|---|---|
| A settlers' house hit by the black death (`G -- --autotest=1 --plague=nodoctor` at the settlers tier, or in a game) | When the skull is gone and too few are left, the house moves down with the message "the Black Death left too few of them in their house"; a house with too few people for another reason: "too few of them were left in their house" (one message a month) |
| Select a frigate and scroll over a big town | No stalls of a fifth of a second as new buildings come into view |
| Build storage tents in a big game (or watch an AI build them) | No short stall at each tent |
| Music options | "Never Go Full Bard" among the tracks |
| A pirate attacks one of your ships far from the view | No battle music; click the message and watch the fight: it starts, and fades out about 8 s after the last shot |
| Leave a game for the main menu while an in-game track plays | The menu's theme fades in, as when the game starts |
| At war with a computer player (Standard or Hard), attack one of its frigates near its other idle frigates | They come to help; a lone frigate beside its idle fellows no longer flees from an even fight |
| Hover a house's needed Get Together (or faith, education, hygiene) | The tooltip names the building that provides it ("Provided by: Tavern") |
| Watch a house's "Needed resources" for a minute | A good shows only after the house has waited 30 s for it, not each time a carrier is on its way |
| Build a defense tower, then try another close to it | Within 12 tiles (centre to centre) of your own tower it cannot be placed; the build menu's tooltip says so. Each tower costs 25 gold a month |
| Select your defense tower, press its switch | "Switched off: it does not fire." and running costs 5 instead of 25; enemy warships pass unharmed; switch on again: it fires |
| Build a tavern beside a house that lacked get-together | The tavern icon leaves the house's needs as soon as a resident sets out for it (not only when back) |
| A big game with the autosave every minute (options), watch the slow-frame log | The autosave frame is shorter (the file is written on a thread); the "Autosave" message comes when it is done; the newest autosave loads |
| `--map=random:6:150:50:70:70:30 --seed=3 --ai=2 --aidiff=hard,standard --follow=ai1 --run=10800 --tiertimes` | Standard's full village grows a new section on free land of its island (about 1100 people at minute 170, was about 530) |
| A trade route that unloads at a warehouse already full of that good (e.g. 30 tools in a lone warehouse) | The ship's panel and the logbook's ship list say "The storage in X is full: no room for tools." (de: "Das Lager in X ist voll: kein Platz für Werkzeuge.") |
| `G -- --loadfrom=/abs/save.json --unpaidtest=600` (headless) | Gold 0 and lowest taxes: at the first month it cannot pay, towers and production stop (`stopped {...}`, message BUILDINGS_UNPAID), then one starts again each month while the balance stays even (BUILDING_PAID_AGAIN); taxes up at half time: all start again, one a month. |
| Any game: spend the gold down with a negative balance | Messages at about 10 and 2 months of gold left; at 0 the towers and the production you need least stop with the turning money sack with a red cross over them (tooltip: stopped, gold does not cover its running costs); food and needs that run low keep going. Switching one on yourself takes it out of the rule. |
| `build-next/linux/ToTheUnknown.x86_64 -- --loadfrom=/abs/super.json --gold=0 --tax=0.5` (the balance falls below 0 only after about 25 s, as the houses pay at the new rate; the first stop about a minute in) | The no-gold rule in the game: warnings, stop message, money sack icons, buildings back one a month after taxes up. |
| `build-next/linux/ToTheUnknown.x86_64 -- --map=triple --quickstart --nopirate --routetest=0` | The huker's route unloads tools at St. Kitts (28 of 30): soon its panel says the storage is full. |

## Citizens' houses, stone below and timber above
A game with citizens: as_stonehouse15-18 among their houses (stone ground floor, timber frame
with white or ochre plaster above; 16 and 18 with corner stones), as often as each other look.
| New game window (random map or free play), first time after updating | "Unexplored map" is ticked, also if it was off before; untick it, close the game, open it again: it stays off. |

## Why a computer player does not found (tests, headless)
| Try | Expect |
|---|---|
| `G --headless -- --map=quattro --seed=40 --ai=4 --aidiff=hard,standard,easy,very_easy --follow=ai1 --run=3600 --tiertimes --aitrace=600 --aiwhy` | Under each "aitrace" line an "aiwhy" line: per settlement its houses, those still to build, whether it found no room to grow and may supply a new village; whether the AI wants another village; why the founder did not found since the last line (AI ticks per reason, e.g. "trade ships busy", "no island", "lacks goods"); each island as free land/value (* ours, clay, iron). Standard, Easy and Very easy show "first island delay" at the start, Hard does not. |

## Fixes of the review before 0.4
| Try | Expect |
|---|---|
| `G -- --map=quattro --seed=81 --settled`, open the build menu (both orders: the button with the squares), and a farm's "Related buildings" once citizens live in town | No spice field, blender or cocoa field; one row of the citizens' fields. A town of an older save keeps those it has. |
| `G -- --map=random:75:150:50:70:70:30 --seed=75 --hidden`, found a town by a mountain or clay deposit | None of the town's own land stays dark, a mine can be built on a deposit that only partly lies in the warehouse's range. |
| In such a town pick a defense tower and point near another tower, then any building in the dark | "At least 12 tiles from your other towers.", "This place is still unexplored." |
| Right-click the doctor, the pavilion and the fire station in the build menu | The herbs and the candles they take a minute; the fire station says nothing of fields. |
| Send two ships onto a third that lies still | They end beside it, a tile clear of each other. |
| A pavilion out of reach of any storage, before merchants live in town | No sign that candles are missing. |

## How a computer runs the game (for the requirements in the README)

Two saves (local, `notes/benchmark/`: `big-town.json`: a late game, 1068 buildings, 3 computer players; `new-game.json`: an empty map)
into the game's `saves` folder (`%APPDATA%\to-the-unknown\saves`, `~/.local/share/to-the-unknown/saves`). Settings, Graphics: Show FPS on.
Load each, a minute at rest, a minute of scrolling with W/A/S/D. The result: `perf/slow-frames.log` beside `saves` (computer, FPS every 10 s).
