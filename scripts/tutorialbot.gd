extends RefCounted
## --tutorialbot[=minutes]: plays Tutorial 1 (--scenario=tutorial_en) or Tutorial 2
## (--scenario=tutorial_at_sea_en) as a player would,
## headless, to show that it can be finished. Each task of the logbook is done through the
## player's own orders (build, trails, sail, found, trade slots, tax), paid as the player pays,
## then the game runs until the scenario gives the next task. It prints every task it gets,
## what it built, and in the end the time it took or where it got stuck.

const Main := preload("res://scripts/main.gd")
const TPS := 16

var main: Main
var cmd  # cmdline.gd: nearest_spot, neighbours, sea_near
var sim
var built := {}  # kind -> how many the bot ordered (for the log)


func _init(view: Main, cmdline) -> void:
	main = view
	cmd = cmdline
	sim = view.sim


func progress() -> int:
	return int(main.scenario.vars.get("tutorial_progress", 0))


func won() -> bool:
	return main.scenario.won  # its "win" action (no events left can also mean no scenario at all)


## Steps the game as _run_ticks does (orders, simulation, scenario).
func run_ticks(n: int) -> void:
	for i in n:
		main.commands.run_due()
		sim.step()
		main.scenario.tick()


func run(minutes: float) -> bool:
	if won():  # a finished tutorial loaded: its win has run already
		print("WON already (the loaded game's scenario was won)")
		return true
	if not main.scenario.active() or main.scenario.events.is_empty():
		print("NOT WON: no scenario loaded (--scenario=tutorial_en, tutorial_at_sea_en ...)")
		return false
	var last := -1
	var since := 0
	var end: int = sim.tick + int(minutes * 60 * TPS)
	while sim.tick < end and not won():
		var p := progress()
		if p != last:
			print("t=%d s  task %d" % [sim.tick / TPS, p])
			last = p
			since = sim.tick
		elif sim.tick - since > 20 * 60 * TPS:
			print("STUCK at task %d for 20 minutes" % p)
			_report()
			return false
		_act(p)
		run_ticks(2 * TPS)
		if main.tutorial != null:  # (no frames run here: the card's own clock, as in play)
			main.tutorial._time += 2.0
	if won():
		print("WON after %d min %d s of game time" % [sim.tick / TPS / 60, sim.tick / TPS % 60])
	else:
		print("NOT WON after %s minutes, task %d" % [minutes, progress()])
	_report()
	return won()


func _report() -> void:
	var st = _st()
	print("  gold ", sim.gold, " people ", sim.inhabitants(), " tier ", sim.settler_level,
			" storage ", st.inventory if st != null else {}, " built ", built)
	var yard = _first("boatbuilder")
	if yard != null:
		print("  boat builder: inv ", yard.inv, " job ", yard.get("ship_job"), " queue ", yard.get("queue"))
	print("  ships: ", _my_ships().map(func(s): return [s.unit, s.inv, s.get("route", {}).get("waypoints", []).size()]))
	print("  tents [level, people, connected]: ", sim.buildings.filter(func(b): return b.kind == "tent").map(
			func(b): return [b.level, int(b.get("inhabitants", 0)), b.get("connected", null)]))


# --- the tasks -------------------------------------------------------------------------------------

var _tents_seen := {}


func _watch() -> void:
	var now := {}
	for b in sim.buildings.filter(func(b): return b.kind == "tent"):
		now[b.origin] = true
	for o in _tents_seen:
		if not now.has(o):
			print("   tent at ", o, " is gone; there now: ", main.occupied[o].kind if main.occupied.has(o) else "nothing")
	_tents_seen = now


func _act(p: int) -> void:
	_watch()
	var wh = sim.warehouse()
	if wh == null:
		_found()
		return
	if main.scenario.file.contains("at_sea"):
		_follow_sea_card(p, wh)
		return
	_follow_card(p)


# --- Tutorial 1: only what the card shows ------------------------------------------------------
# The bot builds where the card's gold field lies, connects what its gold arrow points at and
# otherwise does what the row asks (a trade slot, the tax); nothing on its own. A card that
# leads a player astray leaves the bot stuck (STUCK, or NOT WON).

## Rows that ask for paths without an arrow: [kind, what it joins] (task -> list).
var _said := ""


func _follow_card(p: int) -> void:
	var t = main.tutorial
	t._update()
	var trouble: Array = t._trouble(p)
	var shown := str(trouble[0]) if not trouble.is_empty() else ""
	if shown != _said:
		_said = shown
		if shown != "":
			print("   card warns: ", shown.left(90))
	# the gold field: build that there (when it can be paid)
	if t.spot != null and str(t._spot_kind) != "":
		var kind: String = t.spot[0]
		var o: Vector2i = t.spot[1]
		if sim.can_afford(main.world.buildings[kind].costs, 1, _st()) and main.can_build(kind, o):
			if main.commands.give("build", [kind, o.x, o.y, 45, ""]):
				built[kind] = int(built.get(kind, 0)) + 1
				print("   %s at %s (card's field)" % [kind, o])
		return
	# the gold arrow on a building with a path asked for: join it to what it lacks
	var aim := str(trouble[1]) if not trouble.is_empty() else ""
	if aim == "menu:trail" or (not trouble.is_empty() and main.build_type == "trail"):
		_lay_way("card's arrow")
		return
	if aim.begins_with("buy:"):  # the trader: a Buy/Sell slot for that good
		_buy(aim.trim_prefix("buy:"), 20)
		return
	if aim == "plant":
		return
	if t.spot != null and str(t._spot_kind) == "" and (aim == "demolish" or (t.target != null and t.target == main.ui.buttons.get("demolish"))):
		var h = main.occupied.get(t.spot[1])  # the Destroy button ringed and a gold arrow: tear that down
		if h != null:
			main.commands.give("tear_range", [h.id])
			print("   tears down the %s at %s (card's arrow)" % [h.kind, h.origin])
		return
	if not trouble.is_empty():  # a warning without a field or an arrow to act on: wait
		return
	# the row's own action
	var r: int = t.current
	var rows: Array = t._tasks()[p].rows if t._tasks().has(p) else []
	var row_aim := str(rows[r][2]) if r >= 0 and r < rows.size() and rows[r].size() > 2 else ""
	if row_aim == "menu:trail":
		_lay_way("card's row")
	match p:
		37:  # buy tools from the trader (the row's Buy/Sell slot)
			var st = _st()
			if st.trade.slots[0] == null or str(st.trade.slots[0].get("res", "")) != "6":
				main.commands.give("trade_slot", [st.id, 0, "6", false, 40])
				print("   buys tools")
		43:  # the sailors' tax to the lowest
			var st = _st()
			if float(st.tax[0]) > sim.TAX_MIN:
				main.commands.give("tax", [st.id, 0, sim.TAX_MIN])
				print("   tax low")


# --- Tutorial 2: only what the card shows -------------------------------------------------------

func _follow_sea_card(p: int, wh: Dictionary) -> void:
	var t = main.tutorial
	t._update()
	var trouble: Array = t._trouble(p)
	var shown := str(trouble[0]) if not trouble.is_empty() else ""
	if shown != _said:
		_said = shown
		if shown != "":
			print("   card warns: ", shown.left(90))
	var aim := str(trouble[1]) if not trouble.is_empty() else ""
	if t.spot != null and str(t._spot_kind) != "":  # the gold field
		var kind: String = t.spot[0]
		var o: Vector2i = t.spot[1]
		if kind == "warehouse":  # a ship sails there and founds it
			var ship = t._my_ship()
			if ship == null:
				return
			if main.can_build("warehouse", o, 45, true, sim.me, ship):
				print("   warehouse at %s (card's field): %s" % [o, main.commands.give("found", [ship.id, "warehouse", o.x, o.y, 45, "", true])])
				built.warehouse = int(built.get("warehouse", 0)) + 1
			elif ship.seg == null and ship.get("target") == null:
				var to: Vector2i = cmd.sea_near(o, 2)
				main.commands.give("sail", [ship.id, to.x, to.y])
				print("   ship sails to the card's field near ", o)
			return
		if sim.can_afford(main.world.buildings[kind].costs, 1, _st()) and main.can_build(kind, o):
			if main.commands.give("build", [kind, o.x, o.y, 45, ""]):
				built[kind] = int(built.get(kind, 0)) + 1
				print("   %s at %s (card's field)" % [kind, o])
		return
	if aim == "menu:trail":  # the gold arrow and tiles: that path
		_lay_way("card's arrow")
		return
	if not trouble.is_empty():
		if trouble[0] == t.PAUSED and t.spot != null:  # "press Resume" on the arrowed yard
			var y = main.occupied.get(t.spot[1])
			if y != null:
				main.commands.give("yard_pause", [y.id])
				print("   yard resumed (card's arrow)")
		return
	var r: int = t.current
	var rows: Array = t._sea_tasks()[p].rows if t._sea_tasks().has(p) else []
	var row_aim := str(rows[r][2]) if r >= 0 and r < rows.size() and rows[r].size() > 2 else ""
	if row_aim.begins_with("at:") or row_aim in ["frigate"] or (row_aim == "ship" and p != 40):  # a click to select
		var o = t._frigate() if row_aim == "frigate" else t._my_ship() if row_aim == "ship" \
				else t._first(row_aim.trim_prefix("at:"))
		if o != null and not is_same(main.selected, o):
			main.ui.select(o)
			print("   selects %s (card's row)" % str(o.get("kind", o.get("unit", ""))))
	elif row_aim == "menu:trail":
		_lay_way("card's row")
	elif row_aim.begins_with("order:"):  # the tick beside the ship on the yard the card means
		var unit := row_aim.trim_prefix("order:").split("@")[0]
		var yard = t._first("boatbuilder")
		if yard != null and not t._ordered(unit):
			main.commands.give("yard_order", [yard.id, unit])
			print("   ordered a %s (card's row)" % unit)
	elif row_aim == "ship" and p == 40:  # a ship next to the warehouse (to load the boards there)
		var by = t._ship_by_warehouse()
		if by != null:
			if not is_same(main.selected, by):
				main.ui.select(by)
				print("   selects the ship by the warehouse (card's row)")
			return
		var ship = t._my_ship()
		if ship != null and ship.seg == null and ship.get("target") == null:
			var to: Vector2i = cmd.sea_near(wh.origin, 2)
			main.commands.give("sail", [ship.id, to.x, to.y])
			print("   ship to the warehouse (card's row)")
	elif row_aim == "trade":  # Load/Unload: the boards (task 40) or the cannons (the pirate task)
		var frigate: bool = p == t.SEA_LAST
		var ship = t._frigate() if frigate else t._my_ship()
		if ship != null and sim.ship_at_warehouse(ship):
			main.commands.give("transfer", [ship.id, "40" if frigate else "4", -(7 if frigate else 12)])
			print("   loads %s (card's row): %s" % ["cannons" if frigate else "boards", ship.inv])
	elif row_aim == "frigate>warehouse":
		var f = t._frigate()
		var to_wh = t._cannon_warehouse()
		if f != null and to_wh != null and f.seg == null and f.get("target") == null:
			var to: Vector2i = cmd.sea_near(to_wh.origin, 2)
			main.commands.give("sail", [f.id, to.x, to.y])
			print("   frigate to the warehouse with the cannons (card's row)")
	elif row_aim == "hold":
		var f = t._frigate()
		if f != null and int(f.inv.get("40", 0)) > 0:
			main.commands.give("equip", [f.id])
			print("   cannons on deck (card's row)")
	elif row_aim == "pirate":
		var f = t._frigate()
		var pir = t._pirate()
		if f != null and pir != null and sim.tick - _attacked_at > 30 * TPS:
			_attacked_at = sim.tick
			main.commands.give("attack", [f.id, "ship", pir.id])
			print("   frigate (health %s) attacks the pirate (card's row)" % f.get("health"))
	elif p == 50 and row_aim in ["ship", "route", ""]:  # the route: both warehouses, food from the first to the second
		var whs: Array = sim.warehouses(sim.me)
		var ship = t._my_ship()
		if whs.size() >= 2 and ship != null and not _my_ships().any(func(x): return x.has("route") and bool(x.route.get("enabled", false))):
			for w in whs:
				main.commands.give("route", [ship.id, "append", w.id])
			main.commands.give("route", [ship.id, "set", 0, "5", 5])
			main.commands.give("route", [ship.id, "set", 1, "5", -5])
			print("   trade route (card's row): ", main.commands.give("route", [ship.id, "start"]))


## The path on the card's gold tiles (only those: a card without tiles leaves the bot stuck).
func _lay_way(why: String) -> void:
	var cells: Array = main.tutorial.way
	if cells.is_empty():
		return
	var n = main.commands.give("trails", [cells.map(func(c): return [c.x, c.y])])
	print("   path of %d tiles on the gold tiles (%s): %s" % [cells.size(), why, n])


## A buy slot for res up to limit (the first free slot), as the card asks.
func _buy(res: String, limit: int) -> void:
	var st = _st()
	for i in st.trade.slots.size():
		var s = st.trade.slots[i]
		if s != null and str(s.res) == res:
			return
	for i in st.trade.slots.size():
		if st.trade.slots[i] == null:
			main.commands.give("trade_slot", [st.id, i, res, false, limit])
			print("   buys %s up to %d (card)" % [res, limit])
			return


## What a building's path should join: a tent its main square, a workplace a store whose
## carriers reach it (the nearest store else).
func _link_for(b: Dictionary):
	if b.kind == "tent":
		return _nearest(b, _mine("mainsquare")) if not _mine("mainsquare").is_empty() else null
	var t = main.tutorial
	var near: Array = t._stores_reaching(b)
	if near.is_empty():
		near = _mine("warehouse") + _mine("storagetent")
	return _nearest(b, near) if not near.is_empty() else null


func _mine(kind: String) -> Array:
	return sim.buildings.filter(func(b): return b.kind == kind and sim.building_owner(b) == sim.me)


## The ship sails to the coast nearest to it and founds the settlement there (the warehouse,
## everything unloaded), as the player does with the build menu of the ship; not on the
## island `away_from` (a second settlement).
func _found(ship = null, away_from = null) -> void:
	if ship == null:
		for s in _my_ships():
			ship = s
	if ship == null:
		return
	var here: Vector2i = sim.ship_cell(ship)
	var spot = null
	var best := INF
	for c in main.ground.keys():
		var d := Vector2(c - here).length()
		if away_from != null and sim.island_of.get(c) == away_from:
			continue
		if d < best and d < 120 and main.can_build("warehouse", c, 45, true, sim.me, null, false):
			best = d
			spot = c
	if spot == null:
		return
	if main.can_build("warehouse", spot, 45, true, sim.me, ship):
		var ok = main.commands.give("found", [ship.id, "warehouse", spot.x, spot.y, 45, "", true])
		built.warehouse = int(built.get("warehouse", 0))
		print("   warehouse at ", spot, ": ", ok)
		built.warehouse += 1
	elif ship.seg == null:
		var to: Vector2i = cmd.sea_near(spot, 2)
		print("   ship sails from ", here, " to ", to)
		main.commands.give("sail", [ship.id, to.x, to.y])


## At least n of kind; a new one at the nearest spot to `near` (ring min_r on) that `ok`
## allows, joined by trails to `link` if given.
func _have(kind: String, n: int, near, link, min_r: int, ok := Callable()) -> void:
	if near == null:
		return
	var have: Array = sim.buildings.filter(func(b): return b.kind == kind and sim.building_owner(b) == sim.me)
	for b in have:
		if link != null and not _linked(b, link):
			_trail(b, link)
	if have.size() >= n:
		return
	if not sim.can_afford(main.world.buildings[kind].costs, 1, sim.settlement_at(near.origin)):
		return
	for r in range(min_r, 30):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var o: Vector2i = near.origin + Vector2i(dx, dy)
				if main.can_build(kind, o) and (not ok.is_valid() or ok.call(o)):
					if main.commands.give("build", [kind, o.x, o.y, 45, ""]):
						built[kind] = int(built.get(kind, 0)) + 1
						print("   %s at %s" % [kind, o])
						if link != null and main.occupied.has(o):
							_trail(main.occupied[o], link)
					return


## Tents around the main square up to n, each joined to it.
func _tents(n: int) -> void:
	var squares: Array = sim.buildings.filter(func(b): return b.kind == "mainsquare" and sim.building_owner(b) == sim.me)
	if squares.is_empty():
		return
	for b in sim.buildings.filter(func(b): return b.kind == "tent"):
		var sq = _nearest(b, squares)
		if not _linked(b, sq):
			_trail(b, sq)
	var count: int = sim.buildings.filter(func(b): return b.kind == "tent").size()
	if count >= n or not sim.can_afford(main.world.buildings.tent.costs, 1, _st()):
		return
	# next to a road or a square first, then anywhere in a square's range with a trail to it
	for loose in [false, true]:
		for sq in squares:
			for r in range(1, 12):
				for dx in range(-r, r + 6 + 1):
					for dy in range(-r, r + 6 + 1):
						var o: Vector2i = sq.origin + Vector2i(dx, dy)
						if main.can_build("tent", o) and _in_square_range(o, sq) and (loose or _near_road_or_square(o, sq)):
							if main.commands.give("build", ["tent", o.x, o.y, 45, ""]):
								built.tent = int(built.get("tent", 0)) + 1
								print("   tent at ", o)
								if main.occupied.has(o):
									_trail(main.occupied[o], sq)
							return
	# no room left: another main square, as a player does for a bigger town
	print("   no room for tents: another main square")
	_have("mainsquare", squares.size() + 1, squares[0], sim.warehouse(), 8)


func _nearest(b: Dictionary, list: Array):
	var best = null
	for x in list:
		if best == null or sim.rects_distance2(b, x) < sim.rects_distance2(b, best):
			best = x
	return best


# --- Tutorial 2: at sea ----------------------------------------------------------------------------

func _at_sea(p: int, wh: Dictionary) -> void:
	var yard = _first("boatbuilder")
	match p:
		20:
			_have("boatbuilder", 1, wh, wh, 0)
		30:
			_order(yard, "HUKER_SHIP", 2)
		40:  # boards and gold on a ship, to another island
			var ship = _idle_ship("HUKER_SHIP")
			if ship == null:
				return
			if int(ship.inv.get("4", 0)) < 12:  # "move at least 12 boards on board"
				if sim.ship_at_warehouse(ship):
					main.commands.give("transfer", [ship.id, "4", -12])
					print("   loads boards: ", ship.inv)
				elif ship.seg == null:
					var to: Vector2i = cmd.sea_near(wh.origin, 2)
					main.commands.give("sail", [ship.id, to.x, to.y])
					print("   ship to the warehouse")
			else:
				_found(ship, sim.island_of.get(wh.origin))
		50:  # food from the first warehouse to the second (the boards stay for the frigate)
			var whs: Array = sim.warehouses(sim.me)
			var ship = _idle_ship("HUKER_SHIP")
			if whs.size() < 2 or ship == null or _my_ships().any(func(x): return x.has("route") and bool(x.route.get("enabled", false))):
				return
			for w in whs:
				main.commands.give("route", [ship.id, "append", w.id])
			main.commands.give("route", [ship.id, "set", 0, "5", 5])
			main.commands.give("route", [ship.id, "set", 1, "5", -5])
			print("   trade route: ", main.commands.give("route", [ship.id, "start"]))
		60:  # the frigate's boards (13): a lumberjack when the stock is short, as the task says
			if int(_st().inventory.get("4", 0)) + int(yard.inv.get("4", 0)) < 13 if yard != null else false:
				_have("lumberjack", 1, wh, wh, 3, func(o): return _trees_near(o) >= 6)
			_order(yard, "FRIGATE", 1)
		70:
			var frigate = null
			for s in _my_ships():
				if str(s.get("unit", "")) == "FRIGATE":
					frigate = s
			var pirates: Array = sim.combat.pirates.filter(func(s): return not s.get("removed", false))
			if frigate == null or pirates.is_empty():
				return
			if frigate.weapons.size() < 14:  # 7 cannons more, as the card says
				if int(frigate.inv.get("40", 0)) > 0:
					main.commands.give("equip", [frigate.id])
				elif sim.ship_at_warehouse(frigate):
					main.commands.give("transfer", [frigate.id, "40", -7])
					print("   loads cannons: ", frigate.inv)
				elif frigate.seg == null:
					var to: Vector2i = cmd.sea_near(wh.origin, 2)
					main.commands.give("sail", [frigate.id, to.x, to.y])
				return
			if sim.tick - _attacked_at > 30 * TPS:  # as a player clicks again now and then
				_attacked_at = sim.tick
				main.commands.give("attack", [frigate.id, "ship", pirates[0].id])
				print("   frigate (health %s) attacks the pirate at %s" % [frigate.get("health"), sim.ship_cell(pirates[0])])


var _attacked_at := -100000


## One more ship of that type until there are `want`.
func _order(yard, unit: String, want: int) -> void:
	if yard == null or yard.get("ship_job") != null or not yard.get("queue", []).is_empty():
		return
	if _my_ships().filter(func(s): return str(s.get("unit", "")) == unit).size() >= want:
		return
	main.commands.give("yard_order", [yard.id, unit])
	print("   ordered a ", unit)


func _my_ships() -> Array:
	return sim.ships.filter(func(s): return str(s.get("owner", "")) == sim.me and not s.get("removed", false))


## A ship of that type not on a trade route (the newest first).
func _idle_ship(unit: String):
	var list := _my_ships().filter(func(s): return str(s.get("unit", "")) == unit)
	list.reverse()
	for s in list:
		if not s.has("route") or not bool(s.route.get("enabled", false)):
			return s
	return null


# --- helpers ---------------------------------------------------------------------------------------

func _st():
	var wh = sim.warehouse()
	return sim.settlement_of(wh) if wh != null else null


func _first(kind: String):
	for b in sim.buildings:
		if b.kind == kind and sim.building_owner(b) == sim.me:
			return b
	return null


func _square():
	return _first("mainsquare")


func _linked(b: Dictionary, target: Dictionary) -> bool:
	var cells := {}
	for c in sim.cells_of(target):
		cells[c] = true
	return main.scenario._reaches(b, cells)


## The shortest trail between the two buildings, ordered as the player drags it.
func _trail(a: Dictionary, b: Dictionary) -> void:
	var path := []
	for x in cmd.neighbours(a):
		for y in cmd.neighbours(b):
			var p: Array = main.road_path_between(x, y)
			if not p.is_empty() and (path.is_empty() or p.size() < path.size()):
				path = p
	if path.is_empty():
		return
	var cells := path.filter(func(c): return not main.roads.has(c)).map(func(c): return [c.x, c.y])
	if not cells.is_empty():
		main.commands.give("trails", [cells])


func _trees_near(o: Vector2i) -> int:
	var n := 0
	for t in main.trees_at:
		if sim.rect_distance2(o, Vector2i(2, 2), t) <= 16:
			n += 1
	return n


func _free_around(o: Vector2i, r: int) -> int:
	var n := 0
	for x in range(o.x - r, o.x + 3 + r):
		for y in range(o.y - r, o.y + 3 + r):
			var c := Vector2i(x, y)
			if main.ground.has(c) and not main.occupied.has(c) and not main.roads.has(c):
				n += 1
	return n


func _near_road_or_square(o: Vector2i, sq: Dictionary) -> bool:
	var sq_cells := {}
	for c in sim.cells_of(sq):
		sq_cells[c] = true
	for x in range(o.x - 1, o.x + 3):
		for y in range(o.y - 1, o.y + 3):
			var c := Vector2i(x, y)
			if sq_cells.has(c) or main.roads.has(c):
				return true
	return false


## Within the tent's radius of the square (else it has no market and falls into ruin).
func _in_square_range(o: Vector2i, sq: Dictionary) -> bool:
	var r := int(main.world.buildings.tent.get("radius", 10))
	return sim.rects_distance2({"origin": o, "kind": "tent", "rot": 45}, sq) <= r * r
