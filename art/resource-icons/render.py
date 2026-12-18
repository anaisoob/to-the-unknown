# SPDX-License-Identifier: GPL-2.0-or-later
"""Render the resource icon set in Blender. See README.md for source credits."""

import argparse
import sys
from functools import partial
from math import cos, pi, radians, sin, sqrt
from pathlib import Path
from random import Random

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
MODELS = HERE / "models"
sys.path.insert(0, str(HERE.parent / "citizen-townhouses"))
from townhouses import lighting  # noqa: E402

SIZE = 64
HEADING = radians(-45)
CAMERA_DIRECTION = Vector((cos(HEADING), sin(HEADING), 1 / sqrt(3))).normalized()


def surface(name, dark, light, stretch, roughness=.76, metallic=0, bump=.09):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*light, 1)
    mat.use_nodes = True
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    coords = nodes.new("ShaderNodeTexCoord")
    scale = nodes.new("ShaderNodeVectorMath")
    scale.operation = "MULTIPLY"
    scale.inputs[1].default_value = stretch
    links.new(coords.outputs["Object"], scale.inputs[0])
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 1
    noise.inputs["Detail"].default_value = 3
    links.new(scale.outputs["Vector"], noise.inputs["Vector"])
    ramp = nodes.new("ShaderNodeValToRGB")
    ramp.color_ramp.elements[0].position = .2
    ramp.color_ramp.elements[0].color = (*dark, 1)
    ramp.color_ramp.elements[1].position = .83
    ramp.color_ramp.elements[1].color = (*light, 1)
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], shader.inputs["Base Color"])
    texture = nodes.new("ShaderNodeBump")
    texture.inputs["Strength"].default_value = bump
    texture.inputs["Distance"].default_value = .045
    links.new(noise.outputs["Fac"], texture.inputs["Height"])
    links.new(texture.outputs["Normal"], shader.inputs["Normal"])
    return mat


def bevel(obj, width, segments=2):
    if width:
        edge = obj.modifiers.new("Soft edges", "BEVEL")
        edge.width = width
        edge.segments = segments
        edge.harden_normals = True
        normal = obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
        normal.keep_sharp = True
    return obj


def box(name, centre, dimensions, mat, angle=0, edge=.025):
    bpy.ops.mesh.primitive_cube_add(size=1, location=centre)
    obj = bpy.context.object
    obj.name = name
    obj.scale = dimensions
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    obj.rotation_euler.z = radians(angle)
    obj.data.materials.append(mat)
    return bevel(obj, edge)


def prism(name, profile, height, mat, edge=.015):
    n = len(profile)
    mesh = bpy.data.meshes.new(name)
    vertices = [(x, y, z) for z in (-height / 2, height / 2) for x, y in profile]
    caps = [tuple(reversed(range(n))), tuple(range(n, 2 * n))]
    walls = [(i, (i + 1) % n, (i + 1) % n + n, i + n) for i in range(n)]
    mesh.from_pydata(vertices, [], caps + walls)
    mesh.update()
    group = bmesh.new()
    group.from_mesh(mesh)
    bmesh.ops.recalc_face_normals(group, faces=list(group.faces))
    group.to_mesh(mesh)
    group.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(mat)
    return bevel(obj, edge)


def boards():
    wood = [
        surface("Dark sawn oak", (.112, .046, .016), (.39, .192, .071), (2, 35, 38), bump=.13),
        surface("Honey oak", (.17, .075, .027), (.53, .306, .123), (2, 33, 37), bump=.12),
        surface("Seasoned oak", (.12, .056, .025), (.44, .237, .099), (2, 36, 36), bump=.12),
    ]
    specs = [
        ((-.40, -.27, .08), (2.39, .44, .16), 103, 14),
        ((.00, .02, .21), (2.70, .51, .18), 113, 24),
        ((.36, .34, .12), (2.47, .46, .18), 124, 17),
    ]
    for (centre, dims, angle, tilt), material in zip(specs, wood):
        board = box("Squared rough-sawn board", centre, dims, material, angle, .024)
        board.rotation_euler.y = radians(-tilt)


def bricks():
    clay = [
        surface("Fired terracotta", (.205, .045, .016), (.56, .172, .058), (20, 20, 22), bump=.16),
        surface("Old red brick", (.17, .038, .016), (.47, .116, .040), (23, 23, 22), bump=.15),
        surface("Copper brick", (.225, .063, .023), (.59, .208, .079), (24, 21, 21), bump=.14),
    ]
    tiers = [
        [(-.59, -.35, -5), (.61, -.34, 3), (-.55, .33, 2), (.57, .34, -4)],
        [(-.47, -.16, 2), (.58, .08, -8)],
        [(0, .08, 12)],
    ]
    for level, tier in enumerate(tiers):
        for index, (x, y, angle) in enumerate(tier):
            box("Kiln brick", (x, y, .16 + level * .335), (1.08, .62, .32),
                clay[(index + level) % len(clay)], angle, .042)


def tools():
    wood = surface("Oiled ash handles", (.106, .039, .015), (.54, .271, .091),
                   (3, 32, 38), roughness=.68)
    dark = surface("Forged hammer steel", (.10, .088, .075), (.39, .38, .34),
                   (29, 34, 30), roughness=.43, metallic=.42)
    forge = surface("Saw steel", (.22, .25, .26), (.61, .65, .64),
                    (50, 15, 49), roughness=.42, metallic=.44)
    teeth = [(x, -.12 + .075 * (i % 2)) for i, x in enumerate(
        [.11 + .105 * j for j in range(13)])]
    blade = prism("Tapered carpenter saw blade", [(0, .30), (1.43, .11), (1.37, -.11), *reversed(teeth), (0, -.16)],
                  .055, forge, .009)
    grip = [
        [(-.68, -.15), (-.49, -.21), (.06, -.15), (.09, -.015), (-.38, -.043)],
        [(-.68, -.15), (-.38, -.043), (-.50, .20), (-.66, .22)],
        [(-.66, .22), (-.50, .20), (-.37, .33), (-.49, .42), (-.62, .35)],
        [(-.49, .42), (-.37, .33), (-.13, .32), (-.03, .15), (.14, .14), (.13, .35)],
    ]
    saw = [blade, *(prism("Saw handle", profile, .15, wood, .032) for profile in grip)]
    for obj in saw:
        obj.location = (-.10, .09, .12)
        obj.rotation_euler.z = radians(112)
    handle = [(-1.07, -.096), (-.95, -.135), (-.70, -.117), (-.32, -.071),
              (.75, -.065), (.82, .061), (-.23, .083), (-.65, .103),
              (-.95, .111), (-1.07, .078)]
    head = [(.59, -.45), (.87, -.45), (.88, -.34), (.83, -.23), (.87, -.09),
            (.95, .07), (.94, .22), (.86, .38), (.73, .49), (.66, .43),
            (.72, .27), (.69, .14), (.59, .08), (.55, -.08), (.58, -.23),
            (.56, -.34)]
    shaft = prism("Shaped ash hammer handle", handle, .15, wood, .039)
    iron = prism("Forged hammer with curved claw", head, .22, dark, .038)
    for obj in (shaft, iron):
        obj.location = (-.06, -.15, .31)
        obj.rotation_euler.z = radians(178)


def source_mesh(filename, name):
    """Keep the original rest mesh in world orientation and remove its scene resources."""
    path = str(MODELS / filename)
    if filename.endswith(".blend"):
        with bpy.data.libraries.load(path, link=False) as (_, loaded):
            loaded.objects = [name]
        original, = loaded.objects
        bpy.context.collection.objects.link(original)
    else:
        bpy.ops.import_scene.gltf(filepath=path)
        original = next(o for o in bpy.context.scene.objects if o.type == "MESH" and o.name == name)
    bpy.context.view_layer.update()
    mesh = original.data.copy()
    mesh.transform(original.matrix_world)
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    return mesh


def normalized(mesh, size):
    axes = list(zip(*(v.co for v in mesh.vertices)))
    bounds = [(min(axis), max(axis)) for axis in axes]
    centre = Vector(tuple((low + high) / 2 for low, high in bounds))
    ratio = size / max(high - low for low, high in bounds)
    mesh.transform(Matrix.Scale(ratio, 4) @ Matrix.Translation(-centre))


def place(mesh, name, centre, angles=(0, 0, 0), scale=(1, 1, 1)):
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = centre
    obj.rotation_euler = tuple(radians(a) for a in angles)
    obj.scale = scale
    return obj


def matte_materials(mesh, roughness):
    for mat in mesh.materials:
        if mat and mat.use_nodes:
            shader = next(n for n in mat.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            shader.inputs["Metallic"].default_value = 0
            shader.inputs["Roughness"].default_value = roughness


def potatoes():
    mesh = source_mesh("potato.glb", "food_ingredient_potato")
    normalized(mesh, 1)
    skin = surface("Earthy yellow potato skin", (.25, .138, .045), (.65, .44, .156),
                   (8, 8, 8), roughness=.85, bump=.14)
    nodes, links = skin.node_tree.nodes, skin.node_tree.links
    shader = nodes["Principled BSDF"]
    eyes = nodes.new("ShaderNodeTexVoronoi")
    eyes.inputs["Scale"].default_value = 7
    links.new(nodes.get("Texture Coordinate").outputs["Object"], eyes.inputs["Vector"])
    mask = nodes.new("ShaderNodeValToRGB")
    mask.color_ramp.elements[0].position = .07
    mask.color_ramp.elements[0].color = (1, 1, 1, 1)
    mask.color_ramp.elements[1].position = .22
    mask.color_ramp.elements[1].color = (0, 0, 0, 1)
    links.new(eyes.outputs["Distance"], mask.inputs["Fac"])
    tinted = nodes.new("ShaderNodeMixRGB")
    tinted.inputs[2].default_value = (.085, .036, .01, 1)
    links.new(mask.outputs["Color"], tinted.inputs[0])
    links.new(shader.inputs["Base Color"].links[0].from_socket, tinted.inputs[1])
    links.new(tinted.outputs["Color"], shader.inputs["Base Color"])
    pits = nodes.new("ShaderNodeBump")
    pits.invert = True
    pits.inputs["Strength"].default_value = .24
    pits.inputs["Distance"].default_value = .045
    links.new(mask.outputs["Color"], pits.inputs["Height"])
    links.new(shader.inputs["Normal"].links[0].from_socket, pits.inputs["Normal"])
    links.new(pits.outputs["Normal"], shader.inputs["Normal"])
    mesh.materials.clear()
    mesh.materials.append(skin)
    for face in mesh.polygons:
        face.use_smooth = True
    layouts = [
        ((-.45, .57, .15), (-11, 48, -22), (.99, .86, 1.08)),
        ((.49, .08, .11), (29, -23, 45), (.95, .93, 1.13)),
        ((-.04, -.52, .12), (41, 28, -8), (1.21, 1.03, 1.00)),
    ]
    for centre, angles, scale in layouts:
        potato = place(mesh, "Potato tuber", centre, angles, scale)
        smooth = potato.modifiers.new("Smoothed tuber", "SUBSURF")
        smooth.levels = 2


def fish():
    mesh = source_mesh("rainbowtrout.blend", "Cylinder")
    normalized(mesh, 2.45)
    mat = bpy.data.materials.new("Rainbow trout skin")
    mat.use_nodes = True
    mat.diffuse_color = (.35, .39, .35, 1)
    nodes, links = mat.node_tree.nodes, mat.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = .55
    tex = nodes.new("ShaderNodeTexImage")
    with bpy.data.libraries.load(str(MODELS / "rainbowtrout.blend")) as (_, loaded):
        loaded.images = ["Rainbow20trout.jpg"]
    tex.image = loaded.images[0]
    links.new(tex.outputs["Color"], shader.inputs["Base Color"])
    mesh.materials.clear()
    mesh.materials.append(mat)
    pair = [
        ((-.49, .43, .12), (15, 0, 80), (1, 1, 1)),
        ((.49, -.41, .09), (19, 0, 238), (.88, .92, .9)),
    ]
    for centre, angles, scale in pair:
        place(mesh, "Rainbow trout", centre, angles, scale)


def cattle():
    mesh = source_mesh("cow.glb", "Cow")
    matte_materials(mesh, .82)
    cut = bmesh.new()
    cut.from_mesh(mesh)
    bmesh.ops.remove_doubles(cut, verts=list(cut.verts), dist=.00004)
    bmesh.ops.delete(cut, geom=[vert for vert in cut.verts if vert.co.z < 1.8], context="VERTS")
    cut_parts = bmesh.ops.bisect_plane(
        cut, geom=[*cut.verts, *cut.edges, *cut.faces], dist=.00001,
        plane_co=(0, -3.11, 3.28), plane_no=(0, 1, .30), clear_outer=True,
    )
    boundary = [edge for edge in cut_parts["geom_cut"]
                if isinstance(edge, bmesh.types.BMEdge) and edge.is_valid and edge.is_boundary]
    if boundary:
        bmesh.ops.holes_fill(cut, edges=boundary)
    cut.to_mesh(mesh)
    cut.free()
    normalized(mesh, 1.85)
    place(mesh, "Cow head and neck", (0, 0, 0), (0, 0, 91))


def finish(name, rgb, roughness=.65, metal=0, grain=35):
    shadow = tuple(channel * .63 for channel in rgb)
    return surface(name, shadow, rgb, (grain,) * 3, roughness, metal)


def vessel(name, profile, centre, material, sides=32, tilt=(0, 0, 0), aspect=1, smooth=True):
    """Turn a radial cross-section around Z. The profile includes any rim and cavity."""
    vertices = [(radius * cos(2 * pi * j / sides), aspect * radius * sin(2 * pi * j / sides), z)
                for radius, z in profile for j in range(sides)]
    faces = [(i * sides + j, i * sides + (j + 1) % sides,
              (i + 1) * sides + (j + 1) % sides, (i + 1) * sides + j)
             for i in range(len(profile) - 1) for j in range(sides)]
    faces.extend((tuple(reversed(range(sides))), tuple(range(len(vertices) - sides, len(vertices)))))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.materials.append(material)
    mesh.update()
    if smooth:
        for face in mesh.polygons:
            face.use_smooth = len(face.vertices) == 4
    return place(mesh, name, centre, tilt)


def rod(name, start, end, radius, material, end_radius=None, sides=16):
    start, end = Vector(start), Vector(end)
    direction = end - start
    piece = vessel(name, [(radius, 0), (radius if end_radius is None else end_radius,
                                         direction.length)], start, material, sides)
    piece.rotation_euler = direction.to_track_quat("Z", "Y").to_euler()
    return piece


def loop(name, path, radius, material, closed=False):
    data = bpy.data.curves.new(name, "CURVE")
    data.dimensions = "3D"
    data.bevel_depth = radius
    data.bevel_resolution = 3
    spline = data.splines.new("BEZIER")
    spline.bezier_points.add(len(path) - 1)
    for point, position in zip(spline.bezier_points, path):
        point.co = position
        point.handle_left_type = point.handle_right_type = "AUTO"
    spline.use_cyclic_u = closed
    data.materials.append(material)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    return obj


def rounded(name, centre, radii, material, angle=0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8, location=centre)
    obj = bpy.context.object
    obj.name = name
    obj.scale = radii
    obj.rotation_euler.z = radians(angle)
    obj.data.materials.append(material)
    for face in obj.data.polygons:
        face.use_smooth = True
    return obj


def scatter(name, material, centre, spread, count, size, seed):
    rng = Random(seed)
    for index in range(count):
        radius = rng.uniform(.10, 1)
        angle = rng.uniform(0, 2 * pi)
        x = centre[0] + spread[0] * radius * cos(angle)
        y = centre[1] + spread[1] * radius * sin(angle)
        z = centre[2] + spread[2] * (1 - radius * radius)
        scale = size * rng.uniform(.62, 1.35)
        rounded(name, (x, y, z), (scale, scale * .72, scale * .71), material, index * 29)


def coins():
    gold = finish("Aged gold", (.70, .49, .15), .36, .58)
    face = finish("Struck gold", (.83, .62, .26), .39, .55)
    for x, y, count in [(-.39, .14, 5), (.31, .23, 3), (.00, -.42, 1), (.58, -.35, 1)]:
        for index in range(count):
            z = index * .085
            vessel("Coin rim", [(.31, z), (.34, z+.02), (.34, z+.072), (.30, z+.089)], (x, y, 0), gold)
        vessel("Stamped face", [(.265, z+.089), (.255, z+.101)], (x, y, 0), face)


def wool_bundle(bale):
    wool = surface("Undyed fleece", (.57, .51, .42), (.89, .84, .74), (62, 62, 62),
                   roughness=.94, bump=.36)
    cord = finish("Hemp cord", (.19, .104, .039), .9)
    if bale:
        box("Packed fleece", (0, 0, .39), (1.34, 1.14, .8), wool, edge=.21)
        for x in (-.43, 0, .43):
            for y in (-.31, .31):
                rounded("Fleece tuft", (x, y, .72), (.29, .33, .22), wool)
        for x in (-.32, .32):
            loop("Bale binding", [(x, -.62, .3), (x, -.55, .75), (x, 0, .89),
                                  (x, .55, .75), (x, .62, .26), (x, 0, .13)], .034, cord, True)
        return
    rounded("Loose fleece", (0, 0, .36), (.55, .5, .47), wool)
    rng = Random(10)
    for index in range(34):
        azimuth = index * 2.4
        vertical = rng.uniform(.0, pi)
        x = .44 * cos(azimuth) * sin(vertical)
        y = .4 * sin(azimuth) * sin(vertical)
        z = .36 + .37 * cos(vertical)
        rounded("Curled fleece", (x, y, z), (.18, .142, .145), wool, index * 37)


def cloth():
    linen = finish("Linen", (.83, .76, .59), .88, grain=60)
    centre = finish("Linen spiral", (.53, .42, .27), .88)
    for x, y, z, angle in [(-.2, -.22, .21, 64), (.17, .15, .44, 71)]:
        direction = Vector((cos(radians(angle)), sin(radians(angle)), 0))
        start = Vector((x, y, z)) - direction * .72
        end = start + direction * 1.44
        rod("Rolled fabric", start, end, .22, linen)
        rod("Fabric core", start - direction * .012, start + direction * .02, .10, centre)
    box("Folded linen edge", (-.14, -.25, .055), (1.44, .53, .065), linen, 64, .024)


def faith():
    wood = finish("Oak", (.28, .154, .065), grain=14)
    box("Upright", (0, 0, .70), (.16, .18, 1.37), wood, edge=.033)
    box("Crossbar", (0, 0, .92), (.88, .18, .14), wood, -23, .024)
    vessel("Foot", [(.32, 0), (.32, .065), (.26, .12), (.21, .18)], (0, 0, 0), wood, 12)


def happiness():
    ivory = finish("Pale glazed mask", (.72, .76, .73), .39, .13)
    shadow = finish("Incised features", (.20, .24, .21))
    mask = prism("Comedy mask", [(-.63, .49), (-.34, .60), (.25, .61), (.61, .49),
                                (.60, .12), (.46, -.28), (.16, -.56), (-.19, -.58),
                                (-.48, -.35), (-.62, .04)], .17, ivory, .07)
    mask.rotation_euler.x = radians(28)
    for x in (-.30, .30):
        rounded("Eye", (x, .21, .21), (.17, .053, .025), shadow, -13 if x < 0 else 13)
    loop("Smile", [(-.32, -.13, .075), (-.16, -.29, .015), (.10, -.31, .005),
                   (.31, -.15, .065)], .058, shadow)


def book():
    cover = finish("Burnished calfskin", (.66, .262, .041), .63)
    page = finish("Cream page edges", (.87, .73, .49), .96, grain=60)
    box("Page block", (0, 0, .23), (1.03, 1.35, .39), page, 18, .072)
    for z in (.037, .435):
        box("Leather cover", (0, 0, z), (1.16, 1.46, .085), cover, 18, .038)
    box("Rounded spine", (-.51, -.16, .235), (.17, 1.43, .43), cover, 18, .080)


def market():
    oak = finish("Stall frame", (.32, .175, .073))
    cream = finish("Canvas stripe", (.83, .80, .64), .9)
    blue = finish("Indigo stripe", (.087, .245, .44), .9)
    for x in (-.65, .65):
        for y in (-.35, .35):
            box("Market post", (x, y, .52), (.09, .09, 1.08 if y > 0 else .89), oak)
    box("Counter", (0, 0, .48), (1.46, .78, .13), oak)
    for index in range(8):
        x = (index - 3.5) * .192
        material = blue if index % 2 == 0 else cream
        strip = box("Awning stripe", (x, 0, .995), (.192, .93, .052), material)
        strip.rotation_euler.x = radians(14)
        box("Hanging valance", (x, -.45, .841), (.192, .055, .105), material)
    box("Produce box", (0, -.47, .09), (.49, .32, .18), oak, 8)
    box("Storage box", (.44, .08, .11), (.32, .32, .22), oak)


def cart():
    wood = finish("Cart boards", (.40, .245, .108))
    tire = finish("Wheel iron", (.14, .14, .127), .58, .38)
    clay = finish("Mined clay", (.48, .43, .29))
    box("Cart floor", (0, 0, .25), (.93, .69, .1), wood, edge=.06)
    for x in (-.46, .46):
        box("Cart end", (x, 0, .40), (.11, .72, .31), wood)
    for y in (-.35, .35):
        box("Cart side", (0, y, .42), (1., .11, .32), wood)
        rod("Wheel", (.03, y * 1.40, .24), (.03, y * 1.67, .24), .255, tire)
        rod("Hub", (.03, y * 1.68, .24), (.03, y * 1.75, .24), .108, wood)
        rod("Draw shaft", (.28, y * .82, .25), (1.05, y * .82, .22), .052, wood)
    scatter("Clay load", clay, (0, 0, .49), (.36, .29, .1), 13, .14, 21)


def bottles(mugs=False):
    green = finish("Bottle glass", (.10, .31, .10), .29, .21)
    blue = finish("Cobalt glass", (.115, .085, .47), .33, .16)
    pewter = finish("Old pewter", (.24, .19, .104), .39, .53)
    if mugs:
        mug_at((-.43, .05, 0), pewter)
    else:
        vessel("Green bottle", [(.24, 0), (.27, .08), (.27, .92), (.23, 1.12),
                                 (.10, 1.29), (.085, 1.53), (.119, 1.55), (.119, 1.64),
                                 (.077, 1.64), (.074, 1.51)], (-.43, .05, 0), green)
    for x, y in [(.25, .34), (.47, -.25)]:
        vessel("Blue stem glass", [(.21, 0), (.20, .035), (.053, .065), (.042, .30),
                                  (.12, .33), (.20, .41), (.24, .52), (.20, .52),
                                  (.16, .44), (.09, .39)], (x, y, 0), blue)


def mug_at(centre, material, foam=False):
    x, y, z = centre
    vessel("Tankard body", [(.35, 0), (.37, .06), (.31, .79), (.34, .84), (.30, .90),
                            (.26, .89), (.24, .76), (.27, .12), (.06, .12)], centre, material)
    loop("Tankard handle", [(x+.23, y, z+.73), (x+.53, y, z+.70), (x+.55, y, z+.35),
                            (x+.28, y, z+.23)], .06, material)
    if foam:
        cream = finish("Ale foam", (.94, .88, .68), .93, grain=52)
        rounded("Foam crown", (x, y, z+.87), (.31, .31, .095), cream)
        for dx, dy in [(-.18, -.07), (.17, -.08), (.08, .18), (-.06, .12)]:
            rounded("Foam bubble", (x+dx, y+dy, z+.927), (.14, .13, .079), cream)


def sack(material, centre=(0, 0, 0)):
    vessel("Gathered sack", [(.40, 0), (.48, .14), (.50, .40), (.44, .68), (.27, .83),
                            (.20, .90), (.24, 1.00), (.19, 1.02), (.15, .91)],
           centre, material, sides=14, aspect=.79)


def powders(kind):
    colors = {"sugar": [(.77, .35, .094)], "spice": [(.14, .40, .087), (.65, .121, .036)]}
    for index, rgb in enumerate(colors[kind]):
        material = finish(f"{kind.title()} granules", rgb, .95, grain=62)
        x = (index - .5) * .68 if kind == "spice" else 0
        y = (index - .5) * -.43
        scatter("Grain pile", material, (x, y, .026), (.55, .39, .235), 68, .067, 47+index)
        rounded("Pile body", (x, y, .045), (.43, .32, .20), material)


def salt():
    wood = surface("Barrel oak", (.17, .085, .03), (.43, .265, .112), (28, 27, 4))
    hoop = finish("Barrel hoops", (.12, .108, .096), .49, .37)
    white = finish("Salt crystals", (.93, .88, .73), .96)
    vessel("Oak barrel", [(.36, 0), (.42, .08), (.48, .47), (.43, .90), (.39, .98),
                         (.33, .98), (.33, .90)], (-.25, .13, 0), wood, 16, smooth=False)
    for z, radius in [(.17, .449), (.70, .467)]:
        vessel("Barrel hoop", [(radius, z), (radius, z+.071)], (-.25, .13, 0), hoop, 16)
    rounded("Salt in barrel", (-.25, .13, .92), (.35, .35, .11), white)
    scatter("Spilled salt", white, (.35, -.28, .055), (.24, .22, .17), 18, .095, 29)


def cigar():
    leaf = surface("Rolled tobacco", (.14, .038, .009), (.43, .15, .036), (14, 15, 2))
    ember = finish("Glowing ember", (.88, .233, .046), .87)
    ash = finish("Ash", (.26, .25, .23), .95)
    rod("Cigar", (-.68, .23, .17), (.58, -.23, .27), .165, leaf, .143)
    rod("Ash tip", (.53, -.215, .265), (.65, -.26, .28), .132, ash, .121)
    rod("Ember", (.65, -.26, .28), (.67, -.27, .28), .101, ember)
    loop("Thin smoke curl", [(.64, -.26, .32), (.49, -.21, .55), (.65, -.15, .73),
                             (.62, -.08, .93)], .034, ash)


def smelting():
    iron = finish("Unpolished iron", (.25, .27, .29), .52, .47)
    for x, y, z in [(-.35, -.30, .09), (.055, -.12, .09), (.47, .06, .09), (.05, .01, .264)]:
        box("Cast iron bar", (x, y, z), (.97, .265, .16), iron, 124, .056)


def pickaxe(centre, yaw, wood, iron, hammer=False):
    angle = radians(yaw)
    x, y, z = centre
    handle = box("Tool handle", centre, (1.16, .12, .105), wood, yaw, .043)
    head_centre = (x + .48*cos(angle), y + .48*sin(angle), z+.03)
    if hammer:
        return handle, box("Sledge head", head_centre, (.23, .56, .22), iron, yaw, .037)
    head = prism("Pick head", [(-.13, -.48), (-.04, -.44), (.10, -.14), (.13, .20),
                              (-.03, .44), (-.12, .46), (-.05, .14), (-.06, -.19)], .14, iron)
    head.location = head_centre
    head.rotation_euler.z = angle
    return handle, head


def cannon():
    oak = finish("Dark oak carriage", (.31, .145, .054))
    iron = finish("Cast barrel iron", (.17, .16, .143), .38, .57)
    for y in (-.30, .30):
        box("Carriage stock", (-.13, y, .26), (1.39, .20, .40), oak, edge=.064)
        rod("Carriage wheel", (0, y * 1.08, .23), (0, y * 1.44, .23), .267, oak, sides=14)
        rod("Wheel hub", (0, y * 1.44, .23), (0, y * 1.60, .23), .083, iron)
    vessel("Dark barrel and hollow muzzle", [(.25, 0), (.27, .09), (.205, .27),
           (.18, 1.10), (.218, 1.23), (.212, 1.32), (.121, 1.32), (.102, 1.12),
           (.07, .96)], (-.71, 0, .55), iron, tilt=(0, 78, 0))


def sword():
    steel = finish("Polished blade", (.64, .70, .74), .26, .50)
    fuller = finish("Blade ridge", (.40, .47, .51), .28, .48)
    leather = finish("Dark leather", (.112, .059, .023), .86)
    bronze = finish("Crossguard and pommel", (.65, .40, .11), .4, .49)
    yaw = 114
    for name, profile, depth, material in [
        ("Blade", [(-1.22, 0), (-.88, -.12), (.68, -.15), (.73, .15), (-.88, .12)], .09, steel),
        ("Raised fuller", [(-1.12, 0), (.70, -.048), (.70, .049)], .13, fuller),
    ]:
        piece = prism(name, profile, depth, material)
        piece.rotation_euler.z = radians(yaw)
    direction = Vector((cos(radians(yaw)), sin(radians(yaw)), 0))
    box("Guard", direction*.72, (.13, .7, .125), bronze, yaw, .041)
    rod("Leather grip", direction*.77, direction*1.14, .092, leather)
    rounded("Pommel", direction*1.18, (.13, .13, .12), bronze)


def flour():
    cloth = surface("Sack cloth", (.39, .25, .126), (.73, .55, .32), (57, 57, 55))
    tan = finish("Hemp tie", (.25, .14, .062))
    white = finish("Flour", (.91, .86, .73), .94)
    sack(cloth, (-.13, .05, 0))
    vessel("Sack tie", [(.184, .89), (.184, .928)], (-.13, .05, 0), tan, aspect=.79)
    scatter("Flour spill", white, (.26, -.28, .06), (.23, .19, .075), 12, .08, 12)


def cake():
    cream = finish("Ivory frosting", (.91, .81, .61), .84)
    filling = finish("Baked sponge", (.55, .249, .077), .82)
    berry = finish("Berry glaze", (.51, .036, .081), .33)
    vessel("Frosted base", [(.55, 0), (.63, .07), (.63, .22), (.55, .31)], (0, 0, 0), cream)
    vessel("Sponge layers", [(.45, .24), (.45, .59), (.39, .65)], (0, 0, 0), filling)
    vessel("Glazed top", [(.46, .49), (.45, .60), (.38, .665), (.24, .675)], (0, 0, 0), berry)
    for angle in range(0, 360, 60):
        a = radians(angle)
        rounded("Frosting bead", (.49*cos(a), .49*sin(a), .34), (.095, .095, .075), cream)
    rounded("Iced centre", (0, 0, .71), (.17, .17, .075), cream)
    rounded("Berry on top", (0, 0, .77), (.075, .075, .064), berry)


def candles():
    wax = finish("Vermilion wax", (.74, .16, .038), .51)
    gold = finish("Brass tray", (.81, .50, .105), .35, .53)
    yellow = finish("Flame", (1.0, .56, .027), .36)
    shader = yellow.node_tree.nodes["Principled BSDF"]
    shader.inputs["Emission Color"].default_value = (1, .34, .017, 1)
    shader.inputs["Emission Strength"].default_value = .7
    vessel("Candle saucer", [(.45, 0), (.62, .04), (.72, .14), (.70, .19),
                            (.61, .115), (.30, .1)], (0, 0, 0), gold, aspect=.73)
    for x, y, height, radius in [(-.19, .14, .98, .184), (.25, -.1, .61, .17)]:
        vessel("Melted wax", [(radius, .11), (radius, height-.06), (radius*.88, height),
                             (.073, height-.04)], (x, y, 0), wax)
        loop("Wax drip", [(x+radius, y, height-.09), (x+radius, y-.03, height-.21),
                           (x+radius*.98, y-.05, height-.33)], .035, wax)
        vessel("Candle flame", [(.04, height+.025), (.092, height+.075),
                                (.065, height+.16), (.006, height+.265)], (x, y, 0), yellow, 12)


def hives():
    straw = surface("Woven straw", (.35, .19, .045), (.71, .46, .15), (22, 22, 26), bump=.19)
    entrance = finish("Hive opening", (.113, .056, .019))
    for x, y, scale in [(-.32, -.11, .81), (.32, .20, 1.11)]:
        profile = [(radius*scale, z*scale) for radius, z in
                   [(.39, 0), (.42, .06), (.40, .115), (.44, .18), (.41, .22),
                    (.43, .28), (.39, .33), (.40, .39), (.35, .44), (.34, .51),
                    (.29, .55), (.25, .61), (.18, .68), (.07, .71)]]
        vessel("Coiled straw skep", profile, (x, y, 0), straw)
        rounded("Entrance", (x+.24*scale, y-.32*scale, .16*scale), (.108, .039, .083), entrance, 36)


def honeycomb():
    amber = finish("Amber wax wall", (.91, .51, .043), .53)
    honey = finish("Honey-filled cell", (.98, .66, .084), .41, .08)
    for x, y, z in [(-.37, .06, .075), (.32, .37, .07), (.23, -.36, .04)]:
        vessel("Hexagonal wax rim", [(.43, 0), (.44, .15), (.43, .19), (.32, .19),
                                    (.30, .055)], (x, y, z), amber, 6, smooth=False)
        vessel("Honey", [(.315, .064), (.313, .106)], (x, y, z), honey, 6, smooth=False)


def crate():
    board = surface("Weathered boards", (.096, .052, .025), (.36, .238, .129), (3, 45, 34))
    frame = surface("Crate struts", (.17, .093, .044), (.44, .30, .161), (3, 38, 42))
    for x in (-.44, .44):
        for index in range(4):
            y = (index - 1.5) * .215
            box("Side slat", (x, y, .38), (.09, .205, .73), board)
    for y in (-.44, .44):
        for index in range(4):
            x = (index - 1.5) * .215
            box("End slat", (x, y, .38), (.205, .09, .73), board)
    for z in (.064, .71):
        for x in (-.434, .434):
            box("Side brace", (x, 0, z), (.141, .96, .13), frame)
        for y in (-.434, .434):
            box("End brace", (0, y, z), (.96, .141, .13), frame)
    for index in range(4):
        box("Crate lid", (0, (index - 1.5)*.216, .724), (.84, .207, .1), board)


def model_mesh(filename, width=1.0, material=None, soften=False, part=None):
    """Combine the visible GLB meshes in rest pose and normalize their extents."""
    existing = set(bpy.data.objects.keys())
    bpy.ops.import_scene.gltf(filepath=str(MODELS / f"{filename}.glb"))
    imported = set(bpy.data.objects.keys()) - existing
    meshes = [obj for obj in bpy.context.selected_objects
              if obj.type == "MESH" and (part is None or obj.name == part)]
    bpy.ops.object.select_all(action="DESELECT")
    for obj in meshes:
        basis = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = basis
        obj.modifiers.clear()
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    original = bpy.context.view_layer.objects.active
    mesh = original.data.copy()
    mesh.transform(original.matrix_world)
    # Rigged GLBs also import unselected custom bone shapes.
    for name in imported:
        obj = bpy.data.objects.get(name)
        if obj:
            bpy.data.objects.remove(obj, do_unlink=True)
    normalized(mesh, width)
    if material:
        mesh.materials.clear()
        mesh.materials.append(material)
        for face in mesh.polygons:
            face.material_index = 0
    if soften:
        for face in mesh.polygons:
            face.use_smooth = True
    return mesh


def model_group(kind, layout, width=1, material=None, soften=False):
    mesh = model_mesh(kind, width, material, soften)
    for centre, angles, scale in layout:
        place(mesh, kind.title(), centre, angles, scale)
    return mesh


def steak():
    model_group("steak", [((0, 0, 0), (0, -9, 15), (1, 1, 1))], 1.65)


def timber():
    model_group("log", [((-.1, .02, .10), (0, 3, 92), (1.3, .85, .85)),
                        ((.46, -.35, 0), (4, -11, 34), (.42, .62, .68))], 1.41)


def pasture():
    soil = finish("Meadow earth", (.29, .20, .09), .91)
    rounded("Earth under the grass", (0, 0, -.26), (.47, .38, .11), soil)
    grass = model_mesh("grass", .83, part="Grass_Large_Extruded")
    for centre, angle, scale in [((-.23, .02, 0), 18, (1, 1, 1)),
                                 ((.19, .13, .04), 145, (.97, .94, 1.08)),
                                 ((.08, -.21, -.02), 80, (.77, .77, .82))]:
        place(grass, "Meadow grass", centre, (0, 0, angle), scale)


def acorns(berries=False):
    acorn = model_mesh("acorn", .66)
    coords = [((-.29, .02, .09), (42, 12, 72), (1, 1, 1)),
              ((.15, .20, .13), (12, -32, 18), (.92, .96, .95)),
              ((.27, -.17, .03), (48, 10, -26), (.86, .86, .94))]
    if berries:
        raspberry = model_mesh("raspberry", .44)
        for index, (x, y) in enumerate([(-.27, -.29), (-.50, -.12), (-.10, -.36)]):
            place(raspberry, "Foraged berry", (x, y, -.01), (0, 0, index * 83))
        coords = coords[:2]
    for coord, angles, scale in coords:
        place(acorn, "Acorn", coord, angles, scale)


def animals(kind, portrait=False):
    if kind == "stag":
        mesh = model_mesh("quaternius-stag", 1.3)
    else:
        mesh = model_mesh(kind, 1)
    if portrait:
        cut = bmesh.new()
        cut.from_mesh(mesh)
        bmesh.ops.remove_doubles(cut, verts=list(cut.verts), dist=.00004)
        bmesh.ops.bisect_plane(cut, geom=[*cut.verts, *cut.edges, *cut.faces], dist=.00002,
                              plane_co=(0, -.27, .045), plane_no=(0, 1, -.30), clear_outer=True)
        bmesh.ops.delete(cut, geom=[vert for vert in cut.verts if vert.co.z < -.13], context="VERTS")
        cut.to_mesh(mesh)
        cut.free()
        normalized(mesh, 1)
    matte_materials(mesh, .82)
    place(mesh, kind.title(), (0, 0, 0), (0, 0, 86 if portrait else 123))


def cane():
    model_group("bamboo", [((-.24, .08, .08), (11, 14, 57), (.84, .83, 1)),
                           ((.26, -.05, -.10), (-18, 19, -80), (.77, .77, .89)),
                           ((.11, .13, -.09), (26, -14, 49), (.73, .75, .88))], 1.36)


def clay_deposit():
    turf = finish("Meadow earth", (.26, .33, .105), .89)
    clay = finish("Exposed clay", (.48, .34, .18), .93, grain=51)
    rounded("Rounded turf patch", (0, 0, 0), (.76, .63, .14), turf)
    rounded("Clay exposure", (.08, -.03, .099), (.45, .34, .075), clay, 24)
    scatter("Clay crumbs", clay, (.14, -.07, .117), (.49, .40, .03), 19, .062, 20)
    grass = model_mesh("grass", .19, part="Grass_Large_Extruded")
    for x, y in [(-.56, .11), (.44, .32), (-.18, -.39), (.38, -.40), (-.33, .36)]:
        place(grass, "Grass on the edge", (x, y, .135))


def rock_pile(kind):
    colors = {"ore": (.35, .19, .12), "deposit": (.29, .28, .24),
              "stone": (.48, .49, .47), "quarry": (.31, .33, .32)}
    rock = finish("Weathered mineral", colors[kind], .94, grain=28)
    mesh = model_mesh("rock", .86, rock)
    if kind in ("ore", "deposit"):
        place(mesh, "Ore-bearing rock", (-.29, -.10, 0), (0, 0, 33), (1, .83, .91))
        place(mesh, "Loose ore", (.19, -.26, -.08), (0, 0, 103), (.61, .8, .61))
        wood = finish("Pick handle", (.47, .24, .082))
        iron = finish("Pick steel", (.36, .39, .40), .44, .52)
        pickaxe((.10, .09, .38), 89 if kind == "ore" else 115, wood, iron, kind == "ore")
        if kind == "ore":
            pickaxe((.03, .17, .32), 178, wood, iron, True)
    elif kind == "stone":
        mortar = finish("Cut gray stone", (.51, .52, .48), .91)
        for xy, z, angle in [((-.26, -.14), .15, -12), ((.28, .22), .18, 12)]:
            box("Dressed block", (*xy, z), (.66, .64, .29), mortar, angle, .09)
        box("Top block", (.02, -.03, .43), (.69, .58, .26), mortar, 21, .078)
    else:
        for x, y, scale in [(-.31, -.11, (.84, .84, .85)), (.26, .20, (.77, .87, .83)),
                            (.11, -.27, (.68, .68, .75))]:
            place(mesh, "Quarry stone", (x, y, .09), (0, 0, x * 190), scale)


def charcoal():
    cloth = finish("Soot-stained burlap", (.24, .20, .122), .96, grain=63)
    sack(cloth, (-.24, .12, 0))
    coal = finish("Charcoal", (.096, .089, .075), .84)
    mesh = model_mesh("coal", .24, coal)
    for x, y, z, yaw in [(-.24, .12, .96, 91), (-.11, .08, .92, 48), (.27, -.21, .13, 47),
                          (.45, -.31, .10, 112), (.56, -.10, .08, 81), (.26, -.39, .08, 11),
                          (.39, -.13, .22, 68), (.51, -.27, .23, -22)]:
        place(mesh, "Charcoal chunk", (x, y, z), (0, 0, yaw))


def leaves(kind):
    color = {"fresh": (.12, .39, .065), "dried": (.31, .26, .081),
             "medicinal": (.125, .42, .15), "remedy": (.125, .42, .15)}[kind]
    vein = finish("Leaf color", color, .86, grain=28)
    layouts = {
        "fresh": [((-.32, .03, -.06), (6, -12, 41), (1, .96, 1)),
                  ((.33, .18, .13), (13, 12, 190), (1.06, 1, 1)),
                  ((.05, -.19, .11), (8, -8, 110), (1.04, .98, 1))],
        "dried": [((-.22, .09, .02), (22, 16, -24), (1.23, .6, .83)),
                  ((.19, -.06, .13), (11, -7, 2), (1.18, .65, .9))],
        "medicinal": [((-.28, .05, .02), (28, 8, 30), (1.05, .74, 1)),
                      ((.23, .12, .09), (14, -18, 116), (1.06, .8, 1))],
        "remedy": [((-.34, .09, .02), (28, 8, 30), (.81, .65, .83)),
                   ((-.09, .26, .09), (14, -18, 116), (.9, .7, .82))],
    }
    model_group("leaf", layouts[kind], .91, vein, True)
    if kind == "remedy":
        tin = finish("Remedy tin", (.58, .61, .56), .58, .37)
        cross = finish("Red cross", (.66, .086, .039))
        box("Tin case", (.34, -.19, .19), (.61, .60, .34), tin, 22, .071)
        box("Red mark vertical", (.34, -.19, .367), (.091, .40, .026), cross, 22)
        box("Red mark horizontal", (.34, -.19, .373), (.36, .092, .026), cross, 22)
    if kind in ("medicinal", "remedy"):
        green = finish("Herb stems", (.36, .48, .15))
        for index in range(3):
            rod("Stem", (-.38, -.19, -.04), (.29, .24 + index * .07, .00), .019, green)


def grain(kind):
    if kind == "wheat":
        gold = finish("Ripe wheat", (.62, .43, .18), .87)
        model_group("wheat", [((-.27, -.07, -.03), (-23, 9, 70), (1, 1, 1)),
                              ((.00, .03, .09), (0, -3, 120), (1, 1, 1)),
                              ((.24, .18, -.03), (20, 7, 160), (.89, .93, .93)),
                              ((.15, -.17, -.04), (13, -19, 110), (.83, .89, .93))], 1.33, gold)
        return
    gold = finish("Maize kernels", (.91, .68, .25), .78)
    mesh = model_mesh("cornseed", .22, soften=True)
    seed_layer = next(index for index, material in enumerate(mesh.materials)
                      if material.name.startswith("mat18"))
    cut = bmesh.new()
    cut.from_mesh(mesh)
    bmesh.ops.delete(cut, geom=[face for face in cut.faces if face.material_index != seed_layer],
                     context="FACES")
    cut.to_mesh(mesh)
    cut.free()
    normalized(mesh, .23)
    mesh.materials.clear()
    mesh.materials.append(gold)
    for face in mesh.polygons:
        face.material_index = 0
    rng = Random(43)
    for _ in range(23):
        angle, radius = rng.uniform(0, 2*pi), rng.uniform(.14, 1)
        place(mesh, "Maize kernel", (.57*radius*cos(angle), .47*radius*sin(angle), .09+.14*(1-radius)),
              (rng.uniform(-20, 20), 0, rng.uniform(-180, 180)))


def peppers(plant):
    pepper = model_mesh("chili", .53 if plant else 1.05)
    if plant:
        foliage = model_mesh("plant", 1.17)
        place(foliage, "Pepper foliage", (-.1, .10, .08), (0, 0, 30))
        layout = [((-.28, -.17, .13), (20, -45, 70)), ((.27, -.19, .20), (-12, 43, 110))]
    else:
        layout = [((-.11, .16, .09), (0, 10, 89)), ((.08, -.17, -.04), (13, -17, 40)),
                  ((.20, .16, .25), (18, 12, 119))]
    for centre, angles in layout:
        place(pepper, "Chili pepper", centre, angles)


def cocoa(ground):
    shell = finish("Cacao pod shell", (.62, .34, .072), .92)
    pod = model_mesh("coconut", 1.0, shell, True)
    place(pod, "Open cacao pod", (-.23, -.28, .12), (0, 0, 26), (1.16, .63, .79))
    flesh = finish("Open pod interior", (.53, .28, .084))
    rounded("Interior of sliced pod", (-.23, -.28, .20), (.41, .18, .035), flesh, 26)
    bean_mat = finish("Cacao beans", (.32, .125, .044), .82)
    beans = model_mesh("bean", .24, bean_mat, True)
    if ground:
        dust = finish("Ground cocoa", (.29, .107, .037), .93, grain=55)
        rounded("Pile of cocoa", (.28, .24, .10), (.51, .39, .26), dust)
        scatter("Cocoa powder", dust, (.28, .24, .055), (.49, .31, .22), 26, .092, 54)
        layout = [(-.43, -.35, .22), (-.28, -.29, .23), (-.13, -.22, .23)]
    else:
        layout = [(-.39, -.34, .23), (-.21, -.27, .23), (-.05, -.20, .23), (.10, .05, .11),
                  (.39, .17, .11), (.22, .34, .10), (-.09, .42, .14), (.46, .42, .12)]
    for index, centre in enumerate(layout):
        rotation = (index * 47 + 28) % 180
        place(beans, "Cocoa bean", centre, (8, 0, rotation), (1.03, .88, .80))


def grape_cluster(on_vine):
    fruit = model_mesh("grapes", 1.2)
    if on_vine:
        stem = finish("Grapevine wood", (.31, .152, .057), .84, grain=27)
        loop("Gnarled vine stem", [(.42, .12, -.46), (.35, .23, -.07), (.29, .16, .37),
                                   (.02, .34, .58), (-.41, .34, .59)], .082, stem)
        model_group("leaf", [((.18, .39, .52), (19, 2, 140), (.81, .90, .82)),
                             ((-.39, .35, .40), (25, -14, 37), (.74, .84, .86))],
                    .62, finish("Vine leaf", (.16, .39, .098)), True)
        place(fruit, "Grapes hanging from vine", (-.27, .02, -.02), (0, 0, 35), (.94, .94, .94))
    else:
        place(fruit, "Grape bunch", (0, 0, 0), (10, 5, 25))


def hops(on_vine):
    pale = finish("Green hop bracts", (.48, .63, .21), .86, grain=38)
    leafy = finish("Hop foliage", (.149, .384, .080), .91)
    mesh = model_mesh("cone", 1, pale)
    if on_vine:
        model_group("leaf", [((-.22, .10, .32), (18, 0, -28), (.8, 1, 1)),
                             ((.29, .25, .37), (20, -18, 147), (.85, .94, 1))],
                    .74, leafy)
        loop("Hop stem", [(-.44, .04, .30), (-.10, .13, .48), (.24, .30, .40),
                          (.46, .20, .31)], .037, leafy)
        place(mesh, "Hanging cone", (-.22, -.04, -.04), (0, -18, 0), (.56, .60, .62))
        place(mesh, "Hanging cone", (.27, .06, -.15), (0, 32, 20), (.67, .69, .66))
    else:
        place(mesh, "Hop cone", (0, 0, 0), (12, -28, 29), (1.04, 1.04, 1.19))


def plague():
    model_group("skull", [((0, 0, 0), (0, 0, 38), (1, 1, 1))], 1.15)
    mist = bpy.data.materials.new("Plague halo")
    mist.use_nodes = True
    nodes, links = mist.node_tree.nodes, mist.node_tree.links
    coords = nodes.new("ShaderNodeTexCoord")
    distance = nodes.new("ShaderNodeVectorMath")
    distance.operation = "DISTANCE"
    distance.inputs[1].default_value = (.5, .5, 0)
    links.new(coords.outputs["UV"], distance.inputs[0])
    fade = nodes.new("ShaderNodeMapRange")
    fade.interpolation_type = "SMOOTHSTEP"
    for key, value in [("From Min", .21), ("From Max", .5), ("To Min", .88), ("To Max", 0)]:
        fade.inputs[key].default_value = value
    links.new(distance.outputs["Value"], fade.inputs["Value"])
    blend = nodes.new("ShaderNodeMixShader")
    tint = nodes.new("ShaderNodeEmission")
    tint.inputs["Color"].default_value = (.11, .27, .10, 1)
    links.new(fade.outputs["Result"], blend.inputs[0])
    links.new(nodes.new("ShaderNodeBsdfTransparent").outputs[0], blend.inputs[1])
    links.new(tint.outputs[0], blend.inputs[2])
    links.new(blend.outputs[0], nodes["Material Output"].inputs["Surface"])
    bpy.ops.mesh.primitive_plane_add(size=1, location=-CAMERA_DIRECTION*.61 + Vector((0, 0, .21)))
    halo = bpy.context.object
    halo.rotation_euler = (-CAMERA_DIRECTION).to_track_quat("Z", "Y").to_euler()
    halo.scale = (1.44, 1.49, 1)
    halo.data.materials.append(mist)


def eggs():
    mesh = model_mesh("egg", .65, finish("Matte ivory shell", (.92, .81, .63), .92), True)
    brown = mesh.copy()
    brown.materials[0] = finish("Matte tan shell", (.70, .53, .34), .92)
    straw = finish("Nest straw", (.59, .40, .16), .91, grain=45)
    vessel("Straw ring", [(.53, 0), (.66, .03), (.68, .16), (.61, .19),
                          (.46, .11), (.29, .06)], (0, 0, -.08), straw, aspect=.76)
    for shell, centre, angles, scale in [(brown, (-.23, -.16, .17), (30, -22, 36), (1, 1, 1)),
                                        (mesh, (.27, .02, .19), (11, 38, -20), (.9, .91, .94)),
                                        (mesh, (-.02, .27, .21), (-27, 21, 0), (.91, .94, .91))]:
        place(shell, "Egg", centre, angles, scale)


def beer():
    mug_at((0, 0, 0), finish("Pewter beer mug", (.28, .29, .25), .47, .39), foam=True)


def fire():
    model_group("bonfire", [((0, 0, -.08), (0, 0, 30), (.86, .86, .86))], 1.2)
    orange = finish("Outer flame", (.97, .28, .024), .42)
    gold = finish("Yellow flame core", (1, .80, .11), .4)
    for material, color, strength in [(orange, (1, .12, .005), .65), (gold, (1, .54, .02), 1.2)]:
        shader = material.node_tree.nodes["Principled BSDF"]
        shader.inputs["Emission Color"].default_value = (*color, 1)
        shader.inputs["Emission Strength"].default_value = strength
    for centre, height, radius, tilt in [((0, .05, -.04), 1.2, .30, (6, -7, 0)),
                                         ((-.22, -.04, -.11), .74, .19, (9, -26, 0)),
                                         ((.24, .14, -.10), .89, .17, (-15, 25, 0))]:
        vessel("Tapered flame", [(radius*.62, 0), (radius, .30*height),
                                 (radius*.59, .66*height), (.018, height)],
               centre, orange, 15, tilt)
    vessel("Bright core", [(.10, 0), (.19, .22), (.105, .52), (.005, .80)],
           (.10, -.16, -.01), gold, 15, (11, -3, 0))


def keep_faces(mesh, keep):
    """Remove unwanted parts from an imported model."""
    cut = bmesh.new()
    cut.from_mesh(mesh)
    bmesh.ops.delete(cut, geom=[face for face in cut.faces if not keep(face)], context="FACES")
    cut.to_mesh(mesh)
    cut.free()


def rematerial(mesh, material):
    mesh.materials.clear()
    mesh.materials.append(material)
    for face in mesh.polygons:
        face.material_index = 0


def selected_materials(mesh, palette):
    for index, original in enumerate(list(mesh.materials)):
        material_name = original.name.split(".")[0]
        if material_name in palette:
            mesh.materials[index] = palette[material_name]


def sheep_fleece():
    mesh = model_mesh("sheep", soften=True)
    white = next(i for i, material in enumerate(mesh.materials) if material.name.startswith("White"))

    def fleece_face(face):
        x, y, z = face.calc_center_median()
        return face.material_index == white and y > -.22 and z > .15 + abs(x)*.22

    keep_faces(mesh, fleece_face)
    cut = bmesh.new()
    cut.from_mesh(mesh)
    bmesh.ops.remove_doubles(cut, verts=list(cut.verts), dist=.0002)
    bmesh.ops.smooth_vert(cut, verts=list(cut.verts), factor=.25,
                          use_axis_x=True, use_axis_y=True, use_axis_z=True)
    cut.to_mesh(mesh)
    cut.free()
    normalized(mesh, 1)
    curl = mesh.copy()
    keep_faces(curl, lambda face: face.calc_center_median().z > -.12)
    normalized(curl, .34)
    for vertex in mesh.vertices:
        x, y, z = vertex.co
        vertex.co = (1.20*x, 1.03*y, .54*z + .043*sin(4*y + 2*x))

    fleece = surface("Cream-white fleece", (.81, .70, .52), (1, .97, .87), (15, 15, 18),
                     roughness=.96, bump=.29)
    nodes, links = fleece.node_tree.nodes, fleece.node_tree.links
    curls = nodes.new("ShaderNodeTexVoronoi")
    curls.feature = "DISTANCE_TO_EDGE"
    curls.inputs["Scale"].default_value = 15
    links.new(nodes.get("Texture Coordinate").outputs["Object"], curls.inputs["Vector"])
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = .46
    bump.inputs["Distance"].default_value = .049
    links.new(curls.outputs["Distance"], bump.inputs["Height"])
    shader = nodes["Principled BSDF"]
    shader.inputs["Emission Color"].default_value = (.94, .80, .60, 1)
    shader.inputs["Emission Strength"].default_value = .22
    links.new(shader.inputs["Normal"].links[0].from_socket, bump.inputs["Normal"])
    links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    rematerial(mesh, fleece)
    rematerial(curl, fleece)
    obj = place(mesh, "Thick sheared fleece", (0, 0, -.05), (7, -6, 14))
    skin = obj.modifiers.new("Fleece thickness", "SOLIDIFY")
    skin.thickness = .09
    rows = [
        (-.35, [(-.31, .06), (-.10, .12), (.13, .12), (.31, .09)]),
        (-.15, [(-.36, .12), (-.15, .20), (.08, .23), (.31, .16)]),
        (.07, [(-.30, .16), (-.09, .27), (.15, .25), (.36, .13)]),
        (.27, [(-.25, .14), (-.04, .20), (.17, .17), (.35, .10)]),
        (.43, [(-.18, .07), (.04, .13), (.23, .09)]),
    ]
    for y, row in rows:
        for i, (x, z) in enumerate(row):
            tuft = place(curl, "Rounded curl from the sheep fleece mesh", (x, y, z-.04),
                         (8 - i*4, 12 - i*7, i*41 + y*144), (1.18, 1.15, 1.65))
            thickness = tuft.modifiers.new("Dense underside of the curl", "SOLIDIFY")
            thickness.thickness = .07


def wound_yarn():
    core = model_mesh("egg", 1.01, soften=True)
    backing = surface("Wool beneath the wraps", (.67, .54, .38), (.94, .84, .64),
                      (31, 31, 32), roughness=.91, bump=.13)
    rematerial(core, backing)
    place(core, "Wool beneath the wraps", (0, 0, .04), (0, 16, 0), (1.15, 1.12, .91))

    cord = model_mesh("cable", soften=True)
    # The source cable doubles back on itself. Retain one side of the U before winding.
    keep_faces(cord, lambda face: face.calc_center_median().x > .018)
    normalized(cord, 1)
    cut = bmesh.new()
    cut.from_mesh(cord)
    bmesh.ops.subdivide_edges(cut, edges=list(cut.edges), cuts=6, use_grid_fill=True)
    cut.to_mesh(cord)
    cut.free()
    ivory = surface("Ivory yarn strand", (.75, .62, .46), (1, .94, .80),
                    (31, 32, 37), roughness=.88, bump=.14)
    beige = surface("Light beige yarn strand", (.61, .47, .31), (.95, .82, .60),
                    (31, 30, 38), roughness=.89, bump=.14)
    rematerial(cord, ivory)

    for degrees, phase, pitch, radius, mat in [
        ((6, 28, -22), .2, .92, .515, ivory),
        ((6, 28, -22), 2.45, .90, .512, beige),
        ((66, -13, 4), 1.45, .52, .548, ivory),
        ((66, -13, 4), 3.65, .49, .545, beige),
    ]:
        winding = cord.copy()
        rematerial(winding, mat)
        for vertex in winding.vertices:
            x, y, z = vertex.co
            angle = (z + .5) * 2 * pi * (3.4 if pitch > .6 else 2.4) + phase
            altitude = z * pitch + y*.51
            ring = radius * sqrt(max(.12, 1 - (altitude/.61)**2)) + x*.42
            vertex.co = (ring*cos(angle), ring*sin(angle), altitude)
        place(winding, "Layer of wound thread", (0, 0, .04), degrees)

    rotation = (-CAMERA_DIRECTION).to_track_quat("-Z", "Y")
    right, up = (rotation @ axis for axis in (Vector((1, 0, 0)), Vector((0, 1, 0))))
    diagonal = (right + .72*up).normalized()
    across = (-.72*right + up).normalized()
    for offset in (-.19, -.105, -.02, .065):
        overlay = cord.copy()
        for vertex in overlay.vertices:
            x, y, z = vertex.co
            span = z*.98
            depth = sqrt(max(.024, .572**2 - span**2 - offset**2))
            vertex.co = (diagonal*span + across*(offset + y*.83 + .11*span**2)
                         + CAMERA_DIRECTION*(depth + x*.48))
        place(overlay, "Diagonal crossover wraps", (0, 0, .04))

    for vertex in cord.vertices:
        x, y, z = vertex.co
        t = z+.5
        along = .18 + .28*t - .097*sin(1.6*pi*t)
        height = -.32 - .28*t + .058*sin(2*pi*t)
        vertex.co = (right*(along + x*.51) + up*(height + y*.45)
                     + CAMERA_DIRECTION*(.37 - .23*t))
    place(cord, "Curled loose end", (0, 0, .04))


def folded_textile():
    mesh = model_mesh("bedroll", 1.24, soften=True)
    blue = surface("Cornflower-blue woven linen", (.17, .39, .60), (.50, .74, .88),
                   (59, 57, 57), roughness=.91, bump=.21)
    edge = surface("Pale blue linen selvage", (.23, .44, .62), (.71, .86, .94),
                   (55, 55, 62), roughness=.92, bump=.14)
    fold = surface("Blue linen folds", (.085, .225, .39), (.34, .57, .76),
                   (54, 57, 57), roughness=.93, bump=.17)
    selected_materials(mesh, {"foliage": blue, "wood": fold, "_defaultMat": blue})
    mesh.materials.append(edge)
    for face in mesh.polygons:
        if abs(face.normal.x) > .71:
            face.material_index = len(mesh.materials) - 1
    place(mesh, "Rolled top of the bolt", (-.06, .105, .365), (0, -12, -9), (1.04, 1.53, 1.00))
    place(mesh, "Turned middle fold", (-.06, -.06, .158), (0, -4, -7), (1.02, 2.00, .40))
    place(mesh, "Broad folded lower length", (.04, -.12, .046), (0, 0, -6), (1.12, 2.24, .33))


def wood_end():
    end = finish("End grain", (.83, .55, .28), .8)
    nodes, links = end.node_tree.nodes, end.node_tree.links
    wave = nodes.new("ShaderNodeTexWave")
    wave.wave_type = "RINGS"
    wave.rings_direction = "X"
    wave.inputs["Scale"].default_value = 11
    wave.inputs["Distortion"].default_value = .88
    wave.inputs["Detail Scale"].default_value = 8
    links.new(nodes.get("Texture Coordinate").outputs["Object"], wave.inputs["Vector"])
    tone = nodes.new("ShaderNodeValToRGB")
    tone.color_ramp.elements[0].position = .12
    tone.color_ramp.elements[0].color = (.32, .15, .056, 1)
    tone.color_ramp.elements[1].position = .47
    tone.color_ramp.elements[1].color = (.83, .57, .29, 1)
    links.new(wave.outputs["Fac"], tone.inputs["Fac"])
    links.new(tone.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    return end


def stacked_timber():
    mesh = model_mesh("log", 1.28)
    bark = surface("Rough walnut bark", (.068, .034, .016), (.33, .176, .068),
                   (7, 42, 44), roughness=.94, bump=.69)
    selected_materials(mesh, {"Wood": bark, "LightWood": wood_end()})
    for centre, angles, scale in [((.13, -.28, .10), (0, -17, -29), (1.04, 1.65, 1.62)),
                                   ((-.09, .29, .09), (0, -15, -22), (1, 1.66, 1.64)),
                                   ((-.03, .03, .46), (8, -18, -28), (.9, 1.50, 1.54))]:
        place(mesh, "Thick cut timber", centre, angles, scale)


def loose_charcoal():
    mesh = model_mesh("rock", 1)
    cut = bmesh.new()
    cut.from_mesh(mesh)
    bmesh.ops.remove_doubles(cut, verts=list(cut.verts), dist=.0002)
    unseen = set(cut.verts)
    islands = []
    while unseen:
        group = [unseen.pop()]
        for vert in group:
            for edge in vert.link_edges:
                neighbour = edge.other_vert(vert)
                if neighbour in unseen:
                    unseen.remove(neighbour)
                    group.append(neighbour)
        islands.append(group)
    main = set(max(islands, key=len))
    bmesh.ops.delete(cut, geom=[vertex for vertex in cut.verts if vertex not in main], context="VERTS")
    cut.to_mesh(mesh)
    cut.free()
    normalized(mesh, .61)
    charred = surface("Matte black charcoal", (.012, .009, .006), (.116, .106, .090),
                      (18, 19, 20), roughness=.94, bump=.31)
    soot = surface("Split charcoal face", (.021, .016, .011), (.173, .16, .139),
                   (14, 32, 38), roughness=.89, bump=.32)
    rematerial(mesh, charred)
    bright = mesh.copy()
    rematerial(bright, soot)
    for index, (centre, angles, scale) in enumerate([
        ((-.35, -.18, .0), (17, -25, 30), (1.04, .86, .77)),
        ((.38, -.12, .02), (12, 13, 135), (.86, .88, .92)),
        ((.04, .34, .0), (20, 33, -25), (1, .95, .89)),
        ((-.21, .22, .26), (-13, -19, 95), (.84, .83, .92)),
        ((.13, -.15, .34), (11, 25, -19), (1.16, 1, .94)),
        ((.41, -.39, -.13), (-17, 15, 98), (.41, .50, .54)),
        ((.02, -.38, -.13), (11, -16, -69), (.54, .52, .47)),
    ]):
        place(bright if index % 3 == 1 else mesh, "Broken charcoal", centre, angles, scale)


def oak_leaf():
    mesh = model_mesh("plant", soften=True)
    keep_faces(mesh, lambda face: min(face.calc_center_median()[:2]) > .004)
    mesh.transform(Matrix.Rotation(radians(45), 4, "Z"))
    normalized(mesh, 1)
    uv = mesh.uv_layers.new(name="Oak leaf scan")
    width = max(v.co.x for v in mesh.vertices) - min(v.co.x for v in mesh.vertices)
    length = max(v.co.y for v in mesh.vertices) - min(v.co.y for v in mesh.vertices)
    for loop in mesh.loops:
        x, y, _ = mesh.vertices[loop.vertex_index].co
        uv.data[loop.index].uv = (.5 + x/(width*.72), .5 + y/(length*.93))
    for vertex in mesh.vertices:
        vertex.co.z *= .39
    material = bpy.data.materials.new("Green oak leaf")
    material.use_nodes = True
    nodes, links = material.node_tree.nodes, material.node_tree.links
    photo = nodes.new("ShaderNodeTexImage")
    photo.image = bpy.data.images.load(str(MODELS / "oak-leaf.png"), check_existing=True)
    photo.extension = "CLIP"
    coords = nodes.new("ShaderNodeUVMap")
    coords.uv_map = uv.name
    links.new(coords.outputs["UV"], photo.inputs["Vector"])
    bright = nodes.new("ShaderNodeHueSaturation")
    bright.inputs["Value"].default_value = 1.65
    bright.inputs["Saturation"].default_value = 1.32
    links.new(photo.outputs["Color"], bright.inputs["Color"])
    shader = nodes["Principled BSDF"]
    shader.inputs["Roughness"].default_value = .63
    links.new(bright.outputs["Color"], shader.inputs["Base Color"])
    links.new(photo.outputs["Alpha"], shader.inputs["Alpha"])
    rematerial(mesh, material)
    view = (-CAMERA_DIRECTION).to_track_quat("-Z", "Y")
    leaf = place(mesh, "Oak leaf", view @ Vector((-.52, -.24, -.25)), scale=(1.03, .94, 1))
    leaf.rotation_euler = (view.to_matrix() @ Matrix.Rotation(radians(142), 3, "Z")).to_euler()


def capped_acorns():
    nut = model_mesh("egg", .77, soften=True)
    husk = surface("Light brown acorn", (.43, .23, .102), (.82, .56, .28),
                   (8, 8, 24), roughness=.52, bump=.13)
    rematerial(nut, husk)
    for vertex in nut.vertices:
        vertex.co.z *= -.95
        vertex.co.x *= .84
        vertex.co.y *= .84

    cap = model_mesh("mushroom", soften=True)
    layer = next(i for i, material in enumerate(cap.materials) if material.name.startswith("LightRed"))
    keep_faces(cap, lambda face: face.material_index == layer)
    normalized(cap, .58)
    rough_cap = surface("Dark scaly acorn cup", (.14, .067, .026), (.38, .225, .105),
                        (20, 20, 19), roughness=.92, bump=.36)
    nodes, links = rough_cap.node_tree.nodes, rough_cap.node_tree.links
    scales = nodes.new("ShaderNodeTexVoronoi")
    scales.feature = "DISTANCE_TO_EDGE"
    scales.inputs["Scale"].default_value = 13
    links.new(nodes.get("Texture Coordinate").outputs["Object"], scales.inputs["Vector"])
    contrast = nodes.new("ShaderNodeValToRGB")
    contrast.color_ramp.elements[0].position = .035
    contrast.color_ramp.elements[0].color = (.088, .037, .017, 1)
    contrast.color_ramp.elements[1].position = .19
    contrast.color_ramp.elements[1].color = (.39, .235, .115, 1)
    links.new(scales.outputs["Distance"], contrast.inputs["Fac"])
    shader = nodes["Principled BSDF"]
    links.new(contrast.outputs["Color"], shader.inputs["Base Color"])
    rematerial(cap, rough_cap)
    for vertex in cap.vertices:
        vertex.co.z = vertex.co.z * .76 + .25
    for centre, angles, scale in [((-.31, -.12, .0), (13, -54, 25), (1.09, 1.09, 1.07)),
                                   ((.19, .23, .15), (30, 39, 17), (1, 1, 1)),
                                   ((.27, -.23, -.05), (-16, 65, -19), (.85, .86, .81))]:
        place(nut, "Acorn nut", centre, angles, scale)
        place(cap, "Acorn cup", centre, angles, scale)
    oak_leaf()


def coffee_plant():
    leaves = model_mesh("plant", .88, soften=True)
    green_a = surface("Glossy coffee leaves", (.025, .097, .019), (.25, .45, .065),
                      (15, 15, 31), roughness=.47, bump=.14)
    green_b = surface("Young coffee leaves", (.044, .145, .022), (.34, .55, .108),
                      (15, 15, 31), roughness=.53, bump=.12)
    rematerial(leaves, green_a)
    young = leaves.copy()
    rematerial(young, green_b)
    for mesh, centre, angles, scale in [
        (leaves, (0, 0, .08), (11, -11, 35), (1.19, 1, 1)),
        (leaves, (-.21, .14, .34), (16, -17, 75), (1, .85, .98)),
        (young, (.15, .04, .58), (9, -15, 27), (.85, .84, .85)),
    ]:
        place(mesh, "Layer of coffee foliage", centre, angles, scale)

    fruit = model_mesh("berry-bush", soften=True)
    berry = next(i for i, material in enumerate(fruit.materials) if material.name.startswith("Berry"))
    keep_faces(fruit, lambda face: face.material_index == berry)
    cut = bmesh.new()
    cut.from_mesh(fruit)
    bmesh.ops.remove_doubles(cut, verts=list(cut.verts), dist=.0001)
    keep = max(cut.verts, key=lambda vertex: vertex.co.z)
    group = {keep}
    pending = [keep]
    for vert in pending:
        for edge in vert.link_edges:
            neighbour = edge.other_vert(vert)
            if neighbour not in group:
                group.add(neighbour)
                pending.append(neighbour)
    bmesh.ops.delete(cut, geom=[vertex for vertex in cut.verts if vertex not in group], context="VERTS")
    cut.to_mesh(fruit)
    cut.free()
    normalized(fruit, .19)
    cherry = finish("Red coffee cherries", (.69, .067, .031), .38)
    rematerial(fruit, cherry)
    for position in [(.21, -.27, .35), (.36, -.20, .32), (.27, -.13, .29),
                     (-.26, -.21, .18), (-.18, -.35, .14), (.20, .07, .56),
                     (.29, -.02, .53)]:
        place(fruit, "Coffee cherry", position, scale=(.94, .94, 1.22))


def basket_eggs():
    basket = model_mesh("bucket", soften=True)
    wood = next(i for i, material in enumerate(basket.materials) if material.name == "Wood"
                or material.name.startswith("Wood."))
    band = next(i for i, material in enumerate(basket.materials) if material.name.startswith("DarkMetal"))
    keep_faces(basket, lambda face: face.material_index in (wood, band))
    normalized(basket, 1.45)
    wicker = surface("Pale straw basket weave", (.56, .32, .112), (.91, .69, .31),
                     (32, 32, 65), roughness=.92, bump=.42)
    hoop = surface("Golden basket trim", (.41, .223, .076), (.82, .57, .235),
                   (39, 42, 48), roughness=.89, bump=.24)
    selected_materials(basket, {"Wood": wicker, "DarkMetal": hoop})
    place(basket, "Shallow basket", (0, 0, -.18), (0, 0, -20), (1.08, .93, .40))

    mesh = model_mesh("egg", .64, soften=True)
    creamy = surface("Light brown eggshell", (.84, .64, .41), (1, .91, .70),
                     (33, 33, 32), roughness=.90, bump=.07)
    toasted = surface("Warm brown eggshell", (.74, .53, .32), (.98, .83, .59),
                      (31, 31, 38), roughness=.90, bump=.075)
    rematerial(mesh, creamy)
    brown = mesh.copy()
    rematerial(brown, toasted)
    for shell, centre, angles, scale in [
        (brown, (-.29, .18, .21), (-20, 22, -19), (1.03, 1.03, 1)),
        (mesh, (.10, .31, .26), (10, -14, 10), (1, 1, 1.04)),
        (brown, (.36, -.09, .16), (39, -25, 18), (.94, .94, 1)),
        (mesh, (-.10, -.23, .15), (33, -24, 33), (1.04, 1.04, 1.06)),
    ]:
        place(shell, "Egg", centre, angles, scale)


REVIEW = {
    "002": sheep_fleece,
    "003": folded_textile,
    "008": stacked_timber,
    "010": wound_yarn,
    "023": loose_charcoal,
    "039": capped_acorns,
    "070": coffee_plant,
    "150": basket_eggs,
}


ICONS = {
    "001": ("Gold", coins),
    "002": ("Raw wool", partial(wool_bundle, True)),
    "003": ("Textile", cloth),
    "004": ("Boards", boards),
    "005": ("Meat", steak),
    "006": ("Tools", tools),
    "007": ("Bricks", bricks),
    "008": ("Timber", timber),
    "009": ("Grass", pasture),
    "010": ("Wool", partial(wool_bundle, False)),
    "011": ("Faith", faith),
    "012": ("Forage", partial(acorns, True)),
    "013": ("Deer", partial(animals, "stag")),
    "014": ("Happiness", happiness),
    "015": ("Potatoes", potatoes),
    "016": ("Education", book),
    "017": ("Sugarcane", cane),
    "018": ("Sugar", partial(powders, "sugar")),
    "019": ("Community", market),
    "020": ("Clay deposit", clay_deposit),
    "021": ("Clay", cart),
    "022": ("Liquor", bottles),
    "023": ("Charcoal", charcoal),
    "024": ("Iron deposit", partial(rock_pile, "deposit")),
    "025": ("Iron ore", partial(rock_pile, "ore")),
    "026": ("Iron ingots", smelting),
    "027": ("Social life", partial(bottles, True)),
    "028": ("Fish", fish),
    "029": ("Salt", salt),
    "030": ("Tobacco plant", partial(leaves, "fresh")),
    "031": ("Tobacco leaves", partial(leaves, "dried")),
    "032": ("Cigar", cigar),
    "033": ("Cattle", cattle),
    "034": ("Pig head", partial(animals, "pig", True)),
    "035": ("Cow", partial(animals, "cow")),
    "036": ("Pig", partial(animals, "pig")),
    "037": ("Herbs", partial(leaves, "medicinal")),
    "038": ("Medical herbs", partial(leaves, "remedy")),
    "039": ("Acorns", acorns),
    "040": ("Cannon", cannon),
    "041": ("Sword", sword),
    "042": ("Wheat", partial(grain, "wheat")),
    "043": ("Corn", partial(grain, "corn")),
    "044": ("Flour", flour),
    "045": ("Spice plant", partial(peppers, True)),
    "046": ("Peppers", partial(peppers, False)),
    "047": ("Spices", partial(powders, "spice")),
    "051": ("Stone deposit", partial(rock_pile, "quarry")),
    "052": ("Stone blocks", partial(rock_pile, "stone")),
    "053": ("Cocoa beans", partial(cocoa, False)),
    "054": ("Ground cocoa", partial(cocoa, True)),
    "055": ("Confectionery", cake),
    "056": ("Candles", candles),
    "057": ("Vine", partial(grape_cluster, True)),
    "058": ("Grapes", partial(grape_cluster, False)),
    "059": ("Beehives", hives),
    "060": ("Honeycomb", honeycomb),
    "089": ("Hop vine", partial(hops, True)),
    "090": ("Hops", partial(hops, False)),
    "091": ("Beer", beer),
    "096": ("Hygiene", crate),
    "098": ("Plague", plague),
    "099": ("Fire", fire),
    "150": ("Eggs", eggs),
    "placeholder": ("Placeholder", crate),
}

def camera_for(scene, fill=.91):
    rotation = (-CAMERA_DIRECTION).to_track_quat("-Z", "Y")
    right, up = (rotation @ axis for axis in (Vector((1, 0, 0)), Vector((0, 1, 0))))
    bpy.context.view_layer.update()
    view = bpy.context.evaluated_depsgraph_get()
    points = []
    for obj in scene.objects:
        if obj.type not in {"MESH", "CURVE"}:
            continue
        model = obj.evaluated_get(view)
        mesh = model.to_mesh()
        points.extend(model.matrix_world @ vertex.co for vertex in mesh.vertices)
        model.to_mesh_clear()
    limits = []
    for axis in (right, up):
        projection = [axis.dot(point) for point in points]
        limits.append((min(projection), max(projection)))
    target = sum((axis * ((low + high) / 2) for axis, (low, high) in zip((right, up), limits)), Vector())
    target += CAMERA_DIRECTION * (sum(p.dot(CAMERA_DIRECTION) for p in points) / len(points))
    lens = bpy.data.cameras.new("Isometric")
    lens.type = "ORTHO"
    width, height = (high - low for low, high in limits)
    aspect = scene.render.resolution_x / scene.render.resolution_y
    lens.ortho_scale = max(width / aspect, height) / fill
    camera = bpy.data.objects.new("Isometric", lens)
    scene.collection.objects.link(camera)
    camera.location = target + CAMERA_DIRECTION * 8
    camera.rotation_euler = rotation.to_euler()
    scene.camera = camera


def review_finish(scene):
    """Apply the same upper-left light and thin contour to each trial render."""
    rotation = scene.camera.rotation_euler.to_quaternion()
    right = rotation @ Vector((1, 0, 0))
    up = rotation @ Vector((0, 1, 0))
    sun = scene.objects["Sun"]
    sun.rotation_euler = (right - up - CAMERA_DIRECTION*.85).to_track_quat("-Z", "Y").to_euler()
    sun.data.energy = 3.2
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .35

    scene.use_nodes = True
    tree = scene.node_tree
    tree.nodes.clear()
    source = tree.nodes.new("CompositorNodeRLayers")
    grow = tree.nodes.new("CompositorNodeDilateErode")
    grow.inputs["Size"].default_value = 1
    tree.links.new(source.outputs["Alpha"], grow.inputs["Mask"])
    soften = tree.nodes.new("CompositorNodeMath")
    soften.operation = "MULTIPLY"
    soften.inputs[1].default_value = .88
    tree.links.new(grow.outputs["Mask"], soften.inputs[0])
    outline = tree.nodes.new("CompositorNodeSetAlpha")
    outline.inputs["Image"].default_value = (.034, .020, .010, 1)
    tree.links.new(soften.outputs[0], outline.inputs["Alpha"])
    composite = tree.nodes.new("CompositorNodeAlphaOver")
    tree.links.new(outline.outputs["Image"], composite.inputs[1])
    tree.links.new(source.outputs["Image"], composite.inputs[2])
    tree.links.new(composite.outputs["Image"], tree.nodes.new("CompositorNodeComposite").inputs["Image"])


def render(icon, builder, output, review=False):
    for obj in list(bpy.context.scene.objects):
        bpy.data.objects.remove(obj, do_unlink=True)
    builder()
    scene = bpy.context.scene
    scene.render.resolution_x = 52 if icon == "098" else SIZE
    scene.render.resolution_y = SIZE
    camera_for(scene, fill=.84 if review else .91)
    lighting(scene)
    scene.world.node_tree.nodes["Background"].inputs["Strength"].default_value = .58
    scene.view_settings.view_transform = "AgX"
    scene.view_settings.look = "AgX - Medium High Contrast"
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.cycles.use_denoising = True
    scene.render.resolution_percentage = 100
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    if review:
        review_finish(scene)
    scene.render.filepath = str(output / f"{icon}@2x.png")
    bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path)
    parser.add_argument("--icon", choices=ICONS, action="append", help="Render selected icons for review.")
    parser.add_argument("--review", action="store_true", help="Render the eight revision candidates.")
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    catalog = REVIEW if args.review else {icon: builder for icon, (_, builder) in ICONS.items()}
    output = args.out or (HERE / "review" if args.review else HERE)
    if args.review and output.resolve() == HERE:
        parser.error("Choose an output directory outside the existing catalog for --review.")
    for icon in args.icon or catalog:
        if icon not in catalog:
            parser.error(f"{icon} is outside the revision trial.")
    output.mkdir(parents=True, exist_ok=True)
    for icon in args.icon or catalog:
        render(icon, catalog[icon], output.resolve(), args.review)


if __name__ == "__main__":
    main()
