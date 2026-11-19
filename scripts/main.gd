extends Node2D

const SAVE_PATH := "user://quicksave.json"
const SAVE_VERSION := 1
const AUTOSCROLL_WIDTH := 10.0  # VIEW.AUTOSCROLL_WIDTH
const TRANSFER_STEP := 10  # goods per click between ship and warehouse
static var pending_load := ""  # set before reloading the scene to load a game
## The view: sea, island ground, trees, roads, buildings and units of the simulation
## (sim.gd), a turning camera, the build tools, the top bar and a building panel.

const TILE_W := 64.0
const TILE_H := 32.0
const CHUNK := 16
const ZOOM_MIN := 0.5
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
var roads := {}         # Vector2i -> road action ("ac", "single", ...)
var trees_at := {}      # Vector2i -> tree object (for the forest litter)
var constructible := {}
var view_rot := 45
var camera: Camera2D
var sea: Node2D
var chunks: Array = []
var fields: Node2D      # forest litter and roads (UH LAYERS.FIELDS)
var objects_layer: Node2D
var preview: Node2D     # road under construction
var ghost: Sprite2D
var build_type := ""
var road_start = null   # Vector2i while dragging a trail
var road_path: Array = []
var dragging := false
var buttons := {}
var sim
var tick_rate := 16
var tick_acc := 0.0
var unit_sprites := {}  # unit dictionary -> Sprite2D
var growing := {}       # trees in their growing animation -> true
var hud_labels := {}
var speed_label: Label
var area_layer: Node2D  # settlement border while building
var _anim_timer := 0.0
var next_id := 0
var view_rng := RandomNumberGenerator.new()  # looks only (which tent image)
var animated := {}      # buildings with animated images (main square, fish): id -> object
var fish_layer: Node2D  # fish deposits swim below the ships (UH LAYERS.FIELDS)
var hover = null        # object under the demolish tool
var info_panel: PanelContainer
var info_label: RichTextLabel
var selected = null     # object shown in the panel
var _info_timer := 0.0
var tax_box: VBoxContainer
var cargo_box: VBoxContainer
var ring_layer: Node2D
var status_layer: Node2D
var _status_timer := 0.0
var tex_cache := {}       # atlas region -> AtlasTexture, made once
var status_sprites := {}  # building id -> Sprite2D of its status icon
var tree_start = null     # Vector2i while dragging a tree rectangle
var args_pavilion := false
var lone_tent = null  # autotest
var args_clay := false
var message_box: VBoxContainer
var messages_shown: Array = []   # [control, ends at ms]
var last_message := {}           # id -> [ms, point] for the duplicate check  # autotest: also build a pavilion
var cargo_labels := {}  # resource -> label in the ship panel
var ui_layer: CanvasLayer
var toast: Label
var sea_cells := {}     # Vector2i -> true: the open sea and the water connected to it
var ship_sprites := {}  # ship id -> [ship, sprite, colour mask sprite]
var quick := false      # previews/tests: the warehouse stands at the start, no ship
var tax_labels: Array = []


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
	var text := FileAccess.get_file_as_string("res://gen/world.json")
	world = JSON.parse_string(text)
	for i in int(world.pages):
		pages.append(load("res://gen/atlas_%d.png" % i))
	for g in world.constructible:
		constructible[int(g)] = true
	var args := _cmdline()
	if args.has("rot"):
		view_rot = int(args.rot)

	sim = preload("res://scripts/sim.gd").new(world, roads)
	sim.walkable = _walkable
	sim.land = func(p): return ground.has(p)
	sim.water = _water
	sim.beach_edge = func(p): return ground.get(p, -1) == 5  # GROUND.COAST_SOUTH
	sim.settler_ruined.connect(_on_settler_ruined)
	sim.settler_level_changed.connect(_on_settler_level)
	sim.unit_removed.connect(_on_unit_removed)
	sim.building_changed.connect(_on_building_changed)
	sim.unit_added.connect(_on_unit_added)
	sim.inventory_changed.connect(_update_hud)
	sim.ship_added.connect(_on_ship_added)
	sim.message.connect(add_message)
	sim.player_level_changed.connect(_on_player_level)
	sim.sea = func(p): return sea_cells.has(p)

	_add_sea()
	_add_ground()
	_find_sea()
	fields = Node2D.new()
	fields.z_index = -1
	fields.draw.connect(_draw_fields)
	add_child(fields)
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
	ring_layer.draw.connect(_draw_ring)
	add_child(ring_layer)
	area_layer = Node2D.new()
	area_layer.z_index = -1
	area_layer.draw.connect(_draw_area)
	add_child(area_layer)

	camera = Camera2D.new()
	add_child(camera)
	if args.has("loadfrom"):
		pending_load = args.loadfrom
	if pending_load != "":
		var path := pending_load
		pending_load = ""
		_load_game(path)
		_run_cmdline(args)
		return
	if not (args.has("seed") and args.seed == "none"):
		var seed := int(args.get("seed", "1"))
		_place_clay_deposits(seed)
		preload("res://scripts/nature.gd").generate(ground, world.nature, seed,
				func(kind, set, cell, rot):
					if kind != "fishdeposit" and occupied.has(cell):
						return  # a clay deposit is there
					var o := _add_object(kind, set, cell, rot)
					if kind in ["tree", "fishdeposit"]:
						sim.add_building(o, kind == "tree")
						_update_sprite(o),
				func(p): return world.coastline.has(float(ground[p])),
				_fish_fits, world.buildings.fishdeposit.weights)
	quick = args.has("autotest") or args.has("quickstart")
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
		var ship: Dictionary = sim.add_ship(_ship_start(int(args.get("seed", "1"))), world.start.ship)
		camera.position = to_screen(Vector2(ship.cell))
		_add_toolbar()
		_select(ship)
		add_message("NEW_WORLD")
	if quick:
		_add_toolbar()
	_refresh_view()
	_run_cmdline(args)


## One image from an atlas page, placed like UH's place_image: centred on the anchor,
## shifted up so the anchor is the middle of the footprint. HD images count half.
func draw_image(ci: CanvasItem, e: Array, anchor: Vector2, tint := Color.WHITE) -> void:
	var s: float = e[5]
	var w := roundf(e[3] * s)
	var h := roundf(e[4] * s)
	var center := anchor + Vector2(0, int(w) / 4 - int(h) / 2)
	ci.draw_texture_rect_region(pages[int(e[0])], Rect2(center - Vector2(w, h) / 2, Vector2(w, h)),
			Rect2(e[1], e[2], e[3], e[4]), tint)


func _add_sea() -> void:
	sea = Node2D.new()
	sea.z_index = -3
	add_child(sea)
	sea.draw.connect(func():
		var tile: Dictionary = world.tiles["%s+%d" % [world.sea_tile, image_rotation(0)]]
		var blocks: Array = world.sea.duplicate()
		# the 10x10 block starts at (x + 1, y - 9) of its anchor, see World._init_water
		var mid := func(a): return Vector2(a[0] + 1 + 4.5, a[1] - 9 + 4.5)
		blocks.sort_custom(func(a, b): return depth(mid.call(a)) < depth(mid.call(b)))
		for a in blocks:
			draw_image(sea, tile.frames[0], to_screen(mid.call(a))))


func _add_ground() -> void:
	var by_chunk := {}
	for g in world.ground:
		var p := Vector2i(int(g[0]), int(g[1]))
		ground[p] = int(g[2])
		var c := Vector2i(floori(p.x / float(CHUNK)), floori(p.y / float(CHUNK)))
		if not by_chunk.has(c):
			var chunk := preload("res://scripts/ground_chunk.gd").new()
			chunk.main = self
			chunk.z_index = -2
			chunk.set_meta("middle", Vector2(c) * CHUNK + Vector2.ONE * (CHUNK / 2.0))
			by_chunk[c] = chunk
			chunks.append(chunk)
			add_child(chunk)
		var frames: int = world.tiles[g[3] + "+45"].frames.size()
		by_chunk[c].add_tile(p, g[3], int(g[4]), int(g[2]), frames)


## Everything that depends on the view rotation.
func _refresh_view() -> void:
	sea.queue_redraw()
	chunks.sort_custom(func(a, b): return depth(a.get_meta("middle")) < depth(b.get_meta("middle")))
	for i in chunks.size():
		move_child(chunks[i], sea.get_index() + 1 + i)
		chunks[i].rebuild()
	for o in objects:
		_update_sprite(o)
	fields.queue_redraw()
	area_layer.queue_redraw()
	preview.queue_redraw()
	if ghost:
		ghost.queue_free()
		ghost = null
		if build_type not in ["", "trail", "demolish", "tree"]:
			ghost = _new_ghost(build_type)
	_update_ghost()


func rotate_view(step: int) -> void:
	var middle := to_tile(camera.position)
	view_rot = ROTATIONS[posmod(ROTATIONS.find(view_rot) + step, 4)]
	camera.position = to_screen(middle)
	_refresh_view()


# --- objects ---------------------------------------------------------------------

func _size(kind: String) -> Vector2i:
	if world.buildings.has(kind):
		var s: Array = world.buildings[kind].size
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


func _footprint(kind: String, origin: Vector2i) -> Array[Vector2i]:
	var size := _size(kind)
	var cells: Array[Vector2i] = []
	for dx in size.x:
		for dy in size.y:
			cells.append(origin + Vector2i(dx, dy))
	return cells


func _middle(kind: String, origin: Vector2i) -> Vector2:
	# UH Building.getInstance: origin + size / 2 - 0.5
	return Vector2(origin) + Vector2(_size(kind)) / 2 - Vector2(0.5, 0.5)


static func _buildable_upon(o) -> bool:
	return o != null and o.kind in ["tree", "ambient", "ruin"]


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


func _fish_fits(origin: Vector2i) -> bool:
	for dx in 2:
		for dy in 2:
			var c := origin + Vector2i(dx, dy)
			if not _water(c) or _coast(c) or occupied.has(c):
				return false
	return true


func _land(cell: Vector2i) -> bool:
	return constructible.has(ground.get(cell, -1))


func can_build(kind: String, origin: Vector2i) -> bool:
	var d: Dictionary = world.buildings[kind]
	if d.from_ship and quick and sim.warehouse() == null:
		return _quick_warehouse_ok(origin)
	if d.from_ship:
		# UH BuildableSingleFromShip: one warehouse, near the ship, ocean within 3 tiles
		var ship = _building_ship(origin, _size(kind))
		if sim.warehouse() != null or ship == null or not sim.ship_can_afford(ship, d.costs):
			return false
		if not _ocean_near(origin, _size(kind)):
			return false
	elif not sim.can_afford(d.costs):
		return false
	if d.mine_for != null:
		# UH BuildableSingleOnDeposit: exactly on one deposit of its kind, in the settlement
		var dep = occupied.get(origin)
		if dep == null or dep.kind != d.mine_for or dep.origin != origin:
			return false
		for cell in _footprint(kind, origin):
			if not sim.area.has(cell) or not is_same(occupied.get(cell), dep):
				return false
		return true
	# UH BuildableSingleOnCoast: coast or flat land, at least one of each
	var coast := 0
	var flat := 0
	for cell in _footprint(kind, origin):
		if _coast(cell):
			coast += 1
		elif _land(cell):
			flat += 1
		else:
			return false
		if roads.has(cell):
			return false
		if not d.from_ship and not sim.area.has(cell):
			return false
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


## The ship a warehouse at origin would be built from (within 5 tiles), or null.
func _building_ship(origin: Vector2i, size: Vector2i):
	for ship in sim.ships:
		if sim.ship_distance(ship, origin, size) <= float(world.ship_build_distance):
			return ship
	return null


## UH BuildableSingleOnOcean: open sea within a circle of radius 3 around a tile.
func _ocean_near(origin: Vector2i, size: Vector2i) -> bool:
	for x in range(origin.x - 3, origin.x + size.x + 3):
		for y in range(origin.y - 3, origin.y + size.y + 3):
			if sea_cells.has(Vector2i(x, y)) and sim.rect_distance2(origin, size, Vector2i(x, y)) <= 9:
				return true
	return false


## The sea: every water tile (no land, no beach) connected to the map's corner.
func _find_sea() -> void:
	var b: Array = world.bounds
	var todo := [Vector2i(int(b[0]), int(b[1]))]
	while not todo.is_empty():
		var c: Vector2i = todo.pop_back()
		if sea_cells.has(c) or c.x < int(b[0]) or c.y < int(b[1]) or c.x >= int(b[2]) or c.y >= int(b[3]):
			continue
		if ground.has(c) and (_land(c) or _coast(c)):
			continue
		sea_cells[c] = true
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			todo.append(c + d)


## UH worldutils.get_random_possible_ship_position: open water, no island within 2 tiles.
func _ship_start(seed: int) -> Vector2i:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var b: Array = world.bounds
	while true:
		var p := Vector2i(r.randi_range(int(b[0]) + 2, int(b[2]) - 3), r.randi_range(int(b[1]) + 2, int(b[3]) - 3))
		var ok := sea_cells.has(p)
		for sx in [-1, 0, 1]:
			for sy in [-1, 0, 1]:
				if ground.has(p + Vector2i(sx * 2, sy * 2)) and not sea_cells.has(p + Vector2i(sx * 2, sy * 2)):
					ok = false
		if ok:
			return p
	return Vector2i.ZERO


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


func _image(o: Dictionary) -> Array:
	var r := str(image_rotation(o.rot))
	if world.buildings.has(o.kind) and o.kind != "tree":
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


## One AtlasTexture per atlas region, so changing frames creates no new resources.
func _tex(e: Array) -> AtlasTexture:
	var key := Vector4i(int(e[0]), int(e[1]), int(e[2]), int(e[3]))
	var tex: AtlasTexture = tex_cache.get(key)
	if tex == null:
		tex = AtlasTexture.new()
		tex.atlas = pages[int(e[0])]
		tex.region = Rect2(e[1], e[2], e[3], e[4])
		tex_cache[key] = tex
	return tex


func _set_sprite_image(sprite: Sprite2D, e: Array) -> void:
	var tex := _tex(e)
	var s: float = e[5]
	var w := roundf(e[3] * s)
	var h := roundf(e[4] * s)
	sprite.texture = tex
	sprite.scale = Vector2(s, s)
	sprite.offset = Vector2(0, int(w) / 4 - int(h) / 2) / s


func _update_sprite(o: Dictionary) -> void:
	_set_sprite_image(o.sprite, _image(o))
	o.sprite.position = to_screen(_middle(o.kind, o.origin))
	_update_overlays(o)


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
		o.sprite.add_child(child)


func _on_building_changed(b: Dictionary) -> void:
	if not b.has("sprite") or b.get("removed", false):
		return
	if b.kind == "tree":
		if b.state == "producing":
			growing[b.id] = b
		else:
			growing.erase(b.id)
	_update_sprite(b)


func _add_object(kind: String, set: String, origin: Vector2i, rot: int, id := -1) -> Dictionary:
	next_id += 1
	var look := 0
	if world.buildings.has(kind) and world.buildings[kind].has("level_weights"):
		# Building.get_initial_level: new buildings have the player's tier (settlers start low)
		var levels: Array = world.buildings[kind].level_weights
		if not world.buildings[kind].settler:
			look = mini(sim.settler_level, levels.size() - 1)
		if set == "":
			set = sim.weighted(view_rng, levels[look])
	elif set == "" and world.buildings.has(kind):
		set = sim.weighted(view_rng, world.buildings[kind].weights)
	var o := {"id": next_id if id < 0 else id, "kind": kind, "set": set, "origin": origin, "rot": rot,
		"look": look}
	if kind == "fishdeposit":
		o.speed = 0.7 + view_rng.randf() * 0.6  # UH Fish: different speeds
	o.sprite = _sprite_for(_image(o))
	o.sprite.position = to_screen(_middle(kind, origin))
	(fish_layer if kind == "fishdeposit" else objects_layer).add_child(o.sprite)
	if kind != "tree" and world.buildings.has(kind):
		if world.buildings[kind].sets[set]["45"].frames.size() > 1:
			animated[o.id] = o
	objects.append(o)
	for cell in _footprint(kind, origin):
		occupied[cell] = o
	if kind == "tree":
		trees_at[origin] = o
		fields.queue_redraw()
	return o


func _remove_object(o: Dictionary) -> void:
	if o.has("lines"):
		sim.remove_building(o)
	growing.erase(o.id)
	animated.erase(o.id)
	if hover != null and is_same(hover, o):
		hover = null
	if selected != null and is_same(selected, o):
		_select(null)
	o.sprite.queue_free()
	sim.erase_same(objects, o)
	for cell in _footprint(o.kind, o.origin):
		occupied.erase(cell)
	if o.kind == "tree":
		trees_at.erase(o.origin)
		fields.queue_redraw()


## A building; trees and ambient objects under it go away, as in UH.
func _place(kind: String, origin: Vector2i) -> void:
	var taken := {}  # a mine takes over the deposit's goods (Mine.get_prebuild_data)
	for cell in _footprint(kind, origin):
		if occupied.has(cell):
			if world.buildings[kind].mine_for != null:
				taken = occupied[cell].inv.duplicate()
			_remove_object(occupied[cell])
	var o := _add_object(kind, "", origin, 45)
	sim.add_building(o)
	for r in taken:
		sim.alter(o, r, int(taken[r]))
	area_layer.queue_redraw()
	if world.buildings[kind].path:  # trails next to the main square join it
		for c in sim.cells_of(o):
			for e in ROAD_OFFSETS:
				_recalc_road(c + e[1])
		fields.queue_redraw()


func _on_settler_level(b: Dictionary) -> void:
	var levels: Array = world.buildings[b.kind].level_weights
	b.set = sim.weighted(view_rng, levels[mini(b.level, levels.size() - 1)])
	_update_sprite(b)


## UH Settlement.level_upgrade: the other buildings take the new tier's look.
func _on_player_level(level: int) -> void:
	_update_toolbar()
	for o in objects:
		var d: Dictionary = world.buildings.get(o.kind, {})
		if d.is_empty() or d.settler or not d.has("level_weights") or not o.has("lines"):
			continue
		var levels: Array = d.level_weights
		if level < levels.size() and int(o.get("look", 0)) < level:
			o.look = level
			o.set = sim.weighted(view_rng, levels[level])
			if animated.has(o.id) or d.sets[o.set]["45"].frames.size() > 1:
				animated[o.id] = o
			_update_sprite(o)


func _on_settler_ruined(b: Dictionary) -> void:
	var origin: Vector2i = b.origin
	_remove_object(b)
	_add_object("ruin", "", origin, 45)


# --- fields layer: forest litter and roads -----------------------------------------

## UH grass.add_tree_litter: only where the 7x7 tiles around the tree are all habitat.
func _has_litter(p: Vector2i) -> bool:
	for dx in range(-3, 4):
		for dy in range(-3, 4):
			if ground.get(p + Vector2i(dx, dy), -1) != 3:
				return false
	return true


func _draw_fields() -> void:
	var litter: Array = world.litter[str(image_rotation(0))]
	var spots: Array = []
	for p in trees_at:
		if _has_litter(p):
			spots.append(p)
	spots.sort_custom(func(a, b): return depth(a) < depth(b))
	for p in spots:
		draw_image(fields, litter, to_screen(Vector2(p)))
	var cells: Array = roads.keys()
	cells.sort_custom(func(a, b): return depth(a) < depth(b))
	for p in cells:
		draw_image(fields, _road_image(roads[p]), to_screen(Vector2(p)))


func _road_image(action: String) -> Array:
	return world.road[action][str(image_rotation(45))]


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


func _recalc_road(p: Vector2i) -> void:
	if roads.has(p):
		roads[p] = road_action(p, _is_road)


func _place_road(p: Vector2i) -> void:
	if occupied.has(p):
		_remove_object(occupied[p])
	roads[p] = "single"
	for d in [Vector2i.ZERO] + ROAD_OFFSETS.map(func(e): return e[1]):
		_recalc_road(p + d)
	fields.queue_redraw()


func _road_ok(p: Vector2i) -> bool:
	return _land(p) and (roads.has(p) or not occupied.has(p) or _buildable_upon(occupied[p]))


## Trails can be planned anywhere on land, but only built inside the settlement.
func _road_buildable(p: Vector2i) -> bool:
	return roads.has(p) or sim.area.has(p)


## Where collectors may walk: land without buildings (trees and stones are fine).
func _walkable(p: Vector2i) -> bool:
	if not ground.has(p) or not (_land(p) or world.coastline.has(float(ground[p]))):
		return false
	return roads.has(p) or not occupied.has(p) or _buildable_upon(occupied[p])


## UH a_star_find_path for trails: shortest, then fewest turns.
func road_path_between(a: Vector2i, b: Vector2i) -> Array:
	if not _road_ok(a) or not _road_ok(b):
		return []
	if a == b:
		return [a]
	var moves := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]
	var best := {}      # [cell, axis] -> [cost, previous key]
	var heap := []      # [estimate, cost, key]
	for axis in 2:
		var key := [a, axis]
		best[key] = [0, null]
		_heap_push(heap, [Vector2(a).distance_to(Vector2(b)) * 100, 0, key])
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
			if not _road_ok(cell) or absi(cell.x - a.x) + absi(cell.y - a.y) > 200:
				continue
			var axis := 0 if m.x != 0 else 1
			var cost: int = item[1] + 100 + (1 if axis != key[1] else 0)
			var next := [cell, axis]
			if not best.has(next) or best[next][0] > cost:
				best[next] = [cost, key]
				_heap_push(heap, [cost + Vector2(cell).distance_to(Vector2(b)) * 100, cost, next])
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


## A ring on the water under the selected ship.
func _draw_ring() -> void:
	if selected != null and selected.has("ticks") and ship_sprites.has(selected.id):
		var c: Vector2 = ship_sprites[selected.id][1].position
		var ring := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			ring.append(c + Vector2(cos(a) * 44, sin(a) * 22))
		ring_layer.draw_polyline(ring, Color(1, 1, 1, 0.8), 2.0)


func _draw_preview() -> void:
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
		var ok: bool = _road_ok(p) and _road_buildable(p) and sim.can_afford(world.trail_costs)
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
	for p in cells:
		var action := road_action(p, func(q): return in_path.has(q) or _is_road(q))
		draw_image(preview, _road_image(action), to_screen(Vector2(p)), OK_TINT if in_path[p] else BAD_TINT)


# --- building tools ------------------------------------------------------------------

func _tile_under_mouse() -> Vector2i:
	var t := to_tile(get_global_mouse_position())
	return Vector2i(roundi(t.x), roundi(t.y))


func _origin_under_mouse(kind: String) -> Vector2i:
	var size := _size(kind)
	var t := to_tile(get_global_mouse_position()) - Vector2(size - Vector2i.ONE) / 2
	return Vector2i(roundi(t.x), roundi(t.y))


func _new_ghost(kind: String) -> Sprite2D:
	var g := _sprite_for(world.buildings[kind].rotations[str(image_rotation(45))])
	g.z_index = 1
	add_child(g)
	return g


func start_building(kind: String) -> void:
	stop_building()
	build_type = kind
	for k in buttons:
		buttons[k].set_pressed_no_signal(k == kind)
	if kind not in ["trail", "demolish", "tree"]:
		ghost = _new_ghost(kind)
	area_layer.queue_redraw()
	_update_ghost()


func stop_building() -> void:
	build_type = ""
	tree_start = null
	road_start = null
	road_path = []
	for k in buttons:
		buttons[k].set_pressed_no_signal(false)
	if ghost:
		ghost.queue_free()
		ghost = null
	preview.queue_redraw()
	area_layer.queue_redraw()


func _update_ghost() -> void:
	_update_hover()
	if build_type == "tree":
		preview.queue_redraw()
		return
	if build_type == "trail":
		if road_start != null:
			road_path = road_path_between(road_start, _tile_under_mouse())
		preview.queue_redraw()
		return
	if not ghost:
		return
	var origin := _origin_under_mouse(build_type)
	ghost.position = to_screen(_middle(build_type, origin))
	ghost.modulate = OK_TINT if can_build(build_type, origin) else BAD_TINT
	if ghost.get_meta("origin", Vector2i(-99999, 0)) != origin:
		ghost.set_meta("origin", origin)
		area_layer.queue_redraw()


func _finish_road() -> void:
	for p in road_path:
		if not roads.has(p) and _road_buildable(p) and sim.can_afford(world.trail_costs):
			sim.pay(world.trail_costs)
			_place_road(p)
	road_start = null
	road_path = []
	preview.queue_redraw()


func _tool_button(kind: String, tip: String, icon: Texture2D) -> Button:
	var button := Button.new()
	button.toggle_mode = true
	button.tooltip_text = tip
	button.focus_mode = Control.FOCUS_NONE
	button.icon = icon
	button.expand_icon = true
	button.custom_minimum_size = Vector2(56, 56)
	button.toggled.connect(func(on): start_building(kind) if on else stop_building())
	buttons[kind] = button
	return button


func _icon(e: Array) -> AtlasTexture:
	var tex := AtlasTexture.new()
	tex.atlas = pages[int(e[0])]
	tex.region = Rect2(e[1], e[2], e[3], e[4])
	return tex


func _add_toolbar() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui_layer = layer
	var panel := PanelContainer.new()
	panel.position = Vector2(12, 12)
	layer.add_child(panel)
	var row := HBoxContainer.new()
	panel.add_child(row)
	for t in [["warehouse", ""], ["tent", "T"], ["mainsquare", "M"], ["storagetent", "B"],
			["lumberjack", "L"], ["fisherman", "F"], ["pavilion", "C"], ["claypit", ""],
			["brickyard", ""], ["villageschool", ""]]:
		var b: Dictionary = world.buildings[t[0]]
		var key: String = " (%s)" % t[1] if t[1] != "" else ""
		row.add_child(_tool_button(t[0], "%s%s\n%s" % [b.name, key, _cost_text(b.costs)],
				_icon(b.rotations["45"])))
	row.add_child(_tool_button("trail", "Trail (R)\n%s" % _cost_text(world.trail_costs),
			_icon(world.road["bd"]["45"])))
	var tree_set: Dictionary = world.nature.tree.sets.values()[0]
	row.add_child(_tool_button("tree", "Trees (G), drag for an area\n%s each" % _cost_text(world.buildings.tree.costs),
			_icon(tree_set.idle_full["45"].frames[0])))
	row.add_child(_tool_button("demolish", "Demolish (X)", _icon(world.icons.demolish)))
	for step in [1, -1]:
		var b := Button.new()
		b.text = "⟲" if step == 1 else "⟳"
		b.tooltip_text = "Rotate left (,)" if step == 1 else "Rotate right (.)"
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(40, 56)
		b.add_theme_font_size_override("font_size", 24)
		b.pressed.connect(rotate_view.bind(step))
		row.add_child(b)
	_add_hud(layer)
	_add_info_panel(layer)
	message_box = VBoxContainer.new()
	message_box.position = Vector2(12, 84)
	message_box.add_theme_constant_override("separation", 6)
	layer.add_child(message_box)
	_update_toolbar()


## The warehouse comes first (from the ship); the other buildings need a settlement.
func _update_toolbar() -> void:
	var settled: bool = sim.warehouse() != null
	for k in buttons:
		if k == "warehouse":
			buttons[k].visible = not settled
		elif k != "demolish":
			# buildings of a higher tier appear once the inhabitants reach it
			var tier: int = int(world.buildings[k].tier) if world.buildings.has(k) else 0
			buttons[k].visible = settled and tier <= sim.settler_level


func _cost_text(costs: Dictionary) -> String:
	var parts := []
	for r in costs:
		parts.append("%d %s" % [int(costs[r]), world.resources[r].name.capitalize()])
	return ", ".join(parts)


func _set_zoom(z: float, around: Vector2) -> void:
	var before := get_global_mouse_position()
	camera.zoom = Vector2.ONE * clampf(z, ZOOM_MIN, ZOOM_MAX)
	# keep the map point under the cursor where it was
	camera.position += before - (camera.position + (around - get_viewport_rect().size / 2) / camera.zoom)


func _toggle(kind: String) -> void:
	if buttons.has(kind) and not buttons[kind].visible:
		return
	if build_type == kind:
		stop_building()
	else:
		start_building(kind)


## Dragging the map with the middle button: handled before the GUI, so moving across a
## panel or releasing over one does not stop or stick the drag.
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_MIDDLE:
		dragging = event.pressed
	elif event is InputEventMouseMotion and dragging:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
			dragging = false  # the release happened outside the window
		else:
			camera.position -= event.relative / camera.zoom
			_update_ghost()


## UH NavigationTool: the map scrolls while the mouse is within 10 px of the window's
## edge, faster the closer it is.
func _edge_scroll() -> Vector2:
	if dragging or not DisplayServer.window_is_focused():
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
	if event is InputEventMouseButton:
		if event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP:
					_set_zoom(camera.zoom.x * 1.25, event.position)
				MOUSE_BUTTON_WHEEL_DOWN:
					_set_zoom(camera.zoom.x / 1.25, event.position)
				MOUSE_BUTTON_LEFT:
					if build_type == "demolish":
						_demolish(_tile_under_mouse())
					elif build_type == "tree":
						tree_start = _tile_under_mouse()
						preview.queue_redraw()
					elif build_type == "":
						var ship = _ship_under_mouse()
						if ship != null:
							_select(ship)
						else:
							var o = occupied.get(_tile_under_mouse())
							_select(o if o != null and o.has("lines") and o.kind not in ["tree", "fishdeposit"] else null)

					elif build_type == "trail":
						road_start = _tile_under_mouse()
						_update_ghost()
					elif build_type != "":
						var origin := _origin_under_mouse(build_type)
						_explain_missing(build_type)
						if can_build(build_type, origin):
							if world.buildings[build_type].from_ship:
								sim.pay_from_ship(_building_ship(origin, _size(build_type)),
										world.buildings[build_type].costs)
								_place(build_type, origin)
								stop_building()
								_update_toolbar()
							else:
								sim.pay(world.buildings[build_type].costs)
								_place(build_type, origin)
							_update_ghost()
				MOUSE_BUTTON_RIGHT:
					if build_type == "" and selected != null and selected.has("ticks"):
						if not sim.move_ship(selected, _tile_under_mouse()):  # a ship is selected: sail
							add_message("MOVE_INVALID_LOCATION")
					else:
						stop_building()
						_select(null)
		elif event.button_index == MOUSE_BUTTON_LEFT and road_start != null:
			_update_ghost()
			_finish_road()
		elif event.button_index == MOUSE_BUTTON_LEFT and tree_start != null:
			_plant_trees(tree_start, _tile_under_mouse())
			tree_start = null
			preview.queue_redraw()
	elif event is InputEventMouseMotion:
		_update_ghost()
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				stop_building()
				_select(null)
			KEY_F5:
				save_game(SAVE_PATH)
			KEY_F9:
				if FileAccess.file_exists(SAVE_PATH):
					pending_load = SAVE_PATH
					get_tree().reload_current_scene()
				else:
					_toast("No saved game")
			KEY_T:
				_toggle("tent")
			KEY_M:
				_toggle("mainsquare")
			KEY_F:
				_toggle("fisherman")
			KEY_C:
				_toggle("pavilion")
			KEY_G:
				_toggle("tree")
			KEY_X:
				_toggle("demolish")
			KEY_B:
				_toggle("storagetent")
			KEY_R:
				_toggle("trail")
			KEY_L:
				_toggle("lumberjack")
			KEY_P, KEY_SPACE:
				set_speed(0 if tick_rate > 0 else 16)
			KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
				_change_speed(1)
			KEY_MINUS, KEY_KP_SUBTRACT:
				_change_speed(-1)
			KEY_COMMA:
				rotate_view(1)
			KEY_PERIOD:
				rotate_view(-1)


func _process(delta: float) -> void:
	_run_ticks(delta)
	var dir := Vector2(
		Input.get_axis("ui_left", "ui_right") + float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)),
		Input.get_axis("ui_up", "ui_down") + float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	if dir != Vector2.ZERO:
		dir = dir.normalized()
	dir += _edge_scroll()
	if dir != Vector2.ZERO:
		camera.position += dir.limit_length(1.0) * SCROLL_SPEED * delta / camera.zoom.x
		_update_ghost()


# --- previews from the command line ---------------------------------------------------

func _cmdline() -> Dictionary:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	return args


static func _point(s: String) -> Vector2i:
	var p := s.split(",")
	return Vector2i(int(p[0]), int(p[1]))


## Builds a lumberjack near the warehouse, a trail between them, runs the simulation
## for the given number of seconds and prints what happened.
func _autotest(seconds: int) -> void:
	var wh: Dictionary = sim.buildings.filter(func(b): return b.kind == "warehouse")[0]
	var best = null
	var best_trees := 0
	for dx in range(-12, 13):
		for dy in range(-12, 13):
			var o: Vector2i = wh.origin + Vector2i(dx, dy)
			if absi(dx) < 5 and absi(dy) < 5 or not can_build("lumberjack", o):
				continue
			var n := 0
			for t in trees_at:
				if sim.rect_distance2(o, Vector2i(2, 2), t) <= 9:
					n += 1
			if n > best_trees:
				best_trees = n
				best = o
	sim.pay(world.buildings.lumberjack.costs)
	_place("lumberjack", best)
	var lj: Dictionary = occupied[best]
	var path := []
	for a in _neighbours(lj):
		for b in _neighbours(wh):
			var p := road_path_between(a, b)
			if not p.is_empty() and (path.is_empty() or p.size() < path.size()):
				path = p
	road_path = path
	_finish_road()
	print("lumberjack at ", best, " trees in range ", best_trees, ", trail ", path.size(), " tiles")
	_autotest_settlers(wh)
	if args_clay:
		_autotest_clay(wh)
	print("start: gold ", sim.gold, " boards ", sim.inventory.get("4", 0))
	for i in seconds * sim.TICKS_PER_SECOND:
		sim.step()
		if i % (60 * sim.TICKS_PER_SECOND) == 0:
			var tents: Array = sim.buildings.filter(func(b): return b.kind == "tent")
			var fishers: Array = sim.buildings.filter(func(b): return b.kind == "fisherman")
			if args_clay:
				var pit = sim.buildings.filter(func(b): return b.kind == "claypit")
				var yard = sim.buildings.filter(func(b): return b.kind == "brickyard")
				print("   clay pit ", pit.map(func(b): return b.inv), " brickyard ", yard.map(func(b): return b.inv),
						" bricks in storage ", sim.inventory.get("7", 0))
				if int(sim.inventory.get("7", 0)) >= 4 and sim.buildings.filter(func(b): return b.kind == "villageschool").is_empty():
					var spot = _nearest_spot("villageschool", sim.buildings.filter(func(b): return b.kind == "mainsquare")[0].origin)
					if spot != null:
						sim.pay(world.buildings.villageschool.costs)
						_place("villageschool", spot)
						print("   school at ", spot)
			print("t=", i / sim.TICKS_PER_SECOND, "s gold ", sim.gold, " boards ", sim.inventory.get("4", 0),
					" food ", sim.inventory.get("5", 0), " people ", sim.inhabitants(),
					" happiness ", tents.map(func(b): return "%d L%d f%d" % [sim.happiness(b), b.level, int(b.inv.get("11", 0))]),
					" fisher ", fishers.map(func(b): return b.inv))
	print("end: gold ", sim.gold, " boards ", sim.inventory.get("4", 0), " lumberjack ", lj.inv)
	camera.position = to_screen(Vector2(best))


func _connect(a: Dictionary, b: Dictionary) -> int:
	var path := []
	for x in _neighbours(a):
		for y in _neighbours(b):
			var p := road_path_between(x, y)
			if not p.is_empty() and (path.is_empty() or p.size() < path.size()):
				path = p
	road_path = path
	_finish_road()
	return path.size()


func _nearest_spot(kind: String, near: Vector2i, min_r := 0) -> Variant:
	for r in range(min_r, 25):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var o := near + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == r and can_build(kind, o):
					return o
	return null


func _autotest_settlers(wh: Dictionary) -> void:
	var sq = _nearest_spot("mainsquare", wh.origin, 5)
	sim.pay(world.buildings.mainsquare.costs)
	_place("mainsquare", sq)
	print("main square at ", sq, ", trail ", _connect(occupied[sq], wh))
	var placed := 0
	for c in [Vector2i(-2, 0), Vector2i(6, 0), Vector2i(0, -2), Vector2i(0, 6), Vector2i(2, -2), Vector2i(2, 6)]:
		var o: Vector2i = sq + c
		if placed < 4 and can_build("tent", o):
			sim.pay(world.buildings.tent.costs)
			_place("tent", o)
			placed += 1
	print("tents ", placed)
	var lone = _nearest_spot("tent", sq + Vector2i(12, 12))  # not connected to the square
	if lone != null:
		sim.pay(world.buildings.tent.costs)
		_place("tent", lone)
		print("lone tent at ", lone, " connected ", occupied[lone].connected)
		lone_tent = lone
	var before := trees_at.size()
	var cleared := 0
	for p in _rect_cells(sq + Vector2i(-6, -8), sq + Vector2i(-2, -5)):
		if occupied.has(p) and occupied[p].kind in ["tree", "ambient"]:
			_remove_object(occupied[p])
			cleared += 1
	_plant_trees(sq + Vector2i(-6, -8), sq + Vector2i(-2, -5))
	print("trees: cleared ", cleared, ", planted ", trees_at.size() - before + cleared)
	if args_pavilion:
		for c in [Vector2i(6, 2), Vector2i(-2, 2), Vector2i(2, 6), Vector2i(4, 6), Vector2i(6, 4), Vector2i(-2, 4)]:
			if can_build("pavilion", sq + c):
				sim.pay(world.buildings.pavilion.costs)
				_place("pavilion", sq + c)
				print("pavilion at ", sq + c)
				break
	var best = null
	for dx in range(-24, 25):
		for dy in range(-24, 25):
			var o: Vector2i = wh.origin + Vector2i(dx, dy)
			if can_build("fisherman", o):
				var near_fish: int = sim.buildings.filter(func(b): return b.kind == "fishdeposit" and \
						sim.rect_distance2(o, Vector2i(2, 2), b.origin) <= 256).size()
				if near_fish > 0 and _boat_reaches_fish(o) and (best == null or Vector2(o - wh.origin).length() < Vector2(best - wh.origin).length()):
					best = o
	if best != null:
		sim.pay(world.buildings.fisherman.costs)
		_place("fisherman", best)
		print("fisherman at ", best, ", trail ", _connect(occupied[best], wh))
	else:
		print("no fisherman spot")


func _autotest_clay(wh: Dictionary) -> void:
	sim.settler_level = 1  # as if the pioneers were there
	_update_toolbar()
	sim.inventory["4"] = 30
	var deps: Array = sim.buildings.filter(func(b): return b.kind == "claydeposit")
	print("clay deposits: ", deps.map(func(b): return [b.origin, b.inv]))
	deps.sort_custom(func(a, b): return Vector2(a.origin - wh.origin).length() < Vector2(b.origin - wh.origin).length())
	for dep in deps:
		if can_build("claypit", dep.origin):
			var origin: Vector2i = dep.origin
			sim.pay(world.buildings.claypit.costs)
			_place("claypit", origin)
			var pit: Dictionary = occupied[origin]
			print("clay pit at ", origin, " with ", pit.inv)
			var spot = _nearest_spot("brickyard", origin + Vector2i(4, 0), 0)
			sim.pay(world.buildings.brickyard.costs)
			_place("brickyard", spot)
			print("brickyard at ", spot, ", trail ", _connect(occupied[spot], wh))
			return
	print("no clay deposit in the settlement")


func _boat_reaches_fish(origin: Vector2i) -> bool:
	var probe := {"kind": "fisherman", "origin": origin}
	var unit := {"type": "Fisher"}
	for f in sim.buildings:
		if f.kind == "fishdeposit" and sim.rects_distance2(probe, f) <= 256:
			if not sim.find_path(unit, probe, f).is_empty():
				return true
	return false


func _summary() -> String:
	var tents: Array = sim.buildings.filter(func(b): return b.kind == "tent")
	return "tick %d gold %d storage %s people %d settlers %s units %d ships %s roads %d objects %d" % [
		sim.tick, sim.gold, sim.inventory, sim.inhabitants(),
		tents.map(func(b): return "%d/L%d/%d" % [sim.happiness(b), b.level, b.inhabitants]),
		sim.units.size(), sim.ships.map(func(sh): return sh.inv), roads.size(), objects.size()]


func _report(seconds: int) -> void:
	print("now: ", _summary())
	for i in seconds * sim.TICKS_PER_SECOND:
		sim.step()
	print("after ", seconds, " s: ", _summary())


## The start: sail to the nearest warehouse spot, build it from the ship, unload.
func _ship_test() -> void:
	var ship: Dictionary = sim.ships[0]
	var best = null
	var best_d := INF
	for p in ground:
		var o: Vector2i = p
		var d := Vector2(o - ship.cell).length()
		if d >= best_d:
			continue
		# a warehouse spot: coast rule and ocean; the ship must get within 5 tiles
		var ok := true
		var coast := 0
		var flat := 0
		for c in _footprint("warehouse", o):
			if _coast(c):
				coast += 1
			elif _land(c) and not (occupied.has(c) and not _buildable_upon(occupied[c])):
				flat += 1
			else:
				ok = false
		if ok and coast > 0 and flat > 0 and _ocean_near(o, Vector2i(3, 3)):
			best = o
			best_d = d
	print("warehouse spot ", best, " ship at ", ship.cell)
	var target = null
	for x in range(best.x - 5, best.x + 8):
		for y in range(best.y - 5, best.y + 8):
			var c := Vector2i(x, y)
			if sea_cells.has(c) and sim.rect_distance2(best, Vector2i(3, 3), c) <= 16:
				target = c
	var far: Vector2i = ship.cell + Vector2i(8, -12)
	print("far sail ", far, " sea ", sea_cells.has(far), ": ", sim.move_ship(ship, far))
	for i in 16 * 120:
		sim.step()
		if i % 3 == 0 and ship.seg != null:
			sim.move_ship(ship, far)  # a player clicking the same spot again and again
		if ship.seg == null:
			print("  at ", ship.cell, " after ", i / 16.0, " s (clicking every 3 ticks)")
			break
	var back: Vector2i = ship.cell - Vector2i(8, -12)
	sim.move_ship(ship, back)
	for i in 16 * 120:
		sim.step()
		if ship.seg == null:
			print("  back at ", ship.cell, " after ", i / 16.0, " s (one click)")
			break
	print("sail to ", target, ": ", sim.move_ship(ship, target))
	for i in 16 * 120:
		sim.step()
		if ship.seg == null and ship.cell == target:
			print("arrived after ", i / 16, " s")
			break
	print("can build: ", can_build("warehouse", best))
	sim.pay_from_ship(_building_ship(best, Vector2i(3, 3)), world.buildings.warehouse.costs)
	_place("warehouse", best)
	_update_toolbar()
	print("at warehouse: ", sim.ship_at_warehouse(ship), " area ", sim.area.size())
	for r in ship.inv.keys():
		sim.transfer(ship, r, int(ship.inv[r]))
	print("ship ", ship.inv, " storage ", sim.inventory, " gold ", sim.gold)
	sim.transfer(ship, "4", -10)  # load 10 boards again
	print("after loading 10 boards: ship ", ship.inv, " storage ", sim.inventory)
	_select(ship)
	camera.position = to_screen(Vector2(best))
	if lone_tent != null:
		camera.position = to_screen(Vector2(lone_tent) + Vector2(-4, -2))


func _neighbours(b: Dictionary) -> Array:
	var out := []
	for c in sim.cells_of(b):
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not occupied.has(n) or _buildable_upon(occupied[n]):
				if _road_ok(n) and not out.has(n):
					out.append(n)
	return out


## -- --rot=135 --seed=1|none --zoom=2 --at=x,y --tents=x,y;x,y --roads=x,y-x,y;...
##    --ghost=x,y --shot=/path.png
func _run_cmdline(args: Dictionary) -> void:
	if args.has("zoom"):
		camera.zoom = Vector2.ONE * float(args.zoom)
	if args.has("at"):
		camera.position = to_screen(Vector2(_point(args.at)))
	if args.has("tents"):
		for t in args.tents.split(";"):
			if can_build("storagetent", _point(t)):
				_place("storagetent", _point(t))
	if args.has("roads"):
		for r in args.roads.split(";"):
			var ends: PackedStringArray = r.split("-")
			road_path = road_path_between(_point(ends[0]), _point(ends[-1]))
			_finish_road()
	args_pavilion = args.has("pavilion")
	args_clay = args.has("clay")
	if args.has("autotest"):
		_autotest(int(args.autotest))
	if args.has("shiptest"):
		_ship_test()
	if args.has("saveto"):
		save_game(args.saveto)
	if args.has("report"):
		_report(int(args.report))
	if args.has("select"):  # e.g. --select=warehouse, the first building of that kind
		_select(objects.filter(func(o): return o.kind == args.select)[0])
	if args.has("ghost"):
		var o := _point(args.ghost)
		start_building("storagetent")
		ghost.position = to_screen(_middle("storagetent", o))
		ghost.modulate = OK_TINT if can_build("storagetent", o) else BAD_TINT
		set_process_unhandled_input(false)
	if args.has("shot"):
		for i in 10:
			await get_tree().process_frame
		_update_status_icons()
		if args.has("at"):
			camera.position = to_screen(Vector2(_point(args.at)))
			_update_status_icons()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(args.shot)
		get_tree().quit()


# --- simulation in the view -------------------------------------------------------------

func _run_ticks(delta: float) -> void:
	tick_acc += delta * tick_rate
	var steps := 0
	while tick_acc >= 1.0 and steps < 200:
		sim.step()
		tick_acc -= 1.0
		steps += 1
	if steps == 200:
		tick_acc = 0.0
	_update_units()
	_update_ships()
	_anim_timer += delta
	if _anim_timer > 0.5:
		_anim_timer = 0.0
		for t in growing.values():
			_set_sprite_image(t.sprite, _image(t))
	for o in animated.values():
		_set_sprite_image(o.sprite, _image(o))
	_expire_messages()
	_status_timer += delta
	if _status_timer > 0.1:
		_status_timer = 0.0
		_update_status_icons()
	_info_timer += delta
	if _info_timer > 0.25 and selected != null:
		_info_timer = 0.0
		_show_info()


func set_speed(rate: int) -> void:
	tick_rate = rate
	_update_hud()


func _change_speed(step: int) -> void:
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
func _update_units() -> void:
	var now := Time.get_ticks_msec()
	for pair in unit_sprites.values():
		var u: Dictionary = pair[0]
		var sprite: Sprite2D = pair[1]
		sprite.visible = u.visible
		if not u.visible:
			continue
		var p := Vector2(u.cell)
		if u.seg != null:
			var t := clampf((sim.tick + tick_acc - float(u.seg[2])) / float(u.seg[3]), 0.0, 1.0)
			p = Vector2(u.seg[0]).lerp(Vector2(u.seg[1]), t)
		sprite.position = to_screen(p)
		var angle := posmod(roundi((int(u.facing) + view_rot) / 45.0) * 45, 360)
		var actions: Dictionary = world.units[u.type].sets[u.set]
		var action: String = u.action
		if not actions.has(action):
			action = "move" if action == "move_full" and actions.has("move") else "idle"
		var moving: bool = u.seg != null and tick_rate > 0
		var anim: Dictionary = actions[action][str(angle)]
		_set_sprite_image(sprite, frame_at(anim, now if moving else 0))


func _add_hud(layer: CanvasLayer) -> void:
	var panel := PanelContainer.new()
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.offset_left = -630
	panel.offset_right = -12
	panel.offset_top = 12
	layer.add_child(panel)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	panel.add_child(row)
	for r in ["1", "4", "5", "6", "7"]:
		var icon := TextureRect.new()
		icon.texture = _icon(world.resources[r].icon)
		icon.tooltip_text = world.resources[r].name.capitalize()
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(icon)
		var label := Label.new()
		label.custom_minimum_size = Vector2(52 if r == "1" else 26, 0)
		row.add_child(label)
		hud_labels[r] = label
	var people := TextureRect.new()
	people.texture = _icon(world.icons.inhabitants)
	people.tooltip_text = "Inhabitants"
	people.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	people.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	people.custom_minimum_size = Vector2(32, 32)
	row.add_child(people)
	var count := Label.new()
	count.custom_minimum_size = Vector2(26, 0)
	row.add_child(count)
	hud_labels["people"] = count
	speed_label = Label.new()
	speed_label.tooltip_text = "Speed: + and -, pause: P"
	speed_label.mouse_filter = Control.MOUSE_FILTER_PASS
	row.add_child(speed_label)
	_update_hud()


func _update_hud() -> void:
	if hud_labels.is_empty():
		return
	for r in hud_labels:
		if r == "people":
			hud_labels[r].text = str(sim.inhabitants())
		else:
			hud_labels[r].text = str(sim.gold if r == "1" else int(sim.inventory.get(r, 0)))
	speed_label.text = "Paused" if tick_rate == 0 else "x%s" % str(snappedf(tick_rate / 16.0, 0.01))
	if build_type != "":
		_update_ghost()


## Outline of a set of cells (the settlement, a building's range).
func _outline(ci: CanvasItem, cells: Dictionary, color: Color, width: float) -> void:
	var corners := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
	var sides := [[Vector2i(0, -1), 0, 1], [Vector2i(1, 0), 1, 2], [Vector2i(0, 1), 2, 3], [Vector2i(-1, 0), 3, 0]]
	for p in cells:
		for s in sides:
			if not cells.has(p + s[0]):
				var a: Vector2 = Vector2(p) + corners[s[1]]
				var b: Vector2 = Vector2(p) + corners[s[2]]
				ci.draw_line(to_screen(a), to_screen(b), color, width)


func _draw_area() -> void:
	if build_type == "":
		return
	_outline(area_layer, sim.area, Color(1, 1, 1, 0.55), 2.0)
	if ghost and build_type in ["lumberjack", "fisherman", "tent"]:
		var origin: Vector2i = ghost.get_meta("origin", Vector2i.ZERO)
		var r: int = int(world.buildings[build_type].radius)
		var size := _size(build_type)
		var cells := {}
		for x in range(origin.x - r, origin.x + size.x + r):
			for y in range(origin.y - r, origin.y + size.y + r):
				if sim.rect_distance2(origin, size, Vector2i(x, y)) <= r * r:
					cells[Vector2i(x, y)] = true
		_outline(area_layer, cells, Color(1.0, 0.9, 0.4, 0.8), 2.0)


# --- demolish and the building panel -------------------------------------------------------

func _demolishable(o) -> bool:
	return o != null and o.kind not in ["warehouse", "fishdeposit"]


func _update_hover() -> void:
	var o = null
	if build_type == "demolish":
		o = occupied.get(_tile_under_mouse())
		if not _demolishable(o):
			o = null
	if hover != null and (o == null or not is_same(hover, o)):
		hover.sprite.modulate = Color.WHITE
	hover = o
	if hover != null:
		hover.sprite.modulate = BAD_TINT
	preview.queue_redraw()


## UH tear tool: buildings, nature and trails go; the warehouse stays. No refund.
func _demolish(p: Vector2i) -> void:
	var o = occupied.get(p)
	if _demolishable(o):
		_remove_object(o)
		var mine_for = world.buildings.get(o.kind, {}).get("mine_for")
		if mine_for != null:  # Mine.remove: the deposit comes back with what is left
			var dep := _add_object(mine_for, "", o.origin, o.rot)
			sim.add_building(dep)
			for r in world.buildings[mine_for].deposit:
				dep.inv[r] = int(o.inv.get(r, 0))
		if world.buildings.has(o.kind) and world.buildings[o.kind].path:
			for c in _footprint(o.kind, o.origin):
				for e in ROAD_OFFSETS:
					_recalc_road(c + e[1])
		area_layer.queue_redraw()
		fields.queue_redraw()
	elif roads.has(p):
		roads.erase(p)
		for e in ROAD_OFFSETS:
			_recalc_road(p + e[1])
		fields.queue_redraw()
	_update_hover()


func _add_info_panel(layer: CanvasLayer) -> void:
	info_panel = PanelContainer.new()
	info_panel.anchor_top = 1.0
	info_panel.anchor_bottom = 1.0
	info_panel.offset_left = 12
	info_panel.offset_top = -200
	info_panel.offset_right = 332
	info_panel.offset_bottom = -12
	info_panel.visible = false
	layer.add_child(info_panel)
	var box := VBoxContainer.new()
	info_panel.add_child(box)
	info_label = RichTextLabel.new()
	info_label.bbcode_enabled = true
	info_label.fit_content = true
	info_label.scroll_active = false
	info_label.custom_minimum_size = Vector2(300, 0)
	box.add_child(info_label)
	# UH settlement tax settings, one row per tier
	cargo_box = VBoxContainer.new()
	box.add_child(cargo_box)
	tax_box = VBoxContainer.new()
	box.add_child(tax_box)
	for level in sim.tax_settings.size():
		var row := HBoxContainer.new()
		tax_box.add_child(row)
		var name := Label.new()
		name.text = "Tax, %s" % ["sailors", "pioneers"][level]
		name.custom_minimum_size = Vector2(150, 0)
		row.add_child(name)
		for step in [-1, 1]:
			var b := Button.new()
			b.text = "−" if step < 0 else "+"
			b.focus_mode = Control.FOCUS_NONE
			b.custom_minimum_size = Vector2(32, 0)
			b.pressed.connect(func():
				sim.set_tax(level, sim.tax_settings[level] + step * sim.TAX_STEP)
				_show_info())
			if step < 0:
				row.add_child(b)
				var value := Label.new()
				value.custom_minimum_size = Vector2(44, 0)
				value.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
				row.add_child(value)
				tax_labels.append(value)
			else:
				row.add_child(b)


func _select(o) -> void:
	selected = o
	ring_layer.queue_redraw()
	info_panel.visible = o != null
	if o != null:
		_show_info()


func _res_line(r: String, have: int, limit: int) -> String:
	return "%s: %d / %d" % [world.resources[r].name.capitalize(), have, limit]


func _show_info() -> void:
	var o: Dictionary = selected
	if o.has("ticks"):
		_show_ship(o)
		return
	cargo_box.visible = false
	cargo_box.set_meta("key", "")
	var d: Dictionary = world.buildings[o.kind]
	tax_box.visible = sim.is_storage(o) and o.kind != "storagetent"
	for i in tax_labels.size():
		tax_labels[i].text = "%.1f" % sim.tax_settings[i]
	var lines := ["[b]%s[/b]" % d.names[o.level if d.settler else int(o.get("look", 0))]]
	if d.settler:
		lines.append("Inhabitants: %d / %d" % [o.inhabitants, sim.inhabitants_max(o)])
		lines.append("Happiness: %d" % sim.happiness(o))
		lines.append("Taxes: %d gold" % o.last_tax)
		var wants := []
		for p in o.lines:
			for r in p.line.consumes:
				if int(o.inv.get(r, 0)) == 0 and p.state != "producing":
					wants.append(world.resources[r].name)
		if o.has("extra"):
			for r in o.extra:
				lines.append("For %s: %d / %d %s" % [d.names[o.level + 1], int(o.inv.get(r, 0)),
						int(o.extra[r]), world.resources[r].name])
		if not wants.is_empty():
			lines.append("Needs: " + ", ".join(wants))
	elif sim.is_storage(o):
		for r in ["4", "5", "6"]:
			lines.append(_res_line(r, int(sim.inventory.get(r, 0)), sim.storage_limit))
	else:
		for r in d.storage:
			if int(d.storage[r]) >= 100000:  # a deposit's goods: no real limit
				lines.append("%s: %d" % [world.resources[r].name.capitalize(), int(o.inv.get(r, 0))])
			else:
				lines.append(_res_line(r, int(o.inv.get(r, 0)), int(d.storage[r])))
	if int(d.running_cost) > 0:
		lines.append("Running costs: %d gold" % int(d.running_cost))
	info_label.text = "\n".join(lines)
	_fit_info_panel.call_deferred()


func _fit_info_panel() -> void:
	await get_tree().process_frame  # freed rows are gone, new ones measured
	info_panel.offset_top = info_panel.offset_bottom - info_panel.get_combined_minimum_size().y


# --- the ship ----------------------------------------------------------------------------------

func _on_ship_added(ship: Dictionary) -> void:
	var sprite := Sprite2D.new()
	objects_layer.add_child(sprite)
	var mask := Sprite2D.new()
	var c: Array = world.player_color
	mask.modulate = Color(c[0], c[1], c[2])
	sprite.add_child(mask)
	ship_sprites[ship.id] = [ship, sprite, mask]


func _update_ships() -> void:
	for entry in ship_sprites.values():
		var ship: Dictionary = entry[0]
		var sprite: Sprite2D = entry[1]
		var p := Vector2(ship.cell)
		if ship.seg != null:
			var t := clampf((sim.tick + tick_acc - float(ship.seg[2])) / float(ship.seg[3]), 0.0, 1.0)
			p = Vector2(ship.seg[0]).lerp(Vector2(ship.seg[1]), t)
		sprite.position = to_screen(p)
		var angle := str(posmod(roundi((int(ship.facing) + view_rot) / 45.0) * 45, 360))
		var action: String = "move" if ship.seg != null else "idle"
		_set_sprite_image(sprite, frame_at(world.ship.actions[action][angle], Time.get_ticks_msec()))
		var mask: Sprite2D = entry[2]
		_set_sprite_image(mask, world.ship.masks[action][angle])
		mask.scale /= sprite.scale
		mask.modulate.a = 1.0
	if selected != null and selected.has("ticks"):
		ring_layer.queue_redraw()  # the selection ring follows the ship


func _ship_under_mouse():
	var m := get_global_mouse_position()
	for entry in ship_sprites.values():
		if entry[1].position.distance_to(m + Vector2(0, 20)) < 48:
			return entry[0]
	return null


func _show_ship(ship: Dictionary) -> void:
	tax_box.visible = false
	cargo_box.visible = true
	var lines := ["[b]Huker[/b]"]
	var docked: bool = sim.ship_at_warehouse(ship)
	if sim.warehouse() == null:
		lines.append("Sail to the coast and build a warehouse (first button) within %d tiles of the ship." % int(world.ship_build_distance))
	elif not docked:
		lines.append("Sail next to the warehouse to load and unload goods.")
	lines.append("Right click on the sea: sail there.")
	info_label.text = "\n".join(lines)
	# goods on the ship, and when docked also those in the warehouse that could be loaded
	var goods: Array = ship.inv.keys()
	if docked:
		for r in sim.inventory:
			if world.resources[r].tradeable and int(sim.inventory[r]) > 0 and not r in goods:
				goods.append(r)
	goods.sort_custom(func(a, b): return int(a) < int(b))
	var key := "%s %s" % [docked, goods]
	if cargo_box.get_meta("key", "") != key:  # rebuild only when the rows change (keeps clicks)
		cargo_box.set_meta("key", key)
		for child in cargo_box.get_children():
			child.queue_free()
		cargo_labels.clear()
		if docked:
			var head := Label.new()
			head.text = "Ship / warehouse"
			cargo_box.add_child(head)
		for r in goods:
			var row := HBoxContainer.new()
			cargo_box.add_child(row)
			var label := Label.new()
			label.custom_minimum_size = Vector2(170, 0)
			row.add_child(label)
			cargo_labels[r] = label
			if docked:
				for step in [-TRANSFER_STEP, TRANSFER_STEP]:
					var b := Button.new()
					b.text = "Load %d" % TRANSFER_STEP if step < 0 else "Unload %d" % TRANSFER_STEP
					b.focus_mode = Control.FOCUS_NONE
					b.pressed.connect(func():
						sim.transfer(ship, r, step)
						_show_info())
					row.add_child(b)
	for r in cargo_labels:
		var name: String = world.resources[r].name.capitalize()
		if docked:
			cargo_labels[r].text = "%s: %d / %d" % [name, int(ship.inv.get(r, 0)), int(sim.inventory.get(r, 0))]
		else:
			cargo_labels[r].text = "%s: %d" % [name, int(ship.inv.get(r, 0))]
	_fit_info_panel.call_deferred()


# --- saving and loading -------------------------------------------------------------------

func save_game(path: String) -> void:
	var objs := []
	for o in objects:
		var entry := {"id": o.id, "kind": o.kind, "set": o.set, "origin": [o.origin.x, o.origin.y],
			"rot": o.rot, "look": o.get("look", 0)}
		if o.has("lines"):
			entry.sim = sim.save_building(o)
		objs.append(entry)
	var data := {
		"version": SAVE_VERSION, "map": world.map, "sim": sim.save_state(), "objects": objs,
		"roads": roads.keys().map(func(p): return [p.x, p.y]),
		"view": {"rot": view_rot, "camera": [to_tile(camera.position).x, to_tile(camera.position).y],
			"zoom": camera.zoom.x, "speed": tick_rate, "next_id": next_id,
			"rng": str(view_rng.state)},
	}
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	add_message("QUICKSAVE")


func _load_game(path: String) -> void:
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	quick = false
	view_rot = int(d.view.rot)
	sim.load_state(d.sim)
	var by_id := {}
	for e in d.objects:
		var o := _add_object(e.kind, e.set, Vector2i(int(e.origin[0]), int(e.origin[1])), int(e.rot), int(e.id))
		o.look = int(e.get("look", 0))
		by_id[o.id] = o
		if e.has("sim"):
			sim.restore_building(o, e.sim)
	for r in d.roads:
		roads[Vector2i(int(r[0]), int(r[1]))] = "single"
	for p in roads.keys():
		_recalc_road(p)
	sim.finish_load(d.sim, by_id)
	for o in objects:
		if o.has("lines"):
			_on_building_changed(o)
	next_id = int(d.view.next_id)
	view_rng.state = int(d.view.rng)
	tick_rate = int(d.view.speed)
	camera.zoom = Vector2.ONE * float(d.view.zoom)
	camera.position = to_screen(Vector2(float(d.view.camera[0]), float(d.view.camera[1])))
	_add_toolbar()
	_refresh_view()
	fields.queue_redraw()
	_toast("Game loaded")


func _toast(text: String) -> void:
	if toast == null:
		toast = Label.new()
		toast.anchor_left = 0.5
		toast.anchor_right = 0.5
		toast.offset_left = -150
		toast.offset_right = 150
		toast.offset_top = 100
		toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		toast.add_theme_font_size_override("font_size", 22)
		toast.add_theme_color_override("font_outline_color", Color.BLACK)
		toast.add_theme_constant_override("outline_size", 6)
		ui_layer.add_child(toast)
	toast.text = text
	toast.modulate.a = 1.0
	var tween := create_tween()
	tween.tween_interval(1.5)
	tween.tween_property(toast, "modulate:a", 0.0, 0.8)


# --- planting trees (UH BuildableRect: drag an area) -----------------------------------------

static func _rect_cells(a: Vector2i, b: Vector2i) -> Array:
	var out := []
	for x in range(mini(a.x, b.x), maxi(a.x, b.x) + 1):
		for y in range(mini(a.y, b.y), maxi(a.y, b.y) + 1):
			out.append(Vector2i(x, y))
	return out


func _tree_ok(p: Vector2i) -> bool:
	return _land(p) and sim.area.has(p) and not occupied.has(p) and not roads.has(p)


func _draw_tile(ci: CanvasItem, p: Vector2i, color: Color) -> void:
	var c := Vector2(p)
	ci.draw_colored_polygon(PackedVector2Array([to_screen(c + Vector2(-0.5, -0.5)),
			to_screen(c + Vector2(0.5, -0.5)), to_screen(c + Vector2(0.5, 0.5)),
			to_screen(c + Vector2(-0.5, 0.5))]), color)


## Young trees: they grow (the "work" animation) before a lumberjack can cut them.
func _plant_trees(a: Vector2i, b: Vector2i) -> void:
	var costs: Dictionary = world.buildings.tree.costs
	for p in _rect_cells(a, b):
		if not _tree_ok(p) or not sim.can_afford(costs):
			continue
		sim.pay(costs)
		var o := _add_object("tree", sim.weighted(view_rng, world.nature.tree.weights), p,
				45 + view_rng.randi_range(0, 3) * 90)
		sim.add_building(o)
		_update_sprite(o)


# --- status icons (UH StatusIconManager) ---------------------------------------------------

## Above the building (origin + size / 4, as UH), 30 px higher, the same size at every zoom.
func _update_status_icons() -> void:
	var now := Time.get_ticks_msec()
	var seen := {}
	for b in sim.buildings:
		if not b.has("sprite"):
			continue
		var status: String = sim.status_of(b)
		if status == "":
			continue
		seen[b.id] = true
		var sprite: Sprite2D = status_sprites.get(b.id)
		if sprite == null:
			sprite = Sprite2D.new()
			status_layer.add_child(sprite)
			status_sprites[b.id] = sprite
		var e: Array = frame_at(world.status[status], now)
		sprite.texture = _tex(e)
		var size := Vector2(_size(b.kind))
		sprite.position = to_screen(Vector2(b.origin) + size / 4.0) + Vector2(0, -30) / camera.zoom
		sprite.scale = Vector2.ONE * float(e[5]) / camera.zoom
	for id in status_sprites.keys():
		if not seen.has(id):
			status_sprites[id].queue_free()
			status_sprites.erase(id)


# --- messages (UH MessageWidget) ---------------------------------------------------------------

const DUPLICATE_MS := 10000   # MessageWidget._DUPLICATE_TIME_THRESHOLD
const DUPLICATE_DISTANCE := 8 # _DUPLICATE_SPACE_THRESHOLD
const MAX_MESSAGES := 5

## A message with its icon; clicking it shows the place it is about. Messages about a
## place are not repeated within 10 s and 8 tiles (check_duplicate).
func add_message(id: String, point = null, values := {}) -> void:
	if not world.messages.has(id) or message_box == null:
		return
	var now := Time.get_ticks_msec()
	if point != null and last_message.has(id):
		var last: Array = last_message[id]
		if now - int(last[0]) < DUPLICATE_MS and Vector2(last[1]).distance_to(Vector2(point)) < DUPLICATE_DISTANCE:
			return
	if point != null:
		last_message[id] = [now, point]
	var m: Dictionary = world.messages[id]
	var text: String = m.text
	for k in values:
		text = text.replace("{%s}" % k, str(values[k]))
	var row := HBoxContainer.new()
	var icon := TextureButton.new()
	icon.texture_normal = _tex(m.icon)
	icon.focus_mode = Control.FOCUS_NONE
	if point != null:
		icon.tooltip_text = "Show"
		icon.pressed.connect(func(): camera.position = to_screen(Vector2(point)))
	row.add_child(icon)
	var label := Label.new()
	label.text = text
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 5)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD
	label.custom_minimum_size = Vector2(360, 0)
	row.add_child(label)
	message_box.add_child(row)
	messages_shown.append([row, now + int(float(m.visible) * 1000)])
	while messages_shown.size() > MAX_MESSAGES:
		messages_shown.pop_front()[0].queue_free()


func _expire_messages() -> void:
	var now := Time.get_ticks_msec()
	while not messages_shown.is_empty() and int(messages_shown[0][1]) < now:
		messages_shown.pop_front()[0].queue_free()


## UH NEED_MORE_RES: which good is missing for this building.
func _explain_missing(kind: String) -> void:
	var d: Dictionary = world.buildings[kind]
	var ship = null
	if d.from_ship:
		ship = sim.ships[0] if not sim.ships.is_empty() else null
	for r in d.costs:
		var have: int
		if r == "1":
			have = sim.gold
		elif ship != null:
			have = int(ship.inv.get(r, 0))
		else:
			have = int(sim.inventory.get(r, 0))
		if have < int(d.costs[r]):
			add_message("NEED_MORE_RES", null, {"resource": world.resources[r].name})
			return


# --- clay deposits (UH worldutils.add_resource_deposits, clay only) --------------------------

## Islands: groups of island tiles touching each other.
func _islands() -> Array:
	var seen := {}
	var out := []
	for start in ground:
		if seen.has(start):
			continue
		var island := []
		var todo := [start]
		seen[start] = true
		while not todo.is_empty():
			var c: Vector2i = todo.pop_back()
			island.append(c)
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if ground.has(n) and not seen.has(n):
					seen[n] = true
					todo.append(n)
		out.append(island)
	return out


func _deposit_fits(kind: String, origin: Vector2i) -> bool:
	for c in _footprint(kind, origin):
		if not _land(c) or occupied.has(c):
			return false
	return true


func _place_clay_deposits(seed: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed + 7
	var kind := "claydeposit"
	var size := _size(kind)
	var all := []
	var islands := _islands()
	var moves := [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(0, 1), Vector2i(1, 0)]
	for island in islands:
		var on_island := {}
		for c in island:
			on_island[c] = true
		# manhattan distance to the sea, tiles further inland are worth more
		var distance := {}
		var queue := []
		for c in island:
			for m in moves:
				if sea_cells.has(c + m):
					distance[c] = 1
					queue.append(c)
					break
		var i := 0
		while i < queue.size():
			var c: Vector2i = queue[i]
			i += 1
			for m in moves:
				var n: Vector2i = c + m
				if on_island.has(n) and not distance.has(n):
					distance[n] = int(distance[c]) + 1
					queue.append(n)
		var usable := {}
		for c in distance:
			if _land(c):
				usable[c] = pow(int(distance[c]) + 5, 2)
		# a location is worth the least of the tiles it covers
		var locations := []
		var cells: Array = usable.keys()
		cells.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
		for c in cells:
			var value := INF
			for dx in size.x:
				for dy in size.y:
					var t: Vector2i = c + Vector2i(dx, dy)
					value = minf(value, usable[t]) if usable.has(t) else -1.0
					if value < 0:
						break
				if value < 0:
					break
			if value > 0:
				locations.append([1.0 / value, c])
		all.append_array(locations)
		var base := 0.3 + pow(locations.size(), 0.7) / 60.0
		var n := int(maxf(0, minf(3, base + absf(rng.randfn(0, 0.7)))))
		_place_deposits(rng, locations, n, kind)
	var extra_base := pow(all.size(), 0.8) / 400.0
	var extra := roundi(maxf(1, minf(minf(7, islands.size() + 2), extra_base + absf(rng.randfn(0, 1)))))
	_place_deposits(rng, all, extra, kind)


## Weighted by value, up to 7 tries per deposit (place_objects).
func _place_deposits(rng: RandomNumberGenerator, locations: Array, count: int, kind: String) -> void:
	if locations.is_empty():
		return
	var total := 0.0
	for l in locations:
		total += float(l[0])
	for k in count:
		for attempt in 7:
			var x := rng.randf() * total
			var pick: Vector2i = locations[-1][1]
			for l in locations:
				x -= float(l[0])
				if x <= 0:
					pick = l[1]
					break
			if _deposit_fits(kind, pick):
				var o := _add_object(kind, "", pick, 45 + rng.randi_range(0, 3) * 90)
				sim.add_building(o)
				for r in world.buildings[kind].deposit:
					var amounts: Array = world.buildings[kind].deposit[r]
					o.inv[r] = rng.randi_range(int(amounts[0]), int(amounts[1]))
				break
