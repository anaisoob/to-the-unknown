extends RefCounted
## ProductionOverview (horizons/gui/widgets/productionoverview.py, island_production.xml):
## what a settlement has produced so far, the most first; two pages side by side, flipping
## by two. The game goes on meanwhile.

const Dialogs := preload("res://scripts/dialogs.gd")
const Tabs := preload("res://scripts/tabs.gd")
const LINES_PER_PAGE := 12

var main
var st: Dictionary
var layer: CanvasLayer
var page := 0            # the left page shown
var _head: Label
var _columns: Array = []
var _buttons: Array = []  # back, forward
var _shown := ""


static func open(view, settlement: Dictionary) -> void:
	var w = new()
	w.main = view
	w.st = settlement
	w._build()


func _build() -> void:
	var m := Dialogs.modal(main, Lang.t("Production overview of {settlement}", {"settlement": str(st.name)}), 800, "book")
	layer = m[0]
	layer.set_meta("window", self)  # kept while open
	var box: VBoxContainer = m[1]
	_head = box.get_child(0)
	var spread := HBoxContainer.new()
	spread.add_theme_constant_override("separation", 60)
	spread.custom_minimum_size = Vector2(0, 360)
	box.add_child(spread)
	for i in 2:
		var column := VBoxContainer.new()
		column.custom_minimum_size = Vector2(300, 0)
		spread.add_child(column)
		_columns.append(column)
	var row := Dialogs._buttons(box)
	for e in [["parrow_right", "Go to next page", 2], ["parrow_left", "Go to previous page", -2]]:
		var b := TextureButton.new()
		b.texture_normal = Tabs._tex("images/buttons/%s.png" % e[0])
		b.texture_hover = Tabs._tex("images/buttons/%s_h.png" % e[0])
		b.texture_disabled = Tabs._tex("images/buttons/%s_bw.png" % e[0])
		b.tooltip_text = e[1]
		b.focus_mode = Control.FOCUS_NONE
		var step: int = e[2]
		b.pressed.connect(func():
			page = clampi(page + step, 0, _last_page())
			_refresh())
		Dialogs.add_left(row, b)
		_buttons.push_front(b)
	var ok := Dialogs.ok_button(row, "Close", func(): layer.queue_free())
	Dialogs._keys(ok, [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE])
	var t := Timer.new()
	t.wait_time = 1.0
	t.autostart = true
	t.timeout.connect(_refresh)
	layer.add_child(t)
	_refresh()


## displayed_resources: [good, amount] of those an inventory shows.
func goods() -> Array:
	var made: Dictionary = st.get("produced", {})
	var out := []
	for r in made:
		if main.world.resources.get(r, {}).get("inventory", true):
			out.append([r, int(made[r])])
	out.sort_custom(func(a, b): return a[1] > b[1] or (a[1] == b[1] and int(a[0]) < int(b[0])))
	return out


func _last_page() -> int:
	var pages := ceili(goods().size() / float(LINES_PER_PAGE))
	return maxi(0, pages - 1) / 2 * 2


func _refresh() -> void:
	page = mini(page, _last_page())
	_buttons[0].disabled = page == 0
	_buttons[1].disabled = page >= _last_page()
	_head.text = Lang.t("Production overview of {settlement}", {"settlement": str(st.name)})
	var list := goods().slice(page * LINES_PER_PAGE, (page + 2) * LINES_PER_PAGE)
	var key := "%d %s" % [page, list]
	if key == _shown:
		return
	_shown = key
	for c in _columns:
		for ch in c.get_children():
			ch.queue_free()
	for i in list.size():
		var row := HBoxContainer.new()
		var icon := TextureRect.new()
		icon.texture = Tabs._tex("icons/resources/32/%03d.png" % int(list[i][0]))
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(20, 20)
		row.add_child(icon)
		var name := Dialogs.label(str(main.world.resources[list[i][0]].name), 16)
		name.autowrap_mode = TextServer.AUTOWRAP_OFF
		name.custom_minimum_size = Vector2(160, 0)
		row.add_child(name)
		row.add_child(_number(list[i][1]))
		_columns[i / LINES_PER_PAGE].add_child(row)


func _number(n: int) -> Label:
	var l := Dialogs.label(str(n), 16)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	return l
