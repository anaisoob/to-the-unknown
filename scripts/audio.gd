extends Node
## Sound, as in our fork: horizons/engine/sound.py (music: menu tracks first, then random
## in-game tracks, not one of the last three again, evened out to MUSIC_TARGET_LUFS by
## the loudness measured in tracks.yaml), horizons/component/ambientsoundcomponent.py
## (sounds on the map: full within AUDIBLE_FULL tiles of the screen centre, silent at
## AUDIBLE_MAX, heard from LISTENER_HEIGHT above the map; per file a gain, a pause between
## the plays of a building and a min_gap between any two plays) and the special sounds
## (clicks, messages, building). An autoload: the music goes on from the menu into the game.
## Nothing here belongs to the simulation; it uses its own random numbers.

const PerfLog := preload("res://scripts/perflog.gd")
const MUSIC_TARGET_LUFS := -14.0
const DEFAULT_MUSIC := 0.2         # settings-template.xml VolumeMusic
const DEFAULT_EFFECTS := 0.5       # VolumeEffects
const SETTINGS := "user://settings.cfg"
const LISTENER_HEIGHT := 20.0
const AUDIBLE_FULL := 4.0
const AUDIBLE_MAX := 25.0
const MAP_PLAYERS := 16            # sounds on the map at the same time
const UI_PLAYERS := 6
# AMBIENT_SOUNDS: [gain, interval min, interval max, min_gap]; others: DEFAULT
const DEFAULT_AMBIENT := [1.0, 20, 35, 0.0]
const AMBIENT := {
	"warehouse.ogg": [0.35, 60, 120, 45.0],
	"chickens.ogg": [0.6, 25, 50, 12.0],  # the port's own: not one run after the other
	"cannon0.ogg": [0.5, 0, 0, 0.25], "cannon1.ogg": [0.5, 0, 0, 0.25], "cannon2.ogg": [0.5, 0, 0, 0.25],
	"cannon_hit.ogg": [0.3, 0, 0, 0.35],
	"cannon_splash.ogg": [0.25, 0, 0, 0.6],
	"ship_sinking.ogg": [0.6, 0, 0, 1.0],
	"ground_hit.ogg": [0.25, 0, 0, 0.6],
	"building_collapse.ogg": [0.6, 0, 0, 1.0],
	"attack_order.ogg": [0.6, 0, 0, 3.0],
	"alarm_bell.ogg": [0.6, 0, 0, 20.0],
}
# messages with spoken text (horizons/i18n/voice.py), the others ring the ship's bell
const SPEECH := {"NEW_WORLD": "new_world", "NEW_SETTLEMENT": "new_settlement"}

var muted := false                 # no sound at all: the headless tests
var play_sounds := true            # PlaySounds (Enable sound)
var mute_ui := false               # MuteUISounds: no hover and click sounds
var volume_music := DEFAULT_MUSIC  # VolumeMusic (0..0.2, shown as 0..100 %)
var volume_effects := DEFAULT_EFFECTS  # VolumeEffects (0..0.5, shown as 0..100 %)
var disabled_music := {}           # DisabledMusic: track names never played
# battle music (the port's own): while the local player fights, a battle track (tracks.json
# "battle", not among the others) fades in; BATTLE_HOLD s after the last shot it fades out
const BATTLE_HOLD := 8.0  # a broadside every 3 s: it fades out soon after the fight
const MUSIC_FADE := 1.5
var battle_tracks: Array = []
var in_battle := false
var _battle_until := 0.0
var _fade: Tween
var rng := RandomNumberGenerator.new()
var music: AudioStreamPlayer
var music_list: Array = []         # the playlist (paths below gen/audio/music)
var tracks := {}                   # tracks.json
var last_tracks: Array = []        # the last ones played (at most 3)
var current_track := ""
var ui_players: Array = []
var map_players: Array = []        # [player, map position or null, gain]
var last_played := {}              # file -> Time in s (min_gap)
var listener := Vector2.ZERO       # the map point at the screen centre
var listener_right := Vector2(1, 1).normalized()  # the screen's right on the map
var specials := {}                 # sounds_special: type -> file
var loops: Array = []              # [object, file, interval, next play (s)]
var game_paused := false           # the game is paused: no map sounds, the music plays on
var _streams := {}


func _ready() -> void:
	rng.randomize()
	muted = DisplayServer.get_name() == "headless" or OS.has_environment("UH_MUTE")
	load_settings()
	process_mode = Node.PROCESS_MODE_ALWAYS
	music = AudioStreamPlayer.new()
	add_child(music)
	music.finished.connect(play_next_track)
	for i in UI_PLAYERS:
		var p := AudioStreamPlayer.new()
		add_child(p)
		ui_players.append(p)
	for i in MAP_PLAYERS:  # each on a bus of its own with a panner: left/right on the screen
		var bus := AudioServer.bus_count
		AudioServer.add_bus(bus)
		AudioServer.set_bus_name(bus, "map%d" % i)
		AudioServer.add_bus_effect(bus, AudioEffectPanner.new())
		var p := AudioStreamPlayer.new()
		p.bus = "map%d" % i
		add_child(p)
		map_players.append([p, null, 0.0])
	get_tree().node_added.connect(_on_node_added)
	var f := FileAccess.open("res://gen/audio/tracks.json", FileAccess.READ)
	if f != null:
		var d: Dictionary = JSON.parse_string(f.get_as_text())
		tracks = d.get("tracks", {})
		specials = d.get("specials", {})
		battle_tracks = d.get("battle", [])
		var ingame: Array = d.get("ingame", []).filter(func(t): return not t in battle_tracks)
		var menu: Array = d.get("menu", [])
		# few menu tracks: some in-game ones after them, and those count as played
		var playlist := menu.duplicate()
		if menu.size() <= 1 and ingame.size() > 1:
			var extra := ingame.duplicate()
			_shuffle(extra)
			extra = extra.slice(0, mini(3, ingame.size() - 1))
			playlist.append_array(extra)
			last_tracks = extra.duplicate()
		music_list = playlist
		_menu_order = playlist.duplicate()
		_ingame = ingame


var _menu_order: Array = []
var _ingame: Array = []


func _shuffle(a: Array) -> void:
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = a[i]
		a[i] = a[j]
		a[j] = t


func _stream(path: String) -> AudioStream:
	if not _streams.has(path):
		var t := Time.get_ticks_usec()
		_streams[path] = load(path) if ResourceLoader.exists(path) else null
		PerfLog.timed("sound loaded", t)
	return _streams[path]


## Every sound of the game loaded while the loading screen shows, not when first heard.
func load_sounds() -> void:
	if not _on():
		return
	for file in ResourceLoader.list_directory("res://gen/audio/sounds"):
		if not file.ends_with("/"):
			_stream("res://gen/audio/sounds/" + file)


func _exit_tree() -> void:
	preload("res://scripts/cursors.gd").release()
	stop_all()


## The program ends: every sound stops while the players are still in the tree, so the
## audio server lets go of their playbacks (a playing stream left over ended in "double
## free or corruption" at exit on the user's PC; the container's dummy driver never did).
var _stopped := false


func stop_all() -> void:
	if _stopped or music == null:
		return
	_stopped = true
	music.finished.disconnect(play_next_track)
	for p in [music] + ui_players + map_players.map(func(m): return m[0]):
		p.stop()
		p.stream = null
	_streams.clear()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and get_tree().auto_accept_quit:
		stop_all()  # the menu: the window closes now (the game asks first, then Shutdown.quit)


## Gui: a click on any button (click), the mouse over one (refresh, quieter).
func _on_node_added(node: Node) -> void:
	if node is BaseButton:
		node.pressed.connect(func():
			if not mute_ui:
				special("success" if node.has_meta("cancel") else "click"))
		node.mouse_entered.connect(func():
			if not node.disabled and not mute_ui:
				special("refresh", 1.0))


# --- music -----------------------------------------------------------------------------

## The menu: its tracks first (check_music with play_menu_tracks). The port's: back from
## a game the menu's theme fades in as at the start (the fork played the game's track on).
func start_menu_music() -> void:
	set_game_paused(false)
	_end_battle_now()
	if not _on():
		return
	music_list = _menu_order.duplicate()
	var themes := _menu_order.filter(func(t): return str(t).begins_with("menu/") and not disabled_music.has(t))
	if themes.is_empty():
		if not music.playing:
			play_next_track()
		return
	var theme: String = themes[0]
	if music.playing and current_track == theme:
		return
	var start := func():
		if _play(theme):
			last_tracks.append(theme)
			while last_tracks.size() > 3:
				last_tracks.pop_front()
	if music.playing:
		_crossfade(start)
	else:
		start.call()


## A game was started or loaded: after the playing track the in-game tracks follow.
func start_game_music() -> void:
	set_game_paused(false)
	_end_battle_now()
	if not _on():
		return
	music_list = _ingame.duplicate()
	if not music.playing:
		play_next_track()


func play_next_track() -> void:
	if in_battle:  # the battle goes on: a battle track again
		var fight := _battle_choice()
		if fight != "":
			_play(fight)
			return
		in_battle = false  # (its tracks switched off meanwhile)
	if not _on() or music_list.is_empty():
		return
	# _next_track: an enabled track, not one played very recently
	var enabled := music_list.filter(func(t): return not disabled_music.has(t))
	if enabled.is_empty():
		music.stop()
		current_track = ""
		return
	var fresh := enabled.filter(func(t): return not t in last_tracks and t != current_track)
	var candidates := fresh if not fresh.is_empty() else enabled.filter(func(t): return t != current_track)
	if candidates.is_empty():
		candidates = enabled
	var track: String = candidates[rng.randi_range(0, candidates.size() - 1)]
	if _play(track):
		last_tracks.append(track)
		while last_tracks.size() > 3:
			last_tracks.pop_front()


func _play(track: String) -> bool:
	var stream := _stream("res://gen/audio/music/%s" % track)
	if stream == null:
		return false
	current_track = track
	music.stream = stream
	_set_music_gain()
	music.play()
	_log("music %s %.1f dB" % [track, music.volume_db])
	return true


## An enabled battle track ("": none).
func _battle_choice() -> String:
	var enabled := battle_tracks.filter(func(t): return not disabled_music.has(t))
	return "" if enabled.is_empty() else str(enabled[rng.randi_range(0, enabled.size() - 1)])


## The local player fires or is hit in view: battle music (faded in), held BATTLE_HOLD s.
func battle_heard() -> void:
	if not _on():
		return
	_battle_until = Time.get_ticks_msec() / 1000.0 + BATTLE_HOLD
	if in_battle:
		return
	var fight := _battle_choice()
	if fight == "":
		return
	in_battle = true
	_crossfade(func(): _play(fight))


func _end_battle_now() -> void:
	in_battle = false
	if _fade != null and _fade.is_valid():
		_fade.kill()


## Fades the playing track out, starts the next with start (it sets the gain), fades it in.
func _crossfade(start: Callable) -> void:
	if _fade != null and _fade.is_valid():
		_fade.kill()
	_fade = create_tween()
	if music.playing:
		_fade.tween_property(music, "volume_db", -50.0, MUSIC_FADE)
	_fade.tween_callback(func():
		start.call()
		var target := music.volume_db
		music.volume_db = -50.0
		var up := create_tween()
		up.tween_property(music, "volume_db", target, MUSIC_FADE))


## music_gain: the track evened out to MUSIC_TARGET_LUFS by its measured loudness.
func _set_music_gain() -> void:
	var loudness = tracks.get(current_track, {}).get("loudness")
	var gain := volume_music if loudness == null else minf(1.0, volume_music * pow(10.0, (MUSIC_TARGET_LUFS - float(loudness)) / 20.0))
	music.volume_db = linear_to_db(maxf(gain, 0.00001))


func _on() -> bool:
	return play_sounds and not muted and not _stopped  # nothing new once the program ends


## NEXT_TRACK (M): the next track now.
func next_track() -> void:
	if _on():
		play_next_track()


## MUTE_TRACK (N): never play the playing track again, the next one now.
func disable_current_track() -> void:
	if current_track == "" or not _on():
		return
	disabled_music[current_track] = true
	save_settings()
	play_next_track()


## The title shown for a track (tracks.yaml, else its file name).
func track_title(name: String) -> String:
	var t = tracks.get(name, {}).get("title")
	return str(t) if t != null else name.get_file().get_basename()


## (name, title) of every track: in-game tracks first, each group sorted by title.
func all_tracks() -> Array:
	var out := []
	for group in [_ingame, _menu_order.filter(func(t): return t.begins_with("menu/")), battle_tracks]:
		var g: Array = group.duplicate()
		g.sort_custom(func(a, b): return track_title(a) < track_title(b))
		for t in g:
			var title := track_title(t)
			if t in battle_tracks:
				title = Lang.t("{title} (in battles)", {"title": title})
			out.append([t, title])
	return out


func load_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	volume_music = float(cfg.get_value("uh", "VolumeMusic", DEFAULT_MUSIC))
	volume_effects = float(cfg.get_value("uh", "VolumeEffects", DEFAULT_EFFECTS))
	play_sounds = bool(cfg.get_value("fife", "PlaySounds", true))
	mute_ui = bool(cfg.get_value("uh", "MuteUISounds", false))
	disabled_music = {}
	for t in cfg.get_value("uh", "DisabledMusic", []):
		disabled_music[str(t)] = true


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)  # other settings (the menu background) stay
	cfg.set_value("uh", "VolumeMusic", volume_music)
	cfg.set_value("uh", "VolumeEffects", volume_effects)
	cfg.set_value("fife", "PlaySounds", play_sounds)
	cfg.set_value("uh", "MuteUISounds", mute_ui)
	var names := disabled_music.keys()
	names.sort()
	cfg.set_value("uh", "DisabledMusic", names)
	cfg.save(SETTINGS)


## While a volume slider is dragged: heard at once, not saved (the port's addition; the
## fork changes the volume only on OK). Cancel calls it with the old values.
func preview_volume(new_music: float, new_effects: float) -> void:
	volume_music = new_music
	volume_effects = new_effects
	if _on() and music.playing:
		_set_music_gain()
	_log("preview music %.3f (%.1f dB) effects %.3f" % [volume_music, music.volume_db, volume_effects])


## Enable sound and Mute UI sounds while the dialog is open: at once, not saved (the
## port's addition, like preview_volume). Cancel calls it with the old values.
func preview_switches(new_play: bool, new_mute_ui: bool) -> void:
	mute_ui = new_mute_ui
	_switch_sound(new_play)


## setup_sound: switching sound off stops everything, on starts the music again.
func _switch_sound(new_play: bool) -> void:
	var was_on := _on()
	play_sounds = new_play
	if was_on and not _on():
		music.stop()
		for p in ui_players:
			p.stop()
		for m in map_players:
			m[0].stop()
	elif not was_on and _on():
		current_track = ""
		play_next_track()
	_log("sound %s, ui sounds %s" % ["on" if _on() else "off", "muted" if mute_ui else "on"])


## The settings dialog's OK: new values take effect at once (set_volume_*, setup_sound).
func apply(new_music: float, new_effects: float, new_play: bool, new_mute_ui: bool, new_disabled: Dictionary) -> void:
	volume_music = new_music
	volume_effects = new_effects
	mute_ui = new_mute_ui
	disabled_music = new_disabled
	var was_on := _on()
	_switch_sound(new_play)
	save_settings()
	if was_on != _on():
		return
	_set_music_gain()
	if current_track != "" and disabled_music.has(current_track):
		play_next_track()  # set_disabled_music: the playing track was switched off


## Tests: UH_AUDIO_LOG=1 prints what plays.
func _log(text: String) -> void:
	if OS.has_environment("UH_AUDIO_LOG"):
		print("audio ", text)


# --- sounds --------------------------------------------------------------------------------

func _ambient(file: String) -> Array:
	return AMBIENT.get(file, DEFAULT_AMBIENT)


func _played_recently(file: String) -> bool:
	var last = last_played.get(file)
	return last != null and Time.get_ticks_msec() / 1000.0 - float(last) < float(_ambient(file)[3])


## A sound at the listener (interface, messages), gain like AmbientSoundComponent.play_special:
## emitter gain = effects volume * gain, at most 1.
func play_ui(file: String, gain := 10.0, dir := "sounds") -> void:
	if not _on():
		return
	var stream := _stream("res://gen/audio/%s/%s" % [dir, file])
	if stream == null:
		return
	var p: AudioStreamPlayer = ui_players[0]
	for q in ui_players:
		if not q.playing:
			p = q
			break
	p.stream = stream
	p.volume_db = linear_to_db(minf(1.0, volume_effects * gain))
	p.play()
	_log("ui %s/%s %.1f dB" % [dir, file, p.volume_db])


## play_special: a sound of the sounds_special table (click, error, message, build, ...).
func special(type: String, gain := 10.0) -> void:
	if specials.has(type):
		play_ui(specials[type], gain)


## A message: its speech if it has one (en), else the ship's bell.
func message(id: String) -> void:
	if not _on():
		return
	if SPEECH.has(id):
		var dir := "res://gen/audio/voice/%s" % SPEECH[id]
		var files := []
		for f in ResourceLoader.list_directory(dir):  # works in an exported game too
			if f.ends_with(".ogg"):
				files.append(f)
		if not files.is_empty():
			play_ui(files[rng.randi_range(0, files.size() - 1)], 1.0 / volume_effects, "voice/" + SPEECH[id])
			return
	special("message")


## play_ambient_once: a sound file once, at map position `at` (null: at the listener),
## unless the same file played less than its min_gap ago.
func play_at(file: String, at = null) -> void:
	if not _on() or game_paused or _played_recently(file):
		return
	if at != null and _distance_gain(at) <= 0.0:
		return  # out of earshot: the fork's emitter would be silent there too
	var stream := _stream("res://gen/audio/sounds/%s" % file)
	if stream == null:
		return
	var slot = null
	for m in map_players:
		if not m[0].playing:
			slot = m
			break
	if slot == null:
		return
	last_played[file] = Time.get_ticks_msec() / 1000.0
	var t := Time.get_ticks_usec()
	slot[0].stream = stream
	slot[1] = at
	slot[2] = minf(1.0, volume_effects * 2.0 * float(_ambient(file)[0]))
	_place(slot)
	slot[0].play()
	PerfLog.timed("sound started", t)
	_log("map %s at %s %.1f dB" % [file, at, slot[0].volume_db])


## AL_LINEAR_DISTANCE_CLAMPED: full up to the reference distance, silent at the maximum.
func _distance_gain(at: Vector2) -> float:
	var d := sqrt(listener.distance_squared_to(at) + LISTENER_HEIGHT * LISTENER_HEIGHT)
	var ref := Vector2(AUDIBLE_FULL, LISTENER_HEIGHT).length()
	var far := Vector2(AUDIBLE_MAX, LISTENER_HEIGHT).length()
	return clampf(1.0 - (d - ref) / (far - ref), 0.0, 1.0)


func _place(slot: Array) -> void:
	var p: AudioStreamPlayer = slot[0]
	var bus := AudioServer.get_bus_index(p.bus)
	var panner := AudioServer.get_bus_effect(bus, 0) as AudioEffectPanner
	if slot[1] == null:
		p.volume_db = linear_to_db(slot[2])
		panner.pan = 0.0
		return
	var at: Vector2 = slot[1]
	p.volume_db = linear_to_db(maxf(0.0001, slot[2] * _distance_gain(at)))
	var rel := at - listener
	var d := sqrt(rel.length_squared() + LISTENER_HEIGHT * LISTENER_HEIGHT)
	panner.pan = clampf(rel.dot(listener_right) / d, -1.0, 1.0)


## The view: the map point at the screen centre and the screen's right on the map.
func set_listener(at: Vector2, right: Vector2) -> void:
	listener = at
	listener_right = right.normalized()


## AmbientSoundComponent of a building: its sound now and then (interval + its length).
## A new building plays at once (its first play waits only for the min_gap), one of a
## loaded game after a random part of its longest pause (they must not start together).
func add_loop(key, file: String, at: Vector2, loaded := false) -> void:
	if muted:
		return
	var a := _ambient(file)
	loops.append({"key": key, "file": file, "at": at, "interval": rng.randi_range(int(a[1]), int(a[2])),
		"next": Time.get_ticks_msec() / 1000.0 + (rng.randf_range(0.0, float(a[2])) if loaded else 0.0)})


func remove_loop(key) -> void:
	for i in range(loops.size() - 1, -1, -1):
		if loops[i].key == key:
			loops.remove_at(i)


func clear_loops() -> void:
	loops.clear()


## The game paused or going on (speed 0): the map's sounds (buildings, ships, cannons) stop
## where they are and go on afterwards; music and the interface's sounds play on.
func set_game_paused(paused: bool) -> void:
	if paused == game_paused:
		return
	game_paused = paused
	for m in map_players:
		m[0].stream_paused = paused
	if not paused:  # the buildings' sounds start again after their pause, not all at once
		var now := Time.get_ticks_msec() / 1000.0
		for l in loops:
			l.next = maxf(float(l.next), now + rng.randf_range(0.0, float(l.interval)))


func _process(_delta: float) -> void:
	if in_battle and Time.get_ticks_msec() / 1000.0 > _battle_until:  # quiet for a while: back
		in_battle = false
		_crossfade(play_next_track)
	for m in map_players:
		if m[0].playing:
			_place(m)
	if loops.is_empty() or get_tree().paused or game_paused:
		return
	var now := Time.get_ticks_msec() / 1000.0
	for l in loops:
		if now >= float(l.next):
			var stream := _stream("res://gen/audio/sounds/%s" % l.file)
			var length := stream.get_length() if stream != null else 0.0
			l.next = now + float(l.interval) + length
			play_at(l.file, l.at)
