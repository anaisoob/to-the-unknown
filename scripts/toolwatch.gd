extends RefCounted
## Without the free trader only a toolmaker makes tools, and its chain costs tools to build
## (mine, charcoal burner, smeltery, toolmaker; the clay pit and brickyard for their bricks).
## A player who spends the tools that chain needs can never build again: warn while there
## is still time, and end the game when it has come to that (no other player to buy from).
## View side, for the local player only; looked at every few seconds, over the player's own
## settlements and ships (a handful of dictionaries).

const TOOLS := "6"
const BRICKS := "7"
const BOARDS := "4"
const CHARCOAL := "23"
const ORE := "25"
const INGOTS := "26"
const ENDLESS := 1 << 24  # a good a working producer keeps making
# (the lumberjack too: the burner and the toolmaker burn boards, a chain without one stops)
const CHAIN := ["mine", "charcoalburner", "smeltery", "toolmaker", "lumberjack"]
const BRICK_MAKERS := ["claypit", "brickyard"]
const SPARE := 4          # warn when no more than this many tools are left above the chain's need
const EVERY_MSEC := 3000

var main
var _next := 0
var _warned := false
var _over := false


func _init(main_node) -> void:
	main = main_node


func tick() -> void:
	var now := Time.get_ticks_msec()
	if now < _next:
		return
	_next = now + EVERY_MSEC
	if _over or not applies():
		return
	var need := chain_need()
	if need <= 0:
		return
	var have := tools_owned()
	if have < need:
		if can_recover():
			return  # built in the right order, the chain still makes the tools: wait
		if others_to_trade():
			if not _warned:
				_warned = true
				main.ui.add_custom(Lang.t("You have {have} tools, the toolmaker's buildings need {need}. Buy tools from another player's warehouse with a ship.",
						{"have": have, "need": need}), null, 60.0)
		else:
			_game_over(have, need)
	elif have <= need + SPARE:
		if not _warned:
			_warned = true
			main.ui.add_custom(Lang.t("Without the free trader only a toolmaker makes tools. The buildings his chain still lacks take {need} tools: keep them (you have {have}).",
					{"have": have, "need": need}), null, 60.0)
	elif have > need + SPARE + 2:
		_warned = false


## A free game without the free trader (a scenario brings its own rules), once settled.
func applies() -> bool:
	var sim = main.sim
	if sim == null or not sim.trader.ships.is_empty() or DisplayServer.get_name() == "headless":
		return false  # (headless: the test games must not stop at a window)
	if main.scenario != null and str(main.scenario.get("file")) != "":
		return false
	return sim.settlements.any(func(st): return st.owner == sim.me)


## The tools still needed to build the missing buildings of the tool chain; 0 once the player
## has all of them (a toolmaker alone makes nothing without the mine, burner and smeltery).
func chain_need() -> int:
	var tools := 0
	var bricks := 0
	for kind in CHAIN:
		if not _producing(kind):  # (a mine at an empty deposit is one to build anew)
			var costs: Dictionary = main.world.buildings[kind].costs
			tools += int(costs.get(TOOLS, 0))
			bricks += int(costs.get(BRICKS, 0))
	if bricks > _owned(BRICKS):  # bricks to make first
		for kind in BRICK_MAKERS:
			if not _producing(kind):
				tools += int(main.world.buildings[kind].costs.get(TOOLS, 0))
	return tools


func tools_owned() -> int:
	return _owned(TOOLS)


## Whether the player can still come to a working tool chain on his own: some order of
## building the missing producers (the chain, the clay pit and brickyard, a lumberjack) that
## he can pay at each step with the tools, bricks and boards he has and those his producers,
## standing or built before, make of the goods at hand. Order matters (a charcoal burner
## first lets a standing toolmaker make the tools for the mine), so every set of buildings is
## tried (seven kinds: 128 sets, a few times a minute). Gold and the deposits are not looked
## at: a late "Game over" is better than a wrong one.
func can_recover(_have := 0, _need := 0) -> bool:
	var stock := _stock()
	var kinds: Array = BUILDERS.filter(func(k): return not _producing(k))
	var reached := {0: true}
	var todo := [0]
	while not todo.is_empty():
		var set: int = todo.pop_back()
		var built := {}
		for i in kinds.size():
			if set & (1 << i):
				built[kinds[i]] = true
		if FOREVER.all(func(k): return _producing(k) or built.has(k)):
			return true
		for i in kinds.size():
			var next := set | (1 << i)
			if next != set and not reached.has(next) and _affordable(stock, built, kinds[i]):
				reached[next] = true
				todo.append(next)
	return false


## The kinds whose costs the search pays, and those that keep tools coming for ever.
const BUILDERS := ["lumberjack", "toolmaker", "charcoalburner", "smeltery", "mine", "claypit", "brickyard"]
const FOREVER := ["lumberjack", "toolmaker", "charcoalburner", "smeltery", "mine"]
const CLAY := "21"


## What the player has of the goods that count, in his settlements, ships, buildings and
## carriers, and in production now.
func _stock() -> Dictionary:
	var sim = main.sim
	var goods := {}
	for r in [TOOLS, BRICKS, BOARDS, CHARCOAL, ORE, INGOTS, CLAY]:
		goods[r] = _owned(r)
	for b in sim.buildings:
		if b.get("removed", false) or sim.is_storage(b) or sim.building_owner(b) != sim.me:
			continue
		for r in goods:
			goods[r] += int(b.inv.get(r, 0))
		for p in b.get("lines", []):
			if p.state == "producing":
				for r in goods:
					goods[r] += int(p.line.produces.get(r, 0))
	for u in sim.units:
		var home = u.get("home")
		if home != null and sim.building_owner(home) == sim.me:
			for r in goods:
				goods[r] += int(u.inv.get(r, 0))
	return goods


## A building of kind the player has that works (a mine or clay pit not at an empty deposit).
func _producing(kind: String) -> bool:
	return _works(kind) if kind in ["mine", "claypit"] else _owns(kind)


## Whether, with the producers he has and those in built, the player can pay for kind too.
func _affordable(stock: Dictionary, built: Dictionary, kind: String) -> bool:
	var has := func(k): return _producing(k) or built.has(k)
	var spent := {}
	for k in built.keys() + [kind]:
		for r in main.world.buildings[k].costs:
			spent[r] = int(spent.get(r, 0)) + int(main.world.buildings[k].costs[r])
	var boards: int = ENDLESS if has.call("lumberjack") else int(stock[BOARDS]) - int(spent.get(BOARDS, 0))
	if boards < 0:
		return false
	var clay: int = ENDLESS if has.call("claypit") else int(stock[CLAY])
	var bricks: int = int(stock[BRICKS]) + (clay if has.call("brickyard") else 0) - int(spent.get(BRICKS, 0))
	if bricks < 0:
		return false
	var tools: int = int(stock[TOOLS]) - int(spent.get(TOOLS, 0))
	if tools >= 0:
		return true
	if not has.call("toolmaker"):
		return false
	var made := 2 * _batches(boards, int(stock[CHARCOAL]), ENDLESS if has.call("mine") else int(stock[ORE]),
			int(stock[INGOTS]), has.call("charcoalburner"), has.call("smeltery"))
	return tools + made >= 0


## How many times the toolmaker can work (1 board, 1 charcoal, 1 ingot: 2 tools) with these
## boards, charcoal, ore and ingots, making the missing charcoal (3 boards: 2) and ingots
## (2 ore and 1 charcoal: 3) if he has the burner and the smeltery.
func _batches(boards: int, charcoal: int, ore: int, ingots: int, burner: bool, smeltery: bool) -> int:
	var lo := 0
	var hi := mini(boards, ENDLESS)
	while lo < hi:
		var k := (lo + hi + 1) / 2
		var smelt := ceili(maxi(0, k - ingots) / 3.0)
		var burn := ceili(maxi(0, k + smelt - charcoal) / 2.0)
		var ok := (smelt == 0 or (smeltery and 2 * smelt <= ore)) and (burn == 0 or burner) \
				and k + 3 * burn <= boards
		if ok:
			lo = k
		else:
			hi = k - 1
	return lo


## The tools the player's producers can still make of the goods at hand (a report for tests).
func tools_to_come() -> int:
	var st := _stock()
	if not _producing("toolmaker"):
		return int(st[TOOLS]) - _owned(TOOLS)
	return int(st[TOOLS]) - _owned(TOOLS) + 2 * _batches(ENDLESS if _producing("lumberjack") else int(st[BOARDS]),
			int(st[CHARCOAL]), ENDLESS if _producing("mine") else int(st[ORE]), int(st[INGOTS]),
			_producing("charcoalburner"), _producing("smeltery"))


## The player has a building of kind that has not switched itself off (a mine at an empty deposit).
func _works(kind: String) -> bool:
	var sim = main.sim
	for b in sim.by_kind.get(kind, []):
		if not b.get("removed", false) and sim.building_owner(b) == sim.me \
				and b.get("lines", []).any(func(p): return not p.get("paused", false) or _can_resume(b, p)):
			return true
	return false


## A line the player paused himself that still has its raw material (a mine at a deposit that
## is not used up): switched on again for nothing.
func _can_resume(b: Dictionary, p: Dictionary) -> bool:
	for r in p.line.consumes:
		if main.sim.amount(b, r) < int(p.line.consumes[r]):
			return false
	return true


## Another player (AI or human) with a settlement: tools may be bought at his warehouse.
func others_to_trade() -> bool:
	var sim = main.sim
	return sim.settlements.any(func(st): return st.owner != sim.me)


func _owns(kind: String) -> bool:
	var sim = main.sim
	for b in sim.by_kind.get(kind, []):
		if not b.get("removed", false) and sim.building_owner(b) == sim.me:
			return true
	return false


func _owned(res: String) -> int:
	var sim = main.sim
	var n := 0
	for st in sim.settlements:
		if st.owner == sim.me:
			n += int(st.inventory.get(res, 0))
	for ship in sim.ships:
		if str(ship.get("owner", sim.LOCAL)) == sim.me and not ship.get("removed", false):
			n += int(ship.inv.get(res, 0))
	return n


## As ships.gd's last ship gone: a game of one player asks whether to go back to the main
## menu (Cancel plays on); in a network game the others play on.
func _game_over(have: int, need: int) -> void:
	_over = true
	Audio.play_ui("lose.ogg", 0.7, "sounds/events/scenario")
	var text := Lang.t("You have {have} tools and no way to make more. Without the free trader only a toolmaker makes tools; the buildings his chain still lacks (lumberjack, mine, charcoal burner, smeltery, toolmaker, or clay pit and brickyard for their bricks) need {need} tools to build. No other player can sell you any.",
			{"have": have, "need": need})
	if Net.active():
		main.ui.add_custom(text, null, 60.0)
		return
	var rate: int = main.tick_rate if main.tick_rate > 0 else 16
	main.set_speed(0)
	preload("res://scripts/dialogs.gd").confirm(main, "Game over", text + "\n\n" + Lang.t("Return to the main menu?"),
			func(): main.get_tree().change_scene_to_file("res://scenes/menu.tscn"), true,
			func(): main.set_speed(rate))
