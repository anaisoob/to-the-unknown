extends RefCounted
## The card of a good (right click on a good the house needs): who needs it and which
## buildings make it, down its chain to what nature gives. A building of the chain that the
## player may build already starts building with a click.

const Dialogs := preload("res://scripts/dialogs.gd")
const BuildMenu := preload("res://scripts/buildmenu.gd")
const MAX_DEPTH := 4   # meat: butchery <- farm <- pigsty; deeper chains stop there
const ICON := Vector2(40, 40)

var main
var _menu := {}   # building kind -> [build menu tab (its tier), its build menu id]
var _layer: CanvasLayer


func _init(main_node) -> void:
	main = main_node
	for i in main.world.build_menu.size():
		for row in main.world.build_menu[i].rows:
			for j in row.kinds.size():
				_menu[row.kinds[j]] = [i, int(row.ids[j]) if j < row.get("ids", []).size() else -1]


static func open(main_node, r: String) -> void:
	preload("res://scripts/goodscard.gd").new(main_node)._show(r)


## The good's name as the catalogue has it (capitalize() would make "Pigs For Slaughter").
func _name(r: String) -> String:
	return str(main.world.resources[r].name)


func _title(r: String) -> String:
	var n := _name(r)
	return n.substr(0, 1).to_upper() + n.substr(1)


## The buildable buildings with a production that makes r (houses do not count).
func producers(r: String) -> Array:
	var out := []
	for kind in main.world.buildings:
		var b: Dictionary = main.world.buildings[kind]
		if b.get("settler", false) or not _menu.has(kind):
			continue
		for line in b.productions:
			if line.produces.has(r) and not kind in out:
				out.append(kind)
	return out


## The goods a building makes r from.
func inputs(kind: String, r: String) -> Array:
	var out := []
	for recipe in recipes(kind, r):
		for c in recipe:
			if not c in out:
				out.append(c)
	return out


## Whether one of the goods comes only from a building left out of the build menu (convert_uh.py
## NOT_OFFERED: no cocoa without a cocoa field).
func not_offered(goods: Array, depth := 0) -> bool:
	return depth < 4 and goods.any(func(r):
		var made := false
		for kind in main.world.buildings:
			for line in main.world.buildings[kind].productions:
				if line.produces.has(r):
					if not kind in main.world.get("not_offered", []) and not not_offered(line.consumes.keys(), depth + 1):
						return false
					made = true
		return made)


## The goods each production line of kind making r takes, a list per line: all goods of
## one line are needed together, the lines are alternatives (a farm's food from potatoes
## or from cattle).
func recipes(kind: String, r: String) -> Array:
	var out := []
	for line in main.world.buildings[kind].productions:
		if line.produces.has(r) and not line.consumes.is_empty() and not not_offered(line.consumes.keys()):
			var goods: Array = line.consumes.keys()
			if not goods in out:
				out.append(goods)
	return out


## "a", "a and b", "a, b and c".
func _together(names: Array) -> String:
	if names.size() == 1:
		return str(names[0])
	return "%s %s %s" % [", ".join(names.slice(0, -1)), Lang.t("and"), names[-1]]


## The tiers whose houses consume r.
func needed_by(r: String) -> Array:
	var tiers := []
	for kind in main.world.buildings:
		var b: Dictionary = main.world.buildings[kind]
		if not b.get("settler", false):
			continue
		for line in b.productions:
			if not line.consumes.has(r):
				continue
			var levels: Array = line.levels if line.get("levels") != null else range(main.world.tier_names.size())
			for l in levels:
				if not int(l) in tiers:
					tiers.append(int(l))
	tiers.sort()
	return tiers


func _show(r: String) -> void:
	var m: Array = Dialogs.modal(main, _title(r), 460)
	_layer = m[0]
	var box: VBoxContainer = m[1]
	var head := HBoxContainer.new()
	var icon := TextureRect.new()
	icon.texture = main.ui.res_icon(r)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	head.add_child(icon)
	var tiers := needed_by(r)
	if not tiers.is_empty():
		var who := Dialogs.label(Lang.t("Your {tiers} need it.",
				{"tiers": ", ".join(tiers.map(func(t): return str(main.world.tier_names[t])))}))
		who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(who)
	box.add_child(head)
	var made := producers(r)
	var givers := handed_out_by(r) if made.is_empty() else []
	if not givers.is_empty():
		# community: the warehouse makes it, the main square hands it to the houses around
		box.add_child(Dialogs.label("Handed out by:"))
		var tree := VBoxContainer.new()
		box.add_child(tree)
		for kind in givers:
			tree.add_child(_row(kind, Lang.t("{building}: the houses within its reach get it",
					{"building": str(main.world.buildings[kind].name)}), 0))
		var hint := Dialogs.label("Click a building to build it.", 14)
		hint.modulate = Color(1, 1, 1, 0.75)
		box.add_child(hint)
	elif made.is_empty():
		box.add_child(Dialogs.label("No building makes it: it is bought, or nature gives it."))
	else:
		box.add_child(Dialogs.label("Made by:"))
		var tree := VBoxContainer.new()
		box.add_child(tree)
		_chain(tree, r, 0, {})
		var hint := Dialogs.label("Click a building to build it.", 14)
		hint.modulate = Color(1, 1, 1, 0.75)
		box.add_child(hint)
	var row: HBoxContainer = Dialogs._buttons(box)
	var ok := Dialogs.ok_button(row, "Close", func(): _layer.queue_free())
	Dialogs._keys(ok, [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE])


## A row for each building that makes r, and under it (indented) the makers of its inputs.
func _chain(tree: VBoxContainer, r: String, depth: int, seen: Dictionary) -> void:
	for kind in producers(r):
		if seen.has(kind + " " + r):  # the farm makes pigs and cattle for slaughter: both rows
			continue
		seen[kind + " " + r] = true
		var text := str(main.world.buildings[kind].name)
		var from := recipes(kind, r).map(func(goods): return _together(goods.map(func(c): return _name(c))))
		if not from.is_empty():
			text = Lang.t("{building}: {inputs} → {good}", {"building": text, "good": _name(r),
					"inputs": (" %s " % Lang.t("or")).join(from)})
		var tier: int = int(_menu[kind][0])
		if tier > int(main.sim.settler_level):
			text += " " + Lang.t("(from the {tier})", {"tier": str(main.world.tier_names[tier])})
		tree.add_child(_row(kind, text, depth))
		if depth + 1 < MAX_DEPTH:
			for c in inputs(kind, r):
				_chain(tree, c, depth + 1, seen)


## A building's button and its text, indented by depth.
func _row(kind: String, text: String, depth: int) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(24 * depth, 0)
	line.add_child(pad)
	line.add_child(_building_button(kind))
	var label := Dialogs.label(text, 15)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.custom_minimum_size = Vector2(300 - 24 * depth, 0)
	line.add_child(label)
	return line


## The buildable buildings that hand out a good nobody trades and no building of the build
## menu makes (community: the main square, as the house panel names it).
func handed_out_by(r: String) -> Array:
	if main.world.resources[r].tradeable:
		return []
	return main.sim._provider_kinds(r).filter(func(k): return _menu.has(k))


func _building_button(kind: String) -> Control:
	var b := TextureButton.new()
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.custom_minimum_size = ICON
	b.focus_mode = Control.FOCUS_NONE
	var id: int = int(_menu[kind][1])
	var t: Texture2D = BuildMenu.tex("%03d.png" % id) if id >= 0 else null
	if t == null:
		t = main.ui.atlas_icon(main.world.buildings[kind].rotations["45"])
	b.texture_normal = t
	b.tooltip_text = str(main.world.buildings[kind].name)
	var may: bool = main.ui.buildmenu.available(kind)
	b.modulate = Color.WHITE if may else Color(0.55, 0.55, 0.55)
	if may:
		b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		b.pressed.connect(func():
			_layer.queue_free()
			main.ui.select(null)
			main.start_building(kind))
	return b
