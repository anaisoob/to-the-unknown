extends RefCounted
## Linux: the to-the-unknown.desktop next to the program (tools/export.sh) cannot name its icon
## by a relative path (the desktop entry specification wants a theme name or an absolute
## path), so it ships with a generic game icon. At each start the game writes the absolute path
## of to-the-unknown.png beside it into that file, so after the first start the file shows the
## game's icon, also after the folder was moved. Only that file is changed; nothing outside
## the game's folder.

const DESKTOP := "to-the-unknown.desktop"
const ICON := "to-the-unknown.png"


static func fix() -> void:
	if OS.get_name() != "Linux" or not OS.has_feature("template"):
		return
	var dir := OS.get_executable_path().get_base_dir()
	var desktop := dir.path_join(DESKTOP)
	var icon := dir.path_join(ICON)
	if not FileAccess.file_exists(desktop) or not FileAccess.file_exists(icon):
		return
	var text := FileAccess.get_file_as_string(desktop)
	var lines := text.split("\n")
	var changed := false
	for i in lines.size():
		if lines[i].begins_with("Icon=") and lines[i] != "Icon=" + icon:
			lines[i] = "Icon=" + icon
			changed = true
	if not changed:
		return
	var f := FileAccess.open(desktop, FileAccess.WRITE)  # the same file: it stays executable
	if f != null:
		f.store_string("\n".join(lines))
