extends CanvasLayer
## Frames per second and frame times (settings: Graphics, "Show FPS"), over everything,
## in the menu and in the game. "max" is the longest frame of the last half second: a
## stutter shows there even when the average looks fine.

const Settings := preload("res://scripts/settings.gd")
const UPDATE_SECONDS := 0.5

var _label: Label
var _last := 0
var _frames := 0
var _total := 0
var _longest := 0
var _since := 0


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS  # also while the game is paused
	_label = Label.new()
	_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.position.y = 4
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_label.add_theme_font_size_override("font_size", 14)
	_label.add_theme_color_override("font_color", Color.WHITE)
	_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_label.add_theme_constant_override("outline_size", 4)
	add_child(_label)


func _process(_delta: float) -> void:
	var on: bool = Settings.option("ShowFPS")
	_label.visible = on
	var now := Time.get_ticks_usec()
	if not on:
		_last = 0
		return
	if _last > 0:
		var t := now - _last
		_frames += 1
		_total += t
		_longest = maxi(_longest, t)
	else:
		_since = now
	_last = now
	if now - _since >= UPDATE_SECONDS * 1000000 and _frames > 0:
		var avg := _total / float(_frames) / 1000.0
		_label.text = "%d FPS   %.1f ms   max %.1f ms" % [roundi(1000.0 / avg), avg, _longest / 1000.0]
		_frames = 0
		_total = 0
		_longest = 0
		_since = now
