extends RefCounted
## Help and Credits of our fork's menus.
## Help: HelpDialog (horizons/gui/modules/help.py, help.xml): "Gameplay Tips" on the book
## card, the tips in a scroll box, OK returns. The tips are the loading screen's
## (GAMEPLAY_TIPS, without those about what the port does not have yet).
## Credits: CreditsPickbeltWidget (horizons/gui/widgets/pickbeltwidget.py, credits.xml):
## six pages chosen at the left, each with two scrolled columns of names; the converter
## reads them from credits.xml into gen/menu/credits.json.

const Dialogs := preload("res://scripts/dialogs.gd")
const MenuTheme := preload("res://scripts/menutheme.gd")
const Loading := preload("res://scripts/loading.gd")
const COLUMN := Vector2(310, 424)  # help.xml / credits.xml ScrollArea


## Returns the dialog's layer (freed when it closes).
static func open_help(parent: Node) -> CanvasLayer:
	var menu_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gen/menu/menu.json"))
	var tiers := int(menu_data.tiers)
	var m := Dialogs.modal(parent, "", 800, "book")
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 8)
	box.add_child(inner)
	Dialogs.headline("Gameplay Tips", inner)
	var tips := VBoxContainer.new()
	tips.add_theme_constant_override("separation", 6)
	for tip in Loading.GAMEPLAY_TIPS:
		var l := Dialogs.label(str(tip).replace("{tier}", str(tiers)))
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size = Vector2(COLUMN.x - 20, 0)
		tips.add_child(l)
	inner.add_child(_scroll(tips))
	var row := Dialogs._buttons(box)
	Dialogs.ok_button(row, "Return", func(): layer.queue_free())
	return layer


static func open_credits(parent: Node) -> CanvasLayer:
	var m := Dialogs.modal(parent, "", 1000, "book")
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	var sections: Array = JSON.parse_string(FileAccess.get_file_as_string("res://gen/menu/credits.json"))
	var main_row := HBoxContainer.new()
	main_row.add_theme_constant_override("separation", 14)
	box.add_child(main_row)
	var belts := VBoxContainer.new()
	belts.custom_minimum_size = Vector2(140, 0)
	belts.alignment = BoxContainer.ALIGNMENT_CENTER
	main_row.add_child(belts)
	var line := ColorRect.new()  # credits.xml: the line right of the page buttons
	line.custom_minimum_size = Vector2(1, 0)
	line.color = Color(MenuTheme.colour("headline"), 0.5)
	main_row.add_child(line)
	var pages := Control.new()
	pages.custom_minimum_size = Vector2(2 * COLUMN.x + 20, COLUMN.y)
	main_row.add_child(pages)
	var all_pages := []
	var group := ButtonGroup.new()
	for s in sections:
		var page := HBoxContainer.new()
		page.add_theme_constant_override("separation", 20)
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		for column in s.columns:
			page.add_child(_scroll(_column(column)))
		page.visible = all_pages.is_empty()
		pages.add_child(page)
		all_pages.append(page)
		var b := Button.new()
		b.text = s.name
		b.toggle_mode = true
		b.button_group = group
		b.focus_mode = Control.FOCUS_NONE
		b.button_pressed = page.visible
		b.pressed.connect(func():
			for p in all_pages:
				p.visible = p == page)
		belts.add_child(b)
	var row := Dialogs._buttons(box)
	Dialogs.ok_button(row, "Return", func(): layer.queue_free())
	return layer


## One column of a credits page: its headline with a line, then groups (a headline and
## the names, indented as CreditsPickbeltWidget does: margins 30).
static func _column(entries: Array) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	for e in entries:
		if e.has("title"):
			Dialogs.headline(e.title, col)
			continue
		var h := Dialogs.label(e.group, 20)
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 8)
		col.add_child(gap)
		col.add_child(h)
		var names := VBoxContainer.new()
		names.add_theme_constant_override("separation", 3)
		var indent := MarginContainer.new()
		indent.add_theme_constant_override("margin_left", 30)
		indent.add_child(names)
		col.add_child(indent)
		for n in e.names:
			var l := Dialogs.label(n)
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(COLUMN.x - 60, 0)
			names.add_child(l)
	return col


static func _scroll(content: Control) -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = COLUMN
	sc.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN  # the scroll bar next to the text
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.add_child(content)
	return sc
