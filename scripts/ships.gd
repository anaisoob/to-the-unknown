extends RefCounted
## The player's ships in the view: sprites, selection ring, building from the ship, the start.

const Main := preload("res://scripts/main.gd")
const Dialogs := preload("res://scripts/dialogs.gd")

var main: Main  # the view this belongs to

var ship_sprites := {}  # ship id -> [ship, sprite, colour mask sprite]
var buoy: Sprite2D  # Ship._update_buoy: the move target of the selected ship


func _init(view: Main) -> void:
	main = view
	buoy = Sprite2D.new()
	buoy.z_index = 1  # FIFE's GenericRenderer draws it over the objects
	buoy.visible = false
	main.add_child(buoy)


## The ship a warehouse at origin would be built from (within 5 tiles), or null.
## That player's ship near enough to build there (BuildableSingleFromShip), or null.
func building_ship(origin: Vector2i, size: Vector2i, owner: String = main.sim.me):
	for ship in main.sim.ships:
		if ship.get("owner", "player") == owner \
				and main.sim.ship_distance(ship, origin, size) <= float(main.world.ship_build_distance):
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
## clear > 0 (the tutorials): then the nearest sea cell more than clear from every island, so
## the first steps (sail to the coast, found) are still to do, off the same coast.
func ship_start(seed: int, clear := 0.0) -> Vector2i:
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
			return _off_coast(p, clear) if clear > 0.0 else p
	return Vector2i.ZERO


## The unexplored map: islands a human player already has, by a settlement on it or a ship near
## it (read from the game each time: a saved game or a network resync keeps no list of them).
func _taken_start_islands() -> Array:
	var taken := []
	for st in main.sim.settlements:
		if main.sim.is_human(str(st.owner)):
			taken.append(int(st.island))
	for ship in main.sim.ships:
		if main.sim.is_human(str(ship.get("owner", ""))):
			taken.append_array(main.sim.islands_near(ship.cell, 12.0))
	return taken


## The unexplored map: a start a few cells off a good island (much flat land, clay and iron, as
## the AI judges an island), not one another human player starts at; the ship_start spot when
## no island fits.
func ship_start_near_island(seed: int) -> Vector2i:
	var r := RandomNumberGenerator.new()
	r.seed = seed
	var rated := []  # [value, island]
	var deposits := {}  # island -> {"claydeposit": true, "mountain": true}
	for o in main.objects:
		if o.kind in ["claydeposit", "mountain"] and not o.get("removed", false):
			var i := int(main.sim.island_of.get(o.origin, -1))
			if not deposits.has(i):
				deposits[i] = {}
			deposits[i][o.kind] = true
	var taken := _taken_start_islands()
	for i in main.islands.size():
		if i in taken:
			continue
		var flat := 0
		for c in main.islands[i]:
			if main._land(c):
				flat += 1
		var has: Dictionary = deposits.get(i, {})
		rated.append([flat + (150 if has.has("claydeposit") else 0) + (200 if has.has("mountain") else 0), i])
	rated.sort_custom(func(a, b): return a[0] > b[0])
	if rated.is_empty() or int(rated[0][0]) <= 0:
		return ship_start(seed)
	var good: Array = rated.filter(func(e): return int(e[0]) >= int(rated[0][0]) * 0.7)
	var island: int = good[r.randi_range(0, good.size() - 1)][1]
	var b: Array = main.world.bounds
	var box := Rect2i(main.islands[island][0], Vector2i.ONE)
	for c in main.islands[island]:
		box = box.expand(c)
	box = box.grow(9)
	for attempt in 3000:
		var p := Vector2i(r.randi_range(box.position.x, box.end.x), r.randi_range(box.position.y, box.end.y))
		if p.x < int(b[0]) + 2 or p.y < int(b[1]) + 2 or p.x > int(b[2]) - 3 or p.y > int(b[3]) - 3:
			continue
		if not main.sea_cells.has(p) or not island in main.sim.islands_near(p, 6.0) \
				or not main.sim.islands_near(p, 3.0).is_empty():
			continue
		return p
	return ship_start(seed)


func _off_coast(p: Vector2i, clear: float) -> Vector2i:
	var b: Array = main.world.bounds
	for d in range(0, 40):
		var best = null
		for dx in range(-d, d + 1):
			for dy in range(-d, d + 1):
				if maxi(absi(dx), absi(dy)) != d:
					continue
				var c := p + Vector2i(dx, dy)
				if c.x < int(b[0]) + 2 or c.y < int(b[1]) + 2 or c.x > int(b[2]) - 3 or c.y > int(b[3]) - 3:
					continue
				if main.sea_cells.has(c) and main.sim.islands_near(c, clear).is_empty() \
						and (best == null or Vector2(c - p).length() < Vector2(best - p).length()):
					best = c
		if best != null:
			return best
	return p


## A ring on the water under the selected ship.
func draw_ring() -> void:
	for ship in main.multi.all():
		if not ship.has("ticks") or not ship_sprites.has(ship.id):
			continue
		var c: Vector2 = ship_sprites[ship.id][1].position
		var ring := PackedVector2Array()
		for i in 33:
			var a := TAU * i / 32.0
			ring.append(c + Vector2(cos(a) * 44, sin(a) * 22))
		main.ring_layer.draw_polyline(ring, Color(1, 1, 1, 0.8), 2.0)


func on_ship_added(ship: Dictionary) -> void:
	var sprite := Sprite2D.new()
	main.objects_layer.add_child(sprite)
	var mask := Sprite2D.new()
	mask.modulate = main.owner_color(str(ship.get("owner", "player")))
	sprite.add_child(mask)
	sprite.material = flags_of(ship)
	ship_sprites[ship.id] = [ship, sprite, mask]


var _flags := {}  # owner id -> the material that paints his frigates' flags

## A frigate flies its owner's colour (the trade ship has it on a mask over its sails); null for
## the other ships.
func flags_of(ship: Dictionary) -> ShaderMaterial:
	if str(ship.get("unit", "")) != "FRIGATE":
		return null
	var owner := str(ship.get("owner", "player"))
	if not _flags.has(owner):
		var m := ShaderMaterial.new()
		m.shader = preload("res://scripts/flags.gdshader")
		m.set_shader_parameter("owner", main.owner_color(owner))
		_flags[owner] = m
	return _flags[owner]


## The pirate's ships: no owner colour; they can be selected (EnemyShipOverviewTab).
func on_pirate_added(ship: Dictionary) -> void:
	on_trader_added(ship)


## The actions of a ship's look (the pirate has two).
func actions_of(ship: Dictionary) -> Dictionary:
	var unit: Dictionary = main.sim.ship_data(ship)
	var look := int(ship.get("look", 0))
	return unit.looks[look - 1] if look > 0 and look <= unit.looks.size() else unit.actions


## Where the ship is drawn now (map coordinates, between two tiles while it sails).
func ship_position(ship: Dictionary) -> Vector2:
	var p := Vector2(ship.cell)
	if ship.seg != null:
		var t := clampf((main.sim.tick + main.tick_acc - float(ship.seg[2])) / float(ship.seg[3]), 0.0, 1.0)
		p = Vector2(ship.seg[0]).lerp(Vector2(ship.seg[1]), t)
	return p


func _angle(ship: Dictionary) -> String:
	return str(posmod(roundi((int(ship.facing) + main.view_rot) / 45.0) * 45, 360))


## FightingShip.act_attack: the broadside animation once (the frigate), else only smoke.
func on_fired(ship: Dictionary, dest: Vector2, side: String) -> void:
	var actions := actions_of(ship)
	if actions.has("fire_" + side):
		ship.fire_anim = ["fire_" + side, Time.get_ticks_msec()]
	else:
		main.combatfx.broadside(ship, dest)


## A ship was destroyed: its sprite goes, the wreck sinks (CombatEffects.sink).
func on_sunk(ship: Dictionary) -> void:
	if float(ship.get("health", 0.0)) <= 0.0:  # Ship.remove: not when the player gives it up
		main.combatfx.sink(ship, actions_of(ship), _angle(ship))
	if ship_sprites.has(ship.id):
		ship_sprites[ship.id][1].queue_free()
		ship_sprites.erase(ship.id)
	if main.ui.route_window != null and is_same(main.ui.route_window.ship, ship):  # RouteConfig.on_instance_removed
		main.ui.route_window.close()
	main.multi.removed(ship)
	main.bar_layer.queue_redraw()
	_last_ship_gone(ship)


## The port's own (the fork says nothing): the local player's last ship is gone and there is
## no settlement of theirs, so nothing can be built any more and the game cannot go on. A game of one
## player asks whether to go back to the main menu; in a network game the others play on.
func _last_ship_gone(ship: Dictionary) -> void:
	var me: String = main.sim.me
	if str(ship.get("owner", "player")) != me or ship.get("trader", false) or main.editor != null:
		return
	if main.sim.ships.any(func(s): return str(s.get("owner", "player")) == me and not s.get("removed", false)):
		return
	if main.sim.settlements.any(func(st): return st.owner == me):
		return
	Audio.play_ui("lose.ogg", 0.7, "sounds/events/scenario")
	var text := "Your last ship is lost, and you have no settlement: nothing can be built any more."
	if Net.active():
		main.ui.add_custom(text)
		return
	Dialogs.confirm(main, "Game over", Lang.t(text) + "\n\n" + Lang.t("Return to the main menu?"),
			func(): main.get_tree().change_scene_to_file("res://scenes/menu.tscn"))


## Unit.draw_health: the bar over the selected ship, and for AUTOMATIC_HEALTH_DISPLAY_TIMEOUT
## seconds over a ship that was hit.
const HEALTH_DISPLAY_MS := 10000
var hit_buildings := {}  # id -> a building hit lately (bar_until), for draw_health


func on_damaged(ship: Dictionary) -> void:
	ship.bar_until = Time.get_ticks_msec() + HEALTH_DISPLAY_MS


## BasicBuilding._attacked_by
func attacked_by_player(b: Dictionary) -> bool:
	return main.sim.ships.any(func(s): return s.get("owner") == main.sim.me and s.get("attack_building", false) \
			and int(s.get("attack_target", -1)) == int(b.id))


func draw_health() -> void:
	var now := Time.get_ticks_msec()
	# buildings (BasicBuilding.health_bar_shown): selected and damaged, or hit lately (only
	# those are looked at: going through all buildings every frame cost 4 ms)
	var candidates: Array = main.multi.all().filter(func(o): return not o.has("ticks"))
	for id in hit_buildings.keys():
		var hb: Dictionary = hit_buildings[id]
		if int(hb.get("bar_until", 0)) <= now or hb.get("removed", false) or not hb.has("sprite"):
			hit_buildings.erase(id)
		elif not candidates.any(func(x): return is_same(x, hb)):
			candidates.append(hb)
	for b in candidates:
		if not b.has("health") or not b.has("sprite") or b.get("removed", false):
			continue
		var max_health: float = main.sim.max_health(b)
		var selected: bool = main.multi.has(b)
		if not ((selected and float(b.health) < max_health) or int(b.get("bar_until", 0)) > now):
			continue
		var share := clampf(float(b.health) / max_health, 0.0, 1.0)
		var ys: Dictionary = main.world.buildings[b.kind].get("bar_y", {})
		var at: Vector2 = b.sprite.position + Vector2(-25, float(ys.get(b.set, -60)) - 5)
		main.bar_layer.draw_rect(Rect2(at, Vector2(50 * share, 5)), Color(0, 1, 0))
		if share < 1.0:
			main.bar_layer.draw_rect(Rect2(at + Vector2(50 * share, 0), Vector2(50 * (1 - share), 5)), Color(1, 0, 0))
	for entry in ship_sprites.values():
		var ship: Dictionary = entry[0]
		if not ship.has("health"):
			continue
		var shown: bool = (main.health_for_all or main.multi.has(ship) or int(ship.get("bar_until", 0)) > now) \
				and entry[1].visible
		if not shown:
			continue
		var unit: Dictionary = main.sim.ship_data(ship)
		var share := clampf(float(ship.health) / float(unit.maxhealth), 0.0, 1.0)
		var at: Vector2 = entry[1].position + Vector2(-25, float(unit.bar_y) - 5)
		main.bar_layer.draw_rect(Rect2(at, Vector2(50 * share, 5)), Color(0, 1, 0))
		if share < 1.0:
			main.bar_layer.draw_rect(Rect2(at + Vector2(50 * share, 0), Vector2(50 * (1 - share), 5)), Color(1, 0, 0))


## The free trader's ships: no owner colour (Trader has no ColorOverlay).
func on_trader_added(ship: Dictionary) -> void:
	var sprite := Sprite2D.new()
	main.objects_layer.add_child(sprite)
	ship_sprites[ship.id] = [ship, sprite, null]


func update_ships() -> void:
	for entry in ship_sprites.values():
		var ship: Dictionary = entry[0]
		var sprite: Sprite2D = entry[1]
		if main.fog != null:  # the unexplored map: a ship in the dark is not seen
			var seen: bool = main.fog.known(main.sim.ship_cell(ship))
			if seen != sprite.visible and (not seen or sprite.get_meta(&"fogged", false)):
				sprite.visible = seen
				sprite.set_meta(&"fogged", not seen)
			if not seen:
				continue
		sprite.position = main.to_screen(ship_position(ship))
		var angle := _angle(ship)
		var action: String = "move" if ship.seg != null else "idle"
		var unit: Dictionary = main.sim.ship_data(ship)
		var actions := actions_of(ship)
		var frame: Array = main.frame_at(actions[action][angle], Time.get_ticks_msec())
		if ship.has("fire_anim"):  # a broadside, played once
			var anim: Dictionary = actions[ship.fire_anim[0]][angle]
			var ms: int = Time.get_ticks_msec() - int(ship.fire_anim[1])
			if anim.ends.is_empty() or ms >= int(anim.ends[-1]):
				ship.erase("fire_anim")
			else:
				frame = main.frame_at(anim, ms)
				action = "idle"
		main._set_sprite_image(sprite, frame)
		var mask = entry[2]
		if mask == null:
			continue
		if not unit.masks.has(action):  # the frigate: its flags show it (flags_of)
			mask.visible = false
			continue
		var m: Array = unit.masks[action][angle]
		main._set_sprite_image(mask, m)
		# set, not divided: _set_sprite_image skips an unchanged picture, so a division
		# each frame doubled the mask every frame (a red shape flashed when a ship turned)
		mask.scale = Vector2(m[5], m[5]) / sprite.scale
		mask.modulate.a = 1.0
	if main.selected != null and main.selected.has("ticks"):
		main.ring_layer.queue_redraw()  # the selection ring follows the ship
	update_buoy()
	main.bar_layer.queue_redraw()  # health bars follow their ships


## Ship._update_buoy: while the local player's selected ship sails, a buoy marks where it
## goes ("as_buoy0+idle+45" in every view rotation, centred on the target tile); it goes
## when the ship arrives, stops or is deselected.
func update_buoy() -> void:
	var ship = main.selected
	if ship == null or not ship.has("ticks") or ship.get("owner") != main.sim.me or not ship.has("target"):
		buoy.visible = false
		return
	var e: Array = main.frame_at(main.world.buoy, Time.get_ticks_msec())
	buoy.texture = main._tex(e)
	buoy.scale = Vector2.ONE * float(e[5])
	buoy.offset = Vector2.ZERO
	if e.size() > 6:  # trimmed: the kept part's centre lies off the full image's centre
		buoy.offset = Vector2(float(e[6]) + float(e[3]) / 2 - float(e[8]) / 2,
				float(e[7]) + float(e[4]) / 2 - float(e[9]) / 2)
	buoy.position = main.to_screen(Vector2(ship.target))
	buoy.visible = true


## The ship drawn under the mouse: of those whose picture is hit there the front one (the
## lower on the screen is drawn over the other), else the nearest within reach of its middle.
func ship_under_mouse():
	return ship_at(main.get_global_mouse_position())


func ship_at(m: Vector2):
	var front = null
	var near = null
	var near_d := 48.0
	for entry in ship_sprites.values():
		var sprite: Sprite2D = entry[1]
		if not sprite.visible or sprite.texture == null:
			continue
		var local := sprite.to_local(m)
		if sprite.get_rect().has_point(local) and (main.opaque_at(sprite, local)) \
				and (front == null or sprite.position.y > front[1].position.y):
			front = entry
		var d := sprite.position.distance_to(m + Vector2(0, 20))
		if d < near_d:
			near_d = d
			near = entry
	if front != null:
		return front[0]
	return near[0] if near != null else null
