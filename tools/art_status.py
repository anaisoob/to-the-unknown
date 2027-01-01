#!/usr/bin/env python3
"""Pictures of the game's art and where each picture comes from, for CONTRIBUTING-ART.md:
doc/art/houses.png, town.png, farms.png, workshops.png, goods.png, units.png. Each picture of the game
gets a coloured band: original, close to the original, composed from other originals, free
work by others, rebuilt with AI assistance after an original, or new and AI-assisted; a
building that keeps one look through several tiers is marked as wanted.

    uv run --no-project --with pillow python tools/art_status.py

Reads gen/world.json and its atlas pages (tools/convert_uh.py makes them). The groups are
those of CONTRIBUTING-ART.md; keep the tables below in step with it."""
import json
import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parent.parent
GEN = ROOT / 'gen'
OUT = ROOT / 'doc' / 'art'

GROUPS = {  # key: (label, colour)
	'original': ('Original, rendered again in HD', (46, 125, 50)),
	'close': ('Original, a little changed', (124, 179, 66)),
	'composed': ('Composed from other originals', (30, 110, 190)),
	'free': ('Free work by others', (0, 137, 123)),
	'rebuilt': ('Rebuilt with AI help after an original', (239, 140, 0)),
	'ai': ('New, AI-assisted (wanted)', (198, 40, 40)),
}
# picture sets that are not plain originals (CONTRIBUTING-ART.md, "Buildings, people and animals")
SETS = {
	**dict.fromkeys(['as_tent1', 'as_tent4', 'as_tent5', 'as_cattlerun0', 'as_bath', 'as_hut2', 'as_doctor0'], 'close'),
	**dict.fromkeys(['as_house3', 'as_hut3', 'as_school1'], 'composed'),
	**dict.fromkeys(['as_chickenrun0'], 'free'),
	**dict.fromkeys(['as_stonehouse1', 'as_stonehouse2', 'as_stonehouse3', 'as_stonehouse4',
	                 'as_stonehouse5', 'as_estate0', 'as_estate0_faithful'], 'rebuilt'),
	**dict.fromkeys(['as_chapel_bordertown0', 'as_cathedral_gnemegorl0', 'as_church_english1',
	                 'as_church_dutch0', 'as_church_dutch1', 'as_church_spanish0', 'as_church_spanish1']
	                + [f'as_estate{i}' for i in range(1, 16)]
	                + [f'as_stonehouse{i}' for i in range(6, 19)], 'ai'),
}
# goods icons (CONTRIBUTING-ART.md, "Goods icons"); the rest are originals
GOODS = {
	**dict.fromkeys([16, 21, 27, 34, 36, 40, 52, 59, 91], 'composed'),
	**dict.fromkeys([13, 28, 33, 35, 98], 'free'),
	**dict.fromkeys([5, 15, 17, 18, 32, 37, 38, 43, 44, 55, 56, 60, 96, 150, 151, 152], 'ai'),
}
UNITS = {  # unit type -> group: the people are Quaternius's CC0 figures, the animals free models
	'Deer': 'free', 'Rabbit': 'free', 'Fox': 'free', 'StorageCollector': 'free',
	'LumberjackCollector': 'free', 'BuildingCollector': 'free', 'SettlerCollector': 'free',
	'FieldCollector': 'free', 'HunterCollector': 'free', 'DisasterRecoveryCollector': 'free',
	'Fisher': 'original',
}
UNIT_NAMES = {'StorageCollector': 'Carrier', 'LumberjackCollector': 'Lumberjack',
              'BuildingCollector': 'Carrier', 'SettlerCollector': 'Inhabitant', 'FieldCollector': 'Farmer',
              'HunterCollector': 'Hunter', 'DisasterRecoveryCollector': 'Helper', 'Fisher': 'Fishing boat'}
# where a new look is wanted: kind -> (from which tier, most wanted). Not every building has
# to change with the tiers: a workshop or farm that looks right from the start may stay as it
# is, so that players know it later on.
WANTED = {'mainsquare': (4, False)}
TOWN = ['warehouse', 'storagetent', 'mainsquare', 'pavilion', 'villageschool', 'tavern', 'doctor',
        'fireservice', 'publicbath', 'signalfire', 'lookout', 'woodentower']
BG = (238, 232, 216)
INK = (40, 32, 24)
FAINT = (205, 196, 176)

world = json.loads((GEN / 'world.json').read_text())
tiers = world['tier_names']
pages = {}


def font(size, italic=False):
	name = 'LinLibertineI.ttf' if italic else 'LinLibertine.ttf'
	try:
		return ImageFont.truetype(str(GEN / 'menu' / name), size)
	except OSError:
		return ImageFont.load_default()


F, FB, FS = font(17), font(22), font(14, True)


def crop(frame):
	p, x, y, w, h = frame[:5]
	if p not in pages:
		pages[p] = Image.open(GEN / f'atlas_{p}.png').convert('RGBA')
	return pages[p].crop((x, y, x + w, y + h))


def building_frame(b, s):
	"""The picture of a set as the game draws it: its first frame at its place in the full
	canvas, with the depth bands (the main squares' houses) on it."""
	v = b['sets'][s]
	if '45' not in v:
		v = v.get('idle') or next(iter(v.values()))
	v = v['45']
	frame = v['frames'][0]
	if len(frame) < 10:
		return crop(frame)
	canvas = Image.new('RGBA', (frame[8], frame[9]))
	for f in [frame] + [band[1] for bands in v.get('bands', []) for band in bands]:
		im = crop(f)
		canvas.alpha_composite(im, (f[6], f[7]))
	return canvas.crop(canvas.getbbox())


def tile(im, size, group, label=None):
	"""The picture on a card with its group's band (and a short text)."""
	card = Image.new('RGBA', (size, size + 22), BG)
	if im is not None:
		im = im.copy()
		im.thumbnail((size - 8, size - 8))
		card.paste(im, ((size - im.width) // 2, size - 4 - im.height), im)
	d = ImageDraw.Draw(card)
	d.rectangle((0, size, size, size + 22), fill=GROUPS[group][1])
	if label:
		d.text((5, size + 3), label, font=FS, fill='white')
	return card


def legend(width, wanted=False):
	probe = ImageDraw.Draw(Image.new('RGBA', (1, 1)))
	x, lines = 10, 1
	for text, _ in GROUPS.values():
		w = int(probe.textlength(text, font=F)) + 40
		if x + w > width:
			x, lines = 10, lines + 1
		x += w
	img = Image.new('RGBA', (width, 20 + 26 * (lines + (1 if wanted else 0))), BG)
	d = ImageDraw.Draw(img)
	x = 10
	y = 12
	for key, (text, colour) in GROUPS.items():
		w = int(d.textlength(text, font=F)) + 40
		if x + w > width:
			x, y = 10, y + 26
		d.rectangle((x, y, x + 22, y + 18), fill=colour)
		d.text((x + 28, y), text, font=F, fill=INK)
		x += w
	if wanted:
		y += 26
		d.rectangle((10, y, 32, y + 18), outline=(150, 30, 150), width=3)
		d.text((38, y), 'A look for these tiers is wanted', font=F, fill=INK)
	return img


def stack(title, parts, width):
	head = Image.new('RGBA', (width, 44), BG)
	ImageDraw.Draw(head).text((10, 10), title, font=FB, fill=INK)
	h = sum(p.height for p in parts) + head.height
	img = Image.new('RGBA', (width, h), BG)
	y = 0
	for p in [head] + parts:
		img.paste(p, (0, y), p)
		y += p.height
	return img


NEXT_TIER = 'Aristocrats'  # the tier still to come (ROADMAP: 0.5): nothing drawn for it yet
PURPLE = (150, 30, 150)


def unknown(size):
	"""A card with a question mark: still to be made, help wanted."""
	card = Image.new('RGBA', (size, size + 22), BG)
	d = ImageDraw.Draw(card)
	d.rectangle((2, 2, size - 3, size - 3), outline=PURPLE, width=2)
	q = font(int(size * 0.5))
	w = d.textlength('?', font=q)
	d.text(((size - w) / 2, size * 0.18), '?', font=q, fill=PURPLE)
	d.rectangle((0, size, size, size + 22), fill=PURPLE)
	d.text((5, size + 3), 'help wanted', font=FS, fill='white')
	return card


def by_tier(kinds, cell=128, name_w=170, next_tier=False):
	"""Rows of buildings, a column per tier: the look each tier shows."""
	B = world['buildings']
	rows = []
	columns = len(tiers) + (1 if next_tier else 0)
	header = Image.new('RGBA', (name_w + cell * columns, 30), BG)
	d = ImageDraw.Draw(header)
	for t, n in enumerate(tiers + ([NEXT_TIER] if next_tier else [])):
		d.text((name_w + t * cell + 8, 6), n, font=F, fill=INK)
	rows.append(header)
	for k in kinds:
		b = B[k]
		lw = b['level_weights']
		first = int(b.get('tier') or 0)
		row = Image.new('RGBA', (name_w + cell * columns, cell + 30), BG)
		if next_tier:
			card = unknown(cell - 6)
			row.paste(card, (name_w + len(tiers) * cell + 3, 3), card)
		d = ImageDraw.Draw(row)
		looks = [sorted(lw[t]) if t < len(lw) else [] for t in range(len(tiers))]
		distinct = len({tuple(looks[t]) for t in range(first, len(tiers)) if looks[t]})
		d.text((8, 10), b.get('name', k), font=F, fill=INK)
		d.text((8, 32), f'from the {tiers[first].lower()}', font=FS, fill=(100, 90, 70))
		d.text((8, 50), f'{distinct} look' + ('s' if distinct > 1 else ''), font=FS, fill=(100, 90, 70))
		wanted = WANTED.get(k)
		if wanted and wanted[1]:
			d.text((8, 68), 'most wanted', font=F, fill=(150, 30, 150))
		prev = None
		for t in range(len(tiers)):
			x = name_w + t * cell
			if t < first or not looks[t]:
				d.rectangle((x + 3, 3, x + cell - 3, cell + 24), fill=FAINT)
				continue
			s = max(lw[t], key=lw[t].get)
			card = tile(building_frame(b, s), cell - 6, SETS.get(s, 'original'),
			            'as before' if looks[t] == prev else (f'{len(looks[t])} looks' if len(looks[t]) > 1 else None))
			row.paste(card, (x + 3, 3), card)
			prev = looks[t]
		if wanted:
			ImageDraw.Draw(row).rectangle((name_w + wanted[0] * cell, 1, name_w + len(tiers) * cell - 2, cell + 27),
			                              outline=(150, 30, 150), width=3)
		rows.append(row)
	return rows


def houses(cell=120):
	b = world['buildings']['tent']
	lw = b['level_weights']
	parts = []
	shown = set()
	for t, n in enumerate(tiers):
		sets = [s for s in sorted(lw[t], key=lambda s: (-lw[t][s], s)) if s not in shown]
		shown |= set(sets)
		cols = 8
		rows = (len(sets) + cols - 1) // cols
		part = Image.new('RGBA', (cols * cell + 20, 34 + rows * (cell + 26)), BG)
		d = ImageDraw.Draw(part)
		d.text((10, 6), f'{n}: {len(lw[t])} looks', font=F, fill=INK)
		for i, s in enumerate(sets):
			card = tile(building_frame(b, s), cell - 6, SETS.get(s, 'original'))
			part.paste(card, (10 + (i % cols) * cell, 34 + (i // cols) * (cell + 26)), card)
		parts.append(part)
	part = Image.new('RGBA', (8 * cell + 20, 34 + cell + 26), BG)
	ImageDraw.Draw(part).text((10, 6), f'{NEXT_TIER}: still to be made', font=F, fill=INK)
	for i in range(3):
		card = unknown(cell - 6)
		part.paste(card, (10 + i * cell, 34), card)
	parts.append(part)
	return parts


def goods(cell=64, cols=12):
	R = world['resources']
	ids = sorted((r for r in R if R[r].get('icon') and R[r].get('inventory', True)), key=int)
	rows = (len(ids) + cols - 1) // cols
	size = cell + 50
	part = Image.new('RGBA', (cols * (size + 6) + 20, rows * (size + 28) + 10), BG)
	for i, r in enumerate(ids):
		x = 10 + (i % cols) * (size + 6)
		y = 6 + (i // cols) * (size + 28)
		hd = ROOT / 'art' / 'resource-icon-reconstructions' / 'selected' / f'{int(r):03d}@2x.png'
		im = Image.open(hd).convert('RGBA') if hd.exists() else crop(R[r]['icon'])
		im = im.resize((cell, cell), Image.LANCZOS)
		card = tile(im, size, GOODS.get(int(r), 'original'), R[r]['name'][:15])
		part.paste(card, (x, y), card)
	return [part]


def units(cell=110, cols=8):
	cards = []
	for t, u in world['units'].items():
		for s, acts in u['sets'].items():
			a = acts.get('idle') or next(iter(acts.values()))
			r = a.get('45') or a.get('0') or next(iter(a.values()))
			cards.append(tile(crop(r['frames'][0]), cell, UNITS.get(t, 'original'), UNIT_NAMES.get(t, t)[:14]))
	for name, ship in world['ship_units'].items():
		a = ship['actions'].get('idle') or next(iter(ship['actions'].values()))
		r = a.get('45') or a.get('0') or next(iter(a.values()))
		cards.append(tile(crop(r['frames'][0]), cell, 'original', ship['name'][:14]))
	rows = (len(cards) + cols - 1) // cols
	part = Image.new('RGBA', (cols * (cell + 6) + 20, rows * (cell + 28) + 10), BG)
	for i, c in enumerate(cards):
		part.paste(c, (10 + (i % cols) * (cell + 6), 6 + (i // cols) * (cell + 28)), c)
	return [part]


def main():
	OUT.mkdir(parents=True, exist_ok=True)
	B = world['buildings']
	skip = {'tree', 'tent', 'trail', 'road'} | set(TOWN)
	production = sorted((k for k, b in B.items() if k not in skip and b.get('level_weights')
	                     and b.get('buildable', True) is not False and k in {
	                         kk for menu in world['build_menu'] for row in menu['rows'] for kk in row['kinds']}),
	                    key=lambda k: (int(B[k].get('tier') or 0), B[k].get('name', k)))
	town = [k for k in TOWN if k in B]
	pics = {
		'houses': ('Houses, by tier', houses(), False),
		'town': ('Town buildings: the look each tier shows', by_tier(town, next_tier=True), True),
		'farms': ('Farms and fields: the look each tier shows',
		          by_tier([k for k in production if B[k].get('field') or k == 'farm']), True),
		'workshops': ('Workshops and the other producers: the look each tier shows',
		              by_tier([k for k in production if not (B[k].get('field') or k == 'farm')]), True),
		'goods': ('Goods icons', goods(), False),
		'units': ('People, animals and ships', units(), False),
	}
	for name, (title, parts, wanted) in pics.items():
		width = max(p.width for p in parts)
		img = stack(title, [legend(width, wanted)] + parts, width)
		img.convert('RGB').save(OUT / f'{name}.png', optimize=True)
		print(name, img.size, (OUT / f'{name}.png').stat().st_size // 1024, 'KB')


if __name__ == '__main__':
	sys.exit(main())
