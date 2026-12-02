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
const VERSION := 1         # computers of one game must have the same version
const HOST_SAVE := "user://net/host.json"
const CLIENT_SAVE := "user://net/game.json"

var role := ""             # "", "host" or "client"
var peer: ENetMultiplayerPeer = null
var main: Main = null      # the game while one runs
var me := ""               # client: the player id the host gave us
var my_name := ""          # client: what we told the host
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
var _told_address := false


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
	if args.has("host"):  # --host[=PORT]
		host(int(args.host) if str(args.host) != "" else PORT)
	elif args.has("join"):  # --join=ADDRESS[:PORT] --name= --color=
		var a: PackedStringArray = str(args.join).split(":")
		join(a[0], int(a[1]) if a.size() > 1 else PORT, str(args.get("name", "Unnamed Traveler")), int(args.get("color", 2)))


func active() -> bool:
	return role != ""


## A client waits for the host's game (the menu must not start one of its own).
func waiting() -> bool:
	return role == "client" and main == null


func host(port := PORT) -> bool:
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
	peer.peer_connected.connect(func(id):
		if id == 1:
			status = "connected"
			_send(1, {"t": "hello", "name": my_name, "color": my_color, "version": VERSION}))
	peer.peer_disconnected.connect(func(id):
		if id == 1:
			_tell("The host has left the game.")
			status = "host gone"
			_close.call_deferred())
	role = "client"
	status = "joining %s:%d" % [address, port]
	print("net: ", status)
	return true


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
	_told_address = false
	clients.clear()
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
	if role == "host" and not _told_address:
		_told_address = true
		var at := addresses()
		_tell("Other players can join this game at %s." % (" or ".join(at) if not at.is_empty() else "this computer's address"))
	main.mp_game = true
	_hasher = preload("res://scripts/replay.gd").new(main)
	_hashes.clear()
	_theirs.clear()
	for due in _carry:
		for e in _carry[due]:
			main.commands.enqueue(int(due), str(e[0]), str(e[1]), e[2])
	_carry = {}
	if role == "client":
		main.sim.set_me(me)
		main.player_name = str(main.sim.player.name)
		main.player_color_id = int(main.sim.player.color)
		main.world.player_color = main.player_color().rgb
		upto = main.sim.tick
		_send(1, {"t": "loaded", "tick": main.sim.tick})
		for m in _inbox:
			_handle(1, m)
		_inbox.clear()
	else:
		_held = clients.values().any(func(c): return not c.loaded)
		_sent_upto = -1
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
	return maxi(0, upto - tick - DELAY) if role == "client" else 0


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
			_send(1, {"t": "check", "tick": tick, "hash": h})
		else:
			_hashes[tick] = h
			for e in _theirs.get(tick, []):
				_compare(int(e[0]), tick, str(e[1]))
			_theirs.erase(tick)
			_hashes.erase(tick - CHECK_EVERY * 30)  # a slow computer is at most 5 minutes behind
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
		_close()
		return
	while peer != null and peer.get_available_packet_count() > 0:
		var from := peer.get_packet_peer()
		var m = bytes_to_var(peer.get_packet())
		if m is Dictionary:
			if role == "client" and main == null and str(m.get("t", "")) in ["cmd", "now", "go"]:
				_inbox.append(m)
			else:
				_handle(from, m)
	if role == "host" and is_instance_valid(main) and main.sim != null and not _held:
		var target: int = main.sim.tick + DELAY
		if target != _sent_upto:
			_sent_upto = target
			_broadcast({"t": "go", "upto": target})


func _send(to: int, m: Dictionary) -> void:
	if peer == null:
		return
	peer.set_target_peer(to)
	peer.set_transfer_mode(MultiplayerPeer.TRANSFER_MODE_RELIABLE)
	peer.put_packet(var_to_bytes(m))


func _broadcast(m: Dictionary) -> void:
	for id in clients:
		_send(id, m)


func _handle(from: int, m: Dictionary) -> void:
	match str(m.t):
		# host
		"hello":
			_on_hello(from, m)
		"loaded":
			if clients.has(from):
				clients[from].loaded = true
				_held = clients.values().any(func(c): return not c.loaded)
				if not _held:
					status = "running"
		"order":
			if clients.has(from) and is_instance_valid(main):
				_accept(str(clients[from].id), str(m.name), m.args)
		"check":
			if clients.has(from):
				if _hashes.has(int(m.tick)):
					_compare(from, int(m.tick), m.hash)
				else:
					if not _theirs.has(int(m.tick)):
						_theirs[int(m.tick)] = []
					_theirs[int(m.tick)].append([from, m.hash])
		# client
		"game":
			_load_game(m)
		"cmd":
			main.commands.enqueue(int(m.tick), str(m.player), str(m.name), m.args)
		"now":
			main.commands.execute(str(m.player), str(m.name), m.args)
		"go":
			upto = maxi(upto, int(m.upto))
		"refused":
			status = "refused: " + str(m.why)
			print("net: ", status)
			leave()


## The host: the order gets its tick (orders that act at once: now) and goes to everybody.
func _accept(player: String, name: String, args: Array) -> void:
	if name in main.commands.AT_ONCE:
		_broadcast({"t": "now", "player": player, "name": name, "args": args})
		main.commands.execute(player, name, args)
		return
	var tick: int = maxi(main.sim.tick + DELAY, _sent_upto)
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
	resync()


# --- players come and go ---------------------------------------------------------------------------

func _on_hello(from: int, m: Dictionary) -> void:
	if int(m.get("version", 0)) != VERSION:
		_send(from, {"t": "refused", "why": "another version of the game"})
		return
	if not is_instance_valid(main) or main.sim == null:
		_send(from, {"t": "refused", "why": "no game yet"})
		return
	var name := str(m.name)
	var id := ""
	for p in main.sim.players:  # a player who comes back plays his own again
		if not bool(p.get("ai", false)) and str(p.name) == name and str(p.id) != main.sim.me \
				and not clients.values().any(func(c): return c.id == str(p.id)):
			id = str(p.id)
	if id == "":
		id = _new_player(name, int(m.color))
	clients[from] = {"id": id, "name": name, "color": int(m.color), "loaded": false}
	_tell("%s has joined the game." % name)
	resync()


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
	sim.add_ship(main.ships.ship_start(sim.tick * 31 + n * 13 + 5), main.world.start.ship, -1, {}, "HUKER_SHIP", "", id)
	return id


func _on_left(from: int) -> void:
	if not clients.has(from):
		return
	var c: Dictionary = clients[from]
	clients.erase(from)
	_tell("%s has left the game." % c.name)  # his settlements stay, quiet
	_held = clients.values().any(func(e): return not e.loaded)


## The host: everybody, the host too, loads the host's game as it is now.
func resync() -> void:
	if role != "host" or not is_instance_valid(main):
		return
	DirAccess.make_dir_recursive_absolute(HOST_SAVE.get_base_dir())
	main.saves.save_game(HOST_SAVE, "")
	var data := FileAccess.get_file_as_bytes(HOST_SAVE)
	_carry = main.commands.queue.duplicate(true)
	for id in clients:
		clients[id].loaded = false
		_send(id, {"t": "game", "save": data.compress(FileAccess.COMPRESSION_ZSTD), "size": data.size(),
			"you": clients[id].id, "orders": _carry})
	_held = not clients.is_empty()
	status = "loading"
	Main.pending_load = HOST_SAVE
	var tree := main.get_tree()
	main = null
	tree.reload_current_scene()


## The client: the host's game.
func _load_game(m: Dictionary) -> void:
	var data: PackedByteArray = m.save.decompress(int(m.size), FileAccess.COMPRESSION_ZSTD)
	DirAccess.make_dir_recursive_absolute(CLIENT_SAVE.get_base_dir())
	var f := FileAccess.open(CLIENT_SAVE, FileAccess.WRITE)
	f.store_buffer(data)
	f.close()
	me = str(m.you)
	_carry = m.orders
	status = "loading"
	Main.pending_load = CLIENT_SAVE
	main = null
	_inbox.clear()
	get_tree().change_scene_to_file(GAME_SCENE)


func _tell(text: String) -> void:
	print("net: ", text)
	if is_instance_valid(main) and main.ui != null:
		main.ui.add_custom(text)
