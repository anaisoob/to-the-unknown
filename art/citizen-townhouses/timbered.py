# SPDX-License-Identifier: GPL-2.0-or-later
"""The Citizens' townhouses (variants.py) with a stone ground floor and a timber-framed upper
storey: lime plaster panels between dark oak sill, plate, posts and braces, and a framed gable
(the user's idea, 2026-12-27: more true to the time than all-stone houses; no such house is in
the Unknown Horizons sources).

PLASTER=white|ochre blender -b --factory-startup --disable-autoexec --python timbered.py -- \
  HOUSE GROUND ROOF WALLS OUT WINDOWS [STONES]   (the arguments of variants.py)
"""
import os
import runpy
import sys
from math import hypot
from pathlib import Path

ART = Path(__file__).resolve().parent
sys.path.insert(0, str(ART))
import townhouses as th  # noqa: E402

PLASTER = {'white': (0.80, 0.76, 0.66), 'ochre': (0.70, 0.55, 0.32)}[os.environ.get('PLASTER', 'white')]
FLOOR = 0.56            # the top of the stone ground floor
T0, T1 = -0.012, 0.03   # timber depth (outward positive)
P = 0.006               # plaster face
extra = {}
original_house = th.house
inner = [None]


def prism(mesh, project, quad, d0, d1, shade):
	a = [project(h, d0, z) for h, z in quad]
	b = [project(h, d1, z) for h, z in quad]
	mesh.face(tuple(reversed(a)), shade)
	mesh.face(tuple(b), shade)
	for i in range(4):
		j = (i + 1) % 4
		mesh.face((a[i], a[j], b[j], b[i]), shade)


def beam(mesh, project, h0, h1, z0, z1, shade=0):
	prism(mesh, project, ((h0, z0), (h1, z0), (h1, z1), (h0, z1)), T0, T1, shade)


def brace(mesh, project, p0, p1, w=0.02):
	dh, dz = p1[0] - p0[0], p1[1] - p0[1]
	n = hypot(dh, dz)
	nh, nz = -dz / n * w, dh / n * w
	prism(mesh, project, ((p0[0] + nh, p0[1] + nz), (p1[0] + nh, p1[1] + nz),
		(p1[0] - nh, p1[1] - nz), (p0[0] - nh, p0[1] - nz)), T0 + 0.004, T1 - 0.004, 1)


def plaster_rects(mesh, project, half, lo, hi, openings):
	cuts = sorted({lo, hi} | {v for o in openings for v in (o[2], o[3]) if lo < v < hi})
	for bottom, top in zip(cuts, cuts[1:]):
		parts = [(-half, half)]
		for c, w, l, u, _ in openings:
			if max(bottom, l) >= min(top, u):
				continue
			s, e = c - w / 2, c + w / 2
			parts = [q for a, b in parts for q in ((a, min(b, s)), (max(a, e), b)) if q[1] - q[0] > 0.004]
		for a, b in parts:
			mesh.face((project(a, P, bottom), project(b, P, bottom), project(b, P, top), project(a, P, top)), 0)


def masonry(mesh, project, length, eave, openings, rng, shade_count, gable=0):
	inner[0](mesh, project, length, FLOOR, openings, rng, shade_count, 0)
	plaster, timber = extra['plaster'], extra['timber']
	half = length / 2
	upper = [o for o in openings if o[2] > FLOOR]
	plaster_rects(plaster, project, half, FLOOR, eave, upper)
	beam(timber, project, -half - 0.01, half + 0.01, FLOOR - 0.01, FLOOR + 0.045)   # sill
	beam(timber, project, -half - 0.01, half + 0.01, eave - 0.05, eave)              # top plate
	posts = [-half + 0.018, half - 0.018]
	for c, w, l, u, _ in upper:
		posts += [c - w / 2 - 0.045, c + w / 2 + 0.045]
	posts = sorted(posts)
	filled = []
	for a, b in zip(posts, posts[1:]):
		filled.append(a)
		gap = b - a
		if gap > 0.26:
			n = int(gap / 0.2)
			filled += [a + gap * k / (n + 1) for k in range(1, n + 1)]
	filled.append(posts[-1])
	for p in filled:
		beam(timber, project, p - 0.02, p + 0.02, FLOOR + 0.04, eave - 0.045)
	for i, (a, b) in enumerate(zip(filled, filled[1:])):
		if b - a < 0.09 or any(max(a, c - w / 2) < min(b, c + w / 2) for c, w, l, u, _ in upper):
			continue
		lo, hi = FLOOR + 0.05, eave - 0.055
		brace(timber, project, (a + 0.02, lo), (b - 0.02, hi)) if i % 2 == 0 else \
			brace(timber, project, (a + 0.02, hi), (b - 0.02, lo))
	if gable:
		top = eave + gable
		plaster.face((project(-half, P, eave), project(half, P, eave), project(0, P, top)), 0)
		beam(timber, project, -0.022, 0.022, eave, top - 0.03)                 # king post
		cz = eave + gable * 0.42
		w = half * (1 - (cz - eave) / gable)
		beam(timber, project, -w, w, cz, cz + 0.04)                            # collar
		for s in (-1, 1):
			brace(timber, project, (s * half * 0.55, eave + 0.01), (s * 0.03, cz - 0.005))


def house(choice):
	extra['plaster'], extra['timber'] = th.Mesh(), th.Mesh()
	inner[0] = th.masonry  # (variants.py's, set after this file runs)
	th.masonry = masonry
	original_house(choice)
	th.masonry = inner[0]
	mats = [th.material('Lime plaster', PLASTER, 60)]
	extra['plaster'].create('Plaster panels', mats)
	extra['timber'].create('Oak framing', [th.material('Dark oak beams', (0.085, 0.055, 0.032), 80),
		th.material('Dark oak braces', (0.075, 0.05, 0.03), 80)], 0.004)


th.house = house
sys.argv = [str(ART / 'variants.py'), '--'] + sys.argv[sys.argv.index('--') + 1:]
runpy.run_path(str(ART / 'variants.py'), run_name='__main__')
