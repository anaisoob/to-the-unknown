# SPDX-License-Identifier: GPL-2.0-or-later
"""The sailors' tents with a burning campfire (as_tent1, as_tent4, as_tent5), 25 frames a view.

Blender 2.79, Blender Internal, the original models and their particle fire:
    blender -b <model.blend> --python render_tents.py -- --set as_tent1 --out <art/sailor-tents>

as_tent1: uh_sailor_tent_02-BLENDER-v257.blend (Fabian Riedel / Kaschte),
as_tent4, as_tent5: riidom's uh_sailor_tent_02_A.blend and uh_sailor_tent_02_B.blend.

The fork's render (development/render_hd_residential.py) turned the models for each view,
but the fire's particles are baked in world space: they stayed where the first view had
them and burned on a tent or a crate. Here the camera and the lamps go round the scene
instead, so the fire stays in its pit. riidom's two tents came with the fire's bake of
Kaschte's model (its pit elsewhere): it is freed, so the flames rise from their own pit. As in the fork's render, the broken grass hair is
removed and the grass planes it grew from are hidden; the frame and canvas are the same.
"""
import argparse
import math
import os
import sys

import bpy
from mathutils import Matrix

FRAMES = 25          # a second a loop (tm_1000), as the fork's as_tent1
WARM_UP = 50         # the fire burns steadily from here


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument('--set', required=True)
    parser.add_argument('--out', required=True)
    args = parser.parse_args(sys.argv[sys.argv.index('--') + 1:])
    assert bpy.app.version < (2, 80, 0)
    scene = bpy.context.scene
    assert scene.render.engine == 'BLENDER_RENDER'
    for obj in list(scene.objects):
        for modifier in list(obj.modifiers):
            if modifier.type == 'PARTICLE_SYSTEM' and modifier.particle_system.settings.type == 'HAIR':
                obj.modifiers.remove(modifier)
        if any(m and m.name in ('Material.002', 'Material.013') for m in getattr(obj.data, 'materials', [])):
            obj.hide_render = True
        if obj.type == 'MESH' and not len(obj.data.vertices):
            scene.objects.unlink(obj)
            bpy.data.objects.remove(obj)
    emitters = [o for o in scene.objects for m in o.modifiers
                if m.type == 'PARTICLE_SYSTEM' and m.particle_system.settings.type == 'EMITTER']
    assert emitters, 'this model has no fire'
    # riidom's variants took the fire with its bake from Kaschte's model, where the pit lies
    # elsewhere: the baked flames would burn there. The bake goes, the fire burns anew from
    # its emitters in the pit (the warm-up below simulates it frame by frame).
    bpy.ops.ptcache.free_bake_all({'scene': scene})
    scene.layers = [i == 0 for i in range(20)]
    for layer in scene.render.layers:
        layer.layers = list(scene.layers)
        layer.layers_exclude = [False] * 20
    camera = scene.camera
    camera.data.ortho_scale = 4.2 * 160 / 128
    camera.data.sensor_fit = 'VERTICAL'
    camera.data.shift_x, camera.data.shift_y = 0, .2
    scene.render.resolution_x, scene.render.resolution_y = 384, 320
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = 'PNG'
    scene.render.image_settings.color_mode = 'RGBA'
    scene.render.alpha_mode = 'TRANSPARENT'
    scene.render.use_antialiasing = True
    scene.render.antialiasing_samples = '16'
    scene.render.use_stamp = False
    scene.render.threads_mode, scene.render.threads = 'FIXED', 4
    # the camera and the lamps go round; the scene (and its baked fire) stays
    movers = [o for o in scene.objects if o.type in ('CAMERA', 'LAMP')]
    originals = {}
    for obj in movers:
        world = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = world
        originals[obj.name] = world
    for frame in range(1, WARM_UP + 1):
        scene.frame_set(frame)
    out = os.path.join(args.out, args.set, 'idle')
    os.makedirs(out, exist_ok=True)
    open(os.path.join(out, 'tm_1000'), 'a').close()
    for index, angle in enumerate((45, 135, 225, 315)):
        turn = Matrix.Rotation(math.radians(-90 * index), 4, 'Z')  # the fork turned the models +90
        for obj in movers:
            obj.matrix_world = turn * originals[obj.name]
        for frame in range(FRAMES):
            scene.frame_set(WARM_UP + 1 + frame)
            path = os.path.join(out, str(angle), '%04d@2x.png' % (frame + 1))
            os.makedirs(os.path.dirname(path), exist_ok=True)
            scene.render.filepath = os.path.abspath(path)
            bpy.ops.render.render(write_still=True)
        print('TENT', args.set, angle, flush=True)


if __name__ == '__main__':
    main()
