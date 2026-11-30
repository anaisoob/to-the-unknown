"""A whole game of the fork's AI (headless, without FIFE), to compare with the port's games:

    cd <the fork>; .venv-container/bin/python .../forkgame.py MAP SEED MINUTES [AIS]

MAP: a map of content/maps, or random:SEED:SIZE:WATER:MAX:PREFERRED:DEVIATION. One idle human
player, the default personality, trader and pirate. Prints every ten minutes: people by tier,
settlements and gold of each AI.
"""
import collections
import os
import sys
import time

sys.path.insert(0, os.getcwd())
from tests import conftest  # noqa: E402

conftest._setup_fife_dummy()
import horizons.globals  # noqa: E402
import horizons.main  # noqa: E402
import horizons.world  # noqa: E402,F401

horizons.globals.db = horizons.main._create_main_db()
from horizons.ai.aiplayer.personality.default import DefaultPersonality  # noqa: E402
from horizons.ai.aiplayer.personalitymanager import PersonalityManager  # noqa: E402
from horizons.component.storagecomponent import StorageComponent  # noqa: E402
from horizons.constants import BUILDINGS, RES  # noqa: E402
from horizons.entities import Entities  # noqa: E402
from horizons.util.random_map import generate_random_map  # noqa: E402
from tests.game import new_session  # noqa: E402

PersonalityManager.available_personalities[:] = [DefaultPersonality]
name, seed, minutes = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
if name.startswith('random:'):
	n = [int(x) for x in name.split(':')[1:]]
	game = generate_random_map(*n)
else:
	game = 'content/maps/%s.sqlite' % name
s, p = new_session(mapgen=lambda: game, rng_seed=seed, human_player=True, ai_players=int(sys.argv[4]) if len(sys.argv) > 4 else 1)
t = time.time()
for m in range(10, minutes + 1, 10):
	s.run(seconds=600)
	for player in s.world.players:
		if player is p:
			continue
		tiers, kinds = collections.Counter(), collections.Counter()
		for st in player.settlements:
			for b in st.buildings:
				kinds[b.id] += 1
				if b.id == BUILDINGS.RESIDENTIAL:
					tiers[b.level] += b.inhabitants
		names = {b: Entities.buildings[b].class_name if hasattr(Entities.buildings[b], 'class_name') else str(b) for b in kinds}
		print('   buildings', {n: kinds[b] for b, n in sorted(names.items()) if b not in (15, 17)}, 'taxes', sum(st.cumulative_taxes for st in player.settlements),
			'running', sum(st.cumulative_running_costs for st in player.settlements), 'balance', sum(st.balance for st in player.settlements))
		for st in player.settlements:
			inv = st.get_component(StorageComponent).inventory
			print('   stock', {r: n for r, n in inv.itercontents()}, 'tax', st.tax_settings, 'up', st.upgrade_permissions)
		print('%s seed %d min %d %s people %d %s tents %d settlements %d gold %d  (%d s)' % (name, seed, m, player.name,
			sum(tiers.values()), dict(sorted(tiers.items())), kinds[BUILDINGS.RESIDENTIAL], len(player.settlements),
			player.get_component(StorageComponent).inventory[RES.GOLD], time.time() - t), flush=True)
