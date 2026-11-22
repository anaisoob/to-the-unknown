# Later: things to rethink after the 1:1 port

The port follows our fork (To The Unknown) 1:1. What looks illogical or unfinished
in the fork's own design is written down here instead of being changed in the port.

## Citizens tier

- Citizens have no needs of their own: a stone house wants the same goods as a
  settler's house (tent.yaml lines stop at the settlers' needs). Upgrading only
  changes the look and the number of inhabitants. A new need, e.g. bread or
  wine, would give the tier a purpose.
- The bakery makes plain food, the same as the fisherman, hunter and farm. Bread
  is not a good of its own, so the windmill and bakery chain is only a second
  way to make food.
- Nobody uses beer: the brewery and hop fields make a good that only goes into
  storage, in the fork too.
- Confectionery and candles (pastry shop) are not tradeable (game.sql), so the
  warehouse never collects them. They stay in the pastry shop until it is full,
  and no building needs them (they were meant for the merchants).
- The brewery's yaml says tier PIONEERS, but its build menu entry is on the
  settlers' tab and its hop fields only come with the citizens. A pioneer-tier
  brewery has nothing to brew.
- The stone pit's tooltip says "Gets stone from a mountain", but it stands on a
  stone deposit.
- In the citizens' build menu tab the second row "Fields" also holds the stone
  pit, the stonemason and the pigsty, which are not fields.
- The stonemason is a second source of bricks besides the clay pit and brickyard.
  Without a storage upgrade, bricks fill the storage limit (30) quickly and both
  chains stop.

## Combat

- The health bars of the frigate and the pirate ship stand far above their masts in the
  fork (fixed FightingShip.health_bar_y -190); only the huker's bar is fitted to its images
  (unit_health_bar_y). The port fits every ship (2026-11-22: huker -116, frigate -162,
  pirate -141); the same one-line change would fix the fork (Ship._health_bar_y).
- Fork bug: after loading, Pirate._load schedules tick_long with tick_interval (32
  ticks instead of 128), so a loaded pirate plans his missions four times as often as
  in a new game. The port keeps 128.
- A pirate ship that sinks the player's only ship before the warehouse is built ends the
  game in effect (no ship, no way to build); only the 10 minutes of peace protect the
  start.
- Each stance of a ship keeps its own return position in the fork (separate stance
  components, set when the ship was built and after its own moves), so after switching
  the stance a ship may sail back to an old place. The port keeps one per ship.
- The wooden tower is in the fork's code, but its build menu entry is commented out
  ("not implemented yet"): only AI players build it. The port lets the player build it
  (user's wish 2026-11-21). In the fork it fires without any smoke (no act_attack for a
  StationaryWeaponHolder), and its selection range shows 9 tiles while it fires up to
  15: the port shows smoke and the range of 15 (user's wish). The cannon foundry is
  commented out the same way; the port unlocks it for the player too. To bring into the
  FIFE fork as well if wanted.
- A shot-down building fades away in the fork (a copy of it under the dust); the port
  shows only the dust clouds.
- Settings (2026-11-22): the fork's four pages are ported. Left out because the port
  has no such thing yet: frame limit, mouse sensitivity (FIFE's), quicksave count (one
  quicksave), language, logging, network port. Voices in other languages than English are not ported.
- The port's early build keys clashed with the fork's hotkeys; T and G are the fork's
  TRANSLUCENCY and GRID now (2026-11-22), the tent and trees are in the build menu. F
  (fisherman) is still the port's own key.

## Settings

- The fork has a "Scroll at map edge" setting (EdgeScrolling, on by default). The port
  scrolls at the edge only in full screen, as the user wished (in a window the mouse
  leaves it at the edge). Full screen needs a restart in the fork, not in the port.

## Map

- Ships may sail only 10 tiles past the outermost islands (MAP.PADDING); 30 more tiles of
  sea are drawn around that (MAP.BORDER, against the black void) with nothing to tell
  them apart, so a click there that looks like open sea is refused ("Your crew refuses
  to leave this map."). The user ran into it 2026-11-21. Ideas: a faint edge line or a
  darker unusable border.

## Earlier ideas the user postponed

- Buildings turn to face an adjacent trail by themselves (user idea 2026-11-19).
  The fork has a random start rotation; it would need our own per-building
  "front" table.
- Swaying tree leaves: a vertex shear shader on the tree sprites (about 1 day).
  Real leaf flutter needs a leaf mask rendered from the tree .blend files (a few
  days).
- The fork's own icons are small: content/packages/to-the-unknown.ico stops at 48 px
  and the window icon is 32 px (development/make_logo.py). The port cuts a 256 px icon
  from the logo instead; the fork's FIFE build could do the same.

## Saving

- A loaded game goes on exactly as if it had not been saved (2026-11-22): the free
  trader's ships keep their voyage and next step, and the production lines keep their
  state history (productivity, the AI's coverage goals). The fork's trader starts anew
  after loading and its production statistics restart; the same could be done there.

## AI

- The fork's AI has weaknesses the port keeps for now (1:1; compared on the same maps,
  2026-11-22). To improve after the whole AI is ported, each measured against the fork
  (time to each tier, gold, people), perhaps as a harder difficulty level:
  - no budget: it builds while it can pay the building, whatever the running costs and
    the monthly balance, and sits at zero gold on big islands for half an hour;
  - on a big island the village outgrows the food (48 potato fields on the development
    map) and eats the gold;
  - bricks (priority 350) come after food (800): while food is never enough it does not
    reach the bricks and stays at pioneers (development map: until minute 50);
  - without the free trader it has no tools and stays at sailors.

- Speed: an hour of one AI player (fork's map seed 6) takes the port about 5 times as
  long to compute as the fork (2026-11-22: ~320 s vs 80 s headless). The village and
  collector checks recompute much per tick; caches like the fork's (buildability,
  collector area per change) are the likely fix.
