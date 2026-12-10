extends RefCounted
## The replay test (multiplayer, step 1): every computer of a game must reach the same state
## from the same save and the same commands, or the games drift apart.
##   record: a scripted player gives commands from a save for SECS seconds; the commands and a
##           fingerprint of the state every CHECK ticks go to LOG.
##   play:   the same save, the commands of LOG at their ticks; the fingerprints are compared.
##           With --replaysaveat=S the game is saved at second S and the run ends; that save
##           played on (play again with --loadfrom=it) gives the same fingerprints every time.
##           (Not those of the unbroken run: a loaded game is not exactly the saved one, e.g. the
##           animals start anew; so after a desync or a rejoin all players load the host's save.)
## TRY.md has the commands.

const Main := preload("res://scripts/main.gd")
const CHECK := 80  # ticks between two fingerprints (5 s)
const EVERY := 160  # ticks between two orders of the scripted player (10 s)
const KINDS := ["tent", "storagetent", "lumberjack", "fisherman", "hunter", "signalfire"]

var main: Main
var rng := RandomNumberGenerator.new()  # the scripted player's choices: its own, fixed
var trails := []  # trails it laid, some of them it tears again


func _init(view: Main) -> void:
	main = view
	rng.seed = 7


## The game's state in parts: what every computer must have alike (not the view, the
## selection, the logbook, the camera).
func state() -> Dictionary:
	var parts := {}
	var sim_state: Dictionary = main.sim.save_state()
	for k in sim_state:
		parts["sim." + k] = sim_state[k]
	parts.objects = main.saves.objects_state()
	parts.roads = main.roads.keys().map(func(p): return [p.x, p.y])
	for ai in main.ais:
		parts["ai." + str(ai.player.id)] = ai.save_state()
	parts.next_id = main.next_id
	if main.scenario.active():  # what the scenario did (its variables, events left, won)
		parts.scenario = {"vars": main.scenario.vars, "events": main.scenario.events.size(), "won": main.scenario.won}
	parts.view_rng = str(main.view_rng.state)
	return parts


func fingerprint() -> Dictionary:
	var parts := state()
	var out := {}
	for k in parts:
		out[k] = JSON.stringify(parts[k], "", true, true).md5_text()
	return out


func _save_dump(path: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(state(), " ", true, true))
	f.close()
	print("replay: state of tick %d in %s" % [main.sim.tick, path])


## mode "record" or "play"; log: the file; secs: how long from the start of the save.
## out: (play) where its own fingerprints and the commands go, to be compared or played again
## (e.g. Windows against Linux).
## delay: (record) the orders wait that many ticks in the queue, as in a game of several players.
func run(mode: String, log_path: String, secs: int, save_at := -1, save_to := "", dump_at := -1, out := "", delay := 0) -> void:
	var sim = main.sim
	var c = main.commands
	c.delay = delay
	var recorded := {}
	var commands := []
	if mode == "play":
		var d = JSON.parse_string(FileAccess.get_file_as_string(log_path))
		if not d is Dictionary:
			print("replay: cannot read ", log_path)
			return
		recorded = d.checks
		commands = d.commands
	var start: int = int(recorded.get("start", sim.tick)) if mode == "play" else sim.tick
	var end_tick: int = start + secs * sim.TICKS_PER_SECOND
	var checks := {"start": start}
	c.log.clear()
	c.record = mode == "record"
	var next := 0
	while next < commands.size() and int(commands[next][0]) < sim.tick:
		next += 1  # a save played on: what was given before it is in it
	var first_bad := -1
	var compared := 0
	while sim.tick < end_tick:
		if mode == "record" and sim.tick > start and (sim.tick - start) % EVERY == 0:
			_order()
		c.run_due()
		while next < commands.size() and int(commands[next][0]) == sim.tick:
			var e: Array = commands[next]
			c.execute(str(e[3]) if e.size() > 3 else sim.LOCAL, str(e[1]), JSON.parse_string(str(e[2])))
			next += 1
		if sim.tick == dump_at:
			_save_dump(log_path + ".tick%d.json" % sim.tick)
		if (sim.tick - start) % CHECK == 0:
			var fp := fingerprint()
			checks[str(sim.tick)] = fp
			if mode == "play" and recorded.has(str(sim.tick)):
				compared += 1
				var bad := _differs(recorded[str(sim.tick)], fp)
				if not bad.is_empty() and first_bad < 0:
					first_bad = sim.tick
					print("replay: DIFFERENT at tick %d (second %d): %s" % [sim.tick, (sim.tick - start) / 16, ", ".join(bad)])
		if save_at >= 0 and sim.tick == start + save_at * sim.TICKS_PER_SECOND:
			main.saves.save_game(save_to)
			print("replay: saved at tick %d to %s" % [sim.tick, save_to])
			break
		sim.step()
		main.scenario.tick()  # as the game (_run_ticks): a tutorial's supplies, its events
	c.record = false
	c.delay = 0
	if mode == "record" or out != "":
		var path := log_path if mode == "record" else out
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(JSON.stringify({"checks": checks, "commands": c.log if mode == "record" else commands}, "", false, true))
		f.close()
		print("replay: %d commands, %d fingerprints, ticks %d-%d in %s" % [(c.log if mode == "record" else commands).size(),
			checks.size() - 1, start, sim.tick, path])
	if mode == "play":
		print("replay: %s: %d fingerprints compared up to tick %d%s" % ["SAME" if first_bad < 0 else "DIFFERENT",
			compared, sim.tick, "" if first_bad < 0 else ", first difference at tick %d" % first_bad])


static func _differs(a: Dictionary, b: Dictionary) -> Array:
	var bad := []
	for k in a:
		if str(b.get(k, "")) != str(a[k]):
			bad.append(k)
	for k in b:
		if not a.has(k):
			bad.append(k)
	return bad


# --- the scripted player: an order every EVERY ticks, through main.commands.give ------------------

func _order() -> void:
	var sim = main.sim
	var st = sim.first_settlement()
	var my_ships: Array = sim.ships.filter(func(s): return str(s.get("owner", "")) == sim.me and not s.get("removed", false))
	match rng.randi_range(0, 7):
		0, 1:
			if st != null:
				var kind: String = KINDS[rng.randi_range(0, KINDS.size() - 1)]
				var spot = _spot(st, func(p): return main.can_build(kind, p, 45, true, sim.me))
				if spot != null:
					main.commands.give("build", [kind, spot.x, spot.y, 45, ""])
		2:
			if st != null:
				var tiles := []
				var p = _spot(st, func(q): return main._road_ok(q) and not main.roads.has(q))
				while p != null and tiles.size() < 4 and st.area.has(p) and main._road_ok(p) and not main.roads.has(p):
					tiles.append([p.x, p.y])
					p += Vector2i(1, 0)
				if not tiles.is_empty():
					main.commands.give("trails", [tiles])
					trails.append(tiles)
		3:
			if not trails.is_empty():
				main.commands.give("tear", [trails.pop_at(rng.randi_range(0, trails.size() - 1))])
			elif st != null:
				var t = _spot(st, func(q): return main._tree_ok(q))
				if t != null:
					main.commands.give("trees", [[[t.x, t.y]]])
		4:
			if st != null:
				main.commands.give("tax", [int(st.id), 0, [0.5, 1.0, 1.5][rng.randi_range(0, 2)]])
		5:
			if not my_ships.is_empty():
				var s: Dictionary = my_ships[rng.randi_range(0, my_ships.size() - 1)]
				var at: Vector2i = sim.ship_cell(s) + Vector2i(rng.randi_range(-15, 15), rng.randi_range(-15, 15))
				main.commands.give("sail", [int(s.id), at.x, at.y])
		7:
			var what: String = ["speed_up", "speed_down", "chat"][rng.randi_range(0, 2)]
			main.commands.give(what, ["hello"] if what == "chat" else [])
		6:
			if st != null:
				main.commands.give("trade_slot", [int(st.id), rng.randi_range(0, 2), ["4", "5", "6"][rng.randi_range(0, 2)],
					rng.randf() < 0.5, rng.randi_range(0, 50)])


## A tile of the settlement where ok holds, from a place drawn at random; null if none.
func _spot(st: Dictionary, ok: Callable):
	var tiles: Array = st.area.keys()
	if tiles.is_empty():
		return null
	tiles.sort()
	var from := rng.randi_range(0, tiles.size() - 1)
	for i in mini(tiles.size(), 400):
		var p: Vector2i = tiles[(from + i * 37) % tiles.size()]
		if ok.call(p):
			return p
	return null
