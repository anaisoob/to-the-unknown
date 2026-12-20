extends RefCounted
## The interface's pictures (gen/gui). With a larger interface (settings.gd apply_ui_scale)
## a picture that has a version drawn at twice the size (<name>@2x.png beside it, from
## tools/convert_uh.py) shows that one at the normal size, so it stays sharp.

const GUI := "res://gen/gui/"
static var _hd := {}  # path of the @2x picture -> its texture at the normal size


## The picture at path (under gen/gui), or null if there is none.
static func load_gui(path: String) -> Texture2D:
	var p := GUI + path
	var root := (Engine.get_main_loop() as SceneTree).root
	if root.content_scale_factor > 1.01:
		var hd := "%s@2x.%s" % [p.get_basename(), p.get_extension()]
		if _hd.has(hd):
			return _hd[hd]
		if ResourceLoader.exists(hd):
			var image := (load(hd) as Texture2D).get_image()
			if image.is_compressed():
				image.decompress()
			var t := ImageTexture.create_from_image(image)
			t.set_size_override(Vector2i((image.get_width() + 1) / 2, (image.get_height() + 1) / 2))
			t.set_meta("gui", path)
			_hd[hd] = t
			return t
	return load(p) if ResourceLoader.exists(p) else null


## The gen/gui path a texture was loaded from by load_gui, else "".
static func path_of(t: Texture2D) -> String:
	if t == null:
		return ""
	if t.has_meta("gui"):
		return str(t.get_meta("gui"))
	return t.resource_path.trim_prefix(GUI) if t.resource_path.begins_with(GUI) else ""


const _PROPS := {"TextureRect": ["texture"], "NinePatchRect": ["texture"], "TextureButton":
		["texture_normal", "texture_hover", "texture_pressed", "texture_disabled", "texture_focused"]}


## The interface size changed: every picture under node again in the version for the new
## size (sharp @2x ones at a larger size, the normal ones back at 100 %). Once per change.
static func refresh(node: Node) -> void:
	var props = _PROPS.get(node.get_class())
	if props != null:
		for prop in props:
			var path := path_of(node.get(prop))
			if path != "":
				var t := load_gui(path)
				if t != null:
					node.set(prop, t)
	for c in node.get_children():
		refresh(c)
