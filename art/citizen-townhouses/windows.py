# SPDX-License-Identifier: GPL-2.0-or-later
"""Windows that read as windows at the game's scale: the townhouses' dark glass and dark
glazing bars melt into one black hole once the house is 128 px wide. Here the glass catches
the sky, the frames and bars are painted light, and some windows have shutters or curtains.

use(style) before townhouses.house(); finish() after it. Styles:
  frames   light glass, white frames and glazing bars
  shutters frames, and open wooden shutters at about half the windows
  curtains frames, and pale curtains drawn to the sides behind the glass
"""
import random

import bpy
import townhouses as th

STYLE = None
_rng = random.Random(77)
_frames, _shutters, _curtains = th.Mesh(), th.Mesh(), th.Mesh()
_original = th.trim_opening


def opening(trim, glass, timber, project, op):
	h, width, lo, hi, door = op
	if door or STYLE is None:
		return _original(trim, glass, timber, project, op)
	x0, x1 = h - width / 2, h + width / 2
	border = 0.025
	glass.box((x0, -0.02, lo), (x1, 0.003, hi), 0, project)
	for x in (x0, x1):
		trim.box((x - border, -0.012, lo), (x + 0.005, 0.045, hi), 0, project)
	trim.box((x0 - border, -0.018, hi - 0.008), (x1 + border, 0.054, hi + 0.042), 1, project)
	trim.box((x0 - 0.043, -0.011, lo - 0.032), (x1 + 0.043, 0.070, lo + 0.008), 0, project)
	# a painted frame round the glass, a cross of glazing bars
	f, d0, d1 = 0.016, 0.003, 0.014
	_frames.box((x0, d0, lo), (x1, d1, lo + f), 0, project)
	_frames.box((x0, d0, hi - f), (x1, d1, hi), 0, project)
	_frames.box((x0, d0, lo), (x0 + f, d1, hi), 0, project)
	_frames.box((x1 - f, d0, lo), (x1, d1, hi), 0, project)
	_frames.box((h - 0.006, d0, lo), (h + 0.006, d1, hi), 0, project)
	mid = lo + (hi - lo) * 0.62
	_frames.box((x0, d0, mid - 0.006), (x1, d1, mid + 0.006), 0, project)
	if STYLE == "curtains":
		for side in (-1, 1):
			edge = x0 if side < 0 else x1
			inner = edge - side * width * 0.32
			_curtains.face(tuple(project(u, 0.0035, z) for u, z in (
				(edge, hi - f), (inner, hi - f), (edge - side * width * 0.10, lo + (hi - lo) * 0.25), (edge, lo + f))), 0)
	if STYLE == "shutters" and _rng.random() < 0.55:
		shade = _rng.randrange(2)
		for side in (-1, 1):
			a, b = (x0 - border - width / 2, x0 - border) if side < 0 else (x1 + border, x1 + border + width / 2)
			_shutters.box((a, 0.034, lo + 0.004), (b, 0.046, hi - 0.004), shade, project)
			for i in range(1, 6):
				z = lo + (hi - lo) * i / 6
				_shutters.box((a + 0.006, 0.046, z - 0.004), (b - 0.006, 0.052, z + 0.004), shade, project)


def use(style):
	global STYLE
	STYLE = None if style in (None, "", "dark") else style
	th.trim_opening = opening


def finish():
	if STYLE is None:
		return
	glass = bpy.data.materials.get("Dark glazed recess")
	if glass:
		bsdf = glass.node_tree.nodes["Principled BSDF"]
		bsdf.inputs["Base Color"].default_value = (0.055, 0.075, 0.095, 1)
		bsdf.inputs["Roughness"].default_value = 0.08
		bsdf.inputs["Specular IOR Level"].default_value = 0.9
	_frames.create("Painted window frames", [th.material("White paint", (0.62, 0.60, 0.55), 40)])
	if _shutters.faces:
		_shutters.create("Shutters", [th.material("Green shutters", (0.07, 0.15, 0.09), 60),
			th.material("Oxblood shutters", (0.20, 0.05, 0.035), 60)], 0.002)
	if _curtains.faces:
		_curtains.create("Curtains", [th.material("Linen curtains", (0.55, 0.50, 0.42))])
