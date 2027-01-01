extends Node2D
## The view: sea, island ground, trees, roads, buildings and units of the simulation
## (sim.gd), a turning camera, the build tools and the input. The panels are in ui.gd,
## the ships in ships.gd, saving in savegame.gd, the test options in cmdline.gd.
const Opaque := preload("res://scripts/opaque.gd")
const PerfLog := preload("res://scripts/perflog.gd")

const UI := preload("res://scripts/ui.gd")
const Cursors := preload("res://scripts/cursors.gd")
const Settings := preload("res://scripts/settings.gd")
const Hotkeys := preload("res://scripts/hotkeys.gd")
const Ships := preload("res://scripts/ships.gd")
const SaveGame := preload("res://scripts/savegame.gd")
const Cmdline := preload("res://scripts/cmdline.gd")
const Deposits := preload("res://scripts/deposits.gd")
const BuildHints := preload("res://scripts/buildhints.gd")
const PauseMenu := preload("res://scripts/pausemenu.gd")
const Dialogs := preload("res://scripts/dialogs.gd")
const Maps := preload("res://scripts/maps.gd")

const AUTOSCROLL_WIDTH := 10.0  # VIEW.AUTOSCROLL_WIDTH
static var pending_load := ""  # set before reloading the scene to load a game
const TILE_W := 64.0
const TILE_H := 32.0
const CHUNK := 16
const ZOOM_MIN := 0.25
const ZOOM_MAX := 2.0
const SCROLL_SPEED := 900.0
const ROTATIONS := [45, 135, 225, 315]
# FIFE camera rotation R turns the map by -R: screen = ((a x + b y) * 32, (c x + d y) * 16)
const BASIS := {45: [1, 1, -1, 1], 135: [-1, 1, -1, -1], 225: [-1, -1, 1, -1], 315: [1, -1, 1, 1]}
# UH BUILDINGS.ACTION.action_offset_dict, sorted by letter (the order matters)
const ROAD_OFFSETS := [["a", Vector2i(0, -1)], ["b", Vector2i(1, 0)], ["c", Vector2i(0, 1)],
	["d", Vector2i(-1, 0)], ["e", Vector2i(1, -1)], ["f", Vector2i(1, 1)],
	["g", Vector2i(-1, 1)], ["h", Vector2i(-1, -1)]]
const OK_TINT := Color(0.75, 1.0, 0.75, 0.8)
const BAD_TINT := Color(1.0, 0.45, 0.45, 0.7)

var world: Dictionary
var pages: Array[Texture2D] = []
var ground := {}        # Vector2i -> ground id
var occupied := {}      # Vector2i -> object dictionary
var objects: Array = [] # {kind, set, origin, rot, sprite}; kind: building name, tree, ambient
var _next_oseq := 0  # numbers the objects in the order of objects
var roads := {}         # Vector2i -> road action ("ac", "single", ...)
var trees_at := {}      # Vector2i -> tree object (for the forest litter)
var constructible := {}
var view_rot := 45
var camera: Camera2D
var sea: Node2D
var hud_dirty := true  # the top bar and the build menu need an update (see _run_ticks)
var depth_shade  # depthshade.gd: darker water away from the islands
var map_edge  # mapedge.gd: the sea beyond where ships may sail is darker
var chunks: Array = []
var fields: Node2D      # forest litter and roads (UH LAYERS.FIELDS)
# fields is drawn in diagonal bands of FIELD_BAND depths: all litter bands first, then all
# road bands, each in depth order - the same order as one sorted drawing, but a new tree
# or road redraws only its band
const FIELD_BAND := 8
var _litter_bands: Array = []
var _road_bands: Array = []
var _band_reach := 0
var objects_layer: Node2D
var preview: Node2D     # road under construction
var ghost: Sprite2D
var build_type := ""
var _single_trails: Array = []  # times of single-tile trails (DRAG_ROADS_HINT)
var build_rot := 45      # rotation of the building being placed
var trail_rot := 45      # which way a drawn trail bends (R while dragging flips it)
var road_start = null   # Vector2i while dragging a trail
var road_path: Array = []
var dragging := false
var sim
var tick_rate := 16
var tick_acc := 0.0
## The animals' clock: smooth, stopped by the pause, at most twice as fast as normal (game
## ticks come unevenly when the game is busy or fast, and the animals jerked with them).
var animal_ms := 0.0
const ANIMALS_FASTEST := 2.0
var unit_sprites := {}  # unit dictionary -> Sprite2D
var growing := {}       # trees in their growing animation -> true
var working := {}       # buildings with work images that work now: id -> building
var area_layer: Node2D  # settlement border while building
var _anim_timer := 0.0
var next_id := 0
var view_rng := RandomNumberGenerator.new()  # looks only (which tent image); the same on every computer
var look_rng := RandomNumberGenerator.new()  # the build preview's look (this computer's only)
var animated := {}      # buildings with animated images (main square, fish): id -> object
var fish_layer: Node2D  # fish deposits swim below the ships (UH LAYERS.FIELDS)
var hover := []         # objects under the demolish tool
var drag_start = null   # tile where a drag began: houses, fields (BuildableRect), tearing
var drag_ghosts: Array = []  # the preview of a dragged area: sprites
var selected = null     # object shown in the panel
var multi                # selection.gd: several selected things, the groups
var place_panel          # placepanel.gd: what is being built
var related_from = null       # the building whose related one is being built
var pipette := false     # PipetteTool: the next click takes the kind of a building
var owner_highlight := false  # TILE_OWNER_HIGHLIGHT
var health_for_all := false   # HEALTH_BAR
var coords_tip := false       # COORD_TOOLTIP
# LastActivePlayerSettlementManager: the settlement under the mouse (any) and the last of
# the player's the mouse was over (a new one counts at once); was_none: off it now
var hover_settlement = null
var last_settlement = null
var hovered_was_none := true
var ring_layer: Node2D
var bar_layer: Node2D   # health bars (Unit.draw_health)
var combatfx            # combatfx.gd: smoke, splashes, hits, ships going under
var wakes               # wakes.gd: foam at the bows and behind the sterns
var seagulls            # seagulls.gd: a flock now and then
var wind                # wind.gd: a gust through some trees now and then
var range_layer: Node2D  # tiles in range of the selected building
var range_cells := {}    # Vector2i -> true
var range_tinted := []   # sprites of the objects in that range
var status_layer: Node2D
var grid_layer: Node2D
var islands: Array = []    # island index -> its tiles (sim.island_of the other way)
var ais: Array = []        # the AI players (scripts/ai/aiplayer.gd)
var translucent: Array = []  # TRANSLUCENCY: the buildings made translucent (T again undoes it)
var translucency_on := false  # T is on: trees, mountains and mines built or grown later are see-through too
var _status_timer := 0.0
const HUD_SECONDS := 0.1  # the top bar at most this often (at 20x something changes every frame)
var _hud_timer := HUD_SECONDS
var tex_cache := {}       # atlas region -> AtlasTexture, made once
var status_sprites := {}  # building id -> Sprite2D of its status icon
var tree_start = null     # Vector2i while dragging a tree rectangle
var sea_cells := {}     # Vector2i -> true: the open sea and the water connected to it
var quick := false      # previews/tests: the warehouse stands at the start, no ship
var ui: UI
var ships: Ships
var saves: SaveGame
var commands  # commands.gd: what the player orders
var scenario  # scenario.gd: the scenario's events (none in a free game)
var tutorial = null  # tutorial.gd: Tutorial 1's task card (null in other games)
var editor = null  # editor.gd while the map editor runs (--editor=ID or the menu's Editor)
var logbook  # logbook.gd: the captain's log (entries, statistics, message history)
var loading = null  # loading.gd while the game is being made (the player's games only)
var halted := false  # a save that failed to load: the game behind its message does not run
var cmd: Cmdline
var deposits: Deposits
var hints: BuildHints
var pause_menu: PauseMenu
var help_layer = null  # the open help dialog (F1, the pause menu's Help)
var fog = null  # fog.gd: the unexplored map's dark (only when the game has it)
var _fogged := {}  # chunk -> objects hidden in the dark (shown when their cell is seen)


func to_screen(p: Vector2) -> Vector2:
	var m: Array = BASIS[view_rot]
	return Vector2((m[0] * p.x + m[1] * p.y) * TILE_W / 2, (m[2] * p.x + m[3] * p.y) * TILE_H / 2)


func to_tile(s: Vector2) -> Vector2:
	var m: Array = BASIS[view_rot]
	var a := s.x / (TILE_W / 2)
	var b := s.y / (TILE_H / 2)
	var det: float = m[0] * m[3] - m[1] * m[2]
	return Vector2((m[3] * a - m[1] * b) / det, (-m[2] * a + m[0] * b) / det)


## Draw order: back (top of the screen) first.
func depth(p: Vector2) -> float:
	var m: Array = BASIS[view_rot]
	return (m[2] * p.x + m[3] * p.y) + (m[0] * p.x + m[1] * p.y) * 0.001


## FIFE getIndexByAngle: instance rotation + camera rotation, nearest of the four
## image angles; a tie takes the lower one.
func image_rotation(instance_rot: int) -> int:
	var a := posmod(instance_rot + view_rot, 360)
	if a < 45 or a > 315:
		var up := posmod(45 - a, 360)
		var down := posmod(a - 315, 360)
		return 45 if up < down else 315
	var lower := 45 + int((a - 45) / 90) * 90
	return lower + 90 if (lower + 90 - a) < (a - lower) else lower


func _ready() -> void:
	Cursors.install()
	Settings.apply_display()
	Audio.clear_loops()
	ui = UI.new(self)
	multi = preload("res://scripts/selection.gd").new(self)
	place_panel = preload("res://scripts/placepanel.gd").new(self)
	ships = Ships.new(self)
	saves = SaveGame.new(self)
	commands = preload("res://scripts/commands.gd").new(self)
	scenario = preload("res://scripts/scenario.gd").new(self)
	logbook = preload("res://scripts/logbook.gd").new(self)
	cmd = Cmdline.new(self)
	deposits = Deposits.new(self)
	hints = BuildHints.new(self)
	pause_menu = PauseMenu.new(self)
	get_tree().set_auto_accept_quit(false)  # closing the window asks first (_ask_quit)
	var text := FileAccess.get_file_as_string("res://gen/world.json")
	world = JSON.parse_string(text)
	Lang.localize_world(world)  # names, tooltips, messages in the game's language
	if OS.get_cmdline_user_args().is_empty():  # a player's game (not a test): the loading screen
		loading = preload("res://scripts/loading.gd").new(self, world.tier_names.size())
	await _stage("session_create_world")
	for i in int(world.pages):  # every page loads when first needed (each map uses only its tiles)
		pages.append(null)
	for g in world.constructible:
		constructible[int(g)] = true
	var args := cmd.cmdline()
	var load_in_game := pending_load != ""
	if pending_load != "":  # a game loaded in the game (pause menu, the network): not the command line's
		args.loadfrom = pending_load
	_new_game_options(args)
	if args.has("scenario"):  # --scenario=tutorial_en, or a name (_find_scenario): its English file
		args.scenario = scenario.find(str(args.scenario))
	if args.has("scenario") and not args.has("loadfrom") and not args.has("map"):
		args.map = scenario.map_of(str(args.scenario))  # Session.load: the scenario's map
	if args.has("scenario") and not args.has("loadfrom") and not args.has("seed") and scenario.fixed_seed(str(args.scenario)) >= 0:
		args.seed = str(scenario.fixed_seed(str(args.scenario)))  # (--seed=N still tries another)
	await _stage("load_objects")
	_use_map(args)
	_request_pages()
	_use_player(args)
	if args.has("rot"):
		view_rot = int(args.rot)

	sim = preload("res://scripts/sim.gd").new(world, roads)
	_sync_player()
	sim.walkable = _walkable
	sim.land = func(p): return ground.has(p)
	sim.water = _water
	sim.beach_edge = func(p): return ground.get(p, -1) == 5  # GROUND.COAST_SOUTH
	sim.settler_ruined.connect(_on_settler_ruined)
	sim.settler_level_changed.connect(_on_settler_level)
	sim.settlement_founded.connect(func(st):  # _on_new_settlement_created
		if st.owner != sim.me:
			_tell_settlement.call_deferred(st)
			return
		last_settlement = st
		hovered_was_none = false)
	sim.settlement_range_changed.connect(func(_st, _cells):
		if owner_highlight:
			area_layer.queue_redraw())
	sim.unit_removed.connect(_on_unit_removed)
	sim.building_changed.connect(_on_building_changed)
	sim.unit_added.connect(_on_unit_added)
	sim.inventory_changed.connect(func(): hud_dirty = true)  # drawn once per frame
	sim.ship_added.connect(ships.on_ship_added)
	sim.trader_added.connect(ships.on_trader_added)
	Audio.specials = world.sounds_special
	sim.unit_working.connect(_on_unit_working)
	sim.resource_produced.connect(_on_resource_produced)
	sim.combat.shot.connect(_on_shot)
	sim.combat.pirate_added.connect(ships.on_pirate_added)
	sim.combat.fired.connect(ships.on_fired)
	sim.combat.impact.connect(func(p, hit): combatfx.impact(p, hit))
	sim.combat.damaged.connect(ships.on_damaged)
	sim.combat.sunk.connect(ships.on_sunk)
	sim.combat.shot_down.connect(_on_shot_down)
	sim.combat.building_hit.connect(func(b):  # BasicBuilding.health_bar_shown
		if sim.building_owner(b) == sim.me or ships.attacked_by_player(b):
			b.bar_until = Time.get_ticks_msec() + ships.HEALTH_DISPLAY_MS
			ships.hit_buildings[int(b.id)] = b)
	# battle music: the local player's ships fire or are hit, its buildings are hit (not when
	# its warehouses and towers fire on their own: pirates passing by, often), and only
	# where the view shows it (the pirate meets some ship of his every few minutes)
	sim.combat.fired.connect(func(ship, _dest, _side): if _mine(ship) and _battle_seen(sim.combat.pos(ship)): Audio.battle_heard())
	sim.combat.impact.connect(func(p, hit): if hit is Dictionary and _mine(hit) and _battle_seen(p): Audio.battle_heard())
	sim.combat.building_hit.connect(func(b): if sim.building_owner(b) == sim.me and _battle_seen(Vector2(b.origin)): Audio.battle_heard())
	sim.combat.battery_fired.connect(func(b, dest): combatfx.battery(b, dest))
	sim.combat.tower_fired.connect(func(b, dest): combatfx.battery(b, dest))
	sim.message.connect(ui.add_message)
	sim.custom_message.connect(ui.add_custom)
	sim.diplomacy_changed.connect(func(old_state, new_state, a, b):  # IngameGui notify_change
		var pa = sim.player_by_id(a)
		var pb = sim.player_by_id(b)
		ui.add_message("DIPLOMACY_STATUS_%s_%s" % [old_state.to_upper(), new_state.to_upper()], null,
			{"player1": pa.name if pa != null else a, "player2": pb.name if pb != null else b})
		ui.diplomacy_refresh())
	sim.player_level_changed.connect(_on_player_level)
	sim.tier_reached.connect(update_looks)
	sim.sea = func(p): return sea_cells.has(p)
	sim.object_at = func(p): return occupied.get(p)

	await _stage("world_init_water")
	_add_sea()
	await _stage("world_load_map")
	_add_ground()
	_find_sea()
	var wb: Array = world.bounds
	sim.set_sea_grid(sea_cells, Rect2i(int(wb[0]), int(wb[1]), int(wb[2]) - int(wb[0]), int(wb[3]) - int(wb[1])))
	islands = deposits.find_islands()  # island index -> its tiles
	for i in islands.size():
		for c in islands[i]:
			sim.island_of[c] = i
	# as in the FIFE fork; not in the editor, whose islands change while it runs
	if OS.get_environment("UH_DEPTH_SHADING") != "0" and not args.has("editor"):
		depth_shade = preload("res://scripts/depthshade.gd").new()
		depth_shade.z_index = -3  # over the sea images, under the island tiles
		add_child(depth_shade)
		depth_shade.setup(self, ground, world.sea)
	if not args.has("editor"):  # where ships may sail: the sea beyond is darker
		map_edge = preload("res://scripts/mapedge.gd").new(self, str(args.get("edge", "dark")))
		add_child(map_edge)
	await _stage("world_load_buildings")
	wakes = preload("res://scripts/wakes.gd").new(self)  # foam on the open sea, under the islands
	fields = Node2D.new()
	fields.z_index = -1
	add_child(fields)
	_make_field_bands()
	grid_layer = Node2D.new()  # GRID (G): the fork's GridRenderer on the ground layer
	grid_layer.z_index = -1
	grid_layer.visible = false
	grid_layer.draw.connect(_draw_grid)
	add_child(grid_layer)
	fish_layer = Node2D.new()
	fish_layer.z_index = -1
	add_child(fish_layer)
	objects_layer = Node2D.new()
	objects_layer.y_sort_enabled = true
	add_child(objects_layer)
	status_layer = Node2D.new()
	status_layer.z_index = 2
	add_child(status_layer)
	preview = Node2D.new()
	preview.z_index = 1
	preview.draw.connect(_draw_preview)
	add_child(preview)
	ring_layer = Node2D.new()
	ring_layer.z_index = -1
	ring_layer.draw.connect(ships.draw_ring)
	add_child(ring_layer)
	range_layer = Node2D.new()
	range_layer.z_index = -1
	range_layer.draw.connect(_draw_range)
	add_child(range_layer)
	area_layer = Node2D.new()
	area_layer.z_index = -1
	area_layer.draw.connect(_draw_area)
	add_child(area_layer)
	bar_layer = Node2D.new()  # health bars over the ships
	bar_layer.z_index = 2
	bar_layer.draw.connect(ships.draw_health)
	add_child(bar_layer)
	combatfx = preload("res://scripts/combatfx.gd").new(self)
	seagulls = preload("res://scripts/seagulls.gd").new(self)
	wind = preload("res://scripts/wind.gd").new(self)

	camera = Camera2D.new()
	add_child(camera)
	set_view_zoom(1.0)
	add_to_group("ui_scale")
	if args.has("loadfrom"):
		if SaveGame.read(args.loadfrom).is_empty():  # broken, or saved by a newer version
			if not load_in_game:  # --loadfrom: the test fails
				printerr("cannot load ", args.loadfrom, " (broken, or saved by a newer version)")
				get_tree().quit(1)
				return
			# a network game's save or one loaded in the game: told, then back to the menu
			pending_load = ""
			SaveGame.forget()  # the next network game's save comes to the same path
			halted = true  # the default map behind the dialog must not play (nor autosave)
			_loading_done()  # the loading screen would cover the dialog
			var newer: bool = int(SaveGame.details(args.loadfrom).version) > SaveGame.SAVE_VERSION
			Dialogs.confirm(self, "Failed to start/load the game",
				"This game was saved with a newer version of To The Unknown. Update the game to load it." if newer else
				"The game you selected could not be started. The savegame might be broken or has been saved with an earlier version.",
				func():
					Net.leave()  # a network game cannot go on without the save
					get_tree().change_scene_to_file("res://scenes/menu.tscn"), false)
			return
		pending_load = args.loadfrom
	if pending_load != "":
		var path := pending_load
		pending_load = ""
		await _stage("world_load_stuff")
		Net.before_load(self)
		saves.load_game(path)
		_start_fog(args)
		scenario.start()
		await _pages_loaded()  # as for a new game: no pictures loaded in the first minutes' frames
		await _stage("session_load_gui")
		await _stage("session_finish")
		_loading_done()
		cmd.run_cmdline(args)
		Net.attach(self)
		return
	await _stage("world_load_stuff")
	if args.has("editor"):
		await _start_editor(args)
		return
	if not (args.has("seed") and args.seed == "none"):
		var seed := int(args.get("seed", "1"))
		var density := float(args.get("density", "1"))  # natural_resource_multiplier
		deposits.place_resource_deposits(seed, density)
		preload("res://scripts/nature.gd").generate(ground, world.nature, seed,
				func(kind, set, cell, rot):
					if kind != "fishdeposit" and occupied.has(cell):
						return  # a clay deposit or a mountain is there
					var o := _add_object(kind, set, cell, rot)
					if kind in ["tree", "fishdeposit"]:
						sim.add_building(o, kind == "tree")
						if kind == "tree":
							sim.animals.on_new_tree(o)  # an animal at every ~16th tree
						_update_sprite(o),
				func(p): return world.coastline.has(float(ground[p])),
				_fish_fits, world.buildings.fishdeposit.weights, density)
	await _stage("world_load_units")
	sim.animals.start()
	if not args.has("notrader"):  # MapSettingsFreeTraderEnabled: his ships appear on a new map
		sim.trader.start()
	if not args.has("nopirate"):  # MapSettingsPirateEnabled (on by default)
		sim.pirate.start()
	sim.disasters.enabled = not args.has("nodisasters")  # MapSettingsDisastersEnabled
	if args.has("hidden") and not str(args.get("scenario", "")).get_file().begins_with("tutorial"):
		sim.explore.enable()  # the unexplored map: before the players' ships are added
	quick = args.has("autotest") or args.has("quickstart")
	await _stage("session_load_gui")
	if quick:
		# as if the warehouse had been built from the ship, which then unloaded its goods
		var start := _find_spot("warehouse")
		_place("warehouse", start)
		for r in world.start.ship:
			sim.inventory[r] = int(world.start.ship[r])
		sim.pay(world.buildings.warehouse.costs)
		camera.position = to_screen(Vector2(start) + Vector2(1, 1))
	else:
		# UH World.init_new_world: the player starts with a ship carrying the start goods
		# a tutorial's ship starts out at sea: sailing to the coast is its first lesson
		var clear := float(world.ship_units.HUKER_SHIP.radius) + 3.0 \
			if str(args.get("scenario", "")).get_file().begins_with("tutorial") else 0.0
		var at := ships.ship_start(int(args.get("seed", "1")), clear) if not sim.explore.enabled \
			else ships.ship_start_near_island(int(args.get("seed", "1")))  # the unexplored map: near a good island
		var ship: Dictionary = sim.add_ship(at, world.start.ship)
		_add_ai_players(int(args.get("ai", "0")), int(args.get("seed", "1")), str(args.get("aidiff", "easy")),
			str(args.get("aipers", "")))
		camera.position = to_screen(Vector2(ship.cell))
		ui.add_toolbar()
		ui.select(ship)
		multi.groups[1] = [ship]  # init_new_world: the first unit group
	if quick:
		ui.add_toolbar()
	_start_fog(args)
	await _pages_loaded()
	await _stage("session_finish")
	_refresh_view()
	prepare_turns()
	if loading != null and not quick:
		# the first second of a new game while the loading screen still shows: the pirate's,
		# the trader's, the AI players' and the animals' first searches all fall into its
		# first ticks (up to ~0.4 s in one frame); the game is the same, it starts a second in
		for i in WARM_TICKS:
			sim.step()
	Audio.start_game_music()  # Sound.check_music(refresh_playlist): in-game tracks next
	_update_listener()
	await _loading_done()
	if not quick:
		ui.add_message("NEW_WORLD")  # its voice once the map is seen, not under the loading screen
	if args.has("scenario") and scenario.load_file(str(args.scenario)):
		scenario.start()
	cmd.run_cmdline(args)
	Net.attach(self)


## EditorSession: the map only, no time passes (StartGameOptions.create_editor_load: no
## trader, pirate, disasters or nature; the players' ships are removed).
func _start_editor(args: Dictionary) -> void:
	editor = preload("res://scripts/editor.gd").new(self)
	sim.disasters.enabled = false
	await _stage("session_load_gui")
	ui.add_toolbar()
	editor.setup()
	await _pages_loaded()
	await _stage("session_finish")
	_refresh_view()
	Audio.start_game_music()
	_update_listener()
	await _loading_done()
	cmd.run_cmdline(args)


## MainListener._may_quit: closing the window during a game asks whether to save first
## (QuitSessionDialog "Quit Game"); the game waits meanwhile.
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_ask_quit()


## The game ends (quit, back to the menu, another game): the simulation, its parts and
## the AI players keep each other alive through lambdas and bound callables in their
## lists (scheduled calls, walks, units); empty them all so nothing stays in memory.
func _exit_tree() -> void:
	if saves != null:
		saves.finish_writing()  # an autosave still being written
	if Net.main == self:  # back to the menu (a reload for the network forgets the game first)
		Net.leave()
	if perflog != null:
		perflog.stop()
		perflog = null
	if sim == null:
		return
	var parts: Array = [sim, sim.trader, sim.animals, sim.shipyard, sim.disasters, sim.combat, sim.pirate, sim.routes]
	for ai in ais:
		parts.append(ai)
		parts.append_array(ai.settlement_managers)
		for sm in ai.settlement_managers:
			parts.append_array([sm.village_builder, sm.production_builder, sm.production, sm.resource_manager, sm.production.chains])
		parts.append_array(ai.islands.values())
	# computed properties (getters over other parts) are not touched
	var computed := ["gold", "inventory", "storage_limit", "settler_level", "max_tier_notified", "sim",
		"slots", "income", "expenses", "history"]
	for o in parts:
		if o == null:
			continue
		for prop in o.get_property_list():
			if not (prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) or prop.name in computed:
				continue
			var v = o.get(prop.name)
			if v is Array:
				v.clear()
			elif v is Dictionary and not v.is_read_only():
				v.clear()
			elif v is RefCounted:
				o.set(prop.name, null)
	for ai in ais:  # their sim is a plain reference (the parts' are weak getters)
		ai.sim = null
	ais.clear()
	sim = null


var _quitting := false
var _quit_speed := 16


func quitting() -> bool:
	return _quitting


## The speed a saved game goes on with (not the pause of the menu or the question).
func speed_to_save() -> int:
	if _quitting:
		return _quit_speed
	return pause_menu.speed_before() if pause_menu.is_open() else tick_rate
const WARM_TICKS := 16  # one second of a new game runs during the loading screen
var perflog  # the slow frame log (perflog.gd)
var toolwatch  # toolwatch.gd: no free trader, too few tools left for the toolmaker's chain


func _ask_quit() -> void:
	if loading != null or sim == null or _quitting or halted:
		Shutdown.quit(get_tree())
		return
	if editor != null:  # the fork quits at once; here only an unsaved map is asked about
		editor.ask_leave(func(): Shutdown.quit(get_tree()))
		return
	if not saves.unsaved():  # just saved or loaded: nothing to lose
		Shutdown.quit(get_tree())
		return
	saves.take_screen()
	_quitting = true
	var speed := tick_rate  # the pause menu's own pause comes back with it
	_quit_speed = pause_menu.speed_before() if pause_menu.is_open() else tick_rate
	suggest_speed(0)
	Dialogs.quit_session(self, "Quit Game", _quit_choice.bind(speed))


func _quit_choice(choice: String, speed: int) -> void:
	if choice == "save":
		var back := func():  # the save dialog closed without saving: on with the game
			_quitting = false
			suggest_speed(speed)
		pause_menu.save_then(func():
			await get_tree().create_timer(1.5).timeout  # "Your game has been saved." is seen
			Shutdown.quit(get_tree()), back)
	elif choice == "discard":
		Shutdown.quit(get_tree())
	else:
		_quitting = false
		suggest_speed(speed)


## LoadingProgress.broadcast: the loading screen shows the stage and a frame is drawn
## (only with the loading screen; tests and previews load in one go as before).
func _stage(name: String) -> void:
	if loading == null:
		return
	loading.next(name)
	await get_tree().process_frame


## The game is there: the loading screen goes after the first frame of it.
func _loading_done() -> void:
	if loading == null:
		return
	var l = loading
	loading = null
	await get_tree().process_frame
	l.finish()


## One image from an atlas page, placed like UH's place_image: centred on the anchor,
## shifted up so the anchor is the middle of the footprint. HD images count half.
func draw_image(ci: CanvasItem, e: Array, anchor: Vector2, tint := Color.WHITE) -> void:
	var s: float = e[5]
	var w := roundf(_full_w(e) * s)
	var h := roundf(_full_h(e) * s)
	var center := anchor + Vector2(0, int(w) / 4 - int(h) / 2)
	var rect := Rect2(center - Vector2(w, h) / 2, Vector2(w, h))
	if e.size() > 6:  # trimmed: only the part of the image that is not transparent
		rect = Rect2(rect.position + Vector2(e[6], e[7]) * s, Vector2(e[3], e[4]) * s)
	ci.draw_texture_rect_region(page(int(e[0])), rect, Rect2(e[1], e[2], e[3], e[4]), tint)


## Translucent water sets (fork: horizons/world/ground.py setTileOverlap(False)): the sea
## shows through them, so they are drawn only as their cell's diamond.
const TRANSLUCENT_GROUND := ["ts_shallow0+", "ts_shallow-deep0+", "ts_beach-shallow-waves0+"]
## The water animation of the fork (horizons/util/loaders/water.py): the sea and the surf
## share one clock, so every tile moves in step.
const WATER_SYNCED := ["ts_deep0+", "ts_beach-shallow-waves0+"]
const GROUND_INSET := 3.0  # texels the diamond's texture coordinates keep from its edge


var _wave_kinds := {}       # surf tile key (action and view) -> its index in waves.gdshader
var _waves_material: ShaderMaterial


## The surf's kind for waves.gdshader, or -1 for any other tile.
func wave_kind(tile: Dictionary) -> int:
	return int(_wave_kinds.get(tile.get("key", ""), -1))


func waves_material() -> ShaderMaterial:
	if _waves_material != null:
		return _waves_material
	var rects := PackedVector4Array()
	rects.resize(384)
	for key in world.tiles:
		var t: Dictionary = world.tiles[key]
		if not str(key).begins_with("ts_beach-shallow-waves0+") or t.frames.size() != 32 or _wave_kinds.size() >= 12:
			continue
		if t.frames.any(func(e): return int(e[0]) != int(t.frames[0][0])):
			continue  # not on one page: drawn as before
		var k := _wave_kinds.size()
		_wave_kinds[key] = k
		t["key"] = key
		var size := page(int(t.frames[0][0])).get_size()
		for f in 32:
			var e: Array = t.frames[f]
			rects[k * 32 + f] = Vector4(e[1] / size.x, e[2] / size.y, e[3] / size.x, e[4] / size.y)
	_waves_material = ShaderMaterial.new()
	_waves_material.shader = preload("res://scripts/waves.gdshader")
	_waves_material.set_shader_parameter("rects", rects)
	return _waves_material


static func is_translucent_ground(key: String) -> bool:
	return TRANSLUCENT_GROUND.any(func(k): return key.begins_with(k))


static func is_water_synced(key: String) -> bool:
	return WATER_SYNCED.any(func(k): return key.begins_with(k))


## The screen corners of the map area lo..hi (cell edges), as top, right, bottom, left.
func ground_diamond(lo: Vector2, hi: Vector2) -> PackedVector2Array:
	var pts := [to_screen(lo), to_screen(Vector2(hi.x, lo.y)), to_screen(hi), to_screen(Vector2(lo.x, hi.y))]
	var out := PackedVector2Array([pts[0], pts[0], pts[0], pts[0]])
	for q in pts:
		if q.y < out[0].y:
			out[0] = q
		if q.x > out[1].x:
			out[1] = q
		if q.y > out[2].y:
			out[2] = q
		if q.x < out[3].x:
			out[3] = q
	return out


## A ground image as the diamond of its cells (fork FIFE patch 0016): neighbouring tiles
## share their corners exactly, so nothing shows between them at any zoom. The image's
## diamond is its lower part (width x width / 2); the texture coordinates stay a few
## texels inside it, where filtering never reaches the transparent outside.
func draw_diamond(ci: CanvasItem, e: Array, corners: PackedVector2Array, color := Color.WHITE) -> void:
	var x: float = e[1]
	var y: float = e[2]
	var w: float = e[3]
	var h: float = e[4]
	var top := y + h - w / 2.0
	var mid := Vector2(x + w / 2.0, top + w / 4.0)
	var tex := page(int(e[0]))
	var size := tex.get_size()
	var i := GROUND_INSET
	var uvs := PackedVector2Array([Vector2(mid.x, top + i) / size, Vector2(x + w - 2 * i, mid.y) / size,
		Vector2(mid.x, y + h - i) / size, Vector2(x + 2 * i, mid.y) / size])
	ci.draw_primitive(corners, PackedColorArray([color, color, color, color]), uvs, tex)


## The size of the image before its transparent border was trimmed (Packer trim).
static func _full_w(e: Array) -> float:
	return float(e[8]) if e.size() > 6 else float(e[3])


static func _full_h(e: Array) -> float:
	return float(e[9]) if e.size() > 6 else float(e[4])


func _add_sea() -> void:
	sea = Node2D.new()
	sea.z_index = -3
	add_child(sea)
	sea.draw.connect(_draw_sea)
	# the animated sea (fork: one 32 frame image for every block, in step); only the blocks
	# around the view are drawn, again when a frame changes or the view leaves them
	var timer := Timer.new()
	timer.wait_time = 0.04
	timer.timeout.connect(func():
		var tile: Dictionary = world.tiles["%s+%d" % [world.sea_tile, image_rotation(0)]]
		var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
		if not _sea_area.encloses(view):
			sea.queue_redraw())
	timer.autostart = true
	sea.add_child(timer)


var _sea_order := []       # [view rotation, sea blocks back to front]
var _sea_for = null        # the sea tile its material was made for


func _sea_material(tile: Dictionary) -> void:
	if is_same(_sea_for, tile):
		return
	_sea_for = tile
	var pages_used := []
	for e in tile.frames:
		if not int(e[0]) in pages_used:
			pages_used.append(int(e[0]))
	if tile.frames.size() != 32 or pages_used.size() > 3:
		sea.material = null  # not the fork's sea: still
		return
	var m := ShaderMaterial.new()
	m.shader = preload("res://scripts/sea.gdshader")
	var rects := PackedVector4Array()
	var page_of := PackedFloat32Array()
	for e in tile.frames:
		var size := page(int(e[0])).get_size()
		rects.append(Vector4(e[1] / size.x, e[2] / size.y, e[3] / size.x, e[4] / size.y))
		page_of.append(pages_used.find(int(e[0])))
	for i in pages_used.size():
		m.set_shader_parameter(["page_a", "page_b", "page_c"][i], page(pages_used[i]))
	m.set_shader_parameter("rects", rects)
	m.set_shader_parameter("page_of", page_of)
	sea.material = m
var _sea_area := Rect2()   # where its blocks are drawn (the view and a margin)


func _draw_sea() -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_sea_timed()
	PerfLog.timed("sea drawn", t)


func _draw_sea_timed() -> void:
	var tile: Dictionary = world.tiles["%s+%d" % [world.sea_tile, image_rotation(0)]]
	var frame: Array = tile.frames[0]  # sea.gdshader shows the frame of the moment
	_sea_material(tile)
	# the 10x10 block starts at (x + 1, y - 9) of its anchor, see World._init_water
	var mid := func(a): return Vector2(a[0] + 1 + 4.5, a[1] - 9 + 4.5)
	if _sea_order.is_empty() or _sea_order[0] != view_rot:
		var blocks: Array = world.sea.duplicate()
		blocks.sort_custom(func(a, b): return depth(mid.call(a)) < depth(mid.call(b)))
		_sea_order = [view_rot, blocks.map(func(a): return to_screen(mid.call(a)))]
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	_sea_area = view.grow(maxf(view.size.x, view.size.y) / 2.0)
	var half := Vector2(TILE_W * 10, TILE_H * 10) / 2.0  # a block's image around its middle
	for at in _sea_order[1]:
		if _sea_area.intersects(Rect2(at - half, half * 2.0)):
			draw_image(sea, frame, at)


## The frame of an animated ground image at time t (ms).
static func ground_frame_index(tile: Dictionary, t: int) -> int:
	var ends: Array = tile.ends
	if ends.size() <= 1:
		return 0
	var at := t % int(ends[-1])
	for i in ends.size():
		if at < int(ends[i]):
			return i
	return ends.size() - 1


static func ground_frame(tile: Dictionary, t: int) -> Array:
	return tile.frames[ground_frame_index(tile, t)]


func _add_ground() -> void:
	for g in world.ground:
		var p := Vector2i(int(g[0]), int(g[1]))
		ground[p] = int(g[2])
		var frames: int = world.tiles[g[3] + "+45"].frames.size()
		ground_chunk(p).add_tile(p, g[3], int(g[4]), int(g[2]), frames)


var chunk_at := {}  # chunk coordinates -> the ground_chunk.gd of those tiles


## The block of ground tiles a tile belongs to (made when there is none: the map editor
## lays tiles where there were none; then sorted into the draw order with _order_chunks).
func ground_chunk(p: Vector2i):
	var c := Vector2i(floori(p.x / float(CHUNK)), floori(p.y / float(CHUNK)))
	if not chunk_at.has(c):
		var chunk := preload("res://scripts/ground_chunk.gd").new()
		chunk.main = self
		chunk.z_index = -2
		chunk.set_meta("middle", Vector2(c) * CHUNK + Vector2.ONE * (CHUNK / 2.0))
		chunk_at[c] = chunk
		chunks.append(chunk)
		add_child(chunk)
	return chunk_at[c]


## The chunks back to front, right above the sea.
func _order_chunks() -> void:
	chunks.sort_custom(func(a, b): return depth(a.get_meta("middle")) < depth(b.get_meta("middle")))
	for i in chunks.size():
		move_child(chunks[i], sea.get_index() + 1 + i)


## Everything that depends on the view rotation.
func _refresh_view() -> void:
	sea.queue_redraw()
	if depth_shade != null:
		depth_shade.rebuild()
	if map_edge != null:
		map_edge.queue_redraw()
	_order_chunks()
	for c in chunks:
		c.rebuild()
	_turn_sprites()
	redraw_fields()
	area_layer.queue_redraw()
	range_layer.queue_redraw()
	preview.queue_redraw()
	if ghost:
		ghost.queue_free()
		ghost = null
		if build_type not in ["", "trail", "demolish", "tree"]:
			ghost = _new_ghost(build_type)
	_update_ghost()


## The other three view rotations worked out ahead of time, so that turning the view
## does not stall on a big map: the deep water's mesh while the loading screen shows, the
## ground blocks a few each frame once the game runs (_prepare_some_turns).
var _turns_to_prepare: Array = []  # [ground block, view rotation]


func prepare_turns() -> void:
	_turns_to_prepare.clear()
	var at := ROTATIONS.find(view_rot)
	for step in [2, -1, 1]:  # taken from the back: the neighbouring views first
		var r: int = ROTATIONS[posmod(at + step, 4)]
		if depth_shade != null:
			depth_shade.prepare(r)
		for c in chunks:
			_turns_to_prepare.append([c, r])


func _prepare_some_turns() -> void:
	var until := Time.get_ticks_usec() + 3000
	while not _turns_to_prepare.is_empty() and Time.get_ticks_usec() < until:
		var e: Array = _turns_to_prepare.pop_back()
		if is_instance_valid(e[0]):
			e[0].prepare(e[1])


## After a turn only the objects in and around the view get their new images at once;
## the others are hidden and catch up a few each frame (_turn_some_sprites), so that a
## turn costs the same however many buildings and trees the map has.
var _sprites_to_turn: Array = []


func _turn_sprites() -> void:
	var near := seen_rect()
	near = near.grow_individual(near.size.x / 2, near.size.y / 2, near.size.x / 2, near.size.y)
	_sprites_to_turn.clear()
	for o in objects:
		var at := to_screen(_middle(o.kind, o.origin, o.rot))
		if near.has_point(at):
			o.sprite.visible = not fogged(o)
			_update_sprite(o)
		else:
			o.sprite.visible = false
			o.sprite.position = at - Vector2(0, float(o.sprite.get_meta(&"lift", 0.0)))
			_sprites_to_turn.append(o)


func _turn_some_sprites() -> void:
	if _sprites_to_turn.is_empty():
		return
	var until := Time.get_ticks_usec() + 2000
	while not _sprites_to_turn.is_empty() and Time.get_ticks_usec() < until:
		var o: Dictionary = _sprites_to_turn.pop_back()
		if o.get("removed", false) or not is_instance_valid(o.sprite):
			continue
		_update_sprite(o)
		o.sprite.visible = not fogged(o)


## The part of the world the camera shows, from the camera itself: right after a turn
## the viewport has not followed it yet.
func seen_rect() -> Rect2:
	var size: Vector2 = get_viewport().get_visible_rect().size / camera.zoom
	return Rect2(camera.position - size / 2, size)


func rotate_view(step: int) -> void:
	var middle := to_tile(camera.position)
	view_rot = ROTATIONS[posmod(ROTATIONS.find(view_rot) + step, 4)]
	camera.position = to_screen(middle)
	_refresh_view()
	if fog != null:
		fog.queue_redraw()


# --- the unexplored map (view) ---------------------------------------------------------

## The dark over what this computer's player has not seen, if the game has an unexplored map;
## the objects standing there are hidden (their tops would rise out of the dark).
func _start_fog(args: Dictionary) -> void:
	if not sim.explore.enabled or fog != null:
		return
	fog = preload("res://scripts/fog.gd").new(self, str(args.get("fog", "blue")))
	add_child(fog)
	for o in objects:
		_fog_object(o)


## Whether the dark hides this object (its origin not seen yet).
func fogged(o: Dictionary) -> bool:
	return o.get("fogged", false)


func _fog_object(o: Dictionary) -> void:
	if fog == null or fog.known(o.origin) or not o.has("sprite"):
		return
	o.fogged = true
	o.sprite.visible = false
	var chunk := Vector2i(floori(o.origin.x / float(CHUNK)), floori(o.origin.y / float(CHUNK)))
	if not _fogged.has(chunk):
		_fogged[chunk] = []
	_fogged[chunk].append(o)


## Cells newly seen (fog.gd): the objects of their chunks that stand on seen cells appear.
func fog_revealed(rect: Rect2i) -> void:
	var lo := Vector2i(floori(rect.position.x / float(CHUNK)), floori(rect.position.y / float(CHUNK)))
	var hi := Vector2i(floori((rect.end.x - 1) / float(CHUNK)), floori((rect.end.y - 1) / float(CHUNK)))
	for cy in range(lo.y, hi.y + 1):
		for cx in range(lo.x, hi.x + 1):
			var chunk := Vector2i(cx, cy)
			if not _fogged.has(chunk):
				continue
			var left := []
			for o in _fogged[chunk]:
				if o.get("removed", false) or not is_instance_valid(o.sprite):
					continue
				if fog.known(o.origin):
					o.fogged = false
					o.sprite.visible = true
				else:
					left.append(o)
			if left.is_empty():
				_fogged.erase(chunk)
			else:
				_fogged[chunk] = left


# --- objects ---------------------------------------------------------------------

## Width and height swap at 135 and 315 (Buildable.check_build, Building.position).
func _size(kind: String, rot := 45) -> Vector2i:
	if world.buildings.has(kind):
		var s: Array = world.buildings[kind].size
		if rot in [135, 315]:
			return Vector2i(int(s[1]), int(s[0]))
		return Vector2i(int(s[0]), int(s[1]))
	return Vector2i.ONE


## Frame of an animation ({frames, ends}) at a time in ms.
static func frame_at(anim: Dictionary, ms: int) -> Array:
	var ends: Array = anim.ends
	if ends.size() <= 1:
		return anim.frames[0]
	var at := ms % int(ends[-1])
	for i in ends.size():
		if at < int(ends[i]):
			return anim.frames[i]
	return anim.frames[-1]


func _footprint(kind: String, origin: Vector2i, rot := 45) -> Array[Vector2i]:
	var size := _size(kind, rot)
	var cells: Array[Vector2i] = []
	for dx in size.x:
		for dy in size.y:
			cells.append(origin + Vector2i(dx, dy))
	return cells


func _middle(kind: String, origin: Vector2i, rot := 45) -> Vector2:
	# UH Building.getInstance: origin + size / 2 - 0.5
	return Vector2(origin) + Vector2(_size(kind, rot)) / 2 - Vector2(0.5, 0.5)


static func _buildable_upon(o) -> bool:
	return o != null and o.kind in ["tree", "ambient", "ruin", "rubble"]


func _coast(cell: Vector2i) -> bool:
	return ground.has(cell) and world.coastline.has(float(ground[cell]))


## Where boats go, UH world.water_and_coastline: the sea and every island tile that is not
## constructible (beaches included); inside the map, not through buildings.
func _water(cell: Vector2i) -> bool:
	var b: Array = world.bounds
	if cell.x < int(b[0]) or cell.y < int(b[1]) or cell.x >= int(b[2]) or cell.y >= int(b[3]):
		return false
	if occupied.has(cell) and occupied[cell].kind != "fishdeposit":
		return false
	return not _land(cell)


## World.shallow_water_body: the number of the water (the sea, a lake, with their beaches)
## a tile belongs to, -1 for land.
var _waters := {}


func shallow_water_body(cell: Vector2i) -> int:
	if _waters.is_empty():
		var b: Array = world.bounds
		var inside := Rect2i(int(b[0]), int(b[1]), int(b[2]) - int(b[0]), int(b[3]) - int(b[1]))
		var n := 0
		for x in range(inside.position.x, inside.end.x):
			for y in range(inside.position.y, inside.end.y):
				var start := Vector2i(x, y)
				if _waters.has(start) or _land(start):
					continue
				_waters[start] = n
				var queue := [start]
				while not queue.is_empty():
					var c: Vector2i = queue.pop_back()
					for dx in [-1, 0, 1]:
						for dy in [-1, 0, 1]:
							var t := c + Vector2i(dx, dy)
							if inside.has_point(t) and not _waters.has(t) and not _land(t):
								_waters[t] = n
								queue.append(t)
				n += 1
	return _waters.get(cell, -1)


func _fish_fits(origin: Vector2i) -> bool:
	for dx in 2:
		for dy in 2:
			var c := origin + Vector2i(dx, dy)
			if not _water(c) or _coast(c) or occupied.has(c):
				return false
	return true


func _land(cell: Vector2i) -> bool:
	return constructible.has(ground.get(cell, -1))


func data_of(o: Dictionary) -> Dictionary:
	return world.buildings[o.kind]


## check_costs = false: only the placement rules (Buildable.check_build; UH checks the
## resources separately and colours a fitting preview red when they are missing).
## owner: who builds (the local player, or an AI player); ship: the ship a warehouse is
## built from (null: that player's ship near enough).
## need_ship false: a warehouse's spot only (FoundSettlement.find_warehouse_location: no
## ship near yet, its goods not counted).
## The costs and those of this computer's builds still waiting (multiplayer).
func _plus_waiting(costs: Dictionary) -> Dictionary:
	var out := costs.duplicate()
	var w: Dictionary = commands.waiting_costs()
	for r in w:
		out[r] = int(out.get(r, 0)) + int(w[r])
	return out


func can_build(kind: String, origin: Vector2i, rot := 45, check_costs := true, owner: String = sim.me, ship = null,
		need_ship := true) -> bool:
	var d: Dictionary = world.buildings[kind]
	if d.from_ship and quick and owner == sim.me and sim.warehouse() == null:
		return _quick_warehouse_ok(origin)
	var st = sim.settlement_at(origin)  # where it is built: the goods come from there
	var mine: bool = owner == sim.me and commands != null  # this computer's builds still waiting count
	if mine and commands.waiting_overlaps(_footprint(kind, origin, rot)):
		return false
	if sim.explore.enabled and not _footprint(kind, origin, rot).all(func(c): return sim.explore.is_known(owner, c)):
		return false  # the unexplored map: nothing is built where its builder has not seen
	if d.from_ship:
		# UH BuildableSingleFromShip: near the ship, ocean within 3 tiles, no settlement on
		# its tiles and none of the player's on the island yet (ISLAND_ALREADY_SETTLED)
		if need_ship:
			if ship == null:
				ship = ships.building_ship(origin, _size(kind, rot), owner)
			elif sim.ship_distance(ship, origin, _size(kind, rot)) > float(world.ship_build_distance):
				return false
			if ship == null or (check_costs and not sim.ship_can_afford(ship, d.costs)):
				return false
		if sim.settlement_on(sim.island_of.get(origin, -1), owner) != null:
			return false
		for cell in _footprint(kind, origin, rot):
			if sim.settlement_at(cell) != null:
				return false
		if not ships.ocean_near(origin, _size(kind, rot)):
			return false
	elif st == null or st.owner != owner or (check_costs and not sim.can_afford(
			_plus_waiting(d.costs) if mine else d.costs, 1, st)):
		return false
	if d.get("ocean", false) and not ships.ocean_near(origin, _size(kind, rot)):
		return false  # BuildableSingleOnOcean: the open sea within 3 tiles
	if d.mine_for != null:
		# UH BuildableSingleOnDeposit: exactly on one deposit of its kind, in the settlement
		var dep = occupied.get(origin)
		if dep == null or dep.kind != d.mine_for or dep.origin != origin:
			return false
		for cell in _footprint(kind, origin, rot):
			if not is_same(sim.settlement_at(cell), st) or not is_same(occupied.get(cell), dep):
				return false
		return true
	if sim.tower_too_close(kind, origin, owner):
		return false
	# UH BuildableSingleOnCoast: coast or flat land, at least one of each
	var coast := 0
	var flat := 0
	for cell in _footprint(kind, origin, rot):
		if _coast(cell):
			coast += 1
		elif _land(cell):
			flat += 1
		else:
			return false
		if roads.has(cell):
			return false
		if not d.from_ship and not is_same(sim.settlement_at(cell), st):
			return false  # _check_settlement: one settlement of the player under all tiles
		if occupied.has(cell) and not _buildable_upon(occupied[cell]):
			return false
	if world.buildings[kind].coast:
		return coast > 0 and flat > 0
	return coast == 0


## Previews/tests: the old start, a warehouse on flat land in the middle of the island.
func _quick_warehouse_ok(origin: Vector2i) -> bool:
	for cell in _footprint("warehouse", origin):
		if not _land(cell) or occupied.has(cell) and not _buildable_upon(occupied[cell]):
			return false
	return true


## BuildableErrorTypes: why a building cannot stand here ("" if only goods are missing).
func build_problem(kind: String, origin: Vector2i, rot: int) -> String:
	var d: Dictionary = world.buildings[kind]
	var cells := _footprint(kind, origin, rot)
	if sim.explore.enabled and not cells.all(func(c): return sim.explore.is_known(sim.me, c)):
		return "This place is still unexplored."
	if d.mine_for != null:
		var dep = occupied.get(origin)
		if dep == null or dep.kind != d.mine_for or dep.origin != origin:
			return Lang.t("This building needs a resource source: {deposit}", {"deposit": str(world.buildings[d.mine_for].name)})
	else:
		var coast := 0
		var flat := 0
		for c in cells:
			if not ground.has(c):
				return "This building must be built on an island."
			if _coast(c):
				coast += 1
			elif _land(c):
				flat += 1
			else:
				return "This ground is not suitable for this building."
		if not d.coast and coast > 0:
			return "This ground is not suitable for this building."
		if d.coast and coast == 0:
			return "This building must be built on the coastline."
		if d.coast and flat == 0:
			return "This building must be partly on flat land."
		if (d.get("ocean", false) or d.from_ship) and not ships.ocean_near(origin, _size(kind, rot)):
			return "This building has to be placed at the ocean."
		for c in cells:
			if roads.has(c) or (occupied.has(c) and not _buildable_upon(occupied[c])):
				return "This area is already occupied by another building."
	if d.from_ship:
		if ships.building_ship(origin, _size(kind, rot), sim.me) == null:
			return "This spot is too far away from your ship."
		for c in cells:
			if sim.settlement_at(c) != null:
				return "This area is already occupied by another player."
		if sim.settlement_on(sim.island_of.get(origin, -1)) != null:
			return "You have already settled this island."
		return ""
	for c in cells:
		var st = sim.settlement_at(c)
		if st == null:
			return "This building has to be built within your settlement."
		if st.owner != sim.me:
			return "This area is already occupied by another player."
	if sim.tower_too_close(kind, origin, sim.me):
		return Lang.t("At least {n} tiles from your other towers.", {"n": int(sim.TOWER_SPACING)})
	return ""


## BuildingTool.do_build: the reason a single click built nothing.
func explain_problem(kind: String, origin: Vector2i, rot: int) -> void:
	var problem := build_problem(kind, origin, rot)
	if problem != "":
		ui.add_custom(problem, origin)
	else:
		ui.explain_missing(kind)


func explain_trail(p: Vector2i) -> void:
	var st = sim.settlement_at(p)
	if not _road_ok(p):
		ui.add_custom("This ground is not suitable for this building." if not _land(p)
				else "This area is already occupied by another building.", p)
	elif st == null:
		ui.add_custom("This building has to be built within your settlement.", p)
	elif st.owner != sim.me:
		ui.add_custom("This area is already occupied by another player.", p)
	else:
		ui.explain_costs(world.trail_costs, st)


## PipetteTool: build what was clicked; something that cannot be built is an error.
func _use_pipette() -> void:
	var p := _tile_under_mouse()
	var kind := "trail" if roads.has(p) else ""
	if occupied.has(p):
		kind = occupied[p].kind
	stop_building()
	if kind != "" and ui.buildmenu.available(kind):
		start_building(kind)
	elif kind != "":
		Audio.special("error")


## MainListener SCREENSHOT.
func _screenshot() -> void:
	await RenderingServer.frame_post_draw
	var image := get_viewport().get_texture().get_image()
	if image == null:
		return
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	var path := "user://screenshots/%s.png" % Time.get_datetime_string_from_system().replace(":", "-")
	if image.save_png(path) == OK:
		ui.add_custom(Lang.t("Screenshot has been saved to {file}.", {"file": ProjectSettings.globalize_path(path)}))


## A new settlement of another player (IngameGui._on_new_settlement).
func _tell_settlement(st: Dictionary) -> void:
	var p = sim.player_by_id(str(st.owner))
	if p == null or loading != null:
		return
	for w in sim.warehouses(str(st.owner)):
		if int(w.get("st_id", -1)) == int(st.id):
			ui.add_message("NEW_SETTLEMENT", w.origin, {"player": p.name}, false)


## The sea, where ships sail (World.water): the water outside the islands, whose ground also
## holds a ring of shallow water, connected to the map's corner.
func _find_sea() -> void:
	var b: Array = world.bounds
	var todo := [Vector2i(int(b[0]), int(b[1]))]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if sea_cells.has(c) or c.x < int(b[0]) or c.y < int(b[1]) or c.x >= int(b[2]) or c.y >= int(b[3]):
			continue
		if ground.has(c):
			continue
		sea_cells[c] = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			todo.append(c + d)


## Nearest free spot to the middle of the island.
func _find_spot(kind: String) -> Vector2i:
	var b: Array = world.bounds
	var mid := Vector2i((int(b[0]) + int(b[2])) / 2, (int(b[1]) + int(b[3])) / 2)
	for r in 60:
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) == r and can_build(kind, mid + Vector2i(dx, dy)):
					return mid + Vector2i(dx, dy)
	return mid


var _animal_runs := {}  # "kind set" -> its work images are animals walking (a loop)


## A run of animals: its work animation is a loop much shorter than a production (a
## field's work images are its growth, as long as the production).
func _animals(kind: String, set: String) -> bool:
	var key := kind + " " + set
	if not _animal_runs.has(key):
		var d: Dictionary = world.buildings[kind]
		var ends: Array = d.work[set]["45"].ends if d.work.has(set) else []
		var prods: Array = d.get("productions", [])
		_animal_runs[key] = not ends.is_empty() and not prods.is_empty() \
			and float(ends[-1]) * 2.0 < float(prods[0].time) * 1000.0
	return _animal_runs[key]


func _image(o: Dictionary) -> Array:
	var r := str(image_rotation(o.rot))
	if world.buildings.has(o.kind) and o.kind != "tree":
		var work: Dictionary = world.buildings[o.kind].work
		if work.has(o.set) and _animals(o.kind, o.set):
			# chickens, sheep, cattle, pigs walk about whether the run produces or waits
			# for the farmer (UH froze them on one picture once their store was full)
			return frame_at(work[o.set][r], int(animal_ms) + int(o.id) * 977)
		if work.has(o.set) and o.get("state", "") == "producing":  # a field growing
			# between two ticks too: a tick is nearly as long as a picture
			var since := int((sim.tick + tick_acc - int(o.started)) * 1000.0 / sim.TICKS_PER_SECOND)
			return frame_at(work[o.set][r], since)
		var full: Dictionary = world.buildings[o.kind].get("full", {})
		if full.has(o.set) and o.get("state", "") == "full":  # Producer: idle_full
			return frame_at(full[o.set][r], Time.get_ticks_msec())
		var anim: Dictionary = world.buildings[o.kind].sets[o.set][r]
		return frame_at(anim, int(Time.get_ticks_msec() * o.get("speed", 1.0)))
	var actions: Dictionary = world.nature[o.kind].sets[o.set]
	if o.kind == "ambient":
		return actions.idle[r].frames[0]
	# UH producer: "work" while the tree grows, "idle_full" once it has wood
	if o.get("state", "full") == "producing":
		var ms: int = (sim.tick - int(o.started)) * 1000 / sim.TICKS_PER_SECOND
		return frame_at(actions.work[r], ms)
	return actions.idle_full[r].frames[0]


func _sprite_for(e: Array) -> Sprite2D:
	var sprite := Sprite2D.new()
	_set_sprite_image(sprite, e)
	return sprite


var _requested := {}  # atlas page -> true: to load while the loading screen shows


## The atlas pages every game needs load while the loading screen shows (buildings,
## units, nature, icons, seagulls and this map's ground; the fork loads its atlases before
## the game starts too), so the first seconds of the game do not stutter. The ships' and
## combat's big animations come last: each page of them stopped the picture for ~55 ms in a
## battle, at a frigate's first broadside in each direction. On the main thread, one page a
## frame: loading them in background threads ended in a crash at exit on the user's PC
## (heap corruption with the NVIDIA and Mesa drivers).
func _request_pages() -> void:
	var need := {}
	for i in world.get("object_pages", []):
		need[int(i)] = true
	var keys := {world.sea_tile: true}
	for g in world.ground:
		keys[g[3]] = true
	for k in keys:
		for r in [45, 135, 225, 315]:
			var t = world.tiles.get("%s+%d" % [k, r])
			if t != null:
				for e in t.frames:
					need[int(e[0])] = true
	for list in [need.keys(), world.get("rare_pages", [])]:
		list.sort()
		for i in list:
			if pages[int(i)] == null:
				_requested[int(i)] = true


## Loads the requested pages, the loading screen drawn between them.
func _pages_loaded() -> void:
	var list: Array = _requested.keys()
	_requested.clear()
	for i in list:
		page(i)
		if loading != null:
			await get_tree().process_frame
	_warm_produced_icons()
	Audio.load_sounds()


## The produced goods' icons over the buildings (_on_resource_produced): their pictures and
## font loaded beforehand (the first good of a kind cost a frame of 40 ms).
func _warm_produced_icons() -> void:
	var guitex := preload("res://scripts/guitex.gd")
	guitex.load_gui("images/background/produced_notification.png")
	load("res://gen/menu/LinLibertine.ttf")
	for r in world.resources:
		if world.resources[r].get("tradeable", false):
			guitex.load_gui("icons/resources/32/%03d.png" % int(r))


static var HEADLESS := DisplayServer.get_name() == "headless"
static var _blank: Texture2D


static func _blank_page() -> Texture2D:
	if _blank == null:
		_blank = ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	return _blank


static func _page_path(i: int) -> String:
	return "res://gen/atlas_%d.png" % i


## An atlas page, loaded the first time it is needed.
func page(i: int) -> Texture2D:
	if pages[i] == null:
		var t := Time.get_ticks_usec()
		if HEADLESS:  # nothing is drawn: Godot's headless renderer would keep every page's
			pages[i] = _blank_page()  # pixels in memory (64 MB each, ~1.7 GB per test game)
		else:
			pages[i] = load(_page_path(i))
		if perflog != null:
			perflog.page_loaded(i, Time.get_ticks_usec() - t)
		if sim != null and sim.measure_calls:  # loaded by the simulation's listeners
			sim.part_done("atlas page %d loaded" % i, t)
	return pages[i]


## One AtlasTexture per atlas region, so changing frames creates no new resources.
func _tex(e: Array) -> AtlasTexture:
	var key := Vector4i(int(e[0]), int(e[1]), int(e[2]), int(e[3]))
	var tex: AtlasTexture = tex_cache.get(key)
	if tex == null:
		tex = AtlasTexture.new()
		tex.atlas = page(int(e[0]))
		tex.region = Rect2(e[1], e[2], e[3], e[4])
		tex_cache[key] = tex
	return tex


const NO_IMG := [0]  # get_meta's default (null counts as none and is an error)


func _set_sprite_image(sprite: Sprite2D, e: Array) -> void:
	if is_same(sprite.get_meta(&"img", NO_IMG), e):
		return  # the same picture as before (the animations ask every frame)
	sprite.set_meta(&"img", e)
	var tex := _tex(e)
	var s: float = e[5]
	var w := roundf(_full_w(e) * s)
	var h := roundf(_full_h(e) * s)
	sprite.texture = tex
	sprite.scale = Vector2(s, s)
	sprite.offset = Vector2(0, int(w) / 4 - int(h) / 2 + float(sprite.get_meta(&"lift", 0.0))) / s
	if e.size() > 6:  # trimmed: the kept part's centre lies off the full image's centre
		sprite.offset += Vector2(float(e[6]) + float(e[3]) / 2 - float(e[8]) / 2,
				float(e[7]) + float(e[4]) / 2 - float(e[9]) / 2)
	if sprite.has_meta(&"bands"):
		_set_bands(sprite, _bands_of(e))


## A main square is cut by its depth maps (tools/render_mainsquare_depth.py, convert_uh.py
## split_animation): its sprite shows the flat part (paving, earth), sorted by the back
## corner as a field, so walkers on the square are drawn over it; the upright parts (houses,
## stalls, the fountain) are bands of a few rows each, children of the sprite (which y-sorts
## them with the other objects), each sorted by the ground under it: a passer-by goes behind
## a house and in front of it.
var _bands := {}  # flat part (its atlas entry) -> [[lift, band], ...]


func _bands_of(e: Array) -> Array:
	if _bands.is_empty():
		for kind in world.buildings:
			if not world.buildings[kind].has("ghost"):
				continue
			for set in world.buildings[kind].sets:
				for r in world.buildings[kind].sets[set]:
					var anim: Dictionary = world.buildings[kind].sets[set][r]
					if anim.has("bands"):
						for i in anim.frames.size():
							_bands[anim.frames[i]] = anim.bands[i]
		_bands[NO_IMG] = []  # (looked up once)
	return _bands.get(e, [])


func _set_bands(sprite: Sprite2D, bands: Array) -> void:
	var have: Array = sprite.get_meta(&"bands")
	while have.size() < bands.size():
		var child := Sprite2D.new()
		sprite.add_child(child)
		have.append(child)
	var base := float(sprite.get_meta(&"lift", 0.0))
	for i in have.size():
		var child: Sprite2D = have[i]
		child.visible = i < bands.size()
		if not child.visible:
			continue
		var lift := float(bands[i][0])
		if float(child.get_meta(&"lift", 0.0)) != lift:
			child.set_meta(&"lift", lift)
			child.set_meta(&"img", NO_IMG)  # its offset follows the lift
		_set_sprite_image(child, bands[i][1])
		# set anew each time: _set_sprite_image leaves a band that keeps its picture alone (a
		# band hidden in a turn with fewer bands and shown again grew twice as big each time)
		child.scale = Vector2.ONE * float(bands[i][1][5]) / sprite.scale
		child.position.y = (base - lift) / sprite.scale.y


func _update_sprite(o: Dictionary) -> void:
	_set_sprite_image(o.sprite, _image(o))
	o.sprite.position = to_screen(_middle(o.kind, o.origin, o.rot)) - Vector2(0, float(o.sprite.get_meta(&"lift", 0.0)))
	_update_overlays(o)


## A field one walks on (pasture, chicken run, ...) and the main square are sorted by their
## back corner, not their middle: a farmer, an animal or a passer-by on any of their tiles
## is drawn over them (sorted by the middle, one on the back half went under the fence and
## the coop, or under the square's paving; the square's houses are sorted on their own, see
## _bands_of). The image stays put: the sprite's offset makes up for it.
func _sort_lift(kind: String, rot: int) -> float:
	var d = world.buildings.get(kind)
	if d == null or not d.get("walkable", false) or not (d.get("field", false) or kind == "mainsquare"):
		return 0.0
	var s := _size(kind, rot)
	return (s.x - 1 + s.y - 1) / 2.0 * TILE_H / 2 + TILE_H / 4


## UH InventoryOverlayComponent: logs and planks drawn over the building by amount.
func _update_overlays(o: Dictionary) -> void:
	if not world.buildings.has(o.kind) or not world.buildings[o.kind].get("overlays", {}).has(o.set):
		return
	for child in o.sprite.get_children():
		child.queue_free()
	var overlays: Dictionary = world.buildings[o.kind].overlays[o.set]
	for r in overlays:
		var have: int = int(o.get("inv", {}).get(r, 0))
		var pick = null
		for s in overlays[r]:
			if have >= int(s[0]):
				pick = s[1]
		if pick == null:
			continue
		var child := _sprite_for(pick[str(image_rotation(o.rot))])
		child.scale /= o.sprite.scale
		child.position.y = float(o.sprite.get_meta(&"lift", 0.0)) / o.sprite.scale.y  # see _sort_lift
		o.sprite.add_child(child)


func _on_building_changed(b: Dictionary) -> void:
	if not b.has("sprite") or b.get("removed", false):
		return
	if b.kind == "tree" or (world.buildings[b.kind].work.has(b.set) and not _animals(b.kind, b.set)):
		var moving: Dictionary = growing if b.kind == "tree" else working
		if b.state == "producing":
			moving[b.id] = b
		else:
			moving.erase(b.id)
	_update_sprite(b)


func _add_object(kind: String, set: String, origin: Vector2i, rot: int, id := -1, owner := "") -> Dictionary:
	next_id += 1
	var look := 0
	if world.buildings.has(kind) and world.buildings[kind].has("level_weights"):
		# Building.get_initial_level: new buildings have their owner's tier (settlers start low)
		var levels: Array = world.buildings[kind].level_weights
		if not world.buildings[kind].settler:
			# without an owner: the first player's (the same on every computer of a game)
			var p = sim.player_by_id(owner if owner != "" else sim.LOCAL)
			look = mini(int(p.settler_level) if p != null else 0, levels.size() - 1)
		if set == "":
			set = sim.weighted(view_rng, levels[look])
	elif set == "" and world.buildings.has(kind):
		set = sim.weighted(view_rng, world.buildings[kind].weights)
	var o := {"id": next_id if id < 0 else id, "kind": kind, "set": set, "origin": origin, "rot": rot,
		"look": look}
	if kind == "fishdeposit":
		o.speed = 0.7 + view_rng.randf() * 0.6  # UH Fish: different speeds
	o.sprite = Sprite2D.new()
	var lift := _sort_lift(kind, rot)
	if lift > 0:
		o.sprite.set_meta(&"lift", lift)
	if world.buildings.has(kind) and world.buildings[kind].has("ghost"):
		o.sprite.set_meta(&"bands", [])  # see _bands_of
		o.sprite.y_sort_enabled = true
	_set_sprite_image(o.sprite, _image(o))
	if translucency_on:
		_make_translucent(o)
	o.sprite.position = to_screen(_middle(kind, origin, rot)) - Vector2(0, lift)
	(fish_layer if kind == "fishdeposit" else objects_layer).add_child(o.sprite)
	if kind != "tree" and world.buildings.has(kind):
		if world.buildings[kind].sets[set]["45"].frames.size() > 1 or _animals(kind, set):
			animated[o.id] = o
	o.oseq = _next_oseq  # objects stays in this order (removing one finds it by halving)
	_next_oseq += 1
	objects.append(o)
	for cell in _footprint(kind, origin, rot):
		occupied[cell] = o
		sim.paths_changed(cell, false)
	if kind == "tree":
		trees_at[origin] = o
		_fields_changed(origin)
	_fog_object(o)
	return o


func _remove_object(o: Dictionary) -> void:
	Audio.remove_loop(o.id)
	if o.has("lines"):
		if not sim.data(o).expands:
			sim.remove_building(o)
		else:
			_abandon(sim.land_lost_with(o))  # Island.remove_settlement
			sim.remove_building(o)
	growing.erase(o.id)
	working.erase(o.id)
	animated.erase(o.id)
	sim.erase_same(hover, o)
	multi.removed(o)
	o.sprite.queue_free()
	if translucency_on:
		sim.erase_same(translucent, o)
	sim.erase_sorted(objects, o, "oseq")
	for cell in _footprint(o.kind, o.origin, o.rot):
		occupied.erase(cell)
		sim.paths_changed(cell, false)
	if o.kind == "tree":
		trees_at.erase(o.origin)
		_fields_changed(o.origin)


## What stands on land that goes with a storage tent or a lookout (nature stays).
func _left_outside(cells: Array) -> Array:
	var out := []
	for c in cells:
		var o = occupied.get(c)
		if o != null and o.has("lines") and not o.kind in NATURE and not out.any(func(x): return is_same(x, o)):
			out.append(o)
	return out


const NATURE := ["tree", "fishdeposit", "claydeposit", "stonedeposit", "mountain"]


## Island.abandon_buildings: they are torn down, trails too.
func _abandon(cells: Array) -> void:
	for o in _left_outside(cells):
		_tear_down(o)
	for c in cells:
		if roads.has(c):
			_remove_road(c)


## A building; trees and ambient objects under it go away, as in UH.
## owner: whose building (a warehouse founds that player's settlement).
func _place(kind: String, origin: Vector2i, rot := 45, set := "", owner: String = sim.me) -> void:
	var taken := {}  # a mine takes over the deposit's goods (Mine.get_prebuild_data)
	for cell in _footprint(kind, origin, rot):
		if occupied.has(cell):
			if world.buildings[kind].mine_for != null:
				taken = occupied[cell].inv.duplicate()
			_remove_object(occupied[cell])
	var o := _add_object(kind, set, origin, rot, -1, owner)
	if owner != sim.LOCAL:
		o.owner = owner
	sim.add_building(o, false, taken)
	start_sounds(o)
	area_layer.queue_redraw()
	scenario.schedule_check("building_num_of_type_greater")  # Build command: anybody's building
	if world.buildings[kind].path:  # trails next to the main square join it
		for c in sim.cells_of(o):
			for e in ROAD_OFFSETS:
				_recalc_road(c + e[1])


func _on_settler_level(b: Dictionary) -> void:
	var levels: Array = world.buildings[b.kind].level_weights
	b.set = sim.weighted(view_rng, levels[mini(b.level, levels.size() - 1)])
	_update_sprite(b)


func _on_player_level(_level: int) -> void:
	ui.update_toolbar()
	# MainSquareTab.on_player_level_upgrade: a main square shown gets the new tier's tab
	if selected != null and not selected.has("ticks") and selected.get("kind", "") == "mainsquare" and not ui.tab_names.is_empty():
		var tab: String = ui.tab_names[ui.tab_index]
		ui.tab_names = ui.tabs.tabs_of(selected)
		ui._show_tab(maxi(0, ui.tab_names.find(tab)))
	redraw_fields()  # the roads' new look


## UH Settlement.level_upgrade (Player.notify_settler_reached_level): the other buildings
## in the settlements of the player who reached the tier take its look (also the AI's:
## before, only the local player's tier changed looks, and of everybody's buildings).
func update_looks(owner: String, level: int) -> void:
	redraw_fields()  # the owner's trails too (_road_level)
	for u in sim.units:  # Building.level_upgrade: its collectors too
		if u.get("home") == null or world.buildings[u.home.kind].settler or sim.building_owner(u.home) != owner:
			continue
		var weights: Dictionary = sim.unit_weights(u.type, u.home)
		if not weights.has(u.set):
			u.set = sim.weighted(view_rng, weights)
	for o in objects:
		var d: Dictionary = world.buildings.get(o.kind, {})
		if d.is_empty() or d.settler or not d.has("level_weights") or not o.has("lines"):
			continue
		if sim.building_owner(o) != owner:
			continue
		var levels: Array = d.level_weights
		var lv := mini(level, levels.size() - 1)  # a save's buildings may skip tiers
		if int(o.get("look", 0)) < lv:
			var same: bool = levels[lv] == levels[int(o.get("look", 0))]
			o.look = lv
			if same:  # no own images for this tier: the look stays (exact_level)
				continue
			o.set = sim.weighted(view_rng, levels[lv])
			if animated.has(o.id) or d.sets[o.set]["45"].frames.size() > 1:
				animated[o.id] = o
			_update_sprite(o)


## BasicBuilding._replace_by_rubble: cannon balls took its last health. It goes (dust,
## see CombatEffects.collapse), and on each of its tiles of the settlement rubble lies
## for Rubble.LIFETIME (a mine gives its deposit back instead).
const RUBBLE_LIFETIME := 5 * 60
var rubble: Array = []  # rubble objects, each with its vanish_at tick


func _on_shot_down(b: Dictionary) -> void:
	combatfx.collapse(b)
	var cells := _footprint(b.kind, b.origin, b.rot)
	var owner: String = sim.building_owner(b)
	_tear_down(b)
	if not world.buildings[b.kind].get("leaves_rubble", true):
		return
	cells.sort()
	for c in cells:
		var st = sim.settlement_at(c)
		if occupied.has(c) or st == null or st.owner != owner:
			continue  # the land went with the building (a storage tent's range held it)
		var r := _add_object("rubble", "", c, 45)
		r.vanish_at = sim.tick + RUBBLE_LIFETIME * 16
		rubble.append(r)


## Rubble goes after its lifetime.
func _clear_rubble() -> void:
	for r in rubble.duplicate():
		if r.get("removed_view", false) or not objects.has(r):
			sim.erase_same(rubble, r)
		elif sim.tick >= int(r.vanish_at):
			sim.erase_same(rubble, r)
			_remove_object(r)


func _on_settler_ruined(b: Dictionary) -> void:
	var origin: Vector2i = b.origin
	var owner: String = sim.building_owner(b)  # Settler.make_ruin: Build(..., self.owner)
	_remove_object(b)
	_add_object("ruin", "", origin, 45, -1, owner)


# --- fields layer: forest litter and roads -----------------------------------------

## UH grass.add_tree_litter: only where the 7x7 tiles around the tree are all habitat.
func _has_litter(p: Vector2i) -> bool:
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			if ground.get(p + Vector2i(dx, dy), -1) != 3:
				return false
	return true


func _make_field_bands() -> void:
	for p in ground:
		_band_reach = maxi(_band_reach, absi(p.x) + absi(p.y) + 1)
	var count := 2 * _band_reach / FIELD_BAND + 2
	for layer in [_litter_bands, _road_bands]:
		for i in count:
			var n := Node2D.new()
			n.draw.connect((_draw_litter_band if layer == _litter_bands else _draw_road_band).bind(i, n))
			fields.add_child(n)
			layer.append(n)


## The band of a tile in the current view rotation (by the main term of depth()).
func _field_band(p: Vector2i) -> int:
	var m: Array = BASIS[view_rot]
	var d: int = m[2] * p.x + m[3] * p.y
	return clampi((d + _band_reach) / FIELD_BAND, 0, _litter_bands.size() - 1)


## A tree or road at p changed: redraw its band.
func _fields_changed(p: Vector2i) -> void:
	if _litter_bands.is_empty():
		return
	var i := _field_band(p)
	_litter_spots.erase(i)
	_litter_bands[i].queue_redraw()
	_road_bands[i].queue_redraw()


func redraw_fields() -> void:
	_litter_sorted = false
	for n in _litter_bands + _road_bands:
		n.visible = false
		n.queue_redraw()
	_bands_hidden = true
	_show_seen_bands()


## After a turn only the bands in and around the view are drawn at once (all of them took
## half the turn on a big map); the others stay hidden until the camera comes near them
## (a band that is shown again draws itself).
var _bands_hidden := false


func _show_seen_bands() -> void:
	if not _bands_hidden:
		return
	_bands_hidden = false
	var near := seen_rect().grow(256)
	for i in _litter_bands.size():
		var top := float(i * FIELD_BAND - _band_reach - 2) * TILE_H / 2
		if _litter_bands[i].visible:
			continue
		if near.intersects(Rect2(near.position.x, top, 1, float(FIELD_BAND + 4) * TILE_H / 2)):
			_litter_bands[i].visible = true
			_road_bands[i].visible = true
		else:
			_bands_hidden = true


func _draw_litter_band(band: int, n: Node2D) -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_litter_band_timed(band, n)
	PerfLog.timed("litter drawn", t)


func _draw_litter_band_timed(band: int, n: Node2D) -> void:
	var litter: Array = world.litter[str(image_rotation(0))]
	for p in _litter_of(band):
		draw_image(n, litter, to_screen(Vector2(p)))


var _litter_spots := {}  # band -> its trees with litter, back to front (this view rotation)
var _litter_sorted := false  # every band's list is made (redraw_fields starts again)
var _litter_ok := {}  # tree place -> _has_litter (the ground does not change in a game)


## The trees with litter in a band. All bands in one pass after a turn of the view (one
## pass per band took a quarter second on a big map), one band again when one of its trees
## came or went.
func _litter_of(band: int) -> Array:
	if not _litter_sorted:
		_litter_spots.clear()
		for i in _litter_bands.size():
			_litter_spots[i] = []
		for p in _by_depth(trees_at.keys().filter(_litter_at)):
			_litter_spots[_field_band(p)].append(p)
		_litter_sorted = true
	elif not _litter_spots.has(band):
		_litter_spots[band] = _by_depth(trees_at.keys().filter(
			func(p): return _field_band(p) == band and _litter_at(p)))
	return _litter_spots[band]


func _litter_at(p: Vector2i) -> bool:
	if not _litter_ok.has(p):
		_litter_ok[p] = _has_litter(p)
	return _litter_ok[p]


## Places back to front (sorted as numbers, without a comparison call per pair).
func _by_depth(cells: Array) -> Array:
	var keyed: Array = cells.map(func(p): return Vector3(depth(p), p.x, p.y))
	keyed.sort()
	return keyed.map(func(k): return Vector2i(int(k.y), int(k.z)))


func _draw_road_band(band: int, n: Node2D) -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_road_band_timed(band, n)
	PerfLog.timed("roads drawn", t)


func _draw_road_band_timed(band: int, n: Node2D) -> void:
	var cells: Array = roads.keys().filter(func(p): return _field_band(p) == band)
	cells.sort_custom(func(a, b): return depth(a) < depth(b))
	for p in cells:
		draw_image(n, _road_image(roads[p], _road_level(p)), to_screen(Vector2(p)))


## Roads take the look of the player's tier (Road is a building: Settlement.level_upgrade).
func _road_image(action: String, level := -1) -> Array:
	var levels: Array = world.road_levels
	if level < 0:  # the local player's trail being planned
		level = sim.settler_level
	return levels[mini(level, levels.size() - 1)][action][str(image_rotation(45))]


## The tier of the player whose settlement the trail lies in (an AI's trails take the AI's
## tier, not the local player's); a trail outside every settlement keeps the local one.
func _road_level(p: Vector2i) -> int:
	var st = sim.settlement_at(p)
	if st == null:
		return sim.settler_level
	var owner = sim.player_by_id(str(st.owner))
	return int(owner.settler_level) if owner != null else sim.settler_level


## UH tile_orientation.get_tile_alignment_action.
static func road_action(p: Vector2i, is_road: Callable) -> String:
	var action := ""
	for entry in ROAD_OFFSETS:
		var part: String = entry[0]
		if not is_road.call(p + entry[1]):
			continue
		if part in "abcd":
			action += part
		else:
			var left := char(part.unicode_at(0) - 4)
			var right := char(part.unicode_at(0) - 3 - (4 if part == "h" else 0))
			if left in action and right in action:
				action += part
	return action if action != "" else "single"


func _is_road(q: Vector2i) -> bool:
	return roads.has(q) or sim.path_cells.has(q)


## Path.is_road: trails join those of the same owner only.
func _same_owner(p: Vector2i, q: Vector2i) -> bool:
	var a = sim.settlement_at(p)
	var b = sim.settlement_at(q)
	return a == null or b == null or a.owner == b.owner


func _recalc_road(p: Vector2i) -> void:
	if roads.has(p):
		var action := road_action(p, func(q): return _is_road(q) and _same_owner(p, q))
		if action != roads[p]:
			roads[p] = action
			_fields_changed(p)
		sim.paths_changed(p)


func _place_road(p: Vector2i) -> void:
	if occupied.has(p):
		_remove_object(occupied[p])
	roads[p] = "single"
	sim.paths_changed(p)
	_fields_changed(p)
	scenario.schedule_check("building_num_of_type_greater")  # Build command (a trail is a building)
	for d in [Vector2i.ZERO] + ROAD_OFFSETS.map(func(e): return e[1]):
		_recalc_road(p + d)


func _road_ok(p: Vector2i) -> bool:
	return _land(p) and (roads.has(p) or not occupied.has(p) or _buildable_upon(occupied[p]))


## Trails can be planned anywhere on land, but only built inside the settlement.
func _road_buildable(p: Vector2i) -> bool:
	return roads.has(p) or sim.area.has(p)


## Where collectors may walk (IslandPathNodes): land without buildings (trees and stones are
## fine), no beach.
func _walkable(p: Vector2i) -> bool:
	if not _land(p):
		return false
	return roads.has(p) or not occupied.has(p) or _buildable_upon(occupied[p])


const ROAD_STEP := 100000  # shortest first, then the fewest turns, then those the rotation prefers
const ROAD_TURN := 300


## is_preferred_turn: which way a trail bends is turned with the rotation keys.
## The bend a trail prefers. It goes by the corner's open side, which is the same whichever
## end the drag starts from (the tutorial's gold tiles show the path either drag draws), and
## by trail_rot, not the rotation of the last building placed.
func _preferred_turn(previous: Vector2i, current: Vector2i, next: Vector2i) -> bool:
	var open := (previous - current) + (next - current)
	return (open.x > 0) != (trail_rot in [45, 225])


## UH a_star_find_path for trails: shortest, then fewest turns.
## The trail between two tiles. It may lead across a main square of the player (people walk
## on it like on a trail: those tiles are left out, nothing is built there). own: the player's
## drawing goes round inside the settlement when it can (the fork drew the shortest way and
## left gaps where nothing can be built); else the shortest way.
func road_path_between(a: Vector2i, b: Vector2i, own := false) -> Array:
	var path := _road_search(a, b, true) if own else []
	if path.is_empty():
		path = _road_search(a, b, false)
	return path.filter(func(c): return not _square_tile(c))


func _square_tile(c: Vector2i) -> bool:
	var o = occupied.get(c)
	return o is Dictionary and str(o.get("kind", "")) == "mainsquare" and sim.building_owner(o) == sim.me


func _road_search(a: Vector2i, b: Vector2i, inside: bool) -> Array:
	for e in [a, b]:  # (from or to the main square: the trail ends beside it)
		if not (_road_ok(e) or _square_tile(e)) or (inside and not (_road_buildable(e) or _square_tile(e))):
			return []
	if a == b:
		return [a]
	var moves := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]
	var best := {}      # [cell, axis] -> [cost, previous key]
	var heap := []      # [estimate, cost, key]
	for axis in 2:
		var key := [a, axis]
		best[key] = [0, null]
		_heap_push(heap, [Vector2(a).distance_to(Vector2(b)) * ROAD_STEP, 0, key])
	var last = null
	while not heap.is_empty():
		var item: Array = _heap_pop(heap)
		var key: Array = item[2]
		if best[key][0] < item[1]:
			continue
		if key[0] == b:
			last = key
			break
		for m in moves:
			var cell: Vector2i = key[0] + m
			if absi(cell.x - a.x) + absi(cell.y - a.y) > 200:
				continue
			if not _road_ok(cell) and not _square_tile(cell):
				continue
			if inside and not _road_buildable(cell) and not _square_tile(cell):
				continue
			var axis := 0 if m.x != 0 else 1
			var cost: int = item[1] + ROAD_STEP
			if axis != key[1]:
				var before = best[key][1]
				if before == null:
					continue  # no turn as the first step
				cost += ROAD_TURN + (0 if _preferred_turn(before[0], key[0], cell) else 1)
			var next := [cell, axis]
			if not best.has(next) or best[next][0] > cost:
				best[next] = [cost, key]
				_heap_push(heap, [cost + Vector2(cell).distance_to(Vector2(b)) * ROAD_STEP, cost, next])
	if last == null:
		return []
	var path := []
	while last != null:
		if path.is_empty() or path[-1] != last[0]:
			path.append(last[0])
		last = best[last][1]
	path.reverse()
	return path


static func _heap_push(heap: Array, item: Array) -> void:
	heap.append(item)
	var i := heap.size() - 1
	while i > 0:
		var parent := (i - 1) / 2
		if heap[parent][0] <= heap[i][0]:
			break
		var t = heap[parent]
		heap[parent] = heap[i]
		heap[i] = t
		i = parent


static func _heap_pop(heap: Array) -> Array:
	var top: Array = heap[0]
	var end: Array = heap.pop_back()
	if heap.is_empty():
		return top
	heap[0] = end
	var i := 0
	while true:
		var smallest := i
		for c in [2 * i + 1, 2 * i + 2]:
			if c < heap.size() and heap[c][0] < heap[smallest][0]:
				smallest = c
		if smallest == i:
			break
		var t = heap[smallest]
		heap[smallest] = heap[i]
		heap[i] = t
		i = smallest
	return top


func _draw_preview() -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_preview_timed()
	PerfLog.timed("building preview drawn", t)


func _draw_preview_timed() -> void:
	if build_type == "tree":
		var a: Vector2i = tree_start if tree_start != null else _tile_under_mouse()
		var budget: int = sim.gold
		var cost: int = int(world.buildings.tree.costs["1"])
		for p in _rect_cells(a, _tile_under_mouse()):
			var ok := _tree_ok(p) and budget >= cost
			if ok:
				budget -= cost
			_draw_tile(preview, p, Color(0.4, 1.0, 0.4, 0.45) if ok else Color(1.0, 0.3, 0.3, 0.35))
		return
	if build_type != "trail":
		return
	var cells := road_path.duplicate()
	if cells.is_empty():
		var p := _tile_under_mouse()
		var image := _road_image(road_action(p, _is_road))
		var ok: bool = _road_ok(p) and _road_buildable(p) and sim.can_afford(world.trail_costs, 1, sim.settlement_at(p))
		_draw_trail_tile(preview, p, ok)
		draw_image(preview, image, to_screen(Vector2(p)), OK_TINT if ok else BAD_TINT)
		return
	var in_path := {}
	for p in cells:
		in_path[p] = true
	cells.sort_custom(func(a, b): return depth(a) < depth(b))
	var budget: int = sim.gold
	for p in road_path:
		var ok: bool = roads.has(p) or (_road_buildable(p) and budget >= int(world.trail_costs["1"]))
		if ok and not roads.has(p):
			budget -= int(world.trail_costs["1"])
		in_path[p] = ok
	for p in cells:  # the tiles first, strong and outlined: the trail stands out of the
		_draw_trail_tile(preview, p, in_path[p])  # whitened land it can be built on
	for p in cells:
		var action := road_action(p, func(q): return in_path.has(q) or _is_road(q))
		draw_image(preview, _road_image(action), to_screen(Vector2(p)), OK_TINT if in_path[p] else BAD_TINT)


const TRAIL_OK_FILL := Color(0.1, 0.55, 0.95, 0.5)   # blue: not the white buildable land, not the tutorial's gold
const TRAIL_BAD_FILL := Color(0.95, 0.15, 0.1, 0.5)


## A tile of the trail being drawn: filled and outlined.
func _draw_trail_tile(ci: CanvasItem, p: Vector2i, ok: bool) -> void:
	var c := Vector2(p)
	var pts := PackedVector2Array([to_screen(c + Vector2(-0.5, -0.5)), to_screen(c + Vector2(0.5, -0.5)),
			to_screen(c + Vector2(0.5, 0.5)), to_screen(c + Vector2(-0.5, 0.5))])
	ci.draw_colored_polygon(pts, TRAIL_OK_FILL if ok else TRAIL_BAD_FILL)
	pts.append(pts[0])
	ci.draw_polyline(pts, Color(1, 1, 1, 0.85) if ok else Color(1, 0.8, 0.8, 0.85), 1.5, true)


# --- building tools ------------------------------------------------------------------

## IngameGui.rotate: while placing, the building turns, otherwise the view.
func _rotate(clockwise: bool) -> void:
	if build_type == "trail" and road_start != null:  # a trail: bends the other way
		trail_rot = (trail_rot + (270 if clockwise else 90)) % 360
		_move_preview()
	elif ghost:
		_rotate_building(270 if clockwise else 90)
	else:
		rotate_view(-1 if clockwise else 1)


## BuildingTool.rotate_left (90) / rotate_right (270).
func _rotate_building(degrees: int) -> void:
	build_rot = (build_rot + degrees) % 360
	place_panel.update(build_type)
	_update_ghost()
	area_layer.queue_redraw()


## The rotation a building gets here: the chosen one; coast buildings face the sea
## (BuildableSingleOnCoast._check_rotation: the side with the most coast tiles).
func placing_rotation(kind: String, origin: Vector2i, chosen := build_rot) -> int:
	var mine_for = world.buildings[kind].mine_for
	if mine_for != null:  # BuildableSingleOnDeposit: the deposit's rotation
		var dep = occupied.get(origin)
		return int(dep.rot) if dep != null and dep.kind == mine_for else chosen
	if not world.buildings[kind].coast:
		return chosen
	var size := _size(kind, chosen)
	var sides := {45: 0, 135: 0, 225: 0, 315: 0}
	for x in size.x:
		sides[45] += int(_coast(origin + Vector2i(x, 0)))
		sides[225] += int(_coast(origin + Vector2i(x, size.y - 1)))
	for y in size.y:
		sides[135] += int(_coast(origin + Vector2i(0, y)))
		sides[315] += int(_coast(origin + Vector2i(size.x - 1, y)))
	var best := 45
	for r in [135, 225, 315]:
		if sides[r] > sides[best]:
			best = r
	return best


const NEARBY_DISTANCE := 3  # Buildable.CHECK_NEARBY_LOCATIONS_UP_TO_DISTANCE


## Buildable.check_build_fuzzy: the spot under the mouse is a suggestion; circles of radius
## 0, 1, 2 around it are searched for the first spot where the building fits (rules only).
## Returns [origin, rotation].
func fuzzy_spot(kind: String, origin: Vector2i) -> Array:
	var seen := {}
	for r in NEARBY_DISTANCE:
		for x in range(origin.x - r, origin.x + r + 1):
			for y in range(origin.y - r, origin.y + r + 1):
				var c := Vector2i(x, y)
				if seen.has(c) or (c - origin).length_squared() > r * r:
					continue
				seen[c] = true
				var rot := placing_rotation(kind, c)
				if can_build(kind, c, rot, false):
					return [c, rot]
	return [origin, placing_rotation(kind, origin)]


func _tile_under_mouse() -> Vector2i:
	var t := to_tile(get_global_mouse_position())
	return Vector2i(roundi(t.x), roundi(t.y))


func _origin_under_mouse(kind: String) -> Vector2i:
	var size := _size(kind, build_rot)
	var t := to_tile(get_global_mouse_position()) - Vector2(size - Vector2i.ONE) / 2
	return Vector2i(roundi(t.x), roundi(t.y))


## BuildingTool: the preview has the look the building will get (Building.get_initial_level:
## the player's tier, a settler's house the first; one random set of that tier), and that
## set goes to the building (buildings_action_set_ids), so the preview is what is built.
var ghost_set := ""


func _build_set(kind: String) -> String:
	var d: Dictionary = world.buildings[kind]
	if not d.has("level_weights"):
		return ""
	var levels: Array = d.level_weights
	var level := 0 if d.settler else mini(sim.settler_level, levels.size() - 1)
	return sim.weighted(look_rng, levels[level])


func _ghost_image(kind: String, rot: int) -> Array:
	var d: Dictionary = world.buildings[kind]
	if ghost_set != "" and d.has("ghost") and d.ghost.has(ghost_set):
		return d.ghost[ghost_set][str(image_rotation(rot))]  # a main square: all of it
	if ghost_set != "" and d.sets.has(ghost_set):
		return d.sets[ghost_set][str(image_rotation(rot))].frames[0]
	return d.rotations[str(image_rotation(rot))]


## The map of this game: --map=name, the new game's choice (menu), or a saved game's map;
## world.json carries 'development', the others are in gen/maps/<name>.json, random ones
## ("random:<seed>:<size>:<water>:<max>:<preferred>:<deviation>") are made by randommap.gd.
static var next_game := {}  # the menu's choice for the next new game: map, trader, pirates, ...


## A new game started from the menu (not a loaded one): its choices as the command line
## options the tests use (--map, --seed, --density, --notrader, --nopirate, --nodisasters, --hidden).
func _new_game_options(args: Dictionary) -> void:
	if next_game.is_empty() or pending_load != "" or args.has("loadfrom"):
		return
	var g := next_game
	next_game = {}
	if g.has("editor"):  # the editor's start menu: a new map, a map or a saved game's map
		args.editor = str(g.editor)
		return
	args.map = g.map
	args.seed = str(g.seed)
	if g.has("player_name"):
		args.name = str(g.player_name)
		args.color = str(g.color_id)
	args.density = str(g.density)
	for e in [["trader", "notrader"], ["pirates", "nopirate"], ["disasters", "nodisasters"]]:
		if not g[e[0]]:
			args[e[1]] = ""
	args.ai = str(g.get("ai_players", 0))
	if g.has("scenario"):
		args.scenario = str(g.scenario)
	args.aidiff = str(g.get("ai_difficulty", "standard"))
	if g.get("unexplored", false):
		args.hidden = ""


## The player's own maps (user://maps, made with the editor) are kept in the saved games
## (as the fork keeps every map there): such a game loads also when the map changed or
## went, and the other players of a network game get it with the host's game.
func _use_map(args: Dictionary) -> void:
	var name := str(world.map)
	var m := {}
	if args.has("editor"):  # "new:SIZE", a map's id or "save:PATH" (that game's map)
		var id := str(args.editor)
		if id.begins_with("new:"):
			m = Maps.empty(int(id.trim_prefix("new:")))
		elif id.begins_with("save:"):
			m = map_of_save(id.trim_prefix("save:"))
		else:
			m = Maps.read(id, world.ground_sets)
		if m.is_empty():
			push_warning("no map %s" % id)
			m = Maps.empty(150)
	else:
		if args.has("map"):
			name = str(args.map)
		var save_path: String = args.get("loadfrom", pending_load)
		if save_path != "" and SaveGame.read(save_path).has("map"):
			name = str(SaveGame.read(save_path).map)
			m = SaveGame.read(save_path).get("map_data", {})
		if m.is_empty():
			if name == str(world.map):
				return
			m = Maps.read(name, world.ground_sets)  # random ones are made again from their seed
			if m.is_empty():
				push_warning("no map %s" % name)
				return
	for k in ["map", "ground", "sea", "bounds"]:
		world[k] = m[k]


## The map a saved game was played on ({} if it is gone).
func map_of_save(path: String) -> Dictionary:
	var d := SaveGame.read(path)
	if d.has("map_data"):
		return d.map_data
	return Maps.read(str(d.get("map", "")), world.ground_sets)


func _new_ghost(kind: String) -> Sprite2D:
	var g := _sprite_for(_ghost_image(kind, build_rot))
	g.z_index = 1
	add_child(g)
	return g


func start_building(kind: String) -> void:
	stop_building()
	related_from = null  # (tabs.build_related sets it after this)
	build_type = kind
	build_rot = 45 + randi_range(0, 3) * 90  # BuildingTool: a random rotation to start with
	if kind == "demolish":  # TearingTool: the menu goes, nothing stays selected
		ui.buildmenu.close()
		ui.select(null)
	if selected != null and not selected.has("ticks"):
		ui.select(null)  # a building's range would mix with the build preview
	for k in ui.buttons:
		ui.buttons[k].set_pressed_no_signal(k == kind)
	if kind not in ["trail", "demolish", "tree"]:
		ghost_set = _build_set(kind)
		ghost = _new_ghost(kind)
	hints.start(kind)
	if kind != "demolish":
		place_panel.open(kind)
	_update_ghost()


func stop_building() -> void:
	build_type = ""
	pipette = false
	place_panel.close()
	tree_start = null
	drag_start = null
	_clear_drag_ghosts()
	_update_hover()
	road_start = null
	road_path = []
	for k in ui.buttons:
		ui.buttons[k].set_pressed_no_signal(false)
	if ghost:
		ghost.queue_free()
		ghost = null
	hints.stop()
	ui.close_construction()
	preview.queue_redraw()


func _update_ghost() -> void:
	_move_preview()
	_update_construction()


## The ship a warehouse is built from: the selected one, else the player's first.
func founding_ship():
	var mine: Array = multi.ships()
	if mine.is_empty():
		mine = sim.ships.filter(func(s): return s.get("owner") == sim.me)
	return mine[0] if not mine.is_empty() else null


## What placing costs now, shown under the amounts in the top bar: a trail or a tree
## area costs once per new tile (BuildingTool sums the costs of all previews).
func _update_construction() -> void:
	if build_type in ["", "demolish"]:
		ui.close_construction()
		return
	var costs: Dictionary
	var n := 1
	var ship = null
	if build_type == "trail":
		costs = world.trail_costs
		if road_start != null:
			n = road_path.filter(func(p): return not roads.has(p)).size()
	elif build_type == "tree":
		costs = world.buildings.tree.costs
		if tree_start != null:
			n = _rect_cells(tree_start, _tile_under_mouse()).filter(_tree_ok).size()
	else:
		costs = world.buildings[build_type].costs
		var dragged := _drag_spots()
		if not dragged.is_empty():
			n = dragged.filter(func(p): return can_build(build_type, p, build_rot, false)).size()
		if world.buildings[build_type].from_ship:
			ship = founding_ship()
	var total := {}
	for r in costs:
		total[r] = int(costs[r]) * n
	# BuildingTool: the settlement where the preview stands (else the last one)
	var at := _tile_under_mouse() if build_type in ["trail", "tree"] else _origin_under_mouse(build_type)
	ui.set_construction(total, ship, sim.settlement_at(at))


func _move_preview() -> void:
	_update_hover()
	if build_type == "tree":
		preview.queue_redraw()
		return
	if build_type == "trail":
		if road_start != null:
			road_path = road_path_between(road_start, _tile_under_mouse(), true)
		preview.queue_redraw()
		return
	if not ghost:
		return
	_clear_drag_ghosts()
	var dragged := _drag_spots()
	ghost.visible = dragged.is_empty()
	if not dragged.is_empty():
		_show_drag(dragged)
		return
	var spot := fuzzy_spot(build_type, _origin_under_mouse(build_type))
	var origin: Vector2i = spot[0]
	var rot: int = spot[1]
	_set_sprite_image(ghost, _ghost_image(build_type, rot))
	ghost.position = to_screen(_middle(build_type, origin, rot))
	var ok := can_build(build_type, origin, rot)
	ghost.modulate = OK_TINT if ok else BAD_TINT
	hints.update(origin, rot, ok)
	if ghost.get_meta("origin", Vector2i(-99999, 0)) != origin:
		ghost.set_meta("origin", origin)
		area_layer.queue_redraw()


# --- dragging houses and fields (BuildableRect.check_build_line) -----------------------------

func _draggable(kind: String) -> bool:
	var d: Dictionary = world.buildings.get(kind, {})
	return bool(d.get("settler", false)) or bool(d.get("field", false))


## The origins under the dragged area, from where the drag began; empty for a single spot.
func _drag_spots() -> Array:
	var here := _tile_under_mouse()
	if drag_start == null or ghost == null or here == drag_start:
		return []
	var size := _size(build_type, build_rot)
	var offset := (size - Vector2i.ONE) / 2
	var a: Vector2i = drag_start - offset
	var b: Vector2i = here - offset
	var out := []
	var x := a.x
	while (x <= b.x if a.x <= b.x else x >= b.x):
		var y := a.y
		while (y <= b.y if a.y <= b.y else y >= b.y):
			out.append(Vector2i(x, y))
			y += size.y if a.y <= b.y else -size.y
		x += size.x if a.x <= b.x else -size.x
	return out


func _clear_drag_ghosts() -> void:
	for g in drag_ghosts:
		g.queue_free()
	drag_ghosts.clear()


## How many of it the settlement there and its owner can pay.
func _affordable(kind: String, at: Vector2i) -> int:
	var st = sim.settlement_at(at)
	var n := 0
	while st != null and n < 1000 and sim.can_afford(world.buildings[kind].costs, n + 1, st):
		n += 1
	return n


func _show_drag(spots: Array) -> void:
	var left := _affordable(build_type, drag_start)
	for p in spots:
		var ok := can_build(build_type, p, build_rot, false) and left > 0
		if ok:
			left -= 1
		var g := _new_ghost(build_type)
		g.position = to_screen(_middle(build_type, p, build_rot))
		g.modulate = OK_TINT if ok else BAD_TINT
		drag_ghosts.append(g)
	hints.update(spots[-1], build_rot, true)


func _finish_drag() -> void:
	var spots := _drag_spots()
	var built := 0
	if spots.is_empty():
		var spot := fuzzy_spot(build_type, _origin_under_mouse(build_type))
		built += int(_build_paid(build_type, spot[0], spot[1]))
		if built == 0:
			explain_problem(build_type, spot[0], spot[1])
	else:
		for p in spots:
			built += int(_build_paid(build_type, p, build_rot))
	drag_start = null
	_clear_drag_ghosts()
	if built > 0:
		Audio.special("build")
		hints.refresh()
		if not _keep_building():
			_cancel_tool()
			return
	_update_ghost()


func _build_paid(kind: String, origin: Vector2i, rot: int) -> bool:
	if not commands.give("build", [kind, origin.x, origin.y, rot, ghost_set]):
		return false
	ghost_set = _build_set(kind)  # the next preview: a new look
	return true


func _finish_road() -> void:
	# BuildingTool: three single trail tiles within 1.2 s -> tell that trails can be dragged
	if road_path.size() == 1:
		var now := Time.get_ticks_msec()
		_single_trails.append(now)
		if _single_trails.size() > 2 and now - int(_single_trails[-3]) < 1200:
			ui.add_message("DRAG_ROADS_HINT")
			_single_trails.clear()
		_single_trails = _single_trails.slice(-3)
	var built: int = commands.give("trails", [road_path.map(func(p): return [p.x, p.y])])
	if built > 0:
		Audio.special("build")
	elif road_path.size() == 1 and not roads.has(road_path[0]):
		explain_trail(road_path[0])
	road_start = null
	road_path = []
	hints.refresh()
	preview.queue_redraw()


## The building whose picture is under the mouse (selectable, or what accept takes), the
## front one where pictures overlap (FIFE getInstancesAt: a tower is picked by its roof too,
## not only by its ground); else the one standing on the tile under the mouse.
func building_under_mouse(accept := Callable(), pixels := true):
	return building_at(get_global_mouse_position(), accept, pixels)


const PICK_REACH := 8  # tiles: no building's picture reaches farther from its ground
var _pick_cache := []  # [point, accept, pixels, msec, result]: the hover test, every frame with a warship selected


## pixels false: the picture's box over its ground instead of its opaque pixels. The first
## pixel test on an atlas page reads the page back from the graphics card (~200 ms each:
## stalls while scrolling with a frigate selected, 2026-12-27), fine for a click, not for
## the cursor of every frame.
func building_at(at: Vector2, accept := Callable(), pixels := true):
	if not accept.is_valid():
		accept = selectable
	var now := Time.get_ticks_msec()
	if not _pick_cache.is_empty() and _pick_cache[0] == at and _pick_cache[1] == accept \
			and _pick_cache[2] == pixels and now - int(_pick_cache[3]) < 100:  # the mouse has not moved: the same answer
		var was = _pick_cache[4]
		if was == null or (was.has("sprite") and is_instance_valid(was.sprite) and accept.call(was)):
			return was
	var found = _building_at(at, accept, pixels)
	_pick_cache = [at, accept, pixels, now, found]
	return found


func _building_at(at: Vector2, accept: Callable, pixels := true):
	var best = null
	var best_y := -INF
	var t := to_tile(at)
	var c := Vector2i(roundi(t.x), roundi(t.y))
	var seen := {}
	# a picture reaches up from its ground, never far: only what stands on the tiles near the point
	for dx in range(-PICK_REACH, PICK_REACH + 1):
		for dy in range(-PICK_REACH, PICK_REACH + 1):
			var o = occupied.get(c + Vector2i(dx, dy))
			if o == null or seen.has(o.get("id", -1)) or not o.has("sprite") or not is_instance_valid(o.sprite):
				continue
			seen[o.get("id", -1)] = true
			var s: Sprite2D = o.sprite
			if s.global_position.y <= best_y:
				continue
			if not world.buildings.has(o.kind) or not s.is_visible_in_tree() or not accept.call(o):
				continue
			if (_opaque_at(s, at) if pixels else _in_box(s, at)) and _above_ground(o, at):
				best = o
				best_y = s.global_position.y
	if best == null:
		best = occupied.get(Vector2i(roundi(t.x), roundi(t.y)))
	if best != null and fogged(best):
		return null  # in the dark (the unexplored map)
	return best if best != null and accept.call(best) else null


## Whether the building's picture covers the point: its own image or one drawn as its child
## (the main square's houses, stalls and roofs are depth bands of their own, _set_bands).
func _opaque_at(s: Sprite2D, at: Vector2) -> bool:
	var local := s.to_local(at)
	if s.texture != null and s.get_rect().has_point(local) and opaque_at(s, local):
		return true
	for c in s.get_children():
		if c is Sprite2D and c.visible and c.texture != null:
			var cl: Vector2 = c.to_local(at)
			if c.get_rect().has_point(cl) and opaque_at(c, cl):
				return true
	return false


## Whether a sprite's picture is opaque at a point of its own (inside its rect).
func opaque_at(s: Sprite2D, local: Vector2) -> bool:
	if HEADLESS:
		return true  # blank pages (page()): no pixels to test
	var tex := s.texture as AtlasTexture
	var e: Array = s.get_meta(&"img", NO_IMG)
	if tex != null and e.size() > 4 and tex.region == Rect2(e[1], e[2], e[3], e[4]):
		var hit = Opaque.at(int(e[0]), tex.region.position + local - s.get_rect().position)
		if hit != null:
			return hit
	return s.is_pixel_opaque(local)


func _in_box(s: Sprite2D, at: Vector2) -> bool:
	if s.texture != null and s.get_rect().has_point(s.to_local(at)):
		return true
	for c in s.get_children():
		if c is Sprite2D and c.visible and c.texture != null and c.get_rect().has_point(c.to_local(at)):
			return true
	return false


## Whether a point of a building's picture is the building: on or above its ground (the
## column over its tiles), not its shadow beside it, under which another may stand.
func _above_ground(o: Dictionary, at: Vector2) -> bool:
	var a := Vector2(o.origin) - Vector2(0.5, 0.5)
	var b := a + Vector2(sim.size_of(o))
	var ground := [to_screen(a), to_screen(Vector2(b.x, a.y)), to_screen(b), to_screen(Vector2(a.x, b.y))]
	var column := PackedVector2Array(ground)
	for p in ground:
		column.append(p + Vector2(0, -4000))  # higher than any building
	return Geometry2D.is_point_in_polygon(at, Geometry2D.convex_hull(column))


## SelectableComponent: only what has tabs in the fork (not fields, trees, ruins, rubble).
func selectable(o) -> bool:
	return o != null and not world.buildings.get(o.kind, {}).get("tabs", []).is_empty()


## CursorCenteredZoom: the wheel zooms around the mouse, else around the middle of the view.
func _zoom_point(mouse: Vector2) -> Vector2:
	return mouse if Settings.option("CursorCenteredZoom") else get_viewport_rect().size / 2


## After a building, trees or a tear: BuildingTool / TearingTool go on only with Shift held
## or UninterruptedBuilding set (roads always go on); else on_escape.
func _keep_building() -> bool:
	return Input.is_key_pressed(KEY_SHIFT) or Settings.option("UninterruptedBuilding")


## One step of the wheel: a quarter at 100 % (the keys and buttons always).
func _wheel_step() -> float:
	return pow(1.25, float(Settings.option("ZoomSpeed")) / 100.0)


## The zoom the player sees (ZOOM_MIN..ZOOM_MAX, saved): the camera's times the interface
## size, which enlarges the world with the menus (settings.gd apply_ui_scale); the camera
## takes that back, so the world looks the same at every interface size.
func view_zoom() -> float:
	return camera.zoom.x * get_tree().root.content_scale_factor


func set_view_zoom(z: float) -> void:
	camera.zoom = Vector2.ONE * z / get_tree().root.content_scale_factor


## The interface size changed (settings.gd): the world keeps its zoom.
func ui_scale_changed(old: float, new: float) -> void:
	camera.zoom = camera.zoom * old / new
	if ui != null and ui.hud != null:
		ui.hud.update_ends()
		ui.hud.ui_scale_changed()
		# the interface's pictures in the version for the new size: the layers on screen
		# and the panels kept outside the tree while hidden
		var guitex := preload("res://scripts/guitex.gd")
		for c in get_children():
			if c is CanvasLayer:
				guitex.refresh(c)
		for c in [ui.info_panel, ui.buildmenu.scroll, ui.diplomacy.content]:
			if is_instance_valid(c) and c.get_parent() == null:
				guitex.refresh(c)
		ui.buildmenu.fit()


## around: the screen point that stays where it is (the cursor for the wheel, the middle
## of the screen for the zoom buttons, as UH zoom_in/zoom_out without track_cursor).
func _set_zoom(z: float, around: Vector2) -> void:
	var offset := around - get_viewport_rect().size / 2
	var before := camera.position + offset / camera.zoom
	set_view_zoom(clampf(z, ZOOM_MIN, ZOOM_MAX))
	if ui.hud != null:
		ui.hud.update_ends()
	camera.position += before - (camera.position + offset / camera.zoom)


## BuildingTool.on_escape: a building from the menu brings the menu back
## (SettlementBuildingToolLogic), the warehouse goes back to the ship (ShipBuildingToolLogic).
func _cancel_tool() -> void:
	var was := build_type
	var ship = ui.construction_ship
	var from = related_from
	stop_building()
	ui.select(null)
	related_from = null
	if from != null and not from.get("removed", false):  # BuildRelatedBuildingToolLogic
		ui.select(from)
		if "BuildRelatedTab" in ui.tab_names:
			ui._show_tab(ui.tab_names.find("BuildRelatedTab"))
		return
	if ui.buildmenu.kinds.has(was):
		ui.buildmenu.open()
	elif was == "warehouse" and ship != null:
		ui.select(ship)


func _toggle(kind: String) -> void:
	if kind not in ["demolish", "tree"] and not ui.buildmenu.available(kind):
		return  # not in a tab the player has reached, or no settlement yet
	if build_type == kind:
		stop_building()
	else:
		start_building(kind)


## Dragging the map with the middle button: handled before the GUI, so moving across a
## panel or releasing over one does not stop or stick the drag.
func _input(event: InputEvent) -> void:
	if loading != null or sim == null or halted:
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		dragging = event.pressed and Settings.option("MiddleMousePan")
	elif event is InputEventMouseButton and event.pressed and \
			event.button_index in [MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
		# NavigationTool: the side buttons rotate like comma (X1) and period (X2)
		_rotate(event.button_index == MOUSE_BUTTON_XBUTTON2)
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseMotion and dragging:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			dragging = false  # the release happened outside the window
		else:
			camera.position -= event.relative / camera.zoom
			_keep_on_map()
			_update_ghost()


## UH NavigationTool: the map scrolls while the mouse is within 10 px of the window's
## edge, faster the closer it is.
## Scrolling at the screen's edge: only in full screen (the user's wish: in a window the
## mouse leaves it at the edge, and the map must not run away then).
func _edge_scroll() -> Vector2:
	if dragging or not DisplayServer.window_is_focused() or not Settings.is_fullscreen() \
			or not Settings.option("EdgeScrolling"):
		return Vector2.ZERO
	var m := get_viewport().get_mouse_position()
	var size := get_viewport_rect().size
	if m.x < 0 or m.y < 0 or m.x > size.x or m.y > size.y:
		return Vector2.ZERO
	var d := Vector2.ZERO
	if m.x < AUTOSCROLL_WIDTH:
		d.x = -(AUTOSCROLL_WIDTH - m.x)
	elif m.x > size.x - AUTOSCROLL_WIDTH:
		d.x = AUTOSCROLL_WIDTH - (size.x - m.x)
	if m.y < AUTOSCROLL_WIDTH:
		d.y = -(AUTOSCROLL_WIDTH - m.y)
	elif m.y > size.y - AUTOSCROLL_WIDTH:
		d.y = AUTOSCROLL_WIDTH - (size.y - m.y)
	return d / AUTOSCROLL_WIDTH


func _unhandled_input(event: InputEvent) -> void:
	if loading != null or sim == null or halted:
		return
	if is_instance_valid(help_layer):  # the help waits for Esc, F1 or its button
		if event is InputEventKey and event.pressed and not event.echo and \
				(event.keycode == KEY_ESCAPE or Hotkeys.action_of(event.keycode) == "HELP"):
			toggle_help()
		return
	if pause_menu.is_open():  # the game waits; Esc goes back to it
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			pause_menu.close()
		return
	if editor != null:
		if editor.input(event):
			return
		if event is InputEventMouseButton and event.pressed:
			match event.button_index:  # what the editor leaves: zooming
				MOUSE_BUTTON_WHEEL_UP:
					_set_zoom(view_zoom() * _wheel_step(), _zoom_point(event.position))
				MOUSE_BUTTON_WHEEL_DOWN:
					_set_zoom(view_zoom() / _wheel_step(), _zoom_point(event.position))
			return
		if not event is InputEventKey:
			return
		# MainListener's keys go on below: CONSOLE, SCREENSHOT, NEXT_TRACK, MUTE_TRACK
	if logbook.is_open():  # the logbook waits too: Esc, L or F2-F4 close or switch it
		if event is InputEventKey and event.pressed and not event.echo:
			var action := "ESCAPE" if event.keycode == KEY_ESCAPE else Hotkeys.action_of(event.keycode)
			match action:
				"ESCAPE", "LOGBOOK":
					logbook.close()
				"PLAYERS_OVERVIEW":
					logbook.toggle_stats("players")
				"SHIPS_OVERVIEW":
					logbook.toggle_stats("ships")
				"SETTLEMENTS_OVERVIEW":
					logbook.toggle_stats("settlements")
		return
	if event is InputEventMouseButton:
		if event.pressed:
			ui.hud.close_resbar()
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP:
					_set_zoom(view_zoom() * _wheel_step(), _zoom_point(event.position))
				MOUSE_BUTTON_WHEEL_DOWN:
					_set_zoom(view_zoom() / _wheel_step(), _zoom_point(event.position))
				MOUSE_BUTTON_LEFT:
					if build_type == "demolish":
						drag_start = _tile_under_mouse()
						_update_hover()
					elif build_type == "tree":
						tree_start = _tile_under_mouse()
						preview.queue_redraw()
					elif build_type == "":
						if pipette:
							_use_pipette()
							return
						var o = ships.ship_under_mouse()
						if o == null:
							o = building_under_mouse()
						multi.press(event.position, o, event.ctrl_pressed)

					elif build_type == "trail":
						road_start = _tile_under_mouse()
						_update_ghost()
					elif build_type != "" and _draggable(build_type):
						drag_start = _tile_under_mouse()
						_update_ghost()
					elif build_type != "":
						var spot := fuzzy_spot(build_type, _origin_under_mouse(build_type))
						var origin: Vector2i = spot[0]
						var rot: int = spot[1]
						if not can_build(build_type, origin, rot):
							explain_problem(build_type, origin, rot)
						else:
							Audio.special("build")  # BuildingTool: PlaySound("build")
							if world.buildings[build_type].from_ship:
								var founder = ships.building_ship(origin, _size(build_type, rot))
								commands.give("found", [int(founder.id), build_type, origin.x, origin.y, rot, ghost_set, Settings.option("AutoUnload")])
								stop_building()
								ui.update_toolbar()
								# Settlement founded (ingamegui._on_new_settlement), with its speech
								ui.add_message("NEW_SETTLEMENT", origin, {"player": player_name})
							else:
								commands.give("build", [build_type, origin.x, origin.y, rot, ghost_set])
								ghost_set = _build_set(build_type)  # the next preview: a new look
								hints.refresh()
								if not _keep_building():
									_cancel_tool()
									return
							_update_ghost()
				MOUSE_BUTTON_RIGHT:
					if build_type == "" and selected != null and selected.has("ticks") and selected.get("owner") == sim.me:
						var enemy = attackable_under_mouse()
						if enemy != null:
							var enemy_owner: String = str(enemy.owner) if enemy.has("ticks") else sim.building_owner(enemy)
							if not sim.are_enemies(sim.me, enemy_owner):  # AddEnemyPair
								commands.give("diplomacy", [enemy_owner, "enemy"])
							multi.attack(enemy)  # AttackingTool: attack what is clicked
							Audio.play_at("attack_order.ogg")  # the order is heard: a horn call
						elif not multi.sail(_tile_under_mouse()):
							ui.add_message(move_failed_message(_tile_under_mouse()), _tile_under_mouse())
					else:
						_cancel_tool()
		elif event.button_index == MOUSE_BUTTON_LEFT and multi.from != null:
			multi.release()
		elif event.button_index == MOUSE_BUTTON_LEFT and road_start != null:
			_update_ghost()
			_finish_road()
		elif event.button_index == MOUSE_BUTTON_LEFT and drag_start != null and build_type == "demolish":
			var from: Vector2i = drag_start
			drag_start = null
			_demolish_area(from, _tile_under_mouse())
			if not _keep_building():
				stop_building()
		elif event.button_index == MOUSE_BUTTON_LEFT and drag_start != null and ghost:
			_finish_drag()
		elif event.button_index == MOUSE_BUTTON_LEFT and tree_start != null:
			var at := _tile_under_mouse()
			var planted := _plant_trees(tree_start, at)
			var single: bool = tree_start == at
			tree_start = null
			hints.refresh()
			preview.queue_redraw()
			if planted > 0:
				Audio.special("build")
				if not _keep_building():
					_cancel_tool()
			elif single:
				explain_problem("tree", at, 45)
	elif event is InputEventMouseMotion:
		multi.motion(event.position)
		_update_ghost()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode >= KEY_0 and event.keycode <= KEY_9 and Hotkeys.action_of(event.keycode) == "":
			multi.group_key(event.keycode - KEY_0, event.ctrl_pressed)
			return
		if event.keycode == KEY_ESCAPE and pipette:
			stop_building()
			return
		if event.keycode == KEY_ESCAPE:  # cancel the tool or the selection first, else the pause menu
			if build_type != "" or selected != null:
				_cancel_tool()
			else:
				pause_menu.open()
			return
		# the bound actions (settings, Hotkeys) first, then the port's own keys
		match Hotkeys.action_of(event.keycode):
			"HELP":  # the gameplay tips (the game goes on, as in the fork)
				toggle_help()
			"QUICKSAVE":
				if not saves.quicksave():
					Dialogs.popup(self, "Failed to quicksave.", "An error happened during quicksave.\nYour game has not been saved.")
			"QUICKLOAD":
				quickload()
			"NEXT_TRACK":
				Audio.next_track()
				if Audio.current_track != "":
					ui.add_custom(Lang.t("Now playing: {title}", {"title": Audio.track_title(Audio.current_track)}), null, 8.0)
			"MUTE_TRACK":  # never play this track again
				var muted := Audio.current_track
				Audio.disable_current_track()
				if muted != "":
					var text := Lang.t("\"{title}\" will not be played again. Settings, Music brings it back.", {"title": Audio.track_title(muted)})
					if Audio.current_track == "":
						text += " " + Lang.t("All music tracks are switched off.")
					ui.add_custom(text, null, 8.0)
			"CHAT":
				Dialogs.chat(self, func(text): commands.give("chat", [text]))
			"DESTROY_TOOL":
				_toggle("demolish")
			"BUILD_TOOL":
				if not ui.show_build_related():  # the fork: a selected building's related ones first
					ui.buildmenu.toggle()
			"ROAD_TOOL":
				_toggle("trail")
			"LOGBOOK":
				logbook.toggle()
			"PLAYERS_OVERVIEW":
				logbook.toggle_stats("players")
			"SHIPS_OVERVIEW":
				logbook.toggle_stats("ships")
			"SETTLEMENTS_OVERVIEW":
				logbook.toggle_stats("settlements")
			"PAUSE":
				commands.give("toggle_pause", [])
			"SPEED_UP":
				commands.give("speed_up", [])
			"SPEED_DOWN":
				commands.give("speed_down", [])
			"ROTATE_LEFT":
				_rotate(false)
			"ROTATE_RIGHT":
				_rotate(true)
			"ZOOM_IN":
				_set_zoom(view_zoom() * 1.25, get_viewport_rect().size / 2)
			"ZOOM_OUT":
				_set_zoom(view_zoom() / 1.25, get_viewport_rect().size / 2)
			"TRANSLUCENCY":
				toggle_translucency()
			"GRID":
				grid_layer.visible = not grid_layer.visible
			"PIPETTE":
				if pipette:
					stop_building()
				else:
					stop_building()
					pipette = true
			"TILE_OWNER_HIGHLIGHT":
				owner_highlight = not owner_highlight
				area_layer.queue_redraw()
			"HEALTH_BAR":
				health_for_all = not health_for_all
			"SHOW_SELECTED":
				multi.show_selected()
			"REMOVE_SELECTED":
				if selected != null:
					Dialogs.confirm(self, "Delete", "Are you sure you want to delete these objects?", multi.remove_selected)
			"COORD_TOOLTIP":
				coords_tip = not coords_tip
				_update_status_tip()
			"CONSOLE":
				Settings.set_option("ShowFPS", not Settings.option("ShowFPS"))
			"SCREENSHOT":
				_screenshot()
			"LEFT", "RIGHT", "UP", "DOWN":
				pass  # held: _process
			_:
				match event.keycode:  # the port's early build key and Space
					KEY_F:
						_toggle("fisherman")
					KEY_SPACE:
						commands.give("toggle_pause", [])
					KEY_PLUS:
						commands.give("speed_up", [])


## MainListener: the newest quicksaved game (also from the editor).
func quickload() -> void:
	if mp_load_refused():
		return
	if saves.newest_quicksave() != "":
		if not SaveGame.can_load(self, saves.newest_quicksave()):
			return
		pause_menu.load_asking(saves.newest_quicksave())
	else:
		Dialogs.popup(self, "No quicksaves found", "You need to quicksave before you can quickload.")


func _process(delta: float) -> void:
	if loading != null or sim == null or halted:
		return  # still loading (or a save that failed to load: only its message)
	if perflog == null:
		perflog = preload("res://scripts/perflog.gd").new(self)
	perflog.frame_started()
	_run_ticks(delta)
	var mark := Time.get_ticks_usec()
	_fade_round_selected()
	animal_ms += delta * 1000.0 * minf(ANIMALS_FASTEST, float(tick_rate) / sim.TICKS_PER_SECOND)
	if not _turns_to_prepare.is_empty():
		_prepare_some_turns()
	_turn_some_sprites()
	_show_seen_bands()
	mark = PerfLog.timed("picture bands, fading", mark)
	_update_cursor()
	mark = PerfLog.timed("mouse cursor", mark)
	_update_hover_settlement()
	_update_listener()
	saves.tick(delta)
	if editor == null:
		if toolwatch == null:
			toolwatch = preload("res://scripts/toolwatch.gd").new(self)
		toolwatch.tick()
	var keys_free := not is_instance_valid(help_layer) and get_viewport().gui_get_focus_owner() == null
	var dir := Vector2.ZERO
	if keys_free:  # the bound keys (LEFT ... DOWN) and the port's W/A/S/D
		dir = Vector2(
			float(Hotkeys.held("RIGHT")) - float(Hotkeys.held("LEFT"))
				+ float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
			float(Hotkeys.held("DOWN")) - float(Hotkeys.held("UP"))
				+ float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if dir != Vector2.ZERO:
		dir = dir.normalized()
	dir += _edge_scroll()
	if dir != Vector2.ZERO:
		var speed: float = SCROLL_SPEED * float(Settings.option("MapScrollSpeed")) / 100.0
		camera.position += dir.limit_length(1.0) * speed * delta / view_zoom()
		_keep_on_map()
		_update_ghost()
	perflog.process_done()


## View.scroll: the middle of the view stays on the map.
func _keep_on_map() -> void:
	var b: Array = world.bounds
	var at := to_tile(camera.position)
	var on := at.clamp(Vector2(b[0], b[1]), Vector2(b[2], b[3]))
	if on != at:
		camera.position = to_screen(on)


## LastActivePlayerSettlementManager.update: what the mouse is over on the map (not over
## the interface, as NavigationTool.mouseMoved).
func _update_hover_settlement() -> void:
	if ui.hud != null and ui.hud.city_hide_at > 0 and Time.get_ticks_msec() >= ui.hud.city_hide_at:
		ui.hud.city_hide_at = -1  # CityInfo: hidden now
		hud_dirty = true
	if get_viewport().gui_get_hovered_control() != null or sim == null:
		return
	var st = sim.settlement_at(_tile_under_mouse())
	if not is_same(st, hover_settlement):
		hover_settlement = st
		ui.hud.on_hover_settlement(st)  # CityInfo
		hud_dirty = true
	# LastActivePlayerSettlementManager: only the local player's settlements count
	var own = st if st != null and st.owner == sim.me else null
	if own != null and not is_same(own, last_settlement):
		last_settlement = own
		hud_dirty = true
	if hovered_was_none != (own == null):
		hovered_was_none = own == null
		hud_dirty = true


## LastActivePlayerSettlementManager.get: the last settlement the mouse was over;
## current_pos: null while the mouse is off the player's settlements.
func current_settlement(current_pos := false):
	if current_pos and hovered_was_none:
		return null
	if last_settlement != null and not sim.settlements.any(func(s): return is_same(s, last_settlement)):
		last_settlement = null
	return last_settlement


const PLAYER_NAME := "Unnamed Traveler"  # settings-template.xml Nickname
var player_name := PLAYER_NAME   # the human player's name and colour (Player.name / color)
var player_color_id := 1         # colors table id (1 = red, ColorID)


## The player of this game: a new game's choice (--name, --color), else a saved game's.
func _use_player(args: Dictionary) -> void:
	var save_path: String = args.get("loadfrom", pending_load)
	if save_path != "" and SaveGame.read(save_path).has("player"):
		var d := SaveGame.read(save_path)
		player_name = str(d.player.name)
		player_color_id = int(d.player.color)
	else:
		if args.has("name") and str(args.name) != "":
			player_name = str(args.name)
		if args.has("color"):
			player_color_id = int(args.color)
	var c = player_color()
	world.player_color = c.rgb


## StartGameOptions._get_player_list + World.init_new_world: each AI player with an unused
## default colour (not black) and a name of the ainames table, and a ship with the start
## goods at a random spot of the sea.
func _add_ai_players(count: int, seed: int, level := "easy", personality := "") -> void:
	var name_rng := RandomNumberGenerator.new()
	name_rng.seed = seed + 71
	var used_names := [player_name]
	var used_colors := [player_color_id]
	for i in count:
		var color := 14  # black, if no colour is left
		for c in world.get("player_colors", []):
			if c.name != "black" and not int(c.id) in used_colors:
				color = int(c.id)
				break
		used_colors.append(color)
		var free: Array = world.get("ai_names", []).filter(func(n): return not n in used_names)
		var name: String = free[name_rng.randi_range(0, free.size() - 1)] if not free.is_empty() else "AI%d" % (i + 1)
		used_names.append(name)
		var p: Dictionary = sim.add_player("ai%d" % (i + 1), name, color, true)
		p.gold = int(world.start.gold)
		sim.add_ship(ships.ship_start(seed * 31 + i + 7), world.start.ship, -1, {}, "HUKER_SHIP", "", p.id)
		var levels := level.split(",")  # --aidiff=easy,standard,hard: one level each, in turn (tests)
		var ai = preload("res://scripts/ai/aiplayer.gd").new(self, p, seed * 97 + i, levels[i % levels.size()], personality)
		ais.append(ai)
	for i in ais.size():
		ais[i].start(i, ais.size())
		ais[i].prepare()  # their first look at the islands and the sea while the game loads


## The simulation's local player carries the name and colour too (statistics, saves).
func _sync_player() -> void:
	sim.player.name = player_name
	sim.player.color = player_color_id


## IngameGui.show_change_name_dialog: a settlement or a ship (RenameObject).
## HelpDialog through IngameGui.toggle_help: F1 opens and closes it.
func toggle_help() -> void:
	if is_instance_valid(help_layer):
		help_layer.queue_free()
		help_layer = null
	else:
		help_layer = preload("res://scripts/helpcredits.gd").open_help(self)


func rename(obj: Dictionary, after := Callable()) -> void:
	Dialogs.change_name(self, str(obj.name), func(new_name: String):
		commands.give("rename", ["ship" if obj.has("ticks") else "settlement", int(obj.id), new_name])
		if after.is_valid():
			after.call()
		hud_dirty = true
		if ui.hud.city_settlement != null:
			ui.hud.on_hover_settlement(ui.hud.city_settlement)
		if selected != null:
			ui.select(selected))  # the panel shows the new name


## Chat: MessageWidget.add_chat ("{player}: {message}"), also in the logbook's chat.
func send_chat(text: String, who := "") -> void:
	if who == "":
		who = player_name
	ui.add_message("CHAT", null, {"player": who, "message": text})
	logbook.chat.append("%s: %s" % [who, text])


## The colour entry (name, id, rgb) of the player's colour.
func player_color() -> Dictionary:
	return color_by_id(player_color_id)


## The colour of a player (an owner id); the local player's for others (the pirate, traders).
func owner_color(owner: String) -> Color:
	var p = sim.player_by_id(owner)
	var c: Array = color_by_id(int(p.color)).rgb if p != null and owner != sim.me else world.player_color
	return Color(c[0], c[1], c[2])


## A colour of the colors table (ColorID) by its id.
func color_by_id(id: int) -> Dictionary:
	for c in world.get("player_colors", []):
		if int(c.id) == id:
			return c
	return {"name": "red", "id": 1, "rgb": world.player_color}


## AmbientSoundComponent of a building: its sound now and then at its middle.
func start_sounds(o: Dictionary, loaded := false) -> void:
	if sim.building_owner(o) != sim.me:
		return  # AmbientSoundComponent._init_playing: only the local player's
	for f in world.buildings.get(o.kind, {}).get("sounds", []):
		Audio.add_loop(o.id, f, _middle(o.kind, o.origin, o.rot), loaded)


## CommandableComponent.go: outside the world the crew refuses, else the place is unreachable.
func move_failed_message(cell: Vector2i) -> String:
	var b: Array = world.bounds
	if cell.x < int(b[0]) or cell.y < int(b[1]) or cell.x >= int(b[2]) or cell.y >= int(b[3]):
		return "MOVE_OUTSIDE_OF_WORLD"
	return "MOVE_INVALID_LOCATION"


## Sound.set_listener: the map point at the screen centre, the screen's right on the map.
func _update_listener() -> void:
	var centre := to_tile(camera.position)
	Audio.set_listener(centre, to_tile(camera.position + Vector2(32, 0)) - centre)


## Weapon._play_shot: one of the cannon sounds, only for shots near the view.
func _mine(unit: Dictionary) -> bool:
	return str(unit.get("owner", sim.LOCAL)) == sim.me


## A fight at this tile is on the screen (or just beside it).
func _battle_seen(tile: Vector2) -> bool:
	var view := get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()
	return view.grow(100.0).has_point(to_screen(tile))


func _on_shot(at: Vector2) -> void:
	if combatfx.near_view(at):
		Audio.play_at("cannon%d.ogg" % randi_range(0, 2), at)


## Collector.begin_working: the lumberjack's axe.
func _on_unit_working(u: Dictionary) -> void:
	var sounds: Array = world.units.get(u.type, {}).get("sounds", [])
	if not sounds.is_empty() and combatfx.near_view(Vector2(u.cell)):
		Audio.play_at(sounds[0], Vector2(u.cell))


## The mouse tool's cursor over the map (TearingTool, AttackingTool.mouseMoved), the
## normal one over the GUI.
func _update_cursor() -> void:
	if editor != null:
		editor.update_cursor()
		return
	var which := "default"
	if get_viewport().gui_get_hovered_control() == null:
		if build_type == "demolish":
			which = "tearing"
		elif pipette:
			which = "pipette"
		elif attackable_under_mouse(false) != null:
			which = "attacking"
	Cursors.show(which)


## AttackingTool._get_attackable_instance: an enemy ship with health (or a building that
## takes cannon fire) under the mouse, while an own warship is selected; with Shift also
## one of another player we are not at war with (the attack then declares war).
func attackable_under_mouse(pixels := true):
	# SelectionTool.apply_select: one of the selected that can attack is enough
	if not multi.ships().any(func(s): return sim.combat.is_warship(s)):
		return null
	var enemy = ships.ship_under_mouse()
	if enemy == null or not enemy.has("health"):
		# a building of another player that takes cannon fire (not a field, road or square)
		enemy = building_under_mouse(sim.combat.takes_cannon_fire, pixels)
		if enemy == null:
			return null
	var owner: String = str(enemy.get("owner", "")) if enemy.has("ticks") else sim.building_owner(enemy)
	if owner == "" or owner == sim.me:
		return null
	if sim.are_enemies(sim.me, owner) or Input.is_key_pressed(KEY_SHIFT):
		return enemy
	return null


# --- simulation in the view -------------------------------------------------------------

## The simulation's share of a frame on screen: when it cannot keep up (e.g. at 20x), the
## game runs a little slower than asked instead of the picture freezing for half a
## second. Headless runs (tests, reports) keep up to 200 ticks a frame as before.
const TICK_BUDGET_USEC := 10000
var _headless := DisplayServer.get_name() == "headless"


func _run_ticks(delta: float) -> void:
	if editor != null:  # no time passes on the editor's map
		tick_acc = 0.0
		ui.expire_messages()
		return
	tick_acc += delta * tick_rate
	var steps := 0
	var started := Time.get_ticks_usec()
	if Net.active():
		tick_acc += Net.behind(sim.tick) * 0.25  # behind the host: catches up
	while tick_acc >= 1.0 and steps < 200:
		if not Net.may_run(sim.tick):  # an order of this tick may still come
			tick_acc = minf(tick_acc, 1.0)
			break
		commands.run_due()
		sim.step()
		scenario.tick()
		if Net.active():
			Net.ticked()
		tick_acc -= 1.0
		steps += 1
		if not _headless and Time.get_ticks_usec() - started > TICK_BUDGET_USEC:
			tick_acc = minf(tick_acc, 0.999)  # what is left over is dropped
			break
	if steps == 200:
		tick_acc = 0.0
	if perflog != null:
		perflog.ticks_done(steps, Time.get_ticks_usec() - started)
	var mark := Time.get_ticks_usec()
	_update_units()
	mark = PerfLog.timed("people and animals", mark)
	ships.update_ships()
	mark = PerfLog.timed("ships", mark)
	combatfx.update(delta, tick_rate / 16.0)
	wakes.update(delta, tick_rate / 16.0)
	seagulls.update(delta, tick_rate == 0)
	wind.update(delta, tick_rate == 0)
	mark = PerfLog.timed("combat, wakes, gulls, wind", mark)
	if not rubble.is_empty():
		_clear_rubble()
	_anim_timer += delta
	if _anim_timer > 0.5:
		_anim_timer = 0.0
		for t in growing.values():
			_set_sprite_image(t.sprite, _image(t))
	for o in _animated_in_view(delta):  # every frame: twice a second, as the trees, they jerked
		if is_instance_valid(o.get("sprite")):
			_set_sprite_image(o.sprite, _image(o))
	mark = PerfLog.timed("buildings at work", mark)
	ui.expire_messages()
	_hud_timer += delta
	if hud_dirty and _hud_timer >= HUD_SECONDS:
		hud_dirty = false
		_hud_timer = 0.0
		ui.update_hud()
	mark = PerfLog.timed("top bar", mark)
	_status_timer += delta
	if _status_timer > 0.1:
		_status_timer = 0.0
		_update_status_icons()
		_warn_of_storages()
		_update_status_tip()
	_update_produced_icons()
	mark = PerfLog.timed("status icons", mark)
	if grid_layer.visible:
		grid_layer.queue_redraw()
	_tabs_timer += delta
	if _tabs_timer >= TABS_SECONDS and selected != null and ui.tab_content != null and ui.tab_content != ui.info_panel:
		_tabs_timer = 0.0
		ui.tabs.refresh()  # (a ship's takes 1-2 ms: every frame it cost a third of the frame rate)
	ui.info_timer += delta
	if ui.info_timer > 0.25 and selected != null:
		ui.info_timer = 0.0
		ui.show_info()
	PerfLog.timed("side panel", mark)


var _rate_before := 16  # Session.paused_ticks_per_second


## TogglePauseCommand: the speed before comes back.
func toggle_pause() -> void:
	set_speed(0 if tick_rate > 0 else _rate_before)
	if ui.pause_overlay != null:
		ui.pause_overlay.by_player = tick_rate == 0
		ui.pause_overlay.update()


## A pause the player did not ask for (the pause menu, the logbook, the question on quitting):
## the fork's PauseCommand(suggestion=True), which a game of several players ignores.
func suggest_speed(rate: int) -> void:
	if not mp_game:
		set_speed(rate)


var mp_game := false  # a game of several players (MPSession)


## MPSession.quickload / save: loading would leave a game of several players; saving works
## (the host can offer the saved game later).
func mp_load_refused() -> bool:
	if mp_game:
		Dialogs.popup(self, "Not possible", "A game of several players cannot be loaded here. Leave it, then host the saved game.")
	return mp_game


func set_speed(rate: int) -> void:
	if rate == 0 and tick_rate > 0:
		_rate_before = tick_rate
	tick_rate = rate
	Audio.set_game_paused(rate == 0)
	if ui.pause_overlay != null:
		ui.pause_overlay.update()
	ui.update_hud()


func _change_speed(step: int) -> void:
	if tick_rate == 0:
		Audio.special("error")  # Session.speed_up/down while paused
		return
	var rates: Array = sim.TICK_RATES
	var i := rates.find(tick_rate)
	if i < 0:
		i = rates.find(16)
	set_speed(rates[clampi(i + step, 0, rates.size() - 1)])


func _on_unit_added(u: Dictionary) -> void:
	var sprite := Sprite2D.new()
	sprite.visible = false
	objects_layer.add_child(sprite)
	unit_sprites[u.id] = [u, sprite]


func _on_unit_removed(u: Dictionary) -> void:
	if unit_sprites.has(u.id):
		unit_sprites[u.id][1].queue_free()
		unit_sprites.erase(u.id)


## FIFE picks the unit image nearest to facing + camera rotation (8 directions).
## A walk plays on the game's clock (animal_ms), so the steps keep pace with the way covered
## up to twice the normal speed; each unit starts its cycle at another point.
const TABS_SECONDS := 1.0 / 15  # the fork's tabs: their cogs turn at 12 per second
var _tabs_timer := 0.0
var _animated_shown := []          # the working and animated buildings in view
var _animated_age := 0.0           # seconds since they were looked up
var _animated_rect := Rect2()      # for this view


## The buildings with moving pictures in view (main squares, fish, those at work), looked up
## anew ten times a second and when the view has moved: most of hundreds are out of sight.
func _animated_in_view(delta: float) -> Array:
	var shown := (get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(300.0)
	_animated_age += delta
	if _animated_age < 0.1 and _near(shown, _animated_rect):
		return _animated_shown
	_animated_age = 0.0
	_animated_rect = shown
	_animated_shown = []
	for list in [working, animated]:
		for o in list.values():
			if shown.has_point(o.sprite.position):
				_animated_shown.append(o)
	return _animated_shown


## Whether two views are about the same (by less than the margin around what is drawn).
static func _near(a: Rect2, b: Rect2) -> bool:
	return a.position.distance_squared_to(b.position) < 10000.0 and a.end.distance_squared_to(b.end) < 10000.0


var _units_turn := 0
var _units_rect := Rect2()


func _update_units() -> void:
	var now := int(animal_ms)
	# only those in view are moved and animated (hundreds of animals cost ~1.5 ms a frame);
	# one out of view keeps its old place and picture until it comes into view
	var shown := (get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(200.0)
	# and the hidden ones are looked at in turn, each about every 40 ms (all when the view jumps)
	_units_turn += 1
	var turns := clampi(int(0.04 * Engine.get_frames_per_second()), 1, 6) if _near(shown, _units_rect) else 1
	_units_rect = shown
	var i := 0
	for pair in unit_sprites.values():
		var sprite: Sprite2D = pair[1]
		i += 1
		if not sprite.visible and (i + _units_turn) % turns != 0:
			continue
		var u: Dictionary = pair[0]
		var p := Vector2(u.cell)
		if u.seg != null:
			var t := clampf((sim.tick + tick_acc - float(u.seg[2])) / float(u.seg[3]), 0.0, 1.0)
			p = Vector2(u.seg[0]).lerp(Vector2(u.seg[1]), t)
		var at := to_screen(p)
		if not shown.has_point(at) or (fog != null and not fog.known(u.cell)):
			sprite.visible = false
			continue
		sprite.visible = u.visible
		if not u.visible:
			continue
		sprite.position = at
		var angle := posmod(roundi((int(u.facing) + view_rot) / 45.0) * 45, 360)
		var actions: Dictionary = world.units[u.type].sets[u.set]
		var action: String = u.action
		if not actions.has(action):
			action = "move" if action == "move_full" and actions.has("move") else "idle"
		# Collector.begin_working: act('work', repeating) plays at the job as the walk does
		var moving: bool = (u.seg != null or action == "work") and tick_rate > 0
		var anim: Dictionary = actions[action][str(angle)]
		_set_sprite_image(sprite, frame_at(anim, now + int(u.id) * 977 if moving else 0))


func _draw_area() -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_area_timed()
	PerfLog.timed("areas drawn", t)


func _draw_area_timed() -> void:
	if owner_highlight:  # World.toggle_owner_highlight
		for st in sim.settlements:
			var color := owner_color(str(st.owner))
			color.a = 0.35
			for c in st.area:
				_draw_tile(area_layer, c, color)
	hints.draw(area_layer)


# --- the range of the selected building (UH SelectableBuildingComponent) -------------------

## Settlement tiles (constructible or coast) within the radius, not the building itself,
## and the objects on them; a fisherman shows its fish grounds only (SelectableFisherComponent).
const NO_WAY_TINT := Color(1.0, 0.6, 0.3)


func show_range(o) -> void:
	_show_outlines()
	for sprite in range_tinted:
		if is_instance_valid(sprite):
			sprite.modulate = plain(sprite)
	range_tinted.clear()
	range_cells.clear()
	for one in (multi.items if multi.items.size() > 1 else [o]):
		_add_range(one)
	range_layer.queue_redraw()


var _outlines: Array = []  # the outlines of the selected buildings


func _show_outlines() -> void:
	for n in _outlines:
		if is_instance_valid(n):
			n.queue_free()
	_outlines.clear()
	for o in multi.all():
		if o.has("sprite") and not o.has("ticks") and is_instance_valid(o.sprite):
			var n := preload("res://scripts/outline.gd").new()
			o.sprite.add_child(n)
			_outlines.append(n)


func _add_range(o) -> void:
	if o != null and not o.has("ticks") and world.buildings.has(o.kind) and multi.own(o):  # no enemy ranges
		var r: int = int(world.buildings[o.kind].radius)
		if o.kind == "fisherman":
			for f in sim.buildings:
				if f.kind == "fishdeposit" and sim.rects_distance2(o, f) <= r * r:
					for c in sim.cells_of(f):
						range_cells[c] = true
		elif r > 0:
			var cells: Dictionary = hints.range_cells(o.origin, sim.size_of(o), r, false,
					bool(world.buildings[o.kind].get("range_everywhere", false)))
			range_cells.merge(cells)
			for c in cells:
				var on = occupied.get(c)
				if on != null and not is_same(on, o) and not range_tinted.has(on.sprite):
					on.sprite.modulate = tinted(on.sprite, hints.RANGE_TINT)
					range_tinted.append(on.sprite)
		# buildings that use this one and reach it (tents for a pavilion, main square or
		# school; the lumberjack for a tree): green, as the build preview shows them
		for b in sim.buildings:
			if not b.has("sprite") or sim.building_owner(b) != sim.me or not o.kind in world.buildings[b.kind].get("related", []):
				continue
			var br: int = int(world.buildings[b.kind].radius)
			if sim.rects_distance2(b, o) <= br * br and not range_tinted.has(b.sprite):
				# orange: in range, but its collectors find no way there (no trail)
				var reached := true
				var collectors: Dictionary = world.buildings[b.kind].collectors
				if not collectors.is_empty():
					reached = not sim.find_path({"type": collectors.keys()[0]}, b, o).is_empty()
				b.sprite.modulate = tinted(b.sprite, hints.RELATED_TINT if reached else NO_WAY_TINT)
				range_tinted.append(b.sprite)


func _draw_range() -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_range_timed()
	PerfLog.timed("ranges drawn", t)


func _draw_range_timed() -> void:
	for c in range_cells:
		_draw_tile(range_layer, c, hints.RANGE_COLOR)


# --- demolish -------------------------------------------------------------------------------

## TearingTool: only what is the local player's (b.owner.is_local_player): buildings of
## other players and trees or trails outside the own settlement stay.
func _demolishable(o, owner: String = sim.me) -> bool:
	return o != null and o.kind != "warehouse" and (o.kind == "tree" or not o.kind in NATURE) and _own_tile(o.origin, owner)


func _own_tile(p: Vector2i, owner: String = sim.me) -> bool:
	var st = sim.settlement_at(p)
	return st != null and st.owner == owner


var _faded: Array = []  # trees and the like around what would be torn


## TearingTool._make_surrounding_transparent.
func _see_through_around() -> void:
	for o in hover.slice(0, 40):
		var size: Vector2i = _size(o.kind, o.rot)
		for x in range(o.origin.x - 4, o.origin.x + size.x + 4):
			for y in range(o.origin.y - 4, o.origin.y + size.y + 4):
				var near = occupied.get(Vector2i(x, y))
				if near == null or not _buildable_upon(near) or not near.has("sprite") \
						or hover.any(func(h): return is_same(h, near)):
					continue
				near.sprite.modulate.a = hints.SEE_THROUGH
				_faded.append(near.sprite)


var _sel_faded: Array = []  # trees made see-through round the selected building
var _sel_for = null
var _sel_change := -1


## The trees round the selected building are see-through, so a lumberjack in the forest
## can be seen (the port's own; T still makes all of them see-through).
func _fade_round_selected() -> void:
	if is_same(selected, _sel_for) and sim.change_id == _sel_change:
		return
	_sel_for = selected
	_sel_change = sim.change_id
	for sprite in _sel_faded:
		if is_instance_valid(sprite):
			sprite.modulate.a = plain(sprite).a
	_sel_faded.clear()
	var b = selected
	if not (b is Dictionary and b.has("kind") and b.has("origin")) or str(b.kind) in NATURE:
		return
	var size: Vector2i = sim.size_of(b)
	for x in range(b.origin.x - 4, b.origin.x + size.x + 4):
		for y in range(b.origin.y - 4, b.origin.y + size.y + 4):
			var near = occupied.get(Vector2i(x, y))
			if near is Dictionary and str(near.get("kind", "")) == "tree" and near.has("sprite") \
					and is_instance_valid(near.sprite) and not _sel_faded.has(near.sprite):
				near.sprite.modulate.a = hints.SEE_THROUGH
				_sel_faded.append(near.sprite)


func _update_hover() -> void:
	for sprite in _faded:
		if is_instance_valid(sprite):
			sprite.modulate.a = plain(sprite).a
	_faded.clear()
	for o in hover:
		o.sprite.modulate = plain(o.sprite)
	hover.clear()
	if pipette and get_viewport().gui_get_hovered_control() == null:
		var o = occupied.get(_tile_under_mouse())
		if o != null and o.has("sprite"):
			hover.append(o)
			o.sprite.modulate = tinted(o.sprite, Color8(0, 200, 90) if ui.buildmenu.available(o.kind) else Color8(200, 90, 90))
	if build_type == "demolish":
		var here := _tile_under_mouse()
		for p in _rect_cells(drag_start if drag_start != null else here, here):
			var o = occupied.get(p)
			if _demolishable(o) and not hover.any(func(x): return is_same(x, o)):
				hover.append(o)
				o.sprite.modulate = tinted(o.sprite, BAD_TINT)
		_see_through_around()
	preview.queue_redraw()


## A building goes (torn down or shot down): a mine gives its deposit back.
func _tear_down(o: Dictionary) -> void:
	_remove_object(o)
	var mine_for = world.buildings.get(o.kind, {}).get("mine_for")
	if mine_for != null:  # Mine.remove: the deposit comes back with what is left
		var dep := _add_object(mine_for, "", o.origin, o.rot)
		sim.add_building(dep)
		for r in world.buildings[mine_for].deposit:
			dep.inv[r] = int(o.inv.get(r, 0))
	if world.buildings.has(o.kind) and world.buildings[o.kind].path:
		for c in _footprint(o.kind, o.origin, o.rot):
			for e in ROAD_OFFSETS:
				_recalc_road(c + e[1])
	area_layer.queue_redraw()


## UH tear tool: buildings, nature and trails go; the warehouse stays. No refund.
func _demolish(p: Vector2i, owner: String = sim.me) -> void:
	var o = occupied.get(p)
	if _demolishable(o, owner):
		_tear_down(o)
	elif roads.has(p) and _own_tile(p, owner):
		_remove_road(p)


func _remove_road(p: Vector2i) -> void:
	roads.erase(p)
	sim.paths_changed(p)
	_fields_changed(p)
	for e in ROAD_OFFSETS:
		_recalc_road(p + e[1])


## TearingTool.mouseReleased: everything under the dragged rectangle; asked first when other
## buildings would be left outside the settlement (confirm_ranged_delete).
func _demolish_area(a: Vector2i, b: Vector2i) -> void:
	var ranged := []
	var cells := []
	var warehouse = null
	var any := false
	for p in _rect_cells(a, b):
		var o = occupied.get(p)
		if o != null and o.kind == "warehouse" and _own_tile(o.origin):
			warehouse = o
		any = any or _demolishable(o) or (roads.has(p) and _own_tile(p))
		if _demolishable(o) and world.buildings.get(o.kind, {}).get("expands", false):
			if not ranged.any(func(x): return is_same(x, o)):
				ranged.append(o)
			continue
		cells.append([p.x, p.y])
	if warehouse != null and not any:  # the settlement needs it
		ui.add_message("WAREHOUSE_NOT_TEARABLE", warehouse.origin)
	commands.give("tear", [cells])
	_demolish_ranged(ranged)
	_update_hover()


func _demolish_ranged(ranged: Array) -> void:
	while not ranged.is_empty():
		var o: Dictionary = ranged.pop_front()
		if o.get("removed", false):
			continue
		var lost: Array = sim.land_lost_with(o)
		var n: int = _left_outside(lost).size() + lost.filter(func(c): return roads.has(c)).size()
		if n == 0:
			commands.give("tear_range", [int(o.id)])
			continue
		var text := Lang.t("This will destroy all the buildings that fall outside of the settlement range.") + "\n\n" + \
				Lang.tn("%s additional building will be destroyed.", "%s additional buildings will be destroyed.", n).replace("%s", str(n))
		Dialogs.confirm(self, "Destroy all buildings", text, func():
			if not o.get("removed", false):
				commands.give("tear_range", [int(o.id)])
			_demolish_ranged(ranged))
		return


# --- planting trees (UH BuildableRect: drag an area) -----------------------------------------

static func _rect_cells(a: Vector2i, b: Vector2i) -> Array:
	var out := []
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			out.append(Vector2i(x, y))
	return out


func _tree_ok(p: Vector2i, owner: String = sim.me) -> bool:
	var st = sim.settlement_at(p)
	return _land(p) and st != null and st.owner == owner and not trees_at.has(p) and not roads.has(p) \
			and (not occupied.has(p) or _buildable_upon(occupied[p]))


func _draw_tile(ci: CanvasItem, p: Vector2i, color: Color) -> void:
	var c := Vector2(p)
	ci.draw_colored_polygon(PackedVector2Array([to_screen(c + Vector2(-0.5, -0.5)),
			to_screen(c + Vector2(0.5, -0.5)), to_screen(c + Vector2(0.5, 0.5)),
			to_screen(c + Vector2(-0.5, 0.5))]), color)


## Young trees: they grow (the "work" animation) before a lumberjack can cut them.
func _plant_trees(a: Vector2i, b: Vector2i) -> int:
	return commands.give("trees", [_rect_cells(a, b).filter(func(p): return _tree_ok(p)).map(func(p): return [p.x, p.y])])


## One young tree, paid by the settlement it stands in (Build with its resource check).
func _plant_tree(p: Vector2i, owner: String = sim.me) -> bool:
	var costs: Dictionary = world.buildings.tree.costs
	var st = sim.settlement_at(p)
	if not _tree_ok(p, owner) or not sim.can_afford(costs, 1, st):
		return false
	sim.pay(costs, st)
	if occupied.has(p):  # flowers, stones, ruins, rubble
		_remove_object(occupied[p])
	var o := _add_object("tree", sim.weighted(view_rng, world.nature.tree.weights), p,
			45 + view_rng.randi_range(0, 3) * 90)
	sim.add_building(o)
	_update_sprite(o)
	return true


## FieldBuilder.coords_in_range: the free tiles in a building's range (not its own) where
## a tree may be planted.
func tree_area_cells(b: Dictionary) -> Array:
	var out := []
	var r: int = int(world.buildings[b.kind].radius)
	var size: Vector2i = sim.size_of(b)
	for x in range(b.origin.x - r, b.origin.x + size.x + r):
		for y in range(b.origin.y - r, b.origin.y + size.y + r):
			var p := Vector2i(x, y)
			var d2: int = sim.rect_distance2(b.origin, size, p)
			if d2 > 0 and d2 <= r * r and not occupied.has(p) and _tree_ok(p):
				out.append(p)
	return out


## FieldBuilder.fill_range: a tree on every such tile (each Build pays for itself).
func fill_tree_area(b: Dictionary) -> int:
	var n: int = commands.give("trees", [tree_area_cells(b).map(func(p): return [p.x, p.y])])
	if n > 0:
		Audio.special("build")
	return n


# --- status icons (UH StatusIconManager) ---------------------------------------------------

const STATUS_HELP := {  # horizons/world/status.py helptexts
	"on_fire": "This building is on fire!",
	"black_death": "The inhabitants are infected by the Black Death!",
	"unhappy": "These residents are unhappy.",
	"no_main_square": "These residents don't have access to a main square.",
	"full": "The inventory of this building is full.",
	"low_productivity": "This building has a very low productivity.",
	"decommissioned": "This building is decommissioned.",
	"not_connected": "No road leads from here to the warehouse.",
	"no_farm": "No farm reaches this field: nobody harvests it.",
	"no_candles": "The pavilion has no candles: it gives only half its faith. The pastry shop makes them.",
	"unpaid": "Stopped: your gold does not cover its running costs. It starts again when your balance allows it.",
}


## The status tooltip: the building under the mouse, or the status icon under it.
func _update_status_tip() -> void:
	var mouse := get_viewport().get_mouse_position()
	if get_viewport().gui_get_hovered_control() != null:
		ui.hud.show_status_tip("", mouse)  # over the HUD
		return
	var text := ""
	var o = occupied.get(_tile_under_mouse())
	if coords_tip:
		var t := _tile_under_mouse()
		ui.hud.show_status_tip("%d, %d  " % [t.x, t.y] + Lang.t("Press H to remove this hint"), mouse)
		return
	if o != null and o.has("lines") and status_sprites.has(o.id) and sim.building_owner(o) == sim.me:
		text = STATUS_HELP.get(sim.status_of(o), "")
	if text == "":
		var world_mouse := get_global_mouse_position()
		for id in status_sprites:
			var sp: Sprite2D = status_sprites[id]
			if sp.texture != null and Rect2(sp.position - sp.texture.get_size() * sp.scale / 2,
					sp.texture.get_size() * sp.scale).has_point(world_mouse - status_layer.position):
				for b in sim.buildings:
					if b.id == id:
						text = STATUS_HELP.get(sim.status_of(b), "")
				break
	# the port's: a field has no panel, so its name shows under the mouse (which crop it is)
	if text == "" and o != null and build_type == "" and world.buildings.get(o.get("kind", ""), {}).get("field", false) \
			and (fog == null or fog.known(_tile_under_mouse())):
		text = str(world.buildings[o.kind].name)
	ui.hud.show_status_tip(text, mouse)


# --- TRANSLUCENCY and GRID ----------------------------------------------------------------

const TRANSLUCENT := (255.0 - 180.0) / 255.0


## The colour of a sprite without any tint: see-through while T is on (keep_translucency).
static func plain(sprite: CanvasItem) -> Color:
	return Color(1, 1, 1, TRANSLUCENT) if sprite.has_meta("see_through") else Color.WHITE


static func tinted(sprite: CanvasItem, tint: Color) -> Color:
	return Color(tint, tint.a * plain(sprite).a)


## worldutils.toggle_translucency: the buildings of the translucent kinds there are now
## (trees, mountains, mines, ambient) become see-through (TRANSPARENCY_VALUE 180 of 255);
## the next T makes them solid again.
func toggle_translucency() -> void:
	_sel_change = -1  # the trees round the selected building see-through again
	translucency_on = not translucency_on
	if translucency_on:
		for o in objects:
			_make_translucent(o)
		return
	for o in translucent:
		if o.has("sprite") and is_instance_valid(o.sprite):
			o.sprite.modulate.a = 1.0
			o.sprite.remove_meta("see_through")
	translucent.clear()


## The port's: a tree planted or grown while T is on is see-through at once (the fork only
## changed the trees there were when T was pressed).
func _make_translucent(o: Dictionary) -> void:
	if world.buildings.get(o.kind, {}).get("translucent", false) and o.has("sprite"):
		o.sprite.modulate.a = TRANSLUCENT
		o.sprite.set_meta("see_through", true)
		translucent.append(o)


## GridRenderer: the outline of every tile on the screen.
func _draw_grid() -> void:  # (timed for the slow frame log)
	var t := Time.get_ticks_usec()
	_draw_grid_timed()
	PerfLog.timed("grid drawn", t)


func _draw_grid_timed() -> void:
	var rect := get_viewport_rect()
	var inv := get_canvas_transform().affine_inverse()
	var corners := [inv * rect.position, inv * Vector2(rect.end.x, rect.position.y), inv * rect.end,
		inv * Vector2(rect.position.x, rect.end.y)]
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c in corners:
		var t := to_tile(c)
		lo = Vector2(minf(lo.x, t.x), minf(lo.y, t.y))
		hi = Vector2(maxf(hi.x, t.x), maxf(hi.y, t.y))
	var lines := PackedVector2Array()
	for x in range(floori(lo.x) - 1, ceili(hi.x) + 2):
		lines.append(to_screen(Vector2(x - 0.5, lo.y - 1.5)))
		lines.append(to_screen(Vector2(x - 0.5, hi.y + 1.5)))
	for y in range(floori(lo.y) - 1, ceili(hi.y) + 2):
		lines.append(to_screen(Vector2(lo.x - 1.5, y - 0.5)))
		lines.append(to_screen(Vector2(hi.x + 1.5, y - 0.5)))
	grid_layer.draw_multiline(lines, Color(1, 1, 1, 0.5), 1.0 / camera.zoom.x)


# --- ProductionFinishedIconManager ---------------------------------------------------------

const PRODUCED_STEPS := 20  # animation_duration: 20 steps of 1 px, one per tick at normal speed
var produced_icons: Array = []  # [node, building, start (s), offset]


## ResourceProduced: the good's icon and the building's stock rise above it for a moment.
## Only tradeable goods shown in inventories; one after another if there are several. The
## animation keeps the normal game speed's pace whatever the speed (as the fork's).
func _on_resource_produced(b: Dictionary, produced: Dictionary) -> void:
	if not Settings.option("ShowResourceIcons") or not b.has("sprite") or sim.building_owner(b) != sim.me:
		return
	var delay: float = 1.0 / sim.TICKS_PER_SECOND
	for r in produced:
		var res: Dictionary = world.resources.get(r, {})
		var n: int = sim.amount(b, r)
		if not res.get("tradeable", false) or not res.get("inventory", true) or n <= 0:
			continue
		var node := Node2D.new()
		var bg := Sprite2D.new()
		bg.texture = preload("res://scripts/guitex.gd").load_gui("images/background/produced_notification.png")
		node.add_child(bg)
		var ic := Sprite2D.new()
		ic.texture = preload("res://scripts/guitex.gd").load_gui("icons/resources/32/%03d.png" % int(r))
		ic.scale = Vector2.ONE * 24.0 / 32.0
		ic.position = Vector2(-14, 0)
		node.add_child(ic)
		var l := Label.new()
		l.text = str(n)
		l.add_theme_font_override("font", load("res://gen/menu/LinLibertine.ttf"))
		l.add_theme_font_size_override("font_size", 15)
		l.add_theme_color_override("font_color", Color.BLACK)
		l.position = Vector2(2, -11)
		node.add_child(l)
		node.visible = false
		status_layer.add_child(node)
		produced_icons.append([node, b, Time.get_ticks_msec() / 1000.0 + delay])
		delay += float(PRODUCED_STEPS) / sim.TICKS_PER_SECOND


func _update_produced_icons() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for e in produced_icons.duplicate():
		var node: Node2D = e[0]
		var step := int((now - float(e[2])) * sim.TICKS_PER_SECOND)
		if step >= PRODUCED_STEPS or e[1].get("removed", false):
			node.queue_free()
			produced_icons.erase(e)
			continue
		node.visible = step >= 0
		var size := Vector2(_size(e[1].kind, e[1].rot))
		node.position = to_screen(Vector2(e[1].origin) + size / 4.0) + Vector2(0, -50 - maxi(step, 0)) / camera.zoom
		node.scale = Vector2.ONE / camera.zoom


## Above the building (origin + size / 4, as UH), 30 px higher, the same size at every zoom.
var _storages_told := {}  # storage tents the player was told about


## A new storage tent that no road joins to the warehouse: one message.
func _warn_of_storages() -> void:
	for b in sim.of_kind("storagetent"):
		var age: int = sim.tick - int(b.get("built_at", -1000000))
		if age > 2 * sim.UNCONNECTED_GRACE or _storages_told.has(b.id) or not sim.storage_warned(b):
			continue
		_storages_told[b.id] = true
		ui.add_custom("No road leads from this storage to the warehouse. It works all the same.", b.origin)


func _update_status_icons() -> void:
	var now := Time.get_ticks_msec()
	var seen := {}
	var shown := (get_viewport().get_canvas_transform().affine_inverse() * get_viewport_rect()).grow(200.0)  # with room for tall buildings
	for kind in sim.by_kind:
		if kind == "tree" or kind == "ambient" or kind.ends_with("deposit"):
			continue  # nothing ever happens to them
		for b in sim.by_kind[kind]:
			if b.has("sprite") and shown.has_point(b.sprite.position):
				_update_status_icon(b, now, seen)
	for id in status_sprites.keys():
		if not seen.has(id):
			status_sprites[id].queue_free()
			status_sprites.erase(id)


func _update_status_icon(b: Dictionary, now: int, seen: Dictionary) -> void:
	var status: String = sim.status_of(b)
	if status == "":
		return
	seen[b.id] = true
	var sprite: Sprite2D = status_sprites.get(b.id)
	if sprite == null:
		sprite = Sprite2D.new()
		status_layer.add_child(sprite)
		status_sprites[b.id] = sprite
	# (the port's own status has the fork's "no main square" icon)
	var icon: String = {"not_connected": "no_main_square", "no_farm": "low_productivity", "no_candles": "low_productivity"}.get(status, status)
	var e: Array = frame_at(world.status[icon], now)
	sprite.texture = _tex(e)
	var size := Vector2(_size(b.kind, b.rot))
	# the same size on screen when zoomed out (UH); zoomed in it grows with the buildings,
	# so that at 2x it is not half their size (the HD frames are sharp up to 2x)
	var grow := maxf(1.0, view_zoom())
	sprite.position = to_screen(Vector2(b.origin) + size / 4.0) + Vector2(0, -30) * grow / camera.zoom
	sprite.scale = Vector2.ONE * float(e[5]) * grow / camera.zoom
