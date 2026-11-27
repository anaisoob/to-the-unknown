extends RefCounted
## The diplomacy menu (horizons/gui/tabs/diplomacytab.py, diplomacy.xml): a tab per other
## player (not the pirate: always at war, he does not deal) with the emblem of its colour;
## the tab shows the player's name and ally / neutral / enemy check boxes for the state
## between the local player and that player. A box sets the state (AddAllyPair, ...).

const Main := preload("res://scripts/main.gd")
const Dialogs := preload("res://scripts/dialogs.gd")
const STATES := ["ally", "neutral", "enemy"]

var main: Main
var content: VBoxContainer       # shown in the HUD's parchment panel
var current := 0
var boxes := {}                  # state -> CheckBox of the shown tab


func _init(view: Main) -> void:
	main = view
	content = VBoxContainer.new()
	content.custom_minimum_size = Vector2(211, 0)
	content.add_theme_constant_override("separation", 4)


func is_open() -> bool:
	return content.get_parent() != null


func others() -> Array:
	return main.sim.players.filter(func(p): return p.id != main.sim.LOCAL)


## IngameGui.show_diplomacy_menu: a toggle; without other players a popup says so.
func toggle() -> void:
	if is_open():
		close()
		return
	if others().is_empty():
		Dialogs.popup(main, "No diplomacy possible", "Cannot do diplomacy as there are no other players.")
		return
	main.stop_building()
	main.ui.select(null)
	main.ui.buildmenu.close()
	_show_tab(mini(current, others().size() - 1))


func close() -> void:
	main.ui.hud.hide_panel(content)


func _emblem(p: Dictionary) -> String:
	var colors: Array = main.world.player_colors
	var name := "no_player"
	for c in colors:
		if int(c.id) == int(p.color):
			name = str(c.name)
	return "images/tabwidget/emblems/emblem_%s.png" % name


func _show_tab(i: int) -> void:
	current = i
	var players := others()
	var p: Dictionary = players[i]
	for c in content.get_children():
		content.remove_child(c)
		c.queue_free()
	boxes.clear()
	var head: Label = main.ui.hud.label(str(p.name), "LinLibertineC", 18)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	content.add_child(head)
	var hr := TextureRect.new()
	hr.texture = main.ui.hud.tex("hr.png")
	hr.stretch_mode = TextureRect.STRETCH_KEEP
	content.add_child(hr)
	var list := VBoxContainer.new()
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_child(list)
	content.add_child(margin)
	for state in STATES:
		var c := CheckBox.new()
		c.text = state  # "Diplomacy state of player"
		c.focus_mode = Control.FOCUS_NONE
		c.add_theme_color_override("font_color", main.ui.hud.BROWN)
		c.pressed.connect(func():
			main.sim.set_diplomacy(str(p.id), main.sim.LOCAL, state)
			refresh())
		list.add_child(c)
		boxes[state] = c
	var buttons := []
	for k in players.size():
		buttons.append([_emblem(players[k]), str(players[k].name), k == i])
	main.ui.hud.show_panel(content, buttons, _show_tab)
	refresh()


## check_diplomacy_state: the box of the current state is checked.
func refresh() -> void:
	if not is_open() or boxes.is_empty():
		return
	var players := others()
	if current >= players.size():
		return
	var other := str(players[current].id)
	var me: String = main.sim.LOCAL
	var state := "enemy"
	if main.sim.are_allies(me, other):
		state = "ally"
	elif main.sim.are_neutral(me, other):
		state = "neutral"
	for s in boxes:
		boxes[s].set_pressed_no_signal(s == state)
