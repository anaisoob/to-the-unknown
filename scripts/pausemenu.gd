extends RefCounted
## The pause menu on Esc (ingamemenu.xml): the game pauses; return to it, save it under a
## name, load a game, or cancel it ("save before quitting?") and go back to the main menu.
## Settings and help are not ported yet.

const Main := preload("res://scripts/main.gd")
const Dialogs := preload("res://scripts/dialogs.gd")
const MENU_SCENE := "res://scenes/menu.tscn"

var main: Main
var layer: CanvasLayer = null
var _speed := 16


func _init(view: Main) -> void:
	main = view


func is_open() -> bool:
	return layer != null and is_instance_valid(layer)


func open() -> void:
	if is_open():
		return
	_speed = main.tick_rate if main.tick_rate > 0 else 16
	main.set_speed(0)  # PauseCommand
	var m := Dialogs.modal(main, "Game paused", 340)
	layer = m[0]
	var box: VBoxContainer = m[1]
	var brand := Dialogs.label("TO THE UNKNOWN", 14)
	box.add_child(brand)
	box.move_child(brand, 0)
	for e in [["Return to game", close], ["Save game", _save], ["Load game", _load],
			["Settings", func(): preload("res://scripts/settings.gd").open(main)], ["Cancel game", _cancel]]:
		var b := Dialogs.entry(e[0], 24)
		b.pressed.connect(e[1])
		box.add_child(b)
	var hint := Dialogs.label("Esc  /  Return to game", 14)
	box.add_child(hint)


## The speed the game had before the menu paused it (saved games keep running).
func speed_before() -> int:
	return _speed


func close() -> void:
	if is_open():
		layer.queue_free()
	layer = null
	main.set_speed(_speed)


func _save() -> void:
	Dialogs.save_name(main, func(path):
		main.saves.save_game(path, "SAVED_GAME")
		close())


func _load() -> void:
	Dialogs.load_game(main, func(path):
		Main.pending_load = path
		main.get_tree().reload_current_scene())


## confirm_quit_session: saved like a quicksave, so "Continue" picks it up.
func _cancel() -> void:
	Dialogs.quit_session(main, "Cancel game", func(choice):
		if choice == "save" and not main.saves.save_game(main.saves.SAVE_PATH, "QUICKSAVE"):
			return
		main.get_tree().change_scene_to_file(MENU_SCENE))
