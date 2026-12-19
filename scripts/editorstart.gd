extends RefCounted
## The map editor's start menu (horizons/gui/modules/editorstartmenu.py, editor_start_menu.xml):
## "Select map source" at the left - a new map of a size, an existing map (the game's and the
## player's own) or the map of a saved game - the choice at the right. OK starts the editor;
## on_start gets the map: "new:SIZE", a map's id or "save:PATH".

const Dialogs := preload("res://scripts/dialogs.gd")
const Maps := preload("res://scripts/maps.gd")
const NewGame := preload("res://scripts/newgame.gd")
const SaveGame := preload("res://scripts/savegame.gd")

const SIZES := [50, 100, 150, 200, 250]  # EditorCreateMapWidget.sizes
const DEFAULT_SIZE := 150


## The maps of get_maps: the player's (first, see newgame.playable_maps) and the game's (also
## the development ones).
static func all_maps() -> Array:
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gen/world.json"))
	return Maps.user_maps().map(func(m): return str(m.name)) + world.maps.map(func(m): return str(m.name))


static func open(parent: Node, on_start: Callable, in_game := false) -> void:
	var m := Dialogs.modal(parent, "", 760, "book")
	var box: VBoxContainer = m[1]
	var cols := HBoxContainer.new()
	cols.add_theme_constant_override("separation", 25)
	box.add_child(cols)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(300, 0)
	cols.add_child(left)
	Dialogs.headline("Select map source", left)
	var group := ButtonGroup.new()
	var new_map := NewGame._radio(left, "Create new map", group)
	var existing := NewGame._radio(left, "Load existing map", group)
	var saved := NewGame._radio(left, "Load saved game's map", group)
	var right := Control.new()
	right.custom_minimum_size = Vector2(320, 300)
	cols.add_child(right)

	# EditorCreateMapWidget: the sizes
	var size_page := VBoxContainer.new()
	right.add_child(size_page)
	size_page.add_child(Dialogs.label("Choose a map size:", 20))
	var size_group := ButtonGroup.new()
	var size_radios := {}
	for s in SIZES:
		size_radios[s] = NewGame._radio(size_page, Lang.t("{size}x{size} tiles", {"size": s}), size_group)
	size_radios[DEFAULT_SIZE].button_pressed = true

	# EditorSelectMapWidget / EditorSelectSavedGameWidget: a list and the map's picture
	var preview_page := func(headline: String, names: Array, map_of: Callable) -> Array:
		var page := VBoxContainer.new()
		page.visible = false
		right.add_child(page)
		page.add_child(Dialogs.label(headline, 20))
		var list := ItemList.new()
		list.custom_minimum_size = Vector2(300, 140)
		Dialogs.whole_rows(list, 140.0)
		list.focus_mode = Control.FOCUS_NONE
		for n in names:
			list.add_item(n)
		page.add_child(list)
		var picture := TextureRect.new()
		picture.custom_minimum_size = Vector2(NewGame.PREVIEW_SIZE)
		picture.stretch_mode = TextureRect.STRETCH_KEEP
		page.add_child(picture)
		list.item_selected.connect(func(i):
			var d: Dictionary = map_of.call(i)
			picture.texture = ImageTexture.create_from_image(NewGame.preview_of(d)) if not d.is_empty() else null)
		if not names.is_empty():
			list.select(0)
			list.item_selected.emit(0)
		return [page, list]
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gen/world.json"))
	var maps := all_maps()
	var map_page: Array = preview_page.call("Choose a map:", maps.map(func(n): return Maps.title(n)),
			func(i): return Maps.read(maps[i], world.get("ground_sets", {})))
	var saves := SaveGame.list_saves()
	var save_page: Array = preview_page.call("Choose a saved game's map:", saves.map(func(s): return str(s.name)),
			func(i): return _map_of_save(str(saves[i].path), world))

	var show := func():  # _select_mode
		size_page.visible = new_map.button_pressed
		map_page[0].visible = existing.button_pressed
		save_page[0].visible = saved.button_pressed
	for r in [new_map, existing, saved]:
		r.toggled.connect(func(_on): show.call())
	new_map.button_pressed = true
	show.call()

	var row := Dialogs._buttons(box)
	Dialogs.cancel_button(row, "Cancel" if in_game else "Exit to main menu", func(): m[0].queue_free())
	var start := func():  # act
		var id := ""
		if new_map.button_pressed:
			for s in SIZES:
				if size_radios[s].button_pressed:
					id = "new:%d" % s
		elif existing.button_pressed:
			var picked: PackedInt32Array = map_page[1].get_selected_items()
			if picked.is_empty():
				return
			id = maps[picked[0]]
		else:
			var picked: PackedInt32Array = save_page[1].get_selected_items()
			if picked.is_empty():
				return  # no saved games: nothing happens (as in the fork)
			id = "save:" + str(saves[picked[0]].path)
		m[0].queue_free()
		on_start.call(id)
	Dialogs.ok_button(row, "Start editor", start)
	for p in [map_page, save_page]:
		p[1].item_activated.connect(func(_i): start.call())


static func _map_of_save(path: String, world: Dictionary) -> Dictionary:
	var d := SaveGame.read(path)
	if d.has("map_data"):
		return d.map_data
	return Maps.read(str(d.get("map", "")), world.get("ground_sets", {}))
