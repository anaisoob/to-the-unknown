extends RefCounted
## The slow frame log (on while "Show FPS" is on): every frame longer than slow_ms with
## what took its time - the simulation (its ticks and their costliest calls), the rest of
## the game's frame, drawing - and every SUMMARY_SECONDS a line with the frames per second
## and the longest frame. Written to perf/slow-frames.log of a developer's checkout (one
## with local notes/: the source run and its build/ both find it), else user://perf.

const SLOW_MS := 50.0  # clearly felt; lower, a slow computer would write down every frame
var slow_ms := SLOW_MS  # --slowms=25: also the short hitches (a frame of 25 ms skips one at 60 Hz)
const SUMMARY_SECONDS := 10.0
const MAX_SLOW_PER_SECOND := 5
const MAX_BYTES := 2 * 1024 * 1024

var main
var _file: FileAccess
var path := ""
var _frame_start := 0
var _ticks_usec := 0
var _ticks := 0
var _process_usec := 0
var _pre_draw := 0
var _summary_start := 0
var _frames := 0
var _longest := 0
var _slow := 0
var _sums := [0, 0, 0, 0]  # usec of all frames since the last summary: ticks, rest of game, scripts drawing, render
var _part_sums := {}  # part (timed) -> usec of all frames since the last summary
var _second := 0
var _second_count := 0
var _pages := []  # atlas pages loaded in this frame: "page (ms)"
var _zoom := 0.0  # the view in the frame before: what the player did (zoomed, scrolled)
var _camera := Vector2.ZERO


## The drawing scripts' and other nodes' parts of a frame (ground, fog, minimap, ...): kept
## while the log is on, as Engine meta so that they need no reference to the log.
## Gives the time now: the next part's start.
static func timed(name: String, t0: int) -> int:
	var now := Time.get_ticks_usec()
	if Engine.has_meta(&"perf_parts"):
		var d: Dictionary = Engine.get_meta(&"perf_parts")
		d[name] = int(d.get(name, 0)) + now - t0
	return now


func _init(view) -> void:
	main = view
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--slowms="):
			slow_ms = maxf(1.0, float(a.get_slice("=", 1)))
	RenderingServer.frame_pre_draw.connect(_mark_pre_draw)
	RenderingServer.frame_post_draw.connect(_frame_done)


## The game ends (main._exit_tree): no more frames to watch.
func stop() -> void:
	RenderingServer.frame_pre_draw.disconnect(_mark_pre_draw)
	RenderingServer.frame_post_draw.disconnect(_frame_done)
	_close()
	main = null


func _mark_pre_draw() -> void:
	_pre_draw = Time.get_ticks_usec()


static func folder() -> String:
	# a developer's checkout (the project's source with local notes/), run from the source or from
	# its build/<os>/<exe>; a player's game, wherever it lies, always writes to its own data folder
	var exe_root := OS.get_executable_path().get_base_dir().get_base_dir().get_base_dir()
	var src_root := ProjectSettings.globalize_path("res://").trim_suffix("/")
	for d in [src_root, exe_root]:
		if d.is_absolute_path() and FileAccess.file_exists(d.path_join("project.godot")) \
				and DirAccess.dir_exists_absolute(d.path_join("notes")):
			return d.path_join("perf")
	return ProjectSettings.globalize_path("user://perf")


func enabled() -> bool:
	return bool(main.Settings.option("ShowFPS"))


## Called by the view at the start of its frame and after its simulation ticks.
func frame_started() -> void:
	_frame_start = Time.get_ticks_usec()
	_ticks_usec = 0
	_ticks = 0
	main.sim.call_costs.clear()
	main.sim.long_calls.clear()
	main.sim.measure_calls = enabled()
	_pages.clear()
	if main.sim.measure_calls:
		Engine.set_meta(&"perf_parts", {})
	elif Engine.has_meta(&"perf_parts"):
		Engine.remove_meta(&"perf_parts")


## main.page: an atlas page was loaded (the first time something on it is shown).
func page_loaded(i: int, usec: int) -> void:
	_pages.append("%d (%.0f ms)" % [i, usec / 1000.0])


func ticks_done(count: int, usec: int) -> void:
	_ticks = count
	_ticks_usec = usec


func process_done() -> void:
	_process_usec = Time.get_ticks_usec() - _frame_start


func _frame_done() -> void:
	if _frame_start == 0 or main.sim == null or not enabled():
		_close()
		return
	var now := Time.get_ticks_usec()
	var frame := now - _frame_start
	_remember_view.call_deferred()  # after this frame's line: the next one compares with it
	_frames += 1
	_longest = maxi(_longest, frame)
	_sums[0] += _ticks_usec
	_sums[1] += _process_usec - _ticks_usec
	_sums[2] += maxi(0, _pre_draw - _frame_start - _process_usec)
	_sums[3] += now - _pre_draw
	var parts: Dictionary = Engine.get_meta(&"perf_parts", {})
	for k in parts:
		_part_sums[k] = int(_part_sums.get(k, 0)) + int(parts[k])
	if _summary_start == 0:
		_summary_start = now
	if frame >= slow_ms * 1000:
		_slow += 1
		var second := now / 1000000
		if second != _second:
			_second = second
			_second_count = 0
		_second_count += 1
		if _second_count <= MAX_SLOW_PER_SECOND:
			_write_slow(frame)
	if now - _summary_start >= SUMMARY_SECONDS * 1000000:
		var secs := (now - _summary_start) / 1e6
		var each := _sums.map(func(s): return "%.1f" % (s / 1000.0 / _frames))
		_write("%s  summary  %.0f FPS  longest %.0f ms  slow frames %d  speed %s  tick %d  ms a frame: ticks %s, rest of game %s, scripts drawing %s, render %s  zoom %.2f" % ([_clock(),
			_frames / secs, _longest / 1000.0, _slow, _speed(), main.sim.tick] + each + [main.view_zoom()]))
		var names := _part_sums.keys()
		names.sort_custom(func(a, b): return _part_sums[a] > _part_sums[b])
		_write("    of it: " + ", ".join(names.slice(0, 7).map(func(n): return "%s %.2f" % [n, _part_sums[n] / 1000.0 / _frames])))
		_part_sums.clear()
		_sums = [0, 0, 0, 0]
		_summary_start = now
		_frames = 0
		_longest = 0
		_slow = 0


func _write_slow(frame: int) -> void:
	var calls: Dictionary = main.sim.call_costs
	var keys := calls.keys()
	keys.sort_custom(func(a, b): return calls[a][1] > calls[b][1])
	var top := []
	for k in keys.slice(0, 4):
		top.append("%s %.0f ms (%dx)" % [k, calls[k][1] / 1000.0, calls[k][0]])
	var draw := _pre_draw - _frame_start - _process_usec
	var render := Time.get_ticks_usec() - _pre_draw
	_write("%s  SLOW %.0f ms  speed %s  sim %d ticks %.0f ms [%s]  rest of game %.0f ms  scripts drawing %.0f ms  render %.0f ms  units %d  ships %d" % [
		_clock(), frame / 1000.0, _speed(), _ticks, _ticks_usec / 1000.0, ", ".join(top),
		(_process_usec - _ticks_usec) / 1000.0, maxi(0, draw) / 1000.0, render / 1000.0,
		main.sim.units.size(), main.sim.ships.size()])
	for e in main.sim.long_calls:  # what the long calls were about, by their costliest parts
		var parts: Dictionary = e[3]
		var names := parts.keys()
		names.sort_custom(func(a, b): return parts[a] > parts[b])
		var shown := []
		for n in names.slice(0, 5):
			shown.append("%s %.0f ms" % [n, parts[n] / 1000.0])
		_write("    long call %s %.0f ms: %s%s" % [e[0], e[1] / 1000.0, e[2],
				("; parts: " + ", ".join(shown)) if not shown.is_empty() else ""])
	if not _pages.is_empty():
		_write("    atlas pages loaded: " + ", ".join(_pages))
	var parts: Dictionary = Engine.get_meta(&"perf_parts", {})
	var names := parts.keys().filter(func(n): return parts[n] >= 1000)
	names.sort_custom(func(a, b): return parts[a] > parts[b])
	if not names.is_empty():
		_write("    drawing, saving and the view's other work: " + ", ".join(names.slice(0, 6).map(
				func(n): return "%s %.0f ms" % [n, parts[n] / 1000.0])))
	_write("    view: " + _view())


## What the player did and saw in the slow frame: zoom, scrolling, building, a window.
func _view() -> String:
	var out := ["zoom %.2f" % main.view_zoom()]
	if absf(main.view_zoom() - _zoom) > 1e-4:
		out.append("zooming (from %.2f)" % _zoom)
	if main.camera.position.distance_to(_camera) > 0.5:
		out.append("scrolling")
	out.append("at %s" % str(Vector2i(main.to_tile(main.camera.position).round())))
	out.append("%d sprites in view" % _sprites_in_view())
	if main.build_type != "":
		out.append("placing " + str(main.build_type))
	if main.selected != null:
		out.append("selected " + str(main.selected.get("kind", main.selected.get("type", main.selected.get("unit", "?")))) if main.selected is Dictionary else "selected")
	if main.pause_menu.is_open():
		out.append("pause menu open")
	if main.ui.tab_content != null:
		out.append("panel " + str(main.ui.tab_content.name))
	return ", ".join(out)


func _sprites_in_view() -> int:
	var shown: Rect2 = main.get_viewport().get_canvas_transform().affine_inverse() * main.get_viewport_rect()
	var n := 0
	for o in main.objects:
		if o.has("sprite") and shown.has_point(o.sprite.position):
			n += 1
	return n


func _remember_view() -> void:
	if main != null:
		_zoom = main.view_zoom()
		_camera = main.camera.position


func _speed() -> String:
	return "paused" if main.tick_rate == 0 else str(main.tick_rate / 16.0).trim_suffix(".0") + "x"


static func _clock() -> String:
	return Time.get_time_string_from_system()


func _write(line: String) -> void:
	if _file == null:
		var dir := folder()
		DirAccess.make_dir_recursive_absolute(dir)
		path = dir.path_join("slow-frames.log")
		# at most about MAX_BYTES twice: a longer log goes to slow-frames.old.log (the one
		# before goes), so that a player can attach it to a report
		var was := FileAccess.open(path, FileAccess.READ) if FileAccess.file_exists(path) else null
		var long := was != null and was.get_length() > MAX_BYTES
		if was != null:
			was.close()
		if long:
			var old := dir.path_join("slow-frames.old.log")
			DirAccess.remove_absolute(old)
			DirAccess.rename_absolute(path, old)
		_file = FileAccess.open(path, FileAccess.READ_WRITE if FileAccess.file_exists(path) else FileAccess.WRITE)
		if _file == null:
			return
		_file.seek_end()
		_file.store_line("== %s %s, %s, frames from %.0f ms" % [Time.get_datetime_string_from_system(),
			RenderingServer.get_video_adapter_name(), OS.get_processor_name(), slow_ms])
		for l in _head():
			_file.store_line("   " + l)
	_file.store_line(line)
	_file.flush()


## The game, the computer and the map under the session's first line: what a report from
## another player needs (nothing personal: no names, no paths).
func _head() -> Array:
	var driver := OS.get_video_adapter_driver_info()
	var window := DisplayServer.window_get_size()
	var screen := DisplayServer.screen_get_size()
	var vsync: int = DisplayServer.window_get_vsync_mode()
	var out := ["To The Unknown %s, %s %s, %s, %s %s%s, %d cores" % [
		ProjectSettings.get_setting("application/config/version", ""), OS.get_name(), OS.get_version(),
		RenderingServer.get_current_rendering_method(), RenderingServer.get_video_adapter_vendor(),
		RenderingServer.get_video_adapter_api_version(),
		(" driver " + " ".join(driver)) if not driver.is_empty() else "", OS.get_processor_count()]]
	out.append("window %dx%d%s on a screen %dx%d, interface scale %.2f, vsync %s, frame limit %s" % [
		window.x, window.y, " fullscreen" if DisplayServer.window_get_mode() >= DisplayServer.WINDOW_MODE_FULLSCREEN else "",
		screen.x, screen.y, main.get_tree().root.content_scale_factor,
		["off", "on", "adaptive", "mailbox"][clampi(vsync, 0, 3)], str(Engine.max_fps) if Engine.max_fps > 0 else "none"])
	var sim = main.sim
	var b: Array = main.world.bounds
	var built := 0
	for kind in sim.by_kind:
		if kind != "tree" and kind != "ambient" and not str(kind).ends_with("deposit"):
			built += sim.by_kind[kind].size()
	var loaded := ""
	if Engine.has_meta(&"perf_loaded"):
		loaded = ", loaded in %.0f ms" % (int(Engine.get_meta(&"perf_loaded")) / 1000.0)
		Engine.remove_meta(&"perf_loaded")
	out.append("map %s %dx%d, tick %d, buildings %d, trees %d, units %d, ships %d, computer players %d%s" % [
		str(main.world.map).get_file(), int(b[2]) - int(b[0]), int(b[3]) - int(b[1]), sim.tick, built,
		sim.by_kind.get("tree", []).size(), sim.units.size(), sim.ships.size(), main.ais.size(), loaded])
	return out


func _close() -> void:
	if _file != null:
		_file.close()
		_file = null
