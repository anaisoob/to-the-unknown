# SPDX-License-Identifier: GPL-2.0-or-later
"""The chicken run: a field of the farm (3x3), hens by Maf'j Alvarez, coop by wolfgar74 (CC BY 4.0).

blender -b --factory-startup --disable-autoexec --python render_chickens.py -- VARIANT OUT [frames ...] [--angles ...]
VARIANT a (chosen): rail fence and grass, b: boards and a bare yard, c: wattle hurdles
"""
import glob
import math
import os
import random
import sys
from pathlib import Path

import bpy
from mathutils import Matrix, Vector

args = sys.argv[sys.argv.index('--')+1:]
variant, out = args[0], Path(args[1])
angles = (45, 135, 225, 315)
if '--angles' in args:
    angles = [int(x) for x in args[args.index('--angles')+1:]]
    args = args[:args.index('--angles')]
frames = [int(x) for x in args[2:]] or [1]
out.mkdir(parents=True, exist_ok=True)
ROOT = Path(os.environ.get('UH', Path(__file__).resolve().parents[3] / 'unknown-horizons'))  # the fork, with external/
HEN_HEIGHT = float(os.environ.get('HEN_HEIGHT', .22))  # tile units (.30 before: hens half as tall as the fence, nearly cows)
LOOP = 96            # frames, 8 s at 12 per second
FPS = 12
rnd = random.Random({'a': 5, 'b': 8, 'c': 11}[variant])
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene


def image_material(name, path, scale=1.0, value=1.0, sat=1.0, tint=(1, 1, 1), coords='Object'):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    b = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Roughness'].default_value = .95
    t = n.new('ShaderNodeTexImage')
    t.image = bpy.data.images.load(str(path))
    t.projection = 'BOX'
    t.projection_blend = .2
    c = n.new('ShaderNodeTexCoord')
    mp = n.new('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = (scale,)*3
    h = n.new('ShaderNodeHueSaturation')
    h.inputs['Value'].default_value = value
    h.inputs['Saturation'].default_value = sat
    k = n.new('ShaderNodeMix')
    k.data_type = 'RGBA'
    k.blend_type = 'MULTIPLY'
    k.inputs[0].default_value = 1
    k.inputs[7].default_value = (*tint, 1)
    l.new(c.outputs[coords], mp.inputs[0])
    l.new(mp.outputs[0], t.inputs[0])
    l.new(t.outputs[0], h.inputs['Color'])
    l.new(h.outputs[0], k.inputs[6])
    l.new(k.outputs[2], b.inputs['Base Color'])
    return m


def poly(name, which='diff'):
    return glob.glob(str(ROOT / 'external/polyhaven' / name / ('*%s*' % which)))[0]


# --- the hens: every frame of every action as one mesh
bpy.ops.import_scene.gltf(filepath=str(ROOT / 'external/uh-gfx/chicken/hen/scene.gltf'))
rig = bpy.data.objects['Object_5']
parts = [o for o in scene.objects if o.type == 'MESH' and o.name.startswith('Object_')]
poses = {}
rig.animation_data_create()
for track in rig.animation_data.nla_tracks:
    track.mute = True


def baked(action, frame):
    rig.animation_data.action = bpy.data.actions['chicken-rig|'+action]
    if hasattr(rig.animation_data, 'action_slot') and rig.animation_data.action_slot is None:
        rig.animation_data.action_slot = rig.animation_data.action.slots[0]
    scene.frame_set(frame)
    dg = bpy.context.evaluated_depsgraph_get()
    verts, faces, mats = [], [], []
    for o in parts:
        e = o.evaluated_get(dg)
        me = e.to_mesh()
        base = len(verts)
        verts += [e.matrix_world @ v.co for v in me.vertices]
        for p in me.polygons:
            faces.append([base+i for i in p.vertices])
            mats.append(me.materials[p.material_index].name.split('.')[0])
        e.to_mesh_clear()
    return verts, faces, mats


def plain(name, colour, rough=.9):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    b = next(x for x in m.node_tree.nodes if x.type == 'BSDF_PRINCIPLED')
    b.inputs['Base Color'].default_value = (*colour, 1)
    b.inputs['Roughness'].default_value = rough
    return m


FIXED = {'pale_red': plain('comb', (.62, .03, .03)), 'gold': plain('beak', (.75, .38, .05)),
         'buttermilk': plain('legs', (.7, .45, .15)), 'black': plain('eye', (.01, .01, .01))}
BREEDS = {'white': ((.82, .79, .72), (.70, .66, .58), (.55, .52, .46)),
          'brown': ((.34, .13, .045), (.24, .09, .03), (.13, .05, .02)),
          'buff': ((.62, .36, .12), (.50, .27, .08), (.34, .17, .05)),
          'dark': ((.06, .055, .05), (.10, .09, .08), (.03, .03, .03))}
FEATHERS = {b: [plain('%s%d' % (b, i), c) for i, c in enumerate(cs)] for b, cs in BREEDS.items()}
rest = baked('idle', 0)
lo = Vector([min(v[i] for v in rest[0]) for i in range(3)])
hi = Vector([max(v[i] for v in rest[0]) for i in range(3)])
size = HEN_HEIGHT/(hi.z-lo.z)
mid = Vector(((lo.x+hi.x)/2, (lo.y+hi.y)/2, lo.z))
# the beak says where the front is
beak = [v for f, m in zip(rest[1], rest[2]) if m == 'gold' for v in (rest[0][i] for i in f)]
front = sum((Vector(v) for v in beak), Vector())/len(beak)-mid
facing0 = math.atan2(front.y, front.x)
LENGTHS = {'idle': 27, 'pecking': 21, 'walking': 38, 'sitting-idle': 20}


geometry = {}


def geo(action, frame):
    key = (action, frame % (LENGTHS[action]+1) if action != 'walking' else frame % LENGTHS[action])
    if key not in geometry:
        v, f, m = baked(*key)
        verts = [(Vector(x)-mid)*size for x in v]
        if action == 'walking':  # the walk carries the hen forward: kept in place here
            back = ahead0()*(body_ahead(verts, m, f)-walk_start())
            verts = [x-back for x in verts]
        geometry[key] = (verts, f, m)
    return geometry[key]


def ahead0():
    return Vector((math.cos(facing0), math.sin(facing0), 0))


def body_ahead(verts, mats, faces):
    """How far forward the body (all but the legs) is."""
    legs = {i for f, m in zip(faces, mats) if m == 'buttermilk' for i in f}
    body = [verts[i].dot(ahead0()) for i in range(len(verts)) if i not in legs]
    return sum(body)/len(body)


_walk = []


def walk_start():
    """The body's place in the first frame of the walk; the walk's own way per cycle."""
    if not _walk:
        first, last = baked('walking', 0), baked('walking', LENGTHS['walking']-1)
        at = [body_ahead([(Vector(x)-mid)*size for x in b[0]], b[2], b[1]) for b in (first, last)]
        _walk.extend([at[0], (at[1]-at[0])*LENGTHS['walking']/(LENGTHS['walking']-1)])
    return _walk[0]


def vertices(action, at):
    """The pose between two frames of an action (at: a fraction of frames)."""
    i = math.floor(at)
    one, two = geo(action, i)[0], geo(action, i+1)[0]
    w = at-i
    return [p.lerp(q, w) for p, q in zip(one, two)]


def build_mesh(me, verts, breed):
    """The hen's mesh with these vertices (made anew for every frame)."""
    _, faces, names = geo('idle', 0)
    me.clear_geometry()
    me.from_pydata(verts, [], faces)
    me.materials.clear()
    slots = {}
    for p, name in zip(me.polygons, names):
        mat = FIXED.get(name) or FEATHERS[breed][{'white': 0, 'pale_grey': 1, 'mid_grey': 2}[name]]
        if mat.name not in slots:
            slots[mat.name] = len(me.materials)
            me.materials.append(mat)
        p.material_index = slots[mat.name]
        p.use_smooth = True


def stride():
    """How far a hen gets in one cycle of the walk, in tile units: the way the made walk
    carries the body forward (geo keeps it in place; then the foot on the ground slides
    back below the body just as fast as the hen is moved). Measuring the feet instead
    gave twice this, and the body jumped back at the end of every cycle."""
    walk_start()
    return _walk[1]


# --- the yard
def box(name, loc, dim, mat, rot=0):
    bpy.ops.mesh.primitive_cube_add(size=1)
    o = bpy.context.object
    o.name = name
    o.data.transform(Matrix.Diagonal((*dim, 1)))
    o.matrix_world = Matrix.Translation(Vector(loc)) @ Matrix.Rotation(rot, 4, 'Z')
    o.data.materials.append(mat)
    return o


wood = image_material('wood', poly('weathered_planks'), 1.6, 1.0, .9, (1, .88, .72))
dark_wood = image_material('darkwood', poly('medieval_wood'), 1.6, 1.15, .9, (1, .9, .8))
straw = plain('straw', (.62, .46, .16))
H = 1.36  # half the yard
ground_mat = bpy.data.materials.new('ground')
ground_mat.use_nodes = True
n, l = ground_mat.node_tree.nodes, ground_mat.node_tree.links
bsdf = next(x for x in n if x.type == 'BSDF_PRINCIPLED')
bsdf.inputs['Roughness'].default_value = 1
tc = n.new('ShaderNodeTexCoord')


def tex(path, scale, value, sat=1.0, hue=.5):
    t = n.new('ShaderNodeTexImage')
    t.image = bpy.data.images.load(path)
    mp = n.new('ShaderNodeMapping')
    mp.inputs['Scale'].default_value = (scale,)*3
    h = n.new('ShaderNodeHueSaturation')
    h.inputs['Hue'].default_value = hue
    h.inputs['Value'].default_value = value
    h.inputs['Saturation'].default_value = sat
    l.new(tc.outputs['Object'], mp.inputs[0])
    l.new(mp.outputs[0], t.inputs[0])
    l.new(t.outputs[0], h.inputs['Color'])
    return h.outputs[0]


soil = tex(poly('dirt_floor'), .6, {'a': .40, 'b': .5, 'c': .46}[variant], 1.0)
green = tex(poly('grass_ground'), .7, {'a': .62, 'b': .75, 'c': .75}[variant], 1.5, {'a': .55, 'b': .5, 'c': .5}[variant])
noise = n.new('ShaderNodeTexNoise')
noise.inputs['Scale'].default_value = 1.7
noise.inputs['Detail'].default_value = 6
l.new(tc.outputs['Object'], noise.inputs['Vector'])
ramp = n.new('ShaderNodeValToRGB')
mid_at = {'a': .60, 'b': .40, 'c': .50}[variant]
ramp.color_ramp.elements[0].position = mid_at-.07
ramp.color_ramp.elements[1].position = mid_at+.07
BARE = {'a': ((-.35, .45, .75), (.75, -.55, .38)), 'b': (), 'c': ()}[variant]
level = noise.outputs[0]
sep0 = n.new('ShaderNodeSeparateXYZ')
l.new(tc.outputs['Object'], sep0.inputs[0])
for bx, by, br in BARE:
    dx = n.new('ShaderNodeMath'); dx.operation = 'SUBTRACT'; l.new(sep0.outputs[0], dx.inputs[0]); dx.inputs[1].default_value = bx
    dy = n.new('ShaderNodeMath'); dy.operation = 'SUBTRACT'; l.new(sep0.outputs[1], dy.inputs[0]); dy.inputs[1].default_value = by
    cv = n.new('ShaderNodeCombineXYZ'); l.new(dx.outputs[0], cv.inputs[0]); l.new(dy.outputs[0], cv.inputs[1])
    ln = n.new('ShaderNodeVectorMath'); ln.operation = 'LENGTH'; l.new(cv.outputs[0], ln.inputs[0])
    rg = n.new('ShaderNodeMapRange'); rg.inputs['From Min'].default_value = 0; rg.inputs['From Max'].default_value = br; rg.inputs['To Min'].default_value = .30; rg.inputs['To Max'].default_value = 0
    l.new(ln.outputs['Value'], rg.inputs[0])
    ad = n.new('ShaderNodeMath'); ad.operation = 'ADD'; l.new(level, ad.inputs[0]); l.new(rg.outputs[0], ad.inputs[1])
    level = ad.outputs[0]
l.new(level, ramp.inputs[0])
mix = n.new('ShaderNodeMix')
mix.data_type = 'RGBA'
l.new(ramp.outputs[0], mix.inputs[0])
l.new(green, mix.inputs[6])
l.new(soil, mix.inputs[7])
l.new(mix.outputs[2], bsdf.inputs['Base Color'])
# soft edge: full inside, gone at the border of the tiles
sep = n.new('ShaderNodeSeparateXYZ')
l.new(tc.outputs['Object'], sep.inputs[0])


def math_node(op, a, b=None):
    m = n.new('ShaderNodeMath')
    m.operation = op
    for i, x in enumerate((a, b)):
        if x is None:
            continue
        if isinstance(x, (int, float)):
            m.inputs[i].default_value = x
        else:
            l.new(x, m.inputs[i])
    return m.outputs[0]


edge = math_node('MAXIMUM', math_node('ABSOLUTE', sep.outputs[0]), math_node('ABSOLUTE', sep.outputs[1]))
wobble = math_node('MULTIPLY', math_node('SUBTRACT', noise.outputs[0], .5), .25)
fade = n.new('ShaderNodeMapRange')
fade.inputs['From Min'].default_value = 1.34
fade.inputs['From Max'].default_value = 1.50
fade.inputs['To Min'].default_value = 1
fade.inputs['To Max'].default_value = 0
l.new(math_node('ADD', edge, wobble), fade.inputs[0])
l.new(fade.outputs[0], bsdf.inputs['Alpha'])
bpy.ops.mesh.primitive_plane_add(size=3.1, location=(0, 0, .001))
ground = bpy.context.object
ground.data.materials.append(ground_mat)
yard = [ground]
fence = []
for side in range(4):
    r = Matrix.Rotation(side*math.pi/2, 4, 'Z')

    def put(loc, dim, mat, tilt=0.0):
        o = box('fence', (0, 0, 0), dim, mat)
        o.matrix_world = r @ Matrix.Translation(Vector(loc)) @ Matrix.Rotation(tilt, 4, 'X')
        fence.append(o)
    gate = side == 0
    posts = 7
    for i in range(posts):
        x = -H+2*H*i/(posts-1)
        if i == posts-1:
            continue
        h = .36+rnd.uniform(-.03, .03)
        put((x, -H, h/2), (.055, .055, h), dark_wood if variant != 'a' else wood, rnd.uniform(-.06, .06))
    if variant == 'a':
        for z in (.13, .27):
            for i in range(posts-1):
                if gate and i == 3:
                    continue
                x = -H+2*H*(i+.5)/(posts-1)
                put((x, -H+.02, z+rnd.uniform(-.015, .015)), (2*H/(posts-1)+.03, .025, .045), wood)
    elif variant == 'b':
        for i in range(posts-1):
            if gate and i == 3:
                continue
            for k in range(6):
                x = -H+2*H*(i+(k+.5)/6)/(posts-1)
                h = .27+rnd.uniform(-.035, .035)
                put((x, -H+.02, h/2+.02), (.062, .018, h), wood)
    else:
        for z in range(7):
            for i in range(posts-1):
                if gate and i == 3:
                    continue
                x = -H+2*H*(i+.5)/(posts-1)
                put((x, -H+(.018 if (z+i) % 2 else -.018), .04+z*.036), (2*H/(posts-1)+.02, .02, .026), dark_wood)
yard += fence

# the coop
before = set(scene.objects)
bpy.ops.import_scene.gltf(filepath=str(ROOT / 'external/uh-gfx/chicken/coop/scene.gltf'))
coop = [o for o in scene.objects if o not in before and o.type == 'MESH']
pts = [o.matrix_world @ v.co for o in coop for v in o.data.vertices]
clo = Vector([min(p[i] for p in pts) for i in range(3)])
chi = Vector([max(p[i] for p in pts) for i in range(3)])
cs = .98/(chi.z-clo.z)
cm = Vector(((clo.x+chi.x)/2, (clo.y+chi.y)/2, clo.z))
coop_at = {'a': (-.75, .72, 0), 'b': (-.72, .70, 0), 'c': (.05, .78, 0)}[variant]
coop_rot = {'a': math.radians(90), 'b': math.radians(0), 'c': math.radians(90)}[variant]
place = Matrix.Translation(Vector(coop_at)) @ Matrix.Rotation(coop_rot, 4, 'Z') @ Matrix.Scale(cs, 4) @ Matrix.Translation(-cm)
for o in coop:
    w = o.matrix_world.copy()
    o.parent = None
    o.matrix_world = place @ w
yard += coop
# trough, straw
trough = [box('t', (.75, -.55, .06), (.5, .16, .04), dark_wood, .3), box('t', (.75+.02, -.55+.07, .1), (.5, .02, .08), dark_wood, .3),
          box('t', (.75-.02, -.55-.07, .1), (.5, .02, .08), dark_wood, .3)]
yard += trough
for i in range(150 if variant != 'a' else 70):
    a, d = rnd.uniform(0, 6.28), rnd.uniform(0, .5)
    yard.append(box('s', (coop_at[0]+.35+d*math.cos(a), coop_at[1]-.45+d*math.sin(a)*.8, .006), (.09, .006, .006), straw, rnd.uniform(0, 3.14)))

# --- the hens: each wanders between a few places of its own and is back after LOOP frames;
# there it pecks in short bouts, looks around or sits. The feet keep step with the way.
STRIDE = stride()
WALK_RATE = 1.1*24/FPS      # frames of the walk per frame of the loop (as made, a little brisker)
SPEED = STRIDE*WALK_RATE/LENGTHS['walking']  # tile units per frame of the loop
TURN = math.radians(26)     # most it turns in a frame
BLEND = 3                   # frames from one pose to the next
print('STRIDE %.3f units, speed %.3f units a second' % (STRIDE, SPEED*FPS))


def angle_to(a, b):
    return (b-a+math.pi) % (2*math.pi)-math.pi


def blocked(p, margin):
    """In the coop (with its ramp), the trough or too near the fence."""
    if max(abs(p.x), abs(p.y)) > 1.08:
        return True
    q = p-Vector(coop_at[:2])
    if abs(q.x) < .48+margin and abs(q.y) < .52+margin or (p-Vector((-.28, .62))).length < .18+margin:
        return True
    return (p-Vector((.75, -.55))).length < .2+margin


def plan(h, others):
    """[(x, y, face, action, frame)] for every frame of the loop, or None."""
    for _ in range(400):
        places = [h['at']]
        for _k in range(h['stops']-1):
            for _t in range(60):
                p = h['at']+Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1)))*h['range']
                if not blocked(p, .02) and (p-places[-1]).length > .16:
                    places.append(p)
                    break
        if len(places) < h['stops']:
            continue
        track, face = [], None
        legs = [(places[i], places[(i+1) % len(places)]) for i in range(len(places))] if len(places) > 1 else []
        first = math.atan2(*reversed(legs[0][1]-legs[0][0])) if legs else h['face']
        face = first
        walk_at = 0.0
        for p, q in legs:  # turn (stepping), then walk
            target = math.atan2(*reversed(q-p))
            while abs(angle_to(face, target)) > .02:
                face += max(-TURN, min(TURN, angle_to(face, target)))
                walk_at += WALK_RATE*.55
                track.append([p.x, p.y, face, 'walking', walk_at])
            n_steps = max(1, round((q-p).length/SPEED))
            for k in range(n_steps):
                pos = p.lerp(q, (k+1)/n_steps)
                walk_at += WALK_RATE*(q-p).length/SPEED/n_steps
                track.append([pos.x, pos.y, face, 'walking', walk_at])
            track.append('pause')
        if legs:  # and back to where it looked at first
            p = places[0]
            while abs(angle_to(face, first)) > .02:
                face += max(-TURN, min(TURN, angle_to(face, first)))
                walk_at += WALK_RATE*.55
                track.append([p.x, p.y, face, 'walking', walk_at])
        else:
            track = ['pause']
        moving = sum(1 for t in track if t != 'pause')
        pauses = track.count('pause')
        rest_frames = LOOP-moving
        if rest_frames < pauses*8:
            continue
        shares = [rnd.uniform(.6, 1.4) for _k in range(pauses)]
        lengths = [max(6, int(rest_frames*x/sum(shares))) for x in shares]
        lengths[-1] += rest_frames-sum(lengths)
        if lengths[-1] < 6:
            continue
        out_track, last, k = [], [places[0].x, places[0].y, first], 0
        for t in track:
            if t == 'pause':
                out_track += pause(last, lengths[k], h)
                k += 1
            else:
                out_track.append(t)
                last = t[:3]
        shift = rnd.randrange(LOOP)
        out_track = out_track[shift:]+out_track[:shift]
        if any((Vector(out_track[f][:2])-Vector(o[f][:2])).length < .25 for o in others for f in range(LOOP)):
            continue
        return out_track
    return None


def pause(where, length, h):
    """Standing: bouts of pecking with looks around in between (or sitting)."""
    res, f = [], rnd.uniform(0, 20)
    if h['stops'] == 1 and h.get('sits'):
        # one slow breath of the sitting animation fills the loop
        turns = max(1, round(length*24/FPS*.7/LENGTHS['sitting-idle']))
        return [[*where, 'sitting-idle', k*turns*LENGTHS['sitting-idle']/length] for k in range(length)]
    left = length
    while left > 0:
        if rnd.random() < h['hungry'] and left >= 8:
            n_pecks = rnd.choice((1, 2, 2, 3))
            each = rnd.choice((10, 11, 12))
            for _k in range(n_pecks):
                if left < each:
                    break
                res += [[*where, 'pecking', j*LENGTHS['pecking']/each] for j in range(each)]
                left -= each
        else:
            n_idle = min(left, rnd.randint(8, 18))
            rate = rnd.uniform(1.2, 1.9)
            res += [[*where, 'idle', f+j*rate] for j in range(n_idle)]
            f += n_idle*rate
            left -= n_idle
    return res[:length]


hens = []
COUNT = {'a': 8, 'b': 7, 'c': 9}[variant]
BREED = ('white', 'brown', 'buff', 'white', 'dark', 'brown', 'white', 'buff', 'brown')
homes = []
tries = 0
while len(hens) < COUNT and tries < 4000:
    tries += 1
    p = Vector((rnd.uniform(-1.08, 1.08), rnd.uniform(-1.08, 1.0)))
    if blocked(p, .06) or any((p-q).length < .42 for q in homes):
        continue
    i = len(hens)
    h = {'at': p, 'stops': (3, 4, 3, 1, 4, 3, 2, 1, 3)[i], 'range': (.45, .7, .4, 0, .6, .45, .5, 0, .4)[i],
         'sits': i == 7, 'hungry': (.75, .5, .8, .35, .6, .7, .6, .3, .7)[i], 'face': rnd.uniform(0, 6.28),
         'breed': BREED[i], 'size': rnd.uniform(.9, 1.08)}
    h['track'] = plan(h, [o['track'] for o in hens])
    while h['track'] is None and h['stops'] > 1:  # the true walk is slower: fewer, nearer stops
        h['stops'] -= 1
        h['range'] *= .75
        h['track'] = plan(h, [o['track'] for o in hens])
    if h['track'] is None:
        continue
    homes.append(p)
    h['mesh'] = bpy.data.meshes.new('hen')
    h['o'] = bpy.data.objects.new('hen', h['mesh'])
    scene.collection.objects.link(h['o'])
    hens.append(h)
print('HENS', len(hens))


def move_hens(frame):
    for h in hens:
        f = (frame-1) % LOOP
        x, y, face, action, at = h['track'][f]
        verts = vertices(action, at)
        # blend from the pose before a change of action (looking back round the loop)
        for back in range(1, BLEND+1):
            b = h['track'][(f-back) % LOOP]
            if b[3] != action:
                w = back/(BLEND+1)
                old = vertices(b[3], b[4])
                verts = [p.lerp(q, w) for p, q in zip(old, verts)]
                break
        build_mesh(h['mesh'], verts, h['breed'])
        h['o'].matrix_world = Matrix.Translation((x, y, .002)) @ Matrix.Rotation(face-facing0, 4, 'Z') @ Matrix.Scale(h['size'], 4)


scene.render.engine = 'CYCLES'
scene.cycles.device = 'CPU'
scene.cycles.samples = 48
scene.cycles.use_denoising = False
scene.cycles.seed = 42
scene.cycles.filter_width = 1.0
scene.render.resolution_x = scene.render.resolution_y = 384
scene.render.resolution_percentage = 100
scene.render.film_transparent = True
scene.render.image_settings.file_format = 'PNG'
scene.render.image_settings.color_mode = 'RGBA'
scene.render.image_settings.color_depth = '8'
scene.render.image_settings.compression = 90
scene.view_settings.view_transform = 'Standard'
scene.view_settings.look = 'None'
scene.view_settings.exposure = .1
world = bpy.data.worlds.new('sky')
scene.world = world
world.use_nodes = True
world.node_tree.nodes['Background'].inputs['Color'].default_value = (.78, .8, .84, 1)
world.node_tree.nodes['Background'].inputs['Strength'].default_value = .7
sd = bpy.data.lights.new('sun', 'SUN')
sd.energy, sd.angle = 2.4, .12
sun = bpy.data.objects.new('sun', sd)
scene.collection.objects.link(sun)
sun.rotation_euler = (math.radians(25), math.radians(-25), math.radians(-35))
cd = bpy.data.cameras.new('camera')
cam = bpy.data.objects.new('camera', cd)
scene.collection.objects.link(cam)
scene.camera = cam
cam.location = (8, -8, 6.531972647)
cam.rotation_euler = (-cam.location).to_track_quat('-Z', 'Y').to_euler()
cd.type, cd.ortho_scale, cd.shift_y = 'ORTHO', 384/(64*math.sqrt(2)), .25
bpy.ops.mesh.primitive_plane_add(size=20, location=(0, 0, -.003))
bpy.context.object.is_shadow_catcher = True
for o in parts:
    o.hide_render = True
for o in scene.objects:
    if o.name.startswith('Icosphere'):
        o.hide_render = True
base = {o: o.matrix_world.copy() for o in yard}
for index, angle in enumerate((45, 135, 225, 315)):
    if angle not in angles:
        continue
    turn = Matrix.Rotation(math.radians(90*index), 4, 'Z')
    for o in yard:
        o.matrix_world = turn @ base[o]
    for frame in frames:
        move_hens(frame)
        for h in hens:
            h['o'].matrix_world = turn @ h['o'].matrix_world
        scene.render.filepath = str(out / ('%s_%d_%02d.png' % (variant, angle, frame)))
        bpy.ops.render.render(write_still=True)
