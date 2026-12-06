# SPDX-License-Identifier: GPL-2.0-or-later
"""Depth maps of the HD Main Squares, for drawing walkers between their houses.

A Main Square is one picture, but people walk on it: they must be drawn over its paving
and behind its houses, stalls and fountain. This renders each square once more with the
same scene and camera as its render_hd_*_marketplace.py (that script runs unchanged; only
its renders are caught) and keeps the depth of every pixel instead of its colour. From it
each pixel gets the screen row of the ground point under it (its foot):

    art/mainsquare-depth/<action set>/<rotation>.png   768x448 (the native picture's pixels), grey:
        0     no picture here
        255   flat: paving, earth, paths (drawn under the walkers)
        1-254 1 + the foot's row in the logical 384x224 picture (a house's wall, roof, a stall)

The port (tools/convert_uh.py) cuts each picture of a square by it into its flat part and
bands of upright pixels, and sorts each band by its foot, as it sorts the walkers by theirs.

Run with Blender 2.79 from the fork's checkout that has external/ (its render scripts are
in development/), one square at a time:
  cd ../unknown-horizons && external/blender-2.79b-linux-glibc219-x86_64/blender -b \\
    external/uh-gfx/pioneer-static/marketplace-settlers.blend \\
    -P ../to-the-unknown/tools/render_mainsquare_depth.py -- --square settlers \\
    --out ../to-the-unknown/art/mainsquare-depth
Squares: sailors (mainsquare-sailors.blend), pioneers (marketplace-pioneers.blend),
settlers (marketplace-settlers.blend), citizens (marketplace-citizens-janexx.blend).
"""
import argparse
import importlib.util
import os
import re
import sys
import tempfile

import bpy
import numpy
from mathutils import Vector

SCRIPTS = os.path.abspath('development')  # the fork's render scripts (run from its checkout)
SQUARES = {
	'sailors': ('render_hd_sailor_marketplace.py', 'as_mainsquare0'),
	'pioneers': ('render_hd_pioneer_marketplace.py', 'as_mainsquare_wooden0'),
	'settlers': ('render_hd_settler_marketplace.py', 'as_mainsquare_timberframed0'),
	'citizens': ('render_hd_citizen_marketplace.py', 'as_mainsquare_stone0'),
}
FLAT_PX = 8  # native pixels between a pixel and its foot below which it counts as flat
SCRATCH = os.environ.get('DEPTH_TMP') or tempfile.mkdtemp(prefix='mainsquare-depth-')  # renders made on the way


def load_script(name):
	spec = importlib.util.spec_from_file_location(name[:-3], os.path.join(SCRIPTS, name))
	module = importlib.util.module_from_spec(spec)
	spec.loader.exec_module(module)
	return module


def depth_map(scene, exr_path):
	"""The grey map (numpy, top row first) from the Z pass of the last render."""
	image = bpy.data.images.load(exr_path)
	w, h = image.size
	z = numpy.array(image.pixels[:], dtype=numpy.float64).reshape(h, w, 4)[::-1, :, 0]
	bpy.data.images.remove(image)
	cam = scene.camera
	assert cam.data.type == 'ORTHO', cam.data.type
	frame = [Vector(c) for c in cam.data.view_frame(scene)]  # camera space: tr, br, bl, tl
	xs = [c.x for c in frame]
	ys = [c.y for c in frame]
	x0, x1, y0, y1 = min(xs), max(xs), min(ys), max(ys)
	# an orthographic camera's frame is in world units whatever the camera's scale (the rig
	# scales it): only its place and turn count, as for the Z pass
	location, rotation, _scale = cam.matrix_world.decompose()
	inverse = rotation.inverted()
	inside = z < 1e9
	rows, cols = numpy.nonzero(inside)
	# the camera-space point of each pixel's centre, `z` in front of the camera
	cx = x0 + (cols + .5) / w * (x1 - x0)
	cy = y1 - (rows + .5) / h * (y1 - y0)
	world = [location + rotation * Vector((float(a), float(b), -float(d)))
			for a, b, d in zip(cx, cy, z[rows, cols])]
	heights = numpy.array([p.z for p in world])
	ground = numpy.percentile(heights, 2)  # the paving: the lowest of what is seen
	out = numpy.zeros((h, w), dtype=numpy.uint8)
	for row, col, p in zip(rows, cols, world):
		foot = inverse * (Vector((p.x, p.y, ground)) - location)
		foot_row = (y1 - foot.y) / (y1 - y0) * h  # native pixels from the top
		if foot_row - row < FLAT_PX:
			out[row, col] = 255
		else:
			out[row, col] = 1 + int(min(253, max(0, foot_row / 2)))
	return out


def save_grey(pixels, path):
	h, w = pixels.shape
	image = bpy.data.images.new(os.path.basename(path), w, h, alpha=False)
	grey = (pixels[::-1].astype(numpy.float32) / 255.0).repeat(4).reshape(h, w, 4)
	grey[:, :, 3] = 1
	image.pixels = grey.ravel().tolist()
	image.filepath_raw = path
	image.file_format = 'PNG'
	image.save()
	bpy.data.images.remove(image)


class CaughtRender:
	"""bpy.ops.render with render() caught: the first render of each rotation gives the depth
	map; the other renders are not made (an empty file stands where the script expects one)."""

	def __init__(self, real, out, action_set):
		self.real, self.out, self.action_set, self.done = real, out, action_set, set()

	def render(self, write_still=False, **kw):
		scene = bpy.context.scene
		target = scene.render.filepath
		match = re.search(r'/(?:idle|raw)/(\d+)/', target.replace('\\', '/'))
		if match is None or match.group(1) in self.done:
			if write_still and target.endswith('.png'):
				os.makedirs(os.path.dirname(target), exist_ok=True)
				open(target, 'wb').close()
			return {'FINISHED'}
		angle = match.group(1)
		self.done.add(angle)
		scene.render.use_antialiasing = False  # the depth of one sample per pixel
		scene.render.layers[0].use_pass_z = True
		scene.use_nodes = True
		scene.render.use_compositing = True
		scene.render.use_sequencer = False
		tree = scene.node_tree
		for node in list(tree.nodes):
			tree.nodes.remove(node)
		layers = tree.nodes.new('CompositorNodeRLayers')
		composite = tree.nodes.new('CompositorNodeComposite')
		tree.links.new(layers.outputs['Image'], composite.inputs['Image'])
		files = tree.nodes.new('CompositorNodeOutputFile')
		files.base_path = os.path.join(SCRATCH, angle)
		files.format.file_format = 'OPEN_EXR'
		files.format.color_depth = '32'
		files.file_slots[0].path = 'z'
		tree.links.new(layers.outputs['Depth' if 'Depth' in layers.outputs else 'Z'], files.inputs[0])
		if not (os.path.isdir(files.base_path) and any(f.endswith('.exr') for f in os.listdir(files.base_path))):
			self.real.render()  # (a depth render of an earlier run is used again)
		exr = [f for f in os.listdir(files.base_path) if f.startswith('z') and f.endswith('.exr')]
		assert len(exr) == 1, exr
		grey = depth_map(scene, os.path.join(files.base_path, exr[0]))
		path = os.path.join(self.out, self.action_set, angle + '.png')
		os.makedirs(os.path.dirname(path), exist_ok=True)
		save_grey(grey, path)
		flat = int((grey == 255).sum())
		upright = int(((grey > 0) & (grey < 255)).sum())
		print('DEPTH', self.action_set, angle, 'flat', flat, 'upright', upright, '->', path)
		if write_still and target.endswith('.png'):
			os.makedirs(os.path.dirname(target), exist_ok=True)
			open(target, 'wb').close()
		return {'FINISHED'}

	def __getattr__(self, name):
		return getattr(self.real, name)


class Ops:
	def __init__(self, real, render):
		self._real, self._render = real, render

	def __getattr__(self, name):
		return self._render if name == 'render' else getattr(self._real, name)


def main():
	parser = argparse.ArgumentParser()
	parser.add_argument('--square', choices=sorted(SQUARES), required=True)
	parser.add_argument('--out', required=True)
	args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
	script, action_set = SQUARES[args.square]
	module = load_script(script)
	scratch_out = os.path.join(SCRATCH, 'script-out')
	if hasattr(module, 'OUT'):  # the sailors' script writes to a fixed folder
		module.OUT = scratch_out
	sys.argv = [sys.argv[0], '--', '--out', scratch_out]
	caught = CaughtRender(bpy.ops.render, os.path.abspath(args.out), action_set)
	real_ops = bpy.ops
	bpy.ops = Ops(real_ops, caught)
	module.bpy.ops = bpy.ops
	try:
		module.main()
	except AssertionError:
		if len(caught.done) < 4:
			raise
	finally:
		bpy.ops = real_ops
	assert len(caught.done) == 4, caught.done
	print('PASS: depth maps of', action_set, sorted(caught.done))


if __name__ == '__main__':
	main()
