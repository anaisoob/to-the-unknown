extends RefCounted
## The build menu (horizons/gui/tabs/buildtabs.py, build_menu_per_tier.yaml): one tab per
## tier the player has reached, each a headline and rows of a label and up to four
## buildings. Icons go grey while the settlement cannot pay for the building; hovering one
## shows its costs in the top bar (construction mode). Choosing a building closes the
## menu; cancelling it (Esc, right click) opens the menu again (SettlementBuildingToolLogic).
## Before the first warehouse the menu only says how to found a settlement.

const Main := preload("res://scripts/main.gd")
const SLOT := Vector2(52, 52)   # buildtab.xml: 52 px icons, 44-46 px buttons on them
const TAB := Vector2(50, 50)

var main: Main
var root: HBoxContainer          # tab buttons | panel
var tab_column: VBoxContainer
var panel: PanelContainer
var content: VBoxContainer
var current := 0                 # BuildTab.last_active_build_tab
var tab_buttons: Array = []
var shown_key := ""              # rebuild only when the tabs change
var slots := {}                  # kind -> [button, background, affordable]
var kinds := {}                  # kind -> tab index (build_menu_per_tier: its tier)


func _init(view: Main) -> void:
	main = view
	for i in main.world.build_menu.size():
		for row in main.world.build_menu[i].rows:
			for k in row.kinds:
				kinds[k] = i


static func tex(name: String) -> Texture2D:
	var path := "res://gen/gui/%s" % name
	return load(path) if ResourceLoader.exists(path) else null


func build(column: VBoxContainer) -> void:
	root = HBoxContainer.new()
	root.size_flags_horizontal = Control.SIZE_SHRINK_END
	root.add_theme_constant_override("separation", 0)
	root.visible = false
	column.add_child(root)
	var tabs_panel := PanelContainer.new()
	tabs_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	root.add_child(tabs_panel)
	tab_column = VBoxContainer.new()
	tab_column.add_theme_constant_override("separation", 2)
	tabs_panel.add_child(tab_column)
	panel = PanelContainer.new()
	panel.custom_minimum_size = Vector2(250, 0)
	root.add_child(panel)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 4)
	panel.add_child(content)


func is_open() -> bool:
	return root.visible


## IngameGui.show_build_menu: a toggle.
func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	main.stop_building()
	main.ui.select(null)  # deselect_all
	root.visible = true
	refresh(true)


func close() -> void:
	root.visible = false


## A building the player may build now: its tab is reached and a settlement exists.
func available(kind: String) -> bool:
	return main.sim.warehouse() != null and kinds.has(kind) and int(kinds[kind]) <= main.sim.settler_level


func _tab_count() -> int:
	# create_tabs with tab_per_tier: tabs up to the player's tier
	return mini(main.sim.settler_level + 1, main.world.build_menu.size())


func refresh(force := false) -> void:
	if not root.visible:
		return
	var settled: bool = main.sim.warehouse() != null
	var key := "%s %d %d" % [settled, _tab_count(), current]
	if force or key != shown_key:
		shown_key = key
		_rebuild(settled)
	_update_affordable()


func _rebuild(settled: bool) -> void:
	for c in tab_column.get_children():
		c.queue_free()
	for c in content.get_children():
		c.queue_free()
	tab_buttons.clear()
	for k in slots:
		main.ui.buttons.erase(k)
	slots.clear()
	if not settled:  # buildtab_no_settlement.xml
		_headline("Game start")
		for text in ["You need to found a settlement before you can construct buildings!",
				"Select your ship and approach the coast via right-click.",
				"Afterwards, press the large button in the ship overview tab."]:
			var l := Label.new()
			l.text = text
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			l.custom_minimum_size = Vector2(230, 0)
			content.add_child(l)
		return
	current = mini(current, _tab_count() - 1)
	for i in _tab_count():
		var icon: String = main.world.build_menu[i].icon
		var b := TextureButton.new()
		b.texture_normal = tex("%s_%s.png" % [icon, "a" if i == current else "u"])
		b.texture_hover = tex("%s_%s.png" % [icon, "a" if i == current else "h"])
		b.custom_minimum_size = TAB
		b.ignore_texture_size = true
		b.stretch_mode = TextureButton.STRETCH_KEEP_CENTERED
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = main.world.tier_names[i]
		b.pressed.connect(_show_tab.bind(i))
		tab_column.add_child(b)
		tab_buttons.append(b)
	_headline(main.world.tier_names[current])  # tab_per_tier: the tier's name
	for row in main.world.build_menu[current].rows:
		if row.kinds.is_empty():
			continue
		var label := Label.new()
		label.text = row.label
		label.add_theme_font_size_override("font_size", 14)
		label.modulate = Color(1, 1, 1, 0.8)
		content.add_child(label)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 0)
		content.add_child(line)
		for i in row.kinds.size():
			line.add_child(_slot(row.kinds[i], int(row.ids[i])))


func _headline(text: String) -> void:
	var h := Label.new()
	h.text = text
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_theme_font_size_override("font_size", 18)
	content.add_child(h)
	var hr := TextureRect.new()
	hr.texture = tex("hr.png")
	hr.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	content.add_child(hr)


func _show_tab(i: int) -> void:
	current = i
	refresh(true)


func _slot(kind: String, id: int) -> Control:
	var box := Control.new()
	box.custom_minimum_size = SLOT
	var bg := TextureRect.new()
	bg.texture = tex("buildmenu_button_bg.png")
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bg)
	var b := TextureButton.new()
	b.toggle_mode = true
	b.focus_mode = Control.FOCUS_NONE
	b.position = Vector2(3, 3)
	b.custom_minimum_size = Vector2(46, 46)
	b.ignore_texture_size = true
	b.stretch_mode = TextureButton.STRETCH_KEEP_ASPECT_CENTERED
	b.tooltip_text = _tooltip(kind)
	b.toggled.connect(func(on): _choose(kind) if on else main.stop_building())
	b.mouse_entered.connect(func(): main.ui.set_construction(_costs(kind)))
	b.mouse_exited.connect(func():
		if main.build_type == "":
			main.ui.close_construction())
	b.set_meta("id", id)
	box.add_child(b)
	slots[kind] = [b, bg, null]
	main.ui.buttons[kind] = b
	return box


func _costs(kind: String) -> Dictionary:
	return main.world.trail_costs if kind == "trail" else main.world.buildings[kind].costs


func _tooltip(kind: String) -> String:
	var keys := {"tent": "T", "mainsquare": "M", "lumberjack": "L", "fisherman": "F", "pavilion": "C", "trail": "R"}
	var key: String = " (%s)" % keys[kind] if keys.has(kind) else ""
	if kind == "trail":
		return main.ui.tooltip("Trail" + key, main.world.trail_tooltip,
				main.ui.cost_text(main.world.trail_costs) + " per tile")
	var b: Dictionary = main.world.buildings[kind]
	return main.ui.tooltip(str(b.names[mini(main.sim.settler_level, b.names.size() - 1)]) + key,
			b.tooltip, main.ui.cost_text(b.costs))


## IngameGui._build: the menu closes, the building tool starts.
func _choose(kind: String) -> void:
	close()
	main.start_building(kind)


## Build.check_resources: coloured icon when the settlement can pay, greyscale if not.
func _update_affordable() -> void:
	for kind in slots:
		var s: Array = slots[kind]
		var ok: bool = main.sim.can_afford(_costs(kind))
		if s[2] == ok:
			continue
		s[2] = ok
		var id: int = s[0].get_meta("id")
		var b: TextureButton = s[0]
		b.texture_normal = tex(("%03d.png" if ok else "greyscale/%03d.png") % id)
		b.texture_hover = tex(("%03d_h.png" if ok else "greyscale/%03d.png") % id)
		b.texture_pressed = tex("%03d_h.png" % id)
		if b.texture_normal == null:  # no UH icon: the building's image
			var e: Array = main.world.buildings[kind].rotations["45"] if kind != "trail" else main.world.road["bd"]["45"]
			b.texture_normal = main.ui.atlas_icon(e)
			b.texture_hover = null
			b.modulate = Color.WHITE if ok else Color(0.5, 0.5, 0.5)
		(s[1] as TextureRect).texture = tex("buildmenu_button_bg.png" if ok else "buildmenu_button_bg_bw.png")
