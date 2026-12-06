# Roadmap: what to change after the 1:1 port

The port follows our fork (To The Unknown); since 2026-11-30 (user) bugs and illogical things are
fixed at once, it need not be a 1:1 copy. Larger questions come here. Until then: what looks illogical, broken or
unfinished - in the fork's own design or in the port - is written down here instead of
being changed on the way. Each entry is marked:

- **[fork]** the fork's design does not make sense or is unfinished (the port copies it);
- **[fork bug]** a bug of the fork (the port fixes it only where noted);
- **[port]** the port lacks it or does it differently;
- **[idea]** an improvement nobody has asked for yet.

Last full review: 2026-11-22.

## One repository (user, 2026-12-06): to be done once

The game uses only data from the art fork anaisoob/to-the-unknown-art (submodule uh/): content/gfx
(about 965 MB in git), audio (66 MB), gui images and fonts (60 MB), maps, scenarios, game.sql,
objects yaml, po/. The fork is frozen (FIFE abandoned). Move it here once:
1. Copy only what tools/convert_uh.py, convert_lang.py and reconvert.sh read (no FIFE code, no
   unused SD originals) into this repo; this repo grows from about 100 MB to about 1.2 GB (no file
   over 100 MB; push in two or three parts).
2. The tools read it here instead of uh/ or ../unknown-horizons; remove the submodule.
3. Check: gen/ byte for byte the same as before; a build from a fresh clone; LICENSE, licenses/,
   AUTHORS and doc/art-sources.md (who made and changed which art, CC-BY-SA) come along.
4. Move external/ (Blender, source models, Godot, templates; local, not in git) out of
   ~/workspace/python/unknown-horizons, so that checkout can be deleted.
5. GitHub: archive anaisoob/to-the-unknown-art (not delete: v0.1.0 and older commits of this repo
   point to it as uh/, so their full source stays there); README points to this repo.
   anaisoob/fifengine may be deleted (nothing built from it is offered) once the art fork's CI no
   longer builds FIFE.

## Next steps (user, 2026-12-05)

- Publishing, in this order: the engine fork anaisoob/fifengine (source only, archived at
  once, no builds), the art fork anaisoob/to-the-unknown-art, then this game with release
  0.1.0. Before the game: Codex's beach, brewery and clinker signal fire, merge hd-buildings,
  the uh/ submodule, a build from a clean clone without local_art.json (the cart trial uses
  Martin Geiger's figure).
- People and workers stay SD (the fork's shipped sprites) until Martin Geiger answers. About
  2026-12-13 a short reminder, and a question in the Unknown Horizons community. Meanwhile a
  trial carrier from a CC0 figure beside the old one; with no answer by the new year, people
  are made from free models. Inken's models (carrier, hunter) have no licence either.
  2026-12-05: Codex made all 16 people sets from Quaternius' CC0 models; they are tried in
  the local builds (local_art.json) and the user wants to keep them for 0.1.0 (the carrier
  gets his load in his arms, the cart a CC0 puller). After 0.1.0 (user, 2026-12-05): one
  trial figure (a pioneer) from MakeHuman / MPFB2 with free clothes and a walk from the CMU
  motion capture database, beside the Quaternius one and the SD one; if it is better, all
  people are redone so, step by step. Realistic people would fit the buildings better than
  the stylized Quaternius figures, and each tier could have its own faces and clothes.
  Before starting, check every licence (MakeHuman output and system assets CC0, community
  clothes one by one, CMU's terms); no Mixamo (not a free licence), nothing NC or ND.
  Checked 2026-12-05: MakeHuman/MPFB2 core assets CC0 (static.makehumancommunity.org/about/
  license.html); the old asset repository and forums are offline, its checked assets are in
  the asset packs (static.makehumancommunity.org/assets/assetpacks.html, licence per item).
  Period clothes there are few: CC0 viking tunic/pants/boots (RehmanPolanski, suits02), monk
  robes (Donitz, suits02), wool pants, bodice top, bodice dress, long full and tiered skirts,
  ankle boots (MargaretToigo), newsboy cap (jujube); CC-BY medieval dress + medieval boots
  (punkduck), ladies' apron, peasant blouse, maid bonnet, flat cap, felt shoes (Elvaerwyn),
  tunic and sash (DredNicolson). No coats, waistcoats or tricorns: those would be modelled
  by us. CMU mocap: free also in sold products, the data itself not to be resold; keep it in
  external/, cite it.
- Backup of the model sources (external/uh-gfx, external/polyhaven, about 5.5 GB): the user
  picks the place (external disk or cloud); doc/art-sources.md in the fork has the checksums.
- Internet play: test on two computers. Speed at 20x with three AIs and the AI's hitches
  (below).

## Next (user, 2026-11-22)

- Done 2026-11-22: the selected ship has a pulsing ring on the minimap and, off screen,
  an arrow at the screen's edge (the port's own); check boxes have a frame (light theme);
  the first second of a new game runs during the loading screen (no start stutter).
  [idea] A click on the arrow could centre the view on the ship.
- [port] Speed at 20x (from the user's slow frame log, RTX 4050, 2026-11-22): at 20x the
  AI ticks every 0.1 s and one tick costs 50-180 ms (once 624 ms) - the main stutter;
  every few frames ~30 ms go to scripts drawing (something big is redrawn when buildings
  change). Normal speed is smooth.
  Done 2026-11-25 (seed-6 AI map, 60 min, headless): sim.by_kind index for the AI's
  own_buildings (AI tick avg 23 -> 10 ms, same decisions); forest litter and roads drawn
  in depth bands, a change redraws one band (scripts drawing in slow frames avg 9 ->
  4 ms, max 25 -> 10 ms under xvfb); fish lookup as the fork's indexer, kept for good
  (FoodGoal 22 -> 7 ms; AI tick max 56 -> 41 ms). Left: single AI builds still cost
  20-40 ms (BoardsGoal/SignalFire/Textile spot evaluation), carriers' arrivals ("walking"
  10 ms for ~70 steps includes their next job search); AStarGrid2D for sea paths (user:
  later, with this work). An AI tick cannot be spread over frames without changing its
  decisions (the fork runs it at once).
- [port] The AI's tick (user's log 2026-11-28: 150-300 ms hitches every 2 s at normal
  speed). Done the same day: build_best evaluates spots only once the goods are there
  (as the fork; a brickyard's 37 ms were spent also when it could not pay), sim.is_storage
  no longer str()s the storage dictionary (also faster for the sim's own job searches),
  sim.warehouses() from the kind index, the AI ship's approach to a warehouse is an A*
  towards the circle (sea_path_near; was a search through the whole sea, 42 -> 7 ms),
  lumberjack evaluation without arrays per spot. Average tick over 2 h: development map
  34 -> 10 ms, seed-6 28.6 -> 11.6 ms; longest 420 -> ~100 ms. Left: rare 40-70 ms
  evaluations of every spot (enlarge collector area, a farm, lumberjack, brickyard,
  tower, a feeder island's warehouse spots) and ~6 ms of goal updates each tick.
- [port] 20x, 2026-11-29 (user's log: 3 AIs, about 20 FPS, 90 ticks/s of 320): three quarters
  of the time was the simulation, a quarter the AI. Same results, less time (headless, 300 s
  from minute 75 of random 23, 3 AIs): 21.9 -> 14.0 s; the first 50 min of random 11 with a war
  114.5 -> 79.4 s, the saved simulation identical (only the random tree images differ, as between
  two runs of the old version). Job searches (goods and colleagues counted once, sort keys once,
  paths kept per island and kind of way), a cannon ball looks only at buildings near it, the AI's
  balance without nature, its caches per island. View: status icons only on screen (4.4 ms each
  time before), the top bar 10 times a second, wakes. Left: AI builds of 50-80 ms, job searches
  that find nothing (85 %), walking. Measure: --report=300 --simprof --reportsave=PATH.
- [port] 2026-11-29 (user): a new trade offer starts at 5t more than there are (buying) or 5t
  fewer (selling), not at 0t (tabs._trade_start). Linux builds carry to-the-unknown.desktop,
  which asks the desktop for the stronger graphics card.
- [idea] 2026-11-29, user's questions, not decided: settlement parts not joined by
  roads share one storage (as in the fork; only a hint since); a number of inhabitants as a condition for a tier.
- [port] Hitches of 140-350 ms outside the simulation in the user's log of 2026-11-29 17:49-17:59
  (3x, "rest of game"): not looked into; perhaps the first use of an atlas page (the old
  lossless pages are unpacked then, BC7 ones are not).
- [port] DONE 2026-11-29 (user): a storage tent of the player no road joins to the warehouse has an
  icon (the fork's "no main square") and one message a minute after it was built. Nothing else
  changes (sim.storage_warned).
- [port] DONE 2026-12-05 (user, 2026-11-29): the chicken run's animation stuttered: the hen model's walk
  carries the body forward and the render moved the hens on top, so they jumped back once a step;
  re-rendered with the walk kept in place. The animals also walk on a smooth clock of their own now.
- [port] DONE 2026-11-29 (user; not in the fork): the chicken run, a field of the farm (pioneers, 100
  gold, 1 board): an egg every 28 s, the farm makes one food of two eggs (a potato field: a potato
  every 26 s, two a food). tools/extras (yaml, icons, render_chickens.py), EXTRA_* in convert_uh.py,
  frames in external/uh-gfx/chicken/frames (96 a view, 8 s). The AI (Standard, Hard) builds potatoes
  and chickens, the sort with fewer fields first (chain._variety); Easy unchanged (identical game).
  Hard, 90 min, without -> with: seed-6 336 -> 348 people (8 runs), development 526 = 526 (it needs
  no farm food there), random 23 864 -> 845 (11 runs). Sound: tools/extras/chickens.ogg.
- [port] 2026-11-29: the minimap's corners (outside the diamond) are not clickable any more.
- [port] DONE 2026-11-29: the AI's fisher evaluator skips fish in another water body.

- [port] Audit of the part world, 2026-12-01 (audit/README.md), fixed: buildings left outside when a storage tent or
  lookout goes are torn (the player is asked first; before they stayed without an owner and cost him money); the
  storage's lost room; goods on the way home no longer lost with their source, carriers walk home instead of
  jumping; pausing stops what is being made, nothing is fetched for a paused line, icon "decommissioned"; houses
  keep the goods in use when their tier changes; animals per island and species that died out come back; a felled
  tree feeds nobody; warships keep out of shore guns by themselves; repairs only at an own warehouse; shelling
  messages per settlement, not silenced by the AI's; rubble of the AI's buildings; icons, production signs and sounds only of
  the player's buildings; monthly trade beyond 20 deals; houses and fields by dragging, tearing by dragging,
  deposits cannot be torn; trees on flowers, ruins and rubble; pastry shop works whichever line runs; a fallen
  building fades in the dust.
- [port] The nine AI games before -> after the part world (people): dev easy 465 405 526 -> 479 287 477, seed-6 easy
  359 -> 309, random 23 easy 996 -> 1037, hard 1398 -> 1170 (its gold 145000 -> 41000), seed-6 hard 547 296 639 -> 505 691 555;
  together 5631 -> 5510 (one game each: noise of that size is usual). No errors. Not looked into: random 23 hard, dev 2.
- [port] Audit of the part gui, 2026-12-01, first half (tools, keys, in-game tabs, bars, minimap): added: several things
  selected at once (rectangle, Ctrl, orders to all ships, their tab, groups Ctrl + 0..9), pipette (O), who owns the land (U; the
  fork's A scrolls here), health bars (K), show (J) and delete (Del) what is selected, coordinates (H), frames per second
  (F10), screenshot (F12; the fork's S scrolls here); what is being built in the panel; why it cannot stand here; a good
  of a line leads to its producers; the resource bar can be changed, statistics under the gold; build menu by class; minimap:
  names, rings, ships' ways; messages fold up after 7 s; new settlements of others are told. Fixed: trade button and
  trade routes also with other players' warehouses, ranges of other players' buildings no longer shown.
- [port] Rows confirmed function by function, 2026-12-01 (world, component, command, first half of gui; 1192): fixed the AI's butchery and fisher
  figures, another settlement's main square / farm, the hunter (other island, unreachable animal), the mine's entrance, the finished ship
  without free water, trails of two players, trading on the move, upgrade materials in the house tab, Enter / Esc in dialogs, the T key's
  transparency kept, hotkeys in tooltips, exchange 50 t. AI games confirm1: 5937 people (before 5510).
- [port] Gui second half, function by function, 2026-12-01: added the production overview (account tab), the partners' names in the trade
  history, a warning when a map is too small, prices in the goods to choose from, three gameplay tips, the main square's tab of a new tier at
  once. Fixed: a paused game stays paused after the menu or the logbook and gets its speed back, a map for 4-6 players set 7 AI players,
  the route window (owner's name, others' colours, closes with its ship), scores sorted, deposits tell no exact amount, the boat builder's queue
  (+N), Enter / Esc in all windows, player name and map parameters saved when leaving the window.
- [port] Saved games as in the fork, 2026-12-01: several quicksaves (number in the settings, 10), picture, how often saved and version in the
  load and save windows; a failed save keeps the old file; leaving the game while paused by the menu saves its real speed.
- [port] Frame limit in the settings, 2026-12-01 (default: the screen's refresh rate).
- [port] Scroll speed (higher: faster; instead of the fork's scroll delay) and mouse wheel zoom speed in the settings, 2026-12-01. The mouse's
  own sensitivity stays the system's.
- [port] The audit of world, component, command and messaging is done, 2026-12-01 (the last 426 noted and 172 new rows read). Added: outline of
  the selected building, trails bend by the rotation keys, a loaded ship keeps the step it is in, ship list: the owner of another's harbour and
  no enemy's. Fixed: T (see through) with a range shown. Still missing: ships around each other (4 rows), editor.
- [port] Ships keep clear of each other, 2026-12-01 (also fishing boats): around ships, waiting in narrow places, after 6 s through. The view stays on
  the map, zoom out to 0.25, broken saved games are refused with a message. Audit of util, root, engine done. AI games: 5937 -> 6045 people.
- [port] Multiplayer step 1 begun, 2026-12-02: every order of the player goes through scripts/commands.gd (a name and plain values). Eleven more
  buildings in HD (hd-buildings fef44d80d).
- [port] DONE 2026-12-01: the chickens stuttered: pictures of working buildings changed only twice a second (every one:
  pasture, pigsty, bakery ...), and the animation began anew with each good.
- [port] AGREED (user, 2026-12-01), after the gui and before multiplayer: ships do not see each other and sail through one another (the fork:
  ship_map, ShipPather with a gap of one tile, 6 s patience).

## AI players: difficulty levels (user's direction 2026-11-22)

The AI is being ported 1:1 first; the fork's AI is the yardstick
(same map, compared minute by minute). After that, three levels:

1. **Easy** - the fork's AI as it is (1:1). Its weaknesses (below) make it easy: it
   stalls on big islands and depends on the free trader.
2. **Standard** - progresses steadily but not too fast, and mirrors the player: it
   watches the player's progress (tier reached, inhabitants, settlements, ships, the
   PlayerStats score of the statistics page) and keeps itself near it, a little behind
   or ahead. Proposal: each AI tick compare its score with the player's; while it is
   ahead by more than a margin it slows down (builds less often, keeps taxes low,
   delays upgrades); while behind it gets the fixes below (budget, food cap, bricks
   priority) and builds at the fork's pace. No cheating (no free goods).
3. **Hard** - for a player who has become good: every fix below, no slowing down,
   earlier expansion to more islands, active trade with the player and the trader,
   better use of warships (escorts, attacks on undefended settlements) and diplomacy
   that reacts to the player's strength.

Done 2026-11-28 (first version, scripts/ai/difficulty.gd): the menu's "AI difficulty"
(default Standard; the test options default to easy), saved with the game. Hard and
Standard-behind get two fixes: bricks before more food (BricksGoal 810 once 20 tents and
no brickyard) and a budget (under 1500 gold with a negative balance only tents, main
square, bricks, clay, boards, ships, cannons and towers). Standard's score: people x
(1 + tier) + 50 a settlement; ahead by 25 % + 40 it builds every third tick and leaves
taxes/upgrades. Development map, 60 min: Easy sailors, 129 people, no brickyard; Hard
settlers, 303 people. Seed-6 map: Easy and Hard alike (the fork's AI does well there).
Second step 2026-11-28 (--aitrace showed why: every tick the top goal it could not pay
blocked the settlement and, as the fork's need_materials, its upgrades): a stock cap (no
more buildings for a good with the storage 60 % full of it), the school right after the
first brickyard, from 40 tents (with a school) textile, get-together, salt, tobacco
products and tools before more food, warships/cannons/towers only when alarmed while
broke, and a goal it cannot pay under 1500 gold no longer stops the upgrades. Hard, 60
min: development map citizens from min 30, 342 people (29 citizens' tents), 1229 gold,
tools of its own (before: settlers only, 303 people, 0 gold); seed-6 citizens from min
30 (34 tents, 272 people; before: min 50), toolmaker, cannon foundry, 2 frigates. Gold
still runs low while it builds (it spends what comes in), as the player does.
Third step 2026-11-28 (expansion): the fork founds a settlement only with 17 boards, 5
tools (10 food) from its own production; Hard sat on 37000-40000 gold with 0-8 boards
(seed-6, the charcoal burner eats them) or 3 tools (development map: the tool chain
needs tools, its blocked goal kept 51 tents unbuilt). Hard now buys them from the
trader like a tower's materials: boards and tools up to 20 with 2000 gold, and what a
new settlement takes (30 each, food too) while it wants one and has its gold. 120 min:
development map 694 people, 102 tents, 27000 gold (before 408, 51 tents); seed-6 feeder
island at 90 min (before none in 2 h; a version without the 20-stock founded a second
village at 80 min). The feeder island's running costs leave seed-6 broke afterwards.
2026-11-29 (user: over 100 sailors that never advanced against an idle player): well ahead,
Standard no longer stops all upgrades but stays at most one tier above the player, with
1.5 houses per house of his, at least 20 (SLOW_HOUSES, SLOW_MIN_HOUSES). Idle player, 90 min:
20 houses, 60 pioneers on seed-6 and the development map. Broke (under 1500 gold, balance below
0) it may build more houses: 20 citizens' houses alone did not pay for their chains.
Still open: trade with the player, warships / diplomacy, and a test with a scripted
player for Standard.

How to measure: the same maps (e.g. --map=random:6:150:50:70:70:30 --seed=6) at
fixed minutes: tier reached, inhabitants, gold, buildings, settlements; and for
Standard a test with a scripted "player" of known pace that the AI must stay near.

## AI: weaknesses of the fork's AI (kept 1:1 for now)

- [fork] No budget: it builds while it can pay the building itself, whatever the
  running costs and the monthly balance; on big islands it sits at zero gold for half
  an hour (development map: minutes 20-50).
- [fork] On a big island the village outgrows the food: the village area is a share of
  the island, the food chain then needs ~48 potato fields and eats the gold.
- [fork] Bricks (priority 350) come after food (800): while food is never enough it
  does not reach the bricks, so no school, so no upgrades - stuck at pioneers.
- [fork] Without the free trader it has no tools (tools need iron, a settlers' chain)
  and stays at sailors.
- [fork] It overbuilds fishermen on shared fish and storage tents for collector
  coverage (13 vs the fork's 5 on the same map in the port - the port finds fewer good
  fish spots, so its food and coverage differ a little).
- [fork] Its food comes only from fishermen, potato fields and pastures: it never
  builds pigsties, cattle runs or a butchery (horizons/ai has no PIGSTY, CATTLE_RUN or
  BUTCHERY; user noticed 2026-11-28 that its farms always have sheep). DONE for Standard
  and Hard (Easy stays 1:1), only for a rich AI that needs more food: MeatGoal
  (production.gd, priority 801, settlers, 20 tents, gold >= MEAT_GOLD, balance >=
  MEAT_BALANCE, the butchery payable, no butchery idle) comes before more potatoes and
  fishermen, up to 25% of the food; one butchery at a time, only where its carrier can
  walk to a farm with pens (animals never go through the storage, fields are not
  walkable), pens only by such farms; a butchery without animals counts as what it really
  makes. It never holds other goals up. The first version (01aaa53) cost seed-6 half its
  people in 2 h (515 -> 272); now people 120 min without -> with: 515 = 515, dev 708 -> 709
  (gold 49197 -> 36988), random 11 549 -> 551, random 23 688 -> 687.
  Open: about half the butcheries still wait with their food ("full").

## AI: what is not ported yet

- [port] DONE 2026-11-29: the other seven themes of the list: farm before fisher, brickyard and charcoal burner
  both ways round, buildings turned at random, empty deposits, the mine's loading area, fish of other waters and
  the coast's alignment, where ships stop and the distance of a new settlement. People before -> after in the
  nine games: dev easy 263 107 155 -> 324 107 101, seed-6 easy 272 -> 272, seed-6 hard 272 313 460 -> 272 492 514,
  random 23 easy 482 -> 546, hard 1319 -> 1252. Only the turning was looked at in a game.
- [port] FIXED 2026-11-29 (user's screenshot: roads of two looks): a settlement founded earlier took land from one
  founded later on the same island whenever it built a storage tent (and at every load): _update_area claimed
  everything anew in founding order. Now land stays (Island.assign_settlement), and it is saved.
  Proven with the user's save (dist/notes/saves/land-taken.json): their lookout took the AI's main square, six
  tents, two lumberjacks, a fisherman, a storage tent and 26 roads. Possible for old saves: claim in the order of
  the buildings' ids instead of the founding order (gives the land back, not the AI's village plan).
  Not the fork's yet: a building partly covered belongs wholly to the first settlement.
- [fork] The AI may found on an island where somebody lives already (an island's chance by its value, 200 off for
  each settlement, at least 500 free tiles first). Offered to the user: not for Standard and Hard while another is free.

The list of every function of the fork's AI and its state: audit/README.md (audit/audit.py). Reading only;
the next step is the proof, the same input through the fork and the port (village plan, island value,
building choice). The biggest find, FIXED 2026-11-29: roads of the production area were not in
land_manager.roads (areabuilder.register_change). Storage tents before -> after in nine games: 10 8 8 -> 9 8 5
(development easy), 23 24 33 -> 15 21 18 (seed-6 hard), 13 -> 9 (seed-6 easy), 46 46 -> 38 34 (random 23 easy,
hard); people 130 107 169 -> 263 107 155, 272 279 450 -> 272 313 460, 268 -> 272, 532 1040 -> 482 1319.

- [port] DONE 2026-11-29, found by reading the fork's AI beside the port's (all levels, Easy too):
  1. DoNothingGoal: in a tenth of its ticks (random) the fork's AI builds nothing (priority about
     1500, above all others). The port's never rests.
  2. ProductionBuilder.production_building_classes: the port takes every building that makes
     something (also pavilion, school, tavern, stone pit, stonemason) into manage_production and
     ImproveCollectorCoverageGoal (priority 1000). A full pavilion counts as badly served, so the AI
     builds roads and storage tents to it (bench save, 400 s: first choice 4 of 13 times a pavilion;
     probably the 13 storage tents against the fork's 5 above). The fork: fisher, lumberjack, farm, clay pit,
     brickyard, weaver, distillery, mine, smeltery, toolmaker, charcoal burner, tobacconist, salt
     ponds, cannon foundry.
  3. ImproveCollectorCoverageGoal: the extra road only from collectors used less than 0.7 (or
     younger than 1000 ticks), nearest by distance x use; the first candidate's result counts (the
     port takes the next one). The port has no collector utilization in the AI.
  4. ResourceManager default_cannon_requirement: 7 cannons kept (and bought) by the settlement with
     a boat builder while warships are wanted. The port wants 1 and sells above 4 (cannon_reserve),
     but a frigate needs 7 in stock.
  5. FoundFeederIslandGoal.execute blocks only its settlement (need_materials too); the port's ends
     the whole tick, so no other settlement builds.
  6. CombatShipGoal and TradingShipGoal are every village settlement's in the fork (blocked with it);
     the port has one, with the first settlement.
  Also the collector utilization in the warehouse's account tab ("---" before).
- [port] The rest of that reading (2026-11-29): a, b, c DONE (user); d, e, f stay as they are in the port:
  a. Pirate: is_prey only takes the local player's ships (owner "player"); the fork's hunts the AI
     players' trading ships too.
  b. Trader._on_new_settlement: one more trader ship when settlements > 2 x ships; not ported. Nor
     is_warehouse_safe (no visit to a settlement with the plague), nor that the signal fire's warehouse
     has the fire's owner.
  c. A new farm's road strip (9 tiles) is kept free in the port's plan ("road"); the fork's execute
     never registers it, so other buildings may take it.
  d. FisherEvaluator's expected level: the fork's owner.fishers is never filled, so it reckons a new
     fisherman as if there were no others; the port counts the standing ones (the port is the better).
  e. get_positive_alignment: a fork bug leaves the production plan out; the port has it (weight 0.001).
  f. _road_tile_available: in the fork not where a unit stands (ground_unit_map).
  With a: a ship that fled took up its way without its mission (combat.flight_over now sails it on).
  Games, people old -> new (90 min): random 23 easy 508 -> 532, hard 845 -> 1040; seed-6 hard (seeds 6, 7, 8)
  348, 277, 475 -> 272, 279, 450; seed-6 easy (60 min) 262 -> 268; development easy (seeds 1, 2, 3) 284, 172,
  201 -> 130, 107, 169. Development easy: without the first fix 169, 124, 250; switching off the
  idle ticks, the collector use or the farm strip alone changes little (one seed of nine better): only the
  first fix is better in all three seeds without it, and that is part of the drop; the rest is not explained.
  Not compared with the fork itself.
- [fork] LandManager._divide etc., the village plan, the evaluators, Fleet and both fleet missions are as
  the fork's.
- [port] WRITTEN 2026-11-29, OFF until the user decides: OtherPersonality (aiplayer.gd RANDOM_PERSONALITY).
  The fork's PersonalityManager gives each AI player one of two at random (saved; saves without it:
  default); "other" plans twice the village area. --aipers=default|other sets it, --aitrace shows it.
  People default -> other with all fixes: seed-6 easy 268 -> 121, random 23 hard 1040 -> 820; with the six
  fixes only: random 23 hard 1007 -> 1091, easy 395 -> 280, dev hard 562 -> 450, seed-6 hard 272 -> 298.
- [fork] Not started by the fork either, so not ported: ScoutingMission (nobody creates it).
- [port] DONE 2026-11-28: what the fork's AI tears - an empty mine (handle_mine_empty), the
  fields no farm serves any more (_handle_farm_removal), a house on fire or with the plague
  without a fire station / doctor in reach (handle_disaster); land of buildings that are
  gone is free in the plans again; _manage_cannon_foundry (2 h games held 122-210 cannons,
  now 9-12). All levels, as in the fork: Easy changes too.
- [port] DONE 2026-11-28: a building whose lines are all paused, and a boat builder without an
  order, pay cost_inactive (sim.running_cost), as in the fork; before, the full cost. People
  120 min before -> after: hard s6 584 -> 553, dev 716 -> 722, random 11 560 -> 602, random
  23 702 -> 694, easy s6 264 -> 272; more gold on most.
- [fork] DONE 2026-11-29 (all levels): the AI's international trade never looked at diplomacy:
  it sailed to its enemies' warehouses (with frigates too, which the shore guns sink). No new
  routes at war; a war sends the ship under way home; idle warships under enemy shore guns
  sail home. [port] FightingShip.shelled_from was missing: the player's warships without
  orders now pull back from shore guns that fire at them.
- [fork] DONE 2026-11-29 (Standard, Hard): a new village section starts with its main square,
  once it and a tent can be paid (villagebuilder._start_section). The fork starts with a tent
  (100 gold); without the square (1000 gold) its people moved out again after minutes. People
  after 90 min, 3 Hard AIs: random 11 472 -> 434, random 23 758 -> 882.
- [fork] Houses of a section whose main square land another player took stay without a square
  and die (random 23, minute 12, five tents). Not changed.
- [port] DONE 2026-11-29 (user): health by tier (sim.max_health): buildings 1000, 1250, 1500,
  2000 (sailors ... citizens: the owner's tier, a house's own), the tower 3000, 4000 (settlers),
  5000 (citizens); fields and deposits 10 on all. A tier change keeps the share. The fork has
  1000 and 3000 on all tiers. A frigate needs about 4.5 min (1000), 10 min (2000), 13 min
  (tower 3000), 18 (4000), 23 (5000). Carts stay at 8 t (user).
- [fork] The pavilion becomes the clinker church from the settlers on (user's wish
  2026-11-28, 70751ce56 on hd-buildings), the citizens' church from the citizens on
  (border town chapel, e8ccd3902; the merchants' cathedral waits for that tier); the name stays "Pavilion".
  The tower ("Defense Tower") is wooden for pioneers, half-timbered for settlers, a stone
  keep for citizens (user: for now, may look for another one), same strength. Saved
  buildings take their tier's images when loaded (the fork: only towers).
- [fork] It never tears a building only because it is not needed any more. DONE for Standard
  and Hard (cleanup.gd): broke, a workshop without output for 10 min, not the last of its
  kind, the rest makes what the people need, one per 5 min. Never needed in seven 2 h
  games, nor after losing most houses (its surplus goes to the trader); with the farms gone
  it tore the idle distilleries and weavers and did not rebuild them.

- [port] 2026-11-30: the AI proven against the fork on 11 saves (audit/proof/README.md): twelve
  differences found, above all the AI players' taxes (the fork's AI gets x 1.5, the port's x 1) and
  a deposit partly in reach. Fixed the same day (two commits; what was left as it is: README.md there).

- [port] Done 2026-11-30 (user): on Standard and Hard the AI settles an island where somebody lives
  only when no free one is as big (by the fork's steps of 500, 300, 150 free tiles). With any free
  island of 150 tiles first the third AI of two maps got only tiny islands: 167 -> 27 people on random
  23, 25 -> 13 on random 24 after 40 min; with the steps 541 people in all (before 536) and 423 (423).

- [port] Done 2026-11-28: other players taking land the AI planned with
  (SettlementRangeChanged -> AIPlayer.handle_enemy_expansions): the settlement's land
  manager, village builder (sections whose main square is lost, impossible buildings)
  and production builder (lost tiles, fields) give it up; a foundation mission to an
  island another player settled is cancelled and another island chosen. Before, the AI
  kept its plan and could extend towards land it could never get with storage tents.
  With --ai=2 on the development map the second AI now founds its settlement.

- [port] Done 2026-11-25: GetTogetherGoal (sugar cane fields, farm, distillery, tavern;
  the tavern as a coverage building of the chain), FireStationGoal, DoctorGoal (on the
  village plan's spots); SaltGoal (salt ponds on the coast, valued by alignment),
  TobaccoProductsGoal (tobacco fields, farm, tobacconist); ToolsGoal (iron mine on an
  own mountain, charcoal burner, smeltery, toolmaker), MountainCoverageGoal,
  StoneDepositCoverageGoal, stone pit and stonemason as the citizens' way to bricks.
  Done 2026-11-26: BoatBuilderGoal (one per player, 16 tents, pioneers; on the coast in
  a collector's reach), the UnitBuilder (a huker at the first boat builder) and
  TradingShipGoal (when a mission asked for a ship and none is being built). The ship
  requests themselves come with the second settlements and the domestic trade (the
  fork's SettlementFounder and TradeManager call request_ship), so for now the boat
  builder stands idle - as in the fork until then. Still missing: cannon foundry and
  CombatShipGoal (with the NavyPlanner).
- [port] The boat builder (shipyard.gd) now takes the gold from its owner and gives the
  ship to its owner (it was the local player's always).
- [fork] MedicalHerbsProductsGoal never starts in a main settlement: its requirement is
  what the tents consume, and only the doctor uses medical herbs (and the farm has no
  field purpose for them: AbstractFarm.get_purpose keys HERBS, the chain asks for
  MEDICAL_HERBS). Not ported; only a feeder island goal would use it.
- [fork] The salt requirement follows the tents' consumption 1:1, so 34 settlers'
  tents get ~10 salt ponds (salt piles up in storage: 177 at 60 min).
- [fork] Fire stations and doctors get village plan spots only in big villages
  ((tents - 3 * other coverage buildings) / their normal capacity, rounded): on the
  test maps (34 tents) there is none, and the big villages go broke before bricks.
- [port] FARM_MAX_OPTIONS is 10 in the port, the fork's FarmEvaluator.max_options is 100
  (found 2026-11-25; changes the AI's farms, so to decide with a measurement).
- [port] Several settlements per AI player. Done 2026-11-26: SettlementFounder as the
  fork's (a new village once every village is complete and more than half settlers'
  houses: can_provide_resources; goods from the ship and a settlement together; no ship
  -> request_ship) and PrepareFoundationShip (the ship loads up to 30 boards/food/tools
  at a settlement, then founds at once). Seed-6 map: the second settlement (island 4)
  comes between 60 and 90 min. Done 2026-11-26 (66e5e9f): the ResourceManager quotas -
  the chains reserve the capacity they count on, in the goals' update order (e.g. the
  boards for charcoal no longer count for the boards chain: 4 lumberjacks instead of
  3), imports through the settlement's TradeManager. Done 2026-11-26: the trade
  between the settlements as the fork's - deep quotas through the whole chain at the
  sources, the trade manager reserves their spare production, keeps what the chains
  need and sends the last idle ship (DomesticTrade: load what was put aside, sail,
  unload; no idle ship -> request_ship, the boat builder builds a huker); the goods
  put aside count for the source's buy/sell levels; the settlement tick ends with the
  trade and the buy/sell slots before the goals run (fork order). Seed-6: from ~80 min
  three ships carry food, bricks, textile to St. Peters and food back. Done 2026-11-26:
  feeder islands - FoundFeederIslandGoal (16 tents, fewer than 30 free 3x3 squares
  left), the founder's feeder branch (4000 gold, boards and tools; PrepareFoundationShip
  loads up to 30 boards/tools), on the feeder island the goals Boards, SignalFire,
  collector area/coverage, Bricks, StorageSpace and the feeder chains (food, textile,
  liquor, salt, tobacco products) for what the other settlements lack
  (get_ideal_production_level); the feeder island's tick gives its capacity to the
  others' trade managers. Seed-6 now: the feeder island (island 4) at ~62 min instead of
  a second village; its liquor, salt, tobacco products and food go to Rivanabia. Done
  2026-11-26: SpecialDomesticTradeManager - an idle ship takes goods a settlement has
  beyond its stock levels to one that lacks them (once per route, one route per
  direction). Seed-6: from 63 min Rivanabia sends bricks, boards, liquor, salt and
  tobacco products to the feeder island (34 trips in 150 min).
- [fork] FoundFeederIslandGoal's execute returns nothing, which ends the AI's tick: while
  it waits for the feeder island (gold, a ship) every goal below 650 waits too (tents,
  textile, salt, tobacco...). Seed-6: from 42 to 63 min.
- [fork] have_feeder_island_starting_resources asks for the normal minimum boards (17)
  and tools (5); the personality's min_new_feeder_island_boards/tools (20/10) are unused.
- [fork] FeederMedicalProductsGoal not ported: its ideal level is the tents' use of
  medical herbs, always 0 (only the doctor uses them).
- [port] The liquor requirement was missing in the port (0); now as the fork's: the
  get-together's need times its chain's liquor ratio (counts in the AI's buy/sell
  levels of liquor).
- [port] FIXED 2026-11-27: a ship held 120 of EACH good on its 4 slots (up to 480); now
  120 in all as UH's PositiveTotalNumSlotsStorage (sim.ship_free_for, used by
  transfer_with, trade routes and unequipping cannons). The route slider and the AI's
  special trade amounts still use the limit per good, as the fork's get_limit does.
- [port] TradingShipGoal is the player's goal (one, not per settlement; a blocked
  settlement does not block it).
- [fork] DomesticTrade sends a ship as soon as one unit is put aside (ships_needed =
  ceil(goods / 4 slots)), so the ships sail with 1-3 units most of the time; and when
  the destination's storage is full of the good the ship is sent again every AI tick
  (load_resources finds nothing to load, TODO in the fork). A failed first move keeps
  ships_sent raised for good (only load_resources lowers it).
- [port] ships_sent of the trade managers is saved (the fork does not save it, so after
  loading it may send more ships than needed).
- [port] A ship lost on a mission ends it (the fork's ShipMission remove listener);
  before, the mission stayed.
- [port] Founding a settlement costs one AI tick ~320 ms (a new LandManager and the
  warehouse spots of the whole island; the cache made at loading is outdated by then).
  Once per new settlement; [idea] keep the spots per island and refresh only changed
  tiles.
- [port] DONE 2026-11-27: trade with other players. The player's ship at another
  player's warehouse buys what it sells and sells what it buys (TradeTab "Selling" /
  "Buying", SellResource / BuyResource with the fork's error messages); the AI's
  InternationalTradeManager + InternationalTrade mission (saved with its voyage).
- [fork] FIXED in the port 2026-11-27 (user: "ispravi tu grešku"):
  InternationalTrade._get_max_sellable_amount had its checks the wrong way round (0
  while the other settlement still buys, counted on the stock ABOVE its buy limit), so
  the fork's AI never sells to other players and a "sell only" route restarted every AI
  tick (~80 times an hour with --ai=2). Now: up to the buyer's limit minus its stock,
  its gold and our surplus. Same --ai=2 hour: 1 sell trip (boards), no restarts. The
  fork itself still has the bug.
- [port] DONE 2026-11-27: diplomacy. sim allies/enemies (pirate always at war, never
  deals), DIPLOMACY_STATUS messages, the Diplomacy button and menu (a tab per other
  player with its emblem: ally / neutral / enemy), Shift + right click with a warship on
  a ship we are not at war with declares war and attacks; no trade with a warehouse of an
  enemy; batteries, towers and cannon balls hit whoever their owner is at war with. AI:
  behaviour profiles (cautious 0.3, aggressive 0.1, balanced 0.6 from a saved token) and
  the StrategyManager's conditions and diplomatic behaviours (Evil/Good/Neutral parabolas
  over the wealth/power/terrain balance, Aggressive declares war on neutrals) every 8 s.
- [port] DONE 2026-11-27 (navy parts 1-3): NavyPlanner, CannonGoal + cannon foundry,
  CombatShipGoal (frigates); CombatManager (casual / mission / uncertain combat),
  fleets, SurpriseAttack and ChaseShipsAndAttack with their condition locks, saved with
  the fleet ships' voyages; CoastalTowerGoal (two wooden towers per settlement at war,
  TowerEvaluator, danger map, tower materials first on the buy list); the player's
  warships attack buildings too (AttackingTool). Trade routes to other players'
  warehouses: DONE (a154c5e).
- [fork] At war the AI often has no cannons for its towers: it sells the 12 it starts
  with (no requirement) and its towers wait until it buys or makes two (the tower's
  materials go first on its buy list), and it needs 500 gold, which it seldom has.
  Changed in the port (user, 2026-11-28): it never sells below 4 cannons (two towers'
  worth, ResourceManager.cannon_reserve) and does not buy them in peace; gold as the
  fork's.
- [fork] BehaviorRegular.fighting_ships_in_sight returns ("enemy group is too strong")
  when the power balance is ABOVE 1, i.e. when the AI is the stronger one, so Regular
  only fights warships it is weaker than; Aggressive (0.2 in the balanced profile) is
  what attacks. Seen with --navytest=300:war: two AI frigates paused their chase and
  took fire for ~60 s before Aggressive was drawn. Fixed in the port (user,
  2026-11-28): Regular returns when the balance is BELOW 1.
- [fork] ChaseShipsAndAttack goes after the hostile player's FIRST ship (often a huker,
  not the warship that is fighting). The AI's NavyPlanner is not saved (the fork's).
- [fork] handle_mission_combat calls abort_mission without its message (a TypeError in
  the fork when a fleet has no idle ship); the port aborts and returns.
- [fork] The conditions "hostile" (1.1, at war with a player that has ships) and
  "sharing settlement" (1.0) outrank neutral/allied (0.3), but their offensive
  strategies need idle warships: without them nothing happens, and that tick no
  diplomacy is done either. So an AI at war with a player that has ships never makes
  peace, and an AI sharing an island with someone never changes its relations (as the
  fork's). Only one player is handled per long tick (the first with the top condition).
- [fork] AI international trade does not look at diplomacy (it trades at an enemy's
  warehouse too); the player's ships cannot (shiptabs: can_trade).
- [port] DONE (4568ef7, cd3944e): AI buildings and trails change their look on the AI's
  tier-ups. Buildings have no owner colour in the fork either (only the huker).
- [port] Speed (2026-11-22): an AI tick (every 2 s at normal speed) took 65 ms on
  average and up to 1 s while building - the stutter every two seconds the user saw.
  Now 13 ms on average, at most ~180 ms when it builds, with caches like the fork's
  (spots, free tiles, collector area, farm options, path nodes, island values, kept
  until buildings, roads or the plan change). The first AI tick still takes ~0.4 s
  (every island is valued once) - since c25286e done while the game loads. Further: a
  spread of the work over several frames.
- [port] Pathfinding is GDScript (sim.sea_path A*, sea_path_to Dijkstra); the fork's FIFE
  route finder is C++. A random trader voyage costs ~50 ms, the pirate's start ~30 ms.
  [idea] Godot's AStarGrid2D (C++), with the same tie-breaking so the paths stay the
  fork's, or a precomputed sea distance field.
  Done 2026-11-28 (seed-6 AI, 60 min, headless, "pathprof" lines of --report):
  sea_path is Godot's AStarGrid2D (avg 12.4 -> 0.18 ms, max 125 -> 1.8 ms; paths of
  the same length, ties may go another way); sea_path_to (nearest goal tile) runs over
  packed arrays (the same paths, checked 243 of 243) and skips searches for a goal no
  sea tile near it meets (flight: max 183 -> 60 ms, avg 4.95 -> 0.78 ms). Land paths
  (collectors, animals: 143k searches an hour, 0.11 ms each) stay GDScript A*.

## Drawing

- [art] LATER (user, 2026-12-05): maybe a real HD fire for the burning-building status icon
  (as_on_fire). A painted HD flame looked far less real than Daniel Stephens' 2012 frames, so
  for now those frames are only scaled up and sharpened (development/make_hd_fire_icon.py in
  the fork, commit eef163624). A Blender fire simulation could give a real HD fire.
- [port] DONE 2026-11-29 (user saw no difference): the atlas is BC7 compressed, about 1.0 GB of
  graphics memory with mipmaps instead of 4.1 (process memory under software GL 2994 -> 1124 MB).
  Import 2 min 20 s; the .pck 1.2 GB (zipped 0.28 instead of 0.45). Cards without BC7 (older
  than about 2012) would need the old amount (not tried). What was before:
- [port] Graphics memory (2026-11-28, 50 atlas pages): 2.86 GB as raw pixels, about 3.8 GB
  with mipmaps (a headless run held 3.8 GB). The largest: pasture 452 MB, ground tiles
  414, cattle run 342, pigsty 184, main square 152, mine 107. Decision of the user: leave
  it, most computers have enough memory. An integrated graphics chip takes it from the
  RAM; a graphics card keeps it in its own memory: 6 GB or more should do, 2-4 GB cards
  may stutter (NOT measured). Look at it again before a public release or if the atlas
  grows a lot. First idea: BC7 (Godot "VRAM compressed", high quality; about a quarter of
  the memory, all frames kept; compare the picture before and after). Then: fewer frames
  or trimmed edges of the animated pastures. Not measured yet: the same game on the
  integrated chip and on the graphics card of one laptop (TRY: with and without prime-run).

- [port] Done 2026-11-22: the sea and the surf are drawn once; sea.gdshader and
  waves.gdshader show the frame of the moment from TIME (the CPU does nothing for the
  water's animation). Other animated ground tiles, if a map has any, still redraw.
- [port] Settings, Graphics: "Show FPS" (the port's own; the fork has no such switch).
- [port] Fast speeds (2026-11-22): the simulation gets at most 10 ms of a frame; at 20x
  on a big map with an AI the game then runs slower than 20x instead of freezing (the
  fork catches up every tick). The simulation costs ~3 ms a tick there (20 game minutes
  in 59 s headless); most of it is path searches of collectors and wild animals
  (GDScript Dijkstra; FIFE's is C++). [idea] Godot's AStarGrid2D or a cheaper search
  with the same tie-breaking.

## Economy and tiers

- [idea] Pacing, a big question for 0.2 (user, 2026-12-06: does the game progress too
  fast?). Measured: the Hard AI reaches the citizens on the development map from minute 30
  (about 340 people); a practised player is about as fast. The citizens are the last real
  tier, so the game's content is used up in one or two hours. Plan, in this order:
  1. Measure first: the minute of each tier in a normal game of the user and the reports
     of the first players of 0.1.0; change numbers only then.
  2. Harder steps between tiers rather than a slower game (no longer builds or dearer
     materials across the board): a house rises only when most needs of its tier are met,
     not only with enough happiness, and/or a tier opens only with enough inhabitants of the
     tier below.
  3. More at the top: the merchants and aristocrats exist in the data and part of their HD
     houses is done, but they are not finished tiers. A fifth tier with chains of its own
     (it would use the goods nobody needs now: beer, confectionery, candles; see below)
     gives a longer goal.
- [fork] Citizens have no needs of their own: a stone house wants the same goods as a
  settler's house (tent.yaml lines stop at the settlers' needs). Upgrading only changes
  the look and the number of inhabitants. A new need, e.g. bread or wine, would give the
  tier a purpose.
- [fork] The bakery makes plain food, the same as the fisherman, hunter and farm. Bread
  is not a good of its own, so the windmill and bakery chain is only a second way to
  make food.
- [fork] Nobody uses beer: the brewery and hop fields make a good that only goes into
  storage.
- [fork] Confectionery and candles (pastry shop) are not tradeable (game.sql), so the
  warehouse never collects them; they stay in the pastry shop until it is full, and no
  building needs them (they were meant for the merchants).
- [fork] The brewery's yaml says tier PIONEERS, but its build menu entry is on the
  settlers' tab and its hop fields only come with the citizens: a pioneer brewery has
  nothing to brew.
- [fork] The stonemason is a second source of bricks besides the clay pit and
  brickyard. Without a storage upgrade, bricks fill the storage limit (30) quickly and
  both chains stop.
- [fork] The player's gold can run out: running costs that cannot be paid are simply
  not taken (the gold is a PositiveStorage); nothing tells the player, and nothing
  happens. [idea] A warning when the monthly balance is negative, and buildings that
  stop when they are not paid.
- [fork] Food: sailors, pioneers and settlers eat the same "food" whatever makes it;
  fish, potatoes, meat and bread are interchangeable.

## Build menu and texts

- [fork] The stone pit's tooltip says "Gets stone from a mountain", but it stands on a
  stone deposit.
- [fork] In the citizens' build menu tab the second row "Fields" also holds the stone
  pit, the stonemason and the pigsty, which are not fields.
- [port] The port's own build key F (fisherman) is not one of the fork's hotkeys; T and
  G are the fork's TRANSLUCENCY and GRID since 2026-11-22 (tent and trees are in the
  build menu).

## Combat

- [fork] The health bars of the frigate and the pirate ship stand far above their masts
  (fixed FightingShip.health_bar_y -190); only the huker's bar is fitted to its images.
  The port fits every ship (huker -116, frigate -162, pirate -141); the same one-line
  change would fix the fork (Ship._health_bar_y).
- [fork bug] After loading, Pirate._load schedules tick_long with tick_interval (32
  ticks instead of 128): a loaded pirate plans four times as often. The port keeps 128.
- [fork] A pirate ship that sinks the player's only ship before the warehouse is built
  ends the game in effect (no ship, no way to build); only the 10 minutes of peace
  protect the start. [idea] A new ship from the "home port" after a while, or a
  message that the game is lost.
- [fork] Each stance of a ship keeps its own return position (separate stance
  components), so after switching the stance a ship may sail back to an old place. The
  port keeps one per ship.
- [fork] The wooden tower and the cannon foundry are in the fork's code, but their
  build menu entries are commented out ("not implemented yet"): only AI players build
  towers. The port lets the player build both (user's wish 2026-11-21). In the fork the
  tower fires without smoke and its range shows 9 tiles while it fires up to 15: the
  port shows smoke and 15 (user's wish). To bring into the fork as well if wanted.
- [port] A shot-down building fades away in the fork (a copy under the dust); the port
  shows only the dust clouds.

## Map and world

- [fork] Ships may sail only 10 tiles past the outermost islands (MAP.PADDING); 30 more
  tiles of sea are drawn around that with nothing to tell them apart, so a click there
  that looks like open sea is refused ("Your crew refuses to leave this map."); the
  user ran into it 2026-11-21. [idea] A faint edge line or a darker border.
- [fork] The development map's island is much bigger than the random ones: an AI on it
  builds a huge village and goes broke (see AI weaknesses).

## Interface and settings

- [port] MULTIPLAYER, DECIDED (user, 2026-12-01): the fork's principle (lockstep: every computer runs the simulation, only commands travel),
  written anew, not ported (horizons/network, manager.py stay the reference for what a command is). The host is the server (Godot's ENet,
  no extra program) and numbers the commands; a slow player falls behind and catches up, the others play on; the delay follows the
  connection; on a desync, for a rejoin or a late join the host sends the state (the save); the AI runs on the host only and sends
  commands; who leaves: his settlement goes to the AI or stays quiet. Steps: 1. commands + measure Linux against Windows (sin, cos, log,
  pow, atan2: some 19 places in sim, combat, animals, ai), 2. LAN / by address, 3. state repair and rejoin, 4. lobby, 5. internet without open
  ports (relay or Steam: a decision of its own). Estimate 6-8 sessions for 1-4. To prepare: the interface changes the simulation
  directly (must become commands); sim.gd assumes one local player in some 20 places (LOCAL). During the gui review every place that
  must become a command is listed in audit/COMMANDS.md.
  Replay test (2026-12-02, scripts/replay.gd, TRY.md): the same save and the same commands give the same game, fingerprinted
  part by part every 5 s (land-taken 30 min with 160 orders, bench 15 min with 3 AIs; the Linux export as the editor). A game
  saved and loaded is NOT exactly the unbroken one (animals start anew, the calls get new numbers, the AI's float sums are
  summed anew, numbers turn into floats): so after a desync, for a rejoin or a late join ALL players load the host's save,
  the host too. Windows against Linux: dist/godot-ttu-ai-export/replaytest/run-on-windows.bat: under Wine (2026-12-02) all 360
  fingerprints SAME as Linux; on real Windows (user, 2026-12-02) all 360 SAME too.
  Speed, pause and chat are commands now (at once, not at a tick); dialogs pause only a game of one player. Orders can wait for
  their tick (commands.delay, queue, run_due): replay with --replaydelay=5 SAME; failures are told at the tick (_tell_failed).
  LOCAL split (2026-12-02): sim.me = this computer's player (set_me; --me=ID for tests); messages, sounds, status icons,
  the land to build on, selection, HUD, tabs, logbook and the order sender use it. The rules never do: they use the owner or
  LOCAL (the first human, e.g. the AI difficulty's yardstick, a building without owner), so `--me=ai1` plays the replay SAME.
  Found on the way: a ruin got the local player's tier look, not its owner's (Settler.make_ruin builds with self.owner): fixed.
  Step 2 (2026-12-02, scripts/net.gd, autoload Net): lockstep over ENet (UDP port 23455). The host gives each order its tick
  (its own + 8) and tells the others up to which tick they may run; speed, pause and chat act at once everywhere. Checkup every
  160 ticks (the replay fingerprint, part by part); a desync, a new or a returning player (same name: his own player again):
  the host saves and everybody loads that save. A new player gets a ship with the start goods. The AI runs on every computer
  (it is deterministic: the same result as running it on the host, without sending its orders). Main menu "Multiplayer":
  name, colour, host a new / saved game, join by address. Tested headless on one computer: normal speed and 10x, a forced
  desync (found and repaired), leaving and coming back.
  Lobby (step 4, 2026-12-02): host and joined players wait in a lobby (players with their colours, chat), the host starts;
  his game is made, the lobby's players get their ships, everybody loads it. A name already in the game is refused. The delay
  follows the slowest connection (half the round trip + 100 ms at the game's speed, at least 8 ticks; up at once, down by a
  tick a second). Tested headless: host + 2 players from the lobby, 26 checkups agreed. Open: two real computers, internet
  (step 5: relay or Steam, a decision of its own), choosing the map in the lobby (the host chooses before, as now).
- [port] Renderer (2026-12-02): "mobile" (Vulkan / D3D12) instead of "gl_compatibility": on the user's Windows laptop (AMD
  Radeon integrated + NVIDIA) OpenGL ran on the integrated card at ~20 FPS although the exe exports NvOptimusEnablement /
  AmdPowerXpressRequestHighPerformance; the RenderingDevice picks the discrete card itself, for every player. Without Vulkan
  (old cards, Xvfb in our tests) Godot falls back to OpenGL (fallback_to_opengl3). On the user's laptop: Vulkan on the Radeon
  780M (Godot sees no NVIDIA device: it is off), 16-25 -> 32-37 FPS, drawing 22 -> 5 ms; the rest was our scripts.
- [port] Frame costs (2026-12-02, measured headless with every function of the view timed): health bars went through all
  buildings every frame (4.4 ms): now only selected or hit ones; units and animated buildings / fish only in view, a sprite
  keeps an unchanged picture (1.6 + 1.1 ms -> 0.6 ms). Our share of a frame 4.6 -> 1.6 ms (land-taken), 2.8 ms (bench).
  Left: hitches in the simulation, mostly the AI: its village plan when it founds a settlement (436 -> 297 ms here, the
  same plan: replay SAME), island and warehouse search up to ~85 ms a tick early in a game. The fork has the same work.
- [port] Not ported: translations (later: only German and English, from the fork's .po files).
- [port] Map editor (2026-12-02, scripts/editor.gd, editorstart.gd, maps.gd): main menu "Editor" (the fork's
  order: Singleplayer, Load game, Multiplayer, Editor); a new map of 50-250 tiles, a map of the game or the
  player's, or a saved game's map; four grounds with brush sizes 1-3, the edges follow (IntermediateMap 1:1);
  Save map / Load map / Exit editor in its menu, quicksave key and autosave (user://maps/quicksave, autosave).
  The player's maps (user://maps/NAME.json, id user:NAME) are in the new game's map list and kept inside the
  games played on them, so such a game loads after the map changed or went, and network players get it with
  the host's game. Fixed against the fork: "Your map has been saved" (not "game"); the brush shows on the
  open sea too; the map lists show a preview; leaving with an unsaved map is asked about (also on closing
  the window).
- [port] Scenarios and tutorials (2026-12-02, scripts/scenario.gd): New game - Scenario lists Tutorial 1: Basics,
  Tutorial 2: At sea and The Unknown with their languages (English, Deutsch: the files the fork has; the interface
  stays English until the translations); tools/convert_uh.py makes gen/scenarios/*.json from the YAML. Every
  condition and action of the fork; timing by the simulation's ticks; saved with the game. Differences: events
  are checked in file order (the fork: a set); a check that an action itself causes waits one tick; plain
  "message" actions do not link to the logbook (its Message items do). Not offered in a game of several players.
- [port] Settings left out because the port has no such thing yet: frame limit, mouse
  sensitivity (FIFE's), quicksave count (one quicksave), language, logging, network
  port. Voices in other languages than English are not ported.
- [port] The port scrolls at the screen's edge only in full screen (user's wish: in a
  window the mouse leaves it at the edge); the fork scrolls in a window too. Full screen
  needs a restart in the fork, not in the port.
- [port] The window size list offers common sizes that fit the screen (the fork lists
  the display's modes); the default is the port's 1280x800 (the fork's 1024x768).
- [port] Godot prints "Attempt to disconnect a nonexistent connection from
  'root:<Window>' ... focus_entered / tree_exited" now and then on the user's desktop
  (also with --display-driver x11, not every start; never seen under Xvfb). Not from our
  scripts: Popup._deinitialize_visible_parents disconnecting the parent window's
  focus_entered / tree_exited, most likely for a tooltip panel hidden before it was
  set up. Harmless engine messages; to look at again with a newer Godot.
- [port] Fixed 2026-11-22: the simulation, the pirate and the AI players stayed in
  memory after a game (going back to the menu and starting another kept the old one):
  walking units and ships kept their arrival callable, bound to their own dictionary (a
  cycle never freed - also for every unit removed during a game), and the AI held the
  simulation strongly. Now only the callable's name is kept, and main._exit_tree empties
  the simulation's and the AI's lists and references. Left at exit: the menu music the
  Audio autoload is still playing (lives as long as the program).

## Saving

- [port] A loaded game goes on exactly as if it had not been saved (2026-11-22): the
  free trader's ships keep their voyage and next step, the production lines their state
  history, collectors their job and path. The fork's trader starts anew after loading
  and its production statistics restart; the same could be done there.
- [port] Fixed 2026-11-25: calls due in the same tick ran in another order after loading
  (two lines of a tent ending together swapped, collectors searching in the same tick
  too), and an AI's tight economy drifted from there. Every call gets a number
  (sim.call_seq); production lines, settlers' months, upgrades and collectors save the
  number of their pending call, and a loaded game adds them in that order.
- [port] Still not exact after loading (found 2026-11-25, also before): wild animals
  come back where they were and look for food anew (as UH reloads them), the pirate's
  ship is a tile off, and the combat and name random generators are not restored. On
  the seed-6 AI map the animals alone make the AI's game drift within minutes; without
  animals and pirate a loaded game goes on exactly.
- [fork] Old saves of the port (before several players) load as one player; old saves
  of the fork cannot be loaded by the port (different format) - [idea] an importer.

## Order of the big parts (user, 2026-11-29)

Finish the AI, then look over all that is ported, then multiplayer; the map editor last of all.

## Postponed ideas of the user

- [idea] Wind in the trees (user, 2026-11-29): a shader trial that leaned every tree all the time looked little and
  odd; removed (dist/notes/wind.gdshader). Interesting though: perhaps only a few trees now and then, or frames
  of swaying trees rendered in Blender.

- (2026-11-28) Food variety for upgrades: people of a tier no longer advance while their
  settlement has only one kind of food (only fish or only game), so players need several
  food chains (fish, potatoes, pigs/cattle via the butchery). Later, after the AI's
  pigsty/cattle chain.
  Proposal (not decided): count different sources, not all of them - pioneers 1 (fish or
  game), settlers 2 (+ potatoes), citizens 3 (+ butchery, pigs OR cattle); a source counts
  if made or imported in the last minutes; houses do not fall back; the house shows what
  is missing. Food is one good now, so its source must be remembered; the butchery needs
  settlers, so it cannot be a condition for them; Easy's AI builds no meat and would stop
  at settlers: an option of a new game, once the AI's meat is proven.
- (2026-11-28) User asked whether animals for slaughter should go through the storage as
  wool and sugar do. Not now: in the fork they are not tradeable and the butchery fetches
  them from a farm nearby; through the storage it could stand anywhere (easier for the AI,
  no reason to build near the farm) and the player's rules would change too.
- The "new world" voice (2026-11-22): it now comes once the loading screen is gone. The
  user liked it a little earlier too (a few hundred ms before the map shows, as before
  the warm-up second made the loading longer), just not too early; decide some day
  whether to start it shortly before the loading screen closes.

- Buildings turn to face an adjacent trail by themselves (2026-11-19). The fork has a
  random start rotation; it would need our own per-building "front" table.
- Swaying tree leaves: a vertex shear shader on the tree sprites (about 1 day). Real
  leaf flutter needs a leaf mask rendered from the tree .blend files (a few days).
- The fork's own icons are small: content/packages/to-the-unknown.ico stops at 48 px
  and the window icon is 32 px (development/make_logo.py). The port cuts a 256 px icon
  from the logo instead; the fork's FIFE build could do the same.
