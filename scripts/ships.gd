extends RefCounted
## The player's ships in the view: sprites, selection ring, building from the ship, the start.

const Main := preload("res://scripts/main.gd")

var main: Main  # the view this belongs to

var ship_sprites := {}  # ship id -> [ship, sprite, colour mask sprite]


func _init(view: Main) -> void:
	main = view


## The ship a warehouse at origin would be built from (within 5 tiles), or null.
func building_ship(origin: Vector2i, size: Vector2i):
	for ship in main.sim.ships:
		if main.sim.ship_distance(ship, origin, size) <= float(main.world.ship_build_distance):
			return ship
	return null


## UH BuildableSingleOnOcean: open sea within a circle of radius 3 around a tile.
func ocean_near(origin: Vector2i, size: Vector2i) -> bool:
	for x in range(origin.x - 3, origin.x + size.x + 3):
		for y in range(origin.y - 3, origin.y + size.y + 3):
			if main.sea_cells.has(Vector2i(x, y)) and main.sim.rect_distance2(origin, size, Vector2i(x, y)) <= 9:
				return true
	return false


## UH worldutils.get_random_possible_ship_position: open water, no island within 2 tiles.
func ship_start(seed: int) -> Vector2i:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var b: Array = main.world.bounds
	while true:
		var p := Vector2i(r.randi_range(int(b[0]) + 2, int(b[2]) - 3), r.randi_range(int(b[1]) + 2, int(b[3]) - 3))
		var ok := main.sea_cells.has(p)
		for sx in [-1, 0, 1]:
			for sy in [-1, 0, 1]:
				if main.ground.has(p + Vector2i(sx * 2, sy * 2)) and not main.sea_cells.has(p + Vector2i(sx * 2, sy * 2)):
					ok = false
		if ok:
			return p
	return Vector2i.ZERO


## A ring on the water under the selected ship.
func draw_ring() -> void:
	if main.selected != null and main.selected.has("ticks") and ship_sprites.has(main.selected.id):
		var c: Vector2 = ship_sprites[main.selected.id][1].position
		var ring := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			ring.append(c + Vector2(cos(a) * 44, sin(a) * 22))
		main.ring_layer.draw_polyline(ring, Color(1, 1, 1, 0.8), 2.0)


func on_ship_added(ship: Dictionary) -> void:
	var sprite := Sprite2D.new()
	main.objects_layer.add_child(sprite)
	var mask := Sprite2D.new()
	var c: Array = main.world.player_color
	mask.modulate = Color(c[0], c[1], c[2])
	sprite.add_child(mask)
	ship_sprites[ship.id] = [ship, sprite, mask]


## The free trader's ships: no owner colour (Trader has no ColorOverlay).
func on_trader_added(ship: Dictionary) -> void:
	var sprite := Sprite2D.new()
	main.objects_layer.add_child(sprite)
	ship_sprites[ship.id] = [ship, sprite, null]


func update_ships() -> void:
	for entry in ship_sprites.values():
		var ship: Dictionary = entry[0]
		var sprite: Sprite2D = entry[1]
		var p := Vector2(ship.cell)
		if ship.seg != null:
			var t := clampf((main.sim.tick + main.tick_acc - float(ship.seg[2])) / float(ship.seg[3]), 0.0, 1.0)
			p = Vector2(ship.seg[0]).lerp(Vector2(ship.seg[1]), t)
		sprite.position = main.to_screen(p)
		var angle := str(posmod(roundi((int(ship.facing) + main.view_rot) / 45.0) * 45, 360))
		var action: String = "move" if ship.seg != null else "idle"
		var unit: Dictionary = main.sim.ship_data(ship)
		main._set_sprite_image(sprite, main.frame_at(unit.actions[action][angle], Time.get_ticks_msec()))
		var mask = entry[2]
		if mask == null:
			continue
		if not unit.masks.has(action):  # the frigate has no owner colour
			mask.visible = false
			continue
		main._set_sprite_image(mask, unit.masks[action][angle])
		mask.scale /= sprite.scale
		mask.modulate.a = 1.0
	if main.selected != null and main.selected.has("ticks"):
		main.ring_layer.queue_redraw()  # the selection ring follows the ship


func ship_under_mouse():
	var m := main.get_global_mouse_position()
	for entry in ship_sprites.values():
		if entry[0].get("trader", false):
			continue  # the free trader's ships are not the player's to command
		if entry[1].position.distance_to(m + Vector2(0, 20)) < 48:
			return entry[0]
	return null
