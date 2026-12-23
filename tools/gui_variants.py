#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Hover, pressed, active and greyed versions of GUI pictures drawn anew at 2x.

The fork keeps beside many GUI pictures (X.png, or X_u.png for a tab) versions made from them:
X_h.png (hover), X_a.png (active tab), X_d.png (pressed), X_bw.png (not available) and
greyscale/X.png. When X is drawn anew in high resolution, its versions should not stay blurred
at the old size. This module learns from each of the fork's pairs how the version was made and
does the same to the new picture:

- underlay: the version is the picture over something drawn under it (the soft white glow of a
  hover, a tab's background). That layer is taken out of the fork's pair, scaled up (it is soft)
  and the new picture is laid over it.
- tone: the version is the picture with its colours changed pixel by pixel (grey, darker,
  fainter): a straight line per channel through the fork's pair, applied to the new picture.

Of the two the one closer to the fork's version wins; a pair that neither repeats well (a
version drawn by hand, moved by a pixel, ...) is left alone and keeps the fork's picture.

    python3 tools/gui_variants.py check [UH] [--only=list.txt] [--sheet=out.png]

fits every pair of the fork's content/gui (or those whose paths list.txt holds) and prints
whether each version is made or the fork's kept, how well it is repeated at the fork's size
(error per pixel, 0-255) and which model won; --sheet shows each made version beside the
fork's, made from the fork's picture scaled to 2x.
"""

import sys
from pathlib import Path

from PIL import Image, ImageChops

# the version's suffix -> whether its base may be the tab's unselected picture X_u.png
SUFFIXES = ('_h', '_a', '_d', '_bw')
# above this error (mean per pixel and channel, 0-255, weighted by coverage) a version is not
# made: the fork's picture is kept
MAX_ERROR = 6.0
# a pixel this far off (0-255) is wrong; this share of the visible pixels wrong rejects a version
BAD = 48
BAD_SHARE = 0.01
# pixels of the picture at least this opaque hide what lies under them (underlay)
OPAQUE = 250


def base_of(rel: str, exists) -> str | None:
	"""The picture a version of the fork's GUI was made from, or None: icons/x/foo_h.png ->
	icons/x/foo.png (or foo_u.png, a tab), .../greyscale/007.png -> .../007.png.
	exists(rel) says whether the fork has that picture."""
	path = Path(rel)
	if path.parent.name == 'greyscale':
		base = str(path.parent.parent / path.name)
		return base if exists(base) else None
	stem = path.stem
	for suffix in SUFFIXES:
		if stem.endswith(suffix):
			for candidate in (stem[:-len(suffix)], stem[:-len(suffix)] + '_u'):
				base = str(path.with_name(candidate + path.suffix))
				if base != rel and exists(base):
					return base
	return None


def _channels(img: Image.Image):
	return [list(band.tobytes()) for band in img.convert('RGBA').split()]


def _error(a: Image.Image, b: Image.Image) -> float:
	"""How far two pictures differ, 0-255: the mean difference per pixel and channel (colour
	weighted by how opaque either is, so the colour of invisible pixels does not count), or a
	large number when a small part differs much (BAD_SHARE of the visible pixels off by more
	than BAD): a red dot missing in a button is a small mean but a wrong picture."""
	ra, ga, ba, aa = _channels(a)
	rb, gb, bb, ab = _channels(b)
	total = weight = 0.0
	bad = seen = 0
	for i in range(len(aa)):
		w = max(aa[i], ab[i]) / 255
		colour = w * (abs(ra[i] - rb[i]) + abs(ga[i] - gb[i]) + abs(ba[i] - bb[i])) / 3
		total += abs(aa[i] - ab[i]) + colour
		weight += 1 + w
		if w > 0.1:
			seen += 1
			bad += max(abs(aa[i] - ab[i]), colour) > BAD
	if seen and bad > BAD_SHARE * seen:
		return 255.0
	return total / weight if weight else 0.0


# --- underlay ---------------------------------------------------------------------------------

def fit_underlay(base: Image.Image, version: Image.Image) -> Image.Image:
	"""The layer under the picture in the fork's version (version = base over layer), RGBA at the
	fork's size. Where the picture hides it, the layer is filled from around (it is soft)."""
	rb, gb, bb, ab = _channels(base)
	rv, gv, bv, av = _channels(version)
	n = len(ab)
	known = [0] * n
	lay = [[0.0] * n for _ in range(4)]  # premultiplied r, g, b and alpha, 0-1
	for i in range(n):
		a_b = ab[i] / 255
		if ab[i] >= OPAQUE:
			continue
		a_v = av[i] / 255
		rest = 1 - a_b
		a_l = min(1.0, max(0.0, (a_v - a_b) / rest))
		lay[3][i] = a_l
		for c, (cb, cv) in enumerate(((rb, rv), (gb, gv), (bb, bv))):
			lay[c][i] = min(a_l, max(0.0, (cv[i] / 255 * a_v - cb[i] / 255 * a_b) / rest))
		known[i] = 1
	size = base.size
	# normalised convolution: what is known, blurred, divided by how much of it was known
	planes = [[lay[c][i] * known[i] for i in range(n)] for c in range(4)]
	mask = [float(k) for k in known]
	filled = [p[:] for p in planes]
	todo = [i for i in range(n) if not known[i]]
	for radius in (1, 2, 4, 8, 16, 32):
		if not todo:
			break
		blurred = [_blur(p, size, radius) for p in planes]
		weights = _blur(mask, size, radius)
		left = []
		for i in todo:
			if weights[i] > 0.05:
				for c in range(4):
					filled[c][i] = blurred[c][i] / weights[i]
			else:
				left.append(i)
		todo = left
	out = Image.new('RGBA', size)
	data = []
	for i in range(n):
		a = filled[3][i]
		if a <= 0:
			data.append((0, 0, 0, 0))
			continue
		data.append(tuple(round(min(255.0, max(0.0, filled[c][i] / a * 255))) for c in range(3))
		            + (round(min(255.0, a * 255)),))
	out.putdata(data)
	return out


def _blur(values: list, size: tuple, radius: int) -> list:
	"""A box blur (2 radius + 1 wide, mean of the pixels inside the picture) of a list of floats
	in rows of size[0]."""
	w, h = size

	def run(line):
		prefix = [0.0]
		for v in line:
			prefix.append(prefix[-1] + v)
		n = len(line)
		return [(prefix[min(n, i + radius + 1)] - prefix[max(0, i - radius)]) / (2 * radius + 1)
		        for i in range(n)]

	rows = [run(values[y * w:(y + 1) * w]) for y in range(h)]
	cols = [run([rows[y][x] for y in range(h)]) for x in range(w)]
	return [cols[x][y] for y in range(h) for x in range(w)]


def apply_underlay(layer: Image.Image, picture: Image.Image) -> Image.Image:
	"""The picture (any size) over the fork's layer scaled to its size."""
	out = layer.resize(picture.size, Image.BICUBIC) if layer.size != picture.size else layer.copy()
	out.alpha_composite(picture.convert('RGBA'))
	return out


# --- tone ---------------------------------------------------------------------------------------

def _line(xs, ys, ws):
	"""The straight line y = a x + b closest to the points (weighted least squares)."""
	sw = sum(ws)
	if sw <= 0:
		return 1.0, 0.0
	mx = sum(w * x for x, w in zip(xs, ws)) / sw
	my = sum(w * y for y, w in zip(ys, ws)) / sw
	sxx = sum(w * (x - mx) ** 2 for x, w in zip(xs, ws))
	if sxx < 1e-6:
		return 0.0, my
	a = sum(w * (x - mx) * (y - my) for x, y, w in zip(xs, ys, ws)) / sxx
	return a, my - a * mx


def fit_tone(base: Image.Image, version: Image.Image) -> dict:
	"""The colour change of the fork's version, pixel by pixel: grey or in colour, each channel
	a straight line of the picture's, the alpha a share of the picture's."""
	rb, gb, bb, ab = _channels(base)
	rv, gv, bv, av = _channels(version)
	ws = [a / 255 for a in ab]
	grey_in = [0.299 * r + 0.587 * g + 0.114 * b for r, g, b in zip(rb, gb, bb)]
	sat_out = sum(w * (max(r, g, b) - min(r, g, b)) for r, g, b, w in zip(rv, gv, bv, ws))
	sat_in = sum(w * (max(r, g, b) - min(r, g, b)) for r, g, b, w in zip(rb, gb, bb, ws))
	grey = sat_out < 0.15 * sat_in if sat_in > 0 else False
	if grey:
		grey_out = [0.299 * r + 0.587 * g + 0.114 * b for r, g, b in zip(rv, gv, bv)]
		lines = [_line(grey_in, grey_out, ws)] * 3
	else:
		lines = [_line(cb, cv, ws) for cb, cv in ((rb, rv), (gb, gv), (bb, bv))]
	alpha = sum(av) / sum(ab) if sum(ab) else 1.0
	return {'grey': grey, 'lines': lines, 'alpha': alpha}


def apply_tone(tone: dict, picture: Image.Image) -> Image.Image:
	r, g, b, a = _channels(picture)
	data = []
	for i in range(len(a)):
		if tone['grey']:
			v = 0.299 * r[i] + 0.587 * g[i] + 0.114 * b[i]
			ins = (v, v, v)
		else:
			ins = (r[i], g[i], b[i])
		rgb = tuple(round(min(255.0, max(0.0, k * x + c))) for (k, c), x in zip(tone['lines'], ins))
		data.append(rgb + (round(min(255.0, a[i] * tone['alpha'])),))
	out = Image.new('RGBA', picture.size)
	out.putdata(data)
	return out


# --- both ---------------------------------------------------------------------------------------

def fit(base: Image.Image, version: Image.Image):
	"""How the fork's version was made from its picture: (error, maker), maker(picture) makes the
	version of another picture of the same thing (larger or redrawn); maker is None when the
	two pictures differ in size."""
	base, version = base.convert('RGBA'), version.convert('RGBA')
	if base.size != version.size:
		return float('inf'), None, 'size'
	candidates = []
	if ImageChops.difference(base, version).getbbox(alpha_only=False) is None:
		return 0.0, (lambda picture: picture.convert('RGBA').copy()), 'same'
	layer = fit_underlay(base, version)
	candidates.append((_error(apply_underlay(layer, base), version),
	                   lambda picture, layer=layer: apply_underlay(layer, picture), 'underlay'))
	tone = fit_tone(base, version)
	candidates.append((_error(apply_tone(tone, base), version),
	                   lambda picture, tone=tone: apply_tone(tone, picture), 'tone'))
	return min(candidates, key=lambda c: c[0])


def derive(base: Image.Image, version: Image.Image, picture: Image.Image) -> Image.Image | None:
	"""The version of picture (the base drawn anew, any size) as the fork made version of base,
	or None when the fork's way cannot be repeated well enough (MAX_ERROR)."""
	error, maker, _model = fit(base, version)
	if maker is None or error > MAX_ERROR:
		return None
	return maker(picture)


def fork_pairs(gui: Path):
	"""Every version in the fork's content/gui with the picture it was made from: [(version,
	base)] as paths under gui."""
	pairs = []
	for path in sorted(gui.rglob('*.png')):
		rel = str(path.relative_to(gui))
		base = base_of(rel, lambda r: (gui / r).is_file())
		if base:
			pairs.append((rel, base))
	return pairs


def check(uh: Path, sheet: Path | None, only: set | None = None) -> None:
	"""Prints for each of the fork's pairs (or only those in only) whether it is made, its error
	and model; sheet: per pair the fork's version and the one made from its picture scaled to
	2x, side by side (both at 2x), six pairs to a row."""
	gui = uh / 'content/gui'
	shown = []
	made = kept = 0
	for rel, base in fork_pairs(gui):
		if only is not None and rel not in only:
			continue
		b, v = Image.open(gui / base).convert('RGBA'), Image.open(gui / rel).convert('RGBA')
		error, maker, model = fit(b, v)
		ok = maker is not None and error <= MAX_ERROR
		made, kept = made + ok, kept + (not ok)
		print(f'{"make" if ok else "keep"} {error:6.2f} {model:8s} {rel}  <- {base}')
		if ok and sheet and model != 'same':
			big = b.resize((b.width * 2, b.height * 2), Image.LANCZOS)
			shown.append((v.resize(big.size, Image.NEAREST), maker(big)))
	print(f'{made} made, {kept} kept')
	if sheet and shown:
		per_row = 6
		cell = max(max(two.width, two.height) for _v, two in shown) + 6
		rows = (len(shown) + per_row - 1) // per_row
		img = Image.new('RGBA', (cell * 2 * per_row + 12 * per_row, cell * rows), (92, 80, 68, 255))
		for k, pair in enumerate(shown):
			x0, y0 = (k % per_row) * (cell * 2 + 12), (k // per_row) * cell
			for x, pic in enumerate(pair):
				img.alpha_composite(pic, (x0 + x * cell + 3, y0 + 3))
		img.save(sheet)
		print(f'sheet: {sheet}')


def main() -> None:
	args = [a for a in sys.argv[1:] if not a.startswith('--')]
	if not args or args[0] != 'check':
		print(__doc__)
		sys.exit(1)
	uh = Path(args[1]) if len(args) > 1 else Path(__file__).resolve().parent.parent.parent / 'unknown-horizons'
	sheet = only = None
	for a in sys.argv[1:]:
		if a.startswith('--sheet='):
			sheet = Path(a.split('=', 1)[1])
		elif a.startswith('--only='):
			only = set(Path(a.split('=', 1)[1]).read_text().split())
	check(uh, sheet, only)


if __name__ == '__main__':
	main()
