extends RefCounted
## The fork's key bindings (KeyConfig, settings-template.xml module "keys"): actions with a
## primary and a secondary key, changed on the Hotkeys page of the settings and saved in
## settings.cfg [keys]. Only the actions the port does are listed, in the fork's order.
## The port's own keys (F fisherman, Space pause, W/A/S/D scrolling) stay fixed; an action
## bound to one of these letters goes first.

# KeyConfig._Actions order; the defaults of settings-template.xml
const ACTIONS := [
	["LEFT", [KEY_LEFT]], ["RIGHT", [KEY_RIGHT]], ["UP", [KEY_UP]], ["DOWN", [KEY_DOWN]],
	["ROTATE_LEFT", [KEY_COMMA]], ["ROTATE_RIGHT", [KEY_PERIOD]],
	["SPEED_UP", [KEY_EQUAL, KEY_KP_ADD]], ["SPEED_DOWN", [KEY_MINUS, KEY_KP_SUBTRACT]],
	["PAUSE", [KEY_P, KEY_PAUSE]], ["ZOOM_IN", [KEY_PAGEDOWN]], ["ZOOM_OUT", [KEY_PAGEUP]],
	["BUILD_TOOL", [KEY_B]], ["DESTROY_TOOL", [KEY_X]], ["ROAD_TOOL", [KEY_R]], ["PIPETTE", [KEY_O]],
	["PLAYERS_OVERVIEW", [KEY_F2]], ["SETTLEMENTS_OVERVIEW", [KEY_F4]], ["SHIPS_OVERVIEW", [KEY_F3]],
	["LOGBOOK", [KEY_L]], ["CHAT", [KEY_C]], ["QUICKSAVE", [KEY_F5]], ["QUICKLOAD", [KEY_F9]],
	# the fork's A and S are the port's scrolling keys: U and F12 here
	["TRANSLUCENCY", [KEY_T]], ["TILE_OWNER_HIGHLIGHT", [KEY_U]], ["HEALTH_BAR", [KEY_K]], ["SHOW_SELECTED", [KEY_J]],
	["REMOVE_SELECTED", [KEY_DELETE]], ["HELP", [KEY_F1]], ["SCREENSHOT", [KEY_F12]], ["CONSOLE", [KEY_F10]],
	["GRID", [KEY_G]], ["COORD_TOOLTIP", [KEY_H]],
	["NEXT_TRACK", [KEY_M]], ["MUTE_TRACK", [KEY_N]],
]
## What the actions do, for the settings and the help (the fork shows their names).
const LABELS := {"LEFT": "Scroll left", "RIGHT": "Scroll right", "UP": "Scroll up", "DOWN": "Scroll down",
	"ROTATE_LEFT": "Rotate counterclockwise", "ROTATE_RIGHT": "Rotate clockwise",
	"SPEED_UP": "Increase game speed", "SPEED_DOWN": "Decrease game speed", "PAUSE": "Pause",
	"ZOOM_IN": "Zoom in", "ZOOM_OUT": "Zoom out", "BUILD_TOOL": "Build menu", "DESTROY_TOOL": "Tear down",
	"ROAD_TOOL": "Build roads", "PIPETTE": "Copy a building", "PLAYERS_OVERVIEW": "Players",
	"SETTLEMENTS_OVERVIEW": "Settlements", "SHIPS_OVERVIEW": "Ships", "LOGBOOK": "Captain's log", "CHAT": "Chat",
	"QUICKSAVE": "Quicksave", "QUICKLOAD": "Quickload", "TRANSLUCENCY": "See through trees",
	"TILE_OWNER_HIGHLIGHT": "Show whose land it is", "HEALTH_BAR": "Show the ships' health",
	"SHOW_SELECTED": "Show what is selected", "REMOVE_SELECTED": "Delete what is selected", "HELP": "Help",
	"SCREENSHOT": "Screenshot", "CONSOLE": "Frames per second", "GRID": "Grid", "COORD_TOOLTIP": "Coordinates",
	"NEXT_TRACK": "Next music track", "MUTE_TRACK": "Never play this track again"}
const SETTINGS := "user://settings.cfg"
const UNASSIGNED := 0

static var _bindings := {}  # action -> [primary, secondary] keycodes (0: none)


static func defaults() -> Dictionary:
	var d := {}
	for a in ACTIONS:
		var keys: Array = a[1].duplicate()
		while keys.size() < 2:
			keys.append(UNASSIGNED)
		d[a[0]] = keys
	return d


static func bindings() -> Dictionary:
	if _bindings.is_empty():
		_bindings = defaults()
		var cfg := ConfigFile.new()
		cfg.load(SETTINGS)
		for action in _bindings:
			if not cfg.has_section_key("keys", action):  # get_value with a null default errors
				continue
			var saved = cfg.get_value("keys", action)
			if saved is Array:
				_bindings[action] = [int(saved[0]) if saved.size() > 0 else UNASSIGNED,
					int(saved[1]) if saved.size() > 1 else UNASSIGNED]
	return _bindings


static func save(new_bindings: Dictionary) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	for action in new_bindings:
		cfg.set_value("keys", action, new_bindings[action])
	cfg.save(SETTINGS)
	_bindings = {}
	for action in new_bindings:
		_bindings[action] = new_bindings[action].duplicate()


## The action a pressed key starts, or "".
static func action_of(keycode: int) -> String:
	if keycode == UNASSIGNED:
		return ""
	var b := bindings()
	for action in b:
		if keycode in b[action]:
			return action
	return ""


## Whether a key of the action is held (scrolling).
static func held(action: String) -> bool:
	for k in bindings().get(action, []):
		if k != UNASSIGNED and Input.is_key_pressed(k):
			return true
	return false


## The key as the fork names it (FIFE key names: EQUALS, KP_PLUS, PAGEDOWN, ...).
static func key_name(keycode: int) -> String:
	match keycode:
		UNASSIGNED:
			return ""
		KEY_EQUAL:
			return "EQUALS"
		KEY_KP_ADD:
			return "KP_PLUS"
		KEY_KP_SUBTRACT:
			return "KP_MINUS"
		KEY_PAGEDOWN:
			return "PAGEDOWN"
		KEY_PAGEUP:
			return "PAGEUP"
	return OS.get_keycode_string(keycode).to_upper().replace(" ", "_")
