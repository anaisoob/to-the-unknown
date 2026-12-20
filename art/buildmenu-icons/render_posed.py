# SPDX-License-Identifier: GPL-2.0-or-later
"""Build-menu icons 018 (sheep), 038 (cattle), 053 (barracks) and 066 (weaponsmith), posed from
the original objects of the Unknown Horizons building models in Blender 2.79 and composed like
the old icons.

- 018: pasture.blend's sheep, its whole fleece made woolly (subdivided, displaced by a clouds
  texture, lighter wool), on the pasture's own grass, feathered round.
- 038: cattlerun.blend's cow as it stands, cropped to the head over the cattle run's grass,
  feathered.
- 053: barracks.blend's training dummy and three archery targets (the objects the old icon shows),
  the dummy moved behind the row of targets; the targets' too strong ambient light lowered.
- 066: weaponsmith.blend's anvil on its block with its hammer, turned side on, and one of the
  barracks swords leaning in front, as in the old icon.

    python3 art/buildmenu-icons/render_posed.py [--icon 018 ...]

Runs itself in Blender 2.79 for each icon (UH: the Unknown Horizons checkout, default
../unknown-horizons), writes icons/buildmenu/<id>@2x.png (92 px).
"""

import json
import math
import os
import subprocess
import sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
UH = Path(os.environ.get('UH', HERE.parents[2] / 'unknown-horizons'))
STATIC = UH / 'external/uh-gfx/pioneer-static'
BLENDER = UH / 'external/blender-2.79b-linux-glibc219-x86_64/blender'
SIZE = 92

# icon -> blend, objects shown, camera azimuth and elevation (degrees), extra light, renders
# (name: objects in it), the crop of the 768 px render (x, y, size) or None for the whole,
# the feather (centre x, y, inner and outer radius at 92 px) or None
ICONS = {
    '018': dict(blend='pasture', keep=['sheep 1'], ground=['grassground', 'flowers'], az=-20, el=35,
                fill=.3, pad=1.3, crop=None, feather=(46, 50, 36, 46)),
    '038': dict(blend='cattlerun', keep=['cow1_female'], ground=['grassground', 'grass_yellow', 'flowers'],
                az=-110, el=28, fill=.35, pad=1.08, crop=(0, 170, 300), feather=(38, 50, 28, 50)),
    '053': dict(blend='barracks', keep=['dummy', 'Cylinder', 'Cylinder.001', 'Cylinder.002'], ground=[],
                az=160, el=25, fill=.3, pad=1.04, crop=None, feather=None),
    '066': dict(blend='weaponsmith', keep=['Cube.003', 'KingdomLongsword.005', 'hammer.001'], ground=[],
                az=-80, el=28, fill=.35, pad=1.04, crop=None, feather=None),
}


def pose(icon, scene, static):
    """Change the original scene for the icon (inside Blender)."""
    import bpy
    from mathutils import Matrix, Vector
    if icon == '018':
        sheep = scene.objects['sheep 1']
        sub = sheep.modifiers.new('wool', 'SUBSURF')
        sub.levels = sub.render_levels = 2
        tex = bpy.data.textures.new('fluff', 'CLOUDS')
        tex.noise_scale, tex.noise_depth = .03, 2
        disp = sheep.modifiers.new('fluff', 'DISPLACE')
        disp.texture, disp.strength, disp.mid_level = tex, .035, .5
        wool = bpy.data.materials['wool']
        wool.diffuse_color, wool.diffuse_intensity = (.93, .92, .88), .9
        for slot in wool.texture_slots:
            if slot:
                slot.diffuse_color_factor = .25
        for name in ('yellow', 'grass'):  # the pasture's grass greener, as in the old icon
            mat = bpy.data.materials.get(name)
            if mat:
                mat.diffuse_color = (.25, .45, .12)
                for slot in mat.texture_slots:
                    if slot and slot.use_map_color_diffuse:
                        slot.diffuse_color_factor = min(slot.diffuse_color_factor, .5)
    elif icon == '053':
        dummy = scene.objects['dummy']
        dummy.location.x, dummy.location.y = 1.0, -.35
        dummy.scale *= 1.3
        dummy.rotation_euler.z += math.radians(-60)
        target = bpy.data.materials['Archery target']
        target.ambient = .5
        target.texture_slots[0].diffuse_color_factor = .8
        target.specular_intensity *= .3
    elif icon == '066':
        for image in bpy.data.images:
            path = static / 'weaponsmith-resources' / os.path.basename(image.filepath.replace('\\', '/'))
            if path.exists():
                image.filepath = str(path)
        anvil, hammer = scene.objects['Cube.003'], scene.objects['hammer.001']
        for mat in anvil.data.materials:
            mat.diffuse_intensity *= .75
        pivot = Vector((-.606, .537, 0))
        turn = Matrix.Translation(pivot) * Matrix.Rotation(math.radians(90), 4, 'Z') * Matrix.Translation(-pivot)
        for obj in (anvil, hammer):
            obj.matrix_world = turn * obj.matrix_world
        sword = scene.objects['KingdomLongsword.005']
        sword.modifiers.remove(sword.modifiers['Mirror'])
        sword.rotation_euler.y -= .12
        sword.scale *= 1.15
        scene.update()
        corners = [sword.matrix_world * Vector(c) for c in sword.bound_box]
        sword.location += Vector((-.52, .30, .22)) - sum(corners, Vector()) / 8


def blender_main(icon, objects, out, static=STATIC):
    """Render the icon's objects (inside Blender) with the camera of ICONS, framed on keep."""
    import bpy
    from mathutils import Matrix, Vector
    opt = ICONS[icon]
    scene = bpy.context.scene
    for obj in scene.objects:
        if obj.type in ('MESH', 'CURVE', 'META', 'SURFACE'):
            obj.hide_render = obj.name not in objects
    scene.layers = [True] * 20
    for layer in scene.render.layers:
        layer.layers, layer.layers_exclude = [True] * 20, [False] * 20
    scene.update()
    pose(icon, scene, Path(static))
    scene.update()
    az, el = math.radians(opt['az']), math.radians(opt['el'])
    view = Vector((math.cos(el) * math.cos(az), math.cos(el) * math.sin(az), math.sin(el)))
    rotation = view.to_track_quat('Z', 'Y')
    right, up = rotation * Vector((1, 0, 0)), rotation * Vector((0, 1, 0))
    points = []
    for name in opt['keep']:
        obj = scene.objects[name]
        mesh = obj.to_mesh(scene, True, 'RENDER')
        points += [obj.matrix_world * v.co for v in mesh.vertices]
        bpy.data.meshes.remove(mesh)
    across, along, depth = ([p.dot(axis) for p in points] for axis in (right, up, view))
    centre = right * (min(across) + max(across)) / 2 + up * (min(along) + max(along)) / 2 + view * max(depth)
    camera = scene.camera
    camera.parent = None
    camera.animation_data_clear()
    for constraint in list(camera.constraints):
        camera.constraints.remove(constraint)
    camera.matrix_world = Matrix.Translation(centre + view * 20) * rotation.to_matrix().to_4x4()
    camera.data.type = 'ORTHO'
    camera.data.shift_x = camera.data.shift_y = 0
    camera.data.clip_start, camera.data.clip_end = .01, 200
    camera.data.ortho_scale = max(max(across) - min(across), max(along) - min(along)) * opt['pad']
    lamp = bpy.data.lamps.new('fill', 'SUN')
    lamp.energy, lamp.shadow_method = opt['fill'], 'NOSHADOW'
    fill = bpy.data.objects.new('fill', lamp)
    scene.objects.link(fill)
    fill.layers = [True] * 20
    fill.matrix_world = (view + right * .6 + up * .5).normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()
    render = scene.render
    render.resolution_x = render.resolution_y = 768
    render.resolution_percentage = 100
    render.use_border = render.use_stamp = False
    render.alpha_mode = 'TRANSPARENT'
    render.image_settings.file_format, render.image_settings.color_mode = 'PNG', 'RGBA'
    render.use_antialiasing = True
    scene.use_nodes = False
    for index, layer in enumerate(render.layers):
        layer.use = index == 0
    render.filepath = out
    bpy.ops.render.render(write_still=True)


def compose(icon, renders, out):
    """The icon at 92 px from its renders (ground under the objects), cropped and feathered."""
    import numpy
    from PIL import Image
    opt = ICONS[icon]
    picture = Image.new('RGBA', (768, 768))
    for path in renders:
        picture.alpha_composite(Image.open(path).convert('RGBA'))
    if opt['crop']:
        x, y, size = opt['crop']
        picture = picture.crop((x, y, x + size, y + size))
    if opt['feather']:
        picture = picture.resize((SIZE, SIZE), Image.LANCZOS)
        cx, cy, inner, outer = opt['feather']
        yy, xx = numpy.mgrid[0:SIZE, 0:SIZE]
        mask = numpy.clip((outer - numpy.hypot(xx - cx, yy - cy)) / (outer - inner), 0, 1)
        px = numpy.asarray(picture, dtype=float)
        px[..., 3] *= mask
        picture = Image.fromarray(px.astype('uint8'), 'RGBA')
    else:  # the objects alone: trimmed, 4 px free at the edges
        picture = picture.crop(picture.getchannel('A').getbbox())
        scale = (SIZE - 8) / max(picture.size)
        picture = picture.resize((max(1, round(picture.width * scale)), max(1, round(picture.height * scale))),
                                 Image.LANCZOS)
        framed = Image.new('RGBA', (SIZE, SIZE))
        framed.alpha_composite(picture, ((SIZE - picture.width) // 2, (SIZE - picture.height) // 2))
        picture = framed
    picture.save(out)


def main():
    import argparse
    import tempfile
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--icon', action='append', choices=sorted(ICONS))
    parser.add_argument('--out', type=Path, default=HERE / 'icons/buildmenu')
    parser.add_argument('--static', type=Path, default=STATIC)
    parser.add_argument('--blender', type=Path, default=BLENDER)
    args = parser.parse_args()
    args.out.mkdir(parents=True, exist_ok=True)
    for icon in args.icon or sorted(ICONS):
        opt = ICONS[icon]
        with tempfile.TemporaryDirectory() as tmp:
            renders = []
            for part, objects in (('ground', opt['keep'] + opt['ground']), ('objects', opt['keep'])):
                if part == 'ground' and not opt['ground']:
                    continue
                out = Path(tmp) / (part + '.png')
                subprocess.run([str(args.blender.resolve()), '-b', '-noaudio', '-t', '6', str(args.static.resolve() / (opt['blend'] + '.blend')), '--disable-autoexec',
                                '--python-exit-code', '1', '--python', __file__, '--',
                                json.dumps([icon, objects, str(out), str(args.static.resolve())])],
                               check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                renders.append(out)
            compose(icon, renders, args.out / (icon + '@2x.png'))
        print(icon)


if __name__ == '__main__':
    if '--' in sys.argv and 'bpy' in sys.modules:
        blender_main(*json.loads(sys.argv[sys.argv.index('--') + 1]))
    else:
        main()
