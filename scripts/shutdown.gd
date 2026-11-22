extends Node
## Before the program ends: what scripts keep in static variables (themes, cursor images,
## caches) is let go while the engine still runs. Freed only when the scripts go, after
## the graphics server, they ended in "double free or corruption" at exit on the user's PC.


## Instead of get_tree().quit(): the sounds stop first (Audio.stop_all).
func quit(tree: SceneTree) -> void:
	Audio.stop_all()
	tree.quit()


func _exit_tree() -> void:
	var MenuTheme := preload("res://scripts/menutheme.gd")
	MenuTheme._themes.clear()
	MenuTheme._roots.clear()
	MenuTheme._buttons.clear()
	MenuTheme._listeners.clear()
	var Cursors := preload("res://scripts/cursors.gd")
	Cursors._textures.clear()
	var Production := preload("res://scripts/ai/production.gd")
	Production._radius_offsets.clear()
	Production._outlines.clear()
	var Main := preload("res://scripts/main.gd")
	Main.next_game.clear()
	var Settings := preload("res://scripts/settings.gd")
	Settings._options.clear()
	Settings._autosave.clear()
	var Hotkeys := preload("res://scripts/hotkeys.gd")
	Hotkeys._bindings.clear()
