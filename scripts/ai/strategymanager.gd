extends RefCounted
## The AI's StrategyManager and BehaviorManager as far as diplomacy goes
## (horizons/ai/aiplayer/strategy, behavior/profile.py, behaviorcomponents.py,
## diplomacysettings.py). Every long tick (8 s) the conditions of the AI's behaviour profile
## are checked against every other player (not the pirate); the most important one that
## occurs is handed to a behaviour of the profile, chosen at random by its weight times
## its certainty. Diplomatic behaviours (Evil, Good, Neutral) weigh the balance of wealth,
## power and terrain and may declare war, make an alliance or go back to neutral;
## Aggressive declares war on a neutral player, or attacks it by surprise with idle
## warships. Regular sends idle warships after a hostile player's ships
## (ChaseShipsAndAttack) or against a player sharing its island (SurpriseAttack); the
## missions are in combatmanager.gd.

const PROFILES := [["cautious", 0.3], ["aggressive", 0.1], ["balanced", 0.6]]
# profile -> conditions {name: weight} and the strategies {type: {behaviour: weight}}
const CONDITIONS := {
	"aggressive": {"hostile": 1.1, "sharing_settlement": 1.0, "neutral": 0.3, "allied": 0.3},
	"balanced": {"hostile": 1.1, "sharing_settlement": 1.0, "neutral": 0.3, "allied": 0.29},
	"cautious": {"hostile": 0.9, "neutral": 0.3, "allied": 0.29},
}
# conditions in the order of the profile's dict (max() takes the first of equal values)
const CONDITION_ORDER := ["hostile", "sharing_settlement", "neutral", "allied"]
const STRATEGIES := {
	"aggressive": {"offensive": [["regular", 1.0]],
		"diplomatic": [["aggressive", 0.05], ["evil", 0.75], ["neutral", 0.2]]},
	"balanced": {"offensive": [["regular", 1.0]],
		"diplomatic": [["evil", 0.05], ["neutral", 0.9], ["good", 0.05]]},
	"cautious": {"offensive": [["regular", 1.0]],
		"diplomatic": [["good", 0.7], ["neutral", 0.3]]},
}
const UPPER_BOUNDARY := 5.0  # DiplomacySettings.upper_boundary
# DiplomacySettings: weights of the balances and the parabolas of each state
const SETTINGS := {
	"evil": {"weights": {"power": -0.6, "wealth": -0.3, "terrain": -0.1},
		"hostile_player": {"neutral": [0.0, 2.0, 0.2], "ally": [7.0, 1.0]},
		"neutral_player": {"enemy": [-2.5, 1.0], "ally": [5.0, 0.7]},
		"allied_player": {"neutral": [-2.0, -0.5, 0.2], "enemy": [-3.5, 1.0]}},
	"good": {"weights": {"power": 0.4, "terrain": 0.4, "wealth": 0.0},
		"hostile_player": {"neutral": [-2.0, -0.5, 0.2], "ally": [1.0, 1.0]},
		"neutral_player": {"ally": [4.0, 1.0], "enemy": [-6.7, 0.4]},
		"allied_player": {"neutral": [-3.0, -1.5, 0.2], "enemy": [-8.0, 1.0]}},
	"neutral": {"weights": {"wealth": -0.8, "power": -0.1, "terrain": -0.1},
		"hostile_player": {"neutral": [0.0, 2.0, 0.3], "ally": [4.0, 1.0]},
		"neutral_player": {"ally": [5.0, 1.0], "enemy": [-5.0, 1.0]},
		"allied_player": {"neutral": [-1.0, 0.0, 0.3], "enemy": [-7.0, 1.0]}},
}
const MINIMAL_FLEET_SIZE := 1
# the port's: at war, but between two attacks. It is no time for another war: with one player after
# the other an AI was soon at war with all, traded with nobody and its houses moved down for want of salt.
const WAIT := "wait"

var ai  # aiplayer.gd
var token := 0          # BehaviorManager.profile_token (the profile follows from it)
var profile := ""
var rng := RandomNumberGenerator.new()  # its own stream: the AI's other choices stay as before


func _init(owner, seed: int) -> void:
	ai = owner
	rng.seed = seed
	token = rng.randi_range(0, 10000)  # get_profile_token
	profile = profile_of(token)


## BehaviorProfileManager._get_random_profile: the same token gives the same profile.
static func profile_of(t: int) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = t
	var total := 0.0
	var sum := 0.0
	for p in PROFILES:
		sum += float(p[1])
	var value := r.randf() * sum
	for p in PROFILES:
		if total + float(p[1]) >= value:
			return str(p[0])
		total += float(p[1])
	return str(PROFILES[-1][0])


func save_state() -> Dictionary:
	return {"token": token, "rng": str(rng.state)}


func load_state(d: Dictionary) -> void:
	token = int(d.get("token", token))
	profile = profile_of(token)
	rng.state = int(d.get("rng", rng.state))


# --- what the AI knows of the others ----------------------------------------------------

func _ships_of(id: String) -> Array:  # UnitManager.get_player_ships
	return ai.sim.ships.filter(func(s): return str(s.get("owner", "")) == id and not s.get("removed", false))


## Those a fleet may go after.
func _prey_of(id: String) -> Array:
	return _ships_of(id).filter(func(s): return not ai.combat_manager.sheltered(s))


func _fighting(ships: Array) -> Array:
	return ships.filter(func(s): return ai.sim.combat.is_warship(s))


## get_ships_for_mission: idle warships of no fleet.
func idle_ships() -> Array:
	var out := []
	for s in _fighting(ai.own_ships()):
		if ai.ship_states.get(s.id, "") == "idle" and not ai.combat_manager.in_fleet(s):
			out.append(s)
	return out


func _settlements_of(id: String) -> Array:
	return ai.sim.settlements.filter(func(st): return str(st.owner) == id)


func _islands_of(id: String) -> Dictionary:
	var out := {}
	for st in _settlements_of(id):
		var w = ai._warehouse_of(st)
		if w != null and ai.sim.island_of.has(w.origin):
			out[ai.sim.island_of[w.origin]] = true
	return out


## calculate_player_wealth_balance: settlements' goods by value (3/4) and gold (1/4).
func wealth_balance(other: Dictionary) -> float:
	var values := []
	for id in [str(ai.player.id), str(other.id)]:
		var v := 0.0
		for st in _settlements_of(id):
			for r in st.inventory:
				var value := float(ai.main.world.resources[r].value) if ai.main.world.resources.has(r) else 0.0
				if value != 0.0:
					v += value * int(st.inventory[r])
		values.append(v)
	var mine: float = values[0] * 0.75 + int(ai.player.gold) * 0.25
	var theirs: float = values[1] * 0.75 + int(other.gold) * 0.25
	if theirs <= 0.0:
		return 1000.0 if mine > 0.0 else 1.0  # (the fork would divide by zero)
	return mine / theirs


## calculate_player_power_balance: the warships' health (UnitManager.calculate_power_balance).
func power_balance(other: Dictionary) -> float:
	var ships := _fighting(ai.own_ships())
	var enemy_ships := _fighting(_ships_of(str(other.id)))
	if not ships.is_empty() and enemy_ships.is_empty():
		return 1000.0
	if ships.is_empty() and not enemy_ships.is_empty():
		return 10e-7
	if ships.is_empty():
		return 1.0
	var hp := 0.0
	var enemy_hp := 0.0
	for s in ships:
		hp += float(s.get("health", 0))
	for s in enemy_ships:
		enemy_hp += float(s.get("health", 0))
	if enemy_hp <= 0.0:
		return 1000.0
	return (hp / enemy_hp) * (float(ships.size()) / enemy_ships.size())


## calculate_player_terrain_balance: land of the settlements times the islands' ratio.
func terrain_balance(other: Dictionary) -> float:
	var terrains := []
	var counts := []
	for id in [str(ai.player.id), str(other.id)]:
		var t := 0
		for st in _settlements_of(id):
			t += st.area.size()
		terrains.append(t)
		counts.append(_islands_of(id).size())
	if counts[0] > 0 and counts[1] == 0:
		return 1000.0
	if counts[0] == 0 and counts[1] > 0:
		return 10e-7
	if counts[0] == 0:
		return 1.0
	return (float(terrains[0]) / float(terrains[1])) * (float(counts[0]) / float(counts[1]))


## calculate_player_balance: each trimmed to [0.1, 10] and mapped to [-10, 10].
func balance(other: Dictionary) -> Dictionary:
	var out := {"wealth": wealth_balance(other), "power": power_balance(other), "terrain": terrain_balance(other)}
	for k in out:
		out[k] = _map_balance(clampf(out[k], 0.1, 10.0), 10.0, 10.0)
	return out


static func _map_balance(value: float, n: float, m: float) -> float:
	if value < 1.0:
		value = 1.0 / value
		m *= -1
	return ((value - 1.0) / (n - 1.0)) * m


# --- StrategyManager.handle_strategy ------------------------------------------------------

func tick() -> void:
	var idle := idle_ships()
	if ai.difficulty.guards_home() and ai.navy_planner.at_war():
		idle = _without_home_guard(idle)
	var me: String = str(ai.player.id)
	var best = null  # [score, condition, outcome]
	for other in ai.sim.players:
		if str(other.id) == me:
			continue
		for c in CONDITION_ORDER:
			if not CONDITIONS[profile].has(c):
				continue
			if ai.combat_manager.locks.has(_identifier(c, other)):
				continue  # being resolved by a mission
			var outcome = _check(c, other)
			if outcome == null:
				continue
			var score: float = float(CONDITIONS[profile][c]) * 1.0  # * certainty (always 1.0)
			if outcome.type == WAIT:
				score *= 0.99  # after an attack that can start now
			if best == null or score > best[0]:
				best = [score, c, outcome]
	if best == null or best[2].type == WAIT:
		return
	var mission = _request_strategy(best[2].type, best[2].strategy, best[2].player, idle)
	if mission != null:
		ai.combat_manager.start_mission(mission, _identifier(best[1], best[2].player))  # lockable: all


## Standard and Hard at war keep one warship out of the attack missions (the port's: the
## fork sends them all): the one nearest the first warehouse stays to guard the trade ships.
func _without_home_guard(idle: Array) -> Array:
	if idle.is_empty() or ai.settlement_managers.is_empty():
		return idle
	var w = ai.settlement_managers[0].warehouse()
	if w == null:
		return idle
	var home := Vector2(w.origin)
	var keep = idle[0]
	for s in idle:
		if ai.sim.combat.pos(s).distance_to(home) < ai.sim.combat.pos(keep).distance_to(home):
			keep = s
	return idle.filter(func(s): return not is_same(s, keep))


## Condition.get_identifier: its class and the player.
static func _identifier(c: String, other: Dictionary) -> String:
	return "%s%s" % [c, str(other.id)]


## The conditions: Hostile (at war and it has ships), SharingSettlement (an island in
## common), Neutral, Allied.
func _check(c: String, other: Dictionary):
	var me: String = str(ai.player.id)
	var id := str(other.id)
	match c:
		"hostile":
			if ai.sim.are_enemies(me, id) and not _ships_of(id).is_empty():
				if ai.combat_manager.resting(id) or _prey_of(id).is_empty():
					return {"type": WAIT}
				return {"type": "offensive", "strategy": "hostile_player", "player": other}
		"sharing_settlement":
			if ai.combat_manager.resting(id):
				return null
			var mine := _islands_of(me)
			for i in _islands_of(id):
				if mine.has(i):
					return {"type": "offensive", "strategy": "player_shares_island", "player": other}
		"neutral":
			if ai.sim.are_neutral(me, id):
				return {"type": "diplomatic", "strategy": "neutral_player", "player": other}
		"allied":
			if ai.sim.are_allies(me, id):
				return {"type": "diplomatic", "strategy": "allied_player", "player": other}
	return null


## BehaviorManager.request_strategy: the behaviours of that type which have the strategy,
## weight times certainty, one at random (get_best_behavior).
func _request_strategy(type: String, strategy: String, other: Dictionary, idle: Array):
	var options := []
	for e in STRATEGIES[profile].get(type, []):
		var b: String = e[0]
		if not _has(b, strategy):
			continue
		options.append([b, float(e[1]) * _certainty(b, strategy, other, idle)])
	var sum := 0.0
	for o in options:
		sum += o[1]
	if absf(sum) < 1e-7:
		return null
	var value := rng.randf() * sum
	var total := 0.0
	for o in options:
		if total + o[1] > value:
			return _perform(o[0], strategy, other, idle)
		total += o[1]
	return null


static func _has(behaviour: String, strategy: String) -> bool:
	match behaviour:
		"regular":
			return strategy in ["hostile_player", "player_shares_island", "neutral_player"]
		"aggressive":
			return strategy == "neutral_player"
		"evil", "good", "neutral":
			return strategy in ["hostile_player", "neutral_player", "allied_player"]
	return false


func _certainty(behaviour: String, strategy: String, other: Dictionary, idle: Array) -> float:
	match behaviour:
		"regular":
			if strategy == "player_shares_island":
				return 0.0 if idle.size() < MINIMAL_FLEET_SIZE else 1.0
			if strategy == "hostile_player":
				return 0.0 if _prey_of(str(other.id)).is_empty() or idle.size() < MINIMAL_FLEET_SIZE else 1.0
		"aggressive":  # _certainty_neutral_player
			return 1.0 if idle.size() >= MINIMAL_FLEET_SIZE or not ai.boat_builders().is_empty() else 0.0
		"evil":
			if strategy == "hostile_player":
				return 1.0 if not idle.is_empty() else 0.0  # _certainty_has_fleet
			if strategy == "neutral_player":
				return 1.0 if not ai.boat_builders().is_empty() else 0.0
	return 1.0


## The behaviour's strategy; a mission to start, or null.
func _perform(behaviour: String, strategy: String, other: Dictionary, idle: Array):
	var me: String = str(ai.player.id)
	var cm = ai.combat_manager
	var theirs := _settlements_of(str(other.id))
	if not ai.difficulty.starts_wars() and (behaviour == "aggressive" or strategy == "player_shares_island"):
		return null  # Easy and Very easy never start a war (they fight back when attacked)
	match behaviour:
		"regular":
			if strategy == "player_shares_island":  # a surprise attack on its first warehouse
				if theirs.is_empty():
					return null
				return cm.surprise_attack(idle, cm.warehouse_point(theirs[0]), 13.0, cm.ship_pos(idle[0]), 0.0, str(other.id))
			if strategy == "hostile_player":  # chase its first ship
				return cm.chase(idle, _prey_of(str(other.id))[0])
		"aggressive":  # neutral_player: a surprise attack, or simply war
			var mine := _settlements_of(me)
			if theirs.is_empty() or mine.is_empty():
				return null
			if not idle.is_empty():
				return cm.surprise_attack(idle, cm.warehouse_point(theirs[0]), 10.0, cm.warehouse_point(mine[0]), 15.0, str(other.id))
			ai.sim.set_diplomacy(me, str(other.id), "enemy")
		_:
			_handle_diplomacy(behaviour, strategy, other)
	return null


## BehaviorDiplomatic.handle_diplomacy: the relationship score from the balance, then an
## action with the chance of its parabola (wait mostly).
func _handle_diplomacy(behaviour: String, strategy: String, other: Dictionary) -> void:
	var b := balance(other)
	var weights: Dictionary = SETTINGS[behaviour].weights
	var score := 0.0
	for k in weights:
		score += float(b[k]) * float(weights[k])
	var params: Dictionary = SETTINGS[behaviour][strategy]
	var actions := []  # [state, chance], in the fork's order: enemy, ally, neutral
	if params.has("enemy") and ai.difficulty.starts_wars():
		actions.append(["enemy", _parabola(-10.0, params.enemy[0], params.enemy[1], score)])
	if params.has("ally"):
		actions.append(["ally", _parabola(10.0, params.ally[0], params.ally[1], score)])
	if params.has("neutral"):
		actions.append(["neutral", _parabola(params.neutral[0], params.neutral[1], params.neutral[2], score)])
	var most := 0.0
	for a in actions:
		most = maxf(most, a[1])
	if rng.randf() * UPPER_BOUNDARY >= most:
		return  # wait
	var sum := 0.0
	for a in actions:
		sum += a[1]
	var value := rng.randf() * sum
	var counter := 0.0
	for a in actions:  # _choose_random_from_tuple
		if a[1] + counter >= value:
			ai.sim.set_diplomacy(str(ai.player.id), str(other.id), a[0])
			return
		counter += a[1]


## _get_quadratic_function: an upside-down parabola with its top (peek) at mid and its
## roots at root and the mirrored point, 0 outside.
static func _parabola(mid: float, root: float, peek: float, x: float) -> float:
	var d := x - mid
	return maxf(0.0, (1.0 - d * d / pow(absf(mid - root), 2)) * peek)
