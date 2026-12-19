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
			_hd[hd] = t
			return t
	return load(p) if ResourceLoader.exists(p) else null
