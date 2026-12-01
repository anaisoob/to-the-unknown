extends RefCounted
## Several selected things (horizons/gui/mousetools/selectiontool.py, selectmultitab.py): a
## dragged rectangle or Ctrl + click; orders go to every own ship; Ctrl + number makes a
## group, the number selects it. One selected thing stays main.selected, as before; of
## several, main.selected is the first own warship or ship.

const Main := preload("res://scripts/main.gd")
const DRAG2 := 10  # square of the pixels a drag needs (from 3 px)

var main: Main
var items: Array = []    # what is selected when it is more than one thing
var groups: Array = []   # Session.selection_groups: 0..9
var from = null          # screen point where the left button went down
var to = null            # where it is now, once it is a rectangle
var _old: Array = []     # kept while dragging with Ctrl
var layer: Control


func _init(view: Main) -> void:
	main = view
	for i in 10:
		groups.append([])


## The rectangle is drawn over the map, under the panels.
func add_layer(parent: Node) -> void:
	layer = Control.new()
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.draw.connect(func():
		if to != null:
			layer.draw_rect(_rect(), Color8(200, 200, 200), false, 1.0))
	parent.add_child(layer)


func _rect() -> Rect2:
	return Rect2(from, Vector2.ZERO).expand(to)


func own(o: Dictionary) -> bool:
	if o.has("ticks"):
		return o.get("owner") == "player" and not o.get("trader", false)
	return main.sim.building_owner(o) == main.sim.LOCAL


func all() -> Array:
	if items.size() > 1:
		return items.duplicate()
	return [main.selected] if main.selected != null else []


func has(o: Dictionary) -> bool:
	if main.selected != null and is_same(main.selected, o):
		return true
	return items.any(func(x): return is_same(x, o))


## The player's selected ships.
func ships() -> Array:
	return all().filter(func(o): return o.has("ticks") and own(o))


static func _without(list: Array, o) -> Array:
	return list.filter(func(x): return not is_same(x, o))


func press(at: Vector2, o, ctrl: bool) -> void:
	_old = all() if ctrl else []
	from = at
	to = null
	if not ctrl:
		main.ui.select(o)
	elif o != null:  # Ctrl: in or out
		var list := _without(all(), o)
		if list.size() == all().size():
			list.append(o)
		choose(list)


func motion(at: Vector2) -> void:
	if from == null:
		return
	if to != null or Vector2(from).distance_squared_to(at) >= DRAG2:
		to = at
		layer.queue_redraw()


func release() -> void:
	if to != null:
		var list := _old.duplicate()
		for o in _inside(_rect()):
			if not list.any(func(x): return is_same(x, o)):
				list.append(o)
		choose(list)
	from = null
	to = null
	layer.queue_redraw()


## What stands in the rectangle: if anything of the player's, only that.
func _inside(rect: Rect2) -> Array:
	var screen: Transform2D = main.get_viewport().get_canvas_transform()
	var out := []
	for entry in main.ships.ship_sprites.values():
		if rect.has_point(screen * entry[1].position):
			out.append(entry[0])
	for kind in main.sim.by_kind:
		if kind == "tree" or kind == "fishdeposit":
			continue
		for b in main.sim.by_kind[kind]:
			if main.selectable(b) and rect.has_point(screen * main.to_screen(main._middle(b.kind, b.origin, b.rot))):
				out.append(b)
	var mine := out.filter(own)
	return mine if not mine.is_empty() else out


## Selects these; several at once only of the player's.
func choose(list: Array) -> void:
	if list.size() > 1:
		var mine := list.filter(own)
		list = mine if not mine.is_empty() else [list[0]]
	if list.size() <= 1:
		main.ui.select(list[0] if list.size() == 1 else null)
		return
	items = list
	var first: Dictionary = list[0]
	for wanted in [func(o): return o.has("weapons") and o.has("ticks"), func(o): return o.has("ticks")]:
		var those := list.filter(wanted)
		if not those.is_empty():
			first = those[0]
			break
	main.ui.select_many(first)


## Something is gone (torn down, sunk).
func removed(o: Dictionary) -> void:
	for i in groups.size():
		groups[i] = _without(groups[i], o)
	_old = _without(_old, o)
	if items.size() > 1 and has(o):
		choose(_without(items, o))
	elif main.selected != null and is_same(main.selected, o):
		main.ui.select(null)


## The selected ships sail to a tile, several of them beside each other. False: none can.
func sail(cell: Vector2i) -> bool:
	var mine := ships()
	var ok := false
	var taken: Array = []
	for ship in mine:
		var spot := cell
		if mine.size() > 1:
			spot = _free_spot(cell, taken)
			taken.append(spot)
		if main.commands.give("sail", [int(ship.id), spot.x, spot.y]):
			ok = true
			main.ui.minimap.show_path(ship)
	return ok


## The nearest sea tile to cell with a gap to the others' places.
func _free_spot(cell: Vector2i, taken: Array) -> Vector2i:
	for r in 12:
		for x in range(cell.x - r, cell.x + r + 1):
			for y in range(cell.y - r, cell.y + r + 1):
				var c := Vector2i(x, y)
				if maxi(absi(x - cell.x), absi(y - cell.y)) != r or not main.sim.sea.call(c):
					continue
				if not taken.any(func(t): return maxi(absi(t.x - x), absi(t.y - y)) < 2):
					return c
	return cell


## The selected warships attack.
func attack(enemy: Dictionary) -> void:
	for ship in ships():
		if main.sim.combat.is_warship(ship):
			main.commands.give("attack", [int(ship.id), "ship" if enemy.has("ticks") else "building", int(enemy.id)])
			main.ui.minimap.show_path(ship)


## IngameGui.handle_selection_group.
func group_key(number: int, ctrl: bool) -> void:
	if ctrl:
		var list := all().filter(own)
		for i in groups.size():
			for o in list:
				groups[i] = _without(groups[i], o)
		groups[number] = list
		return
	main.stop_building()
	var list: Array = groups[number].filter(func(o): return not o.get("removed", false))
	choose(list)
	if not list.is_empty():
		center(main.selected)


func center(o: Dictionary) -> void:
	main.camera.position = main.to_screen(main.ships.ship_position(o) if o.has("ticks")
			else main._middle(o.kind, o.origin, o.rot))


## SHOW_SELECTED.
func show_selected() -> void:
	if main.selected == null:
		return
	center(main.selected)
	for ship in ships():
		main.ui.minimap.show_path(ship)


## Session.remove_selected.
func remove_selected() -> void:
	for o in all():
		if o.get("removed", false) or not own(o):
			continue
		if o.has("ticks"):
			main.commands.give("give_up", [int(o.id)])
		elif main._demolishable(o):
			main.commands.give("tear_range", [int(o.id)])


func save_state() -> Array:
	return groups.map(func(g): return g.map(func(o): return ["ship" if o.has("ticks") else "building", int(o.id)]))


func load_state(saved: Array) -> void:
	for i in mini(saved.size(), groups.size()):
		groups[i] = _found(saved[i])


func _found(list: Array) -> Array:
	var out := []
	for e in list:
		for o in (main.sim.ships if e[0] == "ship" else main.sim.buildings):
			if int(o.id) == int(e[1]):
				out.append(o)
	return out


## IngameGui.save_selection / load_selection.
func save_selected() -> Array:
	return all().map(func(o): return ["ship" if o.has("ticks") else "building", int(o.id)])


func load_selected(list: Array, tab: int) -> void:
	var found := _found(list)
	if found.is_empty():
		return
	choose(found)
	if tab > 0 and tab < main.ui.tab_names.size():
		main.ui._show_tab(tab)
