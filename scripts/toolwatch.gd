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
const CHAIN := ["mine", "charcoalburner", "smeltery", "toolmaker"]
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
		if can_recover(have, need):
			return  # a toolmaker (standing, or built with the tools left) will make them: wait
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
			main.ui.add_custom(Lang.t("Without the free trader only a toolmaker makes tools. Building him, the mine, the charcoal burner and the smeltery takes {need} tools: keep them (you have {have}).",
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
		if not _owns(kind):
			var costs: Dictionary = main.world.buildings[kind].costs
			tools += int(costs.get(TOOLS, 0))
			bricks += int(costs.get(BRICKS, 0))
	if bricks > _owned(BRICKS):  # bricks to make first
		for kind in BRICK_MAKERS:
			if not _owns(kind):
				tools += int(main.world.buildings[kind].costs.get(TOOLS, 0))
	return tools


func tools_owned() -> int:
	return _owned(TOOLS)


## Whether the chain can still be completed: building its missing buildings one by one with
## the tools there are and those the toolmaker makes meanwhile, the toolmaker first (with 2
## tools left and ingots, charcoal and boards in stock, he makes the tools for the mine).
## Bricks and boards for the buildings are not counted: a late "Game over" is better than a
## wrong one.
func can_recover(have: int, need: int) -> bool:
	var built := {}
	var spent := 0
	var order: Array = ["toolmaker"] + CHAIN.filter(func(k): return k != "toolmaker")
	while true:
		var budget := have + tools_to_come(built) - spent
		if budget + spent >= need:
			return true
		var added := false
		for kind in order:
			if _owns(kind) or built.has(kind):
				continue
			var cost := int(main.world.buildings[kind].costs.get(TOOLS, 0))
			if cost <= budget:
				built[kind] = true
				spent += cost
				added = true
				break
		if not added:
			return false
	return false


## The tools still on their way or to be made from the goods the player has: in his
## buildings' and carriers' stock, in production now, and (rather too many than too few:
## a wrong "Game over" is worse than a late one) what the chain buildings he owns, or would
## have built (planned: kind -> true), can make of the boards, charcoal, iron ore and ingots
## he has anywhere.
func tools_to_come(planned := {}) -> int:
	var sim = main.sim
	var goods := {}
	for r in [TOOLS, BOARDS, CHARCOAL, ORE, INGOTS]:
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
	var tools: int = goods[TOOLS] - _owned(TOOLS)
	# what a working producer keeps bringing: ore from a mine whose deposit is not used up,
	# boards from a lumberjack (the trees grow again)
	var has := func(kind): return _owns(kind) or planned.has(kind)
	if _works("mine") or planned.has("mine"):
		goods[ORE] = ENDLESS
	if _owns("lumberjack"):
		goods[BOARDS] = ENDLESS
	if has.call("charcoalburner"):
		goods[CHARCOAL] += 2 * (goods[BOARDS] / 3)
	if has.call("smeltery"):
		goods[INGOTS] += 3 * mini(goods[ORE] / 2, goods[CHARCOAL])
	if has.call("toolmaker"):
		tools += 2 * mini(goods[BOARDS], mini(goods[CHARCOAL], goods[INGOTS]))
	return mini(tools, ENDLESS)


## The player has a building of kind that has not switched itself off (a mine at an empty deposit).
func _works(kind: String) -> bool:
	var sim = main.sim
	for b in sim.by_kind.get(kind, []):
		if not b.get("removed", false) and sim.building_owner(b) == sim.me \
				and b.get("lines", []).any(func(p): return not p.get("paused", false)):
			return true
	return false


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
	var text := Lang.t("You have {have} tools and no way to make more. Without the free trader only a toolmaker makes tools; the buildings his chain still lacks (mine, charcoal burner, smeltery or toolmaker) need {need} tools to build. No other player can sell you any.",
			{"have": have, "need": need})
	if Net.active():
		main.ui.add_custom(text, null, 60.0)
		return
	var rate: int = main.tick_rate if main.tick_rate > 0 else 16
	main.set_speed(0)
	preload("res://scripts/dialogs.gd").confirm(main, "Game over", text + "\n\n" + Lang.t("Return to the main menu?"),
			func(): main.get_tree().change_scene_to_file("res://scenes/menu.tscn"), true,
			func(): main.set_speed(rate))
