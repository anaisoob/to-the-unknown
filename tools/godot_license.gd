extends SceneTree
## Prints the Godot engine's licence and the licences of the libraries in it (what a build
## must carry): godot --headless --script tools/godot_license.gd


func _init() -> void:
	var out := "The game runs on the Godot Engine (https://godotengine.org).\n\n" + Engine.get_license_text()
	out += "\n\nParts of the engine and their licences\n=======================================\n"
	for part in Engine.get_copyright_info():
		out += "\n%s\n" % part.name
		for p in part.parts:
			out += "  files: %s\n" % ", ".join(p.files)
			for c in p.copyright:
				out += "  (c) %s\n" % c
			out += "  licence: %s\n" % p.license
	var licenses := Engine.get_license_info()
	for name in licenses:
		out += "\n\n----- %s -----\n\n%s\n" % [name, licenses[name]]
	print(out)
	quit()
