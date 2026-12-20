# SPDX-License-Identifier: GPL-2.0-or-later
"""Goods icons whose original icon scene is lost, composed from the models of the game's own
buildings (Blender 2.79, which still reads their materials).

- 021 clay: the old icon (Andreas Lis's 2010 build-menu clay pit icon, scaled down) has no
  surviving scene. It is composed from Terwarf's clay pit (clay-pit.blend in the gfx
  repository's terwarf/buildings/uh_pioneers_clay_pit-BLENDER_v249.blend): its wheelbarrow,
  filled with the clay heap of the same pit, and its shovel leaning across the cart with the
  blade at the bottom left, as in the old icon; seen at a slant from the front and
  from above, so the clay in the cart shows; the handles and the shovel's
  shaft are lengthened, as in the old icon.

- 016 education: the old icon (eoc's 2010 school build-menu icon, scaled down) has no surviving
  source; it reuses the build-menu school icon (021), composed from Andreas Lis's logbook model
  (art/buildmenu-icons, render_model.py), framed as the old goods icon.

- 027 social life: the old icon (eoc's 2011 placeholder) puts his pewter mug next to Matthias
  Dittrich's three blue goblets. It is put together again from both originals: the mug from
  eoc's 400 px mug.xcf (coloured as the build menu's tavern icon 032), the goblets rendered from
  the distillery icon scene without its bottle.

- 091 beer: the old icon (Jana Weigel's 2016 stein) has no surviving scene and the game has no
  3D mug. A pewter stein is turned from the outline of eoc's mug.xcf, with a head of foam, and
  rendered in Jana Weigel's brewery build-menu scene in place of its barrel (beer_stein.py).

    python3 art/resource-icon-reconstructions/compose_from_game.py [--icon 021]

Writes the goods icon (original-renders/ and selected/<id>@2x.png, 64 px) and, for 021, the
clay pit's build-menu icon (art/buildmenu-icons/icons/buildmenu/025@2x.png, 92 px: the old one
was the same picture), each framed like the old picture it replaces. UH: the Unknown Horizons checkout (default
../unknown-horizons).
"""

import json
import math
import os
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

HERE = Path(__file__).resolve().parent
UH = Path(os.environ.get('UH', HERE.parents[2] / 'unknown-horizons'))
STATIC = UH / 'external/uh-gfx/pioneer-static'
BLENDER = UH / 'external/blender-2.79b-linux-glibc219-x86_64/blender'

ICONS = {'021': 'clay-pit'}
# where each composition goes: (old picture it replaces, outputs at twice its size)
TARGETS = {'021': [('content/gui/icons/resources/32/021.png', [HERE / 'original-renders/021@2x.png',
                                                               HERE / 'selected/021@2x.png']),
                   ('content/gui/icons/buildmenu/025.png', [HERE.parent / 'buildmenu-icons/icons/buildmenu/025@2x.png'])]}
# goods icons that reuse a finished build-menu icon of the same picture
REFRAMED = {'016': (HERE.parent / 'buildmenu-icons/icons/buildmenu/021@2x.png',
                    [HERE / 'original-renders/016@2x.png', HERE / 'selected/016@2x.png'])}
CART = ['wheelbarrow'] + ['wheelbarrow.%03d' % i for i in range(1, 7)]
SHOVEL = ['spade_03', 'spade_01.006', 'spade_01.007']  # blade, shaft, grip
HEAP = 'Clay heap'
HANDLES, SHAFT, SHIFT = 1.3, 1.35, (-.08, .1, .25)  # 021: handle and shaft stretch, shovel offset


def clay(scene):
    """The clay pit's cart filled with its clay heap, the shovel leaning across (inside Blender)."""
    import bpy
    from mathutils import Matrix, Vector
    az, el = math.radians(-15), math.radians(35)
    view = Vector((math.cos(el) * math.cos(az), math.cos(el) * math.sin(az), math.sin(el)))
    rotation = view.to_track_quat('Z', 'Y')
    right, up = rotation * Vector((1, 0, 0)), rotation * Vector((0, 1, 0))

    def points(obj):
        return [obj.matrix_world * v.co for v in obj.data.vertices]

    def centre(obj):
        pts = points(obj)
        return sum(pts, Vector()) / len(pts)

    def bounds(pts):
        return (Vector([min(p[i] for p in pts) for i in range(3)]),
                Vector([max(p[i] for p in pts) for i in range(3)]))

    # loose parts, so each can be moved and stretched on its own
    for name in SHOVEL + CART:
        obj = scene.objects[name]
        if obj.parent:
            world = obj.matrix_world.copy()
            obj.parent = None
            obj.matrix_world = world
    # longer handles: the two side bars stretched away from the wheel, as in the old icon
    for name in ('wheelbarrow.001', 'wheelbarrow.002'):
        obj = scene.objects[name]
        wheel_end = max(points(obj), key=lambda p: p.x).x
        stretch = Matrix.Identity(4)
        stretch[0][0] = HANDLES
        obj.matrix_world = (Matrix.Translation((wheel_end, 0, 0)) * stretch
                            * Matrix.Translation((-wheel_end, 0, 0)) * obj.matrix_world)
    # the shovel: blade at the bottom left, shaft up to the right across the cart
    parts = [scene.objects[name] for name in SHOVEL]
    # a longer shaft, the grip moved up with it
    blade_top = centre(parts[0])
    shaft_dir = (centre(parts[2]) - blade_top).normalized()
    reach = max((p - blade_top).dot(shaft_dir) for p in points(parts[1]))
    along = shaft_dir.to_track_quat('X', 'Z').to_matrix().to_4x4()
    stretch = Matrix.Identity(4)
    stretch[0][0] = SHAFT
    parts[1].matrix_world = (Matrix.Translation(blade_top) * along * stretch * along.inverted()
                             * Matrix.Translation(-blade_top) * parts[1].matrix_world)
    parts[2].matrix_world = Matrix.Translation(shaft_dir * reach * (SHAFT - 1)) * parts[2].matrix_world
    blade, grip = centre(parts[0]), centre(parts[2])
    shaft = (up * .88 + right * .46).normalized()
    turn = (grip - blade).normalized().rotation_difference(shaft)
    # then spin it about the shaft so the flat blade faces the camera, not its edge
    corners = [parts[0].matrix_world * v.co for v in parts[0].data.vertices]

    def side(face):  # the blade is a scaled cube: measure its faces in the world
        a, b, c = (corners[i] for i in face.vertices[:3])
        return (b - a).cross(c - a)
    face = max((side(f) for f in parts[0].data.polygons), key=lambda n: n.length)
    face = turn * face
    face, towards = face - shaft * face.dot(shaft), view - shaft * view.dot(shaft)
    turn = face.normalized().rotation_difference(towards.normalized()) * turn
    cart = [scene.objects[name] for name in CART]
    middle = sum((centre(obj) for obj in cart), Vector()) / len(cart)
    target = middle + right * SHIFT[0] + up * SHIFT[1] + view * SHIFT[2]
    move = (Matrix.Translation(target) * Matrix.Scale(1.15, 4) * turn.to_matrix().to_4x4()
            * Matrix.Translation(-(blade + grip) / 2))
    for obj in parts:
        obj.matrix_world = move * obj.matrix_world
    steel = parts[0].data.materials[0].copy()  # the blade only: the cart's tray shares the material
    parts[0].data.materials[0] = steel
    steel.diffuse_color, steel.diffuse_intensity, steel.emit = (.66, .67, .70), .9, .1
    for slot in steel.texture_slots:
        if slot and slot.use_map_color_diffuse:
            slot.diffuse_color_factor = .3
    # the pit's clay heap ('Cube.072') in the tray
    heap = scene.objects['Cube.072']
    heap.name = HEAP
    low, high = bounds(points(scene.objects['wheelbarrow']))
    hlow, hhigh = bounds(points(heap))
    base = (hlow + hhigh) / 2
    base.z = hlow.z
    size = min((high.x - low.x) / (hhigh.x - hlow.x), (high.y - low.y) / (hhigh.y - hlow.y)) * .8
    seat = (low + high) / 2
    seat.z = high.z - (high.z - low.z) * .5
    stretch = Matrix.Identity(4)
    stretch[0][0] = stretch[1][1] = size
    stretch[2][2] = size * .8
    heap.matrix_world = Matrix.Translation(seat) * stretch * Matrix.Translation(-base) * heap.matrix_world
    return view, rotation, cart + parts


def blender_main(icon, out):
    import bpy
    from mathutils import Matrix, Vector
    scene = bpy.context.scene
    keep = set(CART + SHOVEL + ['Cube.072'])
    for obj in scene.objects:
        if obj.type in ('MESH', 'CURVE', 'META', 'SURFACE'):
            obj.hide_render = obj.name not in keep
    scene.layers = [True] * 20
    for layer in scene.render.layers:
        layer.layers, layer.layers_exclude = [True] * 20, [False] * 20
    scene.update()
    view, rotation, framed = {'021': clay}[icon](scene)
    scene.update()
    right, up = rotation * Vector((1, 0, 0)), rotation * Vector((0, 1, 0))
    pts = []
    for obj in framed:  # as rendered, with modifiers
        mesh = obj.to_mesh(scene, True, 'RENDER')
        pts += [obj.matrix_world * v.co for v in mesh.vertices]
        bpy.data.meshes.remove(mesh)
    across, along, depth = ([p.dot(axis) for p in pts] for axis in (right, up, view))
    camera = scene.camera
    camera.parent = None
    camera.animation_data_clear()
    for constraint in list(camera.constraints):
        camera.constraints.remove(constraint)
    centre = right * (min(across) + max(across)) / 2 + up * (min(along) + max(along)) / 2 + view * max(depth)
    camera.matrix_world = Matrix.Translation(centre + view * 20) * rotation.to_matrix().to_4x4()
    camera.data.type = 'ORTHO'
    camera.data.shift_x = camera.data.shift_y = 0
    camera.data.clip_start, camera.data.clip_end = .01, 200
    camera.data.ortho_scale = max(max(across) - min(across), max(along) - min(along)) * 1.6  # roomy: frame_to_reference crops to the drawing
    lamp = bpy.data.lamps.new('fill', 'SUN')
    lamp.energy, lamp.shadow_method = .3, 'NOSHADOW'
    fill = bpy.data.objects.new('fill', lamp)
    scene.objects.link(fill)
    fill.layers = [True] * 20
    fill.matrix_world = (view + right * .6 + up * .5).normalized().to_track_quat('Z', 'Y').to_matrix().to_4x4()
    render = scene.render
    render.resolution_x = render.resolution_y = 512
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


def frame(raw, reference, output):
    """Size and place the drawing as the old picture's, in a picture twice its size."""
    from render_originals import alpha_bounds
    width, height, x, y = alpha_bounds(raw)
    old_width, old_height, old_x, old_y = alpha_bounds(reference)
    size = subprocess.check_output(['magick', 'identify', '-format', '%w', str(reference)], text=True)
    scale = min(2 * old_width / width, 2 * old_height / height)
    left = round(2 * old_x + old_width - scale * (x + width / 2))
    top = round(2 * old_y + old_height - scale * (y + height / 2))
    with tempfile.TemporaryDirectory() as tmp:
        resized = Path(tmp) / 'resized.png'
        subprocess.run(['magick', str(raw), '-filter', 'Lanczos', '-resize', '%d%%' % round(100 * scale),
                        str(resized)], check=True)
        side = 2 * int(size)
        subprocess.run(['magick', '-size', '%dx%d' % (side, side), 'xc:none', str(resized), '-gravity', 'northwest',
                        '-geometry', '%+d%+d' % (left, top), '-compose', 'Over', '-composite', '-strip',
                        'PNG32:' + str(output)], check=True)


def social_life(output):
    """027: eoc's mug in front of Matthias Dittrich's goblets, laid out as the old icon."""
    gfx = UH / 'external/uh-gfx/buildmenu-originals'
    mug_xcf = str(gfx / 'eoc/gui/icons/buildmenu/mug.xcf')
    with tempfile.TemporaryDirectory() as tmp:
        tmp = Path(tmp)
        subprocess.run([str(BLENDER), '-b', '-noaudio', '--disable-autoexec',
                        str(gfx / 'manthus/destillery/GUI-BLENDER_v256.blend'), '--python',
                        str(HERE / 'render_original_scene.py'), '--',
                        json.dumps({'hide': ['Bottle'], 'frame_visible': True, 'output': str(tmp / 'goblets.png')})],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        # the mug's body and drink layers, tinted as build-menu icon 032
        subprocess.run(['magick', mug_xcf + '[3]', '-colorspace', 'sRGB', '-fill', '#79694a', '-colorize', '32%',
                        str(tmp / 'body.png')], check=True)
        subprocess.run(['magick', mug_xcf + '[0]', '-colorspace', 'sRGB',
                        '-channel', 'R', '-evaluate', 'multiply', '1.85', '+channel',
                        '-channel', 'G', '-evaluate', 'multiply', '1.48', '+channel',
                        '-channel', 'B', '-evaluate', 'multiply', '.65', '+channel',
                        '-fill', '#d0b886', '-colorize', '28%', str(tmp / 'drink.png')], check=True)
        subprocess.run(['magick', '-background', 'none', str(tmp / 'body.png'), str(tmp / 'drink.png'),
                        '-flatten', '-trim', '+repage', '-filter', 'Lanczos', '-resize', 'x46', str(tmp / 'mug.png')],
                       check=True)
        subprocess.run(['magick', '-size', '64x64', 'xc:none',
                        '(', str(tmp / 'goblets.png'), '-trim', '+repage', '-filter', 'Lanczos', '-resize', '42x48', ')',
                        '-geometry', '+22+10', '-composite', str(tmp / 'mug.png'), '-geometry', '+2+14', '-composite',
                        '-strip', 'PNG32:' + str(output)], check=True)


def beer(output):
    """091: a stein turned from eoc's mug drawing, in Jana Weigel's brewery icon scene."""
    scene = UH / 'external/uh-gfx/buildmenu-originals/janexx/gui/buildmenu_icons/Brewery/brewery_buildmenuIcon.blend'
    with tempfile.TemporaryDirectory() as tmp:
        raw = Path(tmp) / 'stein.png'
        subprocess.run([str(BLENDER), '-b', '-noaudio', '--disable-autoexec', str(scene),
                        '--python', str(HERE / 'beer_stein.py'), '--python', str(HERE / 'render_original_scene.py'),
                        '--', json.dumps({'frame_visible': True, 'output': str(raw)})],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        # wider than the old stein: fitted to the picture instead of the old one's outline
        subprocess.run(['magick', str(raw), '-trim', '+repage', '-filter', 'Lanczos', '-resize', '60x60',
                        '-background', 'none', '-gravity', 'center', '-extent', '64x64', '-strip',
                        'PNG32:' + str(output)], check=True)


# goods icons put together from original pictures and renders
LAID_OUT = {'027': social_life, '091': beer}


def main():
    import argparse
    sys.path.insert(0, str(HERE))
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--icon', action='append', choices=sorted(set(ICONS) | set(REFRAMED) | set(LAID_OUT)))
    args = parser.parse_args()
    for icon in args.icon or sorted(set(ICONS) | set(REFRAMED) | set(LAID_OUT)):
        if icon in LAID_OUT:
            out = HERE / 'original-renders' / (icon + '@2x.png')
            LAID_OUT[icon](out)
            shutil.copy(out, HERE / 'selected' / out.name)
            print(out)
            continue
        if icon in REFRAMED:
            source, outputs = REFRAMED[icon]
            frame(source, UH / 'content/gui/icons/resources/32' / (icon + '.png'), outputs[0])
            for copy in outputs[1:]:
                shutil.copy(outputs[0], copy)
            print(outputs[0])
            continue
        with tempfile.TemporaryDirectory() as tmp:
            raw = Path(tmp) / 'raw.png'
            subprocess.run([str(BLENDER), '-b', str(STATIC / (ICONS[icon] + '.blend')), '--disable-autoexec',
                            '--python', __file__, '--', json.dumps([icon, str(raw)])],
                           check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            for reference, outputs in TARGETS[icon]:
                frame(raw, UH / reference, outputs[0])
                for copy in outputs[1:]:
                    shutil.copy(outputs[0], copy)
                print(outputs[0])


if __name__ == '__main__':
    if '--' in sys.argv and 'bpy' in sys.modules:
        blender_main(*json.loads(sys.argv[sys.argv.index('--') + 1]))
    else:
        main()
