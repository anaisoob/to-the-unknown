extends RefCounted
## The free trader (horizons/ai/trader.py) and the warehouse's trade slots
## (TradePostComponent): trader ships roam the sea and visit warehouses, where they sell
## what the settlement buys and buy what it sells, at the goods' value per ton.

const TILES_PER_TRADER := 100      # TRADER.TILES_PER_TRADER: one ship per 100 tiles of map width
const BUSINESS_SENSE := 50         # chance in percent to sail to a warehouse, not a random spot
const AMOUNT_MIN := 2              # BUY/SELL_AMOUNT_MIN/MAX: tons per good and visit
const AMOUNT_MAX := 10
const PRICE_MODIFIER := 1.0        # PRICE_MODIFIER_BUY/SELL
const TRADING_SECONDS := 4         # TRADING_DURATION: loading and unloading
const SETTLEMENTS_PER_SHIP := 2   # another ship when there are more settlements than that per ship
const SLOTS := 3                   # TradePostComponent.slots
## The port's: more slots as the owner reaches higher tiers (sailors ... merchants); a post
## never loses one (the tier reached never drops).
const SLOTS_BY_TIER := [3, 3, 3, 4, 5]
const ITEMS_PER_TRADE_SLOT := 50   # STORAGE.ITEMS_PER_TRADE_SLOT: the limit slider's end
const SIGNAL_FIRE_FORGET := 60     # seconds before a ship may be allured again
const RETRY_SECONDS := 2           # MoveNotPossible: try again
const CHECK_TICKS := 16            # how often a sailing ship looks for a signal fire

var sim:  # held weakly: the simulation owns the trader (no reference cycle)
	get:
		return _sim.get_ref()
var _sim: WeakRef
var rng := RandomNumberGenerator.new()  # own stream: the trader does not shift the others
var ships: Array = []              # ship dictionaries like the player's, "trader": true
var allured := {}                  # ship id -> true: just came for a signal fire
var lured := 0                    # how often a signal fire called a ship (tests)

# Each settlement has its trade post (TradePostComponent): {"slots": [null or {"res",
# "selling", "limit"}], "income", "expenses" (total_income / total_expenses),
# "history": [tick, res, amount (+ bought / - sold), gold]}. Tests: the first one's.
var slots: Array:
	get:
		return _first_post().slots
var income: int:
	get:
		return int(_first_post().income)
var expenses: int:
	get:
		return int(_first_post().expenses)
var history: Array:
	get:
		return _first_post().history


func _init(simulation, seed: int) -> void:
	_sim = weakref(simulation)
	rng.seed = seed + 13


func new_post() -> Dictionary:
	var s := []
	s.resize(SLOTS)
	return {"slots": s, "income": 0, "expenses": 0, "history": []}


static func slots_for(level: int) -> int:
	return SLOTS_BY_TIER[clampi(level, 0, SLOTS_BY_TIER.size() - 1)]


## Every trade post with as many slots as its owner's tier gives (after a level up or a load).
func fit_posts() -> void:
	for st in sim.settlements:
		var p = sim.player_by_id(str(st.owner))
		var n := slots_for(int(p.settler_level) if p != null else 0)
		while st.trade.slots.size() < n:
			st.trade.slots.append(null)


func _first_post() -> Dictionary:
	var st = sim.first_settlement()  # the local player's first
	return st.trade if st != null else new_post()


func save_post(post: Dictionary) -> Dictionary:
	return {"slots": post.slots, "income": post.income, "expenses": post.expenses, "history": post.history}


func load_post(post: Dictionary, d: Dictionary) -> void:
	post.slots = []
	for s in d.slots:
		post.slots.append(null if s == null else {"res": str(s.res), "selling": bool(s.selling),
			"limit": int(s.limit)})
	post.income = int(d.income)
	post.expenses = int(d.expenses)
	post.history = d.get("history", [])


## Trader.__init__: ships placed at random spots on the sea.
func start() -> void:
	var b: Array = sim.world.bounds
	var map_size: int = int(b[2]) - int(b[0])
	while map_size > 0:
		create_ship()
		map_size -= TILES_PER_TRADER
	sim.settlement_founded.connect(_on_new_settlement)


func _on_new_settlement(_st: Dictionary) -> void:
	if sim.settlements.size() > ships.size() * SETTLEMENTS_PER_SHIP:
		create_ship()


func create_ship(cell = null, id := -1) -> Dictionary:
	var ship: Dictionary = sim.add_ship(cell if cell != null else random_ship_position(), {}, id,
			sim.world.trader)
	ship.trader = true
	ships.append(ship)
	if cell == null:
		_schedule(ship, "ship_idle", 1)
	return ship


## A step of the ship's routine later; remembered for saving (ship.next: [method, tick]).
func _schedule(ship: Dictionary, method: String, run_in: int) -> void:
	ship.next = [method, sim.tick + maxi(run_in, 1)]
	sim.add_call(Callable(self, method).bind(ship), run_in)


## worldutils.get_random_possible_ship_position: water, not at the border, no island near.
func random_ship_position() -> Vector2i:
	var b: Array = sim.world.bounds
	for attempt in 1000:
		var p := Vector2i(rng.randi_range(int(b[0]) + 2, int(b[2]) - 3), rng.randi_range(int(b[1]) + 2, int(b[3]) - 3))
		var ok: bool = sim.sea.call(p)
		for sx in [-1, 0, 1]:
			for sy in [-1, 0, 1]:
				if ok and sim.island_of.has(p + Vector2i(sx * 2, sy * 2)):
					ok = false
		if ok:
			return p
	return Vector2i(int(b[0]) + 2, int(b[1]) + 2)


## ship_idle: to a warehouse (BUSINESS_SENSE %) or a random place.
func ship_idle(ship: Dictionary) -> void:
	if ship.get("removed", false):
		return
	ship.state = "idle"
	ship.erase("next")
	if rng.randi_range(0, 100) < BUSINESS_SENSE:
		_schedule(ship, "send_to_warehouse", 1)
	else:
		_schedule(ship, "send_random", 1)


func send_random(ship: Dictionary) -> void:
	ship.erase("next")
	var target := random_ship_position()
	if not sim.move_ship(ship, target, ship_idle.bind(ship)):
		_schedule(ship, "ship_idle", RETRY_SECONDS * sim.TICKS_PER_SECOND)
		return
	ship.state = "moving_random"
	ship.look_at = sim.tick + CHECK_TICKS
	sim.add_call(_look_for_signal_fire.bind(ship, int(ship.walk_id)), CHECK_TICKS)


## send_ship_random_warehouse: a place within the ship's radius of a random warehouse
## (one draw only when there is a choice), remembered for the trading.
func send_to_warehouse(ship: Dictionary, wh = null) -> void:
	ship.erase("next")
	if wh == null:
		var all: Array = sim.warehouses().filter(_is_warehouse_safe)
		if all.size() == 1:
			wh = all[0]
		elif all.size() > 1:
			wh = all[rng.randi_range(0, all.size() - 1)]
	if wh == null:  # no warehouse: sail around
		send_random(ship)
		return
	ship.trade_with = wh.id
	var center: Vector2 = Vector2(wh.origin) + Vector2(sim.size_of(wh)) / 2.0
	var r: int = int(sim.world.trader.radius)
	var spots := []
	for x in range(int(center.x) - r, int(center.x) + r + 1):
		for y in range(int(center.y) - r, int(center.y) + r + 1):
			var c := Vector2i(x, y)
			if sim.sea.call(c) and Vector2(c).distance_to(center) <= r:
				spots.append(c)
	# the places clear of other ships (one ship at the bay's edge took the 12 nearest, and he
	# sailed away from a bay almost empty)
	var free := spots.filter(func(c): return sim.traffic.on(c, ship) == null and not sim.traffic.is_crowded(c, ship))
	var from: Vector2i = sim.ship_cell(ship)
	free.sort_custom(func(a, b): return Vector2(a).distance_squared_to(Vector2(from)) < \
			Vector2(b).distance_squared_to(Vector2(from)))
	for c in free.slice(0, 12):
		if sim.move_ship(ship, c, reached_warehouse.bind(ship)):
			ship.state = "moving_to_warehouse"
			return
	_tell_harbour_full(ship, wh, spots)
	send_random(ship)


## The port's: the owner learns that the trader could not come in because ships fill the
## warehouse's bay (he sailed off without a word), at most once in HARBOUR_FULL_AGAIN.
const HARBOUR_FULL_AGAIN := 5 * 60 * 16
var _harbour_full_told := {}  # warehouse id -> tick (not saved)

func _tell_harbour_full(ship: Dictionary, wh: Dictionary, spots: Array) -> void:
	if spots.is_empty():
		return
	for c in spots:  # every place in reach is taken: the bay is full, not just far away
		if sim.traffic.on(c, ship) == null and not sim.traffic.is_crowded(c, ship):
			return
	var at := int(_harbour_full_told.get(int(wh.id), -HARBOUR_FULL_AGAIN))
	if sim.tick - at < HARBOUR_FULL_AGAIN:
		return
	_harbour_full_told[int(wh.id)] = sim.tick
	var st = sim.settlement_of(wh)
	if st != null:
		sim.notify("TRADER_HARBOUR_FULL", wh.origin, {"location": st.name})


## is_warehouse_safe: no plague in its settlement.
func _is_warehouse_safe(w: Dictionary) -> bool:
	return not sim.disasters.has_plague(sim.settlement_of(w))


## Trader.send_ship_random + conditional callback: a signal fire within the ship's radius
## calls it to a warehouse of the fire's owner within the fire's radius.
func _look_for_signal_fire(ship: Dictionary, walk_id: int) -> void:
	if ship.get("removed", false) or ship.state != "moving_random" or int(ship.walk_id) != walk_id:
		return
	if not allured.has(ship.id):
		var here: Vector2i = sim.ship_cell(ship)
		var r: int = int(sim.world.trader.radius)
		for f in sim.buildings:
			if f.kind != "signalfire" or sim.rect_distance2(f.origin, sim.size_of(f), here) > r * r:
				continue
			var wh = sim.nearest_warehouse(f.origin, sim.building_owner(f))
			var fr: int = int(sim.data(f).radius)
			if wh != null and sim.rects_distance2(wh, f) <= fr * fr:
				allured[ship.id] = true
				lured += 1
				_forget_later(ship.id, SIGNAL_FIRE_FORGET * sim.TICKS_PER_SECOND)
				send_to_warehouse(ship, wh)
				return
	ship.look_at = sim.tick + CHECK_TICKS
	sim.add_call(_look_for_signal_fire.bind(ship, walk_id), CHECK_TICKS)


## The ship may be allured again after a while (allured: ship id -> the tick it forgets).
func _forget_later(id: int, run_in: int) -> void:
	allured[id] = sim.tick + maxi(run_in, 1)
	sim.add_call(func(): allured.erase(id), run_in)


## reached_warehouse: sell what the settlement buys, buy what it sells, then wait.
func reached_warehouse(ship: Dictionary) -> void:
	if ship.get("removed", false):
		return
	ship.state = "reached_warehouse"
	var st = null
	for w in sim.warehouses():
		if int(w.id) == int(ship.get("trade_with", -1)):
			st = sim.settlement_of(w)
	if st != null:
		for res in _sorted_slots(st.trade, false):  # the settlement buys
			var amount := rng.randi_range(AMOUNT_MIN, AMOUNT_MAX)
			for n in range(amount, 0, -1):
				if settlement_buys(st, res, n, int(_value(res) * PRICE_MODIFIER * n)):
					break
		for res in _sorted_slots(st.trade, true):  # the settlement sells
			var amount := rng.randi_range(AMOUNT_MIN, AMOUNT_MAX)
			for n in range(amount, 0, -1):
				if settlement_sells(st, res, n, int(_value(res) * PRICE_MODIFIER * n)):
					break
	_schedule(ship, "ship_idle", TRADING_SECONDS * sim.TICKS_PER_SECOND)


func _value(res: String) -> float:
	return float(sim.world.resources[res].value)


func _sorted_slots(post: Dictionary, selling: bool) -> Array:
	var out := []
	for s in post.slots:
		if s != null and bool(s.selling) == selling:
			out.append(s.res)
	out.sort_custom(func(a, b): return int(a) < int(b))
	return out


func _slot_of(post: Dictionary, res: String):
	for s in post.slots:
		if s != null and s.res == res:
			return s
	return null


## TradePostComponent.buy: the settlement buys while it has less than the limit.
func settlement_buys(st: Dictionary, res: String, amount: int, price: int) -> bool:
	var s = _slot_of(st.trade, res)
	var have := int(st.inventory.get(res, 0))
	var owner: Dictionary = sim.owner_of(st)  # the settlement's owner pays
	if s == null or s.selling or int(owner.gold) < price or int(st.limit) - have < amount \
			or amount + have > int(s.limit):
		return false
	owner.gold = int(owner.gold) - price
	sim.note_gold(owner, "buy " + res, -price)
	st.inventory[res] = have + amount
	st.trade.expenses += price
	_note(st.trade, res, amount, -price, "")
	return true


## TradePostComponent.sell: the settlement sells while it has more than the limit.
func settlement_sells(st: Dictionary, res: String, amount: int, price: int) -> bool:
	var s = _slot_of(st.trade, res)
	var have := int(st.inventory.get(res, 0))
	if s == null or not s.selling or have < amount or have - amount < int(s.limit):
		return false
	var owner: Dictionary = sim.owner_of(st)
	owner.gold = int(owner.gold) + price
	sim.note_gold(owner, "sell " + res, price)
	st.inventory[res] = have - amount
	st.trade.income += price
	_note(st.trade, res, -amount, price, "")
	return true


## TradePostComponent.sell_resource: the settlement sells up to amount tons to a ship of
## another player (SellResource; the ship's owner pays). Returns the tons sold.
func post_sells_to_ship(st: Dictionary, ship: Dictionary, res: String, amount: int, quiet := false) -> int:
	var s = _slot_of(st.trade, res)
	if s == null or not s.selling:
		return _trade_error(ship, "The trade partner does not sell this.", quiet, true)
	var price := int(_value(res) * PRICE_MODIFIER)  # per ton
	amount = mini(amount, sim.ship_free_for(ship, res))
	if amount <= 0:
		return _trade_error(ship, "You can not store this.", quiet, true)
	var buyer: Dictionary = sim.ship_owner(ship)
	amount = mini(amount, int(buyer.gold) / price)
	if amount <= 0:
		return _trade_error(ship, "You can not afford to buy this.", quiet)
	var have := int(st.inventory.get(res, 0))
	amount = mini(amount, mini(have, have - int(s.limit)))
	if amount <= 0:
		return _trade_error(ship, "The trade partner does not sell more of this.", quiet)
	var total := price * amount
	var seller: Dictionary = sim.owner_of(st)
	seller.gold = int(seller.gold) + total
	buyer.gold = int(buyer.gold) - total
	sim.note_gold(seller, "sell " + res, total)
	sim.note_gold(buyer, "buy " + res, -total)
	st.inventory[res] = have - amount
	ship.inv[res] = int(ship.inv.get(res, 0)) + amount
	st.trade.income += total
	_note(st.trade, res, -amount, total, str(ship.get("owner", sim.LOCAL)))
	return amount


## TradePostComponent.buy_resource: the settlement buys up to amount tons from a ship of
## another player (BuyResource; the settlement's owner pays). Returns the tons bought.
func post_buys_from_ship(st: Dictionary, ship: Dictionary, res: String, amount: int, quiet := false) -> int:
	var s = _slot_of(st.trade, res)
	if s == null or s.selling:
		return _trade_error(ship, "The trade partner does not buy this.", quiet, true)
	var price := int(_value(res) * PRICE_MODIFIER)
	amount = mini(amount, int(ship.inv.get(res, 0)))
	if amount <= 0:
		return _trade_error(ship, "You do not possess this.", quiet, true)
	var have := int(st.inventory.get(res, 0))
	amount = mini(amount, int(st.limit) - have)
	if amount <= 0:
		return _trade_error(ship, "The trade partner can not store more of this.", quiet)
	var buyer: Dictionary = sim.owner_of(st)
	amount = mini(amount, int(buyer.gold) / price)
	if amount <= 0:
		return _trade_error(ship, "The trade partner can not afford to buy this.", quiet)
	amount = mini(amount, int(s.limit) - have)
	if amount <= 0:
		return _trade_error(ship, "The trade partner does not buy more of this.", quiet)
	var total := price * amount
	buyer.gold = int(buyer.gold) - total
	var seller: Dictionary = sim.ship_owner(ship)
	seller.gold = int(seller.gold) + total
	sim.note_gold(seller, "sell " + res, total)
	sim.note_gold(buyer, "buy " + res, -total)
	st.inventory[res] = have + amount
	ship.inv[res] = int(ship.inv[res]) - amount
	if int(ship.inv[res]) <= 0:
		ship.inv.erase(res)
	st.trade.expenses += total
	_note(st.trade, res, amount, -total, str(ship.get("owner", sim.LOCAL)))
	return amount


## The error is told to the local player when it is his ship (suppress_messages: quiet).
var last_error_permanent := false  # TRADE_ERROR_TYPE.PERMANENT of the last failed trade (routes)


func _trade_error(ship: Dictionary, text: String, quiet: bool, permanent := false) -> int:
	last_error_permanent = permanent
	if not quiet and str(ship.get("owner", sim.LOCAL)) == sim.me:
		sim.custom_message.emit(text, sim.ship_cell(ship))
	return 0


## TradePostComponent.sell_income / buy_expenses: [income, expenses] of the last month.
func last_month(post: Dictionary) -> Array:
	var since: int = sim.tick - sim.MONTH
	var sold := 0
	var bought := 0
	for h in post.history:
		if int(h[0]) >= since:
			if int(h[3]) > 0:
				sold += int(h[3])
			else:
				bought -= int(h[3])
	return [sold, bought]


## who: the player it was traded with ("": the free trader).
func _note(post: Dictionary, res: String, amount: int, gold: int, who: String) -> void:
	post.history.append([sim.tick, res, amount, gold, who])
	# the last 20 and, for the month's balance, all of the last month
	while post.history.size() > 20 and int(post.history[0][0]) < sim.tick - sim.MONTH:
		post.history.pop_front()
	sim.inventory_changed.emit()


## SetTradeSlot / ClearTradeSlot (a good may be in one slot only).
func set_slot(post: Dictionary, i: int, res: String, selling: bool, limit: int) -> void:
	var s: Array = post.slots
	if i >= s.size():
		return
	for j in s.size():
		if j != i and s[j] != null and s[j].res == res:
			s[j] = null
	s[i] = {"res": res, "selling": selling, "limit": limit}


func clear_slot(post: Dictionary, i: int) -> void:
	if i >= 0 and i < post.slots.size():  # (a post of a lower tier has fewer slots)
		post.slots[i] = null


## The trade posts are saved with their settlements. Each ship with what it is doing: the
## next step of its routine and when, or its voyage (path, step, where it goes to trade),
## so a loaded game goes on exactly (the fork's trader starts anew).
func save_state() -> Dictionary:
	var out := []
	for sh in ships:
		var e := {"id": sh.id, "cell": [sim.ship_cell(sh).x, sim.ship_cell(sh).y],
			"state": sh.get("state", "idle"), "trade_with": int(sh.get("trade_with", -1))}
		if sh.has("next"):
			e.next = [sh.next[0], int(sh.next[1]) - sim.tick]
		var voyage = sim.save_voyage(sh)
		if voyage != null:
			e.voyage = voyage
			if sh.get("state", "") == "moving_random" and sh.has("look_at"):
				e.look_in = int(sh.look_at) - sim.tick
		out.append(e)
	var forget := {}
	for id in allured:
		forget[str(id)] = int(allured[id]) - sim.tick
	return {"rng": str(rng.state), "ships": out, "allured": forget, "lured": lured}


## Older saves: the ships start anew from where they were (as idle), like the fork's.
func load_state(d: Dictionary) -> void:
	rng.state = int(d.rng)
	if not d.ships.is_empty() and not sim.settlement_founded.is_connected(_on_new_settlement):
		sim.settlement_founded.connect(_on_new_settlement)
	lured = int(d.get("lured", 0))
	if d.has("slots") and not sim.settlements.is_empty():  # an old save: the one trade post
		load_post(sim.settlements[0].trade, d)
	for id in d.get("allured", {}):
		_forget_later(int(id), int(d.allured[id]))
	for sh in d.ships:
		var ship := create_ship(Vector2i(int(sh.cell[0]), int(sh.cell[1])), int(sh.id))
		ship.state = str(sh.get("state", "idle"))
		if int(sh.get("trade_with", -1)) >= 0:
			ship.trade_with = int(sh.trade_with)
		if sh.has("next"):
			_schedule(ship, str(sh.next[0]), int(sh.next[1]))
		elif sh.has("voyage"):
			var arrived := reached_warehouse.bind(ship) if ship.state == "moving_to_warehouse" else ship_idle.bind(ship)
			sim.load_voyage(ship, sh.voyage, arrived)
			if ship.state == "moving_random" and sh.has("look_in"):
				ship.look_at = sim.tick + maxi(int(sh.look_in), 1)
				sim.add_call(_look_for_signal_fire.bind(ship, int(ship.walk_id)), int(sh.look_in))
		else:
			_schedule(ship, "ship_idle", 1)
