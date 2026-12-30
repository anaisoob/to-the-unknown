extends RefCounted
## "Report a problem" (the main menu's small link): where a player can tell what went wrong,
## the easiest way first (itch.io, e-mail; GitHub for those who use it), and the game's folder
## with the saved games and the log of slow frames to send along.

const Dialogs := preload("res://scripts/dialogs.gd")
const SaveGame := preload("res://scripts/savegame.gd")
const PerfLog := preload("res://scripts/perflog.gd")
const ITCH_PAGE := "https://anaisoob.itch.io/to-the-unknown"
const ISSUES_PAGE := "https://github.com/anaisoob/to-the-unknown/issues"
const ADDRESS := "anaisoob@tutamail.com"
const LINK_COLOR := Color8(120, 60, 10)  # the card is light: a link's brown


static func open(parent: Node) -> CanvasLayer:
	var m := Dialogs.modal(parent, Lang.t("Report a problem"), 720)
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	box.add_theme_constant_override("separation", 10)
	_text(box, "Found a bug or something odd? Tell us what you did and what happened, in English or German.")
	var version := str(ProjectSettings.get_setting("application/config/version", ""))
	_link(box, "On itch.io (the easiest)", func(): OS.shell_open(ITCH_PAGE), true)
	var subject := ("To The Unknown %s: " % version).uri_encode()
	_link(box, Lang.t("By e-mail to {address}", {"address": ADDRESS}),
			func(): OS.shell_open("mailto:%s?subject=%s" % [ADDRESS, subject]), false)
	var copy := _link(box, "Copy the e-mail address", Callable(), false)
	copy.pressed.connect(func():
		DisplayServer.clipboard_set(ADDRESS)
		copy.text = Lang.t("The address is copied."))
	_link(box, "On GitHub", func(): OS.shell_open(ISSUES_PAGE), true)
	# what to send along: the newest saved game by name, the log of slow frames if there is one
	var save := SaveGame.newest_save()
	if save != "":
		_text(box, Lang.t("Please send your newest saved game along: {file} (in the game's folder).",
				{"file": ProjectSettings.localize_path(save).trim_prefix("user://")}))
	var log_file := PerfLog.folder().path_join("slow-frames.log")
	if FileAccess.file_exists(log_file):
		_text(box, Lang.t("If the game stuttered, send the log of slow frames too: {file}.", {"file": log_file}))
	else:
		_text(box, "If the game stutters or is slow: turn on Show FPS in the settings (Graphics) and play again. The game then writes perf/slow-frames.log; please send it along.")
	_link(box, "Open the game's folder", func(): OS.shell_open(ProjectSettings.globalize_path("user://")), false)
	var row := Dialogs._buttons(box)
	Dialogs.ok_button(row, "OK", func(): layer.queue_free())
	return layer


static func _text(box: VBoxContainer, text: String) -> void:
	var l := Dialogs.label(Lang.t(text))
	l.add_theme_font_size_override("font_size", 21)
	l.custom_minimum_size = Vector2(640, 0)
	box.add_child(l)


## An entry in a link's colour; web: it says that the browser opened the page.
static func _link(box: VBoxContainer, text: String, action: Callable, web: bool) -> Button:
	var b := Dialogs.entry(text, 22)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, LINK_COLOR)
	if action.is_valid():
		b.pressed.connect(func():
			action.call()
			if web:
				b.text = Lang.t("A page has been opened in your browser."))
	box.add_child(b)
	return b
