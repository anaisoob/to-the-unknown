"""Renders the main menu's ship's wheel and its button icons in HD with Blender 2.79 Internal,
from dauerflucher's scenes for Unknown Horizons (https://github.com/unknown-horizons/gfx,
dauerflucher/gui), with their own cameras, lamps and materials: the icons at 192 px (the game's
were 48), the wheel at 1200 px (600).

    blender -b --python render.py -- SRC OUT [NAME ...]

SRC holds the .blend files, OUT gets <name>.png; finish.py then makes the grey copies.
"""
import os
import sys

import bpy

# name: file, scene layers shown (0: the lamps and camera), size, material colours changed
# (and APPEND: objects of another scene put in, scaled about the origin, then moved)
APPEND = {
	# "Editor" (the game's icon, a pipette over grass, has no original): the boards with the
	# hammer of dauerflucher's tools
	'editor': ('tools-BLENDER_v246.blend', ['Cube', 'Cylinder'], 0.55, (0.2, 0.0, 0.4)),
}
JOBS = {
	'editor': ('boards-BLENDER_v246.blend', [0], 192, {}),
	'compass': ('compass-BLENDER_v245.blend', [0, 1], 192, {}),
	'multiplayer': ('multiplayer-BLENDER_v247.blend', [0, 1], 192, {}),
	'gears': ('logbook-BLENDER_v245.blend', [0, 2], 192, {}),
	# the game's credits icon is the same book with a red cover
	'log': ('logbook-BLENDER_v245.blend', [0, 1], 192, {'book_cover': (0.42, 0.1, 0.07)}),
	'help': ('help-BLENDER_v247.blend', [0, 1], 192, {}),
	'door': ('door-BLENDER_v245.blend', [0, 2], 192, {}),
	'continue': ('load-save-BLENDER_v247.blend', [0, 1], 192, {}),
	# "Load game": the floppy and the scene's arrow out of it, green as the game's icon
	'load': ('load-save-BLENDER_v247.blend', [0, 1, 2], 192, {'arrow': (0.25, 0.62, 0.08)}),
	'wheel': ('gui-BLENDER_v249.blend', [0, 1], 1200, {}),
}

args = sys.argv[sys.argv.index('--') + 1:]
src, out = args[0], args[1]
os.makedirs(out, exist_ok=True)
ONLY = args[2:]
for name, (blend, layers, size, colours) in sorted(JOBS.items()):
	if ONLY and name not in ONLY:
		continue
	bpy.ops.wm.open_mainfile(filepath=os.path.join(src, blend))
	sc = bpy.context.scene
	for f in bpy.data.fonts:  # the help icon's Gentium Alt Italic 1.02 (OFL), beside the scenes
		if f.filepath.endswith('GenAI102.ttf'):
			f.filepath = os.path.join(src, 'GentiumAlt-I.ttf')
	for i in bpy.data.images:  # the compass's dial: compass_texture.py
		if i.filepath == '//compass_texture.png':
			i.filepath = os.path.join(src, 'compass_texture.png')
			i.reload()
	if name in APPEND:
		other, names, scale, move = APPEND[name]
		with bpy.data.libraries.load(os.path.join(src, other)) as (there, here):
			here.objects = [n for n in there.objects if n in names]
		for o in here.objects:
			sc.objects.link(o)
			o.layers = [i == 0 for i in range(20)]
			o.location = [v * scale + m for v, m in zip(o.location, move)]
			o.scale = [v * scale for v in o.scale]
	sc.layers = [i in layers for i in range(20)]
	shown = [o for o in sc.objects if any(o.layers[i] for i in layers)]
	for o in shown:
		for slot in o.material_slots:
			m = slot.material
			if m is None:
				continue
			for key, colour in colours.items():
				# the arrow's material is named after its colour (rot, red, ...): any on layer 2
				if m.name == key or (key == 'arrow' and o.layers[2] and not o.layers[1]):
					m.diffuse_color = colour
					for t in m.texture_slots:
						if t is not None and t.use_map_color_diffuse:
							t.color = colour
	sc.render.resolution_x = sc.render.resolution_y = size
	sc.render.resolution_percentage = 100
	sc.render.use_antialiasing = True
	sc.render.antialiasing_samples = '16'
	sc.render.alpha_mode = 'TRANSPARENT'
	sc.render.image_settings.file_format = 'PNG'
	sc.render.image_settings.color_mode = 'RGBA'
	sc.render.filepath = os.path.join(out, name + '.png')
	bpy.ops.render.render(write_still=True)
