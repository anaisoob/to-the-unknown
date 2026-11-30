"""The copy of the port the proof runs in: the hook, and no random choices."""
import os
import pathlib
import sys

copy = pathlib.Path(sys.argv[1]) / 'scripts'


def change(name, old, new):
	path = copy / name
	text = path.read_text()
	assert text.count(old) == 1, (name, old, text.count(old))
	path.write_text(text.replace(old, new))


if os.environ.get('PROOF_GAME') != '1':
	change('main.gd', '\t\tsaves.load_game(path)\n\t\tawait _stage("session_load_gui")',
		'\t\tsaves.load_game(path)\n\t\tif args.has("proof"):\n\t\t\tpreload("res://scripts/proof.gd").run(self, args.proof)\n'
		'\t\t\tget_tree().quit()\n\t\t\treturn\n\t\tawait _stage("session_load_gui")')
	# random.sample: the first ones
	change('ai/villagebuilder.gd', '\tvar pool := list.duplicate()\n', '\treturn list.slice(0, k)\n\tvar pool := list.duplicate()\n')

# known differences (README.md), switched off so that the others show; PROOF_KNOWN=1 keeps them
if os.environ.get('PROOF_KNOWN') != '1':
	# the shelf (shallow to deep water, ground 2) is no water for ships in the fork
	change('main.gd', '\t\tif ground.has(c) and (_land(c) or _coast(c)):\n\t\t\tcontinue\n\t\tsea_cells',
		'\t\tif ground.has(c):\n\t\t\tcontinue\n\t\tsea_cells')
	# a road is not usable land
	change('ai/landmanager.gd', '\tvar o = main.occupied.get(c)\n\tif o != null and not main._buildable_upon(o):\n\t\treturn false\n\tvar st',
		'\tvar o = main.occupied.get(c)\n\tif main.roads.has(c) or o != null and not main._buildable_upon(o):\n\t\treturn false\n\tvar st')
	# (the rest: candidate fixes)
	# the beach is not walkable (get_path_nodes' distances)
	change('main.gd', '\tif not ground.has(p) or not (_land(p) or world.coastline.has(float(ground[p]))):\n\t\treturn false\n\treturn roads.has(p) or not',
		'\tif not _land(p):\n\t\treturn false\n\treturn roads.has(p) or not')
	# fish are 2 x 2
	change('ai/production.gd', 'Rect2i(f.origin, Vector2i.ONE)) + 1.0', 'Rect2i(f.origin, size_of("fishdeposit"))) + 1.0')
	change('ai/production.gd', 'var r := Rect2i(o.origin, Vector2i(int(o.get("w", 1)), int(o.get("h", 1))))', 'var r := Rect2i(o.origin, size_of("fishdeposit"))')
	# AIPlayer.fishers is always empty in the fork
	change('ai/production.gd', 'own_buildings("fisherman").map(func(b): return b.origin)', '[]')
	# salt ponds are by the open sea (CoastalProducer)
	change('ai/production.gd', '\tvar options := []\n\tfor c in _spots("saltponds"):',
		'\tvar options := []\n\tfor c in _spots("saltponds").filter(func(c): return sm.ai.main.ships.ocean_near(c, Vector2i(3, 3))):')
	# doubles for the centroid (Vector2 is of 32 bit floats)
	change('ai/villagebuilder.gd', '\tvar total := Vector2.ZERO\n', '\tvar tx := 0.0\n\tvar ty := 0.0\n')
	change('ai/villagebuilder.gd', '\t\t\ttotal += Vector2(r.position)\n', '\t\t\ttx += r.position.x\n\t\t\tty += r.position.y\n')
	# the fork divides by one less also when the blocked place is none of the planned ones
	change('ai/villagebuilder.gd', '\tvar centroid := total / float(maxi(1, n))\n', '\tn = planned.size() - 1\n\ttx /= float(maxi(1, n))\n\tty /= float(maxi(1, n))\n')
	change('ai/villagebuilder.gd', 'Geom.distance_rect_tuple(r, centroid)', 'Geom.distance_rect_xy(r, tx, ty)')
	with (copy / 'ai/geom.gd').open('a') as f:
		f.write('\n\nstatic func distance_rect_xy(r: Rect2i, x: float, y: float) -> float:\n'
			'\tvar dx := maxf(0.0, maxf(r.position.x - x, x - rect_right(r)))\n'
			'\tvar dy := maxf(0.0, maxf(r.position.y - y, y - rect_bottom(r)))\n\treturn sqrt(dx * dx + dy * dy)\n')
	# lakes are water too (tower, signal fire), and the map ends one tile earlier to the right and the bottom
	change('main.gd', 'func _find_sea() -> void:\n', 'func any_water(c: Vector2i) -> bool:\n\tvar b: Array = world.bounds\n'
		'\treturn not ground.has(c) and c.x >= int(b[0]) and c.y >= int(b[1]) and c.x < int(b[2]) - 1 and c.y < int(b[3]) - 1\n\n\nfunc _find_sea() -> void:\n')
	change('ai/production.gd', 'if sim.sea.call(c + Vector2i(dx, dy)):', 'if sm.ai.main.any_water(c + Vector2i(dx, dy)):')
	change('ai/production.gd', 'sim.sea.call(Vector2i(px, py))', 'sm.ai.main.any_water(Vector2i(px, py))')
	change('ai/production.gd', 'if sm.ai.main.sea_cells.has(t):', 'if sm.ai.main.any_water(t):')
	# blocks of tents equally far: by their places
	change('ai/villagebuilder.gd', 'block_distances.sort_custom(func(a, b): return a[0] < b[0])',
		'block_distances.sort_custom(func(a, b): return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))')
	# Island.assign_settlement: a deposit partly in reach belongs to the settlement as a whole
	change('main.gd', '\tsim.sea = func(p): return sea_cells.has(p)\n', '\tsim.sea = func(p): return sea_cells.has(p)\n'
		'\tsim.object_at = func(p): return occupied.get(p)\n')
	change('sim.gd', 'var area := {}             # Vector2i', 'var object_at := Callable()\nvar area := {}             # Vector2i')
	change('sim.gd', '\tif st.owner == LOCAL:\n\t\tarea[p] = true\n', '\tif st.owner == LOCAL:\n\t\tarea[p] = true\n'
		'\tvar o = object_at.call(p)\n\tif o != null and (o.kind in ["claydeposit", "mountain", "stonedeposit"] or '
		'world.buildings.get(o.kind, {}).get("mine_for") != null):\n\t\tfor c in cells_of(o):\n\t\t\t_claim_tile(c, st)\n')
	# the map's bounds: at least 0 to the left and the top, one tile less to the right and the bottom
	change('main.gd', '\tvar b: Array = world.bounds\n\treturn not ground.has(c) and',
		'\tvar b: Array = [minf(world.bounds[0], -10), minf(world.bounds[1], -10), world.bounds[2], world.bounds[3]]\n\treturn not ground.has(c) and')
