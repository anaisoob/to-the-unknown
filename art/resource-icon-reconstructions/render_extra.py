# SPDX-License-Identifier: GPL-2.0-or-later
"""More resource icons after the fork's (timber, tobaccos, corn, hops, beer, herbs, spices,
condiments, cocoa, vines, honeycombs, hop plants, eggs), in variants.

Run with Blender 4.5: blender -b --factory-startup --python render_extra.py -- --out DIR [--icon 008a ...]
Uses the helpers of art/resource-icon-reconstructions/render.py.
"""

import argparse
import importlib.util
import sys
from math import cos, pi, radians, sin, sqrt
from pathlib import Path
from random import Random

import bmesh
import bpy
from mathutils import Euler, Quaternion, Vector

HELPERS = Path(__file__).with_name("render.py")
spec = importlib.util.spec_from_file_location("uh_icons", HELPERS)
rc = importlib.util.module_from_spec(spec)
spec.loader.exec_module(rc)
material, turned, rounded_curve, camera_for, light = rc.material, rc.turned, rc.rounded_curve, rc.camera_for, rc.light


def rings_material(name, light_wood, dark_ring, scale=9.0, axis="Z"):
    """A sawn face: pale wood with growth rings round the log's axis and a dark pith."""
    mat = material(name, light_wood, .82, dark_ring, 30, bump_strength=.10)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    noise = next(node for node in nodes if node.type == "TEX_NOISE")
    coords = noise.inputs["Vector"].links[0].from_socket
    rings = nodes.new("ShaderNodeTexWave")
    rings.wave_type = "RINGS"
    rings.rings_direction = axis
    rings.inputs["Scale"].default_value = scale
    rings.inputs["Distortion"].default_value = 1.2
    rings.inputs["Detail"].default_value = 1.5
    links.new(coords, rings.inputs["Vector"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = .38
    ramp.color_ramp.elements[0].color = (*rc.linear(dark_ring), 1)
    ramp.color_ramp.elements[1].position = .62
    ramp.color_ramp.elements[1].color = (*rc.linear(light_wood), 1)
    links.new(rings.outputs["Fac"], ramp.inputs["Fac"])
    base = nodes["Principled BSDF"].inputs["Base Color"]
    links.new(ramp.outputs["Color"], base)
    return mat


def bark_material(dark, light_tone, scale=7.0):
    mat = material("Furrowed bark", dark, .93, light_tone, scale, bump_strength=.55)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    noise = next(node for node in nodes if node.type == "TEX_NOISE")
    coords = noise.inputs["Vector"].links[0].from_socket
    stretch = nodes.new("ShaderNodeVectorMath")
    stretch.operation = "MULTIPLY"
    stretch.inputs[1].default_value = (2.2, 2.2, .35)  # furrows run along the log
    links.new(coords, stretch.inputs[0])
    links.new(stretch.outputs[0], noise.inputs["Vector"])
    return mat


def log(name, start, end, radius, bark, cut, rng, wobble=.05):
    """A sawn log from start to end: bark round it, the cut material on both ends."""
    rise = Vector(end) - Vector(start)
    length = rise.length
    profile = [(radius * .90, 0), (radius * .985, .012 * length), (radius, .03 * length)]
    for i in range(1, 9):
        profile.append((radius * (1 + rng.uniform(-wobble, wobble)), length * (.03 + .94 * i / 9)))
    profile += [(radius, .97 * length), (radius * .985, .988 * length), (radius * .90, length)]
    obj = turned(name, start, profile, bark)
    obj.rotation_euler = rise.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(cut)
    obj.data.polygons[0].material_index = 1
    obj.data.polygons[-1].material_index = 1
    for vertex in obj.data.vertices:  # ridged bark
        x, y, z = vertex.co
        r = sqrt(x * x + y * y)
        if r > radius * .95:
            a = Vector((x, y)).angle_signed(Vector((1, 0))) if r > 0 else 0
            k = 1 + .045 * sin(11 * a + .7 * z) + .03 * sin(23 * a - 1.3 * z)
            vertex.co.x, vertex.co.y = x * k, y * k
    return obj


def timber(variant):
    rng = Random(8)
    bark = bark_material("3a2a1c", "8b6a47")
    cut = rings_material("Fresh sawn face", "e8c890", "8a5a2a", 7.5)
    if variant == "a":  # a stack of three logs, ends to the viewer
        r = .42
        log("Bottom left log", (-.46, -1.35, r), (-.46, 1.35, r), r, bark, cut, rng)
        log("Bottom right log", (.46, -1.25, r), (.46, 1.45, r), r, bark, cut, rng)
        log("Top log", (0, -1.42, r + .73), (0, 1.28, r + .73), r * .96, bark, cut, rng)
    else:  # one heavy log and a short sawn piece, as the fork's icon
        log("Long log", (-1.55, -.85, .40), (1.45, .95, .46), .40, bark, cut, rng)
        log("Sawn piece", (.80, -1.05, 0), (.80, -1.05, .46), .30, bark, cut, rng)
        # a branch stub on the long log
        stub = turned("Branch stub", (0, 0, 0), [(.10, 0), (.12, .05), (.11, .22), (.09, .26)], bark)
        stub.location = Vector((-.45, -.18, .70))
        stub.rotation_euler = Euler((radians(-35), radians(-25), 0))
        stub.data.materials.append(cut)
        stub.data.polygons[-1].material_index = 1


def tobaccos(variant):
    leaf = material("Cigar wrapper leaf", "5a3519", .78, "8a5a2e", 14, bump_strength=.22)
    nodes, links = leaf.node_tree.nodes, leaf.node_tree.links
    noise = next(node for node in nodes if node.type == "TEX_NOISE")
    coords = noise.inputs["Vector"].links[0].from_socket
    spiral = nodes.new("ShaderNodeTexWave")  # the wrapper's diagonal seams
    spiral.wave_type = "BANDS"
    spiral.bands_direction = "DIAGONAL"
    spiral.inputs["Scale"].default_value = 3.2
    spiral.inputs["Distortion"].default_value = .4
    links.new(coords, spiral.inputs["Vector"])
    seams = nodes.new("ShaderNodeValToRGB")
    seams.color_ramp.elements[0].position = .0
    seams.color_ramp.elements[0].color = (.35, .30, .26, 1)
    seams.color_ramp.elements[1].position = .12
    links.new(spiral.outputs["Fac"], seams.inputs[0])
    base = nodes["Principled BSDF"].inputs["Base Color"]
    mix = nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = .7
    links.new(base.links[0].from_socket, mix.inputs[1])
    links.new(seams.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], base)
    band = material("Red and gold cigar band", "9e1b17", .45, "d9a53a", 40)
    ash = material("Grey ash", "8d8a85", .95, "c9c6c0", 30, bump_strength=.4)
    ember = bpy.data.materials.new("Glowing ember")
    ember.use_nodes = True
    emit = ember.node_tree.nodes["Principled BSDF"]
    emit.inputs["Base Color"].default_value = (*rc.linear("ff5a14"), 1)
    emit.inputs["Emission Color"].default_value = (*rc.linear("ff6a1a"), 1)
    emit.inputs["Emission Strength"].default_value = 6.0
    smoke = bpy.data.materials.new("Thin smoke")
    smoke.use_nodes = True
    s = smoke.node_tree.nodes["Principled BSDF"]
    s.inputs["Base Color"].default_value = (*rc.linear("b8b6b2"), 1)
    s.inputs["Alpha"].default_value = .38
    s.inputs["Roughness"].default_value = 1.0

    def cigar(start, end, radius):
        rise = Vector(end) - Vector(start)
        length = rise.length
        profile = [(radius * .55, 0), (radius * .92, .03 * length), (radius, .08 * length),
                   (radius, .80 * length), (radius * .93, .90 * length), (radius * .62, .97 * length),
                   (radius * .25, length)]
        body = turned("Cigar", Vector(start), profile, leaf)
        body.rotation_euler = rise.to_track_quat("Z", "Y").to_euler()
        body.data.materials.append(ember)
        body.data.polygons[0].material_index = 1
        direction = rise.normalized()
        b = turned("Band", Vector(start) + direction * (.72 * length),
                   [(radius * 1.04, 0), (radius * 1.04, .09 * length)], band)
        b.rotation_euler = body.rotation_euler
        a = turned("Ash rim", Vector(start) + direction * .01,
                   [(radius * .60, 0), (radius * .64, .05)], ash)
        a.rotation_euler = body.rotation_euler
        return Vector(start)

    tip = cigar((-1.25, -.55, .25), (1.35, .55, .35), .26)
    if variant == "b":
        cigar((-1.05, .55, .22), (1.25, -.75, .24), .22)
    spline = rounded_curve("Smoke", (tip + Vector((-.05, 0, .12)), tip + Vector((-.3, .1, .65)),
                                     tip + Vector((-.05, .05, 1.15)), tip + Vector((-.35, 0, 1.6)),
                                     tip + Vector((-.15, -.05, 2.0))), .075, smoke)
    for point, radius in zip(spline.bezier_points, (.6, 1.0, 1.3, 1.1, .5)):
        point.radius = radius


def scale_mesh(name, mat, location, scale, rotation):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=location)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.rotation_euler = rotation
    obj.data.materials.append(mat)
    bpy.ops.object.shade_smooth()
    return obj


def hop_cone(base, height, width, tilt, greens, stem):
    rng = Random(int(height * 100))
    golden = radians(137.5)
    n = 46
    axis = Vector((sin(tilt), 0, cos(tilt)))
    for i in range(n):
        t = i / (n - 1)
        h = height * (.05 + .9 * t)
        r = width * sin(pi * (.12 + .82 * t)) ** .8 * (1.0 if t < .85 else .7)
        a = i * golden
        centre = Vector(base) + Euler((0, tilt, 0)).to_matrix() @ Vector((r * .62 * cos(a), r * .62 * sin(a), h))
        size = .30 * width * (1.05 - .45 * t) + .05
        out = Euler((0, tilt, 0)).to_matrix() @ Vector((cos(a), sin(a), -.9))
        rot = out.to_track_quat("Z", "Y").to_euler()
        scale_mesh("Bract", greens[i % 2], centre, (size * 1.05, size * .85, size * .32), rot)
    rounded_curve("Cone stalk", (Vector(base) + axis * height, Vector(base) + axis * (height + .22)
                                 + Vector((.12, 0, .05))), .035, stem)


def hops(variant):
    greens = [material("Pale hop bract", "9bbf4a", .62, "cfe08a", 18, bump_strength=.25),
              material("Shaded hop bract", "6f9a2f", .66, "a9c95c", 18, bump_strength=.25)]
    leafmat = material("Hop leaf", "24521a", .7, "3f7a2a", 14, bump_strength=.3)
    stem = material("Hop bine", "5d7a2a", .8, "7d9a3a", 20)

    if variant == "a":
        hop_cone((0, 0, 0), 1.9, .95, radians(-12), greens, stem)
    else:
        hop_cone((-.45, .1, .1), 1.6, .80, radians(-22), greens, stem)
        hop_cone((.55, -.1, 0), 1.75, .85, radians(14), greens, stem)
    return  # (a hop leaf behind the cones read as a green blob at 32 px)
    pts = []
    for k in range(60):
        a = 2 * pi * k / 60
        lobe = .35 + .65 * abs(cos(1.5 * (a - pi / 2))) ** 4 + .035 * sin(36 * a)
        pts.append(Vector((.95 * lobe * cos(a), .95 * lobe * sin(a), 0)))
    mesh = bpy.data.meshes.new("Hop leaf")
    mesh.from_pydata([Vector((0, 0, 0))] + pts, [], [(0, i + 1, (i + 1) % 60 + 1) for i in range(60)])
    leaf = bpy.data.objects.new("Hop leaf", mesh)
    bpy.context.collection.objects.link(leaf)
    mesh.materials.append(leafmat)
    leaf.location = Vector((.35, 1.0, .9))
    leaf.rotation_euler = Euler((radians(70), radians(15), radians(20)))
    sol = leaf.modifiers.new("Leaf thickness", "SOLIDIFY")
    sol.thickness = .03


def beer(variant):
    foam = material("Beer foam", "cbbd94", .95, "e6d9b4", 22, bump_strength=.9)
    if variant == "a":  # stoneware stein with a blue band
        body = material("Grey salt-glazed stoneware", "8c8a84", .35, "b9b6ae", 9, bump_strength=.12)
        bandm = material("Cobalt band", "23408a", .35, "3a5cb0", 9)
        r = .78
        turned("Stein", (0, 0, 0), [(r * .9, 0), (r * 1.02, .06), (r * .97, .2), (r * .93, 1.1),
                                     (r * .96, 1.55), (r * .99, 1.95), (r * .94, 2.0), (r * .90, 1.95)], body)
        turned("Blue band", (0, 0, .55), [(r * .955, 0), (r * .955, .22)], bandm)
        turned("Blue band 2", (0, 0, 1.45), [(r * .975, 0), (r * .975, .14)], bandm)
        handle_mat = body
    else:  # glass mug with amber beer
        glass = bpy.data.materials.new("Thick glass")
        glass.use_nodes = True
        g = glass.node_tree.nodes["Principled BSDF"]
        g.inputs["Base Color"].default_value = (*rc.linear("fbf8ee"), 1)
        g.inputs["Alpha"].default_value = .55
        g.inputs["Transmission Weight"].default_value = .9
        g.inputs["Roughness"].default_value = .05
        g.inputs["IOR"].default_value = 1.45
        amber = material("Amber beer", "a85d08", .2, "c98418", 6)
        amber.node_tree.nodes["Principled BSDF"].inputs["Emission Color"].default_value = (*rc.linear("c47a12"), 1)
        amber.node_tree.nodes["Principled BSDF"].inputs["Emission Strength"].default_value = .25
        r = .78
        turned("Mug glass", (0, 0, 0), [(r * .98, 0), (r, .12), (r, 1.95), (r * .96, 2.0)], glass)
        turned("Beer", (0, 0, .1), [(r * .88, 0), (r * .88, 1.75)], amber)
        handle_mat = glass
    # foam crown with a drip
    rng = Random(91)
    crown = turned("Foam", (0, 0, 1.88), [(r * .98, 0), (r * 1.05, .1), (r * 1.0, .28), (r * .75, .42),
                                         (r * .35, .5), (0.0, .52)], foam,
                   rim_variation=lambda a, h: .06 * sin(5 * a) * (h > .05) + .04 * sin(11 * a + 1))
    for k in range(7):
        a = rng.uniform(0, 2 * pi)
        scale_mesh("Foam bubble", foam, (r * .7 * cos(a), r * .7 * sin(a), 2.25 + rng.uniform(0, .1)),
                   (.22, .22, .16), (0, 0, 0))
    rounded_curve("Foam drip", ((r * .1, -r * 1.0, 2.0), (r * .05, -r * 1.02, 1.75), (r * .08, -r * 1.0, 1.55)),
                  .08, foam)
    rounded_curve("Handle", ((r * .9, 0, 1.65), (r * 1.55, 0, 1.6), (r * 1.62, 0, 1.0), (r * 1.5, 0, .5),
                             (r * .9, 0, .45)), .13, handle_mat)


def corn(variant):
    kernel = [material("Golden grain", "c9962f", .55, "e8c063", 30, bump_strength=.2),
              material("Pale grain", "dcb35a", .55, "f2d58a", 30, bump_strength=.2),
              material("Darker grain", "a9772a", .6, "cf9c48", 30, bump_strength=.2)]
    rng = Random(43)
    if variant == "b":  # a wooden scoop full of grain
        wood = material("Beech scoop", "9a6b3c", .6, "c08b55", 10)
        turned("Scoop", (0, 0, 0), [(1.15, .15), (1.28, .55), (1.20, .55), (1.05, .22), (0, .2), (0, 0),
                                    (1.0, 0)], wood)
        rounded_curve("Scoop handle", ((1.15, 0, .45), (1.9, 0, .55), (2.3, 0, .62)), .11, wood)
        top, spread = .45, 1.05
    else:
        top, spread = 0, 1.55
    if variant == "c":  # the fork's icon: a heap of big kernels
        mound = turned("Grain mound", (0, 0, 0), [(1.5 * k / 10, .75 * (1 - (k / 10) ** 1.6) - .05)
                                                 for k in range(10, -1, -1)], kernel[2])
        for i in range(170):
            u = rng.random()
            rr = 1.5 * sqrt(u)
            a = rng.uniform(0, 2 * pi)
            h = .75 * (1 - (rr / 1.5) ** 1.6) + rng.uniform(0, .06)
            scale_mesh("Grain", kernel[rng.randrange(3)], (rr * cos(a), rr * sin(a), h),
                       (.25, .14, .12), Euler((rng.uniform(-.5, .5), rng.uniform(-.4, .4), rng.uniform(0, pi))))
        return
    n = 520 if variant == "a" else 300
    height = 1.05 if variant == "a" else .40
    mound = turned("Grain mound", (0, 0, top), [(spread * k / 12, height * (1 - (k / 12) ** 1.7) - .04)
                                               for k in range(12, -1, -1)], kernel[2])
    for i in range(n):
        u = rng.random()
        rr = spread * sqrt(u)
        a = rng.uniform(0, 2 * pi)
        h = top + height * (1 - (rr / spread) ** 1.7) + rng.uniform(0, .05)
        scale_mesh("Grain", kernel[rng.randrange(3)], (rr * cos(a), rr * sin(a), h),
                   (.12, .08, .065), Euler((rng.uniform(0, pi), rng.uniform(0, pi), rng.uniform(0, pi))))


# -- herbs, spices, condiments, cocoa, vines, honeycombs, hop plants, eggs -------------------------

def mesh_object(name, vertices, faces, mat, smooth=True, thickness=0.0):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(mat)
    for polygon in mesh.polygons:
        polygon.use_smooth = smooth
    if thickness:
        sol = obj.modifiers.new("Thickness", "SOLIDIFY")
        sol.thickness = thickness
    return obj


def leaf(name, base, direction, length, width, mat, curl=.15, fold=.25, roll=0.0, shape=.8, thickness=.012):
    """A long leaf from base along direction: pointed both ends, folded along the midrib, tip curled up."""
    n = 12
    verts, faces = [], []
    for i in range(n + 1):
        t = i / n
        w = width * sin(pi * t ** .85) ** shape
        y, z = t * length, curl * length * t * t
        verts += [(-w, y, z + fold * w), (0, y, z), (w, y, z + fold * w)]
    for i in range(n):
        a = 3 * i
        faces += [(a, a + 1, a + 4, a + 3), (a + 1, a + 2, a + 5, a + 4)]
    obj = mesh_object(name, verts, faces, mat, thickness=thickness)
    q = Vector(direction).normalized().to_track_quat("Y", "Z") @ Quaternion((0, 1, 0), roll)
    obj.rotation_mode = "QUATERNION"
    obj.rotation_quaternion = q
    obj.location = Vector(base)
    return obj


def lobed_leaf(name, location, rotation, size, mat, lobes=5, cup=.18, thickness=.02, depth=.58):
    """A vine or hop leaf: lobed and serrated outline, fanned from the stalk, cupped."""
    count = 90
    verts = [(0, 0, 0)]
    for ring in (.5, 1.0):
        for k in range(count):
            a = 2 * pi * k / count
            lobe = 1 - depth + depth * abs(cos(lobes / 2 * (a - pi / 2))) ** 2.5
            notch = 1 - .55 * max(0, cos(a + pi / 2)) ** 18  # the cleft at the stalk
            r = size * ring * lobe * notch * (1 + (.05 * sin(37 * a) if ring == 1 else 0))
            verts.append((r * cos(a), r * sin(a) + .25 * size, cup * (r / size) ** 2 * size))
    faces = [(0, k + 1, (k + 1) % count + 1) for k in range(count)]
    faces += [(k + 1, k + 1 + count, (k + 1) % count + 1 + count, (k + 1) % count + 1) for k in range(count)]
    obj = mesh_object(name, verts, faces, mat, thickness=thickness)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation)
    return obj


def glossy(name, color, rough=.28, alt=None, scale=14):
    mat = material(name, color, rough, alt, scale, bump_strength=.08)
    mat.node_tree.nodes["Principled BSDF"].inputs["Coat Weight"].default_value = .25
    return mat


def chili(points, radius, red, green):
    """A tapering pod through points (stalk end first), with its green cap and stalk."""
    points = [Vector(p) for p in points]
    spline = rounded_curve("Chili pod", points, radius, red)
    radii = [1.0] + [max(.05, 1 - (k / (len(points) - 1)) ** 1.6) for k in range(1, len(points))]
    for point, r in zip(spline.bezier_points, radii):
        point.radius = r
    back = (points[0] - points[1]).normalized()
    scale_mesh("Chili cap", green, points[0] + back * radius * .2, (radius * 1.15, radius * 1.15, radius * .55),
               back.to_track_quat("Z", "Y").to_euler())
    rounded_curve("Chili stalk", (points[0] + back * radius * .3, points[0] + back * radius * 1.6
                                  + Vector((0, 0, radius * .5)), points[0] + back * radius * 2.2
                                  + Vector((0, 0, radius * 1.1))), radius * .22, green)


def heap(name, centre, radius, height, mat, bumps=0, rng=None):
    profile = [(radius * k / 14, height * (1 - (k / 14) ** 1.5)) for k in range(14, -1, -1)]
    obj = turned(name, Vector(centre), profile, mat,
                 rim_variation=(lambda a, h: .035 * radius * sin(5 * a + 2 * h) + .02 * radius * sin(13 * a)))
    return obj


def bowl(name, centre, radius, depth, mat, wall=.08):
    profile = [(0, 0), (radius * .55, 0), (radius * .9, depth * .45), (radius, depth), (radius - wall, depth),
               (radius * .86 - wall, depth * .45), (radius * .5, wall), (0, wall)]
    return turned(name, Vector(centre), profile, mat)


def herb_bundle(rng, offset=Vector((0, 0, 0)), scale=1.0, tie=True):
    sage = [material("Sage leaf", "4a6a3c", .85, "6f8f5a", 16, bump_strength=.35),
            material("Grey sage leaf", "5f7d55", .85, "8aa37a", 16, bump_strength=.35)]
    rosemary = material("Rosemary needle", "2f4f2a", .7, "4f7a43", 20)
    stem = material("Herb stem", "6b7a3a", .8, "8a8a4a", 20)
    twine = material("Jute twine", "a5824f", .9, "c9a671", 30, bump_strength=.5)
    base = offset + Vector((-1.25, 0, .15)) * scale
    for k in range(5):  # sage stems fanning out from the tie
        spread = (k - 2) * .22
        tip = offset + Vector((1.05 + rng.uniform(-.1, .1), spread * 2.2, .35 + rng.uniform(0, .25))) * scale
        mid = (base + tip) / 2 + Vector((0, spread * .3, .1)) * scale
        rounded_curve("Herb stem", (base, mid, tip), .025 * scale, stem)
        for j in range(3):
            t = .5 + .2 * j + rng.uniform(-.05, .05)
            p = base.lerp(tip, t)
            along = (tip - base).normalized()
            for side in (-1, 1):
                d = along * .8 + Vector((0, side * rng.uniform(.6, 1.1), rng.uniform(.15, .5)))
                leaf("Sage leaf", p, d, rng.uniform(.45, .62) * scale, .17 * scale, sage[(j + k + side) % 2],
                     curl=.25, roll=side * .5)
        leaf("Sage tip leaf", tip, (tip - base).normalized() + Vector((0, 0, .2)), .42 * scale, .14 * scale,
             sage[k % 2], curl=.2)
    for k in range(2):  # rosemary sprigs
        tip = offset + Vector((1.4, -.35 + .75 * k, .75)) * scale
        rounded_curve("Rosemary stem", (base, base.lerp(tip, .5) + Vector((0, 0, .08)) * scale, tip), .02 * scale, stem)
        along = (tip - base).normalized()
        for j in range(26):
            t = .32 + .68 * j / 25
            p = base.lerp(tip, t) + Vector((0, 0, .08 * sin(pi * t))) * scale
            a = j * radians(137.5)
            d = along * .6 + Vector((0, cos(a), .6 + .5 * abs(sin(a))))
            leaf("Rosemary needle", p, d, .24 * scale, .04 * scale, rosemary, curl=.1, fold=0, thickness=.01)
    if tie:
        rounded_curve("Twine", [base + Vector((.28, .14 * cos(a), .14 * sin(a))) * scale
                                for a in (0, pi / 2, pi, 3 * pi / 2)], .035 * scale, twine, closed=True)


def herbs(variant):
    rng = Random(37)
    herb_bundle(rng)


def medical_herbs(variant):
    rng = Random(38)
    if variant == "a":  # the fork's: herbs and a box with a red cross
        herb_bundle(rng, Vector((-.35, .45, 0)), .85)
        box = material("Pale tin box", "a7a9a6", .45, "cfd1cc", 10)
        red = material("Red cross paint", "b3191c", .5)
        bpy.ops.mesh.primitive_cube_add(location=(.55, -.35, .32))
        b = bpy.context.active_object
        b.scale = (.62, .5, .32)
        b.rotation_euler = (0, 0, radians(-12))
        b.data.materials.append(box)
        rc.soft_edges(b, .06)
        for dims in ((.42, .12), (.12, .42)):
            bpy.ops.mesh.primitive_cube_add(location=(.55, -.35, .655 + (.004 if dims[0] > dims[1] else 0)))
            c = bpy.context.active_object
            c.scale = (dims[0], dims[1], .012)
            c.rotation_euler = (0, 0, radians(-12))
            c.data.materials.append(red)
    elif variant == "d":  # the one in the game: a brass mortar with its pestle before the herbs
        herb_bundle(rng, Vector((-.35, .45, 0)), .85)
        brass = material("Cast brass", "a87828", .35, "cfa04a", 9, bump_strength=.1)
        brass.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .55
        dark = material("Inside", "3a2a14", .8)
        at = Vector((.55, -.35, 0))
        turned("Mortar", at, [(0, 0), (.42, 0), (.44, .07), (.30, .15), (.30, .22), (.44, .36), (.48, .48), (.50, .50), (.49, .55), (.50, .78), (.62, .90), (.62, .96), (0, .96)], brass)
        turned("Hollow", at, [(0, .955), (.52, .955), (.52, .965), (0, .965)], dark)
        spline = rounded_curve("Pestle", [tuple(at + Vector(v)) for v in ((-.1, 0, .8), (.18, .1, 1.3), (.36, .18, 1.62))], .085, brass)
        for point, r in zip(spline.bezier_points, (1.0, .8, 1.35)):
            point.radius = r
    else:  # a stone mortar with herbs and its pestle
        stone = material("Grey mortar stone", "7d7a74", .8, "aaa69e", 12, bump_strength=.3)
        turned("Mortar", (0, 0, 0), [(.0, 0), (.75, 0), (.95, .35), (1.0, .9), (.82, .9), (.72, .45), (0, .3)], stone)
        leafm = material("Bruised herb leaf", "4f6f3f", .8, "7f9a6a", 16)
        for k in range(16):
            a = rng.uniform(0, 2 * pi)
            r = rng.uniform(.1, .6)
            leaf("Herb in the mortar", (r * cos(a), r * sin(a), .72), (cos(a + 1), sin(a + 1), .5 + rng.random()),
                 .45, .14, leafm, curl=.3)
        spline = rounded_curve("Pestle", ((.1, .1, .5), (.6, .45, 1.35), (1.0, .7, 1.85)), .17, stone)
        for point, r in zip(spline.bezier_points, (1.0, .75, .9)):
            point.radius = r


def spice_plant(variant):
    rng = Random(45)
    green = material("Chili plant leaf", "2f6a26", .65, "5a9a3e", 14, bump_strength=.25)
    stemm = material("Chili plant stem", "3f6a2a", .8, "5f8a3a", 18)
    red = glossy("Ripe red chili", "b8150f", .22, "e0341f", 12)
    stalkm = material("Chili stalk", "3d6b22", .7)
    petal = material("White chili flower", "f2eee4", .6)
    base_z = 0.0
    if variant == "b":  # in a clay pot
        clay = material("Terracotta pot", "a24f2a", .85, "c9744a", 10, bump_strength=.2)
        turned("Pot", (0, 0, -1.0), [(.0, 0), (.5, 0), (.68, .9), (.78, .92), (.78, 1.05), (.66, 1.05), (.6, .95),
                                     (0, .95)], clay)
        soil = material("Potting soil", "3a2a1e", .95, "5a4434", 30, bump_strength=.5)
        turned("Soil", (0, 0, -.06), [(.62, 0), (0, .04)], soil)
    trunk_top = Vector((0, 0, 1.15))
    rounded_curve("Main stem", ((0, 0, base_z), (.05, 0, .6), trunk_top), .05, stemm)
    tips = [Vector((-.95, -.1, 1.55)), Vector((.95, .15, 1.6)), Vector((-.3, .2, 2.0)), Vector((.45, -.25, 1.95)),
            Vector((-.75, .3, .95)), Vector((.8, -.2, .9))]
    for k, tip in enumerate(tips):
        start = Vector((0, 0, .55 + .12 * (k % 3))) if k >= 4 else trunk_top
        rounded_curve("Branch", (start, start.lerp(tip, .5) + Vector((0, 0, .12)), tip), .03, stemm)
        for j in range(3):
            p = start.lerp(tip, .45 + .27 * j)
            d = (tip - start).normalized() + Vector((rng.uniform(-.6, .6), rng.uniform(-.8, .8), .3))
            leaf("Chili leaf", p, d, .55, .2, green, curl=.2, roll=rng.uniform(-.5, .5))
    for k, tip in enumerate(tips[:4]):  # pods hanging under the branches
        p = tip + Vector((0, 0, -.05))
        chili([p, p + Vector((.05, -.05, -.25)), p + Vector((.0, -.08, -.55)), p + Vector((-.08, -.04, -.78))],
              .085, red, stalkm)
    for k, p in enumerate((Vector((.3, -.3, 1.45)), Vector((-.5, -.3, 1.3)))):  # small white flowers
        for i in range(5):
            a = 2 * pi * i / 5
            scale_mesh("Petal", petal, p + Vector((.07 * cos(a), -.03, .07 * sin(a))), (.07, .02, .05),
                       Euler((radians(90), 0, 0)))
    if variant == "a":  # a tuft of grass at its foot
        grass = material("Grass tuft", "4f8a2e", .8, "7ab04a", 14)
        for k in range(14):
            a = rng.uniform(0, 2 * pi)
            leaf("Grass blade", (.25 * cos(a), .25 * sin(a), 0), (cos(a) * .4, sin(a) * .4, 1), .5, .04, grass,
                 curl=-.2, fold=0)


def spices(variant):
    red = glossy("Dried red chili", "a3120d", .3, "d23a22", 12)
    redb = glossy("Dark red chili", "7e0e0a", .32, "b02a1a", 12)
    green = material("Chili stalk", "4a6a24", .7)
    chili([(-1.3, -.2, .3), (-.4, -.05, .35), (.6, .1, .3), (1.25, .3, .22), (1.45, .55, .18)], .2, red, green)
    chili([(-1.15, .45, .25), (-.2, .45, .45), (.7, .6, .45), (1.15, .95, .3)], .17, redb, green)
    if variant == "a":
        chili([(-1.2, -.75, .2), (-.3, -.75, .25), (.55, -.55, .22), (1.1, -.25, .18)], .16, red, green)
    else:  # a little heap of black peppercorns in front
        rng = Random(46)
        pepper = [material("Black peppercorn", "1d1712", .55, "3c3026", 40, bump_strength=.6),
                  material("Brown peppercorn", "3a2618", .55, "5a4030", 40, bump_strength=.6)]
        for i in range(70):
            u = rng.random()
            r = .55 * sqrt(u)
            a = rng.uniform(0, 2 * pi)
            h = .32 * (1 - (r / .55) ** 1.5)
            scale_mesh("Peppercorn", pepper[i % 2], (.35 + r * cos(a), -.95 + r * sin(a) * .8, h), (.075, .075, .07),
                       (0, 0, 0))


def condiments(variant):
    rng = Random(47)
    paprika = material("Paprika powder", "a3301a", .95, "c8502a", 60, bump_strength=.7)
    herbsm = material("Dried green herbs", "3d5e24", .95, "6a8a3a", 50, bump_strength=.9)
    if variant == "a":  # the fork's: a green and a red heap
        heap("Green herbs heap", (-.45, .55, 0), .95, .75, herbsm)
        heap("Paprika heap", (.35, -.35, 0), 1.15, .85, paprika)
    else:  # two wooden bowls
        wood = material("Olive wood bowl", "8a6236", .55, "b58a55", 9)
        bowl("Bowl", (-.75, .45, 0), .85, .55, wood)
        bowl("Bowl", (.65, -.4, 0), .85, .55, wood)
        heap("Green herbs", (-.75, .45, .3), .78, .45, herbsm)
        heap("Paprika", (.65, -.4, .3), .78, .48, paprika)
        for i in range(10):  # a little spilt
            a = rng.uniform(-.6, .6)
            scale_mesh("Spilt paprika", paprika, (1.2 + .5 * cos(a), -1.05 + .3 * sin(a), .02), (.08, .06, .03), (0, 0, 0))


def cacao_half_pod(location, length, width, rotation):
    skin = material("Ribbed cacao skin", "c27a1f", .7, "e0a53c", 16, bump_strength=.4)
    flesh = material("White cacao pulp", "e8dcc4", .8, "f5efe2", 12)
    beans = material("Pink-brown cacao bean", "7a4a35", .6, "a06a50", 18)
    rows, cols = 20, 24
    verts, faces, mats = [], [], []
    for inside in (False, True):
        for i in range(rows + 1):
            t = i / rows
            w = max(.01, sin(pi * t) ** .75)
            for j in range(cols + 1):
                a = pi * j / cols
                rib = 1 + (.06 * cos(10 * a) if not inside else 0)
                k = .82 if inside else 1.0
                verts.append(((2 * t - 1) * length * (.95 if inside else 1), -w * width * cos(a) * k * rib,
                              -w * width * sin(a) * k * rib + (.05 * width if inside else 0)))
    layer = (rows + 1) * (cols + 1)
    for side in (0, 1):
        for i in range(rows):
            for j in range(cols):
                a = side * layer + i * (cols + 1) + j
                f = (a, a + 1, a + cols + 2, a + cols + 1)
                faces.append(f if side == 0 else tuple(reversed(f)))
                mats.append(side)
    for i in range(rows):  # the cut rim
        for j in (0, cols):
            a = i * (cols + 1) + j
            faces.append((a, a + cols + 1, a + cols + 1 + layer, a + layer))
            mats.append(1)
    obj = mesh_object("Half cacao pod", verts, faces, skin)
    obj.data.materials.append(flesh)
    for poly, m in zip(obj.data.polygons, mats):
        poly.material_index = m
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation)
    rng = Random(54)
    bpy.context.view_layer.update()
    m = obj.matrix_world
    for i in range(9):  # the beans in two rows
        x = (-.7 + 1.4 * (i // 2) / 4) * length
        y = (.25 if i % 2 else -.25) * width
        p = m @ Vector((x, y, -.15 * width))
        scale_mesh("Cacao bean", beans, p, (.2 * length, .16 * width * 1.6, .14 * width * 1.6),
                   (Euler(rotation).to_matrix() @ Vector((0, 0, 1))).to_track_quat("Z", "X").to_euler())
    return obj


def cocoa(variant):
    powder = material("Cocoa powder", "4a2a18", .97, "6b4230", 50, bump_strength=.8)
    heap("Cocoa heap", (.35, .55, 0), 1.25, 1.0, powder)
    cacao_half_pod((-.3, -.85, .42), 1.05, .45, (0, 0, radians(-14)))


def grape_cluster(origin, size, rng):
    skins = [material("Dark grape", "2b0d36", .3, "5a1a6a", 12), material("Violet grape", "4d1a6e", .3, "8a3aaa", 12),
             material("Bloom grape", "5a2a7a", .45, "9a6ab8", 14)]
    for row in range(8):
        z = -row * .2 * size
        ring = (.55 - .055 * row) * size
        count = max(1, 7 - row // 2 * 1)
        for k in range(count):
            a = 2 * pi * k / count + row * .6
            r = ring * rng.uniform(.6, 1.0)
            scale_mesh("Grape", skins[rng.randrange(3)], Vector(origin) + Vector((r * cos(a), r * sin(a) * .8, z)),
                       (.16 * size,) * 3, (0, 0, 0))


def vines(variant):
    rng = Random(57)
    bark = bark_material("3d2a1c", "7a5a3c", 9)
    leafm = [material("Vine leaf", "2f6a22", .7, "5a9a3a", 14, bump_strength=.25),
             material("Sunny vine leaf", "4a8a2a", .7, "7ab04a", 14, bump_strength=.25)]
    tendril = material("Vine tendril", "7a8a3a", .8)
    trunk = rounded_curve("Vine trunk", ((.55, .1, -1.6), (.35, 0, -.6), (.6, .05, .4), (.4, 0, 1.1), (-.2, 0, 1.5),
                                         (-1.0, .1, 1.55)), .16, bark)
    for point, r in zip(trunk.bezier_points, (1.25, 1.0, 1.05, .85, .7, .5)):
        point.radius = r
    grape_cluster((-.35, -.3, 1.05), 1.15, rng)
    rounded_curve("Bunch stalk", ((-.3, -.15, 1.45), (-.33, -.28, 1.2)), .04, tendril)
    lobed_leaf("Vine leaf", (-1.0, .25, 1.35), (radians(75), radians(10), radians(25)), 1.0, leafm[0], depth=.35)
    lobed_leaf("Vine leaf", (.6, .15, 1.05), (radians(70), radians(-15), radians(-25)), .95, leafm[1], depth=.35)
    if variant == "b":
        lobed_leaf("Vine leaf", (-.05, .4, 1.65), (radians(60), 0, radians(5)), .85, leafm[1], depth=.35)
    rounded_curve("Tendril", [(-1.0, -.1, 1.55)] + [(-1.15 - .12 * cos(a), -.1, 1.45 + .12 * sin(a) - .03 * a)
                                                     for a in (0, 1.5, 3, 4.5, 6)], .015, tendril)


def honeycomb_cell(bm, centre, radius, height, recess, wall):
    r = bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=6, radius1=radius, radius2=radius,
                              depth=height)
    verts = r["verts"]
    bmesh.ops.rotate(bm, verts=verts, cent=(0, 0, 0), matrix=Euler((0, 0, radians(30))).to_matrix())
    bmesh.ops.translate(bm, verts=verts, vec=Vector(centre) + Vector((0, 0, height / 2)))
    faces = {f for v in verts for f in v.link_faces}
    top = [f for f in faces if f.normal.z > .9]
    bmesh.ops.inset_region(bm, faces=top, thickness=wall, depth=0)
    bmesh.ops.translate(bm, verts=list(top[0].verts), vec=(0, 0, -recess))
    return top[0]


def honeycombs(variant):
    wax = material("Beeswax", "d9a22a", .45, "f0c45a", 10, bump_strength=.15)
    honey = bpy.data.materials.new("Honey")
    honey.use_nodes = True
    h = honey.node_tree.nodes["Principled BSDF"]
    h.inputs["Base Color"].default_value = (*rc.linear("c97a08"), 1)
    h.inputs["Roughness"].default_value = .08
    h.inputs["Subsurface Weight"].default_value = .4
    h.inputs["Subsurface Radius"].default_value = (1, .5, .1)
    h.inputs["Coat Weight"].default_value = .6
    capped = material("Capped wax", "f0d27a", .6, "fae6a8", 20, bump_strength=.3)
    bm = bmesh.new()
    inner = {}
    if variant == "a":  # the fork's: three big cells
        # (golden capped cells, slightly domed, soft edges; upper left, right, lower left as in the fork)
        R = .84
        for x, y in ((-.55, .55), (.75, .22), (-.18, -.78)):
            inner[honeycomb_cell(bm, (x, y, 0), R, .38, -.09, .16)] = 3
    else:  # a broken piece of comb with many cells, some capped
        rng = Random(60)
        R = .26
        for q in range(-4, 5):
            for rr in range(-4, 5):
                if abs(q + rr) > 4:
                    continue
                x = R * sqrt(3) * (q + rr / 2) * 1.02
                y = R * 1.5 * rr * 1.02
                if x * x + (y * 1.1) ** 2 > 2.4:
                    continue
                f = honeycomb_cell(bm, (x, y, 0), R, .5, .12 if rng.random() < .6 else .02, .035)
                inner[f] = 1 if rng.random() < .65 else 2
    mesh = bpy.data.meshes.new("Honeycomb")
    for f in bm.faces:
        f.material_index = inner.get(f, 0)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("Honeycomb", mesh)
    bpy.context.collection.objects.link(obj)
    golden = material("Golden capped comb", "e2a80a", .45, "f0c42a", 4, bump_strength=.05)
    for m in (wax, honey, capped, golden):
        mesh.materials.append(m)
    rc.soft_edges(obj, .13 if variant == "a" else .02)
    obj.rotation_euler = (radians(12), 0, 0)
    if variant == "b":  # a honey drip from the edge
        spline = rounded_curve("Honey drip", ((.2, -1.35, .35), (.22, -1.45, .1), (.2, -1.48, -.25)), .07, honey)
        for point, r in zip(spline.bezier_points, (.6, .8, 1.3)):
            point.radius = r


def hop_plant(variant):
    greens = [material("Pale hop bract", "9bbf4a", .62, "cfe08a", 18, bump_strength=.25),
              material("Shaded hop bract", "6f9a2f", .66, "a9c95c", 18, bump_strength=.25)]
    leafm = [material("Hop leaf", "24521a", .7, "3f7a2a", 14, bump_strength=.3),
             material("Light hop leaf", "3a6a24", .7, "5a8a3a", 14, bump_strength=.3)]
    bine = material("Hop bine", "5d7a2a", .8, "7d9a3a", 20)
    if variant == "a":  # a bine twining up a pole, cones hanging from it
        pole = material("Hop pole", "6b4d30", .85, "9a7650", 8, bump_strength=.4)
        turned("Pole", (0, .25, -.2), [(.12, 0), (.11, 3.3), (.08, 3.35)], pole)
        rounded_curve("Bine", [(.18 * cos(a), .25 + .18 * sin(a), -.2 + .2 * a) for a in [k * .9 for k in range(17)]],
                      .035, bine)
        for k, (pos, tilt) in enumerate((((-.75, -.2, 1.2), -15), ((.6, -.25, 1.85), 10), ((-.45, -.3, 2.3), -8),
                                         ((.55, -.2, .75), 12))):
            hop_cone(pos, .85, .42, radians(tilt), greens, bine)
        for k, (pos, rot) in enumerate((((-.25, .15, 1.75), (75, 0, 40)), ((.25, .15, 2.45), (70, 0, -35)),
                                        ((.25, .15, 1.0), (75, 0, -40)), ((-.25, .15, .45), (70, 0, 35)))):
            lobed_leaf("Hop leaf", pos, [radians(v) for v in rot], .55, leafm[k % 2], lobes=3)
    else:  # the fork's: a sprig with leaves and hanging cones
        rounded_curve("Bine", ((-1.4, 0, 1.3), (-.4, 0, 1.45), (.5, 0, 1.35), (1.4, 0, 1.55)), .045, bine)
        for k, (pos, tilt) in enumerate((((-.75, -.2, .1), -10), ((.1, -.35, -.05), 6), ((.85, -.15, .2), 14))):
            hop_cone(pos, 1.05, .5, radians(tilt), greens, bine)
        for k, (pos, rot) in enumerate((((-1.0, .25, 1.45), (75, 0, 15)), ((.35, .3, 1.4), (70, 0, -10)),
                                        ((1.15, .2, 1.6), (75, 0, -20)))):
            lobed_leaf("Hop leaf", pos, [radians(v) for v in rot], .6, leafm[k % 2], lobes=3)


def egg(location, size, mat, rotation=(0, 0, 0)):
    profile = []
    for k in range(17):
        x = -1 + 2 * k / 16
        profile.append((size * .5 * sqrt(max(0, 1 - x * x)) * (1 - .13 * x), size * .65 * (x + 1)))
    obj = turned("Egg", Vector(location), profile, mat)
    obj.rotation_euler = Euler(rotation)
    return obj


def eggs(variant):
    rng = Random(150)
    shells = [material("Brown eggshell", "c48a5a", .55, "dcae82", 9, bump_strength=.05),
              material("Light eggshell", "cdb592", .6, "dcc8a8", 9, bump_strength=.05),
              material("Speckled eggshell", "b97e50", .55, "d8a67a", 30, bump_strength=.05)]
    if variant == "a":  # in a straw nest
        straw = [material("Straw", "c9a24a", .85, "e8c870", 20), material("Old straw", "a07a3a", .85, "c9a060", 20)]
        for i in range(150):
            a0 = rng.uniform(0, 2 * pi)
            da = rng.uniform(.6, 1.4)
            r = rng.uniform(1.0, 1.45)
            z = rng.uniform(0, .45) * (r - .8)
            pts = [(r * cos(a0 + da * t) + rng.uniform(-.05, .05), r * sin(a0 + da * t) * .9,
                    z + .12 * sin(pi * t)) for t in (0, .5, 1)]
            rounded_curve("Straw", pts, .028, straw[i % 2])
        turned("Nest bed", (0, 0, 0), [(1.3, 0), (1.0, .18), (0, .22)], straw[1])
        base = .22
    else:  # on a wooden plate, as the old icon
        wood = material("Wooden plate", "8a6236", .6, "b88a55", 9)
        turned("Plate", (0, 0, 0), [(0, 0), (1.45, 0), (1.6, .14), (1.5, .17), (1.3, .1), (0, .1)], wood)
        base = .1
    egg((-1.05, .3, base + .5), 1.0, shells[0], (0, radians(90), radians(-12)))
    egg((-.05, .45, base + .5), 1.0, shells[1], (0, radians(90), radians(18)))
    egg((-.7, -.45, base + .52), 1.05, shells[2], (0, radians(90), radians(4)))


# -- animals (Quaternius' CC0 cow and pig), community, deposits, cannon, hygiene, plague, fire ------

MODELS = Path(__file__).resolve().parents[1] / "resource-icons/models"


def patches_material(name, dark, light_tone, scale=1.1):
    """Black and white cattle: large soft-edged patches."""
    mat = material(name, light_tone, .8)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    coords = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 1.0
    links.new(coords.outputs["Object"], noise.inputs["Vector"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = .49
    ramp.color_ramp.elements[0].color = (*rc.linear(dark), 1)
    ramp.color_ramp.elements[1].position = .53
    ramp.color_ramp.elements[1].color = (*rc.linear(light_tone), 1)
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    return mat


def animal(model, mesh_name, palette=None, keep=None, turn=0.0):
    """The model's mesh in its rest pose as a plain object; keep(world point) crops it."""
    bpy.ops.import_scene.gltf(filepath=str(MODELS / model))
    bpy.context.view_layer.update()
    src = bpy.data.objects[mesh_name]
    view = bpy.context.evaluated_depsgraph_get()
    evaluated = src.evaluated_get(view)
    geometry = bpy.data.meshes.new_from_object(evaluated, depsgraph=view)
    geometry.transform(evaluated.matrix_world)
    obj = bpy.data.objects.new("Icon " + mesh_name, geometry)
    bpy.context.collection.objects.link(obj)
    if palette:
        for index, mat in enumerate(palette):
            if index < len(geometry.materials):
                geometry.materials[index] = mat
    for face in geometry.polygons:
        face.use_smooth = True
    for o in list(bpy.context.scene.objects):
        if o is not obj:
            bpy.data.objects.remove(o, do_unlink=True)
    if keep:  # a close-up: rounder than the low-poly herd animal
        obj.modifiers.new("Rounder", "SUBSURF").levels = 1
        bm = bmesh.new()
        bm.from_mesh(geometry)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=.002)  # the model's faces are split for flat shading
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co)], context="VERTS")
        bm.to_mesh(geometry)
        bm.free()
    obj.rotation_euler.z = turn
    return obj


def cow_palette():
    return [patches_material("Black and white hide", "1b1a19", "ece8df"), material("Pale belly", "e4ded2", .8),
            material("Pink muzzle", "c98f86", .6), material("Dark hooves", "2a241f", .7),
            material("Black eye", "0a0a0a", .3), material("Eye white", "d8d8d8", .3), material("Pale horn", "cfc2a0", .5)]


def cattle(variant):
    if variant == "head":  # the fork's: a cow's head and neck
        animal("cow.glb", "Cow", cow_palette(), keep=lambda c: c.y < -2.3 and c.z > 2.0, turn=radians(-35))
    else:
        animal("cow.glb", "Cow", cow_palette(), turn=radians(-62))


def pig_skin():
    skin = material("Pig skin", "c98f84", .62, "e0b0a2", 5, bump_strength=.05)
    b = skin.node_tree.nodes["Principled BSDF"]
    b.inputs["Subsurface Weight"].default_value = .2
    b.inputs["Subsurface Radius"].default_value = (1.0, .35, .25)
    return skin


def blob(name, parts, mat, resolution=.05):
    """One smooth body from metaballs: parts are (centre, radius, (sx, sy, sz)) ellipsoids or
    ("capsule", a, b, radius) segments; turned into a mesh."""
    data = bpy.data.metaballs.new(name)
    data.resolution = resolution
    data.render_resolution = resolution
    data.threshold = .15
    for p in parts:
        if p[0] == "capsule":
            a, b, radius = Vector(p[1]), Vector(p[2]), p[3]
            e = data.elements.new(type="CAPSULE")
            e.co = (a + b) / 2
            e.radius = radius
            e.size_x = (b - a).length / 2
            e.rotation = (b - a).to_track_quat("X", "Z")
        else:
            centre, radius, size = p
            e = data.elements.new(type="ELLIPSOID")
            e.co = centre
            e.radius = radius
            e.size_x, e.size_y, e.size_z = size
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    data.materials.append(mat)
    bpy.context.view_layer.update()
    view = bpy.context.evaluated_depsgraph_get()
    mesh = bpy.data.meshes.new_from_object(obj.evaluated_get(view), depsgraph=view)
    bpy.data.objects.remove(obj, do_unlink=True)
    out = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(out)
    for poly in mesh.polygons:
        poly.use_smooth = True
    return out


def pig_parts(head_down=0.0):
    """A farm pig facing -X: long barrel body, short legs, a wedge head ending in the snout."""
    d = head_down
    parts = [((0, 0, 1.0), 1.0, (1.35, .62, .6)),           # body
             ((.75, 0, 1.0), .8, (.75, .66, .66)),           # ham
             ((-.75, 0, 1.0), .8, (.7, .62, .64)),           # shoulders
             ((0, 0, .72), .8, (1.1, .5, .35)),              # belly
             ((-1.35, 0, 1.0 - .3 * d), .75, (.55, .48, .5)),         # jowls and skull
             ((-1.75, 0, .9 - .45 * d), .6, (.5, .34, .36)),         # face
             ((-2.08, 0, .82 - .6 * d), .5, (.3, .26, .26))]         # snout root
    for x, y in ((-.85, -.3), (-.85, .3), (.85, -.32), (.85, .32)):
        parts.append(("capsule", (x, y, .95), (x + .03, y, .12), .2))
    return parts


def pig_details(skin, head_down=0.0, offset=Vector((0, 0, 0))):
    d = head_down
    o = Vector(offset)
    snout = material("Pig snout", "c07a72", .5, "d8958a", 8)
    nostril = material("Pig nostril", "3a1c18", .6)
    eye = material("Pig eye", "120c0a", .25)
    hoof = material("Pig hoof", "4a3a32", .6)
    tip = o + Vector((-2.27, 0, .82 - .6 * d))
    sn = turned("Snout disc", tip, [(.0, 0), (.2, 0), (.2, .07), (0, .07)], snout)
    sn.rotation_euler = (0, radians(-90 + 25 * d), 0)
    for y in (-.07, .07):
        scale_mesh("Nostril", nostril, tip + Vector((-.06, y, 0)), (.03, .035, .055), (0, 0, 0))
    for y in (-.25, .25):
        scale_mesh("Eye", eye, o + Vector((-1.68, y, 1.08 - .45 * d)), (.045, .04, .05), (0, 0, 0))
    ear = material("Pig ear", "c98f84", .6, "e0b0a2", 6)
    ear.node_tree.nodes["Principled BSDF"].inputs["Subsurface Weight"].default_value = .4
    for side in (-1, 1):  # big ears hanging forward over the eyes
        leaf("Ear", o + Vector((-1.35, side * .28, 1.32 - .3 * d)), (-.8, side * .35, .15 - .4 * d), .62, .3, ear,
             curl=-.45, fold=.2, thickness=.025)
    for x, y in ((-.85, -.3), (-.85, .3), (.85, -.32), (.85, .32)):
        turned("Hoof", o + Vector((x + .03, y, 0)), [(.17, 0), (.18, .1), (0, .14)], hoof)
    rounded_curve("Tail", [o + Vector(v) for v in ((1.5, 0, 1.25), (1.66, .06, 1.33), (1.72, -.05, 1.47),
                                                   (1.62, -.08, 1.52), (1.6, .02, 1.42))], .035, skin)


UH_PIGSTY = Path(__file__).resolve().parents[3] / "unknown-horizons/external/uh-gfx/pioneer-static/pigsty.blend"


def uh_pig(pose, armature, skin, keep=None, turn=0.0):
    """The fork's own pig (pigsty.blend, a blendswap pig under CC BY 3.0) in one of its poses,
    as a plain mesh scaled up to icon size; keep(point) crops it."""
    with bpy.data.libraries.load(str(UH_PIGSTY)) as (src, dst):
        dst.objects = [pose, armature]
    for o in dst.objects:
        bpy.context.collection.objects.link(o)
    bpy.context.view_layer.update()
    view = bpy.context.evaluated_depsgraph_get()
    src_obj = bpy.data.objects[pose]
    evaluated = src_obj.evaluated_get(view)
    geometry = bpy.data.meshes.new_from_object(evaluated, depsgraph=view)
    geometry.transform(evaluated.matrix_world)
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    bm = bmesh.new()
    bm.from_mesh(geometry)
    centre = sum((v.co for v in bm.verts), Vector()) / len(bm.verts)
    size = max(max(v.co[i] for v in bm.verts) - min(v.co[i] for v in bm.verts) for i in range(3))
    bmesh.ops.translate(bm, verts=bm.verts, vec=-centre)
    bmesh.ops.scale(bm, verts=bm.verts, vec=(4 / size,) * 3)
    if keep:
        bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co)], context="VERTS")
    bm.to_mesh(geometry)
    bm.free()
    geometry.materials.clear()
    geometry.materials.append(skin)
    for poly in geometry.polygons:
        poly.use_smooth = True
        poly.material_index = 0
    obj = bpy.data.objects.new("Pig", geometry)
    bpy.context.collection.objects.link(obj)
    obj.rotation_euler.z = turn
    return obj


def pigs(variant):
    skin = pig_skin()
    if variant == "head":
        uh_pig("pig1", "pigartamture", skin, keep=lambda c: c.x > 1.0 and c.y > -.85, turn=radians(205))
    elif variant.startswith("head3"):  # head3<turn>_<z>: the sleeping pig's head, its leg cut off below z
        turn, z0 = variant[5:].split("_")
        uh_pig("pig1", "pigartamture", skin, keep=lambda c: c.x > .9 and (c.y > -.85 or c.z > float(z0)),
               turn=radians(int(turn)))
    elif variant.startswith("pose:"):  # pose:<object>:<armature>:<turn>[:head]: another pig of the blend
        # (the walking pig "pig2" holds both ears up; in "pig1" the far ear lies flat)
        _, pose, arm, turn, *head = variant.split(":")
        uh_pig(pose, arm, skin, keep=(lambda c: c.x > .9) if head else None, turn=radians(int(turn)))
    else:  # grazing, as the fork's icon
        uh_pig("pig_eating", "pigartamture4_eating", skin)


def market_stall(variant):
    wood = material("Stall timber", "7a5532", .75, "a37a4e", 8, bump_strength=.25)
    planks = material("Counter planks", "8f6a40", .7, "b88d5c", 6, bump_strength=.2)
    canvas = material("Striped canvas", "f0ece0", .85)
    nodes, links = canvas.node_tree.nodes, canvas.node_tree.links
    coords = nodes.new("ShaderNodeTexCoord")
    stripes = nodes.new("ShaderNodeTexWave")
    stripes.wave_type = "BANDS"
    stripes.bands_direction = "X"
    stripes.wave_profile = "SAW"
    stripes.inputs["Scale"].default_value = 3.0
    links.new(coords.outputs["Object"], stripes.inputs["Vector"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    ramp.color_ramp.elements[0].color = (*rc.linear("2f6db5"), 1)
    ramp.color_ramp.elements[1].position = .5
    ramp.color_ramp.elements[1].color = (*rc.linear("f2efe6"), 1)
    links.new(stripes.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])

    def box(name, centre, half, mat, bevel=.03):
        bpy.ops.mesh.primitive_cube_add(location=centre)
        b = bpy.context.active_object
        b.name = name
        b.scale = half
        b.data.materials.append(mat)
        rc.soft_edges(b, bevel)
        return b

    for x in (-1.25, 1.25):
        for y in (-.55, .55):
            box("Post", (x, y, .95), (.06, .06, .95), wood, .015)
    box("Counter", (0, -.55, .55), (1.3, .25, .08), planks)
    box("Counter front", (0, -.78, .3), (1.3, .03, .3), planks)
    # the awning: a sloping striped roof with a scalloped front
    verts, faces = [], []
    n = 24
    for i in range(n + 1):
        x = -1.45 + 2.9 * i / n
        verts += [(x, .75, 2.05), (x, -.95, 1.7), (x, -1.0, 1.52 - .07 * abs(sin(pi * i / 3)))]
    for i in range(n):
        a = 3 * i
        faces += [(a, a + 3, a + 4, a + 1), (a + 1, a + 4, a + 5, a + 2)]
    awning = mesh_object("Awning", verts, faces, canvas, smooth=False, thickness=.03)
    awning.data.materials.append(material("Blue canvas", "2f6db5", .85))
    for k, poly in enumerate(awning.data.polygons):
        poly.material_index = (k // 2 // 3) % 2  # stripes three segments wide
    produce = [material("Cabbage", "5f8f3a", .7, "8fbf5a", 10), material("Apples", "b8321f", .35, "d8562f", 9),
               material("Carrots", "d8761f", .5)]
    rng = Random(19)
    for k, x in enumerate((-.8, 0, .8)):
        box("Crate", (x, -.45, .78), (.34, .2, .14), wood, .02)
        for i in range(9):
            scale_mesh("Produce", produce[k], (x + rng.uniform(-.25, .25), -.45 + rng.uniform(-.13, .13), .95),
                       (.1, .1, .09), (0, 0, 0))
    turned("Barrel", (1.75, -.6, 0), [(.32, 0), (.38, .3), (.40, .5), (.38, .7), (.32, 1.0), (.0, 1.0)], wood)
    if variant == "b":
        box("Sack crate", (-1.8, -.75, .2), (.3, .3, .2), wood, .02)


def clay_deposit(variant):
    rng = Random(20)
    grass = material("Meadow", "4f7a2c", .9, "7aa24a", 12, bump_strength=.4)
    clay = material("Wet clay", "8a4a2a", .35, "b06a40", 8, bump_strength=.3)
    dry = material("Dry clay", "a8693f", .85, "c98a5a", 10, bump_strength=.5)
    water = material("Puddle", "4f5a5a", .05)
    count = 72
    verts = [(0, 0, 0)]
    for k in range(count):
        a = 2 * pi * k / count
        r = 1.9 * (1 + .08 * sin(3 * a + 1) + .05 * sin(7 * a))
        verts.append((r * cos(a), r * sin(a) * .85, 0))
    mesh_object("Grass patch", verts, [(0, k + 1, (k + 1) % count + 1) for k in range(count)], grass, thickness=.12)
    pit = turned("Clay pit", (0, 0, -.02), [(1.35, .03), (1.15, .0), (.8, -.05), (0, -.06)], clay,
                 rim_variation=lambda a, h: .0)
    pit.scale = (1, .8, 1)
    turned("Puddle", (-.35, -.1, -.03), [(.4, .0), (0, .0)], water).scale = (1.3, .7, 1)
    for i in range(6):  # dug lumps on the rim
        a = rng.uniform(0, 2 * pi)
        rock("Clay lump", (1.3 * cos(a), 1.05 * sin(a), .06), rng.uniform(.14, .24), dry, rng, flat=.55)
    if variant == "b":  # a spade stuck in the clay
        handle = material("Spade handle", "8a6a40", .7)
        iron = material("Spade iron", "5a5a5a", .4)
        iron.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .7
        rounded_curve("Spade handle", ((.55, .15, .1), (.75, .3, 1.5)), .045, handle)
        bpy.ops.mesh.primitive_cube_add(location=(.53, .14, .05))
        b = bpy.context.active_object
        b.scale = (.18, .02, .22)
        b.rotation_euler = (radians(-8), radians(8), radians(30))
        b.data.materials.append(iron)


def rock(name, centre, size, mat, rng, flat=.7):
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=size, location=centre)
    o = bpy.context.active_object
    o.name = name
    for v in o.data.vertices:
        v.co *= 1 + rng.uniform(-.22, .18)
        v.co.z *= flat
    o.data.materials.append(mat)
    o.rotation_euler = (0, 0, rng.uniform(0, pi))
    rc.soft_edges(o, size * .04)
    return o


def stone_deposit(variant):
    rng = Random(51)
    grass = material("Meadow", "4f7a2c", .9, "7aa24a", 12, bump_strength=.4)
    stones = [material("Grey limestone", "77746d", .85, "a29d93", 7, bump_strength=.6),
              material("Dark limestone", "5a5853", .85, "85817a", 7, bump_strength=.6)]
    count = 72
    verts = [(0, 0, 0)]
    for k in range(count):
        a = 2 * pi * k / count
        r = 1.9 * (1 + .08 * sin(3 * a + 2) + .05 * sin(5 * a))
        verts.append((r * cos(a), r * sin(a) * .85, 0))
    mesh_object("Grass patch", verts, [(0, k + 1, (k + 1) % count + 1) for k in range(count)], grass, thickness=.12)
    for k, (x, y, sz) in enumerate(((-.3, .2, .95), (.6, .35, .7), (.35, -.45, .6), (-.85, -.35, .5), (-.95, .55, .45))):
        rock("Rock", (x, y, sz * .35), sz, stones[k % 2], rng)
    if variant == "b":
        for i in range(10):
            a = rng.uniform(0, 2 * pi)
            rock("Chip", (1.35 * cos(a), 1.1 * sin(a), .05), .12, stones[i % 2], rng)


def cannon(variant):
    oak = material("Gun carriage oak", "6a4426", .75, "8f6238", 7, bump_strength=.3)
    iron = material("Cast iron", "2c2d2f", .45, "4a4c4f", 14, bump_strength=.1)
    iron.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .8
    barrel = turned("Barrel", (0, 0, 0), [(.0, -.15), (.2, -.12), (.33, 0), (.36, .1), (.33, .25), (.3, 1.3), (.27, 2.2),
                                         (.3, 2.3), (.3, 2.4), (.22, 2.4), (.2, 2.2), (0, 2.2)], iron)
    barrel.rotation_euler = (radians(-84), 0, 0)
    barrel.location = (0, .7, .95)
    rounded_curve("Trunnion", ((-.45, .55, .95), (.45, .55, .95)), .07, iron)
    for x in (-.32, .32):  # the carriage cheeks, stepped like the fork's
        verts = [(x, 1.2, .25), (x, -.6, .25), (x, -.6, .75), (x, .2, .75), (x, .2, .95), (x, 1.0, 1.05), (x, 1.2, .8)]
        faces = [tuple(range(len(verts)))]
        o = mesh_object("Cheek", verts, faces, oak, smooth=False, thickness=.14)
    for y in (.95, -.35):
        for x in (-.55, .55):
            w = turned("Wheel", (0, 0, 0), [(.0, -.08), (.38, -.08), (.4, 0), (.38, .08), (0, .08)], oak)
            w.rotation_euler = (0, radians(90), 0)
            w.location = (x, y, .4)
            hub = turned("Hub", (0, 0, 0), [(.1, -.12), (.1, .12)], iron)
            hub.rotation_euler = (0, radians(90), 0)
            hub.location = (x, y, .4)
    if variant == "b":  # with cannonballs
        for i, (x, y) in enumerate(((.95, -.75), (.95, -1.15), (.95, -.95))):
            scale_mesh("Cannonball", iron, (x, y, .18 + (.2 if i == 2 else 0)), (.18,) * 3, (0, 0, 0))


def hygiene(variant):
    rng = Random(96)
    if variant == "a":  # a wooden tub with water, soap and a brush
        staves = material("Tub staves", "8a6238", .7, "b08455", 6, bump_strength=.3)
        hoops = material("Iron hoops", "3a3a3a", .5)
        water = material("Soapy water", "8fb8c8", .45, "cfe4ec", 9)
        turned("Tub", (0, 0, 0), [(.0, 0), (1.0, 0), (1.15, .75), (1.05, .75), (.92, .12), (0, .12)], staves,
               rim_variation=lambda a, h: .01 * (int(a * 12 / pi) % 2))
        for z in (.15, .6):
            r = 1.0 + .2 * z + .02
            rounded_curve("Hoop", [(r * cos(a), r * sin(a), z) for a in [2 * pi * k / 16 for k in range(16)]], .03, hoops,
                          closed=True)
        scale_mesh("Water", water, (0, 0, .58), (1.06, 1.06, .02), (0, 0, 0))
        for i in range(14):  # foam
            a = rng.uniform(0, 2 * pi)
            r = rng.uniform(.4, .95)
            scale_mesh("Foam", material("Foam", "f4f6f4", .6), (r * cos(a), r * sin(a), .63), (.14, .14, .07), (0, 0, 0))
        soap = material("Soap", "e8dcb0", .4)
        bpy.ops.mesh.primitive_cube_add(location=(1.15, -.95, .1))
        b = bpy.context.active_object
        b.scale = (.3, .2, .1)
        b.rotation_euler = (0, 0, radians(20))
        b.data.materials.append(soap)
        rc.soft_edges(b, .06)
        wood = material("Brush back", "a07a48", .6)
        bpy.ops.mesh.primitive_cube_add(location=(-1.1, -1.0, .12))
        b = bpy.context.active_object
        b.scale = (.45, .18, .08)
        b.rotation_euler = (0, 0, radians(-15))
        b.data.materials.append(wood)
        rc.soft_edges(b, .05)
        bristle = material("Bristles", "d9c9a0", .9)
        for i in range(30):
            x = rng.uniform(-.38, .38)
            y = rng.uniform(-.13, .13)
            c, s_ = cos(radians(-15)), sin(radians(-15))
            scale_mesh("Bristle", bristle, (-1.1 + x * c - y * s_, -1.0 + x * s_ + y * c, .03), (.04, .04, .05), (0, 0, 0))
    else:  # the fork's crate
        wood = material("Crate planks", "6f5030", .75, "9a7448", 5, bump_strength=.35)
        dark = material("Crate frame", "4f3620", .8, "6f5030", 6)
        bpy.ops.mesh.primitive_cube_add(location=(0, 0, .9))
        b = bpy.context.active_object
        b.scale = (.9, .9, .9)
        b.data.materials.append(wood)
        rc.soft_edges(b, .05)
        for sx in (-1, 1):
            for sy in (-1, 1):
                bpy.ops.mesh.primitive_cube_add(location=(sx * .86, sy * .86, .9))
                e = bpy.context.active_object
                e.scale = (.08, .08, .92)
                e.data.materials.append(dark)


UH_SKULL = Path(__file__).resolve().parents[3] / "unknown-horizons/external/uh-gfx/hd-status-icons/skull.glb"


def green_haze(location, radius):
    """A soft green glow facing the camera, brightest in the middle (the fork's plague haze)."""
    haze = bpy.data.materials.new("Plague haze")
    haze.use_nodes = True
    haze.blend_method = "BLEND"
    nodes, links = haze.node_tree.nodes, haze.node_tree.links
    out = nodes["Material Output"]
    nodes.remove(nodes["Principled BSDF"])
    coords = nodes.new("ShaderNodeTexCoord")
    gradient = nodes.new("ShaderNodeTexGradient")
    gradient.gradient_type = "SPHERICAL"
    mapping = nodes.new("ShaderNodeMapping")
    mapping.inputs["Scale"].default_value = (1 / radius,) * 3  # the gradient: 1 in the middle, 0 at the rim
    links.new(coords.outputs["Object"], mapping.inputs["Vector"])
    links.new(mapping.outputs["Vector"], gradient.inputs["Vector"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].color = (0, 0, 0, 1)
    ramp.color_ramp.elements[1].position = .6
    ramp.color_ramp.elements[1].color = (.9, .9, .9, 1)
    links.new(gradient.outputs["Fac"], ramp.inputs["Fac"])
    emit = nodes.new("ShaderNodeEmission")
    emit.inputs["Color"].default_value = (*rc.linear("4f9a3a"), 1)
    emit.inputs["Strength"].default_value = 1.2
    clear = nodes.new("ShaderNodeBsdfTransparent")
    mix = nodes.new("ShaderNodeMixShader")
    links.new(ramp.outputs["Color"], mix.inputs["Fac"])
    links.new(clear.outputs["BSDF"], mix.inputs[1])
    links.new(emit.outputs["Emission"], mix.inputs[2])
    links.new(mix.outputs["Shader"], out.inputs["Surface"])
    bpy.ops.mesh.primitive_circle_add(vertices=48, radius=radius, fill_type="NGON", location=location,
                                      rotation=(radians(90), 0, 0))
    disc = bpy.context.active_object
    disc.data.materials.append(haze)
    return disc


def uh_skull(turn, path=UH_SKULL, upright=True):
    """The skull of the game's plague status icon ("skull003" by Jake K-H, CC BY), joined, centred,
    about 2.6 units high, in bone."""
    bpy.ops.import_scene.gltf(filepath=str(path))
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    bm = bmesh.new()
    view = bpy.context.evaluated_depsgraph_get()
    for o in meshes:
        g = bpy.data.meshes.new_from_object(o.evaluated_get(view), depsgraph=view)
        g.transform(o.matrix_world)
        bm.from_mesh(g)
    for o in list(bpy.context.scene.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    if upright:  # the game's skull lies on its back
        bmesh.ops.rotate(bm, verts=bm.verts, cent=(0, 0, 0), matrix=Euler((radians(-90), 0, 0)).to_matrix())
    lo = [min(v.co[i] for v in bm.verts) for i in range(3)]
    hi = [max(v.co[i] for v in bm.verts) for i in range(3)]
    bmesh.ops.translate(bm, verts=bm.verts, vec=[-(lo[i] + hi[i]) / 2 for i in range(3)])
    bmesh.ops.scale(bm, verts=bm.verts, vec=(2.6 / max(hi[i] - lo[i] for i in range(3)),) * 3)
    geometry = bpy.data.meshes.new("Skull")
    bm.to_mesh(geometry)
    bm.free()
    bone = material("Old bone", "cfc4a8", .55, "efe6cf", 8, bump_strength=.25)
    # the hollows (eye sockets, nose, between the teeth) dark, as on the fork's icon
    nodes, links = bone.node_tree.nodes, bone.node_tree.links
    shader = nodes["Principled BSDF"]
    colour = shader.inputs["Base Color"].links[0].from_socket if shader.inputs["Base Color"].is_linked else None
    occlusion = nodes.new("ShaderNodeAmbientOcclusion")
    occlusion.inputs["Distance"].default_value = .35
    occlusion.samples = 16
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = .35
    ramp.color_ramp.elements[0].color = (*rc.linear("2a2118"), 1)
    ramp.color_ramp.elements[1].position = .85
    ramp.color_ramp.elements[1].color = (1, 1, 1, 1)
    links.new(occlusion.outputs["AO"], ramp.inputs["Fac"])
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix.blend_type = "MULTIPLY"
    mix.inputs["Factor"].default_value = 1.0
    if colour is not None:
        links.new(colour, mix.inputs["A"])
    else:
        mix.inputs["A"].default_value = shader.inputs["Base Color"].default_value
    links.new(ramp.outputs["Color"], mix.inputs["B"])
    links.new(mix.outputs["Result"], shader.inputs["Base Color"])
    geometry.materials.append(bone)
    for poly in geometry.polygons:
        poly.use_smooth = True
    obj = bpy.data.objects.new("Skull", geometry)
    bpy.context.collection.objects.link(obj)
    obj.rotation_euler.z = turn
    return obj


def plague(variant):
    if variant.startswith("uh"):  # uh<turn>[g]: the game's own plague skull, g: in its green haze
        glow = variant.endswith("g")
        uh_skull(radians(int(variant[2:].rstrip("g"))))
        bpy.context.view_layer.update()
        if glow:
            green_haze((0, 1.0, .35), 1.75)
        return
    bone = material("Old bone", "d9d0bc", .6, "efe8d6", 8, bump_strength=.2)
    dark = material("Socket shadow", "1a1612", .9)
    skull = scale_mesh("Cranium", bone, (0, 0, 1.15), (.95, 1.05, .9), (0, 0, 0))
    scale_mesh("Cheeks", bone, (0, -.35, .6), (.72, .62, .55), (0, 0, 0))
    scale_mesh("Jaw", bone, (0, -.45, .25), (.52, .45, .3), (0, 0, 0))
    for x in (-.36, .36):
        scale_mesh("Eye socket", dark, (x, -.78, .82), (.25, .14, .23), (radians(10), 0, 0))
    scale_mesh("Nose", dark, (0, -.97, .52), (.09, .06, .14), (0, 0, 0))
    teeth = material("Teeth", "e6dfcc", .5)
    for i in range(6):
        scale_mesh("Tooth", teeth, (-.25 + .1 * i, -.9, .3), (.045, .04, .08), (0, 0, 0))
    if variant == "b":  # the fork's green glow
        glow = bpy.data.materials.new("Pestilent glow")
        glow.use_nodes = True
        g = glow.node_tree.nodes["Principled BSDF"]
        g.inputs["Base Color"].default_value = (*rc.linear("3a8a2a"), 1)
        g.inputs["Emission Color"].default_value = (*rc.linear("5fbf3a"), 1)
        g.inputs["Emission Strength"].default_value = 1.2
        g.inputs["Alpha"].default_value = .45
        bpy.ops.mesh.primitive_uv_sphere_add(segments=32, ring_count=16, location=(0, .6, .9))
        o = bpy.context.active_object
        o.scale = (1.35, .2, 1.35)
        o.data.materials.append(glow)


def fire(variant):
    rng = Random(99)
    logs = bark_material("2a1d12", "5a4028", 8)
    cut = rings_material("Charred face", "3a2a1a", "1a120a", 6)
    for a in (20, 80, 140):
        d = Vector((cos(radians(a)), sin(radians(a)), 0))
        log("Fire log", -d * 1.0 + Vector((0, 0, .18)), d * 1.0 + Vector((0, 0, .35)), .17, logs, cut, rng)
    stone = material("Hearth stone", "6d6b66", .85, "9a968d", 7, bump_strength=.5)
    if variant == "a":
        for k in range(11):
            a = 2 * pi * k / 11
            rock("Hearth stone", (1.25 * cos(a), 1.25 * sin(a), .1), .26, stone, rng)

    def flame_mat(name, core, edge, strength):
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        b = m.node_tree.nodes["Principled BSDF"]
        b.inputs["Base Color"].default_value = (*rc.linear(core), 1)
        b.inputs["Emission Color"].default_value = (*rc.linear(edge), 1)
        b.inputs["Emission Strength"].default_value = strength
        return m

    outer = flame_mat("Outer flame", "e8441a", "ff5a12", 4)
    inner = flame_mat("Inner flame", "ffc23a", "ffd04a", 6)
    for k in range(7):
        a = 2 * pi * k / 7 + rng.uniform(-.2, .2)
        r = .35
        h = rng.uniform(1.4, 2.1)
        lean = rng.uniform(-.15, .15)
        prof = [(.0, 0), (.28, .1), (.3, .35 * h), (.18, .7 * h), (.0, h)]
        f = turned("Flame", (r * cos(a), r * sin(a), .25), prof, outer,
                   rim_variation=lambda an, hh: .05 * sin(3 * an + hh * 4))
        f.rotation_euler = (lean, -lean, 0)
    for k in range(4):
        a = 2 * pi * k / 4 + .4
        f = turned("Core flame", (.15 * cos(a), .15 * sin(a), .25), [(.0, 0), (.2, .1), (.2, .4), (.1, .9), (0, 1.25)],
                   inner)


# -- redone from an earlier set: happiness, sugarcane, stone blocks, grapes ---------------------------

def comedy_mask(variant):
    porcelain = material("Glazed porcelain", "e8e2d6", .25, "f6f2ea", 6, bump_strength=.02)
    gold = material("Gilded rim", "b88a2a", .3, "e0b850", 12)
    gold.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .8
    hole = material("Mask opening", "1a1410", .9)
    ribbon = material("Red ribbon", "9e1b1f", .5, "c43a3a", 10)
    # the face: the front of a flattened egg
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=48, v_segments=24, radius=1.0)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y > .15], context="VERTS")
    for v in bm.verts:
        v.co.x *= .85
        v.co.z *= 1.12 - .12 * (v.co.z < 0)
        v.co.y *= .55
    mesh = bpy.data.meshes.new("Mask")
    bm.to_mesh(mesh)
    bm.free()
    face = bpy.data.objects.new("Mask", mesh)
    bpy.context.collection.objects.link(face)
    mesh.materials.append(porcelain)
    for poly in mesh.polygons:
        poly.use_smooth = True
    face.modifiers.new("Shell", "SOLIDIFY").thickness = .06
    for x in (-.33, .33):  # laughing eyes: upturned crescents
        rounded_curve("Eye", [(x - .17, -.5, .25), (x, -.56, .34), (x + .17, -.5, .25)], .065, hole)
        rounded_curve("Brow", [(x - .2, -.47, .5), (x, -.53, .6), (x + .2, -.47, .52)], .03, gold)
    smile = rounded_curve("Smile", [(-.42, -.45, -.25), (-.2, -.53, -.48), (0, -.55, -.54), (.2, -.53, -.48),
                                    (.42, -.45, -.25)], .09, hole)
    for point, r in zip(smile.bezier_points, (.4, 1.0, 1.2, 1.0, .4)):
        point.radius = r
    scale_mesh("Nose", porcelain, (0, -.56, .02), (.1, .08, .16), (0, 0, 0))
    for x in (-.5, .5):
        scale_mesh("Cheek", porcelain, (x, -.42, -.12), (.2, .1, .16), (0, 0, 0))
    ring = []
    for k in range(40):
        a = 2 * pi * k / 40
        ring.append((.85 * cos(a) * .99, -.07 + .03 * sin(a) ** 2, 1.12 * sin(a) * (.89 if sin(a) < 0 else 1)))
    rounded_curve("Rim", ring, .035, gold, closed=True)
    rounded_curve("Ribbon", [(.82, 0, .1), (1.1, .1, -.1), (1.0, .05, -.6), (1.25, .1, -1.0)], .05, ribbon)
    rounded_curve("Ribbon", [(.82, 0, .1), (1.2, .12, .05), (1.45, .1, -.35)], .05, ribbon)
    face.rotation_euler = (0, radians(-8), 0)


def sugarcane2(variant):
    rng = Random(17)
    cane = material("Ripe cane", "9a9a3a", .5, "c8b85a", 8, bump_strength=.15)
    node = material("Cane node", "6a5a2a", .6)
    leafm = [material("Cane leaf", "4f7f2a", .6, "7aa84a", 12), material("Dry cane leaf", "8a8a4a", .7, "b0a860", 12)]

    def stalk(a, b, radius, segments):
        a, b = Vector(a), Vector(b)
        axis = (b - a)
        length = axis.length
        profile = []
        for k in range(segments):
            z0 = length * k / segments
            seg = length / segments
            profile += [(radius * 1.12, z0), (radius, z0 + .1 * seg), (radius * .95, z0 + .5 * seg), (radius, z0 + .9 * seg)]
        profile += [(radius * 1.1, length), (radius * .6, length + .02), (0, length + .02)]
        o = turned("Cane", a, [(0, 0)] + profile, cane)
        o.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()
        for k in range(1, segments):
            n = turned("Node", a, [(radius * 1.13, length * k / segments - .02), (radius * 1.13, length * k / segments + .02)],
                       node)
            n.rotation_euler = o.rotation_euler
        return b

    tips = [stalk((-1.0, 0, 0), (.9, .1, 2.6), .14, 5), stalk((1.0, .2, 0), (-.8, 0, 2.5), .13, 5),
            stalk((.05, .5, 0), (.15, .3, 2.75), .12, 5)]
    for tip in tips:
        for k in range(4):
            d = Vector((rng.uniform(-1, 1), rng.uniform(-.3, .3), rng.uniform(.2, 1)))
            leaf("Cane leaf", tip, d, rng.uniform(.9, 1.4), .09, leafm[k % 2], curl=-.4, fold=.3)


def stone_blocks2(variant):
    stones = [material("Cut limestone", "a8a090", .85, "cfc8b8", 9, bump_strength=.45),
              material("Grey cut stone", "8f8a80", .85, "bab4a8", 9, bump_strength=.45)]
    for k, (loc, half, rz) in enumerate((((-.62, 0, .32), (.6, .42, .32), 4), ((.62, .05, .32), (.6, .42, .32), -3),
                                         ((0, .02, .97), (.58, .4, .32), 8))):
        bpy.ops.mesh.primitive_cube_add(location=loc)
        b = bpy.context.active_object
        b.scale = half
        b.rotation_euler = (0, 0, radians(rz))
        b.data.materials.append(stones[k % 2])
        rc.soft_edges(b, .05)
    chips = material("Stone chips", "b0a898", .9)
    rng = Random(52)
    for i in range(8):
        rock("Chip", (rng.uniform(-1.1, 1.1), -.75 + rng.uniform(-.1, .1), .03), .08, chips, rng)


def grapes2(variant):
    rng = Random(58)
    stem = material("Grape stalk", "6a5a32", .8)
    leafm = material("Vine leaf", "3a7a2a", .7, "6aa04a", 14, bump_strength=.25)
    grape_cluster((0, 0, 2.0), 1.4, rng)
    rounded_curve("Bunch stalk", ((0, .05, 2.05), (.08, .05, 2.4), (.3, .05, 2.6)), .05, stem)
    lobed_leaf("Vine leaf", (.35, .3, 2.25), (radians(70), radians(10), radians(-30)), .85, leafm, depth=.35)


LIGHT = [((-2.6, -3.4, 4.8), 520, 3.0), ((3.0, -1.5, 2.5), 90, 2.5)]

SETUP = {  # icon: (builder, variant, view direction, fill, vertical offset, lights, ambient)
    "008a": (timber, "a", (.55, -1, .45), .96, 0, [((-2.6, -4.2, 3.4), 560, 3.0), ((3.2, -2.0, 2.0), 90, 2.5)], .30),
    "008b": (timber, "b", (.05, -1, 1.1), .97, 0, [((-3.4, -2.6, 4.6), 600, 3.0)], .30),
    "032a": (tobaccos, "a", (.0, -1, .9), .96, 0, [((-3.0, -3.0, 4.6), 520, 3.0)], .32),
    "032b": (tobaccos, "b", (.0, -1, 1.2), .96, 0, [((-3.0, -3.0, 4.6), 520, 3.0)], .32),
    "043a": (corn, "a", (.0, -1, .75), .96, 0, [((-2.6, -3.4, 4.8), 520, 3.0)], .30),
    "043b": (corn, "b", (.3, -1, .9), .96, 0, [((-2.6, -3.4, 4.8), 520, 3.0)], .30),
    "043c": (corn, "c", (.0, -1, .8), .96, 0, [((-2.6, -3.4, 4.8), 520, 3.0)], .30),
    "090a": (hops, "a", (.0, -1, .35), .95, 0, [((-2.6, -3.4, 4.8), 520, 3.0)], .34),
    "090b": (hops, "b", (.0, -1, .35), .95, 0, [((-2.6, -3.4, 4.8), 520, 3.0)], .34),
    "091a": (beer, "a", (.35, -1, .30), .96, 0, [((-2.6, -3.6, 4.2), 520, 3.0), ((3.0, -1.0, 2.5), 110, 2.4)], .34),
    "091b": (beer, "b", (.35, -1, .30), .96, 0, [((-2.6, -3.6, 4.2), 520, 3.0), ((3.0, -1.0, 2.5), 110, 2.4)], .38),
    "037a": (herbs, "a", (.0, -1, 1.2), .96, 0, LIGHT, .32),
    "038a": (medical_herbs, "a", (.0, -1, 1.0), .96, 0, LIGHT, .32),
    "038b": (medical_herbs, "b", (.0, -1, .7), .96, 0, LIGHT, .32),
    "038d": (medical_herbs, "d", (.0, -1, .7), .96, 0, LIGHT, .32),
    "045a": (spice_plant, "a", (.0, -1, .35), .96, 0, LIGHT, .34),
    "045b": (spice_plant, "b", (.0, -1, .35), .96, 0, LIGHT, .34),
    "046a": (spices, "a", (.0, -1, 1.2), .96, 0, LIGHT, .32),
    "046b": (spices, "b", (.0, -1, 1.2), .96, 0, LIGHT, .32),
    "047a": (condiments, "a", (.0, -1, .8), .96, 0, LIGHT, .32),
    "047b": (condiments, "b", (.0, -1, .9), .96, 0, LIGHT, .32),
    "054a": (cocoa, "a", (.0, -1, .8), .96, 0, LIGHT, .32),
    "057a": (vines, "a", (.0, -1, .3), .96, 0, LIGHT, .34),
    "057b": (vines, "b", (.0, -1, .3), .96, 0, LIGHT, .34),
    "060a": (honeycombs, "a", (.0, -1, 1.4), .96, 0, LIGHT, .34),
    "060b": (honeycombs, "b", (.0, -1, 1.4), .96, 0, LIGHT, .34),
    "089a": (hop_plant, "a", (.0, -1, .3), .96, 0, LIGHT, .34),
    "089b": (hop_plant, "b", (.0, -1, .3), .96, 0, LIGHT, .34),
    "150a": (eggs, "a", (.0, -1, .9), .96, 0, LIGHT, .32),
    "150b": (eggs, "b", (.0, -1, .9), .96, 0, LIGHT, .32),
    "019a": (market_stall, "a", (.35, -1, .55), .96, 0, LIGHT, .34),
    "019b": (market_stall, "b", (.35, -1, .55), .96, 0, LIGHT, .34),
    "020a": (clay_deposit, "a", (.0, -1, 1.3), .96, 0, LIGHT, .32),
    "020b": (clay_deposit, "b", (.0, -1, 1.0), .96, 0, LIGHT, .32),
    "033a": (cattle, "head", (.0, -1, .15), .96, 0, LIGHT, .38),
    "034a": (pigs, "head", (-.8, -1, .2), .96, 0, LIGHT, .38),
    "034q": (pigs, "pose:pig2:pigartamture3_walk:240:x+", (-.3, -1, .3), .96, 0, LIGHT, .38),
    "034h": (pigs, "head3230_0", (-.3, -1, .25), .96, 0, LIGHT, .38),
    "035a": (cattle, "whole", (.0, -1, .2), .96, 0, LIGHT, .38),
    "036a": (pigs, "whole", (-.25, -1, .25), .96, 0, LIGHT, .38),
    "040a": (cannon, "a", (1, -.55, .45), .96, 0, LIGHT, .34),
    "040b": (cannon, "b", (1, -.55, .45), .96, 0, LIGHT, .34),
    "051a": (stone_deposit, "a", (.0, -1, .9), .96, 0, LIGHT, .32),
    "051b": (stone_deposit, "b", (.0, -1, .9), .96, 0, LIGHT, .32),
    "096a": (hygiene, "a", (.0, -1, .9), .96, 0, LIGHT, .34),
    "096b": (hygiene, "b", (.6, -1, .7), .96, 0, LIGHT, .34),
    "098a": (plague, "a", (.15, -1, .15), .96, 0, LIGHT, .36),
    "098b": (plague, "b", (.15, -1, .15), .96, 0, LIGHT, .36),
    "098j": (plague, "uh0g", (.0, -1, -.05), .96, 0, LIGHT, .36),
    "099a": (fire, "a", (.0, -1, .55), .96, 0, LIGHT, .30),
    "099b": (fire, "b", (.0, -1, .55), .96, 0, LIGHT, .30),
    "014a": (comedy_mask, "a", (.15, -1, .1), .96, 0, LIGHT, .36),
    "017a": (sugarcane2, "a", (.0, -1, .25), .96, 0, LIGHT, .34),
    "052a": (stone_blocks2, "a", (.5, -1, .6), .96, 0, LIGHT, .32),
    "058a": (grapes2, "a", (.0, -1, .25), .96, 0, LIGHT, .34),
}


def render(icon, output, size):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    builder, variant, direction, fill, offset, lights, ambient = SETUP[icon]
    builder(variant)
    camera_for(scene, Vector(direction).normalized(), fill, offset)
    for k, (location, energy, size_) in enumerate(lights):
        light(scene, f"Light {k}", location, energy, size_)
    scene.world = bpy.data.worlds.new("Ambient light")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (.78, .78, .78, 1)
    background.inputs["Strength"].default_value = ambient
    scene.view_settings.view_transform = "Standard"
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.cycles.device = "CPU"
    scene.render.resolution_x = scene.render.resolution_y = size
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(output / f"{icon}.png")
    bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--size", type=int, default=64)
    parser.add_argument("--icon", action="append", choices=sorted(SETUP))
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    args.out.mkdir(parents=True, exist_ok=True)
    for icon in args.icon or sorted(SETUP):
        render(icon, args.out.resolve(), args.size)


if __name__ == "__main__":
    main()
