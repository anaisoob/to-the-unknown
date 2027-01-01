extends RefCounted
## Command line options for previews and the headless tests (--autotest, --shiptest, ...).

const Main := preload("res://scripts/main.gd")

var main: Main  # the view this belongs to

var args_pavilion := false
var args_simprof := false
var args_reportsave := ""
var lone_tent = null  # autotest
var args_clay := false
var args_textile := false
var args_tobacco := false
var args_tavern := false
var args_iron := false
var args_cannons := false  # --cannons (with --iron): a cannon foundry by the smeltery
var args_stone := false  # --stone: stone pit on a stone deposit, stonemason (citizens)
var args_chains: Array = []  # --chains=bread,wine,pastry,beer: the citizens' farm chains
var args_clay_left := -1
var aitrace := 0  # --aitrace=SECS (with --report): each AI's gold, balance and goods every SECS
var args_trade := false
var args_hunter := false
var args_boat := false
var args_salt := false
var args_fire = null  # --fire[=ruin|spread]: "" puts the fire out with a fire station
var fire_seen := ""
var args_meat := false  # --meat: lookout, cattle run, pigsty, butchery, spice field, blender
var args_translucency := false  # --translucency: T on, a tree planted afterwards must be see-through
var args_plague = null  # --plague[=nodoctor|herbs]: black death; a doctor with herbs by default
const SALT := 29  # RES.SALT
const CONDIMENTS := 47  # RES.CONDIMENTS
const TOBACCO_PRODUCTS := 32  # RES.TOBACCO_PRODUCTS


func _init(view: Main) -> void:
	main = view


func cmdline() -> Dictionary:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	return args


static func point(s: String) -> Vector2i:
	var p := s.split(",")
	return Vector2i(int(p[0]), int(p[1]))


## Builds a lumberjack near the warehouse, a trail between them, runs the simulation
## for the given number of seconds and prints what happened.
func autotest(seconds: int) -> void:
	var wh: Dictionary = main.sim.buildings.filter(func(b): return b.kind == "warehouse")[0]
	var best = null
	var best_trees := 0
	for dx in range(-12, 13):
		for dy in range(-12, 13):
			var o: Vector2i = wh.origin + Vector2i(dx, dy)
			if absi(dx) < 5 and absi(dy) < 5 or not main.can_build("lumberjack", o):
				continue
			var n := 0
			for t in main.trees_at:
				if main.sim.rect_distance2(o, Vector2i(2, 2), t) <= 9:
					n += 1
			if n > best_trees:
				best_trees = n
				best = o
	main.sim.pay(main.world.buildings.lumberjack.costs)
	main._place("lumberjack", best)
	var lj: Dictionary = main.occupied[best]
	var path := []
	for a in neighbours(lj):
		for b in neighbours(wh):
			var p := main.road_path_between(a, b)
			if not p.is_empty() and (path.is_empty() or p.size() < path.size()):
				path = p
	main.road_path = path
	main._finish_road()
	print("lumberjack at ", best, " trees in range ", best_trees, ", trail ", path.size(), " tiles")
	autotest_settlers(wh)
	if args_clay:
		autotest_clay(wh)
	if args_textile:
		autotest_textile(wh)
	if args_hunter:
		autotest_hunter(wh)
	if args_tobacco:
		autotest_tobacco(wh)
	if args_tavern:
		autotest_tavern(wh)
	if args_iron:
		autotest_iron(wh)
		if args_cannons:
			main.sim.settler_level = 3
			main.ui.update_toolbar()
			var sm: Array = main.sim.buildings.filter(func(b): return b.kind == "smeltery")
			var near: Vector2i = sm[0].origin if not sm.is_empty() else wh.origin
			var at = nearest_spot("cannonfoundry", near, 3)
			if at != null:
				main.sim.pay(main.world.buildings.cannonfoundry.costs)
				main._place("cannonfoundry", at)
				print("cannon foundry at ", at, ", trail ", connect_by_trail(main.occupied[at], wh))
	if args_stone:
		autotest_stone(wh)
	for i in args_chains.size():
		autotest_chain(wh, args_chains[i], i)
	if args_fire != null:
		autotest_fire(wh)
	if args_plague != null:
		autotest_plague(wh)
	if args_meat:
		autotest_meat(wh)
	if args_translucency:
		autotest_translucency(wh)
	if args_trade:  # sell boards above 10, buy tools below 40 and food below 30
		var t = main.sim.trader
		t.set_slot(main.sim.settlements[0].trade, 0, "4", true, 10)
		t.set_slot(main.sim.settlements[0].trade, 1, "6", false, 40)
		t.set_slot(main.sim.settlements[0].trade, 2, "5", false, 30)
		print("trade slots ", t.slots, " trader ships ", t.ships.map(func(sh): return sh.cell))
	print("start: gold ", main.sim.gold, " boards ", main.sim.inventory.get("4", 0))
	for i in seconds * main.sim.TICKS_PER_SECOND:
		main.sim.step()
		if args_fire != null or args_plague != null:
			report_fire()
		if i % (60 * main.sim.TICKS_PER_SECOND) == 0:
			var tents: Array = main.sim.buildings.filter(func(b): return b.kind == "tent")
			var fishers: Array = main.sim.buildings.filter(func(b): return b.kind == "fisherman")
			if args_hunter:
				var count := {}
				for a in main.sim.animals.list:
					count[a.type] = int(count.get(a.type, 0)) + 1
				var h = main.sim.buildings.filter(func(b): return b.kind == "hunter")
				print("   animals ", count, " hunter ", h.map(func(b): return [b.inv, b.lines.map(func(p): return [p.state, p.get("ends", 0)]), main.sim.tick]),
						" food in storage ", main.sim.inventory.get("5", 0))
			if args_trade:
				var t = main.sim.trader
				print("   trader ", t.ships.map(func(sh): return [sh.get("state", ""), main.sim.ship_cell(sh)]),
						" income ", t.income, " expenses ", t.expenses, " last ", t.history.slice(-3))
			if args_iron:
				var of_kind := func(k): return main.sim.buildings.filter(func(b): return b.kind == k)
				print("   mine ", of_kind.call("mine").map(func(b): return b.inv),
						" charcoal ", of_kind.call("charcoalburner").map(func(b): return b.inv),
						" smeltery ", of_kind.call("smeltery").map(func(b): return b.inv),
						" toolmaker ", of_kind.call("toolmaker").map(func(b): return b.inv),
						" storage ore/charcoal/ingots/tools ", ["25", "23", "26", "6"].map(func(r): return main.sim.inventory.get(r, 0)),
						" foundry ", of_kind.call("cannonfoundry").map(func(b): return b.inv), " cannons ", main.sim.inventory.get("40", 0))
			for chain in args_chains:
				var c: Dictionary = CHAINS[chain]
				var line := "   %s:" % chain
				for k in c.fields + c.makers:
					line += " %s %s" % [k, str(main.sim.buildings.filter(func(b): return b.kind == k).map(
							func(b): return b.inv if not main.world.buildings[k].field else b.state))]
				print(line, " storage ", c.goods.map(func(r): return main.sim.inventory.get(r, 0)))
			if args_stone:
				var of_kind := func(k): return main.sim.buildings.filter(func(b): return b.kind == k)
				print("   stone pit ", of_kind.call("stonepit").map(func(b): return b.inv),
						" stonemason ", of_kind.call("stonemason").map(func(b): return b.inv),
						" storage stone/bricks ", ["52", "7"].map(func(r): return main.sim.inventory.get(r, 0)))
			if args_meat:
				var of_kind := func(k): return main.sim.buildings.filter(func(b): return b.kind == k)
				print("   cattle runs ", of_kind.call("cattlerun").map(func(b): return [b.state, b.inv]),
						" pigsties ", of_kind.call("pigsty").map(func(b): return [b.state, b.inv]),
						" spice fields ", of_kind.call("spicefield").map(func(b): return [b.state, b.inv]),
						" farm ", of_kind.call("farm").map(func(b): return b.inv),
						" butchery ", of_kind.call("butchery").map(func(b): return b.inv),
						" blender ", of_kind.call("blender").map(func(b): return b.inv),
						" storage food/condiments ", ["5", "%d" % CONDIMENTS].map(func(r): return main.sim.inventory.get(r, 0)))
			if args_tavern:
				var of_kind := func(k): return main.sim.buildings.filter(func(b): return b.kind == k)
				print("   sugar fields ", of_kind.call("sugarfield").map(func(b): return [b.state, b.inv]),
						" farm ", of_kind.call("farm").map(func(b): return b.inv),
						" distillery ", of_kind.call("distillery").map(func(b): return b.inv),
						" tavern ", of_kind.call("tavern").map(func(b): return b.inv))
			if args_tobacco:
				var of_kind := func(k): return main.sim.buildings.filter(func(b): return b.kind == k)
				print("   tobacco fields ", of_kind.call("tobaccofield").map(func(b): return [b.state, b.inv]),
						" farm ", of_kind.call("farm").map(func(b): return b.inv),
						" tobacconist ", of_kind.call("tobacconist").map(func(b): return b.inv),
						" tobacco products in storage ", main.sim.inventory.get("%d" % TOBACCO_PRODUCTS, 0))
			if args_textile:
				var of_kind := func(k): return main.sim.buildings.filter(func(b): return b.kind == k)
				print("   potato fields ", of_kind.call("potatofield").map(func(b): return [b.state, b.inv]))
				print("   pastures ", of_kind.call("pasture").map(func(b): return [b.state, b.inv]),
						" farm ", of_kind.call("farm").map(func(b): return b.inv),
						" weaver ", of_kind.call("weaver").map(func(b): return b.inv),
						" textile in storage ", main.sim.inventory.get("3", 0))
			if args_clay:
				var pit = main.sim.buildings.filter(func(b): return b.kind == "claypit")
				var yard = main.sim.buildings.filter(func(b): return b.kind == "brickyard")
				print("   clay pit ", pit.map(func(b): return b.inv), " brickyard ", yard.map(func(b): return b.inv),
						" bricks in storage ", main.sim.inventory.get("7", 0))
				if int(main.sim.inventory.get("7", 0)) >= 4 and main.sim.buildings.filter(func(b): return b.kind == "villageschool").is_empty():
					var spot = nearest_spot("villageschool", main.sim.buildings.filter(func(b): return b.kind == "mainsquare")[0].origin)
					if spot != null:
						main.sim.pay(main.world.buildings.villageschool.costs)
						main._place("villageschool", spot)
						print("   school at ", spot)
			print("t=", i / main.sim.TICKS_PER_SECOND, "s gold ", main.sim.gold, " boards ", main.sim.inventory.get("4", 0),
					" food ", main.sim.inventory.get("5", 0), " people ", main.sim.inhabitants(),
					" happiness ", tents.map(func(b): return "%d L%d f%d" % [main.sim.happiness(b), b.level, int(b.inv.get("11", 0))]),
					" fisher ", fishers.map(func(b): return b.inv))
	print("end: gold ", main.sim.gold, " boards ", main.sim.inventory.get("4", 0), " lumberjack ", lj.inv)
	main.camera.position = main.to_screen(Vector2(best))


func connect_by_trail(a: Dictionary, b: Dictionary) -> int:
	var path := []
	for x in neighbours(a):
		for y in neighbours(b):
			var p := main.road_path_between(x, y)
			if not p.is_empty() and (path.is_empty() or p.size() < path.size()):
				path = p
	main.road_path = path
	main._finish_road()
	return path.size()


func nearest_spot(kind: String, near: Vector2i, min_r := 0, check_costs := true) -> Variant:
	for r in range(min_r, 25):
		for dx in range(-r, r + 1):
			for dy in range(-r, r + 1):
				var o := near + Vector2i(dx, dy)
				if maxi(absi(dx), absi(dy)) == r and main.can_build(kind, o, 45, check_costs):
					return o
	return null


func autotest_settlers(wh: Dictionary) -> void:
	var sq = nearest_spot("mainsquare", wh.origin, 5)
	main.sim.pay(main.world.buildings.mainsquare.costs)
	main._place("mainsquare", sq)
	print("main square at ", sq, ", trail ", connect_by_trail(main.occupied[sq], wh))
	var placed := 0
	for c in [Vector2i(-2, 0), Vector2i(6, 0), Vector2i(0, -2), Vector2i(0, 6), Vector2i(2, -2), Vector2i(2, 6)]:
		var o: Vector2i = sq + c
		if placed < 4 and main.can_build("tent", o):
			main.sim.pay(main.world.buildings.tent.costs)
			main._place("tent", o)
			placed += 1
	print("tents ", placed)
	var lone = nearest_spot("tent", sq + Vector2i(12, 12))  # not connected to the square
	if lone != null:
		main.sim.pay(main.world.buildings.tent.costs)
		main._place("tent", lone)
		print("lone tent at ", lone, " connected ", main.occupied[lone].connected)
		lone_tent = lone
	var before := main.trees_at.size()
	var cleared := 0
	for p in main._rect_cells(sq + Vector2i(-6, -8), sq + Vector2i(-2, -5)):
		if main.occupied.has(p) and main.occupied[p].kind in ["tree", "ambient"]:
			main._remove_object(main.occupied[p])
			cleared += 1
	main._plant_trees(sq + Vector2i(-6, -8), sq + Vector2i(-2, -5))
	print("trees: cleared ", cleared, ", planted ", main.trees_at.size() - before + cleared)
	if args_pavilion:
		# the start's boards are gone by now: as if the lumberjack had made some
		main.sim.inventory["4"] = maxi(int(main.sim.inventory.get("4", 0)), 10)
		var placed_pavilion := false
		for c in [Vector2i(6, 2), Vector2i(-2, 2), Vector2i(2, 6), Vector2i(4, 6), Vector2i(6, 4), Vector2i(-2, 4)]:
			if main.can_build("pavilion", sq + c):
				main.sim.pay(main.world.buildings.pavilion.costs)
				main._place("pavilion", sq + c)
				print("pavilion at ", sq + c)
				placed_pavilion = true
				break
		if not placed_pavilion:
			print("no pavilion spot")
	var best = null
	for dx in range(-24, 25):
		for dy in range(-24, 25):
			var o: Vector2i = wh.origin + Vector2i(dx, dy)
			if main.can_build("fisherman", o):
				var near_fish: int = main.sim.buildings.filter(func(b): return b.kind == "fishdeposit" and \
						main.sim.rect_distance2(o, Vector2i(2, 2), b.origin) <= 256).size()
				if near_fish > 0 and boat_reaches_fish(o) and (best == null or Vector2(o - wh.origin).length() < Vector2(best - wh.origin).length()):
					best = o
	if best != null:
		main.sim.pay(main.world.buildings.fisherman.costs)
		main._place("fisherman", best)
		print("fisherman at ", best, ", trail ", connect_by_trail(main.occupied[best], wh))
	else:
		print("no fisherman spot")


## A hunter's tent where most animals are within its range (10), with a trail.
func autotest_hunter(wh: Dictionary) -> void:
	main.sim.inventory["4"] = maxi(int(main.sim.inventory.get("4", 0)), 10)  # boards are used up by now
	var best = null
	var best_n := -1
	for dx in range(-16, 17):
		for dy in range(-16, 17):
			var o: Vector2i = wh.origin + Vector2i(dx, dy)
			if not main.can_build("hunter", o):
				continue
			var n := 0
			for a in main.sim.animals.list:
				if main.sim.rect_distance2(o, Vector2i(2, 2), a.cell) <= 100:
					n += 1
			if n > best_n:
				best_n = n
				best = o
	main.sim.pay(main.world.buildings.hunter.costs)
	main._place("hunter", best)
	print("hunter at ", best, " animals in range ", best_n, " of ", main.sim.animals.list.size(),
			", trail ", connect_by_trail(main.occupied[best], wh))


## A farm with two pastures and a weaver near the warehouse (pioneers' textile).
## Settlers' tools: storage tents out to the nearest mountain, an iron mine on it, a charcoal
## burner, a smeltery and a toolmaker by the mine.
func autotest_iron(wh: Dictionary) -> void:
	main.sim.settler_level = 2  # as if the settlers were there
	main.ui.update_toolbar()
	main.sim.gold += 20000
	for r in ["4", "6", "7"]:
		main.sim.inventory[r] = 30
	var mountains: Array = main.sim.buildings.filter(func(b): return b.kind == "mountain")
	if mountains.is_empty():
		print("no mountain")
		return
	mountains.sort_custom(func(a, b): return Vector2(a.origin - wh.origin).length() < Vector2(b.origin - wh.origin).length())
	var mountain: Dictionary = mountains[0]
	print("mountain at ", mountain.origin, " with ", mountain.inv)
	var target := Vector2(mountain.origin) + Vector2(2, 2)
	for i in 8:  # storage tents towards the mountain until the mine fits
		if main.can_build("mine", mountain.origin):
			break
		var best = null
		for c in main.sim.area:
			if main.can_build("storagetent", c) and (best == null or
					Vector2(c).distance_to(target) < Vector2(best).distance_to(target)):
				best = c
		if best == null:
			break
		main.sim.pay(main.world.buildings.storagetent.costs)
		main._place("storagetent", best)
		print("storage tent at ", best, ", trail ", connect_by_trail(main.occupied[best], wh))
	if not main.can_build("mine", mountain.origin):
		print("the mine does not fit")
		return
	main.sim.pay(main.world.buildings.mine.costs)
	main._place("mine", mountain.origin, main.placing_rotation("mine", mountain.origin))
	var mine: Dictionary = main.occupied[mountain.origin]
	print("mine at ", mine.origin, " with ", mine.inv, ", trail ", connect_by_trail(mine, wh), " storage limit ", main.sim.storage_limit)
	for kind in ["charcoalburner", "smeltery", "toolmaker"]:
		var spot = nearest_spot(kind, mine.origin + Vector2i(2, 2), 4)
		if spot == null:
			print("no spot for ", kind)
			continue
		main.sim.pay(main.world.buildings[kind].costs)
		main._place(kind, spot)
		print(kind, " at ", spot, ", trail ", connect_by_trail(main.occupied[spot], wh))


## Citizens' bricks from stone: storage tents out to the nearest stone deposit, a stone pit
## on it and a stonemason next to it.
func autotest_stone(wh: Dictionary) -> void:
	main.sim.settler_level = 3  # as if the citizens were there
	main.ui.update_toolbar()
	main.sim.gold += 20000
	for r in ["4", "6", "7"]:
		main.sim.inventory[r] = 30
	var deposits: Array = main.sim.buildings.filter(func(b): return b.kind == "stonedeposit")
	if deposits.is_empty():
		print("no stone deposit")
		return
	deposits.sort_custom(func(a, b): return Vector2(a.origin - wh.origin).length() < Vector2(b.origin - wh.origin).length())
	var dep: Dictionary = deposits[0]
	print("stone deposit at ", dep.origin, " with ", dep.inv)
	var target := Vector2(dep.origin) + Vector2(1.5, 1.5)
	for i in 8:  # storage tents towards the deposit until the pit fits
		if main.can_build("stonepit", dep.origin):
			break
		var best = null
		for c in main.sim.area:
			if main.can_build("storagetent", c) and (best == null or
					Vector2(c).distance_to(target) < Vector2(best).distance_to(target)):
				best = c
		if best == null:
			break
		main.sim.pay(main.world.buildings.storagetent.costs)
		main._place("storagetent", best)
		print("storage tent at ", best, ", trail ", connect_by_trail(main.occupied[best], wh))
	if not main.can_build("stonepit", dep.origin):
		print("the stone pit does not fit")
		return
	main.sim.pay(main.world.buildings.stonepit.costs)
	main._place("stonepit", dep.origin, main.placing_rotation("stonepit", dep.origin))
	var pit: Dictionary = main.occupied[dep.origin]
	print("stone pit at ", pit.origin, " with ", pit.inv, ", trail ", connect_by_trail(pit, wh))
	var spot = nearest_spot("stonemason", pit.origin + Vector2i(1, 1), 4)
	if spot == null:
		print("no spot for the stonemason")
		return
	main.sim.pay(main.world.buildings.stonemason.costs)
	main._place("stonemason", spot)
	print("stonemason at ", spot, ", trail ", connect_by_trail(main.occupied[spot], wh))


## --settled --merchants[=SECS]: a citizens' quarter by the warehouse (main square, four stone
## houses full of people, pavilion, school, tavern, public bath) whose goods are kept in stock:
## its houses should move up to the merchants. Prints tier and happiness every 30 s; quits
## (headless) after SECS (default 900).
## Whether it passed: every house became a merchants' house (the program's exit code, headless).
## --oldvillages: every AI village is made one from before the merchants (no bath planned or
## built) with a house on every house spot, its plan loaded again (the migration of an old
## save), then the game runs on; prints the baths planned and built per settlement.
func old_villages_test(seconds: int) -> void:
	var sims = main.sim
	main.saves.loaded_version = 1  # as if it were read from a save from before the merchants
	for ai in main.ais:
		for sm in ai.settlement_managers:
			var vb = sm.village_builder
			for c in vb.plan.keys():
				if vb.plan[c][0] == "public_bath":
					vb.plan[c][0] = "residence"
					var o = main.occupied.get(c)
					if o != null and o.kind == "publicbath":
						main._tear_down(o)
			var filled := 0
			for c in vb.plan.keys():
				if vb.plan[c][0] == "residence" and main.occupied.get(c) == null:
					if main.can_build("tent", c, 45, false, ai.player.id):
						main._place("tent", c, 45, "", ai.player.id)
						filled += 1
			var free: int = vb.plan.keys().filter(func(c): return vb.plan[c][0] == "residence" and main.occupied.get(c) == null).size()
			vb.load_state(vb.save_state())
			print("old village %s/%d: %d houses added, %d house spots still free, baths planned after loading: %d" % [
				ai.player.id, sm.land_manager.island, filled, free, _baths(vb)[0]])
	for i in seconds * sims.TICKS_PER_SECOND:
		sims.step()
	for ai in main.ais:
		for sm in ai.settlement_managers:
			var b := _baths(sm.village_builder)
			var houses: int = main.objects.filter(func(o): return o.kind == "tent" and sims.building_owner(o) == ai.player.id \
					and sims.settlement_of(o) == sm.settlement).size()
			print("after %d s %s/%d: baths planned %d, built %d; houses %d, tier %d" % [seconds, ai.player.id,
				sm.land_manager.island, b[0], b[1], houses, int(sims.owner_of(sm.settlement).settler_level)])


func _baths(vb) -> Array:
	var planned := 0
	var built := 0
	for c in vb.plan:
		if vb.plan[c][0] == "public_bath":
			planned += 1
			var o = main.occupied.get(c)
			if o != null and o.kind == "publicbath":
				built += 1
	return [planned, built]


const MERCHANT_HOUSES := 4
var merchants_passed := false  # --merchants: all its houses became merchants


func merchants_test(seconds: int) -> bool:
	var warehouses: Array = main.sim.buildings.filter(func(b): return b.kind == "warehouse")
	if warehouses.is_empty():
		printerr("merchants test: no warehouse (start it with --settled)")
		return false
	var wh: Dictionary = warehouses[0]
	main.sim.settler_level = 3  # as if the citizens were there
	main.sim.tier_houses = []  # one quarter: the merchants open without a town of citizens
	main.ui.update_toolbar()
	main.sim.gold += 50000
	# food, textile, boards, tools, bricks, liquor, salt, tobacco products, meat, beer, bread (--nobeer,
	# --nobread: without, so that no house rises)
	var stock := func():
		for r in ["5", "3", "4", "6", "7", "22", "%d" % SALT, "%d" % TOBACCO_PRODUCTS, "151"] + ([] if "--nobeer" in OS.get_cmdline_user_args() else ["91"]) \
				+ ([] if "--nobread" in OS.get_cmdline_user_args() else ["152"]):
			main.sim.inventory[r] = maxi(int(main.sim.inventory.get(r, 0)), 40)
	stock.call()
	var sq = nearest_spot("mainsquare", wh.origin, 5)
	if sq == null:
		printerr("merchants test: no room for a main square by the warehouse")
		return false
	main.sim.pay(main.world.buildings.mainsquare.costs)
	main._place("mainsquare", sq)
	print("main square at ", sq, ", trail ", connect_by_trail(main.occupied[sq], wh))
	var houses := []
	for c in [Vector2i(-2, 0), Vector2i(6, 0), Vector2i(0, -2), Vector2i(0, 6), Vector2i(2, -2), Vector2i(2, 6),
			Vector2i(-2, 2), Vector2i(6, 2)]:
		if houses.size() < MERCHANT_HOUSES and main.can_build("tent", sq + c):
			main.sim.pay(main.world.buildings.tent.costs)
			main._place("tent", sq + c)
			var b: Dictionary = main.occupied[sq + c]
			main.sim._set_level(b, 3)
			b.inhabitants = main.sim.inhabitants_max(b)
			houses.append(b)
	for kind in ["pavilion", "villageschool", "tavern", "publicbath"]:
		var at = nearest_spot(kind, sq + Vector2i(2, 2), 4)
		if at == null:
			print("no spot for ", kind)
			continue
		main.sim.pay(main.world.buildings[kind].costs)
		main._place(kind, at)
		print(kind, " at ", at, ", trail ", connect_by_trail(main.occupied[at], wh))
	print("houses ", houses.map(func(b): return b.origin))
	if houses.size() < MERCHANT_HOUSES:  # a test with fewer houses would pass on less
		printerr("merchants test: only %d of %d houses could be placed by the main square" % [houses.size(), MERCHANT_HOUSES])
		return false
	for i in seconds * main.sim.TICKS_PER_SECOND:
		main.sim.step()
		if i % main.sim.TICKS_PER_SECOND == 0:
			stock.call()
		if i % (30 * main.sim.TICKS_PER_SECOND) == 0 or i == seconds * main.sim.TICKS_PER_SECOND - 1:
			print("t=", i / main.sim.TICKS_PER_SECOND, "s tier ", main.sim.settler_level, " houses ",
					houses.map(func(b): return "L%d h%d p%d %s" % [b.level, main.sim.happiness(b), b.inhabitants, b.get("extra", {})]))
	var merchants := houses.filter(func(b): return b.level == 4).size()
	print("merchants: %d of %d houses, player tier %d" % [merchants, houses.size(), main.sim.settler_level])
	if merchants > 0:
		main.camera.position = main.to_screen(Vector2(houses.filter(func(b): return b.level == 4)[0].origin))
	return merchants == MERCHANT_HOUSES


## The citizens' farm chains: fields around a farm, then what makes the end product.
const CHAINS := {
	"bread": {"fields": ["cornfield", "cornfield"], "makers": ["windmill", "bakery"], "goods": ["44", "152"]},
	"wine": {"fields": ["vineyard", "vineyard"], "makers": ["winery"], "goods": ["58", "22"]},
	"pastry": {"fields": ["cocoafield", "alvearies"], "makers": ["pastryshop"], "goods": ["54", "18", "55", "56"]},
	"beer": {"fields": ["hopfield"], "makers": ["brewery"], "goods": ["90", "91"]},
}


## A farm (each chain further from the warehouse), its fields and the makers next to it.
func autotest_chain(wh: Dictionary, chain: String, index: int) -> void:
	var c: Dictionary = CHAINS[chain]
	main.sim.settler_level = 3  # as if the citizens were there
	main.ui.update_toolbar()
	main.sim.gold += 5000
	for r in ["4", "6", "7"]:
		main.sim.inventory[r] = maxi(int(main.sim.inventory.get(r, 0)), 25)
	var dirs := [Vector2i(-9, 0), Vector2i(9, 0), Vector2i(0, -9), Vector2i(0, 9)]
	var farm_at = nearest_spot("farm", wh.origin + dirs[index % 4], 0)
	if farm_at == null:
		print(chain, ": no spot for the farm")
		return
	main.sim.pay(main.world.buildings.farm.costs)
	main._place("farm", farm_at)
	var farm: Dictionary = main.occupied[farm_at]
	print(chain, ": farm at ", farm_at, ", trail ", connect_by_trail(farm, wh))
	var todo: Array = c.fields.duplicate()
	for dx in range(-6, 7):
		for dy in range(-6, 7):
			var o: Vector2i = farm_at + Vector2i(dx, dy)
			if not todo.is_empty() and main.can_build(todo[0], o) and \
					main.sim.rects_distance2({"kind": todo[0], "origin": o}, farm) <= 9:
				main.sim.pay(main.world.buildings[todo[0]].costs)
				main._place(todo[0], o)
				print(chain, ": ", todo.pop_front(), " at ", o)
	for k in c.makers:
		var at = nearest_spot(k, farm_at + Vector2i(1, 1), 3)
		if at == null:
			print(chain, ": no spot for ", k)
			continue
		main.sim.pay(main.world.buildings[k].costs)
		main._place(k, at)
		print(chain, ": ", k, " at ", at, ", trail ", connect_by_trail(main.occupied[at], wh))


## Settlers' get-together: a farm with two sugar fields, a distillery, a tavern by the main square.
func autotest_tavern(wh: Dictionary) -> void:
	main.sim.settler_level = 2  # as if the settlers were there
	main.ui.update_toolbar()
	main.sim.inventory["4"] = 30
	main.sim.inventory["6"] = 30
	main.sim.inventory["7"] = 30
	var farm_at = nearest_spot("farm", wh.origin + Vector2i(-8, 0), 0)
	main.sim.pay(main.world.buildings.farm.costs)
	main._place("farm", farm_at)
	var farm: Dictionary = main.occupied[farm_at]
	print("farm at ", farm_at, ", trail ", connect_by_trail(farm, wh))
	var placed := 0
	for dx in range(-6, 7):
		for dy in range(-6, 7):
			var o: Vector2i = farm_at + Vector2i(dx, dy)
			if placed < 2 and main.can_build("sugarfield", o) and \
					main.sim.rects_distance2({"kind": "sugarfield", "origin": o}, farm) <= 9:
				main.sim.pay(main.world.buildings.sugarfield.costs)
				main._place("sugarfield", o)
				print("sugar field at ", o)
				placed += 1
	var still_at = nearest_spot("distillery", farm_at + Vector2i(0, 5), 0)
	main.sim.pay(main.world.buildings.distillery.costs)
	main._place("distillery", still_at)
	print("distillery at ", still_at, ", trail ", connect_by_trail(main.occupied[still_at], wh))
	var squares: Array = main.sim.buildings.filter(func(b): return b.kind == "mainsquare")
	var near: Vector2i = squares[0].origin if not squares.is_empty() else wh.origin
	var tavern_at = nearest_spot("tavern", near, 0)
	main.sim.pay(main.world.buildings.tavern.costs)
	main._place("tavern", tavern_at)
	print("tavern at ", tavern_at, ", trail ", connect_by_trail(main.occupied[tavern_at], wh))


## A fire station by the main square (only plain --fire) and a fire in the tent next to the
## square; --fire=spread (no station) lets it catch every residence it reaches at the first try.
func autotest_fire(wh: Dictionary) -> void:
	main.sim.settler_level = maxi(main.sim.settler_level, 1)  # pioneers: the station is unlocked
	main.ui.update_toolbar()
	for r in ["4", "6", "7"]:
		main.sim.inventory[r] = maxi(int(main.sim.inventory.get(r, 0)), 10)
	var square: Dictionary = main.sim.buildings.filter(func(b): return b.kind == "mainsquare")[0]
	if args_fire == "":
		var at = nearest_spot("fireservice", square.origin, 4)
		main.sim.pay(main.world.buildings.fireservice.costs)
		main._place("fireservice", at)
		print("fire station at ", at, ", trail ", connect_by_trail(main.occupied[at], square))
	if args_fire == "spread":
		main.sim.disasters.spread_override = 1.0
	var tents: Array = main.sim.disasters.residences().filter(func(b): return b.connected)
	tents.sort_custom(func(a, b): return main.sim.rects_distance2(a, square) < main.sim.rects_distance2(b, square))
	main.sim.disasters.breakout(main.sim.disasters.FIRE, tents[0])
	print("fire in the tent at ", tents[0].origin, ", ", tents.size(), " connected residences")


## Black death in the tent next to the main square, all houses full; a doctor by the square
## with 8 medical herbs (not with =nodoctor; =herbs: a farm and two herbaries instead).
## T on, then a tree planted near the warehouse: see-through at once; T off: every tree solid.
func autotest_translucency(wh: Dictionary) -> void:
	main.toggle_translucency()
	var old_trees: Array = main.objects.filter(func(o): return o.kind == "tree")
	main.sim.gold += 1000
	main._plant_trees(wh.origin + Vector2i(-8, -8), wh.origin + Vector2i(8, 8))
	var new_trees: Array = main.objects.filter(func(o): return o.kind == "tree" and not old_trees.has(o))
	var clear: bool = not new_trees.is_empty() and new_trees.all(func(o): return o.sprite.modulate.a < 1.0)
	print("translucency: %d old trees, %d planted, all planted see-through %s (%s)" % [old_trees.size(),
		new_trees.size(), clear, "OK" if clear else "FAIL"])
	main.toggle_translucency()
	var solid: bool = main.objects.all(func(o): return o.kind != "tree" or o.sprite.modulate.a == 1.0)
	print("translucency off: all trees solid %s (%s)" % [solid, "OK" if solid else "FAIL"])


func autotest_plague(wh: Dictionary) -> void:
	main.sim.settler_level = maxi(main.sim.settler_level, 2)
	main.ui.update_toolbar()
	for r in ["4", "6", "7"]:
		main.sim.inventory[r] = maxi(int(main.sim.inventory.get(r, 0)), 20)
	main.sim.gold += 5000
	var square: Dictionary = main.sim.buildings.filter(func(b): return b.kind == "mainsquare")[0]
	if args_plague != "nodoctor":
		var at = nearest_spot("doctor", square.origin, 4)
		main.sim.pay(main.world.buildings.doctor.costs)
		main._place("doctor", at)
		var doctor: Dictionary = main.occupied[at]
		print("doctor at ", at, ", trail ", connect_by_trail(doctor, square))
		if args_plague == "herbs":
			var farm_at = nearest_spot("farm", doctor.origin + Vector2i(0, 6), 2)
			main.sim.pay(main.world.buildings.farm.costs)
			main._place("farm", farm_at)
			var farm: Dictionary = main.occupied[farm_at]
			print("farm at ", farm_at, ", trail ", connect_by_trail(farm, square))
			var placed := 0
			for dx in range(-6, 7):
				for dy in range(-6, 7):
					var o: Vector2i = farm_at + Vector2i(dx, dy)
					if placed < 2 and main.can_build("herbary", o) and \
							main.sim.rects_distance2({"kind": "herbary", "origin": o}, farm) <= 9:
						main.sim.pay(main.world.buildings.herbary.costs)
						main._place("herbary", o)
						print("herbary at ", o)
						placed += 1
		else:
			doctor.inv["38"] = 8  # RES.MEDICAL_HERBS
	var tents: Array = main.sim.disasters.residences().filter(func(b): return b.connected)
	for t in main.sim.disasters.residences():
		t.inhabitants = main.sim.inhabitants_max(t)
	tents.sort_custom(func(a, b): return main.sim.rects_distance2(a, square) < main.sim.rects_distance2(b, square))
	main.sim.disasters.breakout(main.sim.disasters.BLACK_DEATH, tents[0])
	print("black death in the tent at ", tents[0].origin, ", people ", main.sim.inhabitants())


func report_fire() -> void:
	var d = main.sim.disasters
	var stations: Array = main.sim.buildings.filter(func(b): return b.kind in ["fireservice", "doctor"])
	var now := "affected %s ruins %d people %d station %s units out %d active %s" % [
		d.active.affected.map(func(b): return b.origin) if d.active != null else [],
		main.objects.filter(func(o): return o.kind == "ruin").size(), main.sim.inhabitants(),
		stations.map(func(b): return b.inv),
		main.sim.units.filter(func(u): return u.type == "DisasterRecoveryCollector" and u.job != null).size(),
		d.active != null]
	if now != fire_seen:
		fire_seen = now
		print("   t=%.1fs fire: %s" % [main.sim.tick / 16.0, now])


## A lookout at the settlement's edge (the area must grow), then a farm with a cattle run, a
## pigsty and a spice field, a butchery and a blender.
func autotest_meat(wh: Dictionary) -> void:
	main.sim.settler_level = 2
	main.ui.update_toolbar()
	main.sim.gold += 10000
	for r in ["4", "6", "7"]:
		main.sim.inventory[r] = maxi(int(main.sim.inventory.get(r, 0)), 30)
	var before: int = main.sim.area.size()
	var edge = null
	for c in main.sim.area:
		if main.can_build("lookout", c) and (edge == null or
				Vector2(c - wh.origin).length() > Vector2(edge - wh.origin).length()):
			edge = c
	main.sim.pay(main.world.buildings.lookout.costs)
	main._place("lookout", edge)
	print("lookout at ", edge, ", settlement ", before, " -> ", main.sim.area.size(), " tiles")
	var farm_at = nearest_spot("farm", wh.origin + Vector2i(-8, 0), 0)
	main.sim.pay(main.world.buildings.farm.costs)
	main._place("farm", farm_at)
	var farm: Dictionary = main.occupied[farm_at]
	print("farm at ", farm_at, ", trail ", connect_by_trail(farm, wh))
	for kind in ["cattlerun", "pigsty", "spicefield"]:
		var done := false
		for dx in range(-6, 7):
			for dy in range(-6, 7):
				var o: Vector2i = farm_at + Vector2i(dx, dy)
				if not done and main.can_build(kind, o) and \
						main.sim.rects_distance2({"kind": kind, "origin": o}, farm) <= 9:
					main.sim.pay(main.world.buildings[kind].costs)
					main._place(kind, o)
					print(kind, " at ", o)
					done = true
	for kind in ["butchery", "blender"]:
		var at = nearest_spot(kind, farm_at + Vector2i(0, 5), 0)
		main.sim.pay(main.world.buildings[kind].costs)
		main._place(kind, at)
		print(kind, " at ", at, ", trail ", connect_by_trail(main.occupied[at], wh))


## Settlers' tobacco: a farm with two tobacco fields, a tobacconist.
func autotest_tobacco(wh: Dictionary) -> void:
	main.sim.settler_level = 2  # as if the settlers were there
	main.ui.update_toolbar()
	main.sim.inventory["4"] = 30
	main.sim.inventory["7"] = 30
	var farm_at = nearest_spot("farm", wh.origin + Vector2i(-8, 0), 0)
	main.sim.pay(main.world.buildings.farm.costs)
	main._place("farm", farm_at)
	var farm: Dictionary = main.occupied[farm_at]
	print("farm at ", farm_at, ", trail ", connect_by_trail(farm, wh))
	var placed := 0
	for dx in range(-6, 7):
		for dy in range(-6, 7):
			var o: Vector2i = farm_at + Vector2i(dx, dy)
			if placed < 2 and main.can_build("tobaccofield", o) and \
					main.sim.rects_distance2({"kind": "tobaccofield", "origin": o}, farm) <= 9:
				main.sim.pay(main.world.buildings.tobaccofield.costs)
				main._place("tobaccofield", o)
				print("tobacco field at ", o)
				placed += 1
	var shop_at = nearest_spot("tobacconist", farm_at + Vector2i(0, 5), 0)
	main.sim.pay(main.world.buildings.tobacconist.costs)
	main._place("tobacconist", shop_at)
	print("tobacconist at ", shop_at, ", trail ", connect_by_trail(main.occupied[shop_at], wh))


func autotest_textile(wh: Dictionary) -> void:
	main.sim.settler_level = 1  # as if the pioneers were there
	main.ui.update_toolbar()
	main.sim.inventory["4"] = 30
	main.sim.message.connect(func(id, point, _values):
		if id == "FIELD_NEEDS_FARM":
			print("   message ", id, " at ", point))
	var farm_at = nearest_spot("farm", wh.origin + Vector2i(-8, 0), 0)
	main.sim.pay(main.world.buildings.farm.costs)
	main._place("farm", farm_at)
	var farm: Dictionary = main.occupied[farm_at]
	print("farm at ", farm_at, ", trail ", connect_by_trail(farm, wh))
	var placed := 0
	for dx in range(-6, 7):
		for dy in range(-6, 7):
			var o: Vector2i = farm_at + Vector2i(dx, dy)
			if placed < 2 and main.can_build("pasture", o) and \
					main.sim.rects_distance2({"kind": "pasture", "origin": o}, farm) <= 9:
				main.sim.pay(main.world.buildings.pasture.costs)
				main._place("pasture", o)
				print("pasture at ", o)
				placed += 1
	for dx in range(-6, 7):  # a potato field too: food from the farm
		for dy in range(-6, 7):
			var o: Vector2i = farm_at + Vector2i(dx, dy)
			if placed < 3 and main.can_build("potatofield", o) and \
					main.sim.rects_distance2({"kind": "potatofield", "origin": o}, farm) <= 9:
				main.sim.pay(main.world.buildings.potatofield.costs)
				main._place("potatofield", o)
				print("potato field at ", o)
				placed += 1
	var lone = nearest_spot("pasture", farm_at + Vector2i(14, 14))  # no farm reaches it
	if lone != null:
		main.sim.pay(main.world.buildings.pasture.costs)
		main._place("pasture", lone)
		print("lone pasture at ", lone)
	var weaver_at = nearest_spot("weaver", farm_at + Vector2i(0, 5), 0)
	main.sim.pay(main.world.buildings.weaver.costs)
	main._place("weaver", weaver_at)
	print("weaver at ", weaver_at, ", trail ", connect_by_trail(main.occupied[weaver_at], wh))


func autotest_clay(wh: Dictionary) -> void:
	main.sim.settler_level = 1  # as if the pioneers were there
	main.ui.update_toolbar()
	main.sim.inventory["4"] = 30
	var deps: Array = main.sim.buildings.filter(func(b): return b.kind == "claydeposit")
	print("clay deposits: ", deps.map(func(b): return [b.origin, b.inv]))
	deps.sort_custom(func(a, b): return Vector2(a.origin - wh.origin).length() < Vector2(b.origin - wh.origin).length())
	for dep in deps:
		if main.can_build("claypit", dep.origin):
			var origin: Vector2i = dep.origin
			main.sim.pay(main.world.buildings.claypit.costs)
			main._place("claypit", origin)
			var pit: Dictionary = main.occupied[origin]
			if args_clay_left >= 0:  # --clay-left=N: a nearly empty deposit (MINE_EMPTY)
				pit.inv["20"] = args_clay_left
				main.sim.message.connect(func(id, point, _v):
					if id == "MINE_EMPTY":
						print("   message ", id, " at ", point, " tick ", main.sim.tick))
			print("clay pit at ", origin, " with ", pit.inv)
			var spot = nearest_spot("brickyard", origin + Vector2i(4, 0), 0)
			main.sim.pay(main.world.buildings.brickyard.costs)
			main._place("brickyard", spot)
			print("brickyard at ", spot, ", trail ", connect_by_trail(main.occupied[spot], wh))
			return
	print("no clay deposit in the settlement")


func boat_reaches_fish(origin: Vector2i) -> bool:
	var probe := {"kind": "fisherman", "origin": origin}
	var unit := {"type": "Fisher"}
	for f in main.sim.buildings:
		if f.kind == "fishdeposit" and main.sim.rects_distance2(probe, f) <= 256:
			if not main.sim.find_path(unit, probe, f).is_empty():
				return true
	return false


func summary() -> String:
	var tents: Array = main.sim.buildings.filter(func(b): return b.kind == "tent")
	return "tick %d gold %d storage %s people %d settlers %s units %d ships %s roads %d objects %d" % [
		main.sim.tick, main.sim.gold, main.sim.inventory, main.sim.inhabitants(),
		tents.map(func(b): return "%d/L%d/%d" % [main.sim.happiness(b), b.level, b.inhabitants]),
		main.sim.units.size(), main.sim.ships.map(func(sh): return sh.inv), main.roads.size(), main.objects.size()]


## One frame with the game paused: nodes freed with queue_free go only at a frame's end, so a
## long headless run that steps the sim in a loop lets one pass each game minute.
func _paused_frame() -> void:
	var rate: int = main.tick_rate
	main.tick_rate = 0
	await main.get_tree().process_frame
	main.tick_rate = rate


func report(seconds: int) -> void:
	print("now: ", summary())
	main.sim.diplomacy_changed.connect(func(old_state, new_state, a, b):
		print("diplomacy t=%d s %s - %s: %s -> %s" % [main.sim.tick / 16, a, b, old_state, new_state]))
	main.sim.measure_calls = args_simprof
	main.sim.call_costs.clear()
	for i in seconds * main.sim.TICKS_PER_SECOND:
		main.sim.step()
		if (i + 1) % (60 * main.sim.TICKS_PER_SECOND) == 0:
			await _paused_frame()  # as in --run
		if aitrace > 0 and main.sim.tick % (aitrace * main.sim.TICKS_PER_SECOND) == 0:
			for ai in main.ais:
				print(ai_trace(ai))
				if ai.why_trace:
					print(ai_why(ai))
				var flow: Dictionary = main.sim.gold_flow.get(str(ai.player.id), {})
				var keys := flow.keys()
				keys.sort_custom(func(a, b): return absi(flow[a]) > absi(flow[b]))
				print("goldflow %s %s" % [ai.player.id, ", ".join(keys.map(func(k): return "%s %d" % [k, flow[k]]))])
				main.sim.gold_flow.erase(str(ai.player.id))
	print("after ", seconds, " s: ", summary())
	if args_reportsave != "":  # --reportsave=PATH: the game after the report (to compare versions)
		main.saves.save_game(args_reportsave)
	var off: Array = main.sim.of_kind("storagetent").filter(func(b): return main.sim.storage_warned(b))
	if not off.is_empty():
		print("storages without a road to the warehouse: ", off.map(func(b): return b.origin))
	if args_simprof:  # --simprof: what each kind of the simulation's calls cost in all
		var costs: Dictionary = main.sim.call_costs
		var names := costs.keys()
		names.sort_custom(func(x, y): return costs[x][1] > costs[y][1])
		for k in names:
			print("simprof %-34s calls %6d total %8.1f ms avg %7.3f ms max %7.2f ms %s" % [k, costs[k][0], costs[k][1] / 1000.0,
				costs[k][1] / 1000.0 / costs[k][0], costs[k][2] / 1000.0, costs[k][3]])
	for k in main.sim.path_profile:  # what the ships' path searches cost
		var e: Array = main.sim.path_profile[k]
		print("pathprof %-12s calls %5d avg %7.2f ms max %7.2f ms" % [k, e[0], e[1] / 1000.0 / e[0], e[2] / 1000.0])
	if not main.ais.is_empty():
		print("ai: ", ai_summary())
		for ai in main.ais:  # how many houses share a church, school, tavern, bath; how happy they are
			var id := str(ai.player.id)
			var n := {}
			for kind in ["tent", "pavilion", "villageschool", "tavern", "publicbath"]:
				n[kind] = main.sim.of_kind(kind).filter(func(b): return main.sim.building_owner(b) == id)
			var happy := 0.0
			for b in n.tent:
				happy += main.sim.happiness(b)
			print("services %s: houses %d (happiness %.0f) pavilions %d schools %d taverns %d baths %d" % [id, n.tent.size(),
				happy / maxi(1, n.tent.size()), n.pavilion.size(), n.villageschool.size(), n.tavern.size(), n.publicbath.size()])
		print("navy: %s" % [main.ais.map(func(ai): return "%s wants %d has %d building %d need %s alarmed %s cannons %s" % [ai.player.id,
			ai.navy_planner.wanted, ai.navy_planner.warships().size(), ai.num_combat_ships_being_built(),
			ai.need_more_combat_ships, ai.navy_planner.alarmed(), ai.settlement_managers.map(func(sm): return int(sm.settlement.inventory.get("40", 0)))])])
		print("diplomacy: profiles %s allies %s enemies %s" % [main.ais.map(func(ai): return "%s=%s" % [ai.player.id,
			ai.strategy.profile]), main.sim.allies.keys(), main.sim.enemies.keys()])
		for ai in main.ais:  # what the AI's ticks cost: calls, average and longest in ms
			var keys: Array = ai.profile.keys()
			keys.sort_custom(func(a, b): return ai.profile[a][1] > ai.profile[b][1])
			for k in keys:
				var e: Array = ai.profile[k]
				print("aiprof %-34s calls %5d avg %7.2f ms max %7.2f ms" % [k, e[0], e[1] / 1000.0 / e[0], e[2] / 1000.0])


## One line of --aitrace: minute, gold, balance, people by tier and the stock of food,
## textile, tools, boards and bricks of the AI's first settlement, and how many buildings it has.
func ai_trace(ai) -> String:
	var people := {}
	var n := 0
	for b in main.sim.buildings:
		if main.sim.building_owner(b) == str(ai.player.id):
			n += 1
			if b.kind == "tent":
				people[b.level] = int(people.get(b.level, 0)) + int(b.get("inhabitants", 0))
	var inv := {}
	var limit := 0
	for st in main.sim.settlements:
		if st.owner == ai.player.id:
			inv = st.inventory
			limit = int(st.limit)
			break
	var free: Array = ai.settlement_managers.map(func(sm): return "%d%s" % [int(sm.production.count_available_squares(3, 30)[1]),
			"F" if sm.land_manager.feeder_island else ""])  # F: a feeder island
	# upgrades: the first settlement's permissions per tier, and why its houses below the top do not rise
	var why := {}
	var perms := []
	if not ai.settlement_managers.is_empty():
		var st0: Dictionary = ai.settlement_managers[0].settlement
		perms = st0.perms.map(func(p): return 1 if p else 0)
		for b in main.sim.of_kind("tent"):
			if not is_same(main.sim.settlement_of(b), st0) or int(b.level) >= main.sim.level_max:
				continue
			var k := "ok"
			if not (st0.perms[b.level] or b.get("manual_upgrade", false)):
				k = "perm"
			elif main.sim.happiness(b) <= main.sim._balance("happiness_level_up_requirement"):
				k = "happy"
			elif b.inhabitants < main.sim.inhabitants_min(b):
				k = "inhab"
			elif not main.sim.needs_met(b):
				k = "needs"
			elif not main.sim.tier_open(b):
				k = "tier"
			why[k] = int(why.get(k, 0)) + 1
	return "aitrace %s (%s) min %3d gold %6d balance %5d mode %s people %s buildings %d limit %d food %s textile %s tools %s boards %s bricks %s settlements %d free %s feeder %s missions %s upgrades %s %s" % [
		ai.player.id, ai.personality, main.sim.tick / 960, int(ai.player.gold), ai.difficulty.ai_balance(), ai.difficulty.mode,
		people, n, limit, inv.get("5", 0), inv.get("3", 0), inv.get("6", 0), inv.get("4", 0), inv.get("7", 0),
		ai.settlement_managers.size(), free, ai.need_feeder_island, ai.missions.map(func(m): return m.type), perms, why]


## One line of --aiwhy: per settlement the houses still to build, whether the village found
## no room to grow, whether it may supply a new one; whether the AI wants another village;
## why the founder did not found since the last line (AI ticks per reason); and per island
## [ours, flat free land, value, clay, iron].
func ai_why(ai) -> String:
	var villages: Array = ai.settlement_managers.map(func(sm): return "island %d%s: %d houses, %d to build, grown out %s, may supply %s" % [
		sm.land_manager.island, " (feeder)" if sm.land_manager.feeder_island else "", sm.count_buildings("tent"),
		sm.village_builder.tent_queue.size(), sm.village_builder.grown_out, sm.can_provide_resources()])
	var islands := []
	for i in main.islands.size():
		var e: Array = ai.evaluate_island(i)
		islands.append("%d%s %d/%d%s%s" % [i, "*" if ai.islands.has(i) else "", int(e[0]), int(e[1]),
			" clay" if e[2] else "", " iron" if e[3] else ""])
	var why: Dictionary = ai.why_found
	ai.why_found = {}
	return "aiwhy %s min %3d wants village %s founder %s villages [%s] islands (free/value) %s" % [ai.player.id,
		main.sim.tick / 960, ai.want_another_village(), why, "; ".join(villages), ", ".join(islands)]


func _kind_counts(st: Dictionary) -> Dictionary:
	var out := {}
	for b in main.sim.buildings:
		if is_same(main.sim.settlement_of(b), st) and b.kind not in ["tree", "fishdeposit"]:
			out[b.kind] = int(out.get(b.kind, 0)) + 1
	return out


## Each AI player: name, gold, settlements (name, island, storage), ships (cell, cargo), missions.
func ai_summary() -> String:
	var out := []
	for ai in main.ais:
		var sts: Array = main.sim.settlements.filter(func(st): return st.owner == ai.player.id)
		var levels := {}
		for b in main.sim.buildings:
			if b.kind == "tent" and main.sim.building_owner(b) == ai.player.id:
				levels[b.level] = int(levels.get(b.level, 0)) + 1
		out.append("%s level %d tents by tier %s taxes %s perms %s gold %d settlements %s ships %s missions %s" % [ai.player.name,
			ai.player.settler_level, levels, sts.map(func(st): return st.tax), sts.map(func(st): return st.perms), ai.player.gold,
			sts.map(func(st): return "%s@%d%s %s %s roads %d people %d" % [st.name, st.island,
				" feeder" if ai.islands.has(int(st.island)) and ai.islands[int(st.island)].feeder_island else "", st.inventory,
				_kind_counts(st), main.roads.keys().filter(func(p): return st.area.has(p)).size(),
				main.sim.inhabitants(st)]),
			ai.own_ships().map(func(sh): return "%s %s" % [main.sim.ship_cell(sh), sh.inv]),
			ai.missions.map(_mission_summary)])
	return " | ".join(out)


func _mission_summary(m: Dictionary) -> String:
	if m.type in ["domestic_trade", "special_domestic_trade"]:
		return m.type + " island %d -> %d (%s)" % [m.source, m.dest, m.state]
	if m.type == "international_trade":
		return "international_trade island %d <-> settlement %d buy %s sell %s (%s)" % [m.source,
			m.settlement, m.bought, m.sold, m.state]
	return "%s island %d at %s" % [m.type, m.island, m.coords]


## Two frigates of the first AI player by its warehouse, a frigate of the player (or a
## pirate ship) 12 tiles away; at war (or peace); every 10 s who has what health and what
## the AI's warships are doing.
func navy_test(spec: String) -> void:
	var parts := spec.split(":")
	var seconds := int(parts[0])
	var kind := parts[1] if parts.size() > 1 else "war"
	var sim = main.sim
	var ai = main.ais[0]
	var w = null
	for x in sim.warehouses():
		if sim.building_owner(x) == ai.player.id:
			w = x
	if w == null:
		print("navytest: the AI has no warehouse yet")
		return
	var mine := []
	for i in (0 if kind.begins_with("shell") else 2):
		mine.append(sim.add_ship(sea_near(w.origin, 4 + i), {}, -1, {}, "FRIGATE", "", ai.player.id))
	var other: Dictionary
	if kind == "pirate":
		other = sim.combat.add_pirate(sea_near(w.origin, 14))
	else:
		other = sim.add_ship(sea_near(w.origin, 14), {}, -1, {}, "FRIGATE")
	if kind.ends_with("+cannons"):  # 10 cannons, 5000 gold and the tower's boards and tools
		kind = kind.trim_suffix("+cannons")
		ai.player.gold = maxi(int(ai.player.gold), 5000)
		var st = sim.settlement_of(w)
		st.inventory["40"] = 10
		st.inventory["4"] = maxi(int(st.inventory.get("4", 0)), 30)
		st.inventory["6"] = maxi(int(st.inventory.get("6", 0)), 10)
	if kind == "war" or kind == "shell":
		sim.set_diplomacy(ai.player.id, sim.LOCAL, "enemy")
	if kind == "shell":  # the player's frigate shells the AI's warehouse (AttackingTool on a building)
		sim.combat.user_attack(other, w)
	print("navytest %s profile %s ai frigates %s other %s at %s" % [kind, ai.strategy.profile,
		mine.map(func(s): return [s.id, sim.ship_cell(s)]), other.id, sim.ship_cell(other)])
	for t in seconds * sim.TICKS_PER_SECOND:
		sim.step()
		if t % (10 * sim.TICKS_PER_SECOND) == 0:
			if kind == "shell":
				print("  t=%ds frigate %s at %s target %s warehouse health %s" % [t / 16, other.id, sim.ship_cell(other),
					other.get("attack_target", "-"), w.get("health", "full")])
				continue
			print("  t=%ds ai %s other %s health %s missions %s" % [t / 16, mine.map(func(s): return "%d:%s hp %d target %s" % [s.id,
				sim.ship_cell(s), int(s.get("health", 0)), s.get("attack_target", "-")]) if true else [],
				other.id, int(other.get("health", 0)), ai.combat_manager.missions.map(func(m): return "%s %s combat %s ships %s" % [m.type,
				m.state, m.combat_phase, m.fleet.ships])])
		if other.get("removed", false) or not sim.ships.has(other) and not sim.combat.pirates.has(other):
			print("  t=%ds the other ship sank" % (t / 16))
			break
	print("navytest end ai %s missions %s diplomacy %s towers %s warehouse %s" % [mine.map(func(s): return int(s.get("health", 0)) if not s.get("removed", false) else -1),
		ai.combat_manager.missions.size(), sim.enemies.keys(), sim.of_kind("woodentower").filter(func(b): return sim.building_owner(b) == ai.player.id).map(func(b): return b.origin), w.origin])


## The start: sail to the nearest warehouse spot, build it from the ship, unload.
func pirate_watch(seconds: int) -> void:
	var p = main.sim.pirate
	print("pirate home ", p.home, " peace until ", p.peace_until / 16.0, " s")
	var events := []
	main.sim.combat.sunk.connect(func(sh): events.append("%s sunk at %.1f s" % [sh.name, main.sim.tick / 16.0]))
	for i in seconds * 16:
		main.sim.step()
		if i % 320 == 319:
			var line := "  t=%ds" % ((i + 1) / 16)
			for sh in main.sim.combat.pirates:
				var m = sh.get("mission")
				line += "  pirate %s %s %.0f hp %s%s" % [sh.name, main.sim.ship_cell(sh), float(sh.health),
						sh.get("pstate", "?"), "" if m == null else " (%s%s)" % [m.state, ", combat" if m.combat else ""]]
				if main.sim.combat.target_of(sh) != null:
					line += " -> " + str(main.sim.combat.target_of(sh).name)
			for sh in main.sim.ships:
				line += "  %s %s %.0f hp" % [sh.name, main.sim.ship_cell(sh), float(sh.get("health", 0))]
			print(line)
	print("events ", events, " chases ", p.chases.keys(), " spared ", p.spared)


## A free sea tile near p (at least `away` tiles from it).
func sea_near(p: Vector2i, away: int) -> Vector2i:
	for r in range(away, away + 20):
		for dx in range(-r, r + 1):
			for dy in [-r, r]:
				for c in [p + Vector2i(dx, dy), p + Vector2i(dy, dx)]:
					if main.sea_cells.has(c) and Vector2(c - p).length() >= away:
						return c
	return p


## duel: a frigate (HoldGroundStance) next to the player's huker, a pirate ship 14 tiles
## away doing nothing; the frigate attacks it by itself. hunt: the pirate ship attacks the
## huker. Prints the health every 5 s.
func combat_test(spec: String) -> void:
	var parts := spec.split(":")
	var kind := parts[0]
	var seconds := int(parts[1]) if parts.size() > 1 else 120
	var c = main.sim.combat
	var huker: Dictionary = main.sim.ships[0]
	var frigate = null
	var pirate: Dictionary
	if kind == "watch":  # a loaded game: the ships that are there
		var f: Array = main.sim.ships.filter(func(sh): return sh.unit == "FRIGATE")
		frigate = f[0] if not f.is_empty() else null
		pirate = c.pirates[0] if not c.pirates.is_empty() else {}
	if kind == "duel":
		frigate = main.sim.add_ship(sea_near(huker.cell, 3), {}, -1, {}, "FRIGATE")
	var open_sea = null  # cross: a place with open sea 20 tiles round, for the fight
	if kind in ["cross", "chase"]:
		var best_d := INF
		for cell in main.sea_cells:
			var d2: float = Vector2(cell - Vector2i(huker.cell)).length()
			if d2 >= best_d:
				continue
			var ok := true
			for o in [Vector2i(14, 0), Vector2i(-14, 0), Vector2i(0, 16), Vector2i(0, -16), Vector2i(10, 10),
					Vector2i(-10, 10), Vector2i(10, -10), Vector2i(-10, -10), Vector2i(0, 8), Vector2i(0, -8)]:
				if not main.sea_cells.has(cell + o):
					ok = false
					break
			if ok:
				best_d = d2
				open_sea = cell
		if open_sea == null:
			print("%s: no open sea on this map" % kind)
			return
		frigate = main.sim.add_ship(open_sea + Vector2i(-6, 0), {}, -1, {}, "FRIGATE")
		pirate = c.add_pirate(open_sea + Vector2i(6, 0))
		if kind == "chase":  # the tutorial's frigate (14 cannons) after a pirate below half health
			# chase:SECS:full:N: N cannons on the frigate (7 to 30; default 14)
			frigate.inv[c.CANNON] = clampi(int(parts[3]), 7, 30) - 7 if parts.size() > 3 else 7
			while c.equip(frigate):
				pass
			if not (parts.size() > 2 and parts[2] == "full"):  # chase:seconds:full: from full health
				pirate.health = 0.45 * float(pirate.health)
			c.attack(frigate, pirate)
			var fd: Dictionary = main.sim.ship_data(frigate)
			var pd: Dictionary = main.sim.ship_data(pirate)
			print("chase: frigate cannons %d, pirate cannons %d, velocity (ticks a tile) %s / %s, health max %s / %s, cannon %s" % [
					frigate.weapons.size(), pirate.weapons.size(), fd.velocity, pd.velocity, fd.maxhealth, pd.maxhealth,
					main.sim.world.weapons[c.CANNON]])
			frigate.stance_state = "user_attack"  # as the right-click order
	if kind == "tower":  # after --shiptest: a wooden tower on the coast, a pirate ship near it
		var wh2 = main.sim.warehouse()
		main.sim.settler_level = maxi(main.sim.settler_level, 1)  # pioneers: the tower is unlocked
		main.ui.update_toolbar()
		main.sim.inventory["4"] = 30  # boards for it
		var best = null
		for cell in main.sim.area:
			if main.can_build("woodentower", cell) and main.ships.ocean_near(cell, Vector2i(2, 2)) and \
					(best == null or Vector2(cell - wh2.origin).length() > Vector2(best - wh2.origin).length()):
				best = cell
		main.sim.pay(main.world.buildings.woodentower.costs)
		main._place("woodentower", best)
		print("tower at ", best, " set ", main.occupied[best].set, " weapons ", main.occupied[best].weapons)
		pirate = c.add_pirate(sea_near(best, 10))
	if kind == "shore":  # after --shiptest: a pirate ship off the warehouse shoots at the huker
		var wh = main.sim.warehouse()
		var tent_at = nearest_spot("storagetent", wh.origin, 3)
		if tent_at != null:
			main._place("storagetent", tent_at)
			print("storage tent at ", tent_at)
		pirate = c.add_pirate(sea_near(wh.origin + Vector2i(1, 1), 8))
		c.attack(pirate, huker)
		if tent_at != null and parts.size() > 2 and parts[2] == "down":  # :down: balls on the tent
			var tent: Dictionary = main.occupied[tent_at]
			for i in 6:
				c.on_impact(Vector2(tent.origin) + Vector2(0.5, 0.5), 200.0, "pirate")
			print("tent health ", tent.get("health"), " shot down ", tent.get("shot_down", false))
			main.sim.step()
			main.sim.step()
			print("rubble ", main.rubble.map(func(r): return r.origin), " tent removed ", tent.get("removed", false))
	if kind == "far":  # out of the frigate's stance radius: only an order starts the attack
		frigate = main.sim.add_ship(sea_near(huker.cell, 3), {}, -1, {}, "FRIGATE")
	if kind == "battery":  # after --shiptest: a pirate ship off the warehouse, the huker idle there
		var wh3 = main.sim.warehouse()
		pirate = c.add_pirate(sea_near(wh3.origin + Vector2i(1, 1), 6))
		print("huker at ", main.sim.ship_cell(huker), " (should stay: only enemy balls scare it)")
	if kind not in ["watch", "shore", "tower", "battery", "cross", "chase"]:
		pirate = c.add_pirate(sea_near(huker.cell, 24 if kind == "far" else 14))
	print("combat ", kind, ": huker ", huker.cell, " frigate ", frigate.cell if frigate != null else null,
			" pirate ", pirate.get("cell"), " ", pirate.get("name"), " health ", pirate.get("health"))
	if kind in ["hunt", "scare"]:
		c.attack(pirate, huker)
	var crosser = null  # cross: a duel, and a second huker sent right through it after 6 s
	var closest := [INF]
	if kind == "cross":
		crosser = main.sim.add_ship(open_sea + Vector2i(0, -16), {})
		var goal: Vector2i = open_sea + Vector2i(0, 16)
		c.attack(frigate, pirate)
		print("cross: huker 2 at ", crosser.cell, " to ", goal, " through ", open_sea)
		main.sim.add_call(func(): print("cross: sails ", main.sim.move_ship(crosser, goal)), 6 * 16)
	if kind == "scare":  # :scare: 8 s of shots, then the pirate sails far away
		var start: Vector2i = main.sim.ship_cell(huker)
		print("huker start ", start)
		main.sim.add_call(func():
			c.stop_attack(pirate)
			main.sim.move_ship(pirate, sea_near(start + Vector2i(-60, 60), 2)), 8 * 16)
	var sunk := []
	c.sunk.connect(func(sh): sunk.append([sh.name, main.sim.tick / 16.0]))
	var broadsides := {}  # ship name -> [broadsides, balls in the air after them]
	c.fired.connect(func(sh, _dest, _side):
		broadsides[sh.name] = int(broadsides.get(sh.name, 0)) + 1)
	for i in seconds * 16:
		main.sim.step()
		if crosser != null:
			for f in c.fights:
				closest[0] = minf(closest[0], Vector2(main.sim.ship_cell(crosser)).distance_to(f[0]))
		if i % 80 == 79:
			var line := "  t=%ds" % ((i + 1) / 16)
			if kind in ["scare", "battery"]:
				line += "  flight %s" % ("yes" if huker.get("flight") != null else "no")
			if kind in ["shore", "tower"]:
				for b in main.sim.buildings:
					if b.has("health") and float(b.health) < main.sim.max_health(b):
						line += "  %s %.0f" % [b.kind, float(b.health)]
				line += "  rubble %d" % main.rubble.size()
			for sh in [huker, frigate, pirate]:
				if sh != null and not sh.is_empty():
					line += "  %s %s %.1f%s" % [sh.unit, main.sim.ship_cell(sh), float(sh.get("health", 0)),
							" sunk" if sh.get("removed", false) else (" -> %s" % c.target_of(sh).name if c.target_of(sh) != null else "")]
			print(line)
	print("sunk ", sunk, " balls in the air ", c.balls.size(), " broadsides ", broadsides)
	if crosser != null:
		print("cross: huker 2 at ", main.sim.ship_cell(crosser), " ", crosser.action, ", nearest to a fight %.1f tiles (keeps out of %d)" % [closest[0], c.FIGHT_RADIUS])
	if kind != "far" and frigate != null:
		main.ui.select(frigate)
	_print_ship_screens.call_deferred()


## Where the ships are on the screen (for real mouse clicks in tests).
func _print_ship_screens() -> void:
	for i in 3:
		await main.get_tree().process_frame
	var xf: Transform2D = main.get_viewport().get_canvas_transform()
	for e in main.ships.ship_sprites.values():
		print("ship screen ", e[0].unit, " ", xf * e[1].position)


func ship_test() -> void:
	if main.sim.ships.is_empty():  # --autotest and --quickstart start with the warehouse, no ship
		print("shiptest: no ship (leave out --autotest and --quickstart)")
		return
	var ship: Dictionary = main.sim.ships[0]
	var best = null
	var best_d := INF
	for p in main.ground:
		var o: Vector2i = p
		var d := Vector2(o - ship.cell).length()
		if d >= best_d:
			continue
		# a warehouse spot: coast rule and ocean; the ship must get within 5 tiles
		var ok := true
		var coast := 0
		var flat := 0
		for c in main._footprint("warehouse", o):
			if main._coast(c):
				coast += 1
			elif main._land(c) and not (main.occupied.has(c) and not main._buildable_upon(main.occupied[c])):
				flat += 1
			else:
				ok = false
		if ok and coast > 0 and flat > 0 and main.ships.ocean_near(o, Vector2i(3, 3)):
			best = o
			best_d = d
	print("warehouse spot ", best, " ship at ", ship.cell)
	var target = null
	for x in range(best.x - 5, best.x + 8):
		for y in range(best.y - 5, best.y + 8):
			var c := Vector2i(x, y)
			if main.sea_cells.has(c) and main.sim.rect_distance2(best, Vector2i(3, 3), c) <= 16:
				target = c
	var far: Vector2i = ship.cell + Vector2i(8, -12)
	print("far sail ", far, " sea ", main.sea_cells.has(far), ": ", main.sim.move_ship(ship, far))
	for i in 16 * 120:
		main.sim.step()
		if i % 3 == 0 and ship.seg != null:
			main.sim.move_ship(ship, far)  # a player clicking the same spot again and again
		if ship.seg == null:
			print("  at ", ship.cell, " after ", i / 16.0, " s (clicking every 3 ticks)")
			break
	var back: Vector2i = ship.cell - Vector2i(8, -12)
	main.sim.move_ship(ship, back)
	for i in 16 * 120:
		main.sim.step()
		if ship.seg == null:
			print("  back at ", ship.cell, " after ", i / 16.0, " s (one click)")
			break
	print("sail to ", target, ": ", main.sim.move_ship(ship, target))
	for i in 16 * 120:
		main.sim.step()
		if ship.seg == null and ship.cell == target:
			print("arrived after ", i / 16, " s")
			break
	print("can build: ", main.can_build("warehouse", best))
	main.sim.pay_from_ship(main.ships.building_ship(best, Vector2i(3, 3)), main.world.buildings.warehouse.costs)
	main._place("warehouse", best)
	main.ui.update_toolbar()
	print("at warehouse: ", main.sim.ship_at_warehouse(ship), " area ", main.sim.area.size())
	for r in ship.inv.keys():
		main.sim.transfer(ship, r, int(ship.inv[r]))
	print("ship ", ship.inv, " storage ", main.sim.inventory, " gold ", main.sim.gold)
	main.sim.transfer(ship, "4", -10)  # load 10 boards again
	print("after loading 10 boards: ship ", ship.inv, " storage ", main.sim.inventory)
	if args_boat:  # a boat builder on the coast builds a huker
		main.sim.settler_level = 1
		main.ui.update_toolbar()
		main.sim.inventory["3"] = 10  # textile, as if the weaver had made it
		main.sim.inventory["4"] = 30  # and boards
		var yard_at = nearest_spot("boatbuilder", best + Vector2i(1, 1), 3)
		print("boat builder at ", yard_at)
		if yard_at != null:
			main.sim.pay(main.world.buildings.boatbuilder.costs)
			main._place("boatbuilder", yard_at, main.placing_rotation("boatbuilder", yard_at))
			var yard: Dictionary = main.occupied[yard_at]
			print("trail ", connect_by_trail(yard, main.sim.warehouse()))
			main.sim.shipyard.order(yard, "HUKER_SHIP")
			for i in 300 * main.sim.TICKS_PER_SECOND:
				main.sim.step()
				if i % (30 * main.sim.TICKS_PER_SECOND) == 0:
					var job = yard.get("ship_job")
					print("   t=", i / main.sim.TICKS_PER_SECOND, " job ", [job.state, job.remaining] if job != null else null,
							" progress ", snappedf(main.sim.shipyard.progress(yard), 0.01), " yard ", yard.inv,
							" ships ", main.sim.ships.map(func(sh): return [sh.name, sh.unit, sh.cell]))
			main.sim.shipyard.order(yard, "FRIGATE")  # and a frigate with a huker after it
			main.sim.shipyard.order(yard, "HUKER_SHIP")
			for i in 20 * main.sim.TICKS_PER_SECOND:
				main.sim.step()
			print("frigate: ", yard.ship_job, " queue ", yard.queue)
			# a ship finishes with another queued: the next starts in that same step, so an order
			# given right then queues behind it (it used to start a ship that was then replaced)
			yard.queue.clear()
			main.sim.shipyard.cancel_current(yard)
			main.sim.inventory["3"] = 50
			main.sim.inventory["4"] = 100
			main.sim.shipyard.order(yard, "HUKER_SHIP")
			main.sim.shipyard.order(yard, "HUKER_SHIP")
			var ships_before: int = main.sim.ships.size()
			for i in 600 * main.sim.TICKS_PER_SECOND:
				main.sim.step()
				if main.sim.ships.size() > ships_before:
					break
			var next = yard.get("ship_job")
			main.sim.shipyard.order(yard, "FRIGATE")
			print("race: next ship started at once ", next != null, ", the order given then queued ",
					yard.queue == ["FRIGATE"] and yard.ship_job == next)
	if args_salt:  # salt ponds on the coast (settlers)
		main.sim.settler_level = 2
		main.ui.update_toolbar()
		var salt_at = nearest_spot("saltponds", best + Vector2i(1, 1), 3)
		print("salt ponds at ", salt_at)
		if salt_at != null:
			main.sim.pay(main.world.buildings.saltponds.costs)
			main._place("saltponds", salt_at, main.placing_rotation("saltponds", salt_at))
			var ponds: Dictionary = main.occupied[salt_at]
			print("rot ", ponds.rot, " trail ", connect_by_trail(ponds, main.sim.warehouse()))
			for i in 240 * main.sim.TICKS_PER_SECOND:
				main.sim.step()
				if i % (60 * main.sim.TICKS_PER_SECOND) == 0:
					print("   t=", i / main.sim.TICKS_PER_SECOND, " ponds ", ponds.inv, " salt in storage ",
							main.sim.inventory.get("%d" % SALT, 0))
			print("salt: ponds ", ponds.inv, " storage ", main.sim.inventory.get("%d" % SALT, 0))
	if args_trade:  # the free trader at a warehouse on the coast
		var t = main.sim.trader
		t.set_slot(main.sim.settlements[0].trade, 0, "4", true, 10)   # sell boards above 10
		t.set_slot(main.sim.settlements[0].trade, 1, "6", false, 40)  # buy tools below 40
		t.set_slot(main.sim.settlements[0].trade, 2, "7", false, 20)  # buy bricks below 20
		var fire = nearest_spot("signalfire", best + Vector2i(1, 1), 2)
		if fire != null:
			main.sim.pay(main.world.buildings.signalfire.costs)
			main._place("signalfire", fire)
			print("signal fire at ", fire)
		for i in 900 * main.sim.TICKS_PER_SECOND:
			main.sim.step()
			if i % (60 * main.sim.TICKS_PER_SECOND) == 0:
				print("   t=", i / main.sim.TICKS_PER_SECOND, " trader ", t.ships.map(func(sh): return [sh.get("state", ""),
						main.sim.ship_cell(sh)]), " gold ", main.sim.gold, " boards ", main.sim.inventory.get("4", 0),
						" tools ", main.sim.inventory.get("6", 0), " bricks ", main.sim.inventory.get("7", 0))
		print("trade: income ", t.income, " expenses ", t.expenses, " lured by the signal fire ", t.lured,
				" history ", t.history)
	main.ui.select(ship)
	main.camera.position = main.to_screen(Vector2(best))
	if lone_tent != null:
		main.camera.position = main.to_screen(Vector2(lone_tent) + Vector2(-4, -2))


func neighbours(b: Dictionary) -> Array:
	var out := []
	for c in main.sim.cells_of(b):
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not main.occupied.has(n) or main._buildable_upon(main.occupied[n]):
				if main._road_ok(n) and not out.has(n):
					out.append(n)
	return out


## -- --rot=135 --seed=1|none --speed=320 --zoom=2 --at=x,y --tents=x,y;x,y --roads=x,y-x,y;...
##    --ghost=x,y --shot=/path.png
func run_cmdline(args: Dictionary) -> void:
	if args.has("speed"):  # --speed=320: ticks per second (16 normal, 320 = 20x)
		main.set_speed(int(args.speed))
	if args.has("zoom"):
		main.set_view_zoom(float(args.zoom))
	if args.has("at"):
		main.camera.position = main.to_screen(Vector2(point(args.at)))
	if args.has("tents"):
		for t in args.tents.split(";"):
			if main.can_build("storagetent", point(t)):
				main._place("storagetent", point(t))
	if args.has("settled"):  # --settled[=x,y]: the player's warehouse on the island at once
		for i in int(args.get("settledelay", "0")) * main.sim.TICKS_PER_SECOND:  # --settledelay=S: after S s
			main.sim.step()
		var spot: Vector2i = main._find_spot("warehouse")
		if args.settled != "":  # the nearest spot to x,y where a warehouse may stand
			var base := point(args.settled)
			var best_d := -1
			for dx in range(-25, 26):
				for dy in range(-25, 26):
					if (best_d < 0 or dx * dx + dy * dy < best_d) and main.can_build("warehouse", base + Vector2i(dx, dy), 45, true, "player", null, false):
						best_d = dx * dx + dy * dy
						spot = base + Vector2i(dx, dy)
		if main.can_build("warehouse", spot, 45, true, "player", null, false):
			main._place("warehouse", spot)
			print("player warehouse at ", spot)
		else:
			print("cannot place the player's warehouse at ", spot)
	if args.has("place"):  # --place=kind@x,y@rot[@set];... (cheats the costs, checks the rules; ~x,y: the
		# nearest spot to x,y where it may stand; set: another tier's look)
		for e in args.place.split(";"):
			var parts: PackedStringArray = e.split("@")
			var rot := int(parts[2]) if parts.size() > 2 else 45
			var at = point(parts[1].trim_prefix("~"))
			if parts[1].begins_with("~"):
				at = nearest_spot(parts[0], at, 0, false)
			if at != null and main.can_build(parts[0], at, rot, false):
				if parts.size() > 3:
					main._place(parts[0], at, rot, parts[3])
				else:
					main._place(parts[0], at, rot)
				print("placed ", e, " at ", at, " cells ", main.sim.cells_of(main.occupied[at]))
			else:
				print("cannot place ", e)
	if args.has("roads"):
		for r in args.roads.split(";"):
			var ends: PackedStringArray = r.split("-")
			main.road_path = main.road_path_between(point(ends[0]), point(ends[-1]), true)  # as drawn
			main._finish_road()
	args_pavilion = args.has("pavilion")
	args_simprof = args.has("simprof")
	args_reportsave = str(args.get("reportsave", ""))
	args_clay = args.has("clay")
	args_textile = args.has("textile")
	args_tobacco = args.has("tobacco")
	args_tavern = args.has("tavern")
	args_iron = args.has("iron")
	args_stone = args.has("stone")
	args_cannons = args.has("cannons")
	args_amountback = args.has("amountback")
	args_routeshow = args.has("routeshow")
	if args.has("chains"):
		args_chains = Array(args.chains.split(","))
	args_trade = args.has("trade")
	args_hunter = args.has("hunter")
	args_boat = args.has("boat")
	args_salt = args.has("salt")
	args_fire = args.get("fire")
	args_plague = args.get("plague")
	args_meat = args.has("meat")
	args_translucency = args.has("translucency")
	args_clay_left = int(args.get("clay-left", "-1"))
	if args.has("autosave-every"):  # seconds, for testing the autosave
		main.saves.autosave_seconds = float(args["autosave-every"])
	if args.has("autotest"):
		main._update_listener()
		autotest(int(args.autotest))
		if args.has("at"):  # the autotest looks at the lumberjack in the end
			main.camera.position = main.to_screen(Vector2(point(args.at)))
	if args.has("tutorialbot"):  # --scenario=tutorial_en --tutorialbot[=minutes]: plays it through
		var bot_won: bool = preload("res://scripts/tutorialbot.gd").new(main, self).run(
				float(args.tutorialbot) if args.tutorialbot != "" else 240.0)
		if DisplayServer.get_name() == "headless":
			main.get_tree().quit(0 if bot_won else 1)  # (tests: a run that did not win fails)
	if args.has("cardbot"):  # --scenario=tutorial_en --cardbot[=minutes] (in a window): plays it from the card
		var card_won: bool = await preload("res://scripts/cardbot.gd").new(main, self).run(
				float(args.cardbot) if args.cardbot != "" else 240.0)
		main.get_tree().quit(0 if card_won else 1)
	if args.has("tutorialstep"):  # previews: --scenario=tutorial_en --settled --tutorialstep=19 (that task's card; after --tutorialbot=M: in its town)
		main.scenario.vars["tutorial_progress"] = int(args.tutorialstep)
	if args.has("hudtips"):  # the mouse on each control with a tooltip in turn, then quits
		Tooltips.cycle.call_deferred()
	if args.has("waycheck"):  # --loadfrom=TUTORIAL_SAVE --waycheck (headless): the gold tiles vs the drag both ways
		await main.get_tree().create_timer(1.0).timeout
		var way: Array = main.tutorial.way if main.tutorial != null else []
		var same := not way.is_empty()
		for rot in [45, 135, 225, 315]:
			main.trail_rot = rot
			main.tutorial._update()
			way = main.tutorial.way
			if way.is_empty():
				same = false
				continue
			var ends: Array = [way[0], way[-1]]
			var there := main.road_path_between(ends[0], ends[1], true)
			var back := main.road_path_between(ends[1], ends[0], true)
			back.reverse()
			var ok: bool = there == way and back == way
			same = same and ok
			print("waycheck rot %d: gold %s, drag there %s, back %s: %s" % [rot, way, there, back, "SAME" if ok else "DIFFERENT"])
		main.get_tree().quit(0 if same else 1)
	if args.has("shiptest"):
		ship_test()
	if args.has("combat"):  # --combat=duel|hunt|cross[:seconds]
		combat_test(args.combat)
	if args.has("unpaidtest"):  # --unpaidtest=SECS (with --loadfrom): no gold and the lowest taxes, half the time
		unpaid_test(int(args.unpaidtest))
		return
	if args.has("oldvillages"):  # --oldvillages[=SECS] (with --loadfrom of an AI game): as a full town from before the merchants
		old_villages_test(int(args.oldvillages) if args.oldvillages != "" else 600)
	if args.has("merchants"):
		merchants_passed = merchants_test(int(args.merchants) if args.merchants != "" else 900)
		if DisplayServer.get_name() == "headless" and not args.has("saveto"):
			main.get_tree().quit(0 if merchants_passed else 1)
	if args.has("tier"):  # --tier=N: as if the local player had reached that tier (menu previews)
		main.sim.settler_level = int(args.tier)
		main.ui.update_toolbar()
	if args.has("gold"):  # --gold=N: the local player's gold (the warnings when it runs out)
		main.sim.gold = int(args.gold)
	if args.has("tax"):  # --tax=X: every tier's tax in the local player's settlements (0.5 .. 1.5)
		for st in main.sim.settlements:
			if st.owner == main.sim.me:
				for level in st.tax.size():
					main.sim.set_tax(st, level, float(args.tax))
	if args.has("sinkship"):  # --sinkship[=SECS]: the local player's ships go down (game over without a settlement)
		_sink_my_ships(int(args.sinkship if args.sinkship != "" else "3"))
	if args.has("frigatelost"):  # --frigatelost (Tutorial 2's pirate task): the frigate sunk, the boat builders torn down
		main.scenario.vars["tutorial_progress"] = 70
		for s in main.sim.ships.filter(func(s): return str(s.get("owner", "player")) == main.sim.me and str(s.unit) == "FRIGATE"):
			s.health = 0.0
			main.sim.combat.sink(s)
		for b in main.sim.of_kind("boatbuilder").filter(func(b): return main.sim.building_owner(b) == main.sim.me):
			main.commands.give("tear", [main.sim.cells_of(b)])
	if args.has("gulls"):  # --gulls: the first flock of seagulls at once
		main.seagulls.next_flock = 0.5
	if args.has("peace"):  # --peace=SECS: the pirate's peace time from now
		main.sim.pirate.peace_until = main.sim.tick + int(args.peace) * 16
	if args.has("piratewatch"):  # --piratewatch=SECS: what the pirate does, every 20 s
		pirate_watch(int(args.piratewatch))
	if args.has("quicksavetwice"):  # two quicksaves in one second: both kept
		print("quicksaves ", main.saves.quicksave(), main.saves.quicksave(), " ",
			Array(DirAccess.get_files_at(main.saves.QUICKSAVE_DIR)).filter(func(f): return f.begins_with("quicksave-")),
			" newest ", main.saves.newest_quicksave())
		# four in one second, two kept (in a folder of its own): the last two stay, the 4th newest
		var SG = preload("res://scripts/savegame.gd")
		var dir := "user://quicksavetest"
		DirAccess.make_dir_recursive_absolute(dir)
		for f in DirAccess.get_files_at(dir):
			DirAccess.remove_absolute(dir.path_join(f))
		var written := []
		for i in 4:
			var path: String = SG._new_path(dir, "q-")
			FileAccess.open(path, FileAccess.WRITE).store_string("{}")
			written.append(path.get_file())
			SG._delete_dispensable(dir, "q-", 2)
		var left := Array(DirAccess.get_files_at(dir))
		SG._oldest_first(dir, left)
		print("quicksaves four, two kept: written %s left %s newest is the 4th %s" % [written, left,
			not left.is_empty() and left[-1] == written[-1]])
	if args.has("routetest"):  # --routetest=SECS (with --quickstart --map=triple)
		args_scare = args.has("scare")
		route_test(int(args.routetest), args.has("wait"), args.has("reach"), args.has("restart"), args.has("addgood"),
				args.has("window"))
	if args.has("harbourtest"):  # --harbourtest (with --quickstart --map=triple --nopirate)
		harbour_test()
	if args.has("twosettlements"):  # --twosettlements=SECS (with --quickstart, a map of islands)
		two_settlements(int(args.twosettlements))
		if args.has("look2"):  # previews: the camera on the second settlement's warehouse
			main.camera.position = main.to_screen(Vector2(main.sim.warehouses()[1].origin))
		if args.has("selectship"):  # the ship at the second warehouse, its panel open
			main.ui.select(main.sim.ships[-1])
			if args.has("tab"):  # --tab=N: that tab of its panel
				main.ui._show_tab(int(args.tab))
			main.camera.position = main.to_screen(Vector2(main.sim.ship_cell(main.sim.ships[-1])))
		if args.has("routewatch"):  # tests with clicks: the route of that ship every 5 s (real time)
			_route_watch(main.sim.ships[-1])
		if args.has("routewindow"):  # previews: its trade route window open
			preload("res://scripts/routeconfig.gd").open(main, main.sim.ships[-1])
	if args.has("randomdump"):  # --randomdump=PATH --rseed=S --rparams=150,50,70,70,30: compare with the fork
		var RM = preload("res://scripts/randommap.gd")
		var p: PackedStringArray = str(args.get("rparams", "150,50,70,70,30")).split(",")
		var t0 := Time.get_ticks_msec()
		var isl: Array = RM.islands(str(args.get("rseed", "hello")), int(p[0]), int(p[1]), int(p[2]), int(p[3]), int(p[4]))
		var tiles := {}
		for island in isl:
			RM.island_tiles(island, tiles)
		var out := {"islands": isl.map(func(i): return "random:2:%d:%d:%d:%d:%d" % [i[1], i[2], i[0], i[3], i[4]]), "tiles": {}}
		for c in tiles:
			out.tiles["%d,%d" % [c.x, c.y]] = tiles[c]
		print("random map made in ", Time.get_ticks_msec() - t0, " ms")
		var f := FileAccess.open(str(args.randomdump), FileAccess.WRITE)
		f.store_string(JSON.stringify(out))
		f.close()
	if args.has("askquit"):  # tests: as if the window were closed (MainListener._may_quit)
		main._ask_quit.call_deferred()
	if args.has("theme"):  # --theme=light|dark: the menu theme for this run (previews)
		preload("res://scripts/menutheme.gd").preview(str(args.theme))
	if args.has("dialog"):  # previews: one dialog open
		var D = preload("res://scripts/dialogs.gd")
		match str(args.dialog):
			"pause":
				main.pause_menu.open()
			"save":
				D.save_name(main, func(_p): pass)
			"load":
				D.load_game(main, func(_p): pass)
			"quit":
				D.quit_session(main, "Cancel game", func(_c): pass)
			"rename":
				main.rename(main.sim.settlements[0] if main.sim.ships.is_empty() else main.sim.ships[0])
			"chat":
				D.chat(main, func(_t): pass)
			"popup":
				D.popup(main, "Need at least two settlements", "You need at least two different settlements in your route.")
			"settings":
				preload("res://scripts/settings.gd").open(main)
			"help":
				main.toggle_help()
	if args.has("logbook"):  # --logbook=logbook|statistics|chat[:players|ships|settlements]
		var lb: PackedStringArray = str(args.logbook).split(":")
		main.logbook.open(lb[0], lb[1] if lb.size() > 1 else "")
	if args.has("follow"):  # --follow=ai2: Standard and Very easy follow that AI player instead of the human (tests)
		preload("res://scripts/ai/difficulty.gd").follow = str(args.follow)
	if args.has("aiwhy"):  # --aiwhy (with --aitrace): each AI's village state, why it does not found, its islands
		preload("res://scripts/ai/aiplayer.gd").why_trace = true
	if args.has("goaltrace"):  # --goaltrace=BeerGoal,BreadGoal: each run of those AI goals and its result
		for g in str(args.goaltrace).split(","):
			preload("res://scripts/ai/aiplayer.gd").goal_trace[g] = true
	if args.has("tiertimes"):  # --tiertimes (with --run): the game minute each player reaches each tier
		main.sim.tier_reached.connect(func(pid: String, level: int):
			print("tiertimes: minute %.1f %s reached %s with %d inhabitants" % [main.sim.tick / float(main.sim.TICKS_PER_SECOND) / 60.0,
				pid, main.world.tier_names[level], _inhabitants_of(pid)]))
	var run_rows := []  # --airunlog=FILE (with --run): every 10 minutes each AI's tier, people and gold
	if args.has("run"):  # --run=SECS: the game runs on that long first (e.g. before --saveto)
		for i in int(args.run) * main.sim.TICKS_PER_SECOND:
			main.sim.step()
			if (i + 1) % (60 * main.sim.TICKS_PER_SECOND) == 0:
				# a frame each game minute, with the game paused: the nodes freed with queue_free
				# go only at a frame's end (without it a 3-hour run piled up ~6 GB of them)
				await _paused_frame()
			if args.has("airunlog") and (i + 1) % (600 * main.sim.TICKS_PER_SECOND) == 0:
				var cells := ["%d" % ((i + 1) / main.sim.TICKS_PER_SECOND / 60)]
				for p in main.sim.players:
					if p.get("ai", false):
						cells.append("%s, %d people, %d gold" % [main.world.tier_names[int(p.settler_level)],
								_inhabitants_of(str(p.id)), int(p.gold)])
				run_rows.append("| " + " | ".join(cells) + " |")
			var trace_every := int(args.get("aitrace", "0"))  # --aitrace=SECS with --run too: each AI and its settlements
			if trace_every > 0 and i % (trace_every * main.sim.TICKS_PER_SECOND) == 0 and i > 0:
				for ai in main.ais:
					print(ai_trace(ai))
					if ai.why_trace:
						print(ai_why(ai))
					for sm in ai.settlement_managers:
						print("  island %d%s: %s" % [sm.land_manager.island, " (feeder)" if sm.land_manager.feeder_island else "",
							_kind_counts(sm.settlement)])
			if args.has("tiertimes") and i % (600 * main.sim.TICKS_PER_SECOND) == 0 and i > 0:
				for p in main.sim.players:
					var mine: Array = main.sim.buildings.filter(func(b): return main.sim.building_owner(b) == str(p.id))
					var houses: Array = mine.filter(func(b): return main.sim.data(b).settler)
					var per_tier := []
					for t in main.world.tier_names.size():
						per_tier.append(houses.filter(func(b): return int(b.level) == t).size())
					print("tiertimes: minute %d %s tier %s, %d inhabitants, houses per tier %s, settlements %d, breweries %d, hop fields %d, butcheries %d, bakeries %d, baths %d, stored beer %d meat %d bread %d, moved down for %s, public buildings out of reach %s, unmet needs %s, %s" % [
						i / main.sim.TICKS_PER_SECOND / 60, p.id, main.world.tier_names[int(p.settler_level)], _inhabitants_of(str(p.id)),
						per_tier, main.sim.settlements.filter(func(st): return is_same(main.sim.owner_of(st), p)).size(),
						mine.filter(func(b): return b.kind == "brewery").size(), mine.filter(func(b): return b.kind == "hopfield").size(),
						mine.filter(func(b): return b.kind == "butchery").size(), mine.filter(func(b): return b.kind == "bakery").size(),
						mine.filter(func(b): return b.kind == "publicbath").size(),
						_stored(p, "91"), _stored(p, "151"), _stored(p, "152"), _names(main.sim.declines.get(str(p.id), {})), _unreached(houses),
						_unmet(houses), _decline_cost(str(p.id), houses)])
		if args.has("airunlog"):
			_append_ai_run(args, run_rows)
		if args.has("tiertimes") and DisplayServer.get_name() == "headless":
			main.get_tree().quit()
	if args.has("diplomacy"):  # --diplomacy[=ally|enemy] (with --ai=N): the diplomacy menu open
		if args.diplomacy in ["ally", "enemy", "neutral"] and not main.ais.is_empty():
			main.sim.set_diplomacy(main.ais[0].player.id, main.sim.LOCAL, args.diplomacy)
		main.ui.diplomacy.toggle()
	if args.has("navytest"):  # --navytest=SECS[:peace|war|pirate] (with --ai=1 --run=N): AI warships
		navy_test(args.navytest)
	if args.has("visitai"):  # --visitai (with --ai=N): a huker of the player at the first AI
		# player's warehouse, its Trade tab open (buy and sell there)
		var whs: Array = main.sim.warehouses().filter(func(w): return str(main.sim.building_owner(w)) != main.sim.LOCAL)
		if whs.is_empty():
			print("--visitai: no AI warehouse yet")
		else:
			var vship: Dictionary = main.sim.add_ship(sea_near(whs[0].origin, 2), {"4": 20, "5": 20})
			main.ui.select(vship)
			main.ui._show_tab(1)
			main.camera.position = main.to_screen(Vector2(main.sim.ship_cell(vship)))
	if args.has("me"):  # --me=ID: this computer plays that player (tests: the game must not change by it)
		main.sim.set_me(str(args.me))
	if args.has("replay"):  # --replay=record|play --replaylog=PATH [--replaysecs=300 --replaysaveat=S --replaysaveto=PATH --replaydump=TICK --replayout=PATH --replaydelay=TICKS]
		preload("res://scripts/replay.gd").new(main).run(str(args.replay), str(args.replaylog), int(args.get("replaysecs", "300")),
			int(args.get("replaysaveat", "-1")), str(args.get("replaysaveto", "")), int(args.get("replaydump", "-1")), str(args.get("replayout", "")), int(args.get("replaydelay", "0")))
	if args.has("saveto"):
		main.saves.save_game(args.saveto)
		if args.has("merchants") and DisplayServer.get_name() == "headless":
			main.get_tree().quit(0 if merchants_passed else 1)  # saved: the test's result
	if args.has("report"):
		aitrace = int(args.get("aitrace", "0"))
		await report(int(args.report))
	if args.has("select"):  # e.g. --select=warehouse, the first building of that kind
		var found: Array = main.objects.filter(func(o): return o.kind == args.select)
		if args.has("selectai"):  # --selectai: one of another player (its enemy tabs)
			found = found.filter(func(o): return main.sim.building_owner(o) not in ["", main.sim.LOCAL])
			if not found.is_empty():  # and the camera on it
				main.camera.position = main.to_screen(Vector2(found[0].origin))
		if found.is_empty():
			print("--select: no ", args.select)
		else:
			main.ui.select(found[0])
			if args.has("tab"):  # --tab=N: that tab of the selection
				main.ui._show_tab(int(args.tab))
	if args.has("ghost"):  # --ghost=x,y (a storage tent) or kind@x,y: the build preview there
		var parts: PackedStringArray = args.ghost.split("@")
		var kind := parts[0] if parts.size() > 1 else "storagetent"
		var o := point(parts[-1])
		main.start_building(kind)
		main.build_rot = 45
		var spot: Array = main.fuzzy_spot(kind, o)  # as the mouse would: the nearest fitting spot
		print("ghost ", kind, " at ", o, " -> ", spot)
		o = spot[0]
		var rot: int = spot[1]
		var ok := main.can_build(kind, o, rot)
		if main.ghost:
			main._set_sprite_image(main.ghost, main._ghost_image(kind, rot))
			main.ghost.position = main.to_screen(main._middle(kind, o, rot))
			main.ghost.modulate = main.OK_TINT if ok else main.BAD_TINT
		main.hints.update(o, rot, ok)
		if args.has("ghostbuild") and ok:  # --ghostbuild: build it as a click would; the looks
			var shown: String = main.ghost_set
			main._place(kind, o, rot, main.ghost_set)
			print("preview look ", shown, ", built look ", main.occupied[o].set, ", tier ", main.sim.settler_level)
		main.set_process_unhandled_input(false)
		main.set_process(false)  # the mouse would move the preview
	if args.has("profile"):  # --profile=SECS: the slowest scheduler calls (stutter hunting)
		var sim = main.sim
		var slow := {}
		var worst := []
		for i in int(args.profile) * sim.TICKS_PER_SECOND:
			sim.tick += 1
			var due: Array = sim.calls.get(sim.tick, [])
			sim.calls.erase(sim.tick)
			var t0 := Time.get_ticks_usec()
			for c in due:
				var c0 := Time.get_ticks_usec()
				c.call()
				var us := Time.get_ticks_usec() - c0
				var name: String = c.get_method()
				if not slow.has(name):
					slow[name] = [0, 0, 0]
				slow[name][0] += 1
				slow[name][1] += us
				slow[name][2] = maxi(slow[name][2], us)
			var total := Time.get_ticks_usec() - t0
			if total > 3000:
				worst.append([sim.tick, total, due.map(func(c): return c.get_method())])
		var names := slow.keys()
		names.sort_custom(func(a, b): return slow[a][2] > slow[b][2])
		for n in names.slice(0, 12):
			print("profile ", n, " calls ", slow[n][0], " total ms ", slow[n][1] / 1000, " max ms ", slow[n][2] / 1000.0)
		print("profile ticks over 3 ms: ", worst.size(), " e.g. ", worst.slice(0, 8))
	if args.has("bmtest"):  # the build menu: choose, cancel, keys, tiers
		var bm = main.ui.buildmenu
		if main.sim.warehouse() == null and not main.sim.ships.is_empty():
			bm.open()
			print("bmtest no settlement: tabs ", bm.tab_buttons.size(), " text ", bm.content.get_child_count())
			main.ui.select(main.sim.ships[0])
			print("bmtest ship: found button ", not main.ui.tabs.found_button.disabled, " menu open ", bm.is_open())
			main.ui.tabs.found_button.pressed.emit()
			print("bmtest found: build_type ", main.build_type)
			main._cancel_tool()
			print("bmtest cancelled: ship selected ", is_same(main.selected, main.sim.ships[0]))
			return
		bm.open()
		print("bmtest open ", bm.is_open(), " tabs ", bm.tab_buttons.size(), " slots ", bm.slots.keys())
		bm.slots.tent[0].button_pressed = true
		print("bmtest chose tent: build_type ", main.build_type, " menu open ", bm.is_open())
		main._cancel_tool()
		print("bmtest cancelled: build_type '", main.build_type, "' menu open ", bm.is_open())
		bm._show_tab(bm.tab_buttons.size() - 1)
		print("bmtest last tab slots ", bm.slots.keys(), " affordable ", bm.slots.keys().filter(func(k): return bm.slots[k][2]))
		bm.toggle()
		print("bmtest toggled: open ", bm.is_open(), "; doctor available ", bm.available("doctor"), ", pigsty ", bm.available("pigsty"))
	if args.has("buildmenu"):  # --buildmenu[=tab]: the build menu open (previews)
		main.ui.buildmenu.open()
		if args.buildmenu != "":
			main.ui.buildmenu._show_tab(int(args.buildmenu))
	if args.has("statuslist"):  # buildings with a status icon and where they are on the screen
		await main.get_tree().process_frame
		var xf: Transform2D = main.get_viewport().get_canvas_transform()
		for b in main.sim.buildings:
			var st: String = main.sim.status_of(b)
			if st != "":
				print("status ", b.kind, " ", st, " screen ", xf * main.to_screen(Vector2(b.origin)))
	if args.has("film"):
		await film(args)
	if args.has("shot"):
		for i in 10:
			await main.get_tree().process_frame
		if args.has("wait"):  # --wait=SECS: the game runs on (real time) before the shot
			await main.get_tree().create_timer(float(args.wait)).timeout
		if args.has("pickroof"):  # --pickroof=KIND: a click on the upper part of its picture (another tile there)
			var found: Array = main.objects.filter(func(o): return o.kind == args.pickroof)
			if not found.is_empty():
				var s: Sprite2D = found[0].sprite
				var r := s.get_rect()
				var top := r.position + Vector2(r.size.x / 2, 0)  # the picture's top in the middle, then 40 px down
				while top.y < r.end.y and not s.is_pixel_opaque(top):
					top.y += 1
				var at := s.to_global(top + Vector2(0, 40))
				var picked = main.building_at(at)
				var t := main.to_tile(at)
				var tile = main.occupied.get(Vector2i(roundi(t.x), roundi(t.y)))
				if picked != null:  # selected as by the click (its outline in the shot)
					main.multi.choose([picked])
					main.show_range(picked)
				var t0 := Time.get_ticks_usec()
				for i in 100:  # what one frame's hover test costs (a warship selected)
					main._building_at(at, main.sim.combat.takes_cannon_fire)  # (uncached)
				print("pickroof cost %.3f ms per test over %d objects" % [(Time.get_ticks_usec() - t0) / 100000.0,
						main.objects.size()])
				print("pickroof %s: picked %s, the tile there holds %s" % [args.pickroof,
						picked.kind if picked != null else "nothing", tile.kind if tile != null else "nothing"])
				# and a point of its picture beside its ground (its shadow): not the building
				var shade = null
				for y in range(int(r.end.y) - 1, int(r.position.y), -8):
					for x in range(int(r.position.x), int(r.end.x), 8):
						var g := s.to_global(Vector2(x, y))
						if shade == null and s.is_pixel_opaque(Vector2(x, y)) and not main._above_ground(found[0], g):
							shade = g
				if shade != null:
					var there = main.building_at(shade)
					print("pickshadow %s: picked %s" % [args.pickroof, there.kind if there != null else "nothing"])
		if args.has("uiscale"):  # --uiscale=150: the interface size changed in the game (not saved)
			main.Settings.apply_ui_scale(int(args.uiscale))
			for i in 10:
				await main.get_tree().process_frame
			print("ui scale ", main.get_tree().root.content_scale_factor, " view zoom ", main.view_zoom())
		if args.has("gulls"):  # where the seagulls are on the screen
			var xf: Transform2D = main.get_viewport().get_canvas_transform()
			for f in main.seagulls.flocks:
				print("gulls on screen ", f.gulls.map(func(g): return xf * g.sprite.position))
		main._update_status_icons()
		if args.has("zoom"):  # again: a loaded game brings its own
			main.set_view_zoom(float(args.zoom))
		if args.has("at"):
			main.camera.position = main.to_screen(Vector2(point(args.at)))
			main._update_status_icons()
		if args.has("atkind"):  # --atkind=KIND[:N][@LEVEL]: the view on the N-th building of that kind (README
			# pictures); @LEVEL: those with most houses of that tier near first (0 sailors ... 3 citizens; KIND
			# house: the houses of that tier)
			var at_level: PackedStringArray = args.atkind.split("@")
			var parts: PackedStringArray = at_level[0].split(":")
			var found := main.objects.filter(func(o): return o.kind == parts[0])
			if at_level.size() > 1:
				var level := int(at_level[1])
				var same: Array = main.sim.buildings.filter(func(b): return main.sim.data(b).get("settler", false) \
						and b.level == level)
				found = same if parts[0] == "house" else main.sim.buildings.filter(func(b): return b.kind == parts[0])
				var near: Callable = func(o): return same.filter(func(b): return (b.origin - o.origin).length() < 7).size()
				found.sort_custom(func(a, b): return near.call(a) > near.call(b))
			if not found.is_empty():
				var o: Dictionary = found[mini(int(parts[1]) if parts.size() > 1 else 0, found.size() - 1)]
				main.camera.position = main.to_screen(Vector2(o.origin))
				print("atkind ", o.kind, " ", o.origin, " of ", found.size())
				main.ui.select(null)  # no panel over the picture
			for i in 6:
				await main.get_tree().process_frame
		if args.has("squaretest"):  # --squaretest=SET[:ROT] (with --settled): that main square by the warehouse, a carrier on every tile
			var parts: PackedStringArray = args.squaretest.split(":")
			var wh = main.objects.filter(func(o): return o.kind == "warehouse")[0]
			main.sim.alter(main.sim.warehouse(), "4", 30)  # its boards (the start's may be short)
			main._place("mainsquare", nearest_spot("mainsquare", wh.origin, 12), int(parts[1]) if parts.size() > 1 else 45)
			var sq = main.objects.filter(func(o): return o.kind == "mainsquare")[0]
			args.squaretest = parts[0]
			sq.set = args.squaretest
			main._update_sprite(sq)
			var e: Array = main.world.units.SettlerCollector.sets.values()[0].idle["45"].frames[0]
			for cell in main._footprint(sq.kind, sq.origin, sq.rot):
				var s: Sprite2D = main._sprite_for(e)
				s.position = main.to_screen(Vector2(cell))
				main.objects_layer.add_child(s)
			main.camera.position = main.to_screen(Vector2(sq.origin) + Vector2(2.5, 2.5))
			for i in 4:
				await main.get_tree().process_frame
		if args.has("atunit"):  # --atunit=TYPE: the view on a walking unit of that type (people's art)
			for pair in main.unit_sprites.values():
				if pair[0].type == args.atunit and pair[0].seg != null and pair[0].visible:
					main.camera.position = main.to_screen(Vector2(pair[0].cell))
					print("atunit ", pair[0].type, " ", pair[0].set, " ", pair[0].cell)
					break
			for i in 6:
				await main.get_tree().process_frame
		if args.has("clean"):  # --clean: no messages, panel or open dialog over the picture
			main.ui.select(null)
			main.ui.show_toast("")
			main.ui.message_box.visible = false
			for n in main.get_children():
				if n is CanvasLayer and n.layer == 20:
					n.visible = false
		if args.has("hold"):  # --hold=SECS: the view stays that long before the shot (to watch it)
			await main.get_tree().create_timer(float(args.hold)).timeout
		if args.has("turns"):  # --turns=-1,1,-1: the view turned left (-1) or right (1), one turn a frame
			for step in str(args.turns).split(","):
				main.rotate_view(int(step))
				await main.get_tree().process_frame
		await main.get_tree().process_frame
		await RenderingServer.frame_post_draw
		main.get_viewport().get_texture().get_image().save_png(args.shot)
		Shutdown.quit(main.get_tree())


func _sink_my_ships(secs: int) -> void:
	var at: int = main.sim.tick + secs * 16
	while main.sim.tick < at:
		await main.get_tree().process_frame
	for s in main.sim.ships.filter(func(s): return str(s.get("owner", "player")) == main.sim.me):
		s.health = 0.0
		main.sim.combat.sink(s)


## A clip for the trailer; record it with Godot's own movie maker:
##   G --resolution 1920x1080 --write-movie /dir/f.png --fixed-fps 30 -- ... --film=SECS
## --film=SECS: the game runs on that long (game time), then quits. --campath=x,y@zoom;x,y@zoom;...:
## the camera glides through those tiles, eased per leg. --follow=OWNER: the camera keeps on the
## first ship of that owner (player, an AI's id, pirate). --noui: no panels over the picture.
func film(args: Dictionary) -> void:
	if args.has("noui"):
		main.ui.ui_layer.visible = false
		main.ui.select(null)  # no selection ring either
	var keys: Array = []
	for k in str(args.get("campath", "")).split(";", false):
		var p: PackedStringArray = k.split("@")
		keys.append([Vector2(point(p[0])), float(p[1]) if p.size() > 1 else main.view_zoom()])
	var secs := float(args.film)
	for s in main.sim.ships:  # where the ships are (to plan a clip)
		print("film ship ", s.get("owner", "player"), " ", s.cell)
	for b in main.sim.buildings.filter(func(b): return b.kind in ["warehouse", "mainsquare"]):
		print("film ", b.kind, " ", b.get("owner", ""), " ", b.origin)
	var t := 0.0
	while t < secs:
		if keys.size() == 1:
			main.camera.position = main.to_screen(keys[0][0])
			main.set_view_zoom(float(keys[0][1]))
		elif keys.size() > 1:
			var f := t / secs * (keys.size() - 1)
			var i := mini(int(f), keys.size() - 2)
			var u := smoothstep(0.0, 1.0, f - i)
			main.camera.position = main.to_screen(keys[i][0].lerp(keys[i + 1][0], u))
			main.set_view_zoom(float(keys[i][1]) * pow(float(keys[i + 1][1]) / float(keys[i][1]), u))
		if args.has("follow"):
			for s in main.sim.ships:
				if str(s.get("owner", "player")) == args.follow:
					main.camera.position = main.to_screen(main.ships.ship_position(s))
					break
		await main.get_tree().process_frame
		t += main.get_process_delta_time()
	Shutdown.quit(main.get_tree())


## Several settlements: a second warehouse built from a ship on another island; each has
## its own storage, costs, collectors, ship trade and trade post.
func two_settlements(seconds: int) -> void:
	var sim = main.sim
	var wh1: Dictionary = sim.warehouse()
	var st1: Dictionary = sim.settlement_of(wh1)
	var home: int = sim.island_of[wh1.origin]
	# the same island again: not allowed (ISLAND_ALREADY_SETTLED)
	var ship1: Dictionary = sim.add_ship(sea_near(wh1.origin, 3), {"4": 30, "6": 20})
	var again = null
	for c in sim.island_of:
		if sim.island_of[c] == home and main.can_build("warehouse", c):
			again = c
	print("second warehouse on the first island: ", again)
	# another island: the nearest coast spot a ship can reach
	var spot = null
	var best := INF
	var cells: Array = sim.island_of.keys()
	cells.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
	for c in cells:
		if sim.island_of[c] == home or not main._quick_warehouse_ok(c) or not main.ships.ocean_near(c, Vector2i(2, 2)):
			continue
		var d := Vector2(c - wh1.origin).length()
		if d < best:
			best = d
			spot = c
	var ship: Dictionary = sim.add_ship(sea_near(spot, 2), {"4": 40, "5": 10, "6": 30})
	for i in 32:
		sim.step()
	print("ship at ", sim.ship_cell(ship), " can found: ", sim.found_settlement_state(ship))
	spot = nearest_spot("warehouse", spot)  # coast and flat land, near the ship
	if spot == null:
		print("no warehouse spot near the ship")
		return
	var ok: bool = main.can_build("warehouse", spot)
	print("warehouse from the ship at ", spot, " island ", sim.island_of[spot], ": ", ok)
	if not ok:
		return
	sim.pay_from_ship(ship, main.world.buildings.warehouse.costs)
	main._place("warehouse", spot)
	var wh2: Dictionary = main.occupied[spot]
	var st2: Dictionary = sim.settlement_of(wh2)
	print("settlements: ", sim.settlements.map(func(st): return [st.id, st.name, st.island, st.area.size(), st.limit]))
	print("can found now: ", sim.found_settlement_state(ship))
	# unloading goes to the warehouse the ship is at
	for r in ship.inv.keys():
		sim.transfer(ship, r, int(ship.inv[r]))
	print("after unloading: st1 ", st1.inventory, " st2 ", st2.inventory, " ship ", ship.inv)
	# building pays from the settlement where it stands
	var lj = nearest_spot("lumberjack", wh2.origin, 3)
	var before1: Dictionary = st1.inventory.duplicate()
	main.sim.pay(main.world.buildings.lumberjack.costs, sim.settlement_at(lj))
	main._place("lumberjack", lj)
	print("lumberjack at ", lj, " trail ", connect_by_trail(main.occupied[lj], wh2),
		" st1 unchanged: ", st1.inventory == before1, " st2 ", st2.inventory)
	var t = sim.trader
	t.set_slot(st2.trade, 0, "4", true, 5)  # the second settlement sells boards above 5
	t.set_slot(st1.trade, 0, "6", true, 5)  # the first one tools above 5
	for i in seconds * sim.TICKS_PER_SECOND:
		sim.step()
		if i % (60 * 16) == 60 * 16 - 1:
			print("  t=%ds st1 boards %d tools %d | st2 boards %d tools %d | gold %d | trade st1 %s st2 %s" % [
				sim.tick / 16, int(st1.inventory.get("4", 0)), int(st1.inventory.get("6", 0)),
				int(st2.inventory.get("4", 0)), int(st2.inventory.get("6", 0)), sim.gold,
				t.last_month(st1.trade), t.last_month(st2.trade)])
	print("history st1 ", st1.trade.history.slice(-3), " st2 ", st2.trade.history.slice(-3))


## A trade route between two settlements: load tools at the first, unload them at the
## second (--wait: wait at load until all 20 t are on board).
var args_scare := false
var args_routeshow := false  # --routeshow: see route_test
var args_amountback := false  # --amountback: see route_test


## --reach: the huker reaches both warehouses from where it is (its radius made huge): it
## must not go back and forth between them in one step. --restart (with --wait): the route
## stopped and started while the ship waits for tools at the first warehouse; at the second
## it must still wait for its boards there (the tools still missing belong to the first).
## --addgood (with --wait): while the ship waits for tools at the first warehouse, 10 boards
## are added to its loading there (the settlement has them): it must load them too.
## --window: the route window opened and closed again gives no orders.
func route_test(seconds: int, wait: bool, reach := false, restart := false, addgood := false,
		window := false) -> void:
	two_settlements(0)
	var sim = main.sim
	var whs: Array = sim.warehouses()
	var st1: Dictionary = sim.settlement_of(whs[0])
	var st2: Dictionary = sim.settlement_of(whs[1])
	var ship: Dictionary = sim.add_ship(sea_near(whs[0].origin, 3), {})
	var routes = sim.routes
	routes.append(ship, whs[0].id)
	routes.append(ship, whs[1].id)
	routes.add_to_resource_list(ship, 0, "6", 20)    # load 20 tools
	routes.add_to_resource_list(ship, 1, "6", -20)   # unload them
	routes.set_wait_at_load(ship, wait)
	st1.inventory["6"] = 12
	if reach:
		sim.ship_data(ship).radius = 10000
	if restart:
		routes.remove_from_resource_list(ship, 1, "6")
		routes.add_to_resource_list(ship, 1, "6", 5)  # the second loads tools as well ...
		routes.add_to_resource_list(ship, 1, "4", 10)  # ... and boards, which it lacks
		st2.inventory["4"] = 0
	var boards0 := 0
	if args_amountback:  # --amountback (with --wait): the first stop also unloads 20 of the ship's 30 boards
		ship.inv["4"] = 30
		routes.add_to_resource_list(ship, 0, "4", -20)
		st1.inventory["4"] = 0  # room for them
	print("route enabled: ", routes.enable(ship), " st1 tools ", st1.inventory.get("6"), " st2 tools ", st2.inventory.get("6"))
	if args_routeshow:  # previews (with --shot): the route set, its window open, the game paused
		main.camera.position = main.to_screen(Vector2(whs[0].origin))
		preload("res://scripts/routeconfig.gd").open(main, ship)
		return
	if window:
		var before: int = main.commands.given
		var waypoints := str(ship.route.waypoints)
		preload("res://scripts/routeconfig.gd").open(main, ship)
		print("route window: open %s, orders given %d, route unchanged %s" % [main.ui.route_window != null,
			main.commands.given - before, str(ship.route.waypoints) == waypoints])
		if main.ui.route_window != null:
			main.ui.route_window.close()
	var pirate = null
	for i in seconds * sim.TICKS_PER_SECOND:
		sim.step()
		if args_amountback and i == 20 * 16:  # the boards to unload lowered and raised again while waiting
			routes.remove_from_resource_list(ship, 0, "4")
			routes.add_to_resource_list(ship, 0, "4", -10)
			print("  t=20s boards to unload 20 -> 10, transfer %s" % [ship.route.transfer])
		if args_amountback and i == 25 * 16:
			routes.remove_from_resource_list(ship, 0, "4")
			routes.add_to_resource_list(ship, 0, "4", -20)
			print("  t=25s boards to unload 10 -> 20, transfer %s" % [ship.route.transfer])
		if args_amountback and i == 35 * 16:
			print("amountback: boards unloaded at the first stop %d (want 20), ship boards %d" % [
				int(st1.inventory.get("4", 0)) - boards0, int(ship.inv.get("4", 0))])
		if addgood and i == 20 * 16:
			st1.inventory["4"] = 30
			print("  t=20s %s transfer %s: 10 boards added to the loading" % [routes.status_text(ship), ship.route.transfer])
			routes.add_to_resource_list(ship, 0, "4", 10)
		if addgood and i % (5 * 16) == 0 and i > 20 * 16 and i <= 40 * 16:
			print("    t=%ds station %d %s transfer %s ship %s st1 boards %d" % [i / 16, ship.route.current,
				routes.status_text(ship), ship.route.transfer, ship.inv, int(st1.inventory.get("4", 0))])
		if restart and i == 20 * 16:
			print("  t=20s %s transfer %s: route stopped and started" % [routes.status_text(ship), ship.route.transfer])
			routes.disable(ship)
			routes.enable(ship)
		if restart and i % (5 * 16) == 0 and i > 20 * 16:
			print("    t=%ds station %d %s transfer %s ship %s" % [i / 16, ship.route.current,
				routes.status_text(ship), ship.route.transfer, ship.inv])
		if i == 40 * 16:
			st1.inventory["6"] = int(st1.inventory.get("6", 0)) + 15  # more tools come
		if args_scare and i == 15 * 16:  # --scare: a pirate shoots at it for 8 s, then leaves
			pirate = sim.combat.add_pirate(sea_near(sim.ship_cell(ship), 8))
			sim.combat.attack(pirate, ship)
			print("  pirate attacks at t=15s")
		if pirate != null and i == 23 * 16:
			sim.combat.stop_attack(pirate)
			sim.move_ship(pirate, sea_near(sim.ship_cell(pirate) + Vector2i(0, -60), 2))
		if i % (16 * 2) == 0 and pirate != null and i < 70 * 16:
			print("    t=%ds flight %s route on %s at %s %s" % [i / 16, ship.get("flight") != null,
				routes.enabled(ship), sim.ship_cell(ship), routes.status_text(ship)])
		if i % (10 * 16) == 10 * 16 - 1:
			print("  t=%ds %s  ship %s  st1 tools %d  st2 tools %d" % [i / 16 + 1, routes.status_text(ship),
				ship.inv, int(st1.inventory.get("6", 0)), int(st2.inventory.get("6", 0))])


func _route_watch(ship: Dictionary) -> void:
	while true:
		await main.get_tree().create_timer(5.0).timeout
		var r = ship.get("route")
		print("ROUTE ", "none" if r == null else "%s enabled %s wait %s/%s at %s %s ship %s" % [
			r.waypoints, r.enabled, r.wait_load, r.wait_unload, main.sim.ship_cell(ship),
			main.sim.routes.status_text(ship), ship.inv])


## All inhabitants of a player's settlements.
func _unreached(houses: Array) -> Dictionary:
	var out := {}  # building kind -> houses without one in reach
	for b in houses:
		for k in main.sim.providers_out_of_reach(b):
			out[k] = int(out.get(k, 0)) + 1
	return out


func _names(per_good: Dictionary) -> Dictionary:
	var out := {}
	for r in per_good:
		out[main.world.resources[r].name] = per_good[r]
	return out


func _stored(p, res: String) -> int:
	return main.sim.settlements.filter(func(st): return is_same(main.sim.owner_of(st), p)).reduce(
			func(n, st): return n + int(st.inventory.get(res, 0)), 0)


func _inhabitants_of(pid: String) -> int:
	var n := 0
	for b in main.sim.buildings:
		if main.sim.data(b).settler and main.sim.building_owner(b) == pid:
			n += int(b.inhabitants)
	return n


## How many houses lack each good (needs_missing), for --tiertimes.

## --tiertimes: what the declines cost a player: distinct houses that ever moved down, the houses
## below their best tier now and by how many tiers, the score (people x (1 + tier)) that is
## missing against every house at its best, and the house-hours spent below the best.
func _decline_cost(owner: String, houses: Array) -> String:
	var sim = main.sim
	var below := 0
	var steps := 0
	var have := 0
	var lost := 0
	for b in houses:
		var best := int(sim.best_level.get(int(b.id), int(b.level)))
		have += int(b.inhabitants) * (1 + int(b.level))
		if best > int(b.level):
			below += 1
			steps += best - int(b.level)
			lost += int(b.inhabitants) * (best - int(b.level))
	return "decline cost: %d houses ever moved down, %d below their best now (%d tiers), score %d of %d at best (%.0f%% lost), %.1f house-hours below best" % [
		sim.declined_houses.get(owner, {}).size(), below, steps, have, have + lost,
		100.0 * lost / maxf(1.0, have + lost), int(sim.below_best_months.get(owner, 0)) * sim.MONTH / float(sim.TICKS_PER_SECOND) / 3600.0]
func _unmet(houses: Array) -> Dictionary:
	var out := {}
	for b in houses:
		for r in main.sim.needs_missing(b):
			var n: String = main.world.resources[r].name
			out[n] = int(out.get(n, 0)) + 1
	return out


## --airunlog=FILE: this AI test game appended to FILE (a Markdown table per run), so that
## the AI's progress can be compared over time.
func _append_ai_run(args: Dictionary, rows: Array) -> void:
	var path := str(args.airunlog)
	var levels: PackedStringArray = str(args.get("aidiff", "")).split(",")
	var ais: Array = main.sim.players.filter(func(p): return p.get("ai", false))
	var f := FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
	if f == null:
		push_error("cannot write %s" % path)
		return
	f.seek_end()
	var git := []
	var root := ProjectSettings.globalize_path("res://")
	OS.execute("git", ["-C", root, "log", "-1", "--format=%h %s"], git)
	var dirty := []
	OS.execute("git", ["-C", root, "status", "--porcelain", "--untracked-files=no"], dirty)
	if not git.is_empty() and not dirty.is_empty() and str(dirty[0]).strip_edges() != "":
		git[0] = str(git[0]).strip_edges().left(52) + " + changes"
	f.store_line("\n## %s, %s, map %s, seed %s, %d min" % [Time.get_datetime_string_from_system().replace("T", " "),
			str(git[0]).strip_edges() if not git.is_empty() else "?", args.get("map", "?"), args.get("seed", "?"),
			int(args.run) / 60])
	f.store_line("")
	f.store_line("| minute | " + " | ".join(range(ais.size()).map(func(i): return "%s %s" % [ais[i].id, levels[i] if i < levels.size() else ""])) + " |")
	f.store_line("|---" + "|---".repeat(ais.size()) + "|")
	for r in rows:
		f.store_line(r)
	f.close()


## A full bay: the second warehouse's bay filled with idle ships (every sea tile within 11 of
## it); a route ship bound there, and the free trader sent there. Prints the route's note
## after 40 s and whether the trader's message came.
func harbour_test() -> void:
	two_settlements(0)
	var sim = main.sim
	var whs: Array = sim.warehouses()
	var told := []
	sim.message.connect(func(id, _p, v):
		if id == "TRADER_HARBOUR_FULL":
			told.append(v))
	var centre := Vector2(whs[1].origin + Vector2i.ONE)
	var blockers := 0
	for c in main.sea_cells:
		if Vector2(c).distance_to(centre) <= 11.0:
			sim.add_ship(c, {})
			blockers += 1
	var ship: Dictionary = sim.add_ship(sea_near(whs[0].origin, 3), {})
	var routes = sim.routes
	routes.append(ship, whs[0].id)
	routes.append(ship, whs[1].id)
	routes.add_to_resource_list(ship, 1, "6", -5)
	routes.enable(ship)
	routes.move_to_next(ship, true)
	print("harbour: %d ships in the second bay" % blockers)
	for i in 40 * sim.TICKS_PER_SECOND:
		sim.step()
	print("harbour route note: '%s'" % routes.full_note(ship))
	var t: Dictionary = sim.trader.create_ship(sea_near(whs[1].origin, 14))
	sim.trader.send_to_warehouse(t, whs[1])
	sim.trader.send_to_warehouse(t, whs[1])  # at once again: told only once
	print("harbour trader told %d time(s): %s" % [told.size(), told])


## The no-gold rule (sim._unpaid_month): the player's gold taken and his taxes at the lowest
## for the first half, then the taxes high again; each month what stopped and started.
func unpaid_test(seconds: int) -> void:
	var sim = main.sim
	var told := []
	sim.message.connect(func(id, point, _v):
		if id in ["BUILDINGS_UNPAID", "BUILDING_PAID_AGAIN"]:
			told.append("%s %s" % [id, point]))
	var old_tax := {}
	for st in sim.settlements:
		if st.owner == sim.me:
			old_tax[st.id] = st.tax.duplicate()
			for level in st.tax.size():
				sim.set_tax(st, level, sim.TAX_MIN)
	sim.player.gold = 0
	for i in seconds * sim.TICKS_PER_SECOND:
		sim.step()
		if i == seconds * sim.TICKS_PER_SECOND / 2:
			for st in sim.settlements:
				if old_tax.has(st.id):
					for level in st.tax.size():
						sim.set_tax(st, level, sim.TAX_MAX)
			print("  taxes up at t=%ds" % (i / sim.TICKS_PER_SECOND))
		if i % sim.MONTH == sim.MONTH - 1:
			var kinds := {}
			var shown := 0
			for b in sim.buildings:
				if b.has("unpaid"):
					kinds[b.kind] = int(kinds.get(b.kind, 0)) + 1
				if sim.status_of(b) == "unpaid":
					shown += 1
			print("t=%ds gold %d balance %d stopped %s icons %d %s" % [(i + 1) / sim.TICKS_PER_SECOND,
				int(sim.player.gold), main.ui.hud.balance(), kinds, shown, told])
			told.clear()
	main.get_tree().quit(0)
