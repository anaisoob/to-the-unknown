"""The fork's half of the proof (see README.md): the world of one saved game of the port is
built up in the fork, headless and without FIFE (as its game tests), then the AI of the
fork works out the same things. No tick runs.

    cd <the fork>; .venv-container/bin/python .../fork.py SAVE.json OUT.json
"""
import json
import os
import sys

UH = os.getcwd()
sys.path.insert(0, UH)
from tests import conftest  # noqa: E402

conftest._setup_fife_dummy()
import horizons.globals  # noqa: E402
import horizons.main  # noqa: E402
import horizons.world  # noqa: E402,F401

horizons.globals.db = horizons.main._create_main_db()
from horizons.ai.aiplayer.building import AbstractBuilding  # noqa: E402
from horizons.ai.aiplayer.building.farm import FarmEvaluator  # noqa: E402
from horizons.ai.aiplayer.buildingevaluator import BuildingEvaluator  # noqa: E402
from horizons.ai.aiplayer.constants import BUILDING_PURPOSE as BP  # noqa: E402
from horizons.ai.aiplayer.landmanager import LandManager  # noqa: E402
from horizons.ai.aiplayer.personality.default import DefaultPersonality  # noqa: E402
from horizons.ai.aiplayer.personalitymanager import PersonalityManager  # noqa: E402
from horizons.ai.aiplayer.settlementmanager import SettlementManager  # noqa: E402
from horizons.ai.aiplayer.villagebuilder import VillageBuilder  # noqa: E402
from horizons.component.storagecomponent import StorageComponent  # noqa: E402
from horizons.constants import BUILDINGS, RES  # noqa: E402
from horizons.entities import Entities  # noqa: E402
from horizons.scheduler import Scheduler  # noqa: E402
from horizons.util.color import Color  # noqa: E402
from horizons.util.difficultysettings import DifficultySettings  # noqa: E402
from horizons.util.random_map import generate_random_map  # noqa: E402
from horizons.util.startgameoptions import StartGameOptions  # noqa: E402
from horizons.world.settlement import Settlement  # noqa: E402
from tests.game import SPTestSession  # noqa: E402

save = json.load(open(sys.argv[1]))
WORLD = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../gen/world.json')))
BID = {k: int(d['bid']) for k, d in WORLD['buildings'].items() if 'bid' in d}
RAW = {'claypit': RES.RAW_CLAY, 'mine': RES.RAW_IRON, 'stonepit': RES.STONE_DEPOSIT}
CHAINS = [4, 5, 3, 27, 7, 6, 32, 29, 40]
PURPOSE = {'none': BP.NONE, 'reserved': BP.RESERVED, 'road': BP.ROAD, 'tree': BP.TREE, 'storage': BP.STORAGE,
	'warehouse': BP.WAREHOUSE, 'main_square': BP.MAIN_SQUARE, 'residence': BP.RESIDENCE, 'pavilion': BP.PAVILION,
	'village_school': BP.VILLAGE_SCHOOL, 'tavern': BP.TAVERN, 'fire_station': BP.FIRE_STATION, 'doctor': BP.DOCTOR}
PNAME = {v: k for k, v in PURPOSE.items()}


def purpose(name):
	return PURPOSE[name] if name in PURPOSE else BP.building_to_purpose[BID[name]]


# no random choices: the default personality, the first of a list
PersonalityManager.available_personalities[:] = [DefaultPersonality]
DefaultPersonality.AbstractFisher.max_options = 10 ** 6
# the farm's alignment counts the production plan too (the fork leaves it out by a mistake,
# see get_positive_alignment in ../ai.tsv; the port's choice)
if os.environ.get('FARM_PLAN', '1') == '1':
	from horizons.ai.aiplayer.building.farm import FarmOptionCache
	_positive = FarmOptionCache.get_positive_alignment

	def positive(self):
		if self._positive_alignment is None:
			result = set(_positive(self))
			result.update(c for c, (p, _) in self.settlement_manager.production_builder.plan.items() if p != BP.NONE)
			self._positive_alignment = result
		return self._positive_alignment
	FarmOptionCache.get_positive_alignment = positive


def make_session():
	name = save['map']
	if name.startswith('random:'):
		_, seed, size, water, biggest, preferred, deviation = name.split(':')
		seed = int(seed) if seed.lstrip('-').isdigit() else seed
		game = generate_random_map(seed, *(int(n) for n in (size, water, biggest, preferred, deviation)))
	else:
		game = os.path.join('content/maps', name + '.sqlite')
	players = []
	for i, p in enumerate(save['sim']['players']):
		players.append({'id': i + 1, 'name': p['id'], 'color': Color.get(i + 1), 'local': not p['ai'], 'ai': p['ai'],
			'difficulty': DifficultySettings.EASY_LEVEL if p['ai'] else DifficultySettings.DEFAULT_LEVEL})
	s = SPTestSession(rng_seed=1)
	s.savegame, s.started_from_map = game, True
	options = StartGameOptions.create_game_test(game, players)
	options.is_map = True
	super(SPTestSession, s).load(options)
	s.random.sample = lambda items, k: list(items)[:k]
	return s


def build_world(s):
	world = s.world
	players = {p['id']: world.players[i] for i, p in enumerate(save['sim']['players'])}
	for p in save['sim']['players']:
		players[p['id']].settler_level = int(p['settler_level'])
		inv = players[p['id']].get_component(StorageComponent).inventory
		inv.alter(RES.GOLD, int(p['gold']) - inv[RES.GOLD])
	by_id = {}
	tile_island = {c: i for i in world.islands for c in i.ground_map}
	owner_of = {}
	for e in save['sim']['settlements']:
		island = tile_island[tuple(e['cell'])]
		st = Settlement(s, players[e['owner']])
		st.initialize()
		island.settlements.append(st)
		a = e['area']
		for i in range(0, len(a) - 1, 2):
			c = (int(a[i]), int(a[i + 1]))
			if c not in island.ground_map:
				continue
			tile = island.ground_map[c]
			tile.settlement = st
			st.ground_map[c] = tile
			owner_of[c] = st
		st.init_buildability_cache(island.terrain_cache)
		flat = island.terrain_cache._land
		island.available_flat_land -= sum(1 for c in st.ground_map if c in flat)
		island.available_land_cache.remove_area(list(st.ground_map))
		by_id[int(e['id'])] = st

	def place(bid, origin, rot, data, owner, island, level=None):
		cls = Entities.buildings[bid]
		kw = dict(data)
		if level is not None:
			kw['level'] = level
		b = cls(session=s, x=origin[0], y=origin[1], rotation=rot, island=island, action_set_id=None, instance=None,
			owner=owner, **kw)
		if level is not None:
			b.level = level
		b.initialize(**data)
		island.add_building(b, owner)
		return b

	for o in save['objects']:
		kind = o['kind']
		if kind in ('ambient', 'ruin', 'rubble') or kind not in BID:
			continue
		origin = tuple(int(n) for n in o['origin'])
		inv = {int(r): int(n) for r, n in o.get('sim', {}).get('inv', {}).items()}
		if kind == 'fishdeposit':
			b = place(BID[kind], origin, int(o['rot']), {}, None, world)
			b.last_usage_tick = int(o['sim'].get('last_usage_tick', -1000000)) - TICK
			continue
		island = tile_island[origin]
		if kind.endswith('deposit') or kind == 'mountain' or kind == 'tree':
			b = place(BID[kind], origin, int(o['rot']), {} if kind == 'tree' else {'inventory': inv}, None, island)
			st = next((owner_of[p.to_tuple()] for p in b.position if p.to_tuple() in owner_of), None)
			b.settlement = st
			if st is not None:
				b.owner = st.owner
			if st is not None and b not in st.buildings:
				st.add_building(b)
			continue
		st = next(owner_of[c] for c in [origin] if c in owner_of)
		data = {}
		if kind in RAW:
			data = {'inventory': {RAW[kind]: inv.get(RAW[kind], 0)}, 'deposit_class': BID[WORLD['buildings'][kind]['mine_for']]}
		level = int(o['sim'].get('level', 0)) if kind == 'tent' else None
		b = place(BID[kind], origin, int(o['rot']), data, st.owner, island, level)
		if kind == 'warehouse':
			st.warehouse = b
		if kind == 'fisherman':
			share = UTIL.get(origin, 0.0)
			b.get_non_paused_utilization = lambda share=share: share
	for r in save['roads']:
		c = (int(r[0]), int(r[1]))
		if c in tile_island:
			place(BUILDINGS.TRAIL, c, 45, {}, owner_of[c].owner if c in owner_of else None, tile_island[c])
	world.init_fish_indexer()
	for e in save['sim']['settlements']:
		inv = by_id[int(e['id'])].get_component(StorageComponent).inventory
		for r, n in e['inventory'].items():
			inv.alter(int(r), int(n) - inv[int(r)])
	return players, by_id, tile_island


def xy(it):
	return sorted([c[0], c[1]] for c in it)


def land_manager(player, island, e, st):
	lm = LandManager.__new__(LandManager)
	from horizons.util.worldobject import WorldObject
	WorldObject.__init__(lm)
	lm._LandManager__init(island, player, e['feeder'])
	lm.settlement = st
	lm.production = {tuple(c): island.ground_map[tuple(c)] for c in e['production']}
	lm.village = {tuple(c): island.ground_map[tuple(c)] for c in e['village']}
	lm.roads = {tuple(c) for c in e['roads']}
	return lm


def settlement_manager(player, e, lm):
	"""A settlement manager with the plans of the save."""
	st = lm.settlement
	saved = VillageBuilder._create_plan
	VillageBuilder._create_plan = lambda self: None
	VillageBuilder.num_sections = VillageBuilder.current_section = 0
	sm = SettlementManager(player, lm)
	VillageBuilder._create_plan = saved
	for x, y, p, section, seq in e['village']['plan']:
		sm.village_builder.plan[(x, y)] = (purpose(p), (section, seq))
	pb = sm.production_builder
	pb.plan = dict.fromkeys(lm.production, (BP.NONE, None))
	for x, y, p in e['production']['plan']:
		pb.plan[(x, y)] = (purpose(p), None)
	pb._init_buildability_cache()
	pb._init_simple_collector_area_cache()
	pb._init_road_connectivity_cache()
	pb._refresh_unused_fields()
	pb.collector_buildings, pb.production_buildings = [], []
	player._settlement_manager_by_settlement_id[st.worldid] = sm
	player.settlement_managers.append(sm)
	for b in st.buildings:
		sm.add_building(b)
	return sm


KINDS = {'lumberjack': 4, 'fisherman': 5, 'claypit': 21, 'brickyard': 7, 'weaver': 3, 'distillery': 22, 'tobacconist': 32,
	'mine': 25, 'stonepit': None, 'charcoalburner': 23, 'smeltery': 26, 'toolmaker': 6, 'cannonfoundry': 40,
	'stonemason': None, 'saltponds': 29, 'signalfire': None, 'boatbuilder': None, 'woodentower': None}


def settlement_out(sm, island_index):
	pb, lm = sm.production_builder, sm.land_manager
	s = {'island': island_index[lm.island], 'feeder': lm.feeder_island}
	s['coast'] = xy(lm.coastline)
	s['collector_area'] = xy(pb.get_collector_area())
	s['squares'] = list(pb.count_available_squares(3))
	s['nodes'] = sorted([x, y, v] for (x, y), v in pb.get_path_nodes().items())
	s['options'], s['roads'] = {}, {}
	for kind, res in KINDS.items():
		ab = AbstractBuilding.buildings[BID[kind]]
		evs = ab.get_evaluators(sm, res)
		s['options'][kind] = sorted([*e.builder.coords, 0 if kind == 'mine' else e.builder.orientation, e.value] for e in evs)
		if evs and evs[0].need_collector_connection:
			evs.sort(key=lambda e: (-round(e.value, 8), e.builder.coords, e.builder.orientation if kind != 'mine' else 0))
			s['roads'][kind] = []
			for e in evs[:12]:
				path = pb._get_road_to_builder(e.builder)
				s['roads'][kind].append([*e.builder.coords, 0 if kind == 'mine' else e.builder.orientation, None if path is None else [list(c) for c in path]])
	farm = AbstractBuilding.buildings[BUILDINGS.FARM]
	cache = farm._get_option_cache(sm)
	s['farm_raw'] = sorted([n, x, y, r] for n, (x, y), r in cache.raw_options)
	s['farm_spots'] = xy(cache.farm_spots_set)
	s['field_spots'] = xy(cache.field_spots_set)
	s['road_spots'] = xy(cache.road_spots_set)
	out = []
	positive = cache.get_positive_alignment()
	configs = [(0, -1), (0, 3), (-1, 0), (3, 0)]
	for _, (x, y), r in cache.raw_options:
		e = FarmEvaluator.create(pb, x, y, *configs[r], cache.max_fields, BP.POTATO_FIELD, cache.field_spots_set,
			cache.road_spots_set, positive)
		if e is not None:
			out.append([x, y, r, e.value])
	s['farm_evaluators'] = sorted(out)
	s['unused'] = {k: xy(pb.unused_fields[BP.building_to_purpose[BID[k]]]) for k in ('potatofield', 'pasture', 'sugarfield', 'tobaccofield')}
	s['requirement'] = {str(r): sm.get_resource_production_requirement(r) for r in CHAINS}
	s['chain'] = {}
	for r in CHAINS:
		if lm.feeder_island:
			break
		chain = sm.production_chain[r]
		need = sm.get_resource_production_requirement(r) * sm.personality.production_level_multiplier
		chain.reserve(need, False)
		sm.resource_manager.refresh()
		got = chain.reserve(need, False)
		s['chain'][str(r)] = {'got': got, 'more': bool(chain.need_to_build_more_buildings(need)),
			'final': chain.get_final_production_level(), 'cost': cost(chain, need)}
	s['village'] = None
	if not lm.feeder_island:
		fresh = LandManager(lm.island, lm.owner, False)
		fresh.settlement = lm.settlement
		keep, sm.land_manager = sm.land_manager, fresh
		sm.production_builder = None
		vb = VillageBuilder.__new__(VillageBuilder)
		sm.production_builder = type('P', (), {'handle_new_area': lambda self: None, 'display': lambda self: None})()
		vb.__init__(sm)
		sm.land_manager, sm.production_builder = keep, pb
		s['village'] = {'plan': sorted(([x, y, PNAME[p], sec, seq] for (x, y), (p, (sec, seq)) in vb.plan.items()), key=lambda e: e[:2]),
			'sections': vb.num_sections, 'queue': [list(c) for c in vb.tent_queue],
			'assigned': {PNAME[p]: sorted([*c, xy(l)] for c, l in d.items()) for p, d in vb.special_building_assignments.items()},
			'left': xy(fresh.village)}
	return s


def cost(chain, need):
	return [o.get_expected_cost(need * 2.0) for o in chain.chain.options]


TICK = int(save['sim']['tick'])
port = json.load(open(sys.argv[3])) if len(sys.argv) > 3 else None
UTIL = {tuple(k): v for k, v in port['utilization']} if port else {}
session = make_session()
session.random.sample = lambda items, k: list(items)[:k]
players, by_id, tile_island = build_world(session)
world = session.world
keys = {min(i.ground_map): i for i in world.islands}
port_keys = [tuple(k) for k in port['island_keys']] if port else sorted(keys)
island_index = {keys[k]: n for n, k in enumerate(port_keys)}
out = {'tick': TICK, 'island_keys': [list(k) for k in port_keys], 'ais': [], 'bounds': [world.min_x, world.min_y, world.max_x, world.max_y]}
for e in save['ai']:
	player = players[e['player']]
	player.need_more_combat_ships = bool(e['need_more_combat_ships'])
	player.need_more_ships = bool(e['need_more_ships'])
	a = {'player': e['player'], 'islands': {}, 'settlements': []}
	for island, n in island_index.items():
		try:
			lm = LandManager(island, player, False)
		except (TypeError, ValueError):  # no free land at all (the fork never asks then)
			continue
		a['islands'][str(n)] = {'value': list(player.settlement_founder._evaluate_island(island)), 'village': xy(lm.village),
			'production': xy(lm.production), 'coast': xy(lm.coastline)}
	lms = {int(i['island']): land_manager(player, keys[port_keys[int(i['island'])]], i, by_id.get(int(i['settlement'])))
		for i in e['islands']}
	for t in e['settlements']:
		sm = settlement_manager(player, t, lms[int(t['island'])])
		a['settlements'].append(sm)
	a['settlements'] = [settlement_out(sm, island_index) for sm in a['settlements']]
	out['ais'].append(a)
json.dump(out, open(sys.argv[2], 'w'))
