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

import json
import re
import sqlite3
import sys
from pathlib import Path

import yaml
from PIL import Image

PAGE = 4096
HD_MARK = '@2x'
ROTATIONS = ('45', '135', '225', '315')
# name: (action set, size x, size y)
BUILDINGS = {
	'warehouse': ('as_warehouse_faithful0', 3, 3),
	'storagetent': ('as_storagetent_modern0', 2, 2),
}
# nature objects: name -> (yaml file, action used on a new map)
NATURE = {
	'tree': ('tree.yaml', 'idle_full'),  # trees on a new map start grown
	'ambient': ('ambient.yaml', 'idle'),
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


class Packer:
	"""Shelf packer into PAGE x PAGE pages, 1 px gap against bleeding."""

	def __init__(self):
		self.pages = [Image.new('RGBA', (PAGE, PAGE))]
		self.x = self.y = self.shelf = 0
		self.done = {}

	def add(self, path):
		if path in self.done:
			return self.done[path]
		img = Image.open(path).convert('RGBA')
		w, h = img.size
		if self.x + w + 1 > PAGE:
			self.x, self.y, self.shelf = 0, self.y + self.shelf + 1, 0
		if self.y + h + 1 > PAGE:
			self.pages.append(Image.new('RGBA', (PAGE, PAGE)))
			self.x = self.y = self.shelf = 0
		self.pages[-1].paste(img, (self.x, self.y))
		entry = [len(self.pages) - 1, self.x, self.y, w, h, 0.5 if HD_MARK in path.name else 1.0]
		self.x += w + 1
		self.shelf = max(self.shelf, h)
		self.done[path] = entry
		return entry


def animation(uh, frames, packer):
	"""{'frames': [[page, x, y, w, h, scale], ...], 'ends': [ms, ...]} in play order."""
	ordered = sorted(frames.items(), key=lambda item: float(item[1][0]))
	images = [packer.add(uh / f) for f, _ in ordered]
	ends = [int(float(v[0]) * 1000) for _, v in ordered]
	return {'frames': images, 'ends': ends if len(images) > 1 else []}


def still(uh, frames, packer):
	return packer.add(uh / next(iter(frames)))


def main():
	uh = Path(sys.argv[1]).resolve()
	map_name = sys.argv[2] if len(sys.argv) > 2 else 'development'
	out = Path(__file__).resolve().parent.parent / 'gen'
	out.mkdir(exist_ok=True)

	tile_sets, classes = read_sql(uh / 'content/game.sql')
	tilesets = json.loads((uh / 'content/tilesets.json').read_text())
	actionsets = json.loads((uh / 'content/actionsets.json').read_text())
	packer = Packer()
	tiles = {}

	def tile_key(set_id, action):
		"""Key without the rotation; the game adds '+<view rotation>'."""
		key = f'{set_id}+{action}'
		if f'{key}+45' not in tiles:
			for r in ROTATIONS:
				tiles[f'{key}+{r}'] = animation(uh, tilesets[set_id][action][r], packer)
		return key

	db = sqlite3.connect(uh / 'content/maps' / f'{map_name}.sqlite')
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
	sea_key = tile_key(tile_sets[0][0], 'straight')
	sea = [[x - 1, y + WATER_TILE - 1]
	       for x in range(min_x - MAP_BORDER, max_x + MAP_BORDER, WATER_TILE)
	       for y in range(min_y - MAP_BORDER, max_y + MAP_BORDER, WATER_TILE)]

	def rotations(set_id, action):
		return {r: still(uh, f, packer) for r, f in actionsets[set_id][action].items()}

	buildings = {}
	for name, (set_id, sx, sy) in BUILDINGS.items():
		buildings[name] = {'size': [sx, sy], 'rotations': rotations(set_id, 'idle')}

	nature = {}
	for name, (yaml_file, action) in NATURE.items():
		weights = yaml_action_sets(uh / 'content/objects/buildings' / yaml_file)
		nature[name] = {
			'weights': weights,
			'sets': {s: rotations(s, action) for s in weights},
		}

	road = {a: {r: still(uh, f, packer) for r, f in rots.items()}
	        for a, rots in actionsets[ROAD_SET].items()}
	litter = rotations(LITTER_SET, 'idle')

	for i, page in enumerate(packer.pages):
		bbox = page.getbbox() or (0, 0, 1, 1)
		page = page.crop((0, 0, PAGE, min(PAGE, bbox[3] + 1)))
		page.save(out / f'atlas_{i}.png', optimize=True)
		(out / f'atlas_{i}.png.import').write_text(IMPORT.format(i=i))
	for old in out.glob('atlas_*.png*'):
		if int(old.name.split('_')[1].split('.')[0]) >= len(packer.pages):
			old.unlink()

	constructible = sorted(g for g, c in classes.items() if 'constructible' in c)
	coastline = sorted(g for g, c in classes.items() if 'coastline' in c)
	world = {
		'map': map_name,
		'bounds': [min_x, min_y, max_x, max_y],
		'pages': len(packer.pages), 'tiles': tiles, 'ground': ground, 'sea': sea,
		'sea_tile': sea_key, 'constructible': constructible, 'coastline': coastline,
		'buildings': buildings, 'nature': nature, 'road': road, 'litter': litter,
	}
	(out / 'world.json').write_text(json.dumps(world, separators=(',', ':')))
	print(f'{len(ground)} ground tiles, {len(tiles)} tile animations, '
	      f'{len(sea)} sea blocks, {len(packer.pages)} atlas pages')


IMPORT = '''[remap]

importer="texture"
type="CompressedTexture2D"
path="res://.godot/imported/atlas_{i}.png.ctex"

[deps]

source_file="res://gen/atlas_{i}.png"
dest_files=["res://.godot/imported/atlas_{i}.png.ctex"]

[params]

compress/mode=0
mipmaps/generate=true
mipmaps/limit=-1
process/fix_alpha_border=true
process/premult_alpha=false
detect_3d/compress_to=0
'''

if __name__ == '__main__':
	main()
