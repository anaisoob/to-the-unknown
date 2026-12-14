extends RefCounted
## The fork's horizons/util/checkupdates.py: at the start, the latest release on GitHub; when it
## is newer than this one, the VersionHint popup with a link to it. Not the fork's: the player
## is asked once whether the game may look online at all (setting UpdateCheck: -1 not asked
## yet, 0 no, 1 yes; Settings, Game). Only in exported builds (a run from the source skips it),
## once a run. --updatecheck forces it, --updatever=X pretends this is version X (tests).

const Dialogs := preload("res://scripts/dialogs.gd")
const Settings := preload("res://scripts/settings.gd")
const URL := "https://api.github.com/repos/anaisoob/to-the-unknown/releases/latest"
const DOWNLOAD_PAGE := "https://anaisoob.github.io/to-the-unknown/"  # the website: its links lead to the newest build
const TIMEOUT := 5.0  # fork: done before the player can start a game

static var _done := false


static func start(menu: Control) -> void:
	var args := OS.get_cmdline_user_args() + OS.get_cmdline_args()
	var forced := "--updatecheck" in args
	if _done or not (OS.has_feature("template") or forced):
		return
	_done = true
	match int(Settings.option("UpdateCheck")):
		1:
			_check(menu, args)
		-1:
			Dialogs.confirm(menu, "Check for updates",
					Lang.t("Should To The Unknown look online at each start whether a newer version is out? It only fetches the number of the latest version from GitHub; nothing about you or your games is sent.")
					+ "\n\n" + Lang.t("You can change this later in the settings (Game)."),
					func():
						Settings.set_option("UpdateCheck", 1)
						_check(menu, args),
					true,
					func(): Settings.set_option("UpdateCheck", 0))


static func current_version(args: Array) -> String:
	for a in args:
		if str(a).begins_with("--updatever="):
			return str(a).trim_prefix("--updatever=")
	return str(ProjectSettings.get_setting("application/config/version", "0.0.0"))


## is_version_newer: 0.1.10 > 0.1.9; anything that does not parse is not newer.
static func is_newer(original: String, candidate: String) -> bool:
	var a := _parse(original)
	var b := _parse(candidate)
	if a.is_empty() or b.is_empty():
		return false
	for i in maxi(a.size(), b.size()):
		var x: int = a[i] if i < a.size() else 0
		var y: int = b[i] if i < b.size() else 0
		if x != y:
			return y > x
	return false


static func _parse(v: String) -> Array:
	var out := []
	for part in v.trim_prefix("v").get_slice("-", 0).split("."):
		if not part.is_valid_int():
			return []
		out.append(int(part))
	return out


static func _check(menu: Control, args: Array) -> void:
	var http := HTTPRequest.new()
	http.timeout = TIMEOUT
	menu.add_child(http)
	var version := current_version(args)
	http.request_completed.connect(func(result: int, code: int, _headers, body: PackedByteArray):
		http.queue_free()
		if result != HTTPRequest.RESULT_SUCCESS or code != 200:
			return
		var data = JSON.parse_string(body.get_string_from_utf8())
		if not data is Dictionary or not data.get("tag_name") is String:
			return
		var latest: String = str(data.tag_name).trim_prefix("v")
		if is_newer(version, latest) and is_instance_valid(menu):
			_hint(menu, version, latest, DOWNLOAD_PAGE))
	if http.request(URL, ["Accept: application/vnd.github+json", "User-Agent: ToTheUnknown/" + version]) != OK:
		http.queue_free()


## VersionHint: the text and "Click to download" (opens the release page in the browser).
static func _hint(menu: Control, version: String, latest: String, url: String) -> void:
	var m := Dialogs.modal(menu, "New version of To The Unknown", 640)
	var box: VBoxContainer = m[1]
	var t := Dialogs.label(Lang.t("There is a more recent release of To The Unknown ({new_version}) than the one you are currently using ({old_version}).",
			{"new_version": latest, "old_version": version}))
	t.add_theme_font_size_override("font_size", 21)
	t.custom_minimum_size = Vector2(560, 80)
	box.add_child(t)
	var dl := Dialogs.entry("Click to download", 22)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		dl.add_theme_color_override(state, Color8(120, 60, 10))  # the card is light: a link's brown
	dl.pressed.connect(func():
		OS.shell_open(url)
		dl.text = Lang.t("A page has been opened in your browser."))
	box.add_child(dl)
	var row := Dialogs._buttons(box)
	Dialogs.ok_button(row, "OK", func(): m[0].queue_free())
