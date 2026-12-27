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
var content: VBoxContainer       # the rows, in scroll
var scroll: ScrollContainer      # shown in the HUD's parchment panel (hud.gd); scrolls only
                                 # when a tab is taller than the window (a large interface)
var current := 0                 # BuildTab.last_active_build_tab
var tab_buttons: Array = []
var shown_key := ""              # rebuild only when the tabs change
var slots := {}                  # kind -> [button, background, affordable]
var kinds := {}                  # kind -> tab index (build_menu_per_tier: its tier)
const Settings := preload("res://scripts/settings.gd")


func _init(view: Main) -> void:
	main = view
	for i in main.world.build_menu.size():
		for row in main.world.build_menu[i].rows:
			for k in row.kinds:
				kinds[k] = i


static func tex(name: String) -> Texture2D:
	return preload("res://scripts/guitex.gd").load_gui(name)


func build() -> void:
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 2)
	content.custom_minimum_size = Vector2(211, 0)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.add_child(content)
	_thin_bar(scroll.get_v_scroll_bar())
	main.get_tree().root.size_changed.connect(fit)


func is_open() -> bool:
	return scroll.get_parent() != null


## IngameGui.show_build_menu: a toggle.
func toggle() -> void:
	if is_open():
		close()
	else:
		open()


func open() -> void:
	main.stop_building()
	main.ui.select(null)  # deselect_all
	main.ui.hud.show_panel(scroll, [], _show_tab)
	refresh(true)


func close() -> void:
	main.ui.hud.hide_panel(scroll)


## A building the player may build now: its tab is reached and a settlement exists.
func available(kind: String) -> bool:
	return main.current_settlement() != null and kinds.has(kind) and int(kinds[kind]) <= main.sim.settler_level


## Buildstyle: 0 a tab per tier, 1 a tab per class of buildings.
func per_class() -> bool:
	return int(Settings.option("Buildstyle")) == 1 and main.world.has("build_menu_classes")


func _menu() -> Array:
	return main.world.build_menu_classes if per_class() else main.world.build_menu


func _tab_count() -> int:
	if per_class():
		return main.world.build_menu_classes.size()
	# create_tabs with tab_per_tier: tabs up to the player's tier
	return mini(main.sim.settler_level + 1, main.world.build_menu.size())


func refresh(force := false) -> void:
	if not is_open():
		return
	var settled: bool = main.current_settlement() != null  # BuildTab: LastActivePlayerSettlementManager
	var key := "%s %d %d %d" % [settled, _tab_count(), current, main.sim.settler_level]
	if force or key != shown_key:
		shown_key = key
		_rebuild(settled)
	_update_affordable()
	fit()


func _rebuild(settled: bool) -> void:
	for c in content.get_children():
		content.remove_child(c)  # out of the height at once (fit)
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
			l.custom_minimum_size = Vector2(211, 0)
			content.add_child(l)
		main.ui.hud.show_panel(scroll, [], _show_tab)
		return
	current = mini(current, _tab_count() - 1)
	var tabs := []
	for i in _tab_count():  # TabWidget buttons: the tier icons, the current one active
		if per_class():
			tabs.append([_menu()[i].icon, _menu()[i].help, i == current])
		else:
			tabs.append([main.world.build_menu[i].icon, main.world.tier_names[i], i == current])
	main.ui.hud.show_panel(scroll, tabs, _show_tab)
	tab_buttons.clear()
	tab_buttons.resize(tabs.size())
	_headline(_menu()[current].headline if per_class() else main.world.tier_names[current])
	_switch_button()
	var last_label = null
	for row in _menu()[current].rows:
		# single_per_tier: only what the player's tier may build
		var shown: Array = range(row.kinds.size()).filter(func(i): return available(row.kinds[i]) or not per_class())
		if shown.is_empty():
			continue
		if row.label != last_label:  # a row that goes on the one above (four fit a row) has no label of its own
			var label := Label.new()  # label_01 ... (font default)
			label.text = row.label
			content.add_child(label)
		last_label = row.label
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 0)
		content.add_child(line)
		for i in shown:
			line.add_child(_slot(row.kinds[i], int(row.ids[i])))


## switch_build_menu_config_button: the other order of the menu.
func _switch_button() -> void:
	var b := TextureButton.new()
	b.texture_normal = tex("icons/tabwidget/buildmenu/%s.png" % ("tier" if per_class() else "class"))
	b.tooltip_text = "Switch the order of the build menu"
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_horizontal = Control.SIZE_SHRINK_END
	b.pressed.connect(func():
		Settings.set_option("Buildstyle", 0 if per_class() else 1)
		current = 0
		refresh(true))
	content.add_child(b)


func _headline(text: String) -> void:
	var h: Label = main.ui.hud.label(text, "LinLibertineC", 18)  # font headline
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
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
	b.position = Vector2(2, 2)  # in the middle of the 50 px frame (buildmenu_button_bg)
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
	if kind != "trail":  # right click: the building's card (what it makes, takes and supplies)
		b.gui_input.connect(func(ev: InputEvent):
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_RIGHT:
				preload("res://scripts/buildingcard.gd").open(main, kind))
	box.add_child(b)
	slots[kind] = [b, bg, null]
	main.ui.buttons[kind] = b
	return box


func _costs(kind: String) -> Dictionary:
	return main.world.trail_costs if kind == "trail" else main.world.buildings[kind].costs


func _tooltip(kind: String) -> String:
	var keys := {"fisherman": "F", "trail": "R"}
	var key: String = " (%s)" % keys[kind] if keys.has(kind) else ""
	if kind == "trail":
		var names: Array = main.world.trail_names
		return main.ui.tooltip(str(names[mini(main.sim.settler_level, names.size() - 1)]) + key, main.world.trail_tooltip,
				main.ui.cost_text(main.world.trail_costs) + " " + Lang.t("per tile"))
	var b: Dictionary = main.world.buildings[kind]
	var tip: String = b.tooltip
	if kind == "woodentower":
		tip += "\n" + Lang.t("At least {n} tiles from your other towers.", {"n": int(main.sim.TOWER_SPACING)})
	return main.ui.tooltip(str(b.names[mini(main.sim.settler_level, b.names.size() - 1)]) + key,
			tip, main.ui.cost_text(b.costs)) + "\n" + Lang.t("Right click: what it makes and needs")


## IngameGui._build: the menu closes, the building tool starts.
func _choose(kind: String) -> void:
	close()
	main.start_building(kind)


## Build.check_resources: coloured icon when the settlement can pay, greyscale if not.
func _update_affordable() -> void:
	for kind in slots:
		var s: Array = slots[kind]
		var st = main.current_settlement()
		var ok: bool = st != null and main.sim.can_afford(_costs(kind), 1, st)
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


## As tall as the rows, but no taller than the window has room for below the panel's top:
## then the rows scroll (the mouse wheel over them).
func fit() -> void:
	if scroll == null or not is_open():
		return
	var panel: Control = main.ui.hud.panel
	var room: float = main.get_viewport().get_visible_rect().size.y - panel.get_global_rect().position.y \
			- panel.get_theme_stylebox("panel").get_minimum_size().y - 8
	var need: float = content.get_combined_minimum_size().y
	scroll.custom_minimum_size = Vector2(0, minf(need, maxf(room, 150.0)))
	# the scroll bar's width to the left, so the panel keeps its right edge on the screen
	panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN if need > room else Control.GROW_DIRECTION_END


## A thin brown bar on the parchment, in place of the engine's grey one.
static func _thin_bar(bar: VScrollBar) -> void:
	var track := StyleBoxFlat.new()
	track.bg_color = Color(0.45, 0.33, 0.2, 0.25)
	track.content_margin_left = 3
	track.content_margin_right = 3
	track.set_corner_radius_all(3)
	var grab := track.duplicate()
	grab.bg_color = Color(0.45, 0.33, 0.2, 0.8)
	var hot := track.duplicate()
	hot.bg_color = Color(0.36, 0.25, 0.14, 0.95)
	bar.add_theme_stylebox_override("scroll", track)
	bar.add_theme_stylebox_override("grabber", grab)
	bar.add_theme_stylebox_override("grabber_highlight", hot)
	bar.add_theme_stylebox_override("grabber_pressed", hot)
