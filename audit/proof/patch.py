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

# the differences kept on purpose (README.md), switched off so that others show; PROOF_KNOWN=1
# keeps them
if os.environ.get('PROOF_KNOWN') != '1':
	# the village's middle: the fork divides by one less also when the blocked place is none
	# of the planned ones
	change('ai/villagebuilder.gd', '\tx /= maxi(1, n)\n\ty /= maxi(1, n)\n', '\tn = planned.size() - 1\n\tx /= maxi(1, n)\n\ty /= maxi(1, n)\n')
	# lakes are water too (tower, signal fire); the map's bounds (at least -10, one tile less
	# to the right and the bottom)
	change('main.gd', 'func _find_sea() -> void:\n', 'func any_water(c: Vector2i) -> bool:\n'
		'\tvar b: Array = [minf(world.bounds[0], -10), minf(world.bounds[1], -10), world.bounds[2], world.bounds[3]]\n'
		'\treturn not ground.has(c) and c.x >= int(b[0]) and c.y >= int(b[1]) and c.x < int(b[2]) - 1 and c.y < int(b[3]) - 1\n'
		'\n\nfunc _find_sea() -> void:\n')
	change('ai/production.gd', 'if sim.sea.call(c + Vector2i(dx, dy)):', 'if sm.ai.main.any_water(c + Vector2i(dx, dy)):')
	change('ai/production.gd', 'sim.sea.call(Vector2i(px, py))', 'sm.ai.main.any_water(Vector2i(px, py))')
	change('ai/production.gd', 'if sm.ai.main.sea_cells.has(t):', 'if sm.ai.main.any_water(t):')
