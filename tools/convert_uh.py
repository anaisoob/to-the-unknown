#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Convert one To The Unknown (FIFE) map plus a few objects into data for the Godot proof.

Reads the UH checkout read-only: the map's ground table, game.sql (tile_set,
ground_class), tilesets.json / actionsets.json, the object yaml files (for the action
set weights) and the PNG files they list. Writes gen/atlas_N.png pages, their .import
files (mipmaps on) and gen/world.json.

All four view rotations are packed, so the camera can turn like in the FIFE version.

Usage: uv run --no-project --with pillow --with pyyaml python tools/convert_uh.py <uh checkout> [map]
"""

import hashlib
import json
import math
import os
import re
import shutil
import sqlite3
import sys
from pathlib import Path

import gui_variants  # tools/gui_variants.py
import opaque_masks  # tools/opaque_masks.py
import yaml
from PIL import Image

TOWER_RUNNING_COST = 25
TOWER_INACTIVE_COST = 5
FRIGATE_HOLD_LIMIT = 60  # the frigate's hold (ours; UH gives it the huker's)
FRIGATE_HOLD_SLOTS = 2
PAGE = 4096
HD_MARK = '@2x'
ROTATIONS = ('45', '135', '225', '315')
# name: yaml file; size, radius, costs, production, the sailor-tier action sets, ... come
# from the yaml file
BUILDINGS = {
	'warehouse': 'warehouse.yaml',
	'storagetent': 'storagetent.yaml',
	'lumberjack': 'lumberjackcamp.yaml',
	'tent': 'tent.yaml',
	'mainsquare': 'mainsquare.yaml',
	'fisherman': 'fishermanstent.yaml',
	'fishdeposit': 'fishdeposit.yaml',
	'pavilion': 'pavilion.yaml',
	'claydeposit': 'claydeposit.yaml',
	'mountain': 'mountain.yaml',
	'mine': 'mine.yaml',
	'charcoalburner': 'charcoalburning.yaml',
	'smeltery': 'smeltery.yaml',
	'toolmaker': 'toolmaker.yaml',
	'claypit': 'claypit.yaml',
	'brickyard': 'brickyard.yaml',
	'villageschool': 'villageschool.yaml',
	'farm': 'farm.yaml',
	'pasture': 'fields/pasture.yaml',
	'potatofield': 'fields/potatofield.yaml',
	'weaver': 'weaverstent.yaml',
	'signalfire': 'signalfire.yaml',
	'hunter': 'hunterstent.yaml',
	'boatbuilder': 'boatbuilder.yaml',
	'sugarfield': 'fields/sugarfield.yaml',
	'distillery': 'distillery.yaml',
	'saltponds': 'saltponds.yaml',
	'tobaccofield': 'fields/tobaccofield.yaml',
	'tobacconist': 'tobacconist.yaml',
	'tavern': 'tavern.yaml',
	'fireservice': 'fireservice.yaml',
	'herbary': 'fields/herbary.yaml',
	'doctor': 'doctor.yaml',
	'lookout': 'lookout.yaml',
	'butchery': 'butchery.yaml',
	'cattlerun': 'fields/cattlerun.yaml',
	'pigsty': 'fields/pigsty.yaml',
	'blender': 'blender.yaml',
	'spicefield': 'fields/spicefield.yaml',
	'stonedeposit': 'stonedeposit.yaml',
	'stonepit': 'stonepit.yaml',
	'stonemason': 'stonemason.yaml',
	'cornfield': 'fields/cornfield.yaml',
	'windmill': 'windmill.yaml',
	'bakery': 'bakery.yaml',
	'vineyard': 'fields/vineyard.yaml',
	'winery': 'winery.yaml',
	'cocoafield': 'fields/cocoafield.yaml',
	'alvearies': 'fields/alvearies.yaml',
	'pastryshop': 'pastryshop.yaml',
	'hopfield': 'fields/hopfield.yaml',
	'brewery': 'brewery.yaml',
	'ruin': 'ruinedtent.yaml',
	'rubble': 'rubble.yaml',
	'woodentower': 'woodentower.yaml',
	'cannonfoundry': 'cannonfoundry.yaml',
	'publicbath': 'publicbath.yaml',
}
# the storage tent is drawn with its HD re-render (see storagetent.yaml), not the old image
SET_OVERRIDE = {'storagetent': 'as_storagetent_modern0'}
# the fork's texts that say something wrong (the stone pit stands on a stone deposit)
# (the public bath has none)
TOOLTIP_FIX = {'stonepit': 'Gets stone from deposit.',
               'publicbath': 'Provides hygiene.'}
# tiers a need is added for, where the fork forgot one: (building, production line) -> tiers
# (the merchants live round a main square too, but its community was only listed up to citizens)
LEVEL_FIX = {('tent', 30): ['TIER.MERCHANTS']}
# the tier that unlocks a building, where the fork's yaml disagrees with its build menu
# (the brewery says pioneers, but its hops only grow from the citizens on: it moves to them)
TIER_FIX = {'brewery': 'TIER.CITIZENS'}
# --- the port's own additions (tools/extras; not in the fork) ---
EXTRAS = Path(__file__).resolve().parent / 'extras'
BUILDINGS['chickenrun'] = str(EXTRAS / 'chickenrun.yaml')  # an absolute path stays one when joined
EXTRA_RES = {'EGGS': 150, 'MEAT': 151, 'BREAD': 152}  # beside the RES constants and game.sql's resources
EXTRA_RESOURCES = {'150': {'name': 'eggs', 'tradeable': False, 'value': 2.0, 'inventory': True},
                   # the settlers' and citizens' own food (art/food-icons): worth more than food
                   '151': {'name': 'meat', 'tradeable': True, 'value': 5.0, 'inventory': True},
                   '152': {'name': 'bread', 'tradeable': True, 'value': 5.0, 'inventory': True}}
EXTRA_BUILDING_IDS = {'CHICKEN_RUN': 150}
EXTRA_ICONS = {'resources/32/150.png': 'eggs.png', 'resources/32/greyscale/150.png': 'eggs_grey.png',
               'resources/32/151.png': 'meat.png', 'resources/32/greyscale/151.png': 'meat_grey.png',
               'resources/32/152.png': 'bread.png', 'resources/32/greyscale/152.png': 'bread_grey.png',
               '150.png': 'chickenrun.png', '150_h.png': 'chickenrun_h.png',
               'greyscale/150.png': 'chickenrun_grey.png'}
# a_<angle>_<frame>.png, 12 a second, HD (art/chickenrun: rendered by its render_chickens.py)
EXTRA_FRAMES = {'as_chickenrun0': Path(__file__).resolve().parent.parent / 'art/chickenrun'}
# image sets drawn again here (art/<folder>/<set>/idle/<rotation>/0@2x.png, HD, still): the
# citizens' townhouses with uneven ground at their foot (art/citizen-townhouses, render.py)
REDRAWN = {'as_stonehouse1': 'citizen-townhouses', 'as_stonehouse4': 'citizen-townhouses',
           'as_chapel_bordertown0': 'citizens-church', 'as_cathedral_gnemegorl0': 'merchants-church',
           # the merchants' houses and public bath with ground that fades into the grass
           'as_estate0': 'merchant-estates', 'as_bath': 'publicbath',
           # the fork's tall white house (too modern for about 1700) is another one: a house of the
           # Canary Islands and the Spanish Caribbean
           'as_estate1': 'merchant-houses',
           # the citizens' houses whose windows read as holes: light windows, ground instead of paving
           'as_stonehouse2': 'citizen-house2', 'as_stonehouse5': 'citizen-house2',
           'as_stonehouse3': 'citizen-house3',
           # the doctor's house with a mortar on its banners, not the red cross of 1863
           'as_doctor0': 'doctor-sign',
           # the pioneers' house with the well, its ground on its tiles (the fork's stood 15 px too high)
           'as_hut2': 'pioneer-hut2'}
# image sets rendered again here with their animation (art/<folder>/<set>/idle/<rotation>/
# NNNN@2x.png, HD, a loop as long as the folder's tm_<ms>): the sailors' tents whose campfire
# burns in its pit in every view (art/sailor-tents, render_tents.py)
REDRAWN_ANIMATED = {'as_tent1': 'sailor-tents', 'as_tent4': 'sailor-tents', 'as_tent5': 'sailor-tents'}
# action sets rendered again here with the fork's frame names and times (art/<folder>/<set>/<action>/<angle>/):
# the cattle run, cows larger with longer legs and the grass lower (art/cattle-run)
RERENDERED = {'as_cattlerun0': 'cattle-run', 'as_decommissioned': 'status-icons'}  # the ZZZ: whitened and outlined
# new image sets beside the fork's, drawn here likewise: set -> (building, tier, art folder, the
# fork's set whose timing it takes, its weight at that tier: DEFAULT_WEIGHT is as likely as a
# set the fork's yaml gives no weight)
# the merchants' houses in other colours (art/merchant-houses/houses.py VARIANTS): house -> its
# image sets, which share its weight; a game saved before 0.4 gets them too (savegame.gd)
MERCHANT_COLOURS = {'as_estate1': ['as_estate7'], 'as_estate2': ['as_estate8', 'as_estate9'],
                    'as_estate3': ['as_estate10', 'as_estate11'], 'as_estate4': ['as_estate12', 'as_estate13'],
                    'as_estate5': ['as_estate14'], 'as_estate6': ['as_estate15']}
MERCHANT_WEIGHTS = {k: w for house, others in MERCHANT_COLOURS.items()
                    for k, w in zip([house, *others], (5, 5) if len(others) == 1 else (4, 3, 3))}
# the merchants' churches (art/merchants-church/churches.py): English, Dutch and Spanish, each in two
# colours, in the order an older game's churches take them; the Spanish a little rarer
MERCHANT_CHURCHES = {'as_cathedral_gnemegorl0': 4, 'as_church_dutch1': 4, 'as_church_spanish1': 3,
                     'as_church_english1': 4, 'as_church_dutch0': 4, 'as_church_spanish0': 3}
EXTRA_VARIANTS = {
	**{k: ('pavilion', 'TIER.MERCHANTS', 'merchants-church', 'as_cathedral_gnemegorl0', w)
	   for k, w in MERCHANT_CHURCHES.items() if k != 'as_cathedral_gnemegorl0'},
	'as_estate0_faithful': ('tent', 'TIER.MERCHANTS', 'merchant-estate0', 'as_estate0', 10),
	# more merchants' houses after merchants' homes of 1600-1730 (art/merchant-houses/houses.py):
	# German half-timbered, Dutch step and neck gables, English colonial brick, Quebec, in two or
	# three colours each
	**{k: ('tent', 'TIER.MERCHANTS', 'merchant-houses', 'as_estate0', w)
	   for k, w in MERCHANT_WEIGHTS.items() if k != 'as_estate1'},
	# the citizens' townhouses with clay roofs and other walls (art/citizen-townhouses/variants.py)
	**{f'as_stonehouse{i}': ('tent', 'TIER.CITIZENS', 'citizen-townhouses', like, 6)
	   for i, like in ((6, 'as_stonehouse1'), (7, 'as_stonehouse1'), (8, 'as_stonehouse4'),
	                   (9, 'as_stonehouse4'), (10, 'as_stonehouse4'),
	                   # with squared corner stones (quoins)
	                   (11, 'as_stonehouse1'), (12, 'as_stonehouse4'), (13, 'as_stonehouse1'),
	                   (14, 'as_stonehouse4'),
	                   # stone ground floor, timber-framed upper storey (art/citizen-townhouses/timbered.py)
	                   (15, 'as_stonehouse4'), (16, 'as_stonehouse4'), (17, 'as_stonehouse4'),
	                   (18, 'as_stonehouse1'))},
	# the settlers' half-timbered house, manthus's (its ground floor) with Janexx's thatch, half as
	# often as each of the others (art/settler-house3/render.py)
	'as_house3': ('tent', 'TIER.SETTLERS', 'settler-house3', 'as_house1', 5),
	# a small pioneers' hut made from Kaschte's as_hut1 (art/pioneer-huts/render.py)
	'as_hut3': ('tent', 'TIER.PIONEERS', 'pioneer-huts', 'as_hut1', 10),
	# the village school from the settlers on: a long half-timbered schoolhouse with a board roof
	# and bell cote behind the pioneers' school's yard (art/village-school/render.py)
	'as_school1': ('villageschool', 'TIER.SETTLERS', 'village-school', 'as_school0', 10),
}
# weights changed from the fork's yaml: (building, tier, set) -> weight; fewer blue roofs
WEIGHT_FIX = {('tent', 'TIER.CITIZENS', 'as_stonehouse3'): 5,
              ('tent', 'TIER.MERCHANTS', 'as_estate1'): MERCHANT_WEIGHTS['as_estate1'],
              ('pavilion', 'TIER.MERCHANTS', 'as_cathedral_gnemegorl0'): MERCHANT_CHURCHES['as_cathedral_gnemegorl0']}
# the goods' icons drawn anew (art/resource-icon-reconstructions: 64 px, selected/NNN@2x.png), shown
# in place of the fork's 32 px ones; a good without one keeps the fork's
HD_RESOURCE_ICONS = Path(__file__).resolve().parent.parent / 'art/resource-icon-reconstructions/selected'
# GUI pictures drawn anew at 2x (<path under content/gui>@2x.png), shown at the size of the fork's
# picture of the same path: the trade route window's controls, the HUD (top bar, minimap and its
# buttons) and the dialogs' buttons; a later folder replaces an earlier one's picture (hud-kaschte:
# buttons and top bar exported again from kaschte's vector originals; hud-originals: the minimap
# buttons' pictures rendered again from their Unknown Horizons models; cursors: the mouse cursors)
HD_GUI = [Path(__file__).resolve().parent.parent / 'art' / name
          for name in ('route-controls', 'hud-hd', 'hud-kaschte', 'hud-originals', 'cursors')]
# the build menu's icons drawn anew (art/buildmenu-icons: 92 px, icons/buildmenu/NNN@2x.png), shown
# in place of the fork's 46 px ones with the hover and greyscale versions made from them
HD_BUILDMENU_ICONS = Path(__file__).resolve().parent.parent / 'art/buildmenu-icons/icons/buildmenu'
# credits of the art made here, added to the fork's doc/LICENSE in gen/LICENSE.txt
ART_CREDITS = sorted((Path(__file__).resolve().parent.parent / 'art').glob('*/CREDITS.txt'))
# the farm: two eggs are one ton of food (as two potatoes)
EXTRA_FARM_LINE = {'levels': None, 'time': 1, 'consumes': {'150': 2}, 'produces': {'5': 1}}
# the citizens' own need (the fork gave them none: settlers' goods only): beer, from hop fields,
# the farm and the brewery, which nobody used; as the settlers' salt (90 s, happiness 4)
EXTRA_TENT_LINE = {'levels': [3, 4], 'time': 90, 'consumes': {'91': 1}, 'produces': {'14': 4}}
EXTRA_FARM_STORAGE = {'150': 6}
# more than one food: the settlers want meat (butchery: pigs or cattle) beside their food, the
# citizens bread too (corn field, windmill, bakery); before, the butchery and the bakery made
# food like the fisher, so nobody needed them. One a house every two minutes, happiness 4.
MEAT, BREAD = '151', '152'
EXTRA_TENT_FOOD = [{'levels': [2, 3, 4], 'time': 120, 'consumes': {MEAT: 1}, 'produces': {'14': 4}},
                   {'levels': [3, 4], 'time': 120, 'consumes': {BREAD: 1}, 'produces': {'14': 4}}]
# the tobacconist makes one tobacco of one leaf (the fork: of two): a tobacco field then keeps
# six houses in tobacco instead of three, about as a hop field keeps them in beer and a corn
# field in bread; with two, the tobacco alone took more land than the village
TOBACCONIST_LINE = {'consumes': {'31': 1}}
# the doctor works all the time, not only in a plague: people come for medicine, a medical
# herb every two minutes; while it has herbs the black death breaks out rarely in the houses
# it reaches (scripts/disasters.gd)
DOCTOR_VISITS_LINE = {'levels': None, 'time': 120, 'consumes': {'38': 1}, 'produces': {}}
# the chapel burns the candles the pastry shop makes beside its confectionery (in the fork
# nobody used them): fetched by a carrier, one every two minutes; from the merchants on a pavilion
# without candles gives half its faith (scripts/sim.gd CANDLES_FROM)
CHAPEL_CANDLES_LINE = {'levels': None, 'time': 120, 'consumes': {'56': 1}, 'produces': {}}
# the pastry shop's honeycomb line (one honeycomb every 15 s: 2 sugar and a candle) is two, each
# to be paused alone (sugar also comes from the farm's sugar cane): each takes what one alvearies
# field gives (a honeycomb every 30 s), so both together use the honeycombs as the fork's line did.
# The candle line comes last: a saved game's lines stay at their places.
PASTRY_SUGAR_LINE = {'levels': None, 'time': 30, 'consumes': {'60': 1}, 'produces': {'18': 2}}
PASTRY_CANDLES_LINE = {'levels': None, 'time': 30, 'consumes': {'60': 1}, 'produces': {'56': 1}}
FOOD_MAKERS = {'butchery': (MEAT, 2, 'Needs pigs or cattle. Produces meat.'),  # kind: good, a batch, tooltip
               'bakery': (BREAD, 2, 'Consumes flour. Produces bread.')}

# Units shown with other figures than UH gives them: UH's doctor's and fire service's helper
# borrows the lumberjack with a log on his shoulder; the carrier walks there empty-handed and
# comes back with a crate (until each gets a figure of his own).
UNIT_SETS = {'DisasterRecoveryCollector': {'as_carrier0': 10}}

UNITS = ('collectors/storagecollector.yaml', 'collectors/lumberjackcollector.yaml',
         'collectors/buildingcollector.yaml',
         'collectors/settlercollector.yaml', 'collectors/fieldcollector.yaml', 'collectors/hunter.yaml',
         'collectors/disasterpreventioncollector.yaml',  # the DisasterRecoveryCollector
         'ships/fisher.yaml', 'animals/deer.yaml', 'animals/rabbit.yaml', 'animals/fox.yaml')
ICONS = (1, 3, 4, 5, 6, 7, 14)  # top bar: gold, textile, boards, food, tools, bricks; happiness
GUI_ICONS = {
	'inhabitants': 'content/gui/icons/widgets/cityinfo/inhabitants.png',
	'demolish': 'content/gui/icons/widgets/minimap/tear.png',
	'minimap_warehouse': 'content/gui/icons/minimap/warehouse.png',
	'minimap_ship': 'content/gui/icons/minimap/ship_neutral.png',
	'minimap_pirate': 'content/gui/icons/minimap/pirate.png',
}
# horizons/world/status.py: the icon of each status
STATUS_ICONS = {
	'unhappy': 'as_attention_please',         # SettlerUnhappyStatus
	'no_main_square': 'as_mainsquare_access',  # SettlerNotConnectedStatus
	'full': 'as_inventory_full',              # InventoryFullStatus
	'low_productivity': 'as_attention_please',  # ProductivityLowStatus
	'decommissioned': 'as_decommissioned',    # DecommissionedStatus
	'on_fire': 'as_on_fire',                  # FireStatusIcon
	'black_death': 'as_pestilence',           # BlackDeathStatusIcon
}
MESSAGES = ('NEW_WORLD', 'SETTLER_LEVEL_UP', 'SETTLERS_MOVED_OUT', 'NO_MAIN_SQUARE_IN_RANGE',
            'MAX_TIER_REACHED', 'QUICKSAVE', 'NEED_MORE_RES', 'MOVE_INVALID_LOCATION',
            'FIELD_NEEDS_FARM', 'MINE_EMPTY', 'WAREHOUSE_NOT_TEARABLE', 'DRAG_ROADS_HINT',
            'AUTOSAVE', 'SAVED_GAME', 'NEW_SHIP', 'BUILDING_ON_FIRE',
            'BUILDING_INFECTED_BY_BLACK_DEATH', 'SHIP_ATTACKED', 'BUILDING_SHELLED',
            'BUILDING_SHOT_DOWN', 'WAREHOUSE_SILENCED', 'NEW_SETTLEMENT', 'MOVE_OUTSIDE_OF_WORLD',
            'ROUTE_DISABLED', 'CHAT', 'DIPLOMACY_STATUS_ALLY_ENEMY', 'DIPLOMACY_STATUS_ALLY_NEUTRAL',
            'DIPLOMACY_STATUS_ENEMY_ALLY', 'DIPLOMACY_STATUS_ENEMY_NEUTRAL', 'DIPLOMACY_STATUS_NEUTRAL_ALLY',
            'DIPLOMACY_STATUS_NEUTRAL_ENEMY', 'YOU_HAVE_WON', 'YOU_LOST')
TIERS = ('TIER.SAILORS', 'TIER.PIONEERS', 'TIER.SETTLERS', 'TIER.CITIZENS',
         'TIER.MERCHANTS')  # the fork's TIER.CURRENT_MAX (0..4); aristocrats are not playable there
# nature objects: name -> (yaml file, action used on a new map)
NATURE = {
	'tree': ('tree.yaml', ('idle_full', 'work')),  # grown, growing
	'ambient': ('ambient.yaml', ('idle',)),
}
ROAD_SET = 'as_trail'
LITTER_SET = 'as_forest_litter0'
DEFAULT_WEIGHT = 10   # UH ACTION_SETS.DEFAULT_WEIGHT
WATER_TILE = 10       # UH draws the open sea as 10x10 tile images
MAP_PADDING = 10      # UH MAP.PADDING
MAP_BORDER = 30       # UH MAP.BORDER


def read_sql(path):
	"""Rows of the two small tables we need from game.sql (plain INSERT lines)."""
	tile_sets, classes = {}, {}
	for line in path.read_text().splitlines():
		m = re.match(r'INSERT INTO "tile_set" VALUES\((\d+), \'([^\']+)\'\);', line)
		if m:
			tile_sets.setdefault(int(m[1]), []).append(m[2])
		m = re.match(r'INSERT INTO "ground_class" VALUES\((\d+), \'([^\']+)\'\);', line)
		if m:
			classes.setdefault(int(m[1]), []).append(m[2])
	return tile_sets, classes


def habitat_set(x, y, coast, rotation):
	"""Same as horizons/world/grass.py: coordinate-stable HD grass variants."""
	index = (x % 12) * 12 + y % 12
	return f'ts_habitatcoast{index}_r{rotation}' if coast else f'ts_habitat{index}'


def yaml_action_sets(path):
	"""{action set: weight} of an object, None weights become UH's default."""
	data = yaml.safe_load(path.read_text())
	sets = next(iter(data['actionsets'].values()))
	return {name: DEFAULT_WEIGHT if w is None else w for name, w in sets.items()}


def read_constants(path, cls):
	"""NAME -> value of the plain `NAME = 123` lines of one class in horizons/constants.py."""
	values, inside = {}, False
	for line in path.read_text().splitlines():
		if line.startswith('class '):
			inside = line.startswith(f'class {cls}:')
		elif inside:
			m = re.match(r'\s+([A-Z_0-9]+)\s*=\s*(\d+)', line)
			if m:
				values[m[1]] = int(m[2])
	return values


def ids(mapping, consts, prefix):
	"""{'RES.BOARDS': 4} style keys to ids."""
	return {str(consts[k.removeprefix(prefix)]): v for k, v in (mapping or {}).items()}


def components(data):
	return {k: v for c in data.get('components', []) if isinstance(c, dict) for k, v in c.items()}


def menu_per_class(objects, building_ids, kind_of):
	"""build_menu_per_type.yaml: the other order of the build menu, a tab per class."""
	text = (objects / 'gui_buildmenu/build_menu_per_type.yaml').read_text()
	for name in ('WOODEN_TOWER', 'CANNON_FOUNDRY'): # the port's choice, as in the menu per tier
		text = re.sub(r'#(\s*- BUILDINGS\.%s)\b.*' % name, r'\1', text)
	tabs = []
	for tab, tabdata in sorted(yaml.safe_load(text).items()):
		if tab == 'meta':
			continue
		entry = {'icon': '', 'headline': '', 'help': '', 'rows': []}
		for item in tabdata:
			if isinstance(item, dict):
				for key, value in item.items():
					key = {'helptext': 'help'}.get(key, key)
					entry[key] = value if key == 'icon' else display_name(value)
			elif isinstance(item, list):
				row = {'label': '', 'kinds': [], 'ids': []}
				for e in item:
					if isinstance(e, str) and e.startswith('BUILDINGS.'):
						bid = building_ids[e.removeprefix('BUILDINGS.')]
						if bid in kind_of:
							row['kinds'].append(kind_of[bid])
							row['ids'].append(bid)
					elif isinstance(e, str):
						row['label'] = display_name(e)
				entry['rows'].append(row)
		entry['help'] = entry['help'] or entry['headline']
		if any(row['kinds'] for row in entry['rows']):
			tabs.append(entry)
	fields = next(t for t in tabs if t['icon'].endswith('fields'))
	fields['rows'].append({'label': 'Animals', 'kinds': ['chickenrun'], 'ids': [150]})
	for t in tabs:
		animals_row(t)
		only_offered(t)
	return tabs


# the fields with animals (the fork has them among the "Fields"): a row "Animals" of their own
# in each tab that holds one, after its fields; their tooltips say they need a farm
ANIMAL_FIELDS = ('pasture', 'chickenrun', 'cattlerun', 'pigsty')


def animals_row(tab):
	kinds, ids, emptied = [], [], []
	for row in tab['rows']:
		if row['kinds'] and all(k in ANIMAL_FIELDS for k in row['kinds']):
			emptied.append(row)
		keep = [i for i, k in enumerate(row['kinds']) if k not in ANIMAL_FIELDS]
		for i, k in enumerate(row['kinds']):
			if k in ANIMAL_FIELDS and k not in kinds:
				kinds.append(k)
				ids.append(row['ids'][i])
		row['ids'] = [row['ids'][i] for i in keep]
		row['kinds'] = [row['kinds'][i] for i in keep]
	tab['rows'] = [row for row in tab['rows'] if not any(row is e for e in emptied)]  # (empty ones stay)
	if kinds:  # after the last row of fields (else last)
		fields = [i for i, row in enumerate(tab['rows']) if row.get('label') == 'Fields']
		at = fields[-1] + 1 if fields else len(tab['rows'])
		tab['rows'].insert(at, {'label': 'Animals', 'kinds': kinds, 'ids': ids})


# buildings of no use so far, left out of the build menu and the farm's related buildings until
# their goods are: nobody takes condiments or confectionery (the user's choice, 2026-12-31). They
# stay in the game's data, so those of older saves work on.
NOT_OFFERED = ('spicefield', 'blender', 'cocoafield')


def only_offered(tab):
	for row in tab['rows']:
		keep = [i for i, k in enumerate(row['kinds']) if k not in NOT_OFFERED]
		if 'ids' in row:
			row['ids'] = [row['ids'][i] for i in keep]
		row['kinds'] = [row['kinds'][i] for i in keep]
	rows = tab['rows'][:1]
	for row in tab['rows'][1:]:  # a row that went on the one above moves up where there is room now
		last = rows[-1]
		if row['kinds'] and last['kinds'] and row['label'] == last['label'] and len(last['kinds']) + len(row['kinds']) <= 4:
			last['kinds'] += row['kinds']
			last['ids'] += row['ids']
		else:
			rows.append(row)
	tab['rows'] = rows


def display_name(name, tier=0):
	"""'_ Tent' or {TIER.SAILORS: '_ Tent', ...} -> 'Tent'."""
	if isinstance(name, dict):
		name = name.get(TIERS[tier], next(iter(name.values())))
	return (name or '').removeprefix('_ ')


def building_data(data, res, units, kinds=None):
	"""The parts of a building yaml the Godot simulation uses."""
	comp = components(data)
	out = {
		'id': data['id'], 'size': [data['size_x'], data['size_y']], 'radius': data['radius'],
		'running_cost': data['cost'], 'cost_inactive': data['cost_inactive'], 'costs': ids(data['buildingcosts'], res, 'RES.'),
		'storage': 'settlement' if 'SettlementStorage' in comp.get('StorageComponent', {}) else
		           ids(comp.get('StorageComponent', {}).get('SlotsStorage', {}).get('slot_sizes'), res, 'RES.'),
		'collectors': {units[k.removeprefix('UNITS.')]: n
		               for k, n in comp.get('CollectingComponent', {}).get('collectors', {}).items()},
		'productions': [],
		# Settler: what collectors may take besides the products (fire, black death)
		'also_provides': [str(res[r.removeprefix('RES.')]) for r in data.get('additional_provided_resources', [])],
		'settler': data['baseclass'] == 'settler.Settler',
		# BuildableSingleOnCoast (fisher) and its subclass BuildableSingleFromShip (warehouse)
		'coast': data['baseclass'] in ('production.Fisher', 'storages.Warehouse', 'unitproduction.BoatBuilder',
		                               'production.CoastalProducer'),
		# BuildableSingleOnOcean (boat builder, salt ponds; the warehouse checks it as from_ship): sea within 3
		'ocean': data['baseclass'] in ('unitproduction.BoatBuilder', 'production.CoastalProducer'),
		'from_ship': data['baseclass'] == 'storages.Warehouse',
		'path': data['baseclass'] == 'storages.MainSquare',  # walkable like a trail
		# BUILDINGS.EXPAND_RANGE: their radius makes the settlement
		'expands': data['id'] in ('BUILDINGS.WAREHOUSE', 'BUILDINGS.STORAGE', 'BUILDINGS.LOOKOUT'),
		'field': data['baseclass'] == 'nature.Field',
		'fields_only': data['baseclass'] == 'production.Farm',  # Farm.get_providers
		'status_icons': data.get('show_status_icons', True),
		# SelectableBuildingComponent: the range covers the sea too (signal fire)
		'range_everywhere': not comp.get('SelectableComponent', {}).get('range_applies_only_on_island', True),
		'inhabitants': data.get('inhabitants', 0),
		# AmbientSoundComponent: played now and then at the building (file names in gen/audio)
		'sounds': [Path(f).name for f in ((comp.get('AmbientSoundComponent') or {}).get('soundfiles') or [])],
		# combat (HealthComponent, BasicBuilding.takes_cannon_fire, shot_down)
		'maxhealth': (comp.get('HealthComponent') or {}).get('maxhealth'),
		'shootable': not data['baseclass'].startswith('nature.') and data['baseclass'] != 'nature.Fish',
		'walkable': data['baseclass'].startswith('nature.') or data['baseclass'] in (
			'path.Road', 'storages.MainSquare', 'settler.SettlerRuin', 'rubble.Rubble'),
		'health_floor': 1 if data['baseclass'] == 'storages.Warehouse' else 0,
		'leaves_rubble': data['baseclass'] != 'production.Mine',
		'name': display_name(data['name']),
		'tooltip': display_name(data.get('tooltip_text')),  # build menu: "{building}: {description}"
		# the tier that unlocks it (TIER.NATURE counts as sailors)
		'tier': TIERS.index(data['tier']) if data.get('tier') in TIERS else 0,
		'names': [display_name(data['name'], t) for t in range(len(TIERS))],
		'tabs': comp.get('SelectableComponent', {}).get('tabs', []),  # the tab classes
		'translucent': bool(data.get('translucent', False)),  # TRANSLUCENCY (T): trees, mountains, mines
	}
	producer = comp.get('ProducerComponent') or {}
	for line in producer.get('productionlines', {}).values():
		levels = line.get('level')
		if levels is not None:
			levels = [TIERS.index(t) for t in levels if t in TIERS]
			if not levels:
				continue
		out['productions'].append({
			'levels': levels,  # None: every level
			'time': line.get('time', 1),  # ProductionLine default
			'consumes': {str(res[r.removeprefix('RES.')]): -a for r, a in line.get('consumes', [])},
			'produces': {str(res[r.removeprefix('RES.')]): a for r, a in line.get('produces', [])},
		})
	# ShipProducer (boat builder): one ship per order, the goods (gold too) taken bit by bit
	out['ship_lines'] = [
		{'unit': next(iter(line['produces']))[0].removeprefix('UNITS.'), 'time': line.get('time', 1),
		 'consumes': {str(res[r.removeprefix('RES.')]): -a for r, a in line.get('consumes', [])}}
		for line in comp.get('ShipProducerComponent', {}).get('productionlines', {}).values()]
	# Mine (BuildableSingleOnDeposit): the deposit it stands on; deposits: their amounts
	mine_for = producer.get('is_mine_for')
	out['mine_for'] = (kinds or {}).get(mine_for) if mine_for else None
	deposit = comp.get('DepositComponent', {}).get('resources', {})
	out['deposit'] = {str(res[r.removeprefix('RES.')]): [d.get('min_amount', 0), d['max_amount']]
	                  for r, d in deposit.items()}
	# SettlerUpgradeData: material a settler collects before it moves up to that tier
	out['upgrade'] = {str(TIERS.index(t)): {str(res[r.removeprefix('RES.')]): -a for r, a in lines}
	                  for t, lines in producer.get('settler_upgrade_lines', {}).items() if t in TIERS}
	return out


def owner_mask(path, opacity):
	"""The ColorOverlay mask as white with the mask's alpha * opacity (UH ownercolor.py);
	the game tints it with the owner's colour."""
	mask = Image.open(path).convert('RGBA')
	alpha = mask.getchannel('A').point(lambda a: round(a * opacity / 255))
	white = Image.new('RGBA', mask.size, (255, 255, 255, 255))
	white.putalpha(alpha)
	return white


def hd_path(path):
	"""The image actionsets.json names, or its HD version: the HD work renames 0.png to
	0@2x.png, and a still image (one per rotation, numbered by rotation) to 0@2x.png,
	before actionsets.json is regenerated."""
	if path.exists():
		return path
	hd = path.with_name(path.stem + HD_MARK + path.suffix)
	if hd.exists():
		return hd
	single = sorted(path.parent.glob('*' + path.suffix))
	if len(single) == 1 and HD_MARK in single[0].name:
		return single[0]
	return path


def write_splash(menu):
	"""gen/menu/splash.png, the first picture while the game starts (project.godot
	application/boot_splash): the main menu's ship picture, blurred and darkened, the logo in
	the middle and "Made with Godot Engine" below (the user's choice C, 2026-12-06)."""
	from PIL import ImageDraw, ImageFilter, ImageFont
	size = (1920, 1080)
	picture = Image.open(menu / 'bg_2.png').convert('RGBA').resize(size, Image.LANCZOS)
	picture = picture.filter(ImageFilter.GaussianBlur(9))
	splash = Image.alpha_composite(picture, Image.new('RGBA', size, (0, 0, 0, 110)))
	logo = Image.open(menu / 'ttu.png').convert('RGBA')
	logo = logo.resize((logo.width * 3 // 2, logo.height * 3 // 2), Image.LANCZOS)
	splash.paste(logo, ((size[0] - logo.width) // 2, (size[1] - logo.height) // 2 - 30), logo)
	font = ImageFont.truetype(str(menu / 'LinLibertine.ttf'), 32)
	draw = ImageDraw.Draw(splash)
	text = 'Made with Godot Engine'
	draw.text(((size[0] - draw.textlength(text, font=font)) / 2, size[1] - 110), text, font=font,
	          fill=(235, 225, 200))
	splash.convert('RGB').save(menu / 'splash.png')


def scan_sets(uh, prefix):
	"""The action sets (prefix 'as_') or tile sets ('ts_') under content/gfx, as the fork's
	ActionSetLoader/TileSetLoader read them without atlases (horizons/util/loaders/loader.py):
	{set: {action: {rotation: {path: [end in seconds]}}}}, the form of the actionsets.json and
	tilesets.json that the fork's atlas generator writes. A fresh clone has no such json."""
	def files(folder, time):
		found = sorted(folder.glob('*.png'), key=lambda f: int(re.search(r'\d+', f.name).group()))
		return {str(f.relative_to(uh)): [i * time / 1000 / len(found)] for i, f in enumerate(found, 1)}

	def rotations(folder):
		names = sorted(p.name for p in folder.iterdir())
		timing = next((n for n in names if n.startswith('tm_')), None)
		time = int(timing.split('_')[1]) if timing else 500  # ACTION_SETS.DEFAULT_ANIMATION_LENGTH
		return {int(n): files(folder / n, time) for n in names if n != timing}

	def mirrored(action, by_rotation):
		"""Roads and walls: the other rotations of a piece are other pieces (_load_mirrored_roads)."""
		extra = {}
		for base, frames in by_rotation.items():
			name = action
			for step in range(1, 4):
				if name != 'single':
					ring = 'abcda' + 'efghe'
					name = ''.join(sorted(ring[ring.index(c) + 1] for c in name))
				extra.setdefault(name, {})[(base + step * 90) % 360] = frames
		return extra

	sets = {}

	def walk(folder):
		for entry in sorted(folder.iterdir(), key=lambda p: p.name):
			if entry.name.startswith(prefix):
				actions = {}
				for action in sorted(p.name for p in entry.iterdir()):
					if (entry / action).is_dir():
						actions[action] = rotations(entry / action)
						if 'streets' in str(entry) or 'wall' in str(entry):
							actions.update(mirrored(action, actions[action]))
				sets[entry.name] = actions
			elif entry.is_dir():
				walk(entry)
	walk(uh / 'content/gfx')
	sea = sets.get('ts_deep0', {}).get('straight', {})
	if 45 in sea:  # the sea's four views share one set of frames (horizons/util/loaders/water.py)
		for r in (135, 225, 315):
			sea[r] = sea[45]
	return json.loads(json.dumps(sets))  # rotations as strings, as in the json files


def load_sets(uh, name, prefix):
	"""content/<name>.json if the fork's atlas generator made it, else read from the folders."""
	path = uh / 'content' / name
	return json.loads(path.read_text()) if path.exists() else scan_sets(uh, prefix)


# Every image starts on a multiple of ALIGN (and at least GAP after the last one): the
# mipmaps of a page are made of blocks of 2x2, 4x4 ... pixels, and with the frames of an
# animation at odd places each got other blocks, so a building with a fire shook when
# zoomed out (HD images at zoom 0.5: mipmap 2, blocks of 4).
ALIGN = 8
GAP = 4


def aligned(n):
	return (n + GAP + ALIGN - 1) // ALIGN * ALIGN


class Packer:
	"""Shelf packer into PAGE x PAGE pages, GAP px against bleeding."""

	def __init__(self):
		self.pages = [Image.new('RGBA', (PAGE, PAGE))]
		# per group the page it fills and where: [page, x, y, shelf]. Trimmed images (rare
		# animations: sinking, broadsides, cannon fire effects) get pages of their own, which
		# the game loads only when one of them is first shown.
		self.cursors = {'common': [0, 0, 0, 0]}
		self.rare = []  # the pages of the trimmed images
		self.done = {}

	def add(self, path, image=None, key=None, trim=False, group=None):
		"""[page, x, y, w, h, scale]; with *trim* the transparent border is left out:
		[page, x, y, w, h, scale, left, top, full width, full height] (big animations,
		e.g. a ship sinking, are mostly empty)."""
		if image is None and not path.exists():
			# the HD work renames 0.png to 0@2x.png before actionsets.json is regenerated
			path = hd_path(path)
		key = key or path
		if key in self.done:
			return self.done[key]
		img = image or Image.open(path).convert('RGBA')
		crop = None
		if trim:
			full = img.size
			box = img.getchannel('A').getbbox() or (0, 0, 1, 1)
			# the kept part starts on a multiple of ALIGN of the full image too: each frame of
			# an animation is then cut in the same blocks (the page's 4x4 compression blocks and
			# its mipmaps), else a main square's paving shimmered while its fire burnt
			box = (box[0] // ALIGN * ALIGN, box[1] // ALIGN * ALIGN, box[2], box[3])
			img = img.crop(box)
			crop = [box[0], box[1], full[0], full[1]]
		w, h = img.size
		group = group or ('rare' if trim else 'common')
		c = self.cursors.get(group)
		if c is not None and c[1] + w + GAP > PAGE:
			c[1], c[2], c[3] = 0, aligned(c[2] + c[3]), 0
		if c is None or c[2] + h + GAP > PAGE:
			self.pages.append(Image.new('RGBA', (PAGE, PAGE)))
			c = self.cursors[group] = [len(self.pages) - 1, 0, 0, 0]
			if group == 'rare':
				self.rare.append(c[0])
		self.pages[c[0]].paste(img, (c[1], c[2]))
		hd = HD_MARK in path.name or path.resolve().parent == EXTRA_FRAMES['as_chickenrun0']
		entry = [c[0], c[1], c[2], w, h, 0.5 if hd else 1.0] + (crop or [])
		c[1] = aligned(c[1] + w)
		c[3] = max(c[3], h)
		self.done[key] = entry
		return entry


def animation(uh, frames, packer, trim=False):
	"""{'frames': [[page, x, y, w, h, scale], ...], 'ends': [ms, ...]} in play order."""
	ordered = sorted(frames.items(), key=lambda item: float(item[1][0]))
	images = [packer.add(uh / f, trim=trim) for f, _ in ordered]
	ends = [int(float(v[0]) * 1000) for _, v in ordered]
	return {'frames': images, 'ends': ends if len(images) > 1 else []}


# The Main Squares are cut by their depth maps (art/mainsquare-depth, made by
# tools/render_mainsquare_depth.py): the flat part (paving, earth) and bands of upright pixels
# (houses, stalls, the fountain) by the screen row of the ground under them, BAND logical
# pixels each. The game draws the flat part under the walkers and sorts each band by its
# foot, so people walk behind a house and in front of it.
DEPTH = Path(__file__).resolve().parent.parent / 'art/mainsquare-depth'
BAND = 4


def depth_labels(path):
	"""The map's labels (L image): 255 flat, else 1 + the foot row (logical px). Pixels the
	depth render missed (smoke, the soft edge of a leaf) take the nearest upright neighbour's,
	else count as flat."""
	from PIL import ImageChops, ImageFilter
	labels = Image.open(path).convert('L')
	upright = labels.point(lambda v: 0 if v == 255 else v)
	for _ in range(200):
		empty = labels.point(lambda v: 255 if v == 0 else 0)
		if not empty.getbbox():
			break
		grown = upright.filter(ImageFilter.MaxFilter(3))
		fill = ImageChops.multiply(empty, grown.point(lambda v: 255 if v else 0))
		if not fill.getbbox():
			break
		labels.paste(grown, mask=fill)
		upright.paste(grown, mask=fill)
	return labels.point(lambda v: 255 if v == 0 else v)


def split_animation(uh, frames, labels, packer):
	"""As animation(), but each frame is its flat part; 'bands' has per frame [[lift, band],
	...], lift as main.gd's _sort_lift: the band's foot above the image's middle (logical px).
	The pieces are packed tallest first (a shelf is as high as its tallest piece)."""
	ordered = sorted(frames.items(), key=lambda item: float(item[1][0]))
	clear = Image.new('RGBA', labels.size)
	counts = labels.histogram()
	bands = sorted({(v - 1) // BAND for v in range(1, 255) if counts[v]})
	masks = {k: labels.point(lambda v, k=k: 255 if v != 255 and (v - 1) // BAND == k else 0) for k in bands}
	flat_mask = labels.point(lambda v: 255 if v == 255 else 0)
	pieces = []  # [path, image, key, slot]: the slot gets the entry
	flats, cut = [], []
	for f, _ in ordered:
		path = hd_path(uh / f)
		img = Image.open(path).convert('RGBA')
		assert img.size == labels.size, (path, img.size, labels.size)
		scale = 0.5 if HD_MARK in path.name else 1.0
		full_w, full_h = img.width * scale, img.height * scale
		flat = Image.composite(img, clear, flat_mask)
		assert flat.getchannel('A').getbbox(), path
		flats.append(None)
		pieces.append([path, flat, ('flat', str(path)), (flats, len(flats) - 1)])
		cut.append([])
		for k in bands:
			band = Image.composite(img, clear, masks[k])
			if band.getchannel('A').getbbox():
				foot = (k + 0.5) * BAND  # the band's middle row
				cut[-1].append([round(full_h - full_w / 4 - foot, 1), None])
				key = ('band', hashlib.sha1(band.tobytes()).hexdigest())
				pieces.append([path, band, key, (cut[-1][-1], 1)])
	for path, image, key, (into, i) in sorted(
			pieces, key=lambda p: -(p[1].getchannel('A').getbbox()[3] - p[1].getchannel('A').getbbox()[1])):
		into[i] = packer.add(path, image=image, key=key, trim=True, group='common')
	return {'frames': flats, 'ends': [int(float(v[0]) * 1000) for _, v in ordered] if len(flats) > 1 else [],
	        'bands': cut}


def still(uh, frames, packer):
	return packer.add(uh / next(iter(frames)))


# scenarios (horizons/scenario, content/scenarios): the languages the port will have
SCENARIO_LANGS = ('en', 'de')
SCENARIO_AUTHORS = {'tutorial': 'The UH team, To The Unknown'}  # the fork's tutorial, much changed here
BATTLE_MUSIC = ['seafight.ogg']  # the port's own: only while the local player fights
SCENARIO_NAMES = {'tutorial': 'Tutorial 1: Basics', 'tutorial_at_sea': 'Tutorial 2: At sea'}  # ScenarioMapWidget.display_name


LAND_TASK = {  # Tutorial 1: a task of its own for the settlement's land (a lookout), after the trade task
	'en': ['NEW TASK: YOUR LAND', 'Build a lookout at the edge of your land.',
		'You can build only on your own land: it lights up while you build.',
		'Every building claims the land round it. A lookout costs little and claims the most land for its price: build one at the edge of your land, towards the free land you want for your town.'],
	'de': ['NEUE AUFGABE: EUER LAND', 'Baut ein Krähennest am Rand Eures Landes.',
		'Ihr könnt nur auf Eurem eigenen Land bauen: Es leuchtet auf, solange Ihr baut.',
		'Jedes Gebäude beansprucht das Land um sich herum. Ein Krähennest kostet wenig und beansprucht für seinen Preis das meiste Land: Baut eines am Rand Eures Landes, zu dem freien Land hin, das Ihr für Eure Stadt wollt.'],
}


def add_land_task(data, lang):
	"""The trade task (tools bought) leads to the land task (progress 38), the lookout to the pavilion's (40)."""
	events = data.get('events', [])
	if any(any(c.get('type') == 'building_num_of_type_greater' and c['arguments'][0] == 'lookout'
	           for c in ev.get('conditions', [])) for ev in events):
		return
	for i, ev in enumerate(events):
		if any(c.get('type') == 'settlement_res_stored_greater' and str(c['arguments'][0]) == '6'
		       and any(v.get('type') == 'var_gt' and v['arguments'][1] == 36 for v in ev.get('conditions', []))
		       for c in ev.get('conditions', [])):
			after = ev['actions']
			headline, message, *text = LAND_TASK.get(lang, LAND_TASK['en'])
			ev['actions'] = [
				{'type': 'logbook', 'arguments': [['Message', message], ['Headline', headline],
					['Image', 'content/gui/images/background/hr.png'], *text]},
				{'type': 'set_var', 'arguments': ['tutorial_progress', 38]}]
			land = {'conditions': [{'type': 'building_num_of_type_greater', 'arguments': ['lookout', 0]},
			                       {'type': 'var_gt', 'arguments': ['tutorial_progress', 37]},
			                       {'type': 'var_lt', 'arguments': ['tutorial_progress', 40]}],
			        'actions': after}
			events.insert(i + 1, land)
			return


def write_scenarios(uh, out, res, unit_ids, building_ids, kind_of):
	"""content/scenarios/<name>_<lang>.yaml -> gen/scenarios/<name>_<lang>.json (anchors resolved,
	BUILDINGS.X -> the port's kind, RES.X -> the good's id, UNITS.X -> the unit's name, TIER.X ->
	its number, as YamlCache resolves them) and gen/scenarios/index.json; the logbook's pictures
	go to gen/gui."""
	tiers = read_constants(uh / 'horizons/constants.py', 'TIER')
	sdir = out / 'scenarios'
	sdir.mkdir(exist_ok=True)
	pictures = {'content/gui/images/tabwidget/done.png'}  # the headline of a finished task

	def resolve(v):
		if isinstance(v, list):
			if len(v) == 2 and v[0] in ('Image', 'Gallery'):
				for pic in (v[1] if isinstance(v[1], list) else [v[1]]):
					pictures.add(str(pic))
			return [resolve(e) for e in v]
		if isinstance(v, dict):
			return {k: resolve(e) for k, e in v.items()}
		if isinstance(v, str):
			cls, _, name = v.partition('.')
			if cls == 'BUILDINGS' and name in building_ids:
				return kind_of.get(building_ids[name], v)
			if cls == 'RES' and name in res:
				return str(res[name])
			if cls == 'UNITS' and name in unit_ids:
				return name
			if cls == 'TIER' and name in tiers:
				return tiers[name]
		return v

	index = {}
	for f in sorted((uh / 'content/scenarios').glob('*.yaml')):
		name, _, lang = f.stem.rpartition('_')
		if name.endswith('_pt') or lang not in SCENARIO_LANGS:
			continue
		data = yaml.safe_load(f.read_text())
		data.pop('logbook-data', None)  # its anchors are in the events now
		data = resolve(data)
		if f.stem.startswith('tutorial_') and not f.stem.startswith('tutorial_at_sea'):
			for ev in data.get('events', []):  # the weaver's task: cloth he made, not cloth unloaded from a ship
				for c in ev.get('conditions', []):
					if c.get('type') == 'settlement_res_stored_greater' and str(c['arguments'][0]) == str(res.get('TEXTILE')):
						c['type'] = 'settlement_produced_res_greater'
				conds = ev.get('conditions', [])  # the pasture's task: a pasture the farm reaches
				if any(c.get('type') == 'building_num_of_type_greater' and c['arguments'][0] == 'pasture' for c in conds):
					conds.append({'type': 'building_in_range', 'arguments': ['farm', 'pasture']})
				if any(c.get('type') == 'building_num_of_type_greater' and c['arguments'][0] == 'storagetent' for c in conds):
					conds.append({'type': 'buildings_connected_to_building_gt', 'arguments': ['storagetent', 'farm', 0]})
			add_land_task(data, lang)
		if f.stem.startswith('tutorial_at_sea'):
			for ev in data.get('events', []):  # the boat builder's task: a warehouse its collector reaches
				for c in ev.get('conditions', []):
					if c.get('type') == 'buildings_connected_to_warehouse_gt' and c['arguments'][0] == 'boatbuilder':
						c['type'] = 'buildings_supplied_gt'
		meta = data.get('metadata', {})
		(sdir / f'{f.stem}.json').write_text(json.dumps(data, ensure_ascii=False))
		e = index.setdefault(name, {'name': name, 'display': SCENARIO_NAMES.get(name, name.replace('_', ' ')),
		                            'langs': {}})
		e['langs'][lang] = {'file': f.stem, 'map': str(meta.get('mapfile', '')).removesuffix('.sqlite'),
		                    'difficulty': str(meta.get('difficulty', 'unknown')),
		                    'author': SCENARIO_AUTHORS.get(name, str(meta.get('author', 'unknown'))),
		                    'description': str(meta.get('description', 'unknown'))}  # (not the translators' note)
	# tutorials first (prefer_tutorial)
	ordered = sorted(index.values(), key=lambda e: ('tutorial' not in e['name'], e['name']))
	(sdir / 'index.json').write_text(json.dumps(ordered, ensure_ascii=False, indent=1))
	for pic in sorted(pictures):  # content/gui/x -> gen/gui/x, content/gfx/x -> gen/gui/gfx/x
		if not pic.startswith('content/'):
			continue
		if not (uh / pic).exists() and pic.endswith('.png'):
			pic = pic[:-4] + '@2x.png'  # an HD frame only (logbook.gd shows it at half size)
		if (uh / pic).exists():
			dest = out / 'gui' / pic.removeprefix('content/gui/').removeprefix('content/')
			dest.parent.mkdir(parents=True, exist_ok=True)
			shutil.copyfile(uh / pic, dest)


def resource_icons(out: Path, uh: Path) -> dict:
	"""The new goods' icons at the size of the fork's (32 x 32; the plague's 26 x 32), and their
	greyscale (as the fork's: the same picture without colour), in gen/resource-icons (not
	imported by Godot), each also at twice that size (<id>@2x.png, for a larger interface):
	{id: (colour path, greyscale path)}."""
	folder = out / 'resource-icons'
	(folder / 'greyscale').mkdir(parents=True, exist_ok=True)
	(folder / '.gdignore').write_text('')
	icons = {}
	for src in sorted(HD_RESOURCE_ICONS.glob('*@2x.png')):
		r = src.name.split('@')[0]
		old = uh / f'content/gui/icons/resources/32/{r}.png'
		size = Image.open(old).size if old.exists() else (32, 32)
		img = Image.open(src).convert('RGBA')
		for name, box in ((r, size), (r + '@2x', (size[0] * 2, size[1] * 2))):
			scale = min(box[0] / img.width, box[1] / img.height)
			small = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
			icon = Image.new('RGBA', box, (0, 0, 0, 0))
			icon.paste(small, ((box[0] - small.width) // 2, (box[1] - small.height) // 2))
			icon.save(folder / f'{name}.png')
			grey = Image.merge('LA', (icon.convert('L'), icon.getchannel('A')))
			grey.save(folder / 'greyscale' / f'{name}.png')
		icons[str(int(r))] = (folder / f'{r}.png', folder / 'greyscale' / f'{r}.png')
	return icons


def buildmenu_hover(icon: Image.Image) -> Image.Image:
	"""The fork's hover version of a build menu icon (NNN_h.png): the same picture over a soft round
	white glow in the middle (fitted to the fork's: sigma 12 px and 210 / 255 at its 46 px)."""
	sigma = 12 * icon.width / 46
	c = (icon.width - 1) / 2
	glow = Image.new('L', icon.size)
	glow.putdata([round(210 * math.exp(-((x - c) ** 2 + (y - c) ** 2) / (2 * sigma * sigma)))
	              for y in range(icon.height) for x in range(icon.width)])
	out = Image.new('RGBA', icon.size, (245, 244, 242, 0))
	out.putalpha(glow)
	out.alpha_composite(icon)
	return out


def buildmenu_greyscale(icon: Image.Image) -> Image.Image:
	"""The fork's greyscale version of a build menu icon (greyscale/NNN.png, a building not yet
	available): its brightness a little raised, a quarter as opaque."""
	grey = icon.convert('L').point(lambda v: max(0, min(255, round(v * 1.2 - 5))))
	alpha = icon.getchannel('A').point(lambda a: round(a * 0.27))
	return Image.merge('LA', (grey, alpha)).convert('RGBA')


def _buildmenu_icon(uh: Path, gui: Path, new: dict, bid: int, sub: str, name: str) -> None:
	"""One build menu icon into gen/gui: the one drawn anew (with its @2x) or the fork's."""
	if bid in new:
		shutil.copyfile(new[bid] / sub / name, gui / sub / name)
		shutil.copyfile(new[bid] / sub / name.replace('.png', '@2x.png'), gui / sub / name.replace('.png', '@2x.png'))
		return
	src = uh / 'content/gui/icons/buildmenu' / sub / name
	if src.exists():
		shutil.copyfile(src, gui / sub / name)


def buildmenu_icons(out: Path) -> dict:
	"""The build menu's icons drawn anew (HD_BUILDMENU_ICONS) at the fork's 46 px and at twice that
	(@2x), each with its hover and greyscale version, in gen/buildmenu-icons (not imported by
	Godot): {building id: folder}."""
	folder = out / 'buildmenu-icons'
	(folder / 'greyscale').mkdir(parents=True, exist_ok=True)
	(folder / '.gdignore').write_text('')
	ids = {}
	for src in sorted(HD_BUILDMENU_ICONS.glob('[0-9][0-9][0-9]@2x.png')):
		bid = int(src.name[:3])
		img = Image.open(src).convert('RGBA')
		for suffix, size in (('', 46), ('@2x', 92)):
			icon = img.resize((size, size), Image.LANCZOS)
			icon.save(folder / f'{bid:03d}{suffix}.png')
			buildmenu_hover(icon).save(folder / f'{bid:03d}_h{suffix}.png')
			buildmenu_greyscale(icon).save(folder / 'greyscale' / f'{bid:03d}{suffix}.png')
		ids[bid] = folder
	return ids


def gui_pictures(out: Path, uh: Path) -> dict:
	"""The GUI pictures drawn anew (HD_GUI) at the size of the fork's, in gen/gui-pictures (not
	imported by Godot), and at twice that size (<path>@2x.png, for a larger interface):
	{path under content/gui: path of the picture}."""
	folder = out / 'gui-pictures'
	folder.mkdir(parents=True, exist_ok=True)
	(folder / '.gdignore').write_text('')
	pictures = {}
	# a later folder's picture replaces an earlier one's (hud-originals' renders over hud-hd's)
	for src, base in ((p, f) for f in HD_GUI for p in sorted(f.rglob('*@2x.png'))):
		if 'unused' in src.parts:
			continue
		rel = str(src.relative_to(base)).replace('@2x', '')
		size = Image.open(uh / 'content/gui' / rel).size
		dest = folder / rel
		dest.parent.mkdir(parents=True, exist_ok=True)
		img = Image.open(src).convert('RGBA')
		img.resize(size, Image.LANCZOS).save(dest)
		img.resize((size[0] * 2, size[1] * 2), Image.LANCZOS).save(dest.with_name(dest.stem + '@2x.png'))
		pictures[rel] = dest
	# the fork's hover, pressed, active and greyed versions of these pictures not drawn anew
	# themselves: made from the new picture as the fork made them (tools/gui_variants.py), unless
	# the fork's way cannot be repeated well; then the fork's version stays
	gui = uh / 'content/gui'
	for rel, base in gui_variants.fork_pairs(gui):
		if base not in pictures or rel in pictures:
			continue
		new = Image.open(pictures[base].with_name(pictures[base].stem + '@2x.png')).convert('RGBA')
		version = gui_variants.derive(Image.open(gui / base), Image.open(gui / rel), new)
		if version is None:
			continue
		size = Image.open(gui / rel).size
		dest = folder / rel
		dest.parent.mkdir(parents=True, exist_ok=True)
		version.resize(size, Image.LANCZOS).save(dest)
		version.resize((size[0] * 2, size[1] * 2), Image.LANCZOS).save(dest.with_name(dest.stem + '@2x.png'))
		pictures[rel] = dest
	return pictures


def main():
	uh = Path(sys.argv[1]).resolve()
	map_name = sys.argv[2] if len(sys.argv) > 2 else 'development'
	out = Path(__file__).resolve().parent.parent / 'gen'
	out.mkdir(exist_ok=True)
	# the authors and licences of exactly the art converted here (export.sh ships them)
	shutil.copyfile(uh / 'doc/LICENSE', out / 'LICENSE.txt')
	with open(out / 'LICENSE.txt', 'a') as credits:
		for f in ART_CREDITS:
			credits.write('\n' + f.read_text())
	shutil.rmtree(out / 'licenses', ignore_errors=True)
	shutil.copytree(uh / 'doc/licenses', out / 'licenses')
	(out / 'licenses' / '.gdignore').write_text('')

	tile_sets, classes = read_sql(uh / 'content/game.sql')
	tilesets = load_sets(uh, 'tilesets.json', 'ts_')
	actionsets = load_sets(uh, 'actionsets.json', 'as_')
	for set_id, folder in EXTRA_FRAMES.items():
		actionsets[set_id] = {'idle': {}, 'work': {}}
		for r in ROTATIONS:
			files = sorted((uh / folder).glob(f'a_{r}_*.png'))
			names = [os.path.relpath(f, uh) for f in files]
			actionsets[set_id]['idle'][r] = {names[0]: [0.0]}
			actionsets[set_id]['work'][r] = {n: [(i + 1) / 12] for i, n in enumerate(names)}
	for set_id, folder in REDRAWN.items():
		art = Path(__file__).resolve().parent.parent / 'art' / folder / set_id / 'idle'
		for r in ROTATIONS:
			old = actionsets[set_id]['idle'][r]
			times = next(iter(old.values()))
			actionsets[set_id]['idle'][r] = {os.path.relpath(art / r / f'0{HD_MARK}.png', uh): times}
	for set_id, folder in REDRAWN_ANIMATED.items():
		art = Path(__file__).resolve().parent.parent / 'art' / folder / set_id / 'idle'
		time = int(next(art.glob('tm_*')).name.split('_')[1])
		for r in ROTATIONS:
			found = sorted((art / r).glob(f'*{HD_MARK}.png'))
			actionsets[set_id]['idle'][r] = {os.path.relpath(f, uh): [i * time / 1000 / len(found)]
			                                 for i, f in enumerate(found, 1)}
	for set_id, folder in RERENDERED.items():
		art = Path(__file__).resolve().parent.parent / 'art' / folder / set_id
		for action, by_angle in actionsets[set_id].items():
			for r, frames in by_angle.items():
				by_angle[r] = {os.path.relpath(art / action / r / Path(f).name, uh): t for f, t in frames.items()}
				assert all(hd_path(uh / f).is_file() for f in by_angle[r]), (set_id, action, r)
	for set_id, (_, _, folder, like, _) in EXTRA_VARIANTS.items():
		art = Path(__file__).resolve().parent.parent / 'art' / folder / set_id / 'idle'
		actionsets[set_id] = {'idle': {}}
		for r in ROTATIONS:
			times = next(iter(actionsets[like]['idle'][r].values()))
			actionsets[set_id]['idle'][r] = {os.path.relpath(art / r / f'0{HD_MARK}.png', uh): times}
	packer = Packer()
	tiles = {}

	def tile_key(set_id, action):
		"""Key without the rotation; the game adds '+<view rotation>'."""
		key = f'{set_id}+{action}'
		if f'{key}+45' not in tiles:
			for r in ROTATIONS:
				tiles[f'{key}+{r}'] = animation(uh, tilesets[set_id][action][r], packer)
		return key

	def read_map(name):
		"""(ground, sea blocks, bounds) of a map in content/maps."""
		db = sqlite3.connect(uh / 'content/maps' / f'{name}.sqlite')
		ground = []
		min_x = min_y = 10 ** 9
		max_x = max_y = -10 ** 9
		for x, y, gid, action, rotation in db.execute(
				'SELECT x, y, ground_id, action_id, rotation FROM ground ORDER BY x, y'):
			if gid in (3, 4):
				set_id = habitat_set(x, y, coast=gid == 4, rotation=rotation)
			else:
				set_id = tile_sets[gid][0]  # the other grounds have a single set
			ground.append([x, y, gid, tile_key(set_id, action), rotation])
			min_x, min_y = min(min_x, x), min(min_y, y)
			max_x, max_y = max(max_x, x + 1), max(max_y, y + 1)
		# The open sea, as in World._init_water: one big image per 10x10 block.
		min_x, min_y = min_x - MAP_PADDING, min_y - MAP_PADDING
		max_x, max_y = max_x + MAP_PADDING, max_y + MAP_PADDING
		sea = [[x - 1, y + WATER_TILE - 1]
		       for x in range(min_x - MAP_BORDER, max_x + MAP_BORDER, WATER_TILE)
		       for y in range(min_y - MAP_BORDER, max_y + MAP_BORDER, WATER_TILE)]
		props = dict(db.execute('SELECT name, value FROM properties').fetchall()) \
			if db.execute("SELECT name FROM sqlite_master WHERE name = 'properties'").fetchone() else {}
		islands = len({r[0] for r in db.execute('SELECT DISTINCT island_id FROM ground')})
		return ground, sea, [min_x, min_y, max_x, max_y], props, islands

	ground, sea, (min_x, min_y, max_x, max_y), _props, _islands = read_map(map_name)
	sea_key = tile_key(tile_sets[0][0], 'straight')
	# every map of content/maps for a new game (FreeMapsWidget; the development ones are hidden
	# there, but the tests use 'development'): gen/maps/<name>.json, their tiles in the atlas
	maps_out = out / 'maps'
	maps_out.mkdir(exist_ok=True)
	map_list = []
	for f in sorted((uh / 'content/maps').glob('*.sqlite')):
		g, sb, bounds, props, islands = read_map(f.stem)
		(maps_out / f'{f.stem}.json').write_text(json.dumps(
			{'map': f.stem, 'ground': g, 'sea': sb, 'bounds': bounds}, separators=(',', ':')))
		map_list.append({'name': f.stem, 'players': props.get('players_recommended', ''),
		                 'islands': islands, 'hidden': f.stem in ('development', 'mp-dev', 'test-map-tiny')})

	# random maps (scripts/randommap.gd) may use any edge of any ground: pack them all
	for gid in (1, 2, 5, 6):
		for action in ('straight', 'curve_in', 'curve_out'):
			if action in tilesets[tile_sets[gid][0]]:
				tile_key(tile_sets[gid][0], action)
	for i in range(144):
		tile_key(f'ts_habitat{i}', 'straight')
		for r in (45, 135, 225, 315):
			for action in ('straight', 'curve_in', 'curve_out'):
				tile_key(f'ts_habitatcoast{i}_r{r}', action)
	ground_sets = {str(gid): tile_sets[gid][0] for gid in (0, 1, 2, 5, 6)}

	def rotations(set_id, action):
		return {r: still(uh, f, packer) for r, f in actionsets[set_id][action].items()}

	res = read_constants(uh / 'horizons/constants.py', 'RES') | EXTRA_RES
	unit_ids = read_constants(uh / 'horizons/constants.py', 'UNITS')
	objects = uh / 'content/objects'

	def anim_rotations(set_id, action, trim=False):
		return {r: animation(uh, f, packer, trim) for r, f in actionsets[set_id][action].items()}

	units, unit_names = {}, {}
	for yaml_file in UNITS:
		data = yaml.safe_load((objects / 'units' / yaml_file).read_text())
		name = data['name']
		unit_names[data['id'].removeprefix('UNITS.')] = name
		base = data['baseclass'].split('.')[-1]
		storage = next(iter(components(data)['StorageComponent'].values()))
		level_sets = [{k: DEFAULT_WEIGHT if w is None else w for k, w in data['actionsets'][t].items()}
		              for t in ('TIER.NATURE',) + TIERS if t in data['actionsets']]
		if name in UNIT_SETS:
			level_sets = [UNIT_SETS[name]]
		sets = {k: w for level in level_sets for k, w in level.items()}
		units[name] = {
			'level_weights': level_sets,
			# JobList.order_by of the collector classes
			'job_order': {'FieldCollector': 'random', 'StorageCollector': 'storage',
			              'SettlerCollector': 'storage', 'DisasterRecoveryCollector': 'storage'}.get(base, 'distance'),
			'moves': {'StorageCollector': 'roads', 'SettlerCollector': 'roads',
			          'DisasterRecoveryCollector': 'roads', 'FisherShip': 'water'}.get(base, 'land'),
			'recovers': base == 'DisasterRecoveryCollector',  # puts out what it collects
			'limit': storage['limit'],
			'allowed': components(data).get('RestrictedPickup', {}).get('allowed'),
			'weights': level_sets[0],
			'sets': {s: {a: anim_rotations(s, a) for a in actionsets[s] if a in
			             ('idle', 'idle_full', 'move', 'move_full', 'work', 'move_full_rabbit', 'idle_full_rabbit')}
			         for s in sets},
			'hunts': base == 'HunterCollector',
			# Collector.begin_working plays the first one at the collector
			'sounds': [Path(f).name for f in ((components(data).get('AmbientSoundComponent') or {}).get('soundfiles') or [])],
			'velocity': data.get('velocity'),
		}
		if base == 'SettlerCollector':  # the merchants' hygiene: the fork's list predates the public bath
			units[name]['allowed'] = units[name]['allowed'] + ['BUILDINGS.PUBLIC_BATH']
		if base == 'WildAnimal':  # a species: its food, meat, speed and lifespan
			producer = components(data).get('ProducerComponent', {})
			line = next(iter(producer.get('productionlines', {}).values()))
			units[name]['animal'] = {
				'radius': data['radius'], 'lifespan': data.get('lifespan'),
				'digest_when_full': producer.get('digest_when_full', False),
				'time': line.get('time', 1),
				'consumes': {str(res[r.removeprefix('RES.')]): -a for r, a in line.get('consumes', [])},
				'produces': {str(res[r.removeprefix('RES.')]): a for r, a in line.get('produces', [])},
				'id': data['id'].removeprefix('UNITS.'),
			}

	# Art tried out on this machine only: local_art.json (not in git) names a folder of the
	# UH checkout per unit, <set>/<action>/<rotation>/*.png, 500 ms a cycle as the others.
	local = Path(__file__).resolve().parent.parent / 'local_art.json'
	local_art = json.loads(local.read_text()) if local.exists() else {}
	local_nature = {}  # tree set -> extra actions, see below
	# "sets": {set id: {"folder": ..., "seconds": {action: one cycle}}} redraws a set wherever a
	# unit uses it (actions the folder lacks keep the old images; a cycle is 0.5 s if not given)
	for set_id, spec in local_art.pop('sets', {}).items():
		for unit in units.values():
			if set_id not in unit['sets']:
				continue
			for action in sorted((uh / spec['folder']).iterdir()):
				if action.name not in unit['sets'][set_id]:
					continue
				cycle = spec.get('seconds', {}).get(action.name, 0.5)
				for rotation in sorted(action.iterdir()):
					files = sorted(rotation.glob('*.png'))
					step = cycle / len(files)
					unit['sets'][set_id][action.name][rotation.name] = animation(
						uh, {str(f.relative_to(uh)): [step * (i + 1)] for i, f in enumerate(files)}, packer)
	# "nature": {tree set: {"folder": ..., "seconds": {action: one play}}} adds actions to a
	# tree (e.g. "gust" for wind.gd); <action>/<rotation>/*.png
	for set_id, spec in local_art.pop('nature', {}).items():
		for action in sorted(p for p in (uh / spec['folder']).iterdir() if p.is_dir()):
			cycle = spec.get('seconds', {}).get(action.name, 0.5)
			by_rotation = {}
			for rotation in sorted(p for p in action.iterdir() if p.is_dir()):
				files = sorted(rotation.glob('*.png'))
				step = cycle / len(files)
				by_rotation[rotation.name] = animation(
					uh, {str(f.relative_to(uh)): [step * (i + 1)] for i, f in enumerate(files)}, packer)
			local_nature[set_id] = local_nature.get(set_id, {}) | {action.name: by_rotation}
	if local_art:
		for name, folder in local_art.items():
			actions = {}
			for action in sorted((uh / folder).iterdir()):
				actions[action.name] = {}
				for rotation in sorted(action.iterdir()):
					files = sorted(rotation.glob('*.png'))
					step = 0.5 / len(files)
					actions[action.name][rotation.name] = animation(
						uh, {str(f.relative_to(uh)): [step * (i + 1)] for i, f in enumerate(files)}, packer)
			set_id = Path(folder).name
			units[name]['sets'][set_id] = actions
			# the sailors' stay, the others take it
			units[name]['level_weights'] = [units[name]['weights']] + [{set_id: DEFAULT_WEIGHT}] * (len(TIERS) - 1)

	# the player's ship (UNITS.PLAYER_SHIP = the huker) with its owner colour mask
	def ship_unit(yaml_file):
		"""A player's ship: speed, hold, images and (if it has one) the owner colour mask."""
		ship_data = yaml.safe_load((objects / 'units/ships' / yaml_file).read_text())
		ship_set = next(iter(ship_data['actionsets']['TIER.SAILORS']))
		storage = components(ship_data)['StorageComponent']['PositiveTotalNumSlotsStorage']
		health = components(ship_data).get('HealthComponent', {})
		unit = {'name': ship_data['name'], 'velocity': ship_data['velocity'], 'radius': ship_data['radius'],
		        'maxhealth': health.get('maxhealth') if isinstance(health, dict) else None,
		        'fighting': ship_data['baseclass'] in ('fightingship.FightingShip', 'pirateship.PirateShip'),
		        'limit': storage['limit'], 'slots': storage['slotnum'], 'actions': {}, 'masks': {},
		        'uid': unit_ids[ship_data['id'].removeprefix('UNITS.')],  # gui images, thumbnails
		        'tooltip': display_name(ship_data.get('tooltip_text'))}
		overlay = components(ship_data).get('ColorOverlayComponent', {}).get('overlays', {}).get(ship_set)
		# the destroyed ship going under and the frigate's broadsides (combat)
		for action in ('sink', 'fire_left', 'fire_right'):
			if action in actionsets[ship_set]:
				unit['actions'][action] = anim_rotations(ship_set, action, trim=True)
		# the pirate has two looks (as_pirate0, as_pirate1), one picked per ship
		unit['looks'] = [{a: anim_rotations(other, a, trim=a == 'sink') for a in ('idle', 'move', 'sink')
		                  if a in actionsets[other]}
		                 for other in list(ship_data['actionsets']['TIER.SAILORS'])[1:]]
		for action in ('idle', 'move'):
			unit['actions'][action] = anim_rotations(ship_set, action)
			if overlay:
				order, mask_action, _src, (_target, opacity) = overlay[action][0]
				unit['masks'][action] = {
					r: packer.add(uh / next(iter(f)), owner_mask(uh / next(iter(f)), opacity),
					              key=f'mask:{next(iter(f))}')
					for r, f in actionsets[ship_set][mask_action].items()}
		return unit

	def bar_y(set_id, fallback):
		"""Ship._health_bar_y (healthbar.unit_health_bar_y): just above the visible ship. The
		fork fits only the huker so; the frigate and the pirate keep FightingShip's fixed
		-190 there, far above their masts. The port fits every ship."""
		heights = []
		for action in ('idle', 'color_idle'):
			for frames in actionsets[set_id].get(action, {}).values():
				for f in frames:
					path = hd_path(uh / f)
					scale = 0.5 if HD_MARK in path.name else 1.0
					with Image.open(path) as image:
						bounds = image.getchannel('A').point(lambda a: 255 if a > 32 else 0).getbbox()
						if bounds:
							heights.append(round(image.width * scale) // 4 - round(image.height * scale)
							               + round(bounds[1] * scale) - 4)
		return min(heights) if heights else fallback

	ship = ship_unit('huker.yaml')
	ship_units = {'HUKER_SHIP': ship, 'FRIGATE': ship_unit('frigate.yaml'), 'PIRATE_SHIP': ship_unit('pirate.yaml')}
	# ours: a warship full of guns, powder and crew has a small hold (UH: the huker's 4 slots, 120)
	ship_units['FRIGATE'].update({'limit': FRIGATE_HOLD_LIMIT, 'slots': FRIGATE_HOLD_SLOTS})
	for u in ship_units.values():
		set_id = next(iter(yaml.safe_load((objects / 'units/ships' / {'Huker': 'huker.yaml', 'Frigate': 'frigate.yaml',
		                                   'Pirate': 'pirate.yaml'}[u['name']]).read_text())['actionsets']['TIER.SAILORS']))
		u['bar_y'] = bar_y(set_id, -190 if u['fighting'] else -150)
	# weapons (game.sql table weapon) and the effects of cannon fire (CombatEffects)
	weapons = {}
	for m in re.finditer(r'INSERT INTO "weapon" VALUES\(([^)]*)\);', (uh / 'content/game.sql').read_text()):
		f = [v.strip().strip("'") for v in m[1].split(',')]
		weapons[f[0]] = {'type': f[1], 'damage': float(f[2]), 'min_range': int(f[3]), 'max_range': int(f[4]),
		                 'cooldown': float(f[5]), 'speed': float(f[6]), 'radius': int(f[7]), 'stackable': f[8] == '1'}
	combatfx = {a: anim_rotations('as_combatfx0', a, trim=True) for a in actionsets['as_combatfx0']}
	# view decoration (wakes.py, seagulls.py): foam at the bows and behind the sterns, gulls
	foam = {a: anim_rotations('as_foam0', a, trim=True) for a in actionsets['as_foam0']}
	seagull = {a: anim_rotations('as_seagull0', a, trim=True) for a in actionsets['as_seagull0']}
	# Ship._update_buoy: the buoy at the move target, always "as_buoy0+idle+45"
	buoy = animation(uh, actionsets['as_buoy0']['idle']['45'], packer, trim=True)
	pirate_ship_names = re.findall(r'INSERT INTO "shipnames" VALUES\(\'([^\']+)\',\s*\d+,\s*1,',
	                               (uh / 'content/names.sql').read_text())
	ship_names = re.findall(r'INSERT INTO "shipnames" VALUES\(\'([^\']+)\',\s*1,',
	                        (uh / 'content/names.sql').read_text())
	# the free trader's ship (UNITS.TRADER_SHIP), no owner colour
	trader_data = yaml.safe_load((objects / 'units/ships/trader.yaml').read_text())
	trader_set = next(iter(trader_data['actionsets']['TIER.SAILORS']))
	trader = {'velocity': trader_data['velocity'], 'radius': trader_data['radius'],
	          'actions': {a: anim_rotations(trader_set, a) for a in ('idle', 'move')}}
	colors = re.findall(r'INSERT INTO "colors" VALUES\(\'(\w+)\',\s*(\d+),\s*(\d+),\s*(\d+)',
	                    (uh / 'content/game.sql').read_text())
	player_color = [int(c) / 255 for c in colors[0][1:]]
	# CityInfo owner_emblem: settlement_<colour name>.png of the player's colour
	(out / 'gui').mkdir(exist_ok=True)
	shutil.copyfile(uh / f'content/gui/icons/widgets/cityinfo/settlement_{colors[0][0]}.png',
	                out / 'gui/settlement_emblem.png')
	# PlayerDataSelection: every colour (name, id, rgb) and its emblem
	player_colors = []
	(out / 'gui/emblems').mkdir(exist_ok=True)
	for name, r, g, b in colors:
		player_colors.append({'name': name, 'id': len(player_colors) + 1, 'rgb': [int(r) / 255, int(g) / 255, int(b) / 255]})
		shutil.copyfile(uh / f'content/gui/icons/widgets/cityinfo/settlement_{name}.png',
		                out / f'gui/emblems/settlement_{name}.png')

	buildings = {}
	kinds = {yaml.safe_load((objects / 'buildings' / f).read_text())['id']: name
	         for name, f in BUILDINGS.items()}
	for name, yaml_file in BUILDINGS.items():
		data = yaml.safe_load((objects / 'buildings' / yaml_file).read_text())
		data['tier'] = TIER_FIX.get(name, data.get('tier'))
		for (fix_name, line), tiers in LEVEL_FIX.items():
			if fix_name == name:
				components(data)['ProducerComponent']['productionlines'][line]['level'] += tiers
		b = buildings[name] = building_data(data, res, unit_names, kinds)
		if name in TOOLTIP_FIX:
			b['tooltip'] = TOOLTIP_FIX[name]
		weights = yaml_action_sets(objects / 'buildings' / yaml_file)
		if name in SET_OVERRIDE:
			weights = {SET_OVERRIDE[name]: DEFAULT_WEIGHT}
		first_set = next(iter(weights))
		b['weights'] = weights
		# image sets per tier (Building.update_action_set_level); the first is the one above
		b['level_weights'] = [weights]
		for t in TIERS[1:]:
			# a tier without own images keeps the look of the one before (update_action_set_level
			# with exact_level: no change)
			if t in data.get('actionsets', {}):
				b['level_weights'].append({k: WEIGHT_FIX.get((name, t, k), DEFAULT_WEIGHT if w is None else w)
				                           for k, w in data['actionsets'][t].items()})
				b['level_weights'][-1] |= {k: weight for k, (bn, tier, _, _, weight) in EXTRA_VARIANTS.items()
				                           if bn == name and tier == t}
			elif any(bn == name and tier == t for bn, tier, *_ in EXTRA_VARIANTS.values()):
				# a tier the fork draws nothing for that has a look of ours
				b['level_weights'].append({k: weight for k, (bn, tier, _, _, weight) in EXTRA_VARIANTS.items()
				                           if bn == name and tier == t})
			else:
				b['level_weights'].append(b['level_weights'][-1])
		# sorted: a plain set's order changes from run to run (PYTHONHASHSEED), and with it
		# the atlas packing
		all_sets = sorted({k for level in b['level_weights'] for k in level})
		# BasicBuilding._health_bar_y: just below the top of the image (HD: of what is drawn)
		b['bar_y'] = {}
		for set_id in all_sets:
			acts = actionsets[set_id]
			frames = acts.get('idle') or next(iter(acts.values()))
			first = frames['45'] if '45' in frames else next(iter(frames.values()))
			path = uh / min(first, key=lambda f: float(first[f][0]))
			path = hd_path(path)
			scale = 0.5 if HD_MARK in path.name or set_id in EXTRA_FRAMES else 1.0
			with Image.open(path) as image:
				y = round(image.width * scale) // 4 - round(image.height * scale)
				if scale == 1.0:
					y += 12
				else:
					bounds = image.getchannel('A').point(lambda a: 255 if a > 32 else 0).getbbox()
					y = y + round(bounds[1] * scale) - 4 if bounds else y + 12
			b['bar_y'][set_id] = y
		# idle, or work for the main square; a square cut by its depth maps (split_animation)
		# has its flat parts here and the full first frame in 'ghost' (placing, the menu)
		cut = [s for s in all_sets if (DEPTH / s).is_dir()]
		b['sets'] = {s: {r: split_animation(uh, f, depth_labels(DEPTH / s / f'{r}.png'), packer)
		                 for r, f in actionsets[s][next(iter(actionsets[s]))].items()}
		             if s in cut else anim_rotations(s, next(iter(actionsets[s]))) for s in all_sets}
		if cut:
			b['ghost'] = {s: {r: packer.add(uh / min(f, key=lambda x: float(f[x][0])))
			                  for r, f in actionsets[s][next(iter(actionsets[s]))].items()} for s in cut}
		# shown while producing (Producer._on_production_change), e.g. the sheep on a pasture
		b['work'] = {s: anim_rotations(s, 'work') for s in all_sets
		             if 'work' in actionsets[s] and next(iter(actionsets[s])) != 'work'}
		# shown while its storage is full (inventory_full -> idle_full), e.g. ripe potatoes
		b['full'] = {s: anim_rotations(s, 'idle_full') for s in all_sets if 'idle_full' in actionsets[s]}
		b['rotations'] = b['ghost'][first_set] if first_set in cut else \
			{r: a['frames'][0] for r, a in b['sets'][first_set].items()}
		overlays = components(data).get('InventoryOverlayComponent', {}).get('overlays', {})
		b['overlays'] = {  # per image set: resource -> [[amount, image or None], ...]
			set_name: {str(res[r.removeprefix('RES.')]): [[n, a and rotations(set_name, a)] for n, a in steps]
			           for r, steps in overlays[set_name].get('idle', {}).items()}
			for set_name in overlays if set_name in all_sets}
	buildings['farm']['productions'].append(EXTRA_FARM_LINE)
	buildings['tobacconist']['productions'][0].update(TOBACCONIST_LINE)
	buildings['doctor']['productions'].append(DOCTOR_VISITS_LINE)
	buildings['pavilion']['productions'].append(CHAPEL_CANDLES_LINE)
	honey = [i for i, l in enumerate(buildings['pastryshop']['productions']) if l['consumes'] == {'60': 1}]
	assert len(honey) == 1, 'the pastry shop\'s honeycomb line changed'
	buildings['pastryshop']['productions'][honey[0]] = dict(PASTRY_SUGAR_LINE)
	buildings['pastryshop']['productions'].append(dict(PASTRY_CANDLES_LINE))
	buildings['pavilion']['storage']['56'] = 4
	buildings['pavilion']['collectors'] = {'BuildingCollector': 1}
	buildings['pavilion']['radius'] = buildings['tavern']['radius']  # where its carrier fetches them
	buildings['tent']['recolours'] = {k: [k, *others] for k, others in MERCHANT_COLOURS.items()}
	buildings['pavilion']['recolours'] = {'as_cathedral_gnemegorl0': list(MERCHANT_CHURCHES)}
	buildings['tent']['productions'].append(EXTRA_TENT_LINE)
	buildings['tent']['storage']['91'] = 1
	buildings['tent']['productions'] += EXTRA_TENT_FOOD
	buildings['tent']['storage'].update({MEAT: 1, BREAD: 1})
	for kind, (good, n, tooltip) in FOOD_MAKERS.items():
		b = buildings[kind]
		for p in b['productions']:
			if '5' in p['produces']:
				p['produces'] = {good: n}
		b['storage'][good] = b['storage'].pop('5')
		b['tooltip'] = tooltip
	buildings['farm']['storage'].update(EXTRA_FARM_STORAGE)
	# the farm keeps the lines of the fields ported so far (pasture: lamb wool -> wool)
	from_fields = {r for b in buildings.values() if b['field'] for p in b['productions'] for r in p['produces']}
	for b in buildings.values():
		if b['fields_only']:
			b['productions'] = [p for p in b['productions'] if set(p['consumes']) <= from_fields]
	tree_yaml = yaml.safe_load((objects / 'buildings/tree.yaml').read_text())
	buildings['tree'] = building_data(tree_yaml, res, unit_names)

	nature = {}
	for name, (yaml_file, actions) in NATURE.items():
		weights = yaml_action_sets(objects / 'buildings' / yaml_file)
		nature[name] = {
			'weights': weights,
			# a tree's 'gust' (wind.gd) where the set has one
			'sets': {s: {a: anim_rotations(s, a) for a in actions + ('gust',) if a in actionsets[s]} for s in weights},
		}
	for set_id, actions in local_nature.items():
		for kind in nature.values():
			if set_id in kind['sets']:
				kind['sets'][set_id].update(actions)

	# the wooden tower's selection shows where it fires (its cannons reach 15), not its
	# radius of 9 (our port's choice, the user's wish 2026-11-21)
	if 'woodentower' in buildings:
		buildings['woodentower']['radius'] = 15
		# the port's: towers cost upkeep (the fork's 10 a month; a ring of them, cheap, kept every
		# ship away, his remark 2026-12-27; also sim.TOWER_SPACING)
		buildings['woodentower']['running_cost'] = TOWER_RUNNING_COST
		buildings['woodentower']['cost_inactive'] = TOWER_INACTIVE_COST  # switched off (sim.toggle_tower)
	resources = {}
	for m in re.finditer(r'INSERT INTO "resource" VALUES\(\s*(\d+), \'([^\']+)\',\s*([^,]+),\s*(\d),\s*(\d)',
	                     (uh / 'content/game.sql').read_text()):
		# value: gold per ton when trading (db.get_res_value)
		value = 0.0 if m[3].strip() == 'NULL' else float(m[3])
		resources[m[1]] = {'name': m[2], 'tradeable': m[4] == '1', 'value': value,
		                   'inventory': m[5] == '1'}  # shown_in_inventory
	resources.update(EXTRA_RESOURCES)
	new_pictures = gui_pictures(out, uh)
	new_buildmenu = buildmenu_icons(out)
	gui_icons = {name: packer.add(new_pictures.get(path.removeprefix('content/gui/'), uh / path))
	             for name, path in GUI_ICONS.items()}
	new_icons = resource_icons(out, uh)
	# the top bar's icons and those of every good the ported production lines use (panel)
	used = {int(r) for b in buildings.values() for p in b['productions']
	        for r in list(p['consumes']) + list(p['produces'])}
	used |= {int(r) for r, v in resources.items() if v['tradeable']}  # the trade slots' menu
	for r in sorted(set(ICONS) | used):
		path = uh / f'content/gui/icons/resources/32/{r:03d}.png'
		if str(r) in EXTRA_RESOURCES:
			path = EXTRAS / EXTRA_ICONS[f'resources/32/{r:03d}.png']
		if str(r) in new_icons:
			path = new_icons[str(r)][0]
		if path.exists():
			resources[str(r)]['icon'] = packer.add(path)
	# sound (horizons/engine/sound.py, ambientsoundcomponent.py): the effects, the music with
	# its measured loudness, the message speech (en); gen/audio/tracks.json is read by the
	# menu too (before the world)
	audio = out / 'audio'
	for sub in ('sounds', 'sounds/events', 'sounds/events/scenario', 'music', 'music/menu'):
		(audio / sub).mkdir(parents=True, exist_ok=True)
		for f in sorted((uh / 'content/audio' / sub).glob('*.ogg')):
			if not (audio / sub / f.name).exists() or (audio / sub / f.name).stat().st_size != f.stat().st_size:
				shutil.copyfile(f, audio / sub / f.name)
	shutil.copyfile(EXTRAS / 'chickens.ogg', audio / 'sounds/chickens.ogg')
	for group in ('new_world', 'new_settlement'):
		src = uh / 'content/audio/voice/en/0' / group
		(audio / 'voice' / group).mkdir(parents=True, exist_ok=True)
		for f in sorted(src.glob('*.ogg')):
			shutil.copyfile(f, audio / 'voice' / group / f.name)
	tracks = yaml.safe_load((uh / 'content/audio/music/tracks.yaml').read_text()) or {}
	# tracks added here (art/music: the fork is frozen), beside the fork's
	our_music = Path(__file__).resolve().parent.parent / 'art' / 'music'
	tracks |= yaml.safe_load((our_music / 'tracks.yaml').read_text()) or {}
	for f in sorted(our_music.glob('*.ogg')):
		shutil.copyfile(f, audio / 'music' / f.name)
	game_sql = (uh / 'content/game.sql').read_text()
	sound_files = {int(i): Path(f).name for i, f in
	               re.findall(r'^INSERT INTO "sounds" VALUES\(\s*(\d+),\s*\'([^\']+)\'\);', game_sql, re.M)}
	sounds_special = {t: sound_files[int(i)] for t, i in
	                  re.findall(r'INSERT INTO "sounds_special" VALUES\(\'(\w+)\',\s*(\d+)\);', game_sql)}
	(audio / 'tracks.json').write_text(json.dumps({
		'specials': sounds_special,  # clicks in the menu too, before the world is loaded
		'ingame': sorted(f.name for f in [*(uh / 'content/audio/music').glob('*.ogg'), *our_music.glob('*.ogg')]),
		'battle': BATTLE_MUSIC,  # played while the player fights (audio.gd), not among the others
		'menu': sorted('menu/' + f.name for f in (uh / 'content/audio/music/menu').glob('*.ogg')),
		'tracks': tracks}, indent=1))
	balance = sqlite3.connect(':memory:')
	balance.executescript((uh / 'content/balance.sql').read_text())
	start = dict(balance.execute('SELECT resource, amount FROM start_resources').fetchall())
	start_gold = balance.execute('SELECT amount FROM player_start_res WHERE resource = 1').fetchone()[0]
	capacity = dict(balance.execute('SELECT type, size FROM storage_building_capacity').fetchall())
	building_ids = read_constants(uh / 'horizons/constants.py', 'BUILDINGS') | EXTRA_BUILDING_IDS
	game = (uh / 'content/game.sql').read_text()
	tier_rows = re.findall(
		r'INSERT INTO "tier" VALUES\(\d+, \'(\w+)\',\s*(\d+),\s*(\d+)\);', game)
	tiers = [[int(t), int(m)] for _, t, m in tier_rows]
	tier_names = [n for n, _, _ in tier_rows][:len(TIERS)]  # the ported ones
	balance_values = dict(balance.execute('SELECT name, value FROM balance_values').fetchall())
	for b in buildings.values():
		if b['storage'] == 'settlement':
			b['capacity'] = capacity.get(building_ids[b['id'].removeprefix('BUILDINGS.')], 0)
	# related_buildings (game.sql): tree for the lumberjack, pasture for the farm, ...; the
	# build tool shows their ranges and highlights them in range (only ported kinds)
	kind_of = {building_ids[b['id'].removeprefix('BUILDINGS.')]: k for k, b in buildings.items()}
	for b in buildings.values():
		b['related'] = []
		b['related_menu'] = []  # BuildRelatedTab: show_in_menu = 1
		b['bid'] = building_ids[b['id'].removeprefix('BUILDINGS.')]
	for owner, related, menu in re.findall(
			r'INSERT INTO "related_buildings" VALUES\(\s*(\d+),\s*(\d+),\s*(\d)', game):
		if int(owner) in kind_of and int(related) in kind_of:
			buildings[kind_of[int(owner)]]['related'].append(kind_of[int(related)])
			if menu == '1':
				buildings[kind_of[int(owner)]]['related_menu'].append(kind_of[int(related)])

	for b, l in (('farm', 'chickenrun'),):  # the port's own field of the farm
		buildings[b]['related'].append(l)
		buildings[b]['related_menu'].append(l)
	for b in buildings.values():
		b['related_menu'] = [k for k in b['related_menu'] if k not in NOT_OFFERED]

	# the build menu (horizons/gui/tabs/buildtabs.py, build_menu_per_tier.yaml): one tab per
	# tier, rows of a headline and up to four buildings; only ported buildings (and the
	# trail) are listed. Icons are copied to gen/gui/ (UH content/gui/icons/buildmenu).
	gui = out / 'gui'
	(gui / 'greyscale').mkdir(parents=True, exist_ok=True)
	kind_of[building_ids['TRAIL']] = 'trail'
	# the scenarios first: their logbook's pictures are the fork's (e.g. a good's icon), and the
	# pictures drawn anew below must replace them in gen/gui, not the other way round
	write_scenarios(uh, out, res, unit_ids, building_ids, kind_of)
	menu_text = (objects / 'gui_buildmenu/build_menu_per_tier.yaml').read_text()
	# our port's choice (the user's, 2026-11-21): the player may build the wooden tower too;
	# in the fork only computer players build it, its menu entry is commented out
	menu_text = re.sub(r'#(\s*- BUILDINGS\.WOODEN_TOWER)\b.*', r'\1', menu_text)
	# and the cannon foundry, which makes the cannons for it and the frigate (same wish)
	menu_text = re.sub(r'#(\s*- BUILDINGS\.CANNON_FOUNDRY)\b.*', r'\1', menu_text)
	menu_yaml = yaml.safe_load(menu_text)
	# the citizens' tab: the fork's second "Fields" row also held the stone pit, the stonemason
	# and the pigsty; the brewery (on the settlers' tab, with nothing to brew before the
	# citizens' hop fields) moves to the citizens' companies, in a row of its own after theirs
	# (four fit a row; the build menu shows one label for both), the hop field to the fields
	menu_yaml['tab3'][-1].remove('BUILDINGS.BREWERY')
	tab4 = menu_yaml['tab4']
	fields2 = next(i for i, row in enumerate(tab4) if isinstance(row, list) and 'BUILDINGS.HOP_FIELD' in row)
	tab4[fields2:fields2 + 1] = [
		['_ Fields', 'BUILDINGS.HOP_FIELD', 'BUILDINGS.PIGSTY'],
		['_ Mining', 'BUILDINGS.STONE_PIT', 'BUILDINGS.STONEMASON']]
	companies = next(i for i, row in enumerate(tab4) if isinstance(row, list) and row and row[0] == '_ Companies')
	tab4.insert(companies + 1, ['_ Companies', 'BUILDINGS.BREWERY'])
	build_menu_classes = menu_per_class(objects, building_ids, kind_of)
	build_menu = []
	for tab, tabdata in sorted(menu_yaml.items()):
		if tab == 'meta':
			continue
		entry = {'icon': None, 'rows': []}
		for item in tabdata:
			if isinstance(item, dict) and 'icon' in item:
				entry['icon'] = item['icon'].rsplit('/', 1)[-1]  # tier1 -> tier/tier1_{u,a,h}.png
			elif isinstance(item, list):
				row = {'label': '', 'kinds': []}
				for e in item:
					if isinstance(e, str) and e.startswith('BUILDINGS.'):
						bid = building_ids[e.removeprefix('BUILDINGS.')]
						if bid in kind_of:
							row['kinds'].append(kind_of[bid])
							for sub, name in (('', f'{bid:03d}.png'), ('', f'{bid:03d}_h.png'),
							                  ('greyscale/', f'{bid:03d}.png')):
								_buildmenu_icon(uh, gui, new_buildmenu, bid, sub, name)
							row.setdefault('ids', []).append(bid)
					elif isinstance(e, str):
						row['label'] = display_name(e)
				entry['rows'].append(row)
		build_menu.append(entry)
		for state in 'uah':
			shutil.copyfile(uh / f'content/gui/icons/tabwidget/buildmenu/tier/{entry["icon"]}_{state}.png',
			                gui / f'{entry["icon"]}_{state}.png')
	# the chicken run: the pioneers' services have no room in "Fields" (four a row), so a row of its own
	build_menu[1]['rows'].append({'label': 'Animals', 'kinds': ['chickenrun'], 'ids': [150]})
	for entry in build_menu:
		animals_row(entry)
		only_offered(entry)
	for b in buildings.values():  # the related buildings' buttons use the build menu icons too
		for sub, name in (('', f'{b["bid"]:03d}.png'), ('', f'{b["bid"]:03d}_h.png')):
			_buildmenu_icon(uh, gui, new_buildmenu, b['bid'], sub, name)
	for src in ('images/buttons/buildmenu_button_bg.png', 'images/buttons/buildmenu_button_bg_bw.png',
	            'icons/widgets/minimap/build.png', 'icons/widgets/minimap/build_h.png',
	            'icons/widgets/minimap/tear.png', 'icons/widgets/minimap/tear_h.png',
	            'icons/widgets/minimap/gamemenu.png', 'icons/widgets/minimap/gamemenu_h.png',
	            'icons/widgets/minimap/rotate_left.png', 'icons/widgets/minimap/rotate_left_h.png',
	            'icons/widgets/minimap/rotate_right.png', 'icons/widgets/minimap/rotate_right_h.png',
	            'images/background/hr.png',
	            # the fork's HUD (minimap.xml, resource_overview_bar_*.xml, city_info.xml, TabBG)
	            'images/background/widgets/map_bg.png', 'images/background/widgets/res_bg.png',
	            'images/background/widgets/res_mon_bg.png', 'images/background/widgets/res_extra_bg.png',
	            'images/background/widgets/resbar_stats_bottom.png', 'images/resbar_stats/scales_icon.png',
	            'images/background/widgets/cityinfo_left.png', 'images/background/widgets/cityinfo_fill.png',
	            'images/background/widgets/cityinfo_right.png', 'icons/widgets/cityinfo/inhabitants.png',
	            'images/tabwidget/main_bg_top.png', 'images/tabwidget/main_bg_fill.png',
	            'images/tabwidget/main_bg_bottom.png', 'images/tabwidget/tab_dark.png',
	            'images/tabwidget/tab_active_xxl.png', 'images/buttons/glass_small.png',
	            'images/buttons/glass_big.png') + tuple(
	            f'icons/widgets/minimap/{n}{h}.png' for n in ('speed_up', 'speed_down', 'zoom_in', 'zoom_out',
	                                                          'captainslog', 'diplomacy') for h in ('', '_h')) + tuple(
	            f'icons/widgets/minimap/{n}_bw.png' for n in ('speed_up', 'speed_down', 'zoom_in', 'zoom_out')):
		shutil.copyfile(uh / 'content/gui' / src, gui / src.rsplit('/', 1)[-1])
	# building tabs (horizons/gui/tabs): tab icons, production line images, fill bars
	for sub in ('icons/tabwidget', 'icons/templates/production', 'images/animations/cogs/large',
	            'images/animations/cogs/small',
	            'images/resbar_stats', 'icons/templates/happiness', 'images/buttons/upgrade', 'icons/ship',
	            'images/objects/ships', 'images/objects/ships/116', 'icons/thumbnails',
	            'images/buttons/actions/light', 'icons/units/stances', 'images/cursors',
	            'icons/resources/32', 'icons/resources/32/greyscale',
	            'images/tabwidget/emblems'):  # the diplomacy tabs (one per player colour)
		if (uh / 'content/gui' / sub).is_dir():
			shutil.copytree(uh / 'content/gui' / sub, gui / sub, dirs_exist_ok=True)
	for name, src in EXTRA_ICONS.items():
		if not name.startswith('resources/') and int(name.split('/')[-1][:3]) in new_buildmenu:
			bid = int(name.split('/')[-1][:3])  # the chicken run's build menu icon drawn anew
			_buildmenu_icon(uh, gui, new_buildmenu, bid, name.rpartition('/')[0] + '/' if '/' in name else '',
			                name.split('/')[-1])
			continue
		shutil.copyfile(EXTRAS / src, gui / ('icons/' + name if name.startswith('resources/') else name))
	for r, (colour, grey) in new_icons.items():
		for suffix in ('', '@2x'):
			shutil.copyfile(colour.with_name(colour.stem + suffix + '.png'),
			                gui / f'icons/resources/32/{int(r):03d}{suffix}.png')
			shutil.copyfile(grey.with_name(grey.stem + suffix + '.png'),
			                gui / f'icons/resources/32/greyscale/{int(r):03d}{suffix}.png')
	for src in ('icons/resources/running_costs.png', 'icons/resources/cap_util.png',
	            'images/tabwidget/green_line.png', 'images/buttons/msg_button.png',
	            'images/background/widgets/progressbar_fill.png', 'images/background/inv_bg.png',
	            'images/background/bar_bg.png', 'icons/widgets/cityinfo/inhabitants_small.png',
	            'icons/widgets/cityinfo/house_small.png', 'images/tabwidget/icon_trade_ship.png',
	            'images/tabwidget/icon_trade_settlement.png', 'images/buttons/msg_button_h.png',
	            'images/buttons/msg_button_d.png', 'images/buttons/msg_button_small.png', 'images/tabwidget/ship_to_warehouse.png',
	            'images/tabwidget/warehouse_to_ship.png', 'images/tabwidget/red_line.png', 'icons/resources/none_gray.png',
	            # the map editor's settings tab (TabInterface's default icon)
	            'images/tabwidget/tab_a.png', 'images/tabwidget/tab_h.png', 'images/tabwidget/tab_u.png',
	            'icons/resources/none.png', 'images/background/square_80.png',
	            'images/background/square_120.png',
	            # the trade route entries (route_entry.xml)
	            'images/buttons/up_15.png', 'images/buttons/up_15_h.png', 'images/buttons/delete_small.png',
	            'images/buttons/delete_small_h.png', 'images/buttons/down_15.png', 'images/buttons/down_15_h.png',
	            # the logbook's page arrows (captains_log.xml)
	            'images/buttons/parrow_left.png', 'images/buttons/parrow_left_h.png',
	            'images/buttons/parrow_left_bw.png', 'images/buttons/parrow_right.png',
	            'images/buttons/parrow_right_h.png', 'images/buttons/parrow_right_bw.png',
	            # the logbook's leather book (light menu theme)
	            'images/background/book.png',
	            # ProductionFinishedIconManager: under the produced good's icon
	            'images/background/produced_notification.png',
	            # RenameImageButton (the statistics lists)
	            'images/background/rename_feather_20.png', 'images/background/rename_feather_20_h.png'):
		(gui / src).parent.mkdir(parents=True, exist_ok=True)
		shutil.copyfile(uh / 'content/gui' / src, gui / src)
	# the menu theme (horizons/gui/style.py): dialog cards light and dark, the action buttons
	# (OkButton, CancelButton, DeleteButton, reset) per theme, the pause menu's icons
	for sub in ('images/background/cards', 'images/buttons/actions', 'icons/mainmenu'):
		shutil.copytree(uh / 'content/gui' / sub, gui / sub, dirs_exist_ok=True)
	# the pictures drawn anew in place of the fork's (after all the copying above), each with its
	# @2x.png beside it (guitex.gd: shown when the interface is larger); also where the HUD keeps a
	# copy under the file name alone (gen/gui/res_bg.png)
	for rel, picture in new_pictures.items():
		original = (uh / 'content/gui' / rel).read_bytes()
		for dest in (gui / rel, gui / rel.rsplit('/', 1)[-1]):
			if dest.exists() and (dest == gui / rel or dest.read_bytes() == original):
				shutil.copyfile(picture, dest)
				shutil.copyfile(picture.with_name(picture.stem + '@2x.png'), dest.with_name(dest.stem + '@2x.png'))
	# the game's icon (window and Windows program): the fork's ttu_32.png and
	# to-the-unknown.ico stop at 48 px and look blurred when a file manager shows them big,
	# so cut the medallion from the logo instead (development/make_logo.py at half size:
	# centre (148, 134), brass ring edge 122)
	medallion = Image.open(uh / 'content/gfx/ttu.png').convert('RGBA').crop((26, 12, 270, 256))
	medallion = medallion.resize((256, 256), Image.LANCZOS)
	medallion.save(gui / 'icon.png')
	medallion.save(gui / 'icon.ico', sizes=[(16, 16), (32, 32), (48, 48), (64, 64),
	                                       (128, 128), (256, 256)])
	for font in ('LinLibertine.ttf', 'LinLibertineB.ttf', 'LinLibertineBI.ttf', 'LinLibertineC.ttf',
	             'LinLibertineI.ttf'):
		shutil.copyfile(uh / 'content/fonts' / font, gui / font)
	# player settlement names (SettlementNameComponent: citynames for_player = 1)
	city_names = re.findall(r'INSERT INTO "citynames" VALUES\(\'((?:[^\']|\'\')+)\',\s*\d+,\s*1,',
	                        (uh / 'content/names.sql').read_text())
	# AI players' names (ainames, locale NULL or English: db.get_random_ai_name)
	ai_names = [n.replace("''", "'") for n, loc in re.findall(
		r'INSERT INTO "ainames" VALUES\("([^"]+)",\s*(NULL|"[^"]*")\)', (uh / 'content/names.sql').read_text())
		if loc in ('NULL', '"en"')]

	# roads are buildings too: each tier with own images gives them its look (trail, gravel
	# path, stone path); a tier without them keeps the one before
	trail_sets = yaml.safe_load((objects / 'buildings/trail.yaml').read_text())['actionsets']
	road_levels, road_set = [], ROAD_SET
	for t in TIERS:
		road_set = next(iter(trail_sets[t])) if t in trail_sets else road_set
		road_levels.append({a: {r: still(uh, f, packer) for r, f in rots.items()}
		                    for a, rots in actionsets[road_set].items()})
	road = road_levels[0]
	litter = rotations(LITTER_SET, 'idle')

	status = {name: animation(uh, actionsets[set_id]['idle']['45'], packer)
	          for name, set_id in STATUS_ICONS.items()}
	# the port's: a building stopped for want of gold (sim._unpaid_month), art/unpaid-icon
	unpaid = Path(__file__).resolve().parent.parent / 'art/unpaid-icon/as_unpaid/idle'
	unpaid_time = int(next(unpaid.glob('tm_*')).name.split('_')[1])
	unpaid_frames = sorted((unpaid / '45').glob(f'*{HD_MARK}.png'))
	status['unpaid'] = animation(uh, {os.path.relpath(f, uh): [i * unpaid_time / 1000 / len(unpaid_frames)]
	                                  for i, f in enumerate(unpaid_frames, 1)}, packer)
	# messages (UH MessageWidget): text, icon and how long they stay, from game.sql
	game_sql = (uh / 'content/game.sql').read_text()
	texts = dict(re.findall(r'INSERT INTO "message_text" VALUES\(\'(\w+)\',\s*\'(.*)\'\);', game_sql))
	icons = {int(i): p for i, p in re.findall(r'INSERT INTO "message_icon" VALUES\((\d+), \'([^\']+)\'\);', game_sql)}
	messages = {}
	for mid, icon, visible in re.findall(r'INSERT INTO "message" VALUES\(\'(\w+)\',\s*(\d+),\s*([\d.]+)', game_sql):
		if mid in MESSAGES:
			messages[mid] = {'text': texts[mid], 'visible': float(visible),
			                 'icon': packer.add(uh / f'content/gui/{icons[int(icon)]}.png')}
	# the port's (sim._level_check): houses that lacked a good of the tier below too long
	messages['SETTLERS_MOVED_DOWN'] = dict(messages['SETTLERS_MOVED_OUT'],
	                                       text='Some of your inhabitants moved down a tier: they lacked {goods}.')
	# ... and houses with too few people left for their tier (the fork said nothing)
	messages['SETTLERS_MOVED_DOWN_FEW'] = dict(messages['SETTLERS_MOVED_OUT'],
	                                           text='Some of your inhabitants moved down a tier: too few of them were left in their house.')
	# the port's (sim._unpaid_month): buildings stopped when the gold is gone, and again
	messages['BUILDINGS_UNPAID'] = dict(messages['NEED_MORE_RES'], visible=messages['SETTLERS_MOVED_OUT']['visible'],
	                                    text='Your treasury is empty: the buildings you need least have stopped to save their running costs. They start again one a month when your balance allows it.')
	messages['BUILDING_PAID_AGAIN'] = dict(messages['NEED_MORE_RES'], visible=messages['SETTLERS_MOVED_OUT']['visible'],
	                                       text='A building stopped for want of gold works again.')
	# the port's (trader._tell_harbour_full): the free trader found the bay full of ships
	messages['TRADER_HARBOUR_FULL'] = dict(messages['NEED_MORE_RES'], visible=messages['SETTLERS_MOVED_OUT']['visible'],
	                                       text='The trader could not land at {location}: its harbour is full of ships. Move some of your ships away from the warehouse.')
	messages['SETTLERS_MOVED_DOWN_PLAGUE'] = dict(messages['SETTLERS_MOVED_OUT'],
	                                              text='Some of your inhabitants moved down a tier: the Black Death left too few of them in their house.')

	# everything is packed now: write the pages (nothing may be added after this)
	for i, page in enumerate(packer.pages):
		# as high as its images, in steps of 64: an odd height would stretch the mipmaps
		bottom = max((e[2] + e[4] for e in packer.done.values() if e[0] == i), default=1)
		page = page.crop((0, 0, PAGE, min(PAGE, (bottom + GAP + 63) // 64 * 64)))
		page.save(out / f'atlas_{i}.png', optimize=True)
		(out / f'atlas_{i}.png.import').write_text(IMPORT.format(i=i))
	for old in out.glob('atlas_*.png*'):
		if int(old.name.split('_')[1].split('.')[0]) >= len(packer.pages):
			old.unlink()
	opaque_masks.write_masks(out)  # which picture is under the mouse

	constructible = sorted(g for g, c in classes.items() if 'constructible' in c)
	coastline = sorted(g for g, c in classes.items() if 'coastline' in c)
	world = {
		'map': map_name,
		'bounds': [min_x, min_y, max_x, max_y],
		'maps': map_list,
		'pages': len(packer.pages), 'rare_pages': packer.rare, 'tiles': tiles, 'ground': ground, 'sea': sea,
		'ground_sets': ground_sets,
		'sea_tile': sea_key, 'constructible': constructible, 'coastline': coastline,
		'buildings': buildings, 'nature': nature, 'road': road, 'road_levels': road_levels, 'litter': litter,
		'units': units, 'resources': resources, 'sounds_special': sounds_special,
		'tiers': tiers, 'tier_names': tier_names, 'balance': balance_values, 'icons': gui_icons,
		'ship': ship, 'ship_units': ship_units, 'ship_names': ship_names, 'pirate_ship_names': pirate_ship_names,
		'pirate_name': 'Captain Blackbeard',  # World._init: Pirate(..., "Captain Blackbeard")
		'weapons': weapons, 'combatfx': combatfx, 'foam': foam, 'seagull': seagull, 'buoy': buoy,
		'player_color': player_color, 'player_colors': player_colors, 'trader': trader,
		'status': status, 'messages': messages, 'build_menu': build_menu,
		'build_menu_classes': build_menu_classes, 'not_offered': list(NOT_OFFERED), 'city_names': city_names, 'ai_names': ai_names,
		'ship_build_distance': 5,  # BUILDINGS.BUILD.MAX_BUILDING_SHIP_DISTANCE
		'start': {'gold': start_gold, 'ship': {str(k): v for k, v in start.items()}},
		'trail_costs': ids(yaml.safe_load((objects / 'buildings/trail.yaml').read_text())['buildingcosts'],
		                   res, 'RES.'),
		'trail_tooltip': display_name(yaml.safe_load((objects / 'buildings/trail.yaml').read_text())['tooltip_text']),
		'trail_names': [display_name(yaml.safe_load((objects / 'buildings/trail.yaml').read_text())['name'], t)
		                for t in range(len(TIERS))],
	}
	# the pages every game needs (buildings, units, nature, icons, seagulls, foam...): loaded
	# while the loading screen shows; the ground's pages follow the map; the ships' and
	# combat's big animations (sinking, broadsides, hits) stay lazy
	entries = {id(e) for e in packer.done.values()}

	def collect(o, into):
		if id(o) in entries:
			into.add(o[0])
		elif isinstance(o, dict):
			for v in o.values():
				collect(v, into)
		elif isinstance(o, list):
			for v in o:
				collect(v, into)
	everyday, ships_and_combat = set(), set()
	for k, v in world.items():
		if k in ('ship', 'ship_units', 'combatfx', 'weapons'):
			collect(v, ships_and_combat)
		elif k not in ('tiles', 'maps', 'ground', 'sea'):
			collect(v, everyday)
	world['object_pages'] = sorted(everyday | (ships_and_combat - set(packer.rare)))
	(out / 'world.json').write_text(json.dumps(world, separators=(',', ':')))
	from convert_lang import write_translations  # gen/lang/<lang>.json
	write_translations(uh, out, Path(__file__).resolve().parent.parent)

	# the main menu (horizons/gui/gui.py MainMenu, mainmenu.xml): backgrounds, panel, logo
	# and the Linux Libertine fonts (OFL, see the UH doc/LICENSE)
	menu = out / 'menu'
	menu.mkdir(exist_ok=True)
	for src in sorted((uh / 'content/gui/images/background/mainmenu').glob('bg_*.png')) + [
			uh / 'content/gui/images/background/mainmenu/menu_panel.png', uh / 'content/gfx/ttu.png',
			# the loading screen (loadingscreen.xml)
			uh / 'content/gui/images/background/mainmenu/loading.png',
			uh / 'content/gui/images/background/mainmenu/quotearea.png',
			uh / 'content/fonts/LinLibertine.ttf', uh / 'content/fonts/LinLibertineC.ttf',
			uh / 'content/fonts/LinLibertineI.ttf']:
		shutil.copyfile(src, menu / src.name)
	# the ship's wheel of the fork's first main menu (mainmenu.xml before 2026-11): the wheel
	# and its button icons rendered in HD here (art/mainmenu-wheel), grey and in colour
	# (MainmenuButton), the buttons' ring drawn anew
	wheel = menu / 'wheel'
	wheel.mkdir(exist_ok=True)
	art = Path(__file__).resolve().parent.parent / 'art/mainmenu-wheel'
	for src in [art / 'wheel.png', art / 'mainmenu_button_bg.png', *sorted((art / 'icons').glob('*.png'))]:
		shutil.copyfile(src, wheel / src.name)
	write_splash(menu)
	# the credits (CreditsPickbeltWidget.sections, credits.xml made from doc/AUTHORS.md): per
	# page two columns; a column: its headline, then groups of a headline and the names
	import xml.etree.ElementTree as ET
	credits_xml = ET.parse(uh / 'content/gui/xml/mainmenu/credits.xml').getroot()
	credits = []
	for box, name in (('credits_team_2016', 'UH-Team New'), ('credits_team_2015', 'UH-Team Old'),
	                  ('credits_patchers', 'Patchers'), ('credits_translators', 'Translators'),
	                  ('credits_packagers', 'Packagers'), ('credits_thanks', 'Thanks')):
		hbox = next(e for e in credits_xml.iter('HBox') if e.get('name') == box)
		columns = []
		for area in hbox:  # a ScrollArea around a VBox, or (packagers, thanks) the VBox itself
			column = []
			for child in (area.find('VBox') if area.tag == 'ScrollArea' else area):
				if child.tag == 'Label':
					column.append({'title': child.get('text')})
				elif child.tag == 'VBox':
					head = child.find('Label')
					names = [l.get('text') for l in child.iter('Label') if l is not head]
					column.append({'group': head.get('text') if head is not None else '', 'names': names})
			columns.append(column)
		credits.append({'name': name, 'columns': columns})
	(menu / 'credits.json').write_text(json.dumps(credits, ensure_ascii=False))
	# what the menu needs without loading the world: the tiers of the help's tip
	(menu / 'menu.json').write_text(json.dumps({'tiers': len(world['tier_names'])}))
	print(f'{len(ground)} ground tiles, {len(tiles)} tile animations, '
	      f'{len(sea)} sea blocks, {len(packer.pages)} atlas pages')


# BC7 (VRAM compressed, high quality): about 1 GB of graphics memory for all pages instead
# of 4, no visible difference (user, 2026-11-29). Importing them takes 2-3 minutes.
IMPORT = '''[remap]

importer="texture"
type="CompressedTexture2D"
path="res://.godot/imported/atlas_{i}.png.ctex"

[deps]

source_file="res://gen/atlas_{i}.png"
dest_files=["res://.godot/imported/atlas_{i}.png.ctex"]

[params]

compress/mode=2
compress/high_quality=true
mipmaps/generate=true
mipmaps/limit=-1
process/fix_alpha_border=true
process/premult_alpha=false
detect_3d/compress_to=0
'''

if __name__ == '__main__':
	main()
