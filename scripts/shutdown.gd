extends Node
## Before the program ends: what scripts keep in static variables (themes, cursor images,
## caches) is let go while the engine still runs. Freed only when the scripts go, after
## the graphics server, they ended in "double free or corruption" at exit on the user's PC.


func _init() -> void:  # the first autoload: before the others read their settings
	_move_old_user_data()


## Up to 0.1.0 the game kept its saves and settings in Godot's default place
## (app_userdata/To The Unknown (Godot proof)); now in its own (to-the-unknown, beside
## godot/ in the user's data folder). Copied over once, while the new place has neither.
## Not copied: what the engine makes again (logs, shader cache) and the network's temporary games.
const _NOT_COPIED := ["logs", "shader_cache", "objectdb_snapshots", "net", "perf", "vulkan"]


static func _move_old_user_data() -> void:
	var new := OS.get_user_data_dir()
	var old := OS.get_data_dir().path_join("godot/app_userdata/To The Unknown (Godot proof)")
	if old == new or not DirAccess.dir_exists_absolute(old) or FileAccess.file_exists(new.path_join("settings.cfg")) \
			or DirAccess.dir_exists_absolute(new.path_join("saves")):
		return
	DirAccess.make_dir_recursive_absolute(new)
	for f in DirAccess.get_files_at(old):
		DirAccess.copy_absolute(old.path_join(f), new.path_join(f))
	for d in DirAccess.get_directories_at(old):
		if d not in _NOT_COPIED:
			_copy_dir(old.path_join(d), new.path_join(d))


static func _copy_dir(from: String, to: String) -> void:
	DirAccess.make_dir_recursive_absolute(to)
	for f in DirAccess.get_files_at(from):
		DirAccess.copy_absolute(from.path_join(f), to.path_join(f))
	for d in DirAccess.get_directories_at(from):
		_copy_dir(from.path_join(d), to.path_join(d))


## Instead of get_tree().quit(): the sounds stop first (Audio.stop_all), and the program
## ends a moment later: the audio server lets go of a stopped sound only in its next mix,
## and the sounds still held at exit (a click on the Quit button) were reported as leaked.
func quit(tree: SceneTree) -> void:
	Audio.stop_all()
	await tree.create_timer(0.1, true, false, true).timeout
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
