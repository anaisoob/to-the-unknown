# SPDX-License-Identifier: GPL-2.0-or-later
"""More Merchants' houses (the highest tier): merchants' homes of the time Europeans settled
overseas, about 1600 to 1730, each on the 2x2 field of a residence.

blender -b --factory-startup --disable-autoexec --python houses.py -- HOUSE OUT [--views 45]
HOUSE one of HOUSES or VARIANTS (a house in other colours) below; OUT gets 45.png ... 315.png
(the four rotations of the game).

The walls, roofs and stone are textured with Poly Haven textures (CC0, textures.py fetches
them); windows, doors, gables, chimneys and gardens are modelled here. The light, camera and
ground are those of the other houses in art/ (townhouses.py, ground.py, merchant-estates).
"""

import argparse
import importlib.util
import json
import sys
from math import cos, pi, radians, sin, sqrt
from pathlib import Path
from random import Random

import bpy
from mathutils import Vector

HERE = Path(__file__).resolve().parent
ART = HERE.parent
sys.path.insert(0, str(ART))
sys.path.insert(0, str(ART / "citizen-townhouses"))
import ground  # noqa: E402
from townhouses import HEADINGS, Mesh, lighting  # noqa: E402
from townhouses import facade_project as _facade_project  # noqa: E402
from townhouses import material as _material

_spec = importlib.util.spec_from_file_location("estates", ART / "merchant-estates" / "render.py")
estates = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(estates)

TEXTURES = HERE / "textures"


def facade_project(side, offset):
    """As townhouses.py's, the ends' walls a hair lower: bands and cornices that met in one
    plane at the corners left black dots there."""
    project = _facade_project(side, offset)
    drop = .0008 * (side % 2)
    return lambda h, depth, z: (lambda p: (p[0], p[1], p[2] - drop))(project(h, depth, z))


UNIT = 4.5          # metres in one unit of these scenes (the 2x2 field is about 11 m)
FIELD = 1.276       # half the field's side
WALL = .055         # wall thickness


# --- materials ----------------------------------------------------------------------------

PAINT = {}   # the colours of the variant being built: material name -> see VARIANTS


def material(name, color, grain=0):
    return _material(name, PAINT.get(name, color), grain)


estates.material = material   # its windows' and doors' woodwork too


def textured(name, texture, tint=(1, 1, 1), rough=.85, bump=.7, scale=1.0):
    """A Poly Haven texture on UVs in metres (planar_uv): its real size on the house."""
    if name in PAINT:
        texture, tint, scale = PAINT[name]
    size = json.loads((TEXTURES / "sizes.json").read_text())[texture][0] / 1000 * scale
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nodes, link = mat.node_tree.nodes, mat.node_tree.links.new
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = rough
    uv = nodes.new("ShaderNodeUVMap")
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (UNIT / size, UNIT / size, 1)
    link(uv.outputs["UV"], mapping.inputs["Vector"])
    color = nodes.new("ShaderNodeTexImage")
    color.image = bpy.data.images.load(str(TEXTURES / f"{texture}_diff.jpg"), check_existing=True)
    link(mapping.outputs["Vector"], color.inputs["Vector"])
    tinted = nodes.new("ShaderNodeVectorMath")
    tinted.operation = "MULTIPLY"
    tinted.inputs[1].default_value = tint
    link(color.outputs["Color"], tinted.inputs[0])
    link(tinted.outputs["Vector"], shader.inputs["Base Color"])
    normal = nodes.new("ShaderNodeTexImage")
    normal.image = bpy.data.images.load(str(TEXTURES / f"{texture}_nor.jpg"), check_existing=True)
    normal.image.colorspace_settings.name = "Non-Color"
    link(mapping.outputs["Vector"], normal.inputs["Vector"])
    nmap = nodes.new("ShaderNodeNormalMap")
    nmap.inputs["Strength"].default_value = bump
    link(normal.outputs["Color"], nmap.inputs["Color"])
    link(nmap.outputs["Normal"], shader.inputs["Normal"])
    return mat


def limestone(name, tint=(1, 1, 1)):
    """Dressed limestone or sandstone, pale (the sandstone texture reads as wood here)."""
    return material(name, tuple(c * t for c, t in zip((.60, .56, .48), tint)), 75)


def FASCIA():
    return material("Eaves boards", (.10, .07, .05), 60)


def glass_material(name, tint=(.05, .075, .09)):
    """Small panes that catch the sky (dark glass alone reads as holes at the game's size)."""
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    shader = mat.node_tree.nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = (*tint, 1)
    shader.inputs["Roughness"].default_value = .18
    shader.inputs["Specular IOR Level"].default_value = .8
    return mat


def planar_uv(obj):
    """UVs in metres along each face: across it horizontally, up it along its slope."""
    mesh = obj.data
    layer = mesh.uv_layers.new(name="UVMap")
    for poly in mesh.polygons:
        n = poly.normal
        across = Vector((0, 0, 1)).cross(n)
        if across.length < 1e-4:        # flat: x and y
            across, up = Vector((1, 0, 0)), Vector((0, 1, 0))
        else:
            across.normalize()
            up = n.cross(across).normalized()
        for index in poly.loop_indices:
            p = mesh.vertices[mesh.loops[index].vertex_index].co
            layer.data[index].uv = (p.dot(across), p.dot(up))


def create(mesh, name, materials, bevel=0, uv=False):
    obj = mesh.create(name, materials, bevel)
    if uv:
        planar_uv(obj)
    return obj


# --- walls, gables, roofs -----------------------------------------------------------------

def wall(mesh, project, half, low, high, openings, shade=0, depth=WALL):
    """A wall from low to high, the openings cut out (estates.plaster_face, any height)."""
    half -= .0015  # two walls' faces in one plane at the corner rendered black
    levels = sorted({low, high, *(v for o in openings for v in o[2:4] if low < v < high)})
    for a, b in zip(levels, levels[1:]):
        for left, right in estates.subtract_openings(-half, half, a, b, openings):
            mesh.box((left, -depth, a), (right, 0, b), shade, project)


def gable(mesh, project, width, low, high, openings, shade=0, step=.012, depth=WALL):
    """A gable wall of any outline: width(z) is its half width at z (0: none); thin bands."""
    z = low
    while z < high - 1e-6:
        top = min(high, z + step)
        half = width((z + top) / 2)
        if half > .004:
            for left, right in estates.subtract_openings(-half, half, z, top, openings):
                mesh.box((left, -depth, z), (right, 0, top), shade, project)
        z = top


def roof(mesh, ax, ay, eave, rise, hip=False, over=.10, thick=.045, shade=0, kick=None, over_end=None):
    """A pitched roof over the walls +-ax, +-ay, the ridge along y, the eaves standing out by
    over; hip: hipped (the ends slope as steeply as the sides); kick=(part, flatness): its
    lowest part (that share of the slope) flatter, a bell-cast eave."""
    bx, by = ax + over, ay + (over if over_end is None else over_end)
    slope = rise / ax

    def z(d):  # d: in from the eave's edge
        base = eave + slope * (d - over)
        if kick:
            edge = bx * kick[0]
            if d < edge:
                base = eave + slope * (edge - over) - (edge - d) * slope * kick[1]
        return base

    rings = [i / 8 * bx for i in range(9)] if kick else [0, bx]
    planes = []
    for s in (-1, 1):
        for d0, d1 in zip(rings, rings[1:]):
            ends = (lambda d: by - d) if hip else (lambda d: by)
            planes.append([(s * (bx - d), t * ends(d) * (1 if s > 0 else -1), z(d))
                           for d, t in ((d0, -1), (d0, 1), (d1, 1), (d1, -1))])
            if hip:
                planes.append([(t * (bx - d) * (-1 if s > 0 else 1), s * (by - d), z(d))
                               for d, t in ((d0, -1), (d0, 1), (d1, 1), (d1, -1))])
    for top in planes:
        top = [p for i, p in enumerate(top) if p != top[i - 1]]
        mesh.face(tuple(top), shade)
        mesh.face(tuple((x, y, h - thick) for x, y, h in reversed(top)), shade + 1)
        for (p0, p1) in zip(top, top[1:] + top[:1]):  # the edges
            mesh.face((p0, (p0[0], p0[1], p0[2] - thick), (p1[0], p1[1], p1[2] - thick), p1), shade + 1)
    return z


def ridge(mesh, x, y0, y1, z, shade, size=.035):
    mesh.box((x - size, y0, z - size * .3), (x + size, y1, z + size * .9), shade)


# --- details ------------------------------------------------------------------------------

def sash(trim, glass, project, slot, panes=(3, 4), frame_shade=0):
    """A sash window of small panes in a white frame (the late 1600s on)."""
    center, width, low, high, _ = slot
    a, b = center - width / 2, center + width / 2
    glass.box((a, -.034, low), (b, -.026, high), 0, project)
    trim.box((a - .02, -.03, low - .025), (b + .02, .02, low), frame_shade, project)       # sill
    trim.box((a - .018, -.03, high), (b + .018, .022, high + .03), frame_shade, project)   # head
    for u in (a, b):
        trim.box((u - .016, -.03, low), (u + .016, .012, high), frame_shade, project)
    cols, rows = panes
    for i in range(1, cols):
        u = a + width * i / cols
        trim.box((u - .004, -.028, low), (u + .004, -.018, high), frame_shade, project)
    for j in range(1, rows):
        zz = low + (high - low) * j / rows
        thick = .009 if j == rows // 2 else .004
        trim.box((a, -.028, zz - thick), (b, -.018, zz + thick), frame_shade, project)


def door_steps(stone, project, u, width, steps=3, rise=.035, run=.05, shade=0):
    for i in range(steps):
        stone.box((u - width / 2 - .03 * (steps - i), 0, i * rise),
                  (u + width / 2 + .03 * (steps - i), run * (steps - i), (i + 1) * rise), shade, project)


def pediment(trim, project, u, width, z, height=.09, depth=.05, shade=0):
    """A triangular stone pediment over a door or window."""
    trim.box((u - width / 2, 0, z), (u + width / 2, depth, z + .02), shade, project)
    for s in (-1, 1):
        trim.face((project(u + s * width / 2, depth, z + .02), project(u, depth, z + height),
                   project(u, 0, z + height), project(u + s * width / 2, 0, z + .02)), shade)
    trim.face((project(u - width / 2, depth, z + .02), project(u + width / 2, depth, z + .02),
               project(u, depth, z + height)), shade)


def fence(timber, rng, corners, height=.09, shade=0, gap=.045):
    """A picket fence along the polyline corners (x, y), with a gap for a gate where None."""
    for (x0, y0), (x1, y1) in zip(corners, corners[1:]):
        if None in (x0, x1):
            continue
        length = sqrt((x1 - x0) ** 2 + (y1 - y0) ** 2)
        n = max(1, int(length / gap))
        ux, uy = (x1 - x0) / length, (y1 - y0) / length
        for i in range(n + 1):
            px, py = x0 + ux * length * i / n, y0 + uy * length * i / n
            timber.box((px - .006, py - .006, 0), (px + .006, py + .006, height + rng.uniform(-.004, .004)), shade)
        for zz in (height * .35, height * .8):
            lo = (min(x0, x1) - .004, min(y0, y1) - .004, zz)
            hi = (max(x0, x1) + .004, max(y0, y1) + .004, zz + .012)
            timber.box(lo, hi, shade)


def tree(rng, x, y, size, name):
    """A garden tree: a trunk and a round crown of small leaves (the bushes' leaves)."""
    trunk = Mesh()
    trunk.box((x - .03, y - .03, 0), (x + .03, y + .03, size * .7), 0)
    create(trunk, name + " trunk", [material(name + " bark", (.12, .08, .05), 60)])
    leaves = Mesh()
    centre = Vector((x, y, size * .95))
    for _ in range(int(5200 * size)):
        v = Vector((rng.gauss(0, 1), rng.gauss(0, 1), rng.gauss(0, .8))).normalized()
        c = centre + v * size * .42 * rng.uniform(.5, 1.0)
        s_ = rng.uniform(.012, .022)
        a = rng.uniform(0, 6.28)
        u = Vector((cos(a), sin(a), rng.uniform(-.5, .5))).normalized() * s_
        w = v.cross(u).normalized() * s_ * .7
        leaves.face((c - u, c + w, c + u, c - w), min(3, int((v.z + 1) * 2)) if rng.random() < .8 else rng.randrange(4))
    create(leaves, name + " leaves", [material(f"{name} leaf {i}", c) for i, c in enumerate(
        ((.035, .070, .020), (.055, .105, .028), (.080, .140, .035), (.120, .185, .050)))])


def garden(rng, house_x, house_y, door, paths=(), extra_paved=None, bushes=(), count=30000):
    """Ground: slabs by the walls and along the paths, grass beyond, bushes."""
    def wall_distance(px, py):
        dx, dy = max(abs(px) - house_x, 0), max(abs(py) - house_y, 0)
        return sqrt(dx * dx + dy * dy)

    def on_path(px, py):
        for (x0, y0), (x1, y1), w in paths:
            if min(x0, x1) - w <= px <= max(x0, x1) + w and min(y0, y1) - w <= py <= max(y0, y1) + w:
                return True
        return extra_paved(px, py) if extra_paved else False

    def paved(px, py):
        return wall_distance(px, py) < .15 or on_path(px, py)

    inside = lambda px, py: abs(px) < house_x - .02 and abs(py) < house_y - .02  # noqa: E731
    ground.slabs(rng, FIELD, lambda px, py: paved(px, py) and not inside(px, py), 1.3)
    ground.grass(rng, FIELD, lambda px, py: not paved(px, py) and not inside(px, py), count, 1.3,
                 lambda px, py: wall_distance(px, py) < .4)
    if bushes:
        ground.bushes(rng, bushes)


def chimney(stacks, x, y, bottom, top):
    estates.chimney(stacks, x, y, bottom, top)


def stacks_create(stacks, brick=None):
    mats = [brick or material("Chimney brick", (.30, .13, .08), 70),
            material("Chimney cap", (.32, .28, .22), 70), material("Soot", (.06, .05, .045), 40)]
    create(stacks, "Chimneys", mats, .004, uv=brick is not None)


# --- the houses ---------------------------------------------------------------------------

def dutch_step(rng, neck=False):
    """A Dutch merchant's house of brick with its gable to the street (Amsterdam, New
    Amsterdam, about 1630; neck: a neck gable with scrolls and a pediment, about 1690):
    three floors and a loft whose hoist beam lifts the goods to the attic."""
    x, y = .62, .90
    eave, rise = 1.50, .92  # (the gable's top must stay in the 256 px frame)
    bricks, stone, glass, timber, roofing, plants, stacks, white = (Mesh() for _ in range(8))
    floors = ((.22, .56), (.72, 1.02), (1.14, 1.40))
    for side, (offset, half) in enumerate(((x, y), (y, x), (x, y), (y, x))):
        project = facade_project(side, offset)
        street = side in (1, 3)
        cols = (-.30, 0, .30) if street else (-.55, 0, .55)
        openings = []
        for level, (low, high) in enumerate(floors):
            for col in cols:
                if not street and col == 0:
                    continue
                is_door = street and level == 0 and col == 0 and side == 3
                o = (col, .19 if is_door else .17, .10 if is_door else low, high + (.08 if is_door else 0),
                     "door" if is_door else "window")
                openings.append(o)
                if neck:
                    sash(white, glass, project, o) if not is_door else estates.window(stone, glass, timber, project, o)
                else:
                    estates.window(stone, glass, timber, project, o, shutter=3 if level == 0 and not is_door else None)
                if street:  # a relieving arch of stone over each opening
                    top = o[3] + (.0 if neck else .03)
                    for k in range(7):
                        a0, a1 = pi * k / 7, pi * (k + 1) / 7
                        r = o[1] / 2 + .03
                        stone.face((project(col + r * cos(a0), .012, top + r * .55 * sin(a0)),
                                    project(col + r * cos(a1), .012, top + r * .55 * sin(a1)),
                                    project(col + (r - .03) * cos(a1), .012, top + (r - .03) * .55 * sin(a1)),
                                    project(col + (r - .03) * cos(a0), .012, top + (r - .03) * .55 * sin(a0))), 1)
                    stone.box((col - o[1] / 2 - .03, -.005, top - .005), (col + o[1] / 2 + .03, .01, top + .004), 1, project)
                if is_door:
                    door_steps(stone, project, col, .26)
        wall(bricks, project, half, 0, eave, openings)
        for zz in (.62, 1.08):  # stone bands between the floors
            stone.box((-half - .01, -.01, zz), (half + .01, .02, zz + .035), 1, project)
        stone.box((-half - .02, -.02, 0), (half + .02, .03, .10), 0, project)   # plinth
        if street:
            gw = []
            g1 = (0 if neck else -.17, .16, eave + .14, eave + .40, "window")
            gw.append(g1)
            if not neck:
                gw.append((.17, .16, eave + .14, eave + .40, "window"))
            hoist = (0, .14, eave + .58, eave + .80, "door")
            gw.append(hoist)
            for o in gw:
                estates.window(stone, glass, timber, project, o)
            if neck:
                def width(z):
                    if z < eave + .48:
                        return half + .02
                    if z < eave + .90:
                        return .24
                    return max(0, .24 * (1 - (z - eave - .90) / .16))
                gable(bricks, project, width, eave, eave + 1.06, gw)
                # scrolls (claw pieces) beside the neck, sandstone
                for s in (-1, 1):
                    for k in range(10):
                        t0, t1 = k / 10, (k + 1) / 10
                        def pt(t, r):
                            return (s * (.24 + .42 * (1 - t) ** 1.6 * (1 - .25 * sin(pi * t))), eave + .48 + .42 * t * r)
                        p0, p1 = pt(t0, 1), pt(t1, 1)
                        stone.face((project(p0[0], .02, p0[1]),
                                    project(p1[0], .02, p1[1]),
                                    project(s * .24, .02, p1[1]),
                                    project(s * .24, .02, p0[1])), 1)
                    stone.box((s * half - .06 - (.02 if s > 0 else 0), -.01, eave + .45), (s * half + (.02 if s > 0 else .06), .03, eave + .50), 1, project)
                stone.box((-.30, -.01, eave + .88), (.30, .045, eave + .92), 1, project)
                pediment(stone, project, 0, .58, eave + .92, .14, .04, 1)
                stone.box((-half - .03, -.02, eave + .44), (half + .03, .045, eave + .48), 1, project)
            else:
                steps = 5
                def width(z):
                    k = int((z - eave) / (rise / steps))
                    return max(0, half - k * (half / (steps + .5)))
                gable(bricks, project, width, eave, eave + rise + .14, gw)
                for k in range(steps + 1):  # stone copings on the steps
                    zz = eave + (k + 1) * rise / steps
                    w = max(.06, half - k * (half / (steps + .5)))
                    if zz > eave + rise + .14:
                        zz = eave + rise + .14
                    for s in (-1, 1):
                        a, b = sorted((s * w, s * (w - half / (steps + .5)) if k < steps else 0))
                        stone.box((a - .01, -.015, zz - .025), (b + .01, .025, zz + .01), 1, project)
            # hoist beam with its hook
            top = eave + (1.0 if neck else rise + .02)
            timber.box((-.025, 0, top - .03), (.025, .30, top + .02), 0, project)
            timber.box((-.004, .25, top - .16), (.004, .26, top - .03), 0, project)
    zr = roof(roofing, x, y - .02, eave + .02, rise if not neck else rise * .95, over=.02, thick=.04, over_end=.005)
    ridge(roofing, 0, -y, y, eave + (rise if not neck else rise * .95) + .02, 0)
    chimney(stacks, .28, -.35, eave + .2, eave + rise + .05)
    create(bricks, "Brick walls", [textured("Brick", "medieval_red_brick", (1.0, .82, .74), scale=1.1)], uv=True)
    create(stone, "Sandstone dressings", [limestone("Plinth", (.75, .72, .66)),
                                          limestone("Sandstone", (1.05, 1.0, .92))], .003, uv=True)
    create(glass, "Glass and doors", [glass_material("Glass"), material("Door", (.10, .16, .09), 60)])
    if white.faces:
        create(white, "White sashes", [material("White paint", (.78, .77, .72), 60)], .002)
    timber.create("Woodwork", estates.materials("Woodwork", ((.10, .07, .04), (.32, .19, .06), (.5, .45, .36),
                                                             (.30, .05, .04), (.42, .40, .36)), 76), .003)
    create(roofing, "Roof", [textured("Slate", "roof_slates_02", (.55, .58, .64), rough=.6, scale=.7), FASCIA()], uv=True)
    stacks_create(stacks)
    garden(rng, x, y, None, paths=(((0, -y), (0, -FIELD), .14),),
           bushes=((-1.05, 1.0, .14), (1.05, .95, .12), (1.0, -1.0, .13)))


def georgian(rng):
    """An English colonial merchant's house of brick (Williamsburg, Boston, about 1720): two
    floors of five bays, sash windows, a hipped roof with dormers, a doorcase with a pediment,
    and a picket fence round the front garden."""
    x, y = .64, .88
    eave, rise, hip = 1.16, .62, .34
    bricks, stone, glass, timber, roofing, stacks, white = (Mesh() for _ in range(7))
    floors = ((.20, .54), (.70, 1.02))
    for side, (offset, half) in enumerate(((x, y), (y, x), (x, y), (y, x))):
        project = facade_project(side, offset)
        front = side == 0
        cols = (-.62, -.31, 0, .31, .62) if side % 2 == 0 else (-.30, .30)
        openings = []
        for level, (low, high) in enumerate(floors):
            for col in cols:
                is_door = front and level == 0 and col == 0
                o = (col, .17, .08 if is_door else low, high if not is_door else .52, "door" if is_door else "window")
                openings.append(o)
                if is_door:
                    estates.window(white, glass, timber, project, o)
                    pediment(white, project, 0, .30, .55, .10, .05)
                    for s in (-1, 1):
                        white.box((s * .13 - .018, 0, .08), (s * .13 + .018, .04, .55), 0, project)
                    door_steps(stone, project, 0, .26, 2)
                else:
                    sash(white, glass, project, o, (3, 4))
                    stone.box((col - .1, -.01, high + .005), (col + .1, .012, high + .05), 0, project)  # flat arch
        wall(bricks, project, half, 0, eave, openings)
        stone.box((-half - .015, -.01, .62), (half + .015, .02, .655), 0, project)   # belt course
        white.box((-half - .05, -.01, eave - .05), (half + .05, .07, eave + .02), 0, project)  # cornice
        stone.box((-half - .02, -.02, 0), (half + .02, .025, .07), 0, project)
    roof(roofing, x, y, eave + .02, rise, hip, over=.08)
    for sx in (-1, 1):  # dormers on both long slopes
        for dy in (-.36, .36):
            dx = sx * (x - .16)
            project = facade_project(0 if sx > 0 else 2, abs(dx))

            def p(h, d, z, dy=dy, sx=sx, project=project):
                return project(h + (-dy if sx > 0 else dy), d, z)

            win = (0, .11, eave + .30, eave + .46, "window")
            white.box((-.09, -.30, eave + .22), (.09, 0, eave + .52), 0, p)
            glass.box((-.055, .001, eave + .30), (.055, .006, eave + .46), 0, p)
            sash(white, glass, p, (0, .11, eave + .30, eave + .46, "w"), (2, 2))
            pediment(white, p, 0, .22, eave + .52, .09, .02)
            for s in (-1, 1):
                roofing.face((p(s * .12, .03, eave + .52), p(0, .03, eave + .62), p(0, -.32, eave + .62), p(s * .12, -.32, eave + .52)), 0)
    for sy in (-1, 1):
        chimney(stacks, 0, sy * (y - .30), eave + .3, eave + rise + .22)
    create(bricks, "Brick walls", [textured("Brick", "red_brick_03", (1.1, .88, .78))], uv=True)
    create(stone, "Stone", [limestone("Stone", (.9, .86, .78))], .003, uv=True)
    create(white, "White woodwork", [material("White paint", (.78, .77, .72), 60)], .002)
    create(glass, "Glass and doors", [glass_material("Glass"), material("Door", (.06, .07, .09), 60)])
    timber.create("Woodwork", estates.materials("Woodwork", ((.06, .07, .09), (.32, .19, .06), (.5, .45, .36)), 76), .003)
    create(roofing, "Roof", [textured("Shingles", "roof_slates_02", (.55, .45, .36), rough=.8, scale=.55), FASCIA()], uv=True)
    stacks_create(stacks, textured("Chimney brick", "red_brick_03", (.85, .7, .62)))
    corners = [(x + .38, -y - .05), (x + .38, -.12), (None, None), (x + .38, .12), (x + .38, y + .05)]
    picket = Mesh()
    fence(picket, rng, [(x + .02, -y - .05), (x + .38, -y - .05), (x + .38, -.12)])
    fence(picket, rng, [(x + .38, .12), (x + .38, y + .05), (x + .02, y + .05)])
    create(picket, "Picket fence", [material("Fence paint", (.74, .73, .68), 50)])
    garden(rng, x, y, None, paths=(((x, 0), (FIELD, 0), .12),),
           bushes=((x + .2, -.5, .11), (x + .2, .5, .11), (-1.05, 1.0, .14), (-1.05, -1.0, .13)))


def quebec(rng):
    """A French colonial merchant's house (Quebec, about 1700): rubble walls under lime, a
    steep roof between fire walls that stand up above it with the chimneys on top, dormers and
    casement windows with shutters."""
    x, y = .58, .86
    eave, rise = .98, .86
    walls, stone, glass, timber, roofing, stacks = (Mesh() for _ in range(6))
    floors = ((.18, .52), (.62, .90))
    for side, (offset, half) in enumerate(((x, y), (y, x), (x, y), (y, x))):
        project = facade_project(side, offset)
        long_side = side % 2 == 0
        cols = (-.56, -.18, .18, .56) if long_side else (-.22, .22)
        openings = []
        for level, (low, high) in enumerate(floors):
            for col in cols:
                if not long_side and level == 0:
                    continue
                is_door = side == 0 and level == 0 and col == -.18
                o = (col, .17, .06 if is_door else low, .54 if is_door else high, "door" if is_door else "window")
                openings.append(o)
                estates.window(stone, glass, timber, project, o, shutter=None if is_door else 3)
                if is_door:
                    door_steps(stone, project, col, .22, 2)
        wall(walls, project, half, 0, eave, openings)
        if not long_side:  # the fire wall: the gable up above the roof, stepped corbels
            def width(z):
                return max(0, (half + .02) * (1 - (z - eave) / (rise + .10)))
            gable(walls, project, width, eave, eave + rise + .08, [(0, .14, eave + .30, eave + .50, "window")],
                  depth=WALL + .02)
            estates.window(stone, glass, timber, project, (0, .14, eave + .30, eave + .50, "window"))
            for s in (-1, 1):
                stone.box((s * (half + .04) - .05, -.04, eave - .06), (s * (half + .04) + .05, .04, eave + .02), 0, project)
            chimney(stacks, 0, (1 if side == 3 else -1) * (y - .02), eave + rise - .1, eave + rise + .30)
    roof(roofing, x, y, eave + .02, rise, over=.12, thick=.04, kick=(.22, .45), over_end=-.01)
    for dy in (-.42, 0, .42):
        for sx in (-1,):
            pass
    for dy in (-.40, .40):  # dormers on the front slope
        project = facade_project(0, x - .26)

        def p(h, d, z, dy=dy):
            return project(h - dy, d, z)

        timber.box((-.10, -.30, eave + .30), (.10, 0, eave + .60), 4, p)
        estates.window(stone, glass, timber, p, (0, .11, eave + .36, eave + .54, "window"))
        for s in (-1, 1):
            roofing.face((p(s * .14, .04, eave + .58), p(0, .04, eave + .72), p(0, -.32, eave + .72), p(s * .14, -.32, eave + .58)), 0)
    create(walls, "Limewashed rubble", [textured("Lime", "plastered_wall_02", (1.12, 1.10, 1.04))], uv=True)
    create(stone, "Stone", [limestone("Stone", (.85, .82, .76)),
                            limestone("Stone 2", (.95, .92, .86))], .003, uv=True)
    create(glass, "Glass and doors", [glass_material("Glass"), material("Door", (.22, .08, .05), 60)])
    timber.create("Woodwork", estates.materials("Woodwork", ((.10, .07, .04), (.32, .19, .06), (.5, .45, .36),
                                                             (.10, .22, .30), (.14, .28, .37)), 76), .003)
    create(roofing, "Roof", [textured("Shingles", "weathered_plank_siding", (.75, .72, .70), rough=.85, scale=.35), FASCIA()], uv=True)
    stacks_create(stacks, textured("Chimney stone", "plastered_wall_02", (1.0, .98, .94)))
    garden(rng, x, y, None, paths=(((x, -.18), (FIELD, -.18), .12),),
           bushes=((-1.0, 1.0, .15), (1.0, .9, .12), (-1.0, -1.0, .13)))
    tree(rng, 1.0, .75, .75, "Maple")


def fachwerk(rng):
    """A German merchant's house (a Hanseatic town, about 1600): a stone ground floor, two
    timber-framed floors that jut out over each other, the gable to the street with the
    attic door for the goods, a steep roof of plain clay tiles."""
    x, y = .62, .84
    jet = .06
    floors = ((0, .64), (.64, 1.12), (1.12, 1.58))
    eave, rise = 1.58, .94
    stone_walls, plaster, beams, stone, glass, timber, roofing = (Mesh() for _ in range(7))
    for side in range(4):
        for level, (low, high) in enumerate(floors):
            out = jet * level if side in (1, 3) else jet * level * .5
            offset = (x if side % 2 == 0 else y) + out
            half = (y if side % 2 == 0 else x) + (jet * level * .5 if side % 2 == 0 else jet * level * .5)
            project = facade_project(side, offset)
            street = side in (1, 3)
            cols = (-.32, 0, .32) if street else (-.5, 0, .5)
            openings = []
            for col in cols:
                if not street and col == 0 and level:
                    continue
                if level == 0:
                    if street and side == 3 and col == 0:
                        o = (0, .26, .06, .52, "door")
                    elif col == 0:
                        continue
                    else:
                        o = (col, .16, .22, .48, "window")
                else:
                    o = (col, .17, low + .14, high - .1, "window")
                openings.append(o)
                estates.window(stone if level == 0 else beams, glass, timber, project, o,
                               shutter=3 if level == 1 else None)
            if level == 0:
                wall(stone_walls, project, half, low, high, openings)
                if street and side == 3:  # an arched stone doorway
                    for k in range(8):
                        a0, a1 = pi * k / 8, pi * (k + 1) / 8
                        stone.face((project(.16 * cos(a0), .02, .52 + .10 * sin(a0)), project(.16 * cos(a1), .02, .52 + .10 * sin(a1)),
                                    project(.13 * cos(a1), .02, .52 + .07 * sin(a1)), project(.13 * cos(a0), .02, .52 + .07 * sin(a0))), 0)
            else:
                wall(plaster, project, half, low, high, openings, depth=WALL - .012)
                # the frame: sills, posts, braces (St Andrew's crosses under the windows)
                beams.box((-half, -.012, low), (half, .022, low + .05), 0, project)
                beams.box((-half, -.012, high - .045), (half, .022, high), 0, project)
                posts = sorted({-half, half, *(c + s * .12 for c in cols for s in (-1, 1)
                                               if any(o[0] == c for o in openings))})
                for u in posts:
                    beams.box((u - .02, -.012, low), (u + .02, .022, high), 0, project)
                for o in openings:
                    a, b = o[0] - .10, o[0] + .10
                    zl, zh = low + .05, o[2] - .02
                    for (u0, z0), (u1, z1) in (((a, zl), (b, zh)), ((a, zh), (b, zl))):
                        beams.face((project(u0, .023, z0), project(u0 + .03, .023, z0), project(u1, .023, z1), project(u1 - .03, .023, z1)), 1)
                for u0, u1 in zip(posts, posts[1:]):  # braces between the windows
                    if u1 - u0 > .25:
                        mid = (u0 + u1) / 2
                        for s in (-1, 1):
                            beams.face((project(mid, .023, low + .05), project(mid + s * .03, .023, low + .05),
                                        project(mid + s * (u1 - u0) / 2 - s * .01, .023, high - .045),
                                        project(mid + s * (u1 - u0) / 2 - s * .04, .023, high - .045)), 1)
                # the jetty's beam ends under the floor
                for k in range(9):
                    u = -half + (2 * half) * (k + .5) / 9
                    beams.box((u - .018, -jet, low - .035), (u + .018, .01, low), 0, project)
            if street and level == 2:  # the gable, framed, with the loft door
                top_half = half
                width = lambda z, h=top_half: max(0, h * (1 - (z - eave) / rise) - .015)  # noqa: E731
                loft = [(0, .16, eave + .42, eave + .70, "door"), (-.24, .11, eave + .08, eave + .30, "window"),
                        (.24, .11, eave + .08, eave + .30, "window")]
                gable(plaster, project, width, eave, eave + rise, loft, depth=WALL - .012)
                for o in loft:
                    estates.window(beams, glass, timber, project, o)
                beams.box((-top_half, -.012, eave), (top_half, .022, eave + .045), 0, project)
                for u in (-.12, .12):
                    zt = eave + rise * (1 - abs(u) / top_half) - .02
                    beams.box((u - .018, -.012, eave), (u + .018, .022, zt), 0, project)
                beams.box((-.20, -.012, eave + .36), (.20, .022, eave + .39), 0, project)
                timber.box((-.025, 0, eave + .76), (.025, .32, eave + .81), 0, project)
                timber.box((-.004, .27, eave + .62), (.004, .28, eave + .76), 0, project)
    gx, gy = x + jet, y + 2 * jet
    roof(roofing, gx, gy, eave, rise, over=.06, thick=.04)
    ridge(roofing, 0, -gy - .06, gy + .06, eave + rise, 0)
    stacks = Mesh()
    chimney(stacks, -.22, .30, eave + .3, eave + rise + .12)
    create(stone_walls, "Stone ground floor", [textured("Rendered stone", "plastered_wall_02", (.80, .74, .64))], uv=True)
    create(plaster, "Infill", [textured("Plaster", "plastered_wall_02", (1.0, .93, .78))], uv=True)
    create(stone, "Stone", [limestone("Stone", (.9, .86, .78))], .003, uv=True)
    create(beams, "Timber frame", [textured("Oak", "medieval_wood", (.55, .32, .24), scale=.8),
                                   textured("Oak 2", "medieval_wood", (.50, .28, .21), scale=.8)], .002, uv=True)
    create(glass, "Glass and doors", [glass_material("Glass"), material("Door", (.18, .10, .05), 60)])
    timber.create("Woodwork", estates.materials("Woodwork", ((.10, .07, .04), (.32, .19, .06), (.5, .45, .36),
                                                             (.22, .30, .12), (.28, .38, .15)), 76), .003)
    create(roofing, "Roof", [textured("Plain tiles", "clay_roof_tiles_02", (.95, .62, .52), rough=.8, scale=1.7), FASCIA()], uv=True)
    stacks_create(stacks)
    garden(rng, x + jet, y + jet, None, paths=(((0, -y), (0, -FIELD), .16),),
           bushes=((1.05, 1.0, .13), (-1.05, 1.0, .14), (1.05, -1.0, .12)))


def iberian(rng, color=(1.15, .80, .45)):
    """A Spanish or Portuguese colonial merchant's house (Havana, Cartagena, about 1700):
    two floors of coloured stucco, a low roof of curved tiles, a long covered wooden balcony,
    tall windows behind turned wooden bars and a great arched gate; a walled patio with a
    tree beside it."""
    x, y = .56, .70
    eave, rise = 1.22, .34
    walls, stone, glass, timber, roofing, white = (Mesh() for _ in range(6))
    floors = ((.10, .56), (.66, 1.08))
    for side, (offset, half) in enumerate(((x, y), (y, x), (x, y), (y, x))):
        project = facade_project(side, offset)
        front = side == 0
        cols = (-.44, 0, .44) if side % 2 == 0 else (-.22, .22)
        openings = []
        for level, (low, high) in enumerate(floors):
            for col in cols:
                gate = front and level == 0 and col == 0
                o = (col, .26 if gate else .17, .02 if gate else low + .08, .56 if gate else high, "door" if gate else "window")
                if level == 1 and front:
                    o = (col, .17, .66, 1.08, "door")
                openings.append(o)
                if gate:
                    estates.window(stone, glass, timber, project, o)
                    for k in range(8):
                        a0, a1 = pi * k / 8, pi * (k + 1) / 8
                        stone.face((project(.17 * cos(a0), .025, .56 + .12 * sin(a0)), project(.17 * cos(a1), .025, .56 + .12 * sin(a1)),
                                    project(.13 * cos(a1), .025, .56 + .08 * sin(a1)), project(.13 * cos(a0), .025, .56 + .08 * sin(a0))), 0)
                    for s in (-1, 1):
                        stone.box((s * .17 - .035, -.01, 0), (s * .17 + .035, .03, .56), 0, project)
                else:
                    glass.box((col - o[1] / 2, -.034, o[2]), (col + o[1] / 2, -.026, o[3]), 1, project)
                    white.box((col - o[1] / 2 - .03, -.03, o[2] - .02), (col + o[1] / 2 + .03, .02, o[2]), 0, project)
                    white.box((col - o[1] / 2 - .03, -.03, o[3]), (col + o[1] / 2 + .03, .025, o[3] + .04), 0, project)
                    for s in (-1, 1):
                        white.box((col + s * o[1] / 2 - .02, -.03, o[2]), (col + s * o[1] / 2 + .02, .015, o[3]), 0, project)
                    if level == 0 or not front:  # the reja: turned wooden bars in a frame
                        for k in range(7):
                            u = col - o[1] / 2 + o[1] * (k + .5) / 7
                            timber.box((u - .006, .02, o[2]), (u + .006, .045, o[3]), 0, project)
                        timber.box((col - o[1] / 2 - .01, .015, o[2] - .02), (col + o[1] / 2 + .01, .05, o[2]), 0, project)
                        timber.box((col - o[1] / 2 - .01, .015, o[3] - .01), (col + o[1] / 2 + .01, .05, o[3] + .02), 0, project)
        wall(walls, project, half, 0, eave, openings)
        white.box((-half - .02, -.02, 0), (half + .02, .03, .09), 0, project)
        white.box((-half - .04, -.02, eave - .05), (half + .04, .06, eave + .02), 0, project)
        for s in (-1, 1):
            white.box((s * half - .03 - (0 if s > 0 else -.03), -.005, 0), (s * half + (.03 if s > 0 else 0), .02, eave), 0, project)
        if front:  # the long covered balcony
            bz = .64
            timber.box((-half + .04, 0, bz - .05), (half - .04, .26, bz), 0, project)
            for k in range(9):
                u = -half + .06 + (2 * half - .12) * k / 8
                timber.box((u - .016, .22, bz), (u + .016, .25, bz + .50), 0, project)   # posts
            for k in range(40):
                u = -half + .06 + (2 * half - .12) * k / 39
                timber.box((u - .005, .235, bz), (u + .005, .245, bz + .20), 0, project)  # balusters
            timber.box((-half + .04, .22, bz + .19), (half - .04, .26, bz + .23), 0, project)
            for k in range(7):  # brackets under it
                u = -half + .08 + (2 * half - .16) * k / 6
                timber.face((project(u, 0, bz - .20), project(u, .02, bz - .05), project(u, .24, bz - .05), project(u, 0, bz - .06)), 0)
                timber.face((project(u + .02, 0, bz - .20), project(u + .02, .02, bz - .05), project(u + .02, .24, bz - .05), project(u + .02, 0, bz - .06)), 0)
            # its own little roof of tiles
            roofing.face((project(-half, .30, bz + .52), project(half, .30, bz + .52), project(half, -.02, bz + .64), project(-half, -.02, bz + .64)), 0)
            roofing.face((project(-half, .30, bz + .50), project(-half, -.02, bz + .62), project(half, -.02, bz + .62), project(half, .30, bz + .50)), 0)
    roof(roofing, x, y, eave + .02, rise, hip=.30, over=.10, thick=.04)
    # the patio wall with its gate, beside the house towards -y and +y? (one side)
    patio = Mesh()
    py0, py1 = y + .02, FIELD - .12
    px0, px1 = -x - .05, x + .25
    for (a, b) in (((px1, py0), (px1, py1)), ((px0, py1), (px1, py1)), ((px0, py0), (px0, py1))):
        (ax_, ay_), (bx_, by_) = a, b
        lo = (min(ax_, bx_) - .03, min(ay_, by_) - .03, 0)
        hi = (max(ax_, bx_) + .03, max(ay_, by_) + .03, .30)
        patio.box(lo, hi, 0)
        patio.box((lo[0] - .01, lo[1] - .01, .30), (hi[0] + .01, hi[1] + .01, .33), 1)
    create(patio, "Patio wall", [textured("Patio stucco", "plastered_wall_02", color),
                                 material("Patio coping", (.70, .68, .62), 50)], uv=True)
    create(walls, "Stucco", [textured("Stucco", "plastered_wall_02", color)], uv=True)
    create(stone, "Stone", [limestone("Stone", (.95, .90, .80))], .003, uv=True)
    create(white, "Lime trim", [material("Lime white", (.80, .78, .72), 55)], .002)
    create(glass, "Glass and doors", [glass_material("Glass"), material("Shutters", (.07, .17, .13), 60)])
    timber.create("Woodwork", estates.materials("Woodwork", ((.17, .09, .045), (.32, .19, .06), (.5, .45, .36)), 76), .003)
    create(roofing, "Roof", [textured("Curved tiles", "clay_roof_tiles_02", (1.0, .70, .56), rough=.8, scale=1.7), FASCIA()], uv=True)
    garden(rng, x, y, None, paths=(((x, 0), (FIELD, 0), .16),),
           extra_paved=lambda px, py: py > y and abs(px) < x + .25 and py < FIELD - .12,
           bushes=((-1.05, -1.0, .13), (1.05, -1.0, .12)))
    tree(rng, -.15, (py0 + py1) / 2, .9, "Orange tree")


def quoins(stone, project, half, top, size=.07, step=.11, shade=0):
    """Dressed corner stones, long and short by turns."""
    for s in (-1, 1):
        for i in range(int(top / step)):
            inner = s * (half - (size if i % 2 else size * .62))
            lo, hi = sorted((inner, s * (half + .008)))
            stone.box((lo, -.03, i * step + .004), (hi, .012, (i + 1) * step - .004), shade, project)


def canarian(rng):
    """A merchant's house of the Canary Islands (La Orotava, 1632 to 1670, and like them in
    the Caribbean ports): three floors of limewashed rubble, corners and doorway of dark
    stone, brown shutters, a long carved balcony of pine under the eaves, a low tiled roof."""
    x, y = .62, .84
    eave, rise = 1.76, .38
    walls, stone, glass, timber, roofing, stacks = (Mesh() for _ in range(6))
    floors = ((.18, .48), (.68, .98), (1.18, 1.52))
    for side, (offset, half) in enumerate(((x, y), (y, x), (x, y), (y, x))):
        project = facade_project(side, offset)
        long_side = side % 2 == 0
        cols = (-.54, 0, .54) if long_side else (-.28, .28)
        openings = []
        for level, (low, high) in enumerate(floors):
            for col in cols:
                gate = side == 0 and level == 0 and col == 0
                onto = long_side and level == 2
                o = (col, .24 if gate else .16, .02 if gate else 1.10 if onto else low, .54 if gate else high,
                     "door" if gate or onto else "window")
                openings.append(o)
                if gate:
                    estates.window(stone, glass, timber, project, o)
                    for k in range(10):
                        a0, a1 = pi * k / 10, pi * (k + 1) / 10
                        stone.face((project(.165 * cos(a0), .03, .54 + .11 * sin(a0)), project(.165 * cos(a1), .03, .54 + .11 * sin(a1)),
                                    project(.12 * cos(a1), .03, .54 + .07 * sin(a1)), project(.12 * cos(a0), .03, .54 + .07 * sin(a0))), 0)
                else:
                    estates.window(timber, glass, timber, project, o, shutter=3 if level == 1 else None)
        wall(walls, project, half, 0, eave, openings)
        stone.box((-half - .012, -.02, 0), (half + .012, .022, .12), 0, project)
        quoins(stone, project, half, eave - .12)
        timber.box((-half - .05, -.02, eave - .125), (half + .05, .05, eave - .075), 0, project)
        if long_side:  # the long covered balcony of the top floor
            bz, top = 1.10, eave - .215
            e = half - .10
            timber.box((-e, 0, bz - .05), (e, .24, bz), 0, project)
            timber.box((-e, .205, bz - .055), (e, .245, bz + .012), 1, project)
            for k in range(7):
                u = -e + .02 + (2 * e - .04) * k / 6
                timber.box((u - .015, .205, bz), (u + .015, .238, top), 0, project)        # posts
                timber.box((u - .045, .208, top - .05), (u + .045, .235, top - .01), 0, project)  # brackets
                timber.box((u - .013, 0, bz - .11), (u + .013, .18, bz - .05), 0, project)  # beam ends
            timber.box((-e, .212, bz), (e, .226, bz + .12), 1, project)                     # the panels
            for k in range(44):
                u = -e + .02 + (2 * e - .04) * k / 43
                timber.box((u - .005, .212, bz + .12), (u + .005, .224, bz + .215), 0, project)
            timber.box((-e, .200, bz + .215), (e, .240, bz + .24), 0, project)
            timber.box((-e, .200, top - .02), (e, .240, top + .02), 0, project)
            for s in (-1, 1):  # its ends
                timber.box((s * e - .008, 0, bz), (s * e + .008, .21, bz + .12), 1, project)
                timber.box((s * e - .01, 0, bz + .215), (s * e + .01, .21, bz + .24), 0, project)
    roof(roofing, x, y, eave + .015, rise, hip=.30, over=.24, thick=.035)
    chimney(stacks, -.2, .34, eave + .1, eave + rise + .16)
    create(walls, "Limewashed rubble", [textured("Lime", "plastered_wall_02", (1.10, 1.03, .90))], uv=True)
    create(stone, "Dark stone", [limestone("Stone", (.52, .47, .44)), limestone("Stone 2", (.60, .55, .50))], .003, uv=True)
    create(glass, "Glass and doors", [glass_material("Glass"), material("Door", (.11, .055, .025), 60)])
    timber.create("Woodwork", estates.materials("Woodwork", ((.13, .060, .026), (.17, .082, .036), (.30, .20, .12),
                                                             (.12, .055, .025), (.16, .075, .033)), 76), .002)
    create(roofing, "Roof", [textured("Curved tiles", "clay_roof_tiles_02", (.50, .46, .44), rough=.85, scale=1.3), FASCIA()], uv=True)
    stacks_create(stacks, textured("Chimney lime", "plastered_wall_02", (1.0, .94, .84)))
    garden(rng, x, y, None, paths=(((x, 0), (FIELD, 0), .15),),
           bushes=((-1.05, -1.0, .13), (1.05, -1.0, .12), (1.0, 1.0, .12)))


HOUSES = {
    "canarian": canarian,
    "dutch_step": lambda rng: dutch_step(rng),
    "dutch_neck": lambda rng: dutch_step(rng, neck=True),
    "georgian": georgian,
    "quebec": quebec,
    "fachwerk": fachwerk,
    "iberian": lambda rng: iberian(rng),
    "iberian_blue": lambda rng: iberian(rng, (.55, .78, .95)),
}


# the same houses in other colours of their time: name -> (house, {material: colour, or texture,
# tint and scale}). Brick left bare or limewashed, clay tiles or slate, shutters green or red.
def _lime(red, green, blue):
    return "plastered_wall_02", (red, green, blue), 1.0


_RED_BRICK = ("red_brick_03", (1.55, .86, .66), 1.0)
_TILES = ("clay_roof_tiles_02", (.95, .62, .52), 1.7)
_BROWN_TILES = ("clay_roof_tiles_02", (.55, .40, .34), 1.7)
_GREEN = {"Woodwork 4": (.06, .14, .07), "Woodwork 5": (.08, .18, .09)}   # shutters, their slats
_RED = {"Woodwork 4": (.28, .05, .035), "Woodwork 5": (.34, .07, .045)}
VARIANTS = {
    "dutch_step_red": ("dutch_step", {"Brick": _RED_BRICK, "Slate": _TILES, **_GREEN}),
    "dutch_step_white": ("dutch_step", {"Brick": _lime(1.08, 1.02, .90), "Slate": _BROWN_TILES, **_GREEN}),
    "dutch_neck_ochre": ("dutch_neck", {"Brick": _lime(1.10, .78, .42), "Slate": _TILES}),
    "dutch_neck_blue": ("dutch_neck", {"Brick": _lime(.62, .74, .80)}),
    "georgian_red": ("georgian", {"Brick": ("red_brick_03", (1.7, .90, .68), 1.0)}),
    "georgian_cream": ("georgian", {"Brick": ("weathered_plank_siding", (5.2, 4.6, 3.3), .35)}),
    "quebec_red": ("quebec", {"Shingles": ("weathered_plank_siding", (1.15, .52, .38), .35), **_RED}),
    "fachwerk_ochre": ("fachwerk", {"Plaster": _lime(1.10, .78, .40), **_RED}),
    "fachwerk_slate": ("fachwerk", {"Plain tiles": ("roof_slates_02", (.55, .58, .64), .7),
                                    "Plaster": _lime(1.08, 1.02, .90)}),
    "canarian_ochre": ("canarian", {"Lime": _lime(1.12, .84, .50)}),
}


# --- scene and render (as merchant-estates/render.py) ---------------------------------------

def build_scene(house):
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete(use_global=False)
    for mat in list(bpy.data.materials):
        bpy.data.materials.remove(mat)
    house, paint = VARIANTS.get(house, (house, {}))
    PAINT.clear()
    PAINT.update(paint)
    HOUSES[house](Random(sum(map(ord, house)) * 7919))
    scene = bpy.context.scene
    lighting(scene)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .58
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 32
    scene.cycles.use_denoising = True
    scene.render.resolution_x = scene.render.resolution_y = 256
    scene.render.resolution_percentage = 100
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.film_transparent = True
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    data = bpy.data.cameras.new("Isometric")
    data.type = "ORTHO"
    data.ortho_scale = 3.61
    data.shift_y = .245
    camera = bpy.data.objects.new("Isometric", data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    return scene


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("house", choices=sorted([*HOUSES, *VARIANTS]))
    parser.add_argument("out", type=Path)
    parser.add_argument("--views", type=int, nargs="*", default=list(HEADINGS))
    parser.add_argument("--blend", type=Path, help="also save the scene")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    scene = build_scene(args.house)
    args.out.mkdir(parents=True, exist_ok=True)
    if args.blend:
        bpy.ops.wm.save_as_mainfile(filepath=str(args.blend.resolve()))
    for index, angle in enumerate(HEADINGS):
        if angle not in args.views:
            continue
        estates.position(scene.camera, -45 - 90 * index)
        scene.render.filepath = str((args.out / f"{angle}.png").resolve())
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    main()
