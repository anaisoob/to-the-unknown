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
static var _shown := ""


static func _texture(which: String) -> Texture2D:
	if not _textures.has(which) and FILES.has(which):
		var path := "res://gen/gui/images/cursors/%s" % FILES[which]
		_textures[which] = load(path) if ResourceLoader.exists(path) else null
	return _textures.get(which)


## A cursor of the game's own (the map editor's ground), shown by its name.
static func add(which: String, tex: Texture2D) -> void:
	_textures[which] = tex


## The normal cursor and the text cursor (call once per scene).
static func install() -> void:
	_shown = ""
	show("default")
	var text := _texture("text")
	if text != null:
		Input.set_custom_mouse_cursor(text, Input.CURSOR_IBEAM, text.get_size() / 2)


## The arrow cursor becomes this image (only when it changes).
static func show(which: String) -> void:
	if which == _shown:
		return
	var tex := _texture(which)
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
	_shown = ""
