extends RefCounted
## The fork's mouse cursors (horizons/engine/engine.py cursor_images): the normal one, the
## tearing tool's, the sword over an enemy a selected warship can attack, the text cursor
## over text fields. They click with their top left corner, the text cursor with the middle
## of its beam. Over the GUI the normal cursor shows whatever the tool (upstream #1291).

const FILES := {
	"default": "cursor.png",
	"tearing": "cursor_tear.png",
	"attacking": "cursor_attack.png",
	"text": "cursor_text.png",
	"pipette": "cursor_pipette.png",
}

static var _textures := {}
static var _scaled := {}  # which -> the image at the interface size (settings.gd apply_ui_scale)
static var _scale := 1.0  # the interface size _scaled was made for
static var _shown := ""


static func _texture(which: String) -> Texture2D:
	if not _textures.has(which) and FILES.has(which):
		var path := "res://gen/gui/images/cursors/%s" % FILES[which]
		_textures[which] = load(path) if ResourceLoader.exists(path) else null
	return _textures.get(which)


## The cursor at the interface size: the system shows a cursor's image at its own size, so a
## larger interface (menus, text) gets a larger cursor too.
static func _sized(which: String) -> Texture2D:
	var tex := _texture(which)
	var f := (Engine.get_main_loop() as SceneTree).root.content_scale_factor
	if tex == null or f < 1.01:
		return tex
	if not is_equal_approx(f, _scale):
		_scaled.clear()
		_scale = f
	if not _scaled.has(which):
		var image := tex.get_image().duplicate() as Image  # resized below: not the texture's own
		if image.is_compressed():
			image.decompress()
		var size := (Vector2(image.get_size()) * f).round()
		size = size.min(Vector2(256, 256))  # the most a system cursor may be
		var hd := _hd_image(which)  # drawn anew at twice the size (art/cursors): sharp
		if hd != null:
			hd.resize(int(size.x), int(size.y), Image.INTERPOLATE_LANCZOS)
			image = hd
		else:
			image.resize(int(size.x), int(size.y), Image.INTERPOLATE_NEAREST if is_equal_approx(f, roundf(f)) else Image.INTERPOLATE_BILINEAR)
		_scaled[which] = ImageTexture.create_from_image(image)
	return _scaled[which]


## The cursor's picture at twice the size (<file>@2x.png beside it), or null.
static func _hd_image(which: String) -> Image:
	if not FILES.has(which):
		return null
	var path := "res://gen/gui/images/cursors/%s@2x.png" % str(FILES[which]).get_basename()
	if not ResourceLoader.exists(path):
		return null
	var image := (load(path) as Texture2D).get_image().duplicate() as Image
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	return image


## The interface size changed: the cursors again at the new size.
static func rescale() -> void:
	if _shown == "":
		return
	var was := _shown
	install()
	show(was)


## A cursor of the game's own (the map editor's ground), shown by its name.
static func add(which: String, tex: Texture2D) -> void:
	_textures[which] = tex
	_scaled.erase(which)


## The normal cursor and the text cursor (call once per scene).
static func install() -> void:
	_shown = ""
	show("default")
	var text := _sized("text")
	if text != null:
		Input.set_custom_mouse_cursor(text, Input.CURSOR_IBEAM, text.get_size() / 2)


## The arrow cursor becomes this image (only when it changes).
static func show(which: String) -> void:
	if which == _shown:
		return
	var tex := _sized(which)
	if tex == null:
		return
	_shown = which
	Input.set_custom_mouse_cursor(tex, Input.CURSOR_ARROW, Vector2.ZERO)
	if OS.has_environment("UH_CURSOR_LOG"):  # tests: which cursor shows
		print("cursor ", which)


## At exit: Input lets go of the images, the cache empties (else they leak at exit).
static func release() -> void:
	Input.set_custom_mouse_cursor(null, Input.CURSOR_ARROW)
	Input.set_custom_mouse_cursor(null, Input.CURSOR_IBEAM)
	_textures.clear()
	_scaled.clear()
	_shown = ""
