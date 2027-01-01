extends Node
## Games of several players (autoload Net). Lockstep, as in the fork (horizons/network), written
## anew: every computer runs the whole simulation, only the players' orders travel.
##   - The host is the server (ENet). Every order goes to the host, which gives it the tick it is
##     carried out at (its own tick + DELAY) and sends it to everybody, itself included.
##   - The host also says up to which tick the others may run ("go"): a computer never runs a
##     tick before it knows every order of that tick. A slow computer falls behind and catches up;
##     the host does not wait for it.
##   - Speed, pause and chat are carried out at once on every computer (no tick of their own).
##   - Every CHECK_EVERY ticks each computer hashes its game; the others send theirs to the host.
##     Hashes that differ (a desync), a player who joins or comes back: the host saves the game
##     and EVERY computer, the host too, loads that save (a loaded game is not exactly the
##     unbroken one, see replay.gd), the orders still waiting included.
## The interface does not know about the network: it gives its orders to main.commands.give.

const Main := preload("res://scripts/main.gd")
const GAME_SCENE := "res://scenes/main.tscn"
const PORT := 23455
const DELAY := 8           # ticks an order waits (half a second at normal speed)
const CHECK_EVERY := 160   # ticks between two checkups (10 s at normal speed)
const VERSION := 5         # computers of one game must have the same version (3: the merchants tier, 4: meat and bread, 0.3, 5: the unexplored map)
const HOST_SAVE := "user://net/host.json"
const CLIENT_SAVE := "user://net/game.json"

signal lobby_changed      # the players before the start, the lobby's chat, the connection
signal lobby_error(text: String)  # a change of name or colour the host refused

## What each side may be sent (packets.client / packets.server): anything else is dropped.
const TO_HOST := ["hello", "loaded", "order", "check", "lobbysay", "lobbyme"]
const TO_CLIENT := ["game", "cmd", "now", "go", "lobby", "lobbychat", "refused", "you", "kicked", "lobbyerror"]
const MAX_NAME := 40
const MAX_SAVE := 128 * 1024 * 1024  # client: the largest game the host may send (unpacked)
const MAX_CHAT_LINES := 100          # the lobby's chat kept
const RESYNC_GAP := 30000            # host: ms between two reloads a desync may cause

var role := ""             # "", "host" or "client"
var lobby: Array = []      # before the start: [[name, color], ...], the host first
var lobby_chat: Array = [] # before the start: [msgid, values] lines, each shown in its reader's language
var lobby_map := ""        # before the start: the map (or saved game) the host chose
var address := ""          # client: the host's address, as typed
var delay := DELAY         # ticks an order waits: follows the slowest connection (host)
var peer: ENetMultiplayerPeer = null
var main: Main = null      # the game while one runs
var me := ""               # client: the player id the host gave us
var my_name := ""          # client: what we told the host
var _my_view := {}         # client: its own view (camera, groups, selection) kept over a reload
var my_color := 0
var upto := 0              # client: the ticks below this may run
var clients := {}          # host: peer id -> {"id", "name", "color", "loaded"}
var status := ""           # the last thing that happened (tests, the interface)
var agreed := 0            # host: checkups that agreed
var desyncs := 0           # host: checkups that differed

var _sent_upto := -1       # host: the last "go"
var _held := false         # host: everybody loads the game; nobody runs
var _inbox := []           # client: what came before the game was ready
var _carry := {}           # the orders still waiting, over a reload
var _hashes := {}          # host: tick -> its own hash; client: nothing
var _theirs := {}          # host: tick -> [[peer, hash], ...] that came before its own
var _hasher = null         # replay.gd of the game: the hash is its fingerprint
var _end_tick := -1        # tests: --netsecs
var _end_set := false
var _break_at := -1
var _start_pending := false  # host: the lobby's game is being made
var _ping_at := 0
var _lobby_wait := 0
var _told_address := false
var _resync_at := -RESYNC_GAP
var _resync_queued := false
var _in_game := false      # host: a game runs (also while it reloads); before: the lobby
var _reloading := false    # host: from a resync until the reloaded game attaches
var _held_back := []       # host: [peer, message] that came while it reloaded, handled after
var _epoch := 0            # the count of games sent (host) or loaded (client): older checkups and
                           # "loaded" messages belong to a game that is gone


## This computer's addresses in the local network (IPv4, not the loopback).
static func addresses() -> Array:
	return Array(IP.get_local_addresses()).filter(func(a): return a.count(".") == 3 and not a.begins_with("127.") \
		and not a.begins_with("169.254."))
var _scripted = null       # tests: --netplay, a scripted player


func _ready() -> void:
	process_priority = -10  # before the game's frame
	var args := {}
	for a in OS.get_cmdline_user_args():
		var kv: PackedStringArray = a.trim_prefix("--").split("=", true, 1)
		args[kv[0]] = kv[1] if kv.size() > 1 else ""
	if args.has("host"):  # --host[=PORT] [--lobbywait=N: tests, the game starts when N players joined]
		host(int(args.host) if str(args.host) != "" else PORT, str(args.get("name", "Unnamed Traveler")))
		_lobby_wait = int(args.get("lobbywait", "0"))
	elif args.has("join"):  # --join=ADDRESS[:PORT] --name= --color=
		var a: PackedStringArray = str(args.join).split(":")
		join(a[0], int(a[1]) if a.size() > 1 else PORT, str(args.get("name", "Unnamed Traveler")), int(args.get("color", 2)))


func active() -> bool:
	return role != ""


## A client waits for the host's game (the menu must not start one of its own).
func waiting() -> bool:
	return (role == "client" or _lobby_wait > 0) and main == null


func host(port := PORT, name := "Unnamed Traveler", color := 1, map := "") -> bool:
	lobby_map = map
	my_name = name
	my_color = color
	lobby = [[name, color]]
	lobby_chat = []
	peer = ENetMultiplayerPeer.new()
	if peer.create_server(port, 7) != OK:
		status = "cannot listen on port %d" % port
		print("net: ", status)
		peer = null
		return false
	peer.peer_connected.connect(func(_id): pass)  # it says hello first
	peer.peer_disconnected.connect(_on_left)
	role = "host"
	status = "listening on port %d" % port
	print("net: ", status)
	return true


func join(address: String, port: int, name: String, color: int) -> bool:
	peer = ENetMultiplayerPeer.new()
	if peer.create_client(address, port) != OK:
		status = "cannot reach %s:%d" % [address, port]
		print("net: ", status)
		peer = null
		return false
	my_name = name
	my_color = color
	self.address = "%s:%d" % [address, port] if port != PORT else address
	peer.peer_connected.connect(func(id):
		if id == 1:
			status = "connected"
			lobby_changed.emit()
			_send(1, {"t": "hello", "name": my_name, "color": my_color, "version": VERSION}))
	peer.peer_disconnected.connect(func(id):
		if id == 1:
			status = "host gone"
			lobby_changed.emit()
			_close.call_deferred()
			_host_gone())
	role = "client"
	status = "joining %s:%d" % [address, port]
	print("net: ", status)
	return true


## MPSession._on_error (fatal): without the host the game cannot go on; back to the menu.
func _host_gone() -> void:
	print("net: the host has left the game")
	if not is_instance_valid(main):
		return  # the lobby tells it
	var game := main
	game.set_speed(0)
	preload("res://scripts/dialogs.gd").confirm(game, "Fatal Network Error",
		"The host has left the game. The game cannot go on without the host.", func():
			leave()
			game.get_tree().change_scene_to_file("res://scenes/menu.tscn"), false)


func _close() -> void:
	if peer != null:
		peer.close()
	peer = null


func leave() -> void:
	if peer != null:
		peer.close()
	peer = null
	role = ""
	status = ""
	me = ""
	_my_view = {}
	lobby = []
	lobby_chat = []
	lobby_map = ""
	_start_pending = false
	delay = DELAY
	_told_address = false
	clients.clear()
	_in_game = false
	_reloading = false
	_held_back.clear()
	main = null


# --- the game's hooks (main.gd, commands.gd) -------------------------------------------------------

## Before a save is loaded: the player this computer plays (its messages, its land).
func before_load(game: Main) -> void:
	if role == "client" and me != "":
		game.sim.me = me


## The game is loaded (or a new one made) and runs from now on.
func attach(game: Main) -> void:
	main = game
	if role == "":
		return
	if role == "host":
		_in_game = true
		_reloading = false
	if role == "host" and _start_pending:  # the lobby's players get their ships; everybody loads this game
		_start_pending = false
		for id in clients:
			clients[id].id = _player_for(str(clients[id].name), int(clients[id].color))
		resync()
		return
	if role == "host" and not _told_address:
		_told_address = true
		var at := addresses()
		_tell(Lang.t("Other players can join this game at {address}.", {"address": (" " + Lang.t("or") + " ").join(at) if not at.is_empty() else Lang.t("this computer's address")}))
	main.mp_game = true
	_hasher = preload("res://scripts/replay.gd").new(main)
	_hashes.clear()
	_theirs.clear()
	for due in _carry:
		for e in (_carry[due] if _carry[due] is Array else []):
			if e is Array and e.size() == 3 and e[2] is Array:
				main.commands.enqueue(int(due), str(e[0]), str(e[1]), e[2])
	_carry = {}
	if role == "client":
		main.sim.set_me(me)
		main.player_name = str(main.sim.player.name)
		main.player_color_id = int(main.sim.player.color)
		main.world.player_color = main.player_color().rgb
		_own_view()
		upto = main.sim.tick
		_send(1, {"t": "loaded", "tick": main.sim.tick, "epoch": _epoch})
		for m in _inbox:
			_handle(1, m)
		_inbox.clear()
	else:
		_held = clients.values().any(func(c): return not c.loaded)
		_sent_upto = -1
		var later := _held_back  # joins and orders that came while the game reloaded
		_held_back = []
		for e in later:
			_handle(int(e[0]), e[1])
	var args := main.cmd.cmdline()
	if args.has("netsecs") and not _end_set:
		_end_set = true
		_end_tick = main.sim.tick + int(args.netsecs) * main.sim.TICKS_PER_SECOND
	if args.has("netbreak") and role == "client":
		_break_at = int(args.netbreak)
		args.erase("netbreak")
	if args.has("netplay"):
		_scripted = preload("res://scripts/replay.gd").new(main)
		_scripted.rng.seed = 7 + hash(main.sim.me)


## May the simulation run this tick (it knows every order of it)?
func may_run(tick: int) -> bool:
	if role == "client":
		return tick < upto
	return not (role == "host" and _held)


## Ticks a client is behind (it runs that many more, a few each frame).
func behind(tick: int) -> int:
	return maxi(0, upto - tick - delay) if role == "client" else 0


## An order of this computer's player: to the host, which gives it its tick.
func order(name: String, args: Array) -> void:
	if role == "client":
		_send(1, {"t": "order", "name": name, "args": args})
	else:
		_accept(main.sim.me, name, args)


## After each tick of the simulation.
func ticked() -> void:
	var tick: int = main.sim.tick
	if _scripted != null and tick % _scripted.EVERY == 0:
		_scripted._order()
	if tick == _break_at:  # tests: --netbreak=TICK, this computer goes its own way there
		main.sim.player.gold = int(main.sim.player.gold) + 1
	if tick % CHECK_EVERY == 0:
		var h: Dictionary = _hasher.fingerprint()  # md5 per part: a desync tells which parts
		if role == "client":
			_send(1, {"t": "check", "tick": tick, "hash": h, "epoch": _epoch})
		else:
			_hashes[tick] = h
			for e in _theirs.get(tick, []):
				_compare(int(e[0]), tick, e[1])
			_theirs.erase(tick)
			_hashes.erase(tick - CHECK_EVERY * 30)  # a slow computer is at most 5 minutes behind
			_theirs.erase(tick - CHECK_EVERY * 30)
	if _end_tick >= 0 and tick >= _end_tick:
		_end_tick = -1
		print("net: %s ends at tick %d: %d checkups agreed, %d differed; orders carried out %s; gold %s" % [role, tick,
			agreed, desyncs, main.commands.done, main.sim.players.map(func(p): return [p.id, p.gold])])
		(func():
			await get_tree().create_timer(2.0).timeout
			Shutdown.quit(get_tree())).call()


# --- messages --------------------------------------------------------------------------------------

func _process(_delta: float) -> void:
	if peer == null:
		return
	peer.poll()
	if peer != null and role == "client" and peer.get_connection_status() == MultiplayerPeer.CONNECTION_DISCONNECTED \
			and status.begins_with("joining"):
		status = "unreachable"  # ENet gave up
		print("net: the host cannot be reached")
		lobby_changed.emit()
		_close()
		return
	if _lobby_wait > 0 and clients.size() >= _lobby_wait:
		_lobby_wait = 0
		lobby_say("hello all")
		start_game()
		get_tree().change_scene_to_file(GAME_SCENE)
	while peer != null and peer.get_available_packet_count() > 0:
		var from := peer.get_packet_peer()
		var m = bytes_to_var(peer.get_packet())
		if m is Dictionary and _allowed(from, m):
			if role == "client" and main == null and str(m.get("t", "")) in ["cmd", "now", "go"]:
				_inbox.append(m)
			elif role == "host" and _reloading and str(m.get("t", "")) in ["hello", "order", "check"]:
				_held_back.append([from, m])  # the game is not there yet
			else:
				_handle(from, m)
	if role == "host" and is_instance_valid(main) and main.sim != null and not _held:
		_follow_ping()
		var target: int = main.sim.tick + delay
		if target > _sent_upto:
			_sent_upto = target
			_broadcast({"t": "go", "upto": target, "delay": delay})


func _send(to: int, m: Dictionary) -> void:
	if peer == null:
		return
	peer.set_target_peer(to)
	peer.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	peer.put_packet(var_to_bytes(m))


func _broadcast(m: Dictionary) -> void:
	for id in clients:
		_send(id, m)


## A message of the right side, from the right one (a client hears only the host).
func _allowed(from: int, m: Dictionary) -> bool:
	var t := str(m.get("t", ""))
	if role == "host":
		return t in TO_HOST
	return role == "client" and from == 1 and t in TO_CLIENT


func _handle(from: int, m: Dictionary) -> void:
	match str(m.t):
		# host
		"hello":
			_on_hello(from, m)
		"loaded":
			if clients.has(from) and int(m.get("epoch", -1)) == _epoch:  # not one of a game before
				clients[from].loaded = true
				_held = clients.values().any(func(c): return not c.loaded)
				if not _held:
					status = "running"
		"order":
			if clients.has(from) and is_instance_valid(main) and main.commands.valid(str(m.get("name", "")), m.get("args")):
				_accept(str(clients[from].id), str(m.name), m.args)
		"check":
			# only a checkup tick the host still keeps or will come to, once per computer
			var tick := int(m.get("tick", -1))
			if clients.has(from) and is_instance_valid(main) and m.get("hash") is Dictionary \
					and int(m.get("epoch", -1)) == _epoch \
					and tick % CHECK_EVERY == 0 and absi(tick - int(main.sim.tick)) <= CHECK_EVERY * 30:
				if _hashes.has(tick):
					_compare(from, tick, m.hash)
				else:
					if not _theirs.has(tick):
						_theirs[tick] = []
					if not _theirs[tick].any(func(e): return e[0] == from):
						_theirs[tick].append([from, m.hash])
		# client
		"game":
			_load_game(m)
		"cmd":
			if m.get("args") is Array:
				main.commands.enqueue(int(m.tick), str(m.player), str(m.name), m.args)
		"now":
			if m.get("args") is Array:
				main.commands.execute(str(m.player), str(m.name), m.args)
		"go":
			upto = maxi(upto, int(m.upto))
			delay = int(m.get("delay", DELAY))
		"lobby":
			if not m.get("players") is Array or not m.players.all(func(p): return p is Array and p.size() >= 2):
				return
			lobby = m.players
			lobby_map = str(m.get("map", ""))
			status = "lobby"
			lobby_changed.emit()
		"you":  # the host changed our name or colour (one of the lobby had it)
			my_name = str(m.name)
			my_color = int(m.color)
			lobby_changed.emit()
		"kicked":
			leave()
			status = "kicked"
			lobby_changed.emit()
		"lobbyerror":
			lobby_error.emit(Lang.t(str(m.text)))
		"lobbyme":  # host: a player of the lobby changes name or colour
			if clients.has(from):
				var why := _change(from, _clean(m.get("name", "")), int(m.get("color", 0)))
				if why != "":
					_send(from, {"t": "lobbyerror", "text": why})
		"lobbychat":
			lobby_chat.append([str(m.line), m.get("values", {}) if m.get("values") is Dictionary else {}])
			lobby_chat = lobby_chat.slice(-MAX_CHAT_LINES)
			lobby_changed.emit()
		"lobbysay":  # host
			if clients.has(from):
				var text := str(m.get("text", "")).strip_edges().left(200)
				if text != "":  # cmd_chatmsg.validate: not empty
					_lobby_line("{player}: {message}", {"player": clients[from].name, "message": text})
		"refused":
			var why := "refused: " + str(m.why)
			print("net: ", why)
			leave()
			status = why
			lobby_changed.emit()


## The host: the order gets its tick (orders that act at once: now) and goes to everybody.
func _accept(player: String, name: String, args: Array) -> void:
	if name in main.commands.AT_ONCE:
		_broadcast({"t": "now", "player": player, "name": name, "args": args})
		main.commands.execute(player, name, args)
		return
	var tick: int = maxi(main.sim.tick + delay, _sent_upto)
	_broadcast({"t": "cmd", "tick": tick, "player": player, "name": name, "args": args})
	main.commands.enqueue(tick, player, name, args)


func _compare(from: int, tick: int, theirs) -> void:
	var bad: Array = preload("res://scripts/replay.gd")._differs(_hashes.get(tick, {}), theirs)
	if bad.is_empty():
		agreed += 1
		return
	desyncs += 1
	status = "desync at tick %d (%s): %s" % [tick, clients[from].name if clients.has(from) else "?", ", ".join(bad)]
	print("net: ", status)
	# a computer that keeps reporting other hashes must not keep everybody reloading
	if Time.get_ticks_msec() - _resync_at >= RESYNC_GAP:
		_queue_resync()


# --- players come and go ---------------------------------------------------------------------------

func _on_hello(from: int, m: Dictionary) -> void:
	if clients.has(from):
		return  # once per connection (a second hello made everybody reload)
	if int(m.get("version", 0)) != VERSION:
		_send(from, {"t": "refused", "why": "another version of the game"})
		return
	var name := _clean(m.get("name", ""))
	if name == "":  # cmd_changename.validate
		_send(from, {"t": "refused", "why": "a player needs a name"})
		return
	if not _in_game:  # the lobby: the game starts later
		if _start_pending:
			_send(from, {"t": "refused", "why": "the game is starting"})
			return
		# NetworkInterface.joingame: a name or colour already there becomes another one
		var free := _free_name(name)
		if free == "":
			_send(from, {"t": "refused", "why": "another player has that name"})
			return
		var color := _free_color(int(m.get("color", 1)), -1)
		clients[from] = {"id": "", "name": free, "color": color, "loaded": false}
		if free != str(m.get("name", "")) or color != int(m.get("color", 1)):
			_send(from, {"t": "you", "name": free, "color": color})
		_lobby_update()
		_lobby_line("{player} has joined the game", {"player": free})
		return
	if name == my_name or clients.values().any(func(c): return c.name == name):
		_send(from, {"t": "refused", "why": "another player has that name"})
		return
	clients[from] = {"id": _player_for(name, int(m.get("color", 1))), "name": name, "color": int(m.get("color", 1)), "loaded": false}
	_tell(Lang.t("{player} has joined the game", {"player": name}))
	_queue_resync()


## A player's name as typed: no control characters, not too long (cmd_changename.validate).
static func _clean(name) -> String:
	return preload("res://scripts/commands.gd").clean_name(str(name), MAX_NAME)


## A player of the game by that name (one who comes back plays his own again), else a new one.
func _player_for(name: String, color: int) -> String:
	for p in main.sim.players:
		if not bool(p.get("ai", false)) and str(p.name) == name and str(p.id) != main.sim.me \
				and not clients.values().any(func(c): return c.id == str(p.id)):
			return str(p.id)
	return _new_player(name, color)


# --- the lobby (before the start) -------------------------------------------------------------------

func _lobby_update() -> void:
	lobby = [[my_name, my_color]]
	for id in clients:
		lobby.append([clients[id].name, clients[id].color])
	_broadcast({"t": "lobby", "players": lobby, "map": lobby_map})
	lobby_changed.emit()


func _taken_names(except := -1) -> Array:
	var out := [] if except == 0 else [my_name]
	for id in clients:
		if id != except:
			out.append(clients[id].name)
	return out


## The name, or with 2 .. 9 behind it when another player has it; "" if all are taken.
func _free_name(name: String) -> String:
	var taken := _taken_names()
	if not name in taken:
		return name
	for i in range(2, 10):
		if not (name + str(i)) in taken:
			return name + str(i)
	return ""


## The colour, or the first one nobody of the lobby has (except: who asks, 0 the host).
func _free_color(color: int, except: int) -> int:
	var used := [] if except == 0 else [my_color]
	for id in clients:
		if id != except:
			used.append(int(clients[id].color))
	var world = JSON.parse_string(FileAccess.get_file_as_string("res://gen/world.json"))
	var known: Array = world.get("player_colors", []).map(func(c): return int(c.id))
	if color in known and not color in used:  # cmd_changecolor.validate: a colour of the list
		return color
	for c in world.get("player_colors", []):
		if c.name != "black" and not int(c.id) in used:
			return int(c.id)
	return color


## A player of the lobby (0: the host) takes another name or colour (server.on_changename,
## on_changecolor): refused when another one has it. Returns why it was refused, or "".
func _change(who: int, name: String, color: int) -> String:
	var old_name: String = my_name if who == 0 else str(clients[who].name)
	var old_color: int = my_color if who == 0 else int(clients[who].color)
	if name == "":
		return "You entered an invalid playername."
	if name != old_name and name in _taken_names(who):
		return "There's already a player with your name inside this game. Unable to change your name."
	if color != old_color and _free_color(color, who) != color:
		return "There's already a player with your color inside this game. Unable to change your color."
	if who == 0:
		my_name = name
		my_color = color
	else:
		clients[who].name = name
		clients[who].color = color
		_send(who, {"t": "you", "name": name, "color": color})
	_lobby_update()
	if name != old_name:
		_lobby_line("{player} is now known as {new_name}", {"player": old_name, "new_name": name})
	if color != old_color:
		_lobby_line("{player} changed their color", {"player": name})
	return ""


## The lobby: this computer's player takes another name or colour (GameLobby's player details).
func lobby_change(name: String, color: int) -> void:
	if role == "host":
		var why := _change(0, _clean(name), color)
		if why != "":
			lobby_error.emit(Lang.t(why))
	elif role == "client":
		_send(1, {"t": "lobbyme", "name": name, "color": color})


## The host sends a player of the lobby away (GameLobby's kick button).
func kick(name: String) -> void:
	if role != "host":
		return
	for id in clients.keys():
		if clients[id].name == name:
			_send(id, {"t": "kicked"})
			clients.erase(id)
			var p := peer.get_peer(id)
			if p != null:
				p.peer_disconnect_later()  # after the message
			_lobby_update()
			_lobby_line("{player} got kicked by creator", {"player": name})
			return


## A line of the lobby's chat: the text of the catalogue and what is filled in, so that every
## computer shows it in its own language.
func _lobby_line(line: String, values := {}) -> void:
	lobby_chat.append([line, values])
	lobby_chat = lobby_chat.slice(-MAX_CHAT_LINES)
	_broadcast({"t": "lobbychat", "line": line, "values": values})
	lobby_changed.emit()


func lobby_say(text: String) -> void:
	if role == "host":
		_lobby_line("{player}: {message}", {"player": my_name, "message": text})
	elif role == "client":
		_send(1, {"t": "lobbysay", "text": text})


## The host starts the game (the menu then starts it as one of one player); when it is ready,
## the lobby's players get their ships and everybody loads it (attach).
func start_game() -> void:
	_start_pending = not clients.is_empty()


# --- the delay follows the slowest connection -------------------------------------------------------

## An order must reach every computer before its tick: half the round trip, a margin for
## a hiccup, at the game's speed. Raised at once, lowered slowly.
func _follow_ping() -> void:
	var now := Time.get_ticks_msec()
	if now - _ping_at < 1000:
		return
	_ping_at = now
	var rtt := 0
	for id in clients:
		var p := peer.get_peer(id)
		if p != null:
			rtt = maxi(rtt, int(p.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)))
	var tps: float = maxf(float(main.tick_rate), 16.0)
	var want := clampi(ceili((rtt / 2.0 + 100.0) * tps / 1000.0) + 2, DELAY, 200)
	if want > delay:
		delay = want
	elif want < delay:
		delay -= 1


## A new human player with a ship and the start goods at a free spot of the sea (as the AIs).
func _new_player(name: String, color: int) -> String:
	var sim = main.sim
	var n := 2
	while sim.player_by_id("human%d" % n) != null:
		n += 1
	var id := "human%d" % n
	var used: Array = sim.players.map(func(p): return int(p.color))
	if color in used:
		for c in main.world.get("player_colors", []):
			if c.name != "black" and not int(c.id) in used:
				color = int(c.id)
				break
	var p: Dictionary = sim.add_player(id, name, color)
	p.gold = int(main.world.start.gold)
	var seed: int = sim.tick * 31 + n * 13 + 5
	var at: Vector2i = main.ships.ship_start_near_island(seed) if sim.explore.enabled else main.ships.ship_start(seed)
	sim.add_ship(at, main.world.start.ship, -1, {}, "HUKER_SHIP", "", id)
	return id


func _on_left(from: int) -> void:
	_held_back = _held_back.filter(func(e): return int(e[0]) != from)  # its hello or orders: gone with it
	if not clients.has(from):
		return
	var c: Dictionary = clients[from]
	clients.erase(from)
	if not _in_game:  # the lobby
		_lobby_update()
		_lobby_line("{player} has left the game", {"player": c.name})
		return
	_tell(Lang.t("{player} has left the game", {"player": c.name}))  # his settlements stay, quiet
	_held = clients.values().any(func(e): return not e.loaded)


## resync after the frame: a checkup comes in the middle of the frame's ticks, and the game
## must not be taken away while it still runs them (that gave script errors on the host).
func _queue_resync() -> void:
	if _resync_queued:
		return
	_resync_queued = true
	(func():
		_resync_queued = false
		resync()).call_deferred()


## The host: everybody, the host too, loads the host's game as it is now.
func resync() -> void:
	if role != "host" or not is_instance_valid(main):
		return
	_resync_at = Time.get_ticks_msec()
	print("net: everybody loads the game of tick %d" % main.sim.tick)
	DirAccess.make_dir_recursive_absolute(HOST_SAVE.get_base_dir())
	main.saves.keep_for_net()
	main.saves.save_game(HOST_SAVE, "")
	var data := FileAccess.get_file_as_bytes(HOST_SAVE)
	_carry = main.commands.queue.duplicate(true)
	_epoch += 1
	_reloading = true
	for id in clients:
		clients[id].loaded = false
		_send(id, {"t": "game", "save": data.compress(FileAccess.COMPRESSION_ZSTD), "size": data.size(),
			"you": clients[id].id, "orders": _carry, "epoch": _epoch})
	_held = not clients.is_empty()
	status = "loading"
	Main.pending_load = HOST_SAVE
	var tree := main.get_tree()
	main = null
	tree.reload_current_scene()


## The client: the save is the host's, with the host's view (camera, selection, unit groups,
## settlement): put back this player's own, or on joining look at his ship (or warehouse).
func _own_view() -> void:
	main.last_settlement = main.sim.first_settlement()
	main.multi.choose([])
	if not _my_view.is_empty():
		main.set_view_zoom(float(_my_view.zoom))
		main.camera.position = main.to_screen(Vector2(_my_view.camera))
		main.multi.groups = main.multi.groups.map(func(_g): return [])
		main.multi.load_state(_my_view.groups)
		main.multi.load_selected(_my_view.selected, int(_my_view.tab))
	else:
		main.multi.groups = main.multi.groups.map(func(_g): return [])
		var mine: Array = main.sim.ships.filter(func(s): return s.get("owner") == me)
		var home = main.sim.warehouse()
		if not mine.is_empty():
			main.camera.position = main.to_screen(Vector2(main.sim.ship_cell(mine[0])))
			main.multi.choose([mine[0]])
			main.multi.groups[1] = [mine[0]]
		elif home != null:
			main.camera.position = main.to_screen(Vector2(home.origin) + Vector2(1, 1))
	main._refresh_view()


## The client: the host's game.
func _load_game(m: Dictionary) -> void:
	# what the host sends is checked as well: a size it names is not simply believed
	if not m.get("save") is PackedByteArray or int(m.get("size", 0)) <= 0 or int(m.size) > MAX_SAVE \
			or not m.get("orders") is Dictionary:
		print("net: the host sent a game that cannot be loaded")
		return
	var data: PackedByteArray = m.save.decompress(int(m.size), FileAccess.COMPRESSION_ZSTD)
	if data.size() != int(m.size):
		print("net: the host sent a game that cannot be loaded")
		return
	DirAccess.make_dir_recursive_absolute(CLIENT_SAVE.get_base_dir())
	var f := FileAccess.open(CLIENT_SAVE, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()
	me = str(m.you)
	_carry = m.orders
	_epoch = int(m.get("epoch", 0))
	if is_instance_valid(main) and main.sim != null:  # a reload: the view stays this player's
		_my_view = {"camera": main.to_tile(main.camera.position), "zoom": main.view_zoom(),
			"groups": main.multi.save_state(), "selected": main.multi.save_selected(), "tab": main.ui.tab_index}
		main.saves.keep_for_net()
	status = "loading"
	Main.pending_load = CLIENT_SAVE
	main = null
	_inbox.clear()
	get_tree().change_scene_to_file(GAME_SCENE)


func _tell(text: String) -> void:
	print("net: ", text)
	if is_instance_valid(main) and main.ui != null:
		main.ui.add_custom(text)
