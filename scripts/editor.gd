extends RefCounted
## The map editor (horizons/editor): the islands of a map are painted with four grounds
## (grass, sand, shallow and deep water); the edges between them follow by themselves.
##   WorldEditor      the map's tiles, saving the map (user://maps, see maps.gd)
##   IntermediateMap  a height (0 deep water .. 3 grass) per tile corner; a tile is made of
##                    its four corners, neighbours differ by at most one step
##   TileLayingTool   the brush under the mouse, left click or drag paints, right click stops
##   IngameGui        the minimap with zoom and rotation and the game menu; the settings tab
##                    (brush size, ground); Esc, F1, the quicksave key
## No time passes on the map: no ships, trees, deposits, trader or pirate.

const Main := preload("res://scripts/main.gd")
const Maps := preload("res://scripts/maps.gd")
const Dialogs := preload("res://scripts/dialogs.gd")
const Cursors := preload("res://scripts/cursors.gd")
const Hotkeys := preload("res://scripts/hotkeys.gd")

const MIN_BRUSH_SIZE := 1        # EDITOR
const MAX_BRUSH_SIZE := 3
const DEFAULT_BRUSH_SIZE := 1
const HIGHLIGHT := Color8(0, 200, 90, 110)  # TileLayingTool.HIGHLIGHT_COLOR

# GROUND (horizons/constants.py): [ground id, shape, rotation]
const DEFAULT_LAND := [3, "straight", 45]
const SAND := [6, "straight", 45]
const SHALLOW_WATER := [1, "straight", 45]
const WATER := [0, "straight", 45]
# IntermediateMap: the height of a corner
const DEEP_WATER_H := 0
const SHALLOW_WATER_H := 1
const SAND_H := 2
const GRASS_H := 3

var main: Main
var tiles := {}       # Vector2i -> [ground id, shape, rotation]; none: the open sea
var min_x := 0        # world.bounds: the tiles from min to max (max not included)
var min_y := 0
var max_x := 0
var max_y := 0
var _map := {}        # IntermediateMap._map: corner -> height
var _imax_x := 0      # IntermediateMap.max_x / max_y
var _imax_y := 0
var brush_size := DEFAULT_BRUSH_SIZE
var tool = null       # the ground being laid (TileLayingTool), null: the selection tool
var changed := false  # since the last save (asked before leaving)
var _painting := false
var _last_corner = null
var _dirty := {}      # chunks whose tiles changed: rebuilt at the end of a stroke step
var _highlight: Node2D
var _brush_cells: Array = []
var _size_buttons := {}


func _init(view: Main) -> void:
	main = view


## EditorSession.load / WorldEditor.__init__ / IngameGui.setup.
func setup() -> void:
	var b: Array = main.world.bounds
	min_x = int(b[0])
	min_y = int(b[1])
	max_x = int(b[2])
	max_y = int(b[3])
	for g in main.world.ground:
		tiles[Vector2i(int(g[0]), int(g[1]))] = [int(g[2]), str(g[3]).get_slice("+", 1), int(g[4])]
	_init_map()
	_highlight = Node2D.new()
	_highlight.z_index = 1
	_highlight.draw.connect(_draw_highlight)
	main.add_child(_highlight)
	_center_view()
	_setup_hud()
	for d in [DEFAULT_LAND, SAND, SHALLOW_WATER]:  # the cursors now, under the loading screen
		Cursors.add("ground%d" % int(d[0]), ImageTexture.create_from_image(_cursor_image(d)))
	_page_images.clear()


func _center_view() -> void:
	var c := Vector2i(floori((min_x + max_x - 1) / 2.0), floori((min_y + max_y - 1) / 2.0))
	main.camera.position = main.to_screen(Vector2(c))


# --- the interface (editor/gui.py IngameGui, SettingsTab) ---------------------------------------

## Only the minimap with zoom, rotation and the game menu; the settings tab beside it.
func _setup_hud() -> void:
	var hud = main.ui.hud
	hud.resbar.visible = false
	hud.city.visible = false
	for b in [hud.speed_up, hud.speed_down]:
		b.visible = false
	hud.speed_text.visible = false
	var below: Control = hud.mainhud.get_child(hud.mainhud.get_child_count() - 1)
	for c in below.get_children():  # the build, tear, logbook and diplomacy buttons go
		if c is TextureButton and not c.name in ["gamemenu", "rotate_left", "rotate_right"]:
			c.visible = false
	main.ui.minimap.tooltip_text = "Left click: look there."
	hud.panel.custom_minimum_size = Vector2(251, 60 + 4 * 50 + 88)  # TabBG amount 4
	hud.show_panel(_settings_tab(), [["images/tabwidget/tab", "Settings", true]], func(_i): pass)


## editor_settings.xml: the brush sizes 1 to 3, the four grounds, the hint.
func _settings_tab() -> Control:
	var hud = main.ui.hud
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	box.add_child(hud.label("Select brush size:", "LinLibertineC", 18))
	var sizes := HBoxContainer.new()
	sizes.add_theme_constant_override("separation", 10)
	box.add_child(sizes)
	for i in range(MIN_BRUSH_SIZE, MAX_BRUSH_SIZE + 1):
		var col := VBoxContainer.new()
		var b := TextureButton.new()
		b.focus_mode = Control.FOCUS_NONE
		b.texture_hover = hud.tex("icons/ship/smallbutton_h.png")
		b.pressed.connect(set_brush_size.bind(i))
		col.add_child(b)
		var l: Label = hud.label(str(i), "LinLibertine", 16)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		col.add_child(l)
		sizes.add_child(col)
		_size_buttons[i] = b
	set_brush_size(brush_size)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 12)
	box.add_child(gap)
	box.add_child(hud.label("Select terrain:", "LinLibertineC", 18))
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 8)
	box.add_child(grid)
	for e in [[DEFAULT_LAND], [SAND], [SHALLOW_WATER], [WATER]]:
		var b := TextureButton.new()
		b.focus_mode = Control.FOCUS_NONE
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
		b.custom_minimum_size = Vector2(64, 32)
		b.texture_normal = _tile_texture(e[0])
		b.pressed.connect(set_tool.bind(e[0]))
		grid.add_child(b)
	box.add_child(hud.label("(right click to stop)", "LinLibertine", 15))
	return box


## SettingsTab._change_brush_size: the chosen size's button lit.
func set_brush_size(size: int) -> void:
	brush_size = size
	var hud = main.ui.hud
	for i in _size_buttons:
		_size_buttons[i].texture_normal = hud.tex("icons/ship/smallbutton_a.png" if i == size else "icons/ship/smallbutton.png")
	_update_highlight()


## The first image of a ground's straight tile (SettingsTab._get_tile_image).
func _tile_frame(details: Array) -> Array:
	var key := Maps.tile_key(int(details[0]), str(details[1]), int(details[2]), Vector2i.ZERO, main.world.ground_sets)
	return main.world.tiles[key + "+45"].frames[0]


func _tile_texture(details: Array) -> Texture2D:
	var e := _tile_frame(details)
	var tex := AtlasTexture.new()
	tex.atlas = main.page(int(e[0]))
	tex.region = Rect2(e[1], e[2], e[3], e[4])
	return tex


var _page_images := {}  # atlas page -> its Image, uncompressed (for the cursors)


## The tile's image as a cursor, 64 pixels wide (TileLayingTool._set_cursor_image).
func _cursor_image(details: Array) -> Image:
	var e := _tile_frame(details)
	if not _page_images.has(int(e[0])):
		var whole: Image = main.page(int(e[0])).get_image()
		whole.decompress()
		_page_images[int(e[0])] = whole
	var img: Image = _page_images[int(e[0])].get_region(Rect2i(int(e[1]), int(e[2]), int(e[3]), int(e[4])))
	img.convert(Image.FORMAT_RGBA8)
	img.resize(64, maxi(1, int(round(64.0 * img.get_height() / img.get_width()))), Image.INTERPOLATE_BILINEAR)
	return img


## TileLayingTool: the cursor shows the ground (not deep water: its image is too big in the
## fork; here the sea looks like nothing as a cursor).
func set_tool(details: Array) -> void:
	tool = details
	_update_highlight()


func stop_tool() -> void:
	tool = null
	_painting = false
	_update_highlight()


## main._update_cursor, while the editor runs.
func update_cursor() -> void:
	if tool == null or tool[0] == 0 or main.get_viewport().gui_get_hovered_control() != null:
		Cursors.show("default")
		return
	Cursors.show("ground%d" % int(tool[0]))


# --- input -----------------------------------------------------------------------------------

## main._unhandled_input asks first; true: the editor took the event.
func input(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_MIDDLE]:
			return false  # zoom and the middle mouse button: as in the game
		if event.button_index == MOUSE_BUTTON_LEFT:
			_painting = event.pressed and tool != null
			_last_corner = null
			if _painting:
				_paint_at_mouse()
			return true
		if event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
			stop_tool()  # TileLayingTool: right click ends it (the selection tool has nothing)
		return true
	if event is InputEventMouseMotion:
		if _painting and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			_paint_at_mouse()
		_update_highlight()
		return true
	if event is InputEventKey and event.pressed and not event.echo:
		# editor IngameGui.on_key_press: Esc, quicksave and help; the arrow keys scroll
		if event.keycode == KEY_ESCAPE:
			if tool != null:
				stop_tool()
			else:
				main.pause_menu.open()
			return true
		match Hotkeys.action_of(event.keycode):
			"QUICKSAVE":
				quicksave()
			"HELP":
				main.toggle_help()
			"QUICKLOAD":  # MainListener: the newest quicksaved game (an unsaved map is asked about)
				ask_leave(main.quickload)
			"CONSOLE", "SCREENSHOT", "NEXT_TRACK", "MUTE_TRACK":
				return false  # MainListener's, as in the game (main.gd)
		return true
	return false


## The corner nearest to the mouse (get_world_location: roundhalfplus of the map point
## and a half).
func _corner_under_mouse() -> Vector2i:
	var t := main.to_tile(main.get_global_mouse_position())
	return Vector2i(floori(t.x + 1.0), floori(t.y + 1.0))


## Circle(center, brush_size - 1).tuple_iter
func _brush(center: Vector2i) -> Array:
	var out := []
	var r := brush_size - 1
	for x in range(center.x - r, center.x + r + 1):
		for y in range(center.y - r, center.y + r + 1):
			if (center.x - x) * (center.x - x) + (center.y - y) * (center.y - y) <= r * r:
				out.append(Vector2i(x, y))
	return out


func _paint_at_mouse() -> void:
	var c := _corner_under_mouse()
	if c == _last_corner:
		return
	_last_corner = c
	var chunk_count := main.chunks.size()
	set_south_east_corner(_brush(c), tool)
	if main.chunks.size() != chunk_count:  # new blocks of tiles: into the draw order
		main._order_chunks()
	for chunk in _dirty:
		chunk.rebuild()
	if not _dirty.is_empty():
		main._litter_ok.clear()  # litter needs habitat around the tree
	_dirty.clear()


## The brush's tiles under the mouse, while a ground is chosen (TileLayingTool._add_coloring).
func _update_highlight() -> void:
	_brush_cells = []
	if tool != null and main.get_viewport().gui_get_hovered_control() == null:
		for p in _brush(_corner_under_mouse()):
			if _in_bounds(p):
				_brush_cells.append(p)
	_highlight.queue_redraw()


func _draw_highlight() -> void:
	for p in _brush_cells:
		var d: PackedVector2Array = main.ground_diamond(Vector2(p) - Vector2(0.5, 0.5), Vector2(p) + Vector2(0.5, 0.5))
		_highlight.draw_colored_polygon(d, HIGHLIGHT)


# --- WorldEditor ---------------------------------------------------------------------------------

func _in_bounds(p: Vector2i) -> bool:
	return p.x >= min_x and p.x < max_x and p.y >= min_y and p.y < max_y


## WorldEditor.set_tile: deep water (0) takes the tile away, the open sea shows there.
func set_tile(p: Vector2i, details: Array) -> void:
	if not _in_bounds(p):
		return
	var gid := int(details[0])
	var old = tiles.get(p)
	if gid == 0:
		if old == null:
			return
		tiles.erase(p)
		main.ground.erase(p)
		var chunk = main.ground_chunk(p)
		chunk.set_cell(p, "", 0, 0, 1)
		_dirty[chunk] = true
	else:
		if old != null and int(old[0]) == gid and str(old[1]) == str(details[1]) and int(old[2]) == int(details[2]):
			return
		var key := Maps.tile_key(gid, str(details[1]), int(details[2]), p, main.world.ground_sets)
		if not main.world.tiles.has(key + "+45"):
			push_warning("editor: no tile %s" % key)
			return
		tiles[p] = [gid, str(details[1]), int(details[2])]
		main.ground[p] = gid
		var chunk = main.ground_chunk(p)
		chunk.set_cell(p, key, int(details[2]), gid, main.world.tiles[key + "+45"].frames.size())
		_dirty[chunk] = true
	changed = true
	main.ui.minimap.dirty = true  # Minimap.update(coords)


## The map's ground as the map files have it, by x then y.
func ground_list() -> Array:
	var cells: Array = tiles.keys()
	cells.sort()
	var out := []
	for p in cells:
		var t: Array = tiles[p]
		out.append([p.x, p.y, int(t[0]), Maps.tile_key(int(t[0]), str(t[1]), int(t[2]), p, main.world.ground_sets), int(t[2])])
	return out


## WorldEditor.save_map: user://maps/<name>.json, an old one of that name replaced.
func save_map(name: String) -> bool:
	if not Maps.write(name, Maps.from_ground(Maps.user_id(name), ground_list())):
		return false
	if name not in ["autosave", "quicksave"]:
		changed = false
	return true


## EditorSession.autosave: only while the editor is not paused (its menu).
func autosave() -> void:
	if main.tick_rate == 0:
		return
	if save_map("autosave"):
		main.ui.add_custom("Your map has been autosaved.", null, 15.0)


func quicksave() -> void:
	if save_map("quicksave"):
		main.ui.add_custom("Your map has been quicksaved.", null, 15.0)
	else:
		Dialogs.popup(main, "Failed to quicksave.", "An error happened during quicksave.\nYour map has not been saved.")


## IngameGui.show_save_map_dialog: a name (the player's maps listed), then saved.
func save_dialog(on_saved := Callable()) -> void:
	var m := Dialogs.modal(main, "Save map", 560, "book")
	var box: VBoxContainer = m[1]
	var names: Array = Maps.user_maps().map(func(e): return Maps.title(str(e.name)))
	box.add_child(Dialogs.label("Your maps:", 20))
	var list := ItemList.new()
	list.custom_minimum_size = Vector2(320, 200)
	Dialogs.whole_rows(list, 200.0)
	list.focus_mode = Control.FOCUS_NONE
	for n in names:
		list.add_item(n)
	box.add_child(list)
	box.add_child(Dialogs.label("Enter filename:"))
	var edit := LineEdit.new()
	edit.custom_minimum_size = Vector2(320, 0)
	box.add_child(edit)
	list.item_selected.connect(func(i): edit.text = names[i])
	var row := Dialogs._buttons(box)
	var save := func():
		var name := edit.text.strip_edges().validate_filename()
		if name == "":
			Dialogs.popup(main, "No filename given", "Please enter a valid filename.")
			return
		if name.to_lower() in ["autosave", "quicksave"]:  # the editor's own saves would overwrite it
			Dialogs.popup(main, "Invalid filename", "This name is used by the automatic saves. Please choose another one.")
			return
		var go := func():
			m[0].queue_free()
			if save_map(name):
				main.ui.add_custom("Your map has been saved.", null, 15.0)
				if on_saved.is_valid():
					on_saved.call()
			else:
				Dialogs.popup(main, "Error", "Failed to save.")
		if Maps.exists(name):
			Dialogs.confirm(main, "Confirmation for overwriting",
					Lang.t("A map with the name {name} already exists.", {"name": name}) + "\n" + Lang.t("Overwrite it?"), go)
		else:
			go.call()
	Dialogs.delete_button(row, "Delete selected map", func():  # SelectSavegameDialog's delete
		var picked := list.get_selected_items()
		if picked.is_empty():
			Dialogs.popup(main, "No file selected", "You need to select a map to delete.")
			return
		var name: String = names[picked[0]]
		Dialogs.confirm(main, "Confirm deletion", Lang.t("Do you really want to delete the map '{name}'?", {"name": name}), func():
			if DirAccess.remove_absolute(Maps.path_of(Maps.user_id(name))) != OK:
				Dialogs.popup(main, "Error!", "Failed to delete the map!")
				return
			names.remove_at(picked[0])
			list.remove_item(picked[0])))
	Dialogs.cancel_button(row, "Cancel", func(): m[0].queue_free())
	Dialogs.ok_button(row, "Save map", save)
	edit.text_submitted.connect(func(_t): save.call())
	edit.grab_focus.call_deferred()


# --- IntermediateMap ----------------------------------------------------------------------------

func _get_tile_repr(p: Vector2i) -> int:
	if not _in_bounds(p) or not tiles.has(p):
		return DEEP_WATER_H
	var t: Array = tiles[p]
	var id := int(t[0])
	if id <= 0:
		return DEEP_WATER_H
	elif id == 1:
		return SHALLOW_WATER_H
	elif id == 6:
		return SAND_H
	elif id == 3:
		return GRASS_H
	var offset := 0 if id == 2 else (1 if id == 5 else 2)
	var rotation := int(t[2]) / 90
	if t[1] == "straight":
		return offset + [1, 0, 0, 1][rotation]  # 2 low, 2 high
	elif t[1] == "curve_in":
		return offset + [1, 1, 0, 1][rotation]  # 1 low, 3 high
	return offset + [1, 0, 0, 0][rotation]  # 3 low, 1 high


func _init_map() -> void:
	_map = {}
	var width := max_x - min_x + 1
	var height := max_y - min_y + 1
	for y in height + 2:
		for x in width + 2:
			_map[Vector2i(x, y)] = _get_tile_repr(Vector2i(x + min_x - 1, y + min_y - 1))
	_imax_x = width - 1
	_imax_y = height - 1


func _distance_from_edge(c: Vector2i) -> int:
	return mini(mini(c.x, _imax_x - c.x), mini(c.y, _imax_y - c.y))


func _update_intermediate_coords(c: Vector2i, new_type: int) -> void:
	if _map[c] == new_type:
		return
	_map[c] = mini(new_type, _distance_from_edge(c))


func _fix_map(coords_list: Array, new_type: int) -> void:
	var changes := true
	while changes:
		changes = false
		for c in coords_list:
			var top_left: Vector2i = c
			if not _map.has(top_left):
				continue
			var bottom_right: Vector2i = c + Vector2i(1, 1)
			if not _map.has(bottom_right):
				continue
			if _map[top_left] != _map[bottom_right]:
				continue
			var bottom_left: Vector2i = c + Vector2i(0, 1)
			var top_right: Vector2i = c + Vector2i(1, 0)
			if _map[bottom_left] != _map[top_right]:
				continue
			var diff: int = _map[top_left] - _map[top_right]
			if diff == 0:
				continue
			var lower_corner := top_right if diff == 1 else top_left
			var higher_corner := top_left if diff == 1 else top_right
			var mi: int = _map[lower_corner]
			if new_type <= mi:
				_set_tiles([higher_corner], mi)
			else:
				_set_tiles([lower_corner], mi + 1)
			changes = true


## The brush's corners take the ground's height (tile_details: one of the four grounds).
func set_south_east_corner(raw_coords_list: Array, details: Array) -> void:
	var gid := int(details[0])
	var new_type := gid if gid != 6 else 2
	var coords_list := []
	for c in raw_coords_list:
		if not _in_bounds(c):
			continue
		var c2: Vector2i = c - Vector2i(min_x, min_y)
		if _map[c2] != new_type:
			coords_list.append(c2)
	if not coords_list.is_empty():
		_set_tiles(coords_list, new_type)


func _get_surrounding_coords(current: Array) -> Array:
	var current_set := {}
	for c in current:
		current_set[c] = true
	var result := {}
	for c in current:
		for dx in [-1, 0, 1]:
			for dy in [-1, 0, 1]:
				if dx == 0 and dy == 0:
					continue
				var c2: Vector2i = c + Vector2i(dx, dy)
				if _map.has(c2) and not current_set.has(c2):
					result[c2] = true
	var out: Array = result.keys()
	out.sort()
	return out


func _set_tiles(initial: Array, new_type: int) -> void:
	var last := []
	for c in initial:
		last.append(c)
		_update_intermediate_coords(c, new_type)
	for _i in 3:
		for c2 in _get_surrounding_coords(last):
			if not _map.has(c2):
				continue
			var cur_type: int = _map[c2]
			var best_new_type := cur_type
			var best_dist := 10
			for new_type2 in 4:
				if best_dist <= absi(new_type2 - cur_type):
					continue
				var suitable := true
				for u in last:
					if absi(u.x - c2.x) > 1 or absi(u.y - c2.y) > 1:
						continue
					if absi(_map[u] - new_type2) > 1:
						suitable = false
						break
				if not suitable:
					continue
				best_new_type = new_type2
				best_dist = absi(new_type2 - cur_type)
			_update_intermediate_coords(c2, best_new_type)
			last.append(c2)
	_fix_map(last, new_type)
	for c in last:
		_update_tile(c.x, c.y)


## The corners (top left, top right, bottom left, bottom right; 1 = the higher ones) -> the tile.
const TILE_DEF := {
	"0101": ["straight", 45], "1100": ["straight", 135],
	"1010": ["straight", 225], "0011": ["straight", 315],
	"0111": ["curve_in", 45], "1101": ["curve_in", 135],
	"1110": ["curve_in", 225], "1011": ["curve_in", 315],
	"0001": ["curve_out", 45], "0100": ["curve_out", 135],
	"1000": ["curve_out", 225], "0010": ["curve_out", 315],
}


func _update_tile(x: int, y: int) -> void:
	if not _map.has(Vector2i(x, y)) or not _map.has(Vector2i(x + 1, y + 1)):
		return
	var data := []
	for dy in 2:
		for dx in 2:
			data.append(_map[Vector2i(x + dx, y + dy)])
	var p := Vector2i(x + min_x, y + min_y)
	var minimum: int = data.min()
	if minimum < 0:
		return  # a corner past the map's edge (the fork would fail there)
	for i in 4:
		data[i] -= minimum
	if data.max() == 0:
		set_tile(p, [WATER, SHALLOW_WATER, SAND, DEFAULT_LAND][minimum])
	else:
		assert(data.max() == 1, "This should never happen")
		var tile_type := 2 if minimum == 0 else (5 if minimum == 1 else 4)
		var d: Array = TILE_DEF["%d%d%d%d" % data]
		set_tile(p, [tile_type, d[0], d[1]])


## Leaving the editor: the fork asks only in its menu ("abort the running session?"); here an
## unsaved map is also asked about when the window closes.
func ask_leave(on_leave: Callable, from_menu := false) -> void:
	if not changed and not from_menu:
		on_leave.call()
		return
	var text := "Are you sure you want to abort the running session?" if from_menu else "Are you sure you want to quit To The Unknown?"
	if changed:
		text += "\n" + Lang.t("Your map has not been saved.")
	Dialogs.confirm(main, "Quit Session" if from_menu else "Quit Game", text, on_leave)
