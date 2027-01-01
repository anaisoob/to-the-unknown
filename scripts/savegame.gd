extends RefCounted
## Saved games (JSON): quicksaves and autosaves (every AutosaveInterval minutes), of which
## the last QuicksaveMaxCount and AutosaveMaxCount stay, and those with a name. Each begins
## with its details (SavegameManager.write_metadata): the version, how often the game was
## saved and a picture of it.

const Main := preload("res://scripts/main.gd")
const Maps := preload("res://scripts/maps.gd")

var main: Main  # the view this belongs to

const OLD_QUICKSAVE := "user://quicksave.json"  # the one quicksave there was before 2026-12-01
const QUICKSAVE_DIR := "user://quicksave"
const SCREEN_WIDTH := 290             # savegame_screenshot_width
const HEAD_BYTES := 400000            # what is read of a game for its details
## 2: the merchants tier (0.2). 3: meat and bread, the tiers' new needs (0.3). A game saved by
## a newer version is not loaded: what it holds (tiers, buildings, goods) the older program does
## not know, and 0.1.1 crashed on such a game. 4: escorts of the computer players, towers
## switched off, the unexplored map (0.4).
const SAVE_VERSION := 4
const AUTOSAVE_DIR := "user://autosave"
const SAVE_DIR := "user://saves"      # games saved with a name (pause menu)
const NET_DIR := "user://net/"        # the host's game all load (net.gd HOST_SAVE, CLIENT_SAVE)
static var net_kept := {}              # what counted as saved before such a load (keep_for_net)

var autosave_seconds := -1.0  # real time, as UH's ExtScheduler; -1: the setting; --autosave-every=S
var loaded_version := SAVE_VERSION  # the version of the save being loaded (old formats migrate)
var _recoloured := {}  # house set -> how many of an old game's took their next colour (_saved_set)
var counter := 0  # Session.savecounter: how often this game was saved
var saved_tick := -1  # the tick this game was last saved or loaded at (-1: never)
var saved_orders := 0  # main.commands.given then
## Game time that may pass after a save without asking again (the game runs on behind the
## closed menu: a save, then quitting a moment later, asked to save once more).
const UNSAVED_AFTER := 60 * 16
var named_path := ""  # the named save this game was last saved to or loaded from ("": none)
var _screen: Image  # the game as it was before the open dialogs
var _autosave_timer := 0.0
var _autosave_failure_reported := false
## The port's: an autosave is written on a thread (a big game's JSON took ~200 ms of a frame,
## his slow-frame log); [path, part, message, t0] of the one being written.
var _writer: Thread = null
var _writing := []


func _init(view: Main) -> void:
	main = view


## SavegameManager.get_saves: every saved game, newest first, as
## {"path", "name", "time" (unix seconds)}.
static func list_saves() -> Array:
	var out := []
	if FileAccess.file_exists(OLD_QUICKSAVE):
		out.append({"path": OLD_QUICKSAVE, "name": "Quicksave",
			"time": FileAccess.get_modified_time(OLD_QUICKSAVE)})
	for dir in [AUTOSAVE_DIR, QUICKSAVE_DIR, SAVE_DIR]:
		if not DirAccess.dir_exists_absolute(dir):
			continue
		for f in DirAccess.get_files_at(dir):
			if not f.ends_with(".json"):
				continue
			var path: String = dir.path_join(f)
			var name := f.get_basename()
			if dir == AUTOSAVE_DIR or dir == QUICKSAVE_DIR:
				name = "Autosave" if dir == AUTOSAVE_DIR else "Quicksave"
			out.append({"path": path, "name": name, "time": FileAccess.get_modified_time(path)})
	for s in out:
		if s.name in ["Autosave", "Quicksave"]:
			s.name = "%s %s" % [Lang.t(s.name), time_text(int(s.time))]
	out.sort_custom(func(a, b): return int(a.time) > int(b.time) or (a.time == b.time and str(a.path) > str(b.path)))
	return out


static func time_text(unix: int) -> String:
	return Time.get_datetime_string_from_unix_time(unix + int(Time.get_time_zone_from_system().bias) * 60, true)


## SavegameManager.get_metadata: {"version", "counter" (-1: not told), "screen" (an Image or
## null)} from the beginning of the file, without reading the whole game.
static func details(path: String) -> Dictionary:
	var out := {"version": 0, "counter": -1, "screen": null}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return out
	var head := f.get_buffer(mini(HEAD_BYTES, f.get_length())).get_string_from_ascii()
	out.version = int(_head_value(head, "version"))
	if _head_value(head, "savecounter") != "":
		out.counter = int(_head_value(head, "savecounter"))
	var data := _head_value(head, "screen")
	if data != "":
		var image := Image.new()
		if image.load_jpg_from_buffer(Marshalls.base64_to_raw(data)) == OK:
			out.screen = image
	return out


## A value of the first level, written before the game's data.
static func _head_value(head: String, key: String) -> String:
	var stop := head.find("\"map\":")
	if stop < 0:
		stop = head.length()
	var i := head.find("\"%s\":" % key)
	if i < 0 or i >= stop:
		return ""
	i += key.length() + 3
	var end := head.find(",", i)
	if end < 0:
		return ""
	return head.substr(i, end - i).trim_prefix("\"").trim_suffix("\"")


## SavegameManager._write_screenshot: what the window shows now. Called before a dialog
## opens, so that the picture shows the game.
func take_screen() -> void:
	_screen = null
	if DisplayServer.get_name() == "headless":
		return
	var image := main.get_viewport().get_texture().get_image()
	if image == null or image.get_width() == 0:
		return
	image.convert(Image.FORMAT_RGB8)
	image.resize(SCREEN_WIDTH, maxi(1, image.get_height() * SCREEN_WIDTH / image.get_width()), Image.INTERPOLATE_LANCZOS)
	_screen = image


## Session.quicksave and save_on_quit: a new quicksave; the oldest beyond QuicksaveMaxCount go.
func quicksave(message := "QUICKSAVE") -> bool:
	DirAccess.make_dir_recursive_absolute(QUICKSAVE_DIR)
	if not save_game(_new_path(QUICKSAVE_DIR, "quicksave-"), message):
		return false
	_delete_dispensable(QUICKSAVE_DIR, "quicksave-", preload("res://scripts/settings.gd").autosave_settings()[2])
	return true


## _load_last_quicksave: the newest one, or "".
static func newest_quicksave() -> String:
	if DirAccess.dir_exists_absolute(QUICKSAVE_DIR):
		var files := Array(DirAccess.get_files_at(QUICKSAVE_DIR)).filter(
				func(f): return f.begins_with("quicksave-") and f.ends_with(".json"))
		_oldest_first(QUICKSAVE_DIR, files)
		if not files.is_empty():
			return QUICKSAVE_DIR.path_join(files[-1])
	return OLD_QUICKSAVE if FileAccess.file_exists(OLD_QUICKSAVE) else ""


static func _stamp() -> String:
	return Time.get_datetime_string_from_system().replace("T", "--").replace(":", "-")


## prefix + the time, made unique: a second save in the same second gets _02, _03 ... (sorted
## after the first: "_" comes after the "." of ".json"), so it does not overwrite the first.
## The number goes on after the highest of that second still there: a free name of one
## deleted meanwhile would sort before the others and go as the oldest at once.
static func _new_path(dir: String, prefix: String) -> String:
	var name := prefix + _stamp()
	var base := dir.path_join(name)
	var last := 0
	if DirAccess.dir_exists_absolute(dir):
		for f in DirAccess.get_files_at(dir):
			if f == name + ".json":
				last = maxi(last, 1)
			elif f.begins_with(name + "_") and f.ends_with(".json"):
				var n := f.trim_prefix(name + "_").trim_suffix(".json")
				if n.is_valid_int():
					last = maxi(last, int(n))
	return base + ".json" if last == 0 else "%s_%02d.json" % [base, last + 1]


## By the time they were written, the name (its local time) after it: in the hour that comes
## twice when the clocks go back, the names alone would put the newest first.
static func _oldest_first(dir: String, files: Array) -> void:
	var at := {}
	for f in files:
		at[f] = FileAccess.get_modified_time(dir.path_join(f))
	files.sort_custom(func(a, b): return at[a] < at[b] or (at[a] == at[b] and a < b))


## delete_dispensable_savegames.
static func _delete_dispensable(dir: String, prefix: String, keep: int) -> void:
	var files := Array(DirAccess.get_files_at(dir)).filter(
			func(f): return f.begins_with(prefix) and f.ends_with(".json"))
	_oldest_first(dir, files)
	for f in files.slice(0, maxi(0, files.size() - keep)):
		DirAccess.remove_absolute(dir.path_join(f))


## SavegameManager.get_newest_save: what "Continue" loads, or "".
static func newest_save() -> String:
	var saves := list_saves()
	return "" if saves.is_empty() else saves[0].path


## Called every frame with the real time passed.
func tick(delta: float) -> void:
	# Session.reset_autosave: AutosaveInterval minutes, 0 = no autosave (read each frame: a
	# change in the settings applies at once)
	var every := autosave_seconds
	if every < 0:
		every = float(preload("res://scripts/settings.gd").autosave_settings()[0]) * 60.0
	if every <= 0:
		_autosave_timer = 0.0
		return
	if _writer != null and not _writer.is_alive():
		finish_writing()
	_autosave_timer += delta
	if _autosave_timer >= every:
		_autosave_timer = 0.0
		autosave()


## SPSession.autosave: only while the game runs; the oldest beyond 10 are deleted.
func autosave() -> void:
	if main.editor != null:  # EditorSession.autosave: the map
		main.editor.autosave()
		return
	if main.tick_rate == 0:
		return
	if _writer != null:
		return  # the last one is still being written
	DirAccess.make_dir_recursive_absolute(AUTOSAVE_DIR)
	if not save_game(_new_path(AUTOSAVE_DIR, "autosave-"), "AUTOSAVE", true):
		_autosave_failed()


func _autosave_failed() -> void:
	if not _autosave_failure_reported:
		_autosave_failure_reported = true  # tell once per game, not every interval
		main.ui.show_toast("Your game has not been saved.")


## Waits for the autosave on its thread, then puts it in place (or reports it failed).
func finish_writing() -> void:
	if _writer == null:
		return
	var ok: bool = _writer.wait_to_finish()
	_writer = null
	var path: String = _writing[0]
	var part: String = _writing[1]
	if not ok or DirAccess.rename_absolute(part, path) != OK:
		DirAccess.remove_absolute(part)
		# not saved after all: quitting or loading another game asks again
		counter = _writing[4]
		saved_tick = _writing[5]
		saved_orders = _writing[6]
		_autosave_failed()
		return
	if _read[0] == path:
		_read = ["", {}]
	_delete_dispensable(AUTOSAVE_DIR, "autosave-", preload("res://scripts/settings.gd").autosave_settings()[1])
	main.ui.add_message(_writing[2])


static func _write_file(data: Dictionary, part: String) -> bool:
	var f := FileAccess.open(part, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(_with_checksum(JSON.stringify(data, "", false, true)))
	var ok := f.get_error() == OK
	f.close()
	return ok


## The map's objects as they are saved (also the replay test's state).
func objects_state() -> Array:
	var objs := []
	for o in main.objects:
		var entry := {"id": o.id, "kind": o.kind, "set": o.set, "origin": [o.origin.x, o.origin.y],
			"rot": o.rot, "look": o.get("look", 0)}
		if o.has("lines"):
			entry.sim = main.sim.save_building(o)
		if o.has("vanish_at"):  # rubble (Rubble.save: its remaining ticks)
			entry.vanish_at = o.vanish_at
		objs.append(entry)
	return objs


func save_game(path: String, message := "QUICKSAVE", background := false) -> bool:
	if not background:
		finish_writing()  # (an autosave on its way goes first)
	var t0 := Time.get_ticks_usec()
	if not main.pause_menu.is_open() and not main.quitting():
		take_screen()  # else the one from before the pause menu
	var objs := objects_state()
	var data := {  # the details first, see details()
		"version": SAVE_VERSION, "savecounter": counter + 1,
		"screen": Marshalls.raw_to_base64(_screen.save_jpg_to_buffer(0.85)) if _screen != null else "",
		"map": main.world.map, "sim": main.sim.save_state(), "objects": objs,
		"player": {"name": main.player_name, "color": main.player_color_id},
		"logbook": main.logbook.save_state(),
		"scenario": main.scenario.save_state(),
		"ai": main.ais.map(func(ai): return ai.save_state()),
		"roads": main.roads.keys().map(func(p): return [p.x, p.y]),
		"view": {"rot": main.view_rot, "camera": [main.to_tile(main.camera.position).x, main.to_tile(main.camera.position).y],
			"zoom": main.view_zoom(), "speed": main.speed_to_save(), "next_id": main.next_id,
			"rng": str(main.view_rng.state), "settlement": int(main.last_settlement.id) if main.last_settlement != null else -1, "groups": main.multi.save_state(), "selected": main.multi.save_selected(), "tab": main.ui.tab_index, "resbar": main.ui.hud.save_resbar()},
	}
	if Maps.is_user_map(str(main.world.map)):  # last: the details are read from the beginning
		data.map_data = {"map": main.world.map, "ground": main.world.ground, "sea": main.world.sea,
			"bounds": main.world.bounds}
	# beside the old game, which goes only when everything is written
	var part := path + ".part"
	if background:  # a copy the game does not change meanwhile; the thread makes the text
		_writer = Thread.new()
		# (and what the game counted as saved before: back to it if the writing fails)
		_writing = [path, part, message, t0, counter, saved_tick, saved_orders]
		_writer.start(_write_file.bind(data.duplicate(true), part))
		counter += 1
		saved_tick = main.sim.tick
		saved_orders = main.commands.given
		preload("res://scripts/perflog.gd").timed("autosave", t0)  # (this frame's part)
		return true
	var ok := _write_file(data, part)
	if not ok or DirAccess.rename_absolute(part, path) != OK:
		DirAccess.remove_absolute(part)
		return false
	if _read[0] == path:
		_read = ["", {}]  # what was read of it is old now
	counter += 1
	saved_tick = main.sim.tick
	saved_orders = main.commands.given
	preload("res://scripts/perflog.gd").timed({"AUTOSAVE": "autosave", "QUICKSAVE": "quicksave"}.get(message, "saving"), t0)
	if path.begins_with(SAVE_DIR):
		named_path = path
	if message != "":
		main.ui.add_message(message)
	return true


## Before all computers of a network game load the host's game again (net.gd).
func keep_for_net() -> void:
	finish_writing()
	net_kept = {"path": named_path, "tick": saved_tick, "orders": main.commands.given - saved_orders}


## Whether something would be lost (asked before quitting or loading another): an order
## given since the game was last saved or loaded, or more than a minute of game time.
func unsaved() -> bool:
	finish_writing()  # an autosave still being written counts only once it is in place
	if saved_tick < 0:
		return true
	return main.commands.given != saved_orders or main.sim.tick - saved_tick > UNSAVED_AFTER


## Tower._refresh_tier_appearance: a building saved before its tier got its own images takes
## them (here of every kind: also the churches), and one whose images are gone others.
func _saved_set(e: Dictionary) -> String:
	var d: Dictionary = main.world.buildings.get(e.kind, {})
	if loaded_version < 4 and d.has("recolours") and d.recolours.has(e.set):
		# a town from before the merchants' houses and churches had several looks takes them too, in turn
		var colours: Array = d.recolours[e.set]
		_recoloured[e.set] = int(_recoloured.get(e.set, -1)) + 1
		return colours[_recoloured[e.set] % colours.size()]
	if not d.has("level_weights") or d.settler or not e.has("look"):
		return e.set
	var levels: Array = d.level_weights
	var weights: Dictionary = levels[clampi(int(e.look), 0, levels.size() - 1)]
	if weights.has(e.set):
		return e.set
	return weights.keys()[0]


static var _read := ["", {}]  # the game that is being loaded: it is asked for several times


## The contents of a saved game, {} when it cannot be read (broken, not a saved game).
static func read(path: String) -> Dictionary:
	if _read[0] != path:
		_read = [path, {}]
		var json := JSON.new()
		var text := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
		if text != "" and _checksum_ok(text) and json.parse(text) == OK \
				and json.data is Dictionary and complete(json.data) \
				and int(json.data.get("version", 0)) <= SAVE_VERSION:
			_read[1] = json.data
	return _read[1]


## The save's text with the SHA-256 of the rest at its start: a file damaged on the disk, cut
## off or changed by hand is refused when loaded instead of stopping the game.
const CHECKSUM_HEAD := "{\"checksum\": \""


static func _with_checksum(body: String) -> String:
	return CHECKSUM_HEAD + body.sha256_text() + "\", " + body.substr(1)


## A save without a checksum (0.1) is taken as it is (complete() still looks at it).
static func _checksum_ok(text: String) -> bool:
	if not text.begins_with(CHECKSUM_HEAD):
		return true
	var start := CHECKSUM_HEAD.length()
	var body := "{" + text.substr(start + 64 + 3)
	return text.substr(start, 64) == body.sha256_text() and text.substr(start + 64, 3) == "\", "


## Whether a save holds all load_game reads without a default (a cut-off or hand-made file
## is refused with the "could not be started" message instead of stopping the game).
static func complete(d: Dictionary) -> bool:
	if not (d.get("sim") is Dictionary and d.get("view") is Dictionary and d.get("objects") is Array
			and d.get("roads") is Array and d.has("map")):
		return false
	var sim: Dictionary = d.sim
	var view: Dictionary = d.view
	if not ["tick", "gold", "rng", "next_unit", "next_costs"].all(func(k): return sim.has(k)):
		return false
	if sim.get("settlements") is Array:
		for e in sim.settlements:
			if not (e is Dictionary and e.get("cell") is Array and e.cell.size() == 2):
				return false
	if not (sim.get("settlements") is Array and sim.has("next_settlement")) \
			and not (sim.has("inventory") and sim.has("tax")):  # (older saves: one storage)
		return false
	if sim.has("players") and not (sim.players is Array and not sim.players.is_empty()
			and sim.players.all(func(e): return e is Dictionary and e.has("id"))):
		return false
	if not ["rot", "zoom", "speed", "next_id", "rng"].all(func(k): return view.has(k)) \
			or not (view.get("camera") is Array and view.camera.size() == 2):
		return false
	for e in d.objects:
		if not (e is Dictionary and e.has("kind") and e.has("set") and e.has("rot") and e.has("id")
				and e.get("origin") is Array and e.origin.size() == 2):
			return false
	for r in d.roads:
		if not (r is Array and r.size() == 2):
			return false
	return true


static func forget() -> void:
	_read = ["", {}]


## start_singleplayer's error: whether a game can be loaded, else the player is told.
static func can_load(parent: Node, path: String) -> bool:
	forget()
	if not read(path).is_empty():
		return true
	if int(details(path).version) > SAVE_VERSION:
		preload("res://scripts/dialogs.gd").popup(parent, "Failed to start/load the game",
				"This game was saved with a newer version of To The Unknown. Update the game to load it.")
		return false
	var text := FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""
	if text != "" and not _checksum_ok(text):
		preload("res://scripts/dialogs.gd").popup(parent, "Failed to start/load the game",
				"This savegame is damaged or was changed outside the game, so it cannot be loaded.")
		return false
	preload("res://scripts/dialogs.gd").popup(parent, "Failed to start/load the game",
			"The game you selected could not be started. The savegame might be broken or has been saved with an earlier version.")
	return false


func load_game(path: String) -> void:
	var t0 := Time.get_ticks_usec()
	var d := read(path)
	forget()
	loaded_version = int(d.get("version", 0))
	_recoloured = {}
	main.quick = false
	counter = int(d.get("savecounter", 0))
	saved_tick = int(d.sim.get("tick", -1)) if d.get("sim") is Dictionary else -1
	saved_orders = main.commands.given
	named_path = path if path.begins_with(SAVE_DIR) else ""
	if path.begins_with(NET_DIR):  # not among the player's saves: what he saved before counts on
		saved_tick = int(net_kept.get("tick", -1))
		saved_orders -= int(net_kept.get("orders", 0))
		named_path = str(net_kept.get("path", ""))
		net_kept = {}
	main.view_rot = int(d.view.rot)
	main.sim.load_state(d.sim)
	if main.sim.me == main.sim.LOCAL:  # "player" is the first player's (another one's: Net.attach)
		main._sync_player()
	main.logbook.load_state(d.get("logbook", {}))
	main.scenario.load_state(d.get("scenario", {}))
	var by_id := {}
	for e in d.objects:
		var o := main._add_object(e.kind, _saved_set(e), Vector2i(int(e.origin[0]), int(e.origin[1])), int(e.rot), int(e.id))
		o.look = int(e.get("look", 0))
		by_id[o.id] = o
		if e.has("vanish_at"):
			o.vanish_at = int(e.vanish_at)
			main.rubble.append(o)
		if e.has("sim"):
			main.sim.restore_building(o, e.sim)
	for r in d.roads:
		main.roads[Vector2i(int(r[0]), int(r[1]))] = "single"
		main.sim.paths_changed()
	for p in main.roads.keys():
		main._recalc_road(p)
	main.sim.finish_load(d.sim, by_id)
	# the AI players (after their ships and buildings): their plans and missions go on
	var ai_states: Array = d.get("ai", [])
	var position := 0
	for p in main.sim.players:
		if not p.ai:
			continue
		var ai = preload("res://scripts/ai/aiplayer.gd").new(main, p, 0)
		for e in ai_states:
			if str(e.player) == p.id:
				ai.load_state(e)
		main.ais.append(ai)
	for ai in main.ais:
		ai.start(position, main.ais.size())
		position += 1
	for o in main.objects:
		if o.has("lines"):
			main.start_sounds(o, true)
	Audio.start_game_music()
	Audio.set_game_paused(int(d.view.speed) == 0)
	for o in main.objects:
		if o.has("lines"):
			main._on_building_changed(o)
	for p in main.sim.players:  # saves from before the AI's buildings took its tier's look
		main.update_looks(str(p.id), int(p.settler_level))
	main.next_id = int(d.view.next_id)
	main.view_rng.state = int(d.view.rng)
	main.tick_rate = int(d.view.speed)
	main.set_view_zoom(float(d.view.zoom))
	main.camera.position = main.to_screen(Vector2(float(d.view.camera[0]), float(d.view.camera[1])))
	main.ui.add_toolbar()
	if main.tick_rate == 0:  # saved while the player had paused it (the pause menu saves the speed before)
		main.ui.pause_overlay.by_player = true
		main.ui.pause_overlay.update()
	# LastActivePlayerSettlementManager.load (older saves: the first one)
	main.last_settlement = main.sim.settlement_by_id(int(d.view.get("settlement", -1)))
	if main.last_settlement == null:
		main.last_settlement = main.sim.first_settlement()
	main.multi.load_state(d.view.get("groups", []))
	main.ui.hud.load_resbar(d.view.get("resbar", {}))
	main._refresh_view()
	main.prepare_turns()
	main.redraw_fields()
	main.multi.load_selected(d.view.get("selected", []), int(d.view.get("tab", 0)))
	main.ui.show_toast("Game loaded")
	Engine.set_meta(&"perf_loaded", Time.get_ticks_usec() - t0)  # for the slow frame log's head
