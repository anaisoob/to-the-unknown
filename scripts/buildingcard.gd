extends RefCounted
## The card of a building (right click on its build menu button, or the "?" of its panel): what
## it makes and takes a minute at full work, how many buildings must feed it, and how many
## houses or other buildings it can supply. Worked out from the production lines, so the
## numbers are "about": the real rate waits for carriers, roads and the goods themselves.

const Dialogs := preload("res://scripts/dialogs.gd")
const GoodsCard := preload("res://scripts/goodscard.gd")
## A 3x3 farm with range 3: ten 3x3 fields fit in reach (counted by trying every layout),
## about eight leave room for its road.
const FIELDS_FIT := 8
const FIELDS_MAX := 10
const EXAMPLE_FIELD := "pasture"  # wool for weavers: the chain players get wrong most
const INSTANT := 2.0  # a line this quick only turns what comes in (a farm's fields' goods)

var main
var goods  # goodscard.gd: names, producers, the build menu's buttons
var _layer: CanvasLayer


func _init(main_node) -> void:
	main = main_node
	goods = GoodsCard.new(main_node)


static func open(main_node, kind: String) -> void:
	preload("res://scripts/buildingcard.gd").new(main_node)._show(kind)


func _b(kind: String) -> Dictionary:
	return main.world.buildings[kind]


func _bname(kind: String) -> String:
	return str(_b(kind).name)


## 2.5 -> "2.5", 3.0 -> "3", 0.333 -> "0.3"
static func number(x: float) -> String:
	var r := snappedf(x, 0.1) if x < 10.0 else roundf(x)
	return str(int(r)) if is_equal_approx(r, roundf(r)) else "%.1f" % r


## The lines that make something at their own pace (not the quick turning of a field's goods),
## without those a player cannot feed (the pastry shop's cocoa).
func _work_lines(kind: String) -> Array:
	var lines: Array = _b(kind).productions
	if not kind in main.world.get("not_offered", []):
		lines = lines.filter(func(l): return not goods.not_offered(l.consumes.keys()))
	return lines.filter(func(l): return (float(l.time) > INSTANT or l.consumes.is_empty()) \
			and (not l.produces.is_empty() or _only_goods(l)))


func _turn_lines(kind: String) -> Array:
	return _b(kind).productions.filter(func(l): return float(l.time) <= INSTANT and not l.consumes.is_empty() \
			and not l.produces.is_empty())  # (not the fire service, which puts out a "fire")


## A line that makes nothing but uses goods up (the doctor's herbs, the pavilion's candles),
## not one that waits for a fire or a disease.
func _only_goods(line: Dictionary) -> bool:
	return line.consumes.keys().all(func(r): return bool(main.world.resources[str(r)].get("inventory", false)))


## Where r comes from at its own pace: [[kind, r a minute one of them gives, via kind or ""]].
## A farm only turns its fields' goods, so wool comes from pastures via a farm.
func sources(r: String, depth := 0) -> Array:
	var out := []
	for kind in goods.producers(r):
		for line in _b(kind).productions:
			if not line.produces.has(r):
				continue
			if float(line.time) > INSTANT or line.consumes.is_empty():
				out.append([kind, float(line.produces[r]) * 60.0 / float(line.time), ""])
			elif depth < 3:
				for c in line.consumes:  # one c makes produces[r] / consumes[c] of r
					var ratio := float(line.produces[r]) / float(line.consumes[c])
					for s in sources(str(c), depth + 1):
						out.append([s[0], float(s[1]) * ratio, kind])
	return out


## Who takes r: [["house", tier, r a minute one house takes] or [kind, r a minute, ""]],
## following a farm's turning (lamb wool -> wool -> weaver).
func takers(r: String, depth := 0) -> Array:
	var out := []
	for kind in main.world.buildings:
		var b: Dictionary = main.world.buildings[kind]
		for line in b.productions:
			if not line.consumes.has(r):
				continue
			var per_min := float(line.consumes[r]) * 60.0 / float(line.time)
			if b.get("settler", false):
				var levels: Array = line.levels if line.get("levels") != null else range(main.world.tier_names.size())
				for l in levels:
					out.append(["house", int(l), per_min])
			elif float(line.time) <= INSTANT and depth < 3:
				for p in line.produces:  # turned into p one for one (or as the line says)
					var ratio := float(line.consumes[r]) / float(line.produces[p])
					for t in takers(str(p), depth + 1):
						out.append([t[0], t[1], float(t[2]) * ratio] if t[0] == "house" else [t[0], float(t[1]) * ratio, kind])
			elif goods._menu.has(kind):
				out.append([kind, per_min, ""])
	return out


func _show(kind: String) -> void:
	var m: Array = Dialogs.modal(main, _bname(kind), 520)
	_layer = m[0]
	goods._layer = _layer  # its building buttons close the card
	var box: VBoxContainer = m[1]
	var work := _work_lines(kind)
	var turns := _turn_lines(kind)
	if _b(kind).get("settler", false):
		_house(box, kind)
		work = []
	elif kind == "warehouse":  # its community is the settlement's (main squares hand it out), not "900 houses"
		_text(box, "Stores the settlement's goods; its carriers fetch them within its range.")
		work = []
	elif work.all(func(l): return l.produces.is_empty()) and turns.is_empty() and str(_b(kind).get("tooltip", "")) != "":
		_text(box, str(_b(kind).tooltip))  # a main square, tower or school: what it does
	for line in work:
		_line_rows(box, kind, line)
	if not turns.is_empty():  # a farm: room for fields, and one example; each field's card says the rest
		_head(box, Lang.t("About {fields} fields fit around it (at most {most}).", {"fields": FIELDS_FIT, "most": FIELDS_MAX}))
		_text(box, "It turns whatever its fields give into goods, as fast as it comes.", 1)
		_example(box, kind)
	var radius := int(_b(kind).get("radius", 0))
	if radius > 0 and not _b(kind).get("settler", false):
		_text(box, Lang.t("Its range: {tiles} tiles.", {"tiles": radius}))
	if not work.is_empty():
		var hint := Dialogs.label("About: the real numbers wait for carriers, roads and the goods themselves.", 14)
		hint.modulate = Color(1, 1, 1, 0.75)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.custom_minimum_size = Vector2(440, 0)
		box.add_child(hint)
	var row: HBoxContainer = Dialogs._buttons(box)
	var ok := Dialogs.ok_button(row, "Close", func(): _layer.queue_free())
	Dialogs._keys(ok, [KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE])


## One production line: what it makes, what it takes and who feeds it, whom it supplies.
func _line_rows(box: VBoxContainer, kind: String, line: Dictionary) -> void:
	var t := float(line.time)
	if line.produces.is_empty():
		if line.consumes.has(main.sim.CANDLES):
			_head(box, "With merchants in town it also needs candles.")
		_takes(box, line)
	for p in line.produces:
		var made := float(line.produces[p]) * 60.0 / t
		_head(box, Lang.t("Makes {good}: about {amount} a minute at full work.", {"good": goods._name(str(p)), "amount": number(made)}))
		_takes(box, line)
		_supplies(box, str(p), made)


func _takes(box: VBoxContainer, line: Dictionary) -> void:
	for c in line.consumes:
		var need := float(line.consumes[c]) * 60.0 / float(line.time)
		var from := sources(str(c))
		if from.is_empty():
			_text(box, Lang.t("Takes {amount} {good} a minute.", {"amount": number(need), "good": goods._name(str(c))}), 1)
			continue
		for s in from:
			var n := need / float(s[1])
			var who := _bname(s[0]) if s[2] == "" else Lang.t("{fields} (fields of a {farm})", {"fields": _bname(s[0]), "farm": _bname(s[2])})
			_building_text(box, s[0], Lang.t("Takes {amount} {good} a minute: about {count} × {building}.",
					{"amount": number(need), "good": goods._name(str(c)), "count": number(n), "building": who}), 1)


func _supplies(box: VBoxContainer, r: String, made: float) -> void:
	var houses := {}  # tier -> r a minute one house takes
	var shown := {}
	for t in takers(r):
		if t[0] == "house":
			houses[t[1]] = maxf(float(houses.get(t[1], 0.0)), float(t[2]))
		elif not shown.has(t[0]):
			shown[t[0]] = true
			var via := "" if t[2] == "" else " " + Lang.t("(via a {farm})", {"farm": _bname(t[2])})
			var count := made / float(t[1])
			if count < 1.0:  # a pasture: "a weaver's hut needs about 2.5 of them", not "0.4 huts"
				_building_text(box, t[0], Lang.t("One {building}{via} needs about {count} of them.",
						{"count": number(1.0 / count), "building": _bname(t[0]), "via": via}), 1)
			else:
				_building_text(box, t[0], Lang.t("Enough for about {count} × {building}{via}.",
						{"count": number(count), "building": _bname(t[0]), "via": via}), 1)
	if houses.is_empty():
		return
	var counts := {}  # houses supplied -> tiers
	for tier in houses:
		var n := number(made / float(houses[tier]))
		if not counts.has(n):
			counts[n] = []
		counts[n].append(str(main.world.tier_names[tier]))
	for n in counts:
		_text(box, Lang.t("Enough for about {count} houses of the {tiers}.", {"count": n, "tiers": goods._together(counts[n])}), 1)


func _head(box: VBoxContainer, text: String) -> void:
	var l := Dialogs.label(text, 17)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(440, 0)
	box.add_child(l)


func _text(box: VBoxContainer, text: String, depth := 0) -> void:
	var line := HBoxContainer.new()
	var pad := Control.new()
	pad.custom_minimum_size = Vector2(24 * depth + 46 * int(depth > 0), 0)
	line.add_child(pad)
	var l := Dialogs.label(text, 15)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.custom_minimum_size = Vector2(380 - 24 * depth, 0)
	line.add_child(l)
	box.add_child(line)


func _building_text(box: VBoxContainer, kind: String, text: String, depth := 0) -> void:
	if not goods._menu.has(kind):
		_text(box, text, depth)
		return
	var line: Control = goods._row(kind, text, depth)
	box.add_child(line)


## "For example: 8 × Pasture give about 16 wool a minute, enough for about 3 × Weaver's Hut."
func _example(box: VBoxContainer, farm: String) -> void:
	if not main.world.buildings.has(EXAMPLE_FIELD):
		return
	for fl in _b(EXAMPLE_FIELD).productions:
		for raw in fl.produces:
			var per_min := float(fl.produces[raw]) * 60.0 / float(fl.time) * FIELDS_FIT
			for line in _turn_lines(farm):
				if not line.consumes.has(raw):
					continue
				for good in line.produces:
					var amount := per_min * float(line.produces[good]) / float(line.consumes[raw])
					for t in takers(str(good)):
						if t[0] == "house" or t[2] != "":
							continue
						_building_text(box, t[0], Lang.t("For example: {fields} × {field} give about {amount} {good} a minute, enough for about {count} × {building}.",
								{"fields": FIELDS_FIT, "field": _bname(EXAMPLE_FIELD), "amount": number(amount),
								"good": goods._name(str(good)), "count": number(amount / float(t[1])), "building": _bname(t[0])}), 1)
						return


## A house: per tier its most inhabitants and the goods they want (right click: who makes it).
func _house(box: VBoxContainer, kind: String) -> void:
	var needs := {}  # tier -> goods
	for line in _b(kind).productions:
		var levels: Array = line.levels if line.get("levels") != null else range(main.world.tier_names.size())
		for l in levels:
			if not needs.has(int(l)):
				needs[int(l)] = []
			for c in line.consumes:
				if not str(c) in needs[int(l)]:
					needs[int(l)].append(str(c))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 4)
	box.add_child(grid)
	for tier in main.world.tier_names.size():
		var name := Dialogs.label(str(main.world.tier_names[tier]), 15)
		name.autowrap_mode = TextServer.AUTOWRAP_OFF
		name.custom_minimum_size = Vector2(90, 0)
		grid.add_child(name)
		var most := Dialogs.label(Lang.t("up to {count}", {"count": int(main.world.tiers[tier][1])}), 15)
		most.autowrap_mode = TextServer.AUTOWRAP_OFF
		grid.add_child(most)
		var icons := HBoxContainer.new()
		icons.add_theme_constant_override("separation", 2)
		for r in needs.get(tier, []):
			var icon := TextureRect.new()
			icon.texture = main.ui.res_icon(r)
			icon.custom_minimum_size = Vector2(28, 28)
			icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon.tooltip_text = goods._title(r) + "\n" + Lang.t("Right click: who makes it")
			icon.gui_input.connect(func(e: InputEvent):
				if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_RIGHT:
					GoodsCard.open(main, r))
			icons.add_child(icon)
		grid.add_child(icons)
	_text(box, "Inhabitants and what they want, per tier. A house moves up once every need is met.")
