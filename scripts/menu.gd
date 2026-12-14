extends Control
## The main menu (horizons/gui/gui.py MainMenu, mainmenu.xml): a background picture covering
## the window, a dark panel at the left edge with the logo and a column of entries,
## "Change Background" and the name at the bottom.

const Dialogs := preload("res://scripts/dialogs.gd")
const SaveGame := preload("res://scripts/savegame.gd")
const Main := preload("res://scripts/main.gd")
const NewGame := preload("res://scripts/newgame.gd")
const Maps := preload("res://scripts/maps.gd")
const WhatsNew := preload("res://scripts/whatsnew.gd")
## Options that open a window over the main menu (else any option after -- starts a game).
const MENU_PREVIEWS := ["--newgame", "--savednotice", "--loaddialog", "--editordialog", "--settingsdialog",
	"--helpdialog", "--creditsdialog", "--quitdialog", "--whatsnewdialog", "--updatedialog", "--tooltipcycle"]
const GAME_SCENE := "res://scenes/main.tscn"
const SETTINGS := "user://settings.cfg"

const PANEL_WIDTH := 620
const LEFT := 48             # left edge of the entries' text
const ENTRY_SIZE := Vector2(320, 48)
const ENTRY_SPACING := 4
const ENTRY_MARGIN := 20
const LOGO_MAX_HEIGHT := 230
const SMALL_COLOR := Color8(190, 180, 160)          # mainmenu_small
const CHANGE_HOVER := Color8(255, 255, 255, 40)

var backgrounds: Array = []  # the bg_*.png pictures, the shown one first
var picture: TextureRect
var panel: TextureRect
var logo: TextureRect
var entries: Array = []      # [Button, visible]
var version: Label
var change: Button
var news: Button            # "What's new"


static var previews_done := false  # the preview options' windows only when the menu first comes up
static var notice := ""  # shown once when the menu comes up (a game was saved on leaving it)


func _ready() -> void:
	get_tree().set_auto_accept_quit(true)  # the game asks before the window closes, not the menu
	preload("res://scripts/cursors.gd").install()
	preload("res://scripts/settings.gd").apply_display()
	Audio.start_menu_music()
	# the headless tests and previews go straight into the game with their options
	var args := Array(OS.get_cmdline_user_args())
	if not args.is_empty() and not args.any(func(a): return a.begins_with("--menushot") or a.get_slice("=", 0) in MENU_PREVIEWS) \
			and not Net.waiting():
		get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
		return
	set_anchors_preset(Control.PRESET_FULL_RECT)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(black)
	picture = TextureRect.new()
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED  # Background._cover_window
	picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(picture)
	panel = TextureRect.new()
	panel.texture = load("res://gen/menu/menu_panel.png")
	panel.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	panel.stretch_mode = TextureRect.STRETCH_SCALE
	add_child(panel)
	logo = TextureRect.new()
	logo.texture = load("res://gen/menu/ttu.png")
	logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	add_child(logo)
	for e in [["Continue", _continue], ["Singleplayer", _new_game], ["Load game", _load], ["Multiplayer", _multiplayer],
			["Editor", _editor], ["Settings", _settings], ["Help", _help], ["Credits", _credits], ["Quit", _quit]]:
		var b := Dialogs.entry(e[0], 28)
		b.custom_minimum_size = ENTRY_SIZE
		b.size = ENTRY_SIZE
		b.pressed.connect(e[1])
		add_child(b)
		entries.append(b)
	version = Label.new()
	version.text = "To The Unknown %s" % ProjectSettings.get_setting("application/config/version", "")
	version.add_theme_font_override("font", load("res://gen/menu/LinLibertineI.ttf"))
	version.add_theme_font_size_override("font_size", 15)
	version.add_theme_color_override("font_color", SMALL_COLOR)
	add_child(version)
	change = Button.new()
	change.text = "Change Background"
	change.focus_mode = Control.FOCUS_NONE
	change.add_theme_font_override("font", load("res://gen/menu/LinLibertineI.ttf"))
	change.add_theme_font_size_override("font_size", 15)
	for state in ["font_color", "font_hover_color", "font_pressed_color"]:
		change.add_theme_color_override(state, SMALL_COLOR)
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0, 0, 0, 0)
	normal.content_margin_left = 6
	normal.content_margin_right = 6
	normal.content_margin_top = 2
	normal.content_margin_bottom = 2
	var hover := normal.duplicate()
	hover.bg_color = CHANGE_HOVER
	change.add_theme_stylebox_override("normal", normal)
	change.add_theme_stylebox_override("hover", hover)
	change.add_theme_stylebox_override("pressed", hover)
	change.pressed.connect(rotate_background)
	add_child(change)
	news = change.duplicate(Node.DUPLICATE_SCRIPTS)  # the same small link (not its signal): the notes of the newest release
	news.text = "What's new"
	news.pressed.connect(func(): WhatsNew.open(self))
	add_child(news)
	_load_backgrounds()
	get_viewport().size_changed.connect(_layout)
	_layout()
	if notice != "":
		_show_notice(notice)
		notice = ""
	for a in ([] if previews_done else args):
		if a.begins_with("--theme="):  # previews: the menu theme for this run
			preload("res://scripts/menutheme.gd").preview(a.trim_prefix("--theme="))
		if a == "--newgame":  # previews: the new game window open
			_new_game()
		if a == "--savednotice":  # previews: the note after "save and quit"
			_show_notice("Your game has been saved.")
		if a == "--loaddialog":
			_load()
		if a == "--editordialog":
			_editor()
		if a.begins_with("--settingsdialog"):  # =N: that page (0 Graphics ... 3 Music)
			preload("res://scripts/settings.gd").open(self, int(a.get_slice("=", 1)) if "=" in a else 0)
		if a == "--helpdialog":
			_help()
		if a == "--creditsdialog":
			_credits()
		if a == "--quitdialog":
			_quit()
		if a == "--whatsnewdialog":
			WhatsNew.open(self)
		if a == "--updatedialog":  # the hint of a newer release (as if 9.9.9 were out)
			preload("res://scripts/updatecheck.gd")._hint(self, ProjectSettings.get_setting("application/config/version"), "9.9.9", "")
		if a.begins_with("--menushot="):
			_shot(a.trim_prefix("--menushot="))
		if a == "--tooltipcycle":  # (with a window open, e.g. --newgame) the mouse rests on each control with a tooltip, then quits
			Tooltips.cycle.call_deferred()
	previews_done = true
	if args.is_empty():  # once after an update (not in previews)
		WhatsNew.check(self)
	preload("res://scripts/updatecheck.gd").start(self)  # after the previews' dialogs
	preload("res://scripts/desktopicon.gd").fix()  # Linux: the game's icon in its .desktop file


## Background: the pictures in order, the last session's first (LatestBackground).
func _load_backgrounds() -> void:
	var dir := "res://gen/menu"
	for f in ResourceLoader.list_directory(dir):  # works in an exported game too
		if f.begins_with("bg_") and f.ends_with(".png"):
			backgrounds.append(dir.path_join(f))
	backgrounds.sort()
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	var latest: String = cfg.get_value("menu", "background", "res://gen/menu/bg_2.png")  # DEFAULT_IMAGE
	while backgrounds.has(latest) and backgrounds[0] != latest:
		backgrounds.push_back(backgrounds.pop_front())
	picture.texture = load(backgrounds[0])


## "Change Background": the next picture, remembered for the next start.
func rotate_background() -> void:
	backgrounds.push_back(backgrounds.pop_front())
	picture.texture = load(backgrounds[0])
	var cfg := ConfigFile.new()
	cfg.load(SETTINGS)
	cfg.set_value("menu", "background", backgrounds[0])
	cfg.save(SETTINGS)


## MainMenu._layout for the current window size.
func _layout() -> void:
	var size := get_viewport_rect().size
	panel.position = Vector2.ZERO
	panel.size = Vector2(minf(PANEL_WIDTH, size.x), size.y)
	entries[0].visible = SaveGame.newest_save() != ""  # "Continue" only with a save
	var shown: Array = entries.filter(func(b): return b.visible)
	var entries_height := shown.size() * (ENTRY_SIZE.y + ENTRY_SPACING)
	var top := maxf(16, size.y / 16)
	var tex_size: Vector2 = logo.texture.get_size()
	var logo_height := maxf(0, minf(minf(LOGO_MAX_HEIGHT, tex_size.y), size.y - entries_height - 140 - top))
	logo.size = Vector2(tex_size.x * logo_height / tex_size.y, logo_height)
	logo.position = Vector2(LEFT - ENTRY_MARGIN + (ENTRY_SIZE.x - logo.size.x) / 2, top)
	logo.visible = logo_height >= 60
	var y := top + logo_height + 32
	for b in shown:
		b.position = Vector2(LEFT - ENTRY_MARGIN, y)
		y += ENTRY_SIZE.y + ENTRY_SPACING
	version.position = Vector2(LEFT, size.y - version.get_combined_minimum_size().y - 18)
	change.position = Vector2(LEFT - 6, version.position.y - change.get_combined_minimum_size().y - 4)
	news.position = Vector2(LEFT - 6, change.position.y - news.get_combined_minimum_size().y - 2)


func _continue() -> void:
	var path := SaveGame.newest_save()
	if path != "":
		_start(path)


## "Singleplayer": the new game window; OK starts the chosen map with its settings.
func _new_game() -> void:
	preload("res://scripts/newgame.gd").open(self, func(choice: Dictionary):
		Main.next_game = choice
		_start(""))


func _load() -> void:
	Dialogs.load_game(self, _start)


## "Editor": the editor's start menu, then the map in the editor (main.gd, editor.gd).
func _editor() -> void:
	preload("res://scripts/editorstart.gd").open(self, func(id: String):
		Main.next_game = {"editor": id}
		_start(""))


## "Multiplayer": the player's name and colour, then host a new or a saved game, or join one
## by the host's address. Both wait in the lobby (MultiplayerMenu's game lobby) until the
## host starts; the joining players' game starts when the host's game arrives (Net).
func _multiplayer() -> void:
	var m := Dialogs.modal(self, "Multiplayer", 620, "book")
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gen/world.json"))
	# MultiplayerConnect's notice
	var notice := Dialogs.label("Multiplayer works within your own network: one player hosts the game on their computer, the others join with its address.", 16)
	notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(notice)
	var player: Dictionary = NewGame._player_data(box, world.get("player_colors", []))
	Dialogs.hr(box)
	box.add_child(Dialogs.label("Address of the host (to join a game):", 18))
	var address := LineEdit.new()
	address.text = str(NewGame.setting("MPAddress", ""))
	address.placeholder_text = "192.168.1.20"
	address.custom_minimum_size = Vector2(300, 0)
	box.add_child(address)
	var name_of := func() -> String:
		var typed: String = player.name_field.text.strip_edges()
		if typed == "":
			Dialogs.popup(self, "Invalid player name", "You entered an invalid playername.")
		else:
			NewGame.save_setting("Nickname", typed)
			NewGame.save_setting("ColorID", int(player.color[0]))
		return typed
	var offer := func(name: String, start: Callable, map: String) -> void:
		Net.leave()
		if Net.host(Net.PORT, name, int(player.color[0]), map):
			_lobby(start)
		else:
			Dialogs.popup(self, "Network error", Lang.t("The game cannot be offered on this computer (port {port} is in use).", {"port": Net.PORT}))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	box.add_child(row)
	for e in [["Host a new game", func():
				var name: String = name_of.call()
				if name == "":
					return
				layer.queue_free()
				NewGame.open(self, func(choice: Dictionary):
					offer.call(name, func():
						Main.next_game = choice
						_start(""), _map_title(str(choice.get("map", "")))),
					"New game - Multiplayer")],
			["Host a saved game", func():
				var name: String = name_of.call()
				if name == "":
					return
				layer.queue_free()
				Dialogs.load_game(self, func(path):
					offer.call(name, func(): _start(path), Lang.t("Saved game:") + " " + str(path).get_file().get_basename()))],
			["Join", func():
				var name: String = name_of.call()
				if name == "":
					return
				var at := address.text.strip_edges()
				var parts := at.split(":")  # parse_server_address
				var port := Net.PORT
				if parts.size() == 2 and parts[1].strip_edges() != "":
					port = int(parts[1]) if parts[1].strip_edges().is_valid_int() else 0
				if parts[0].strip_edges() == "" or parts.size() > 2 or port < 1 or port > 65535:
					Dialogs.popup(self, "Multiplayer", "Enter the address of the computer that hosts the game, for example 192.168.1.20.")
					return
				NewGame.save_setting("MPAddress", at)
				Net.leave()
				if not Net.join(parts[0].strip_edges(), port, name, int(player.color[0])):
					Dialogs.popup(self, "Network error", "The address cannot be used.")
					return
				layer.queue_free()
				_lobby(Callable())]]:
		var b := Button.new()
		b.text = e[0]
		b.pressed.connect(e[1])
		row.add_child(b)
	var buttons := Dialogs._buttons(box)
	Dialogs.cancel_button(buttons, "Exit to main menu", func(): layer.queue_free())


## The lobby: who is in, a chat; the host starts the game (start), the others wait for it.
func _lobby(start: Callable) -> void:
	var host := start.is_valid()
	var m := Dialogs.modal(self, "Multiplayer game", 620, "book")
	var layer: CanvasLayer = m[0]
	var box: VBoxContainer = m[1]
	var state := Dialogs.label("", 16)
	state.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(state)
	var details := Dialogs.label("", 16)  # GameLobby._update_game_details
	box.add_child(details)
	box.add_child(Dialogs.label("Players:", 18))
	var players := VBoxContainer.new()
	box.add_child(players)
	Dialogs.hr(box)
	var chat := Label.new()
	chat.custom_minimum_size = Vector2(0, 160)
	chat.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	chat.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	box.add_child(chat)
	var say := LineEdit.new()
	say.placeholder_text = "Chat"
	say.max_length = 200
	say.text_submitted.connect(func(t: String):
		if t.strip_edges() != "":
			Net.lobby_say(t.strip_edges())
		say.text = "")
	box.add_child(say)
	var world: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://gen/world.json"))
	var refresh := func() -> void:
		if not is_instance_valid(players):
			return
		for c in players.get_children():
			c.queue_free()
		for p in Net.lobby:  # _update_players_box
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			var colour := ColorRect.new()
			colour.custom_minimum_size = Vector2(18, 18)
			colour.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			for c in world.get("player_colors", []):
				if int(c.id) == int(p[1]):
					colour.color = Color(c.rgb[0], c.rgb[1], c.rgb[2])
			line.add_child(colour)
			if str(p[0]) == Net.my_name:  # one's own line: name and colour can be changed
				var own := Button.new()
				own.flat = true
				own.text = str(p[0])
				own.tooltip_text = "Click here to change your name and/or color"
				own.focus_mode = Control.FOCUS_NONE
				own.pressed.connect(func(): _change_player_details(world))
				line.add_child(own)
			else:
				line.add_child(Dialogs.label(str(p[0]), 16))
			if host and str(p[0]) != Net.my_name:
				var kick := Button.new()
				kick.text = "Kick"
				kick.tooltip_text = Lang.t("Kick {player}", {"player": p[0]})
				kick.focus_mode = Control.FOCUS_NONE
				var who := str(p[0])
				kick.pressed.connect(func(): Net.kick(who))
				line.add_child(kick)
			players.add_child(line)
		details.visible = not Net.lobby.is_empty()
		if details.visible:
			details.text = "\n".join([Lang.t("Map: {map_name}", {"map_name": Net.lobby_map}),
					Lang.t("Creator: {game_creator}", {"game_creator": Net.lobby[0][0]}),
					Lang.t("Players:") + " %d" % Net.lobby.size()])
		var lines: Array = Net.lobby_chat.slice(-8).map(func(l): return Lang.t(str(l[0]), l[1]))
		chat.text = "\n".join(lines)
		if host:
			var at := Net.addresses()
			state.text = Lang.t("Other players can join this game at {address}.", {"address":
				(" " + Lang.t("or") + " ").join(at) if not at.is_empty() else Lang.t("this computer's address")}) \
				+ " " + Lang.t("Start the game when everybody is here.")
		elif Net.status == "unreachable":
			state.text = Lang.t("Could not connect to the host at {address}. Check the address, and that the hosting player has chosen to host a game. A firewall on that computer must let UDP port {port} through.",
				{"address": Net.address, "port": Net.PORT})
		elif Net.status.begins_with("refused"):
			state.text = Lang.t("The host refused:") + " " + Lang.t(Net.status.trim_prefix("refused: "))
		elif Net.status == "host gone":
			state.text = "The host has left."
		elif Net.status == "lobby":
			state.text = "Waiting for the host to start the game ..."
		elif Net.status == "connected":
			state.text = "Connected."
		else:
			state.text = "Connecting ..."
	var kicked := func() -> void:
		if Net.status == "kicked" and is_instance_valid(layer):
			layer.queue_free()
			Dialogs.popup(self, "Kicked", "You have been kicked from the game by the creator.")
	var refused := func(text: String) -> void:
		Dialogs.popup(self, "Error", text)
	Net.lobby_changed.connect(refresh)
	Net.lobby_changed.connect(kicked)
	Net.lobby_error.connect(refused)
	layer.tree_exiting.connect(func():
		Net.lobby_changed.disconnect(refresh)
		Net.lobby_changed.disconnect(kicked)
		Net.lobby_error.disconnect(refused))
	refresh.call()
	var buttons := Dialogs._buttons(box)
	Dialogs.cancel_button(buttons, "Leave", func():
		Net.leave()
		layer.queue_free())
	if host:
		Dialogs.ok_button(buttons, "Start game", func():
			Net.start_game()
			start.call())

## GameLobby._show_change_player_details_popup: one's name and a colour nobody else has.
func _change_player_details(world: Dictionary) -> void:
	var m := Dialogs.modal(self, "Change name and color", 560, "book")
	var used := Net.lobby.filter(func(p): return str(p[0]) != Net.my_name).map(func(p): return int(p[1]))
	var free: Array = world.get("player_colors", []).filter(func(c): return not int(c.id) in used)
	var player: Dictionary = NewGame._player_data(m[1], free, Net.my_name, Net.my_color)
	var buttons := Dialogs._buttons(m[1])
	Dialogs.cancel_button(buttons, "Cancel", func(): m[0].queue_free())
	Dialogs.ok_button(buttons, "OK", func():
		var name: String = player.name_field.text.strip_edges()
		if name == "":
			Dialogs.popup(self, "Invalid player name", "You entered an invalid playername.")
			return
		NewGame.save_setting("Nickname", name)
		NewGame.save_setting("ColorID", int(player.color[0]))
		Net.lobby_change(name, int(player.color[0]))
		m[0].queue_free())


## The name of the map a game of several players is played on (CreateGame's map list).
static func _map_title(id: String) -> String:
	if id.begins_with("random:"):
		return "Random map"
	return Maps.title(id)


## The game scene; with a path, it loads that game (main.gd pending_load).
func _start(path: String) -> void:
	if path != "" and not SaveGame.can_load(self, path):
		return
	Main.pending_load = path
	get_tree().change_scene_to_file(GAME_SCENE)


func _quit() -> void:
	Dialogs.confirm(self, "Quit Game", "Are you sure you want to quit To The Unknown?",
			func(): Shutdown.quit(get_tree()))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_quit()  # MainMenu.on_escape
			return
		match preload("res://scripts/hotkeys.gd").action_of(event.keycode):
			"NEXT_TRACK":  # in the menu too
				Audio.next_track()
			"MUTE_TRACK":
				Audio.disable_current_track()


func _settings() -> void:
	preload("res://scripts/settings.gd").open(self)


func _help() -> void:
	preload("res://scripts/helpcredits.gd").open_help(self)


func _credits() -> void:
	preload("res://scripts/helpcredits.gd").open_credits(self)


func _shot(path: String) -> void:
	for i in 5:
		await get_tree().process_frame
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--menuwait="):  # seconds before the shot (the update check's answer)
			await get_tree().create_timer(float(a.trim_prefix("--menuwait="))).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	Shutdown.quit(get_tree())


## A short note at the bottom of the menu ("Your game has been saved."), fading out.
func _show_notice(text: String) -> void:
	var holder := CenterContainer.new()
	holder.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	holder.offset_top = -100
	holder.offset_bottom = -40
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(holder)
	var panel := PanelContainer.new()
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0, 0, 0, 0.6)
	st.set_corner_radius_all(4)
	st.content_margin_left = 22
	st.content_margin_right = 22
	st.content_margin_top = 6
	st.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", st)
	holder.add_child(panel)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", load("res://gen/menu/LinLibertineI.ttf"))
	l.add_theme_font_size_override("font_size", 22)
	l.add_theme_color_override("font_color", Color8(238, 229, 208))
	panel.add_child(l)
	var t := create_tween()
	t.tween_interval(4.0)
	t.tween_property(holder, "modulate:a", 0.0, 1.0)
	t.tween_callback(holder.queue_free)
