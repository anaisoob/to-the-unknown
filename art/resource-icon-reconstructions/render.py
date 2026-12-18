# SPDX-License-Identifier: GPL-2.0-or-later
"""Rebuild legacy resource icons as transparent Blender renders."""

import argparse
import sys
from math import atan2, cos, exp, hypot, pi, radians, sin
from pathlib import Path
from random import Random

import bpy
from mathutils import Quaternion, Vector


def linear(hex_color):
    channels = bytes.fromhex(hex_color)
    return tuple(c / 12.92 if c <= .04045 else ((c + .055) / 1.055) ** 2.4
                 for c in (channel / 255 for channel in channels))


def material(name, color, roughness=.67, alternate=None, scale=12, bump_strength=.18):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color = (*linear(color), 1)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    shader = nodes["Principled BSDF"]
    shader.inputs["Base Color"].default_value = mat.diffuse_color
    shader.inputs["Roughness"].default_value = roughness
    if alternate:
        noise = nodes.new("ShaderNodeTexNoise")
        noise.inputs["Scale"].default_value = scale
        noise.inputs["Detail"].default_value = 2.0
        coords = nodes.new("ShaderNodeTexCoord")
        links.new(coords.outputs["Object"], noise.inputs["Vector"])
        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = .19
        ramp.color_ramp.elements[0].color = (*linear(color), 1)
        ramp.color_ramp.elements[1].position = .83
        ramp.color_ramp.elements[1].color = (*linear(alternate), 1)
        links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], shader.inputs["Base Color"])
        bump = nodes.new("ShaderNodeBump")
        bump.inputs["Strength"].default_value = bump_strength
        bump.inputs["Distance"].default_value = .03
        links.new(noise.outputs["Fac"], bump.inputs["Height"])
        links.new(bump.outputs["Normal"], shader.inputs["Normal"])
    return mat


def soft_edges(obj, width):
    bevel = obj.modifiers.new("Edge wear", "BEVEL")
    bevel.width = width
    bevel.segments = 3
    bevel.affect = "EDGES"
    bevel.harden_normals = True
    normals = obj.modifiers.new("Face normals", "WEIGHTED_NORMAL")
    normals.keep_sharp = True


def textile():
    linen = material("Warm undyed linen", "b6aa80", .88, "f3e8c1", 25, bump_strength=.25)
    thread = material("Linen selvage", "a69976", .84, "ded2aa", 28)
    wood = material("Wooden bolt core", "805134", .84, "b7844f", 17)
    end_grain = material("Exposed end of the wooden core", "9c6a3e", .87, "d1a26a", 26)
    # Cross section of the loose fabric leading into a continuously wound bolt.
    section = [(-1.11 + .105 * i, .023 + .025 * sin(i * .49)) for i in range(13)]
    for step in range(181):
        wound = step / 180
        angle = -pi / 2 + 5.85 * pi * wound
        radius = .467 - .318 * wound
        section.append((.25 + radius * cos(angle), .48 + radius * sin(angle)))
    width_steps = 24
    vertices = []
    for row, (y, z) in enumerate(section):
        for column in range(width_steps + 1):
            u = column / width_steps
            x = 1.36 * (2 * u - 1)
            loose = max(0, 1 - row / 15)
            warp = (.039 * loose + .006) * sin(11 * u + .20 * row)
            tuck = .045 * sin(12 * u + .20 * row) * loose
            vertices.append((x + tuck, y + warp * .48, z + warp))
    stride = width_steps + 1
    faces = [
        (row * stride + column, row * stride + column + 1,
         (row + 1) * stride + column + 1, (row + 1) * stride + column)
        for row in range(len(section) - 1)
        for column in range(width_steps)
    ]
    mesh = bpy.data.meshes.new("Continuous bolt and trailing linen")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    cloth = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(cloth)
    mesh.materials.append(linen)
    mesh.materials.append(thread)
    for face in mesh.polygons:
        face.use_smooth = True
        if face.index % width_steps in (0, width_steps - 1):
            face.material_index = 1
    solidify = cloth.modifiers.new("Linen edge thickness", "SOLIDIFY")
    solidify.thickness = .026
    solidify.material_offset_rim = 1

    bpy.ops.mesh.primitive_cylinder_add(vertices=40, radius=.138, depth=3.47,
                                        location=(.045, .25, .48), rotation=(0, pi / 2, 0))
    rod = bpy.context.object
    rod.name = "Wooden bolt core"
    rod.data.materials.append(wood)
    rod.data.materials.append(end_grain)
    for face in rod.data.polygons:
        if abs(face.normal.z) > .5:
            face.material_index = 1
    soft_edges(rod, .02)


def bricks():
    clay = [
        material("Ochre fired clay", "674321", alternate="ac723c"),
        material("Brown fired clay", "47301b", alternate="7c542e"),
        material("Dark fired end", "161619", alternate="342c25"),
        material("Dark upper crust", "241b13", alternate="493626"),
        material("Upper brick end", "32251a", alternate="52402c"),
    ]
    rows = ((0, (-.655, .655)), (.42, (-.655, .655)), (.49, (0,)))
    for tier, (depth, centres) in enumerate(rows):
        for index, centre in enumerate(centres):
            backset = .14 * index
            bpy.ops.mesh.primitive_cube_add(size=1, location=(centre, depth + backset, .289 + .582 * tier))
            brick = bpy.context.object
            brick.name = f"Fired brick {tier + 1}.{index + 1}"
            brick.dimensions = (1.30, .56, .578)
            bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
            for mat in clay:
                brick.data.materials.append(mat)
            for face in brick.data.polygons:
                if face.normal.z > .5:
                    face.material_index = 3
                elif face.normal.x > .5:
                    face.material_index = 4 if tier == 2 else 2
                else:
                    face.material_index = int((tier, index) in {(0, 0), (1, 1)})
            soft_edges(brick, .027)


def boards():
    wood = [
        material("Dark boards, top grain", "51402e", .87, "8c7257", 9),
        material("Weathered boards, top grain", "604a35", .85, "9a7c5c", 10),
        material("Shadowed wood edges", "2e241a", .89, "5b4938", 11),
        material("Dark sawn end grain", "392d20", .88, "776049", 14),
    ]
    for mat in wood[:2]:
        nodes = mat.node_tree.nodes
        links = mat.node_tree.links
        noise = next(node for node in nodes if node.type == "TEX_NOISE")
        object_coords = noise.inputs["Vector"].links[0].from_socket
        stretch = nodes.new("ShaderNodeVectorMath")
        stretch.operation = "MULTIPLY"
        stretch.inputs[1].default_value = (2.6, .16, 1)
        links.new(object_coords, stretch.inputs[0])
        links.new(stretch.outputs[0], noise.inputs["Vector"])

    # The first board runs across the bottom of the stack. The others lean apart above it.
    for index, (near, far, width, height, z) in enumerate((
        ((11, 23), (28.8, 16.25), .65, .18, .092),
        ((5.5, 28.5), (17.5, 3.8), .96, .22, .30),
        ((16.3, 28.7), (21.5, 8.6), .82, .19, .40),
    )):
        def place(pixel):
            x, y = pixel
            return Vector(((x - 16) / 8, ((16 - y) / 8 - .535 * z) / .845, z))

        a, b = place(near), place(far)
        run = b - a
        length = run.length
        profile = [
            (-width / 2 + .036, -length / 2), (width / 2 - .052, -length / 2 + .014),
            (width / 2, -length / 2 + .052), (width / 2 - .013, length / 2 - .025),
            (width / 2 - .056, length / 2), (-width / 2 + .013, length / 2 - .027),
            (-width / 2, length / 2 - .064), (-width / 2 + .010, -length / 2 + .049),
        ]
        vertices = [(x, y, h) for h in (-height / 2, height / 2) for x, y in profile]
        count = len(profile)
        faces = [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
        for side in range(count):
            following = (side + 1) % count
            faces.append((side, following, following + count, side + count))
        mesh = bpy.data.meshes.new(f"Sawn plank {index + 1}")
        mesh.from_pydata(vertices, [], faces)
        mesh.update()
        board = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.collection.objects.link(board)
        board.location = (a + b) / 2
        board.rotation_euler.z = atan2(-run.x, run.y)
        for mat in wood:
            mesh.materials.append(mat)
        mesh.polygons[0].material_index = 2
        mesh.polygons[1].material_index = int(index == 1)
        for side, face in enumerate(mesh.polygons[2:]):
            face.material_index = 3 if side in (0, 4) else 2
        soft_edges(board, .024)


def book_section(name, section, length, mat, edge, spine=None):
    count = len(section)
    vertices = [(x, y, z * 1.32) for y in (-length / 2, length / 2) for x, z in section]
    faces = [tuple(range(count)), tuple(reversed(range(count, 2 * count)))]
    for index in range(count):
        following = (index + 1) % count
        faces.append((following, index, index + count, following + count))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(mat)
    if spine:
        mesh.materials.append(spine)
        for face in mesh.polygons[4:11]:
            face.material_index = 1
    soft_edges(obj, edge)


def education_book():
    leather = material("Orange calfskin", "b45d08", .63, "d97b14", 10)
    spine = material("Rounded, worn orange spine", "9c4c08", .66, "c77519", 11)
    paper = material("Warm paper edges", "be8e66", .86, "e6bb92", 14)
    nodes = paper.node_tree.nodes
    links = paper.node_tree.links
    page_lines = nodes.new("ShaderNodeTexWave")
    page_lines.bands_direction = "Z"
    page_lines.inputs["Scale"].default_value = 15
    page_lines.inputs["Distortion"].default_value = 1.8
    coords = nodes.new("ShaderNodeTexCoord")
    links.new(coords.outputs["Object"], page_lines.inputs["Vector"])
    shader_color = nodes["Principled BSDF"].inputs["Base Color"]
    mottled_paper = shader_color.links[0].from_socket
    mix = nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = .18
    links.new(mottled_paper, mix.inputs[1])
    links.new(page_lines.outputs["Color"], mix.inputs[2])
    links.new(mix.outputs[0], shader_color)
    book_section("Bound paper block", [
        (-.88, .085), (.85, .074), (.90, .14), (.90, .60),
        (.85, .66), (-.80, .68), (-.98, .58), (-1.015, .27), (-.97, .15),
    ], 2.34, paper, .019)
    book_section("A few lifted pages", [
        (-.80, .654), (-.18, .686), (.36, .777), (.84, .877),
        (.85, .908), (.36, .811), (-.21, .715), (-.80, .687),
    ], 2.31, paper, .011)
    book_section("Continuous leather cover and round spine", [
        (.90, 1.070), (-.71, .74), (-.91, .70), (-1.057, .60),
        (-1.12, .48), (-1.137, .30), (-1.09, .16), (-1.00, .057),
        (-.86, .018), (.94, .018), (.94, .087), (-.84, .087),
        (-.97, .15), (-1.021, .30), (-1.002, .48), (-.92, .58),
        (-.75, .65), (.90, .996),
    ], 2.42, leather, .023, spine)


def iron_ingots():
    metal = [
        material("Mottled cast iron", "55535e", .62, "91909b", 9),
        material("Scale on the ingot slopes", "484651", .71, "82818c", 11),
        material("Rough front of the casting", "555360", .73, "a8a6b0", 8),
    ]
    # Each upper ingot straddles the shoulders of the two below it.
    stack = [
        (-.66, -.05, 0), (0, .03, 0), (.66, -.02, 0),
        (-.33, .10, .297), (.33, .16, .297),
        (0, .24, .594),
    ]
    for index, (x, depth, z) in enumerate(stack):
        front = depth - 2.08
        back = depth + 2.08
        vertices = [
            (x + side * width, y, z + height)
            for side, width, y, height in (
                (-1, .32, front, 0), (1, .32, front, 0),
                (1, .32, back, 0), (-1, .32, back, 0),
                (-1, .25, front + .19, .297), (1, .25, front + .19, .297),
                (1, .25, back - .13, .297), (-1, .25, back - .13, .297),
            )
        ]
        faces = [(3, 2, 1, 0), (0, 1, 5, 4), (1, 2, 6, 5),
                 (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)]
        mesh = bpy.data.meshes.new(f"Iron ingot {index + 1}")
        mesh.from_pydata(vertices, [], faces)
        mesh.update()
        obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.collection.objects.link(obj)
        for mat in metal:
            mesh.materials.append(mat)
        for face, shade in zip(mesh.polygons, (1, 2, 1, 1, 1, 0)):
            face.material_index = shade
        soft_edges(obj, .036)


def turned(name, centre, profile, mat, rim_variation=None):
    """Build a smooth solid of revolution from (radius, height) pairs."""
    count = 64
    angles = [2 * pi * index / count for index in range(count)]
    vertices = []
    for radius, height in profile:
        for angle in angles:
            offset = rim_variation(angle, height) if rim_variation else 0
            vertices.append((radius * cos(angle), radius * sin(angle), height + offset))
    faces = [tuple(reversed(range(count)))]
    for row in range(len(profile) - 1):
        for index in range(count):
            start = row * count
            following = (index + 1) % count
            faces.append((start + index, start + following,
                          start + count + following, start + count + index))
    faces.append(tuple(range(len(vertices) - count, len(vertices))))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = centre
    mesh.materials.append(mat)
    for polygon in mesh.polygons[1:-1]:
        polygon.use_smooth = True
    return obj


def rounded_curve(name, points, radius, mat, *, closed=False):
    curve = bpy.data.curves.new(name, "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = radius
    curve.bevel_resolution = 4
    spline = curve.splines.new("BEZIER")
    spline.bezier_points.add(len(points) - 1)
    spline.use_cyclic_u = closed
    for point, position in zip(spline.bezier_points, points):
        point.co = position
        point.handle_left_type = point.handle_right_type = "AUTO"
    obj = bpy.data.objects.new(name, curve)
    bpy.context.collection.objects.link(obj)
    curve.materials.append(mat)
    return spline


def raw_wool():
    lower = material("Dense grey-brown fleece", "625948", .95, "aba087", 15, bump_strength=.50)
    upper = material("Undyed fleece at the crown", "958870", .94, "dbd1bb", 19, bump_strength=.56)
    pale = material("Cream tips of the fleece", "91836b", .95, "f3e8cc", 13, bump_strength=.60)
    rope = material("Ochre hemp rope", "9a7746", .91, "d6b87e", 27)
    for fleece in (lower, upper, pale):
        shader = fleece.node_tree.nodes["Principled BSDF"]
        shader.inputs["Sheen Weight"].default_value = .28
        shader.inputs["Sheen Roughness"].default_value = .62
    rng = Random(21)
    for level, height in enumerate((0, .48, .96)):
        course = turned("Compressed layer of the wool bale", (0, 0, height),
                        ((.78, 0), (.97, .08), (1.04, .20), (1.01, .37),
                         (.94, .46), (.80, .52)), lower if level < 2 else upper)
        for vertex in course.data.vertices:
            x, y, z = vertex.co
            angle = atan2(y, x)
            square = (abs(cos(angle)) ** 6 + abs(sin(angle)) ** 6) ** (-1 / 6)
            scallop = 1 + .076 * sin(12 * angle + level) + .018 * sin(20 * angle)
            vertex.co = (x * square * scallop, y * square * scallop, z)

    for x, y, z, rx, ry, rz in (
        (-.64, -.58, 1.30, .39, .46, .34), (-.08, -.68, 1.30, .48, .38, .32),
        (.49, -.62, 1.33, .50, .41, .35), (.72, -.14, 1.31, .37, .42, .32),
        (.48, .49, 1.36, .51, .49, .24), (-.01, .70, 1.30, .43, .37, .27),
        (-.62, .45, 1.34, .41, .53, .30), (-.63, -.14, 1.34, .42, .37, .26),
        (-.02, .10, 1.39, .53, .47, .24),
    ):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, location=(x, y, z))
        tuft = bpy.context.object
        tuft.name = "Fold in the top of the fleece"
        tuft.scale = (rx, ry, rz)
        tuft.rotation_euler.z = rng.uniform(-.5, .5)
        for vertex in tuft.data.vertices:
            vx, vy, vz = vertex.co
            fold = sin(8 * vx + 3 * vy) * cos(8 * vy - 3 * vz)
            curl = sin(16 * vy + 5 * vz) * cos(12 * vx + 6 * vz)
            vertex.co *= 1 + .072 * fold + .038 * curl
        tuft.data.materials.append(pale)
        for face in tuft.data.polygons:
            face.use_smooth = True

    for level, (height, width) in enumerate(((.51, 1.015), (1.00, 1.04))):
        path = [(-.67, -width), (0, -width), (.67, -width), (width, -.67),
                (width, 0), (width, .67), (.67, width), (0, width),
                (-.67, width), (-width, .67), (-width, 0), (-width, -.67)]
        tie = [(x, y, height + .028 * sin(index * 2 + level))
               for index, (x, y) in enumerate(path)]
        rounded_curve("Horizontal hemp tie", tie, .036, rope, closed=True)


def meat():
    fat = material("Ivory fat with a pink edge", "d9938e", .57, "fff1df", 15)
    flesh = material("Deep red cut surface", "4d090d", .31, "bd1f1b", 7, bump_strength=.31)
    seam = material("Intramuscular fat", "8a302b", .46, "eaa497", 27)
    nodes = flesh.node_tree.nodes
    links = flesh.node_tree.links
    noise = next(node for node in nodes if node.type == "TEX_NOISE")
    stretch = nodes.new("ShaderNodeVectorMath")
    stretch.operation = "MULTIPLY"
    stretch.inputs[1].default_value = (.86, 2.2, 1)
    links.new(noise.inputs["Vector"].links[0].from_socket, stretch.inputs[0])
    links.new(stretch.outputs[0], noise.inputs["Vector"])
    count = 64
    outline = []
    for step in range(count):
        angle = 2 * pi * step / count
        x = cos(angle)
        irregularity = 1 + .064 * cos(3 * angle) + .033 * sin(5 * angle) + .016 * cos(7 * angle)
        y = sin(angle) * (.94 - .20 * x) - .36 * x
        outline.append((1.46 * x * irregularity, y * irregularity))
    rings = ((.87, -.11), (.98, -.038), (1, .105), (.97, .235), (.91, .29), (.885, .288))
    vertices = []
    for row, (size, height) in enumerate(rings):
        for step, (x, y) in enumerate(outline):
            # The fat is thick on the near side and tapers along the far edge.
            angle = 2 * pi * step / count
            trim = .061 * sin(angle) + .015 * cos(4 * angle) if row >= 4 else 0
            vertices.append((x * (size + trim), y * (size + trim), height))
    faces = [tuple(reversed(range(count)))]
    for row in range(len(rings) - 1):
        start = row * count
        for step in range(count):
            after = (step + 1) % count
            faces.append((start + step, start + after,
                          start + count + after, start + count + step))
    faces.append(tuple(range(len(vertices) - count, len(vertices))))
    mesh = bpy.data.meshes.new("Tapered cut with a narrow fat cap")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(obj)
    mesh.materials.append(fat)
    mesh.materials.append(flesh)
    for face in mesh.polygons[1:-1]:
        face.use_smooth = True
    mesh.polygons[-1].material_index = 1
    mesh.polygons[-1].use_smooth = True

    for width, path in (
        (.045, ((-.91, .51), (-.72, .45), (-.58, .36), (-.43, .29),
                (-.40, .12), (-.25, .02), (-.04, -.04), (.12, -.18), (.23, -.42))),
        (.030, ((-.43, .29), (-.39, .46), (-.30, .61), (-.26, .72))),
        (.028, ((-.40, .12), (-.53, .04), (-.58, -.09), (-.73, -.19), (-.85, -.16))),
        (.033, ((.34, -.52), (.43, -.40), (.54, -.35), (.72, -.35), (.92, -.28))),
        (.017, ((-.97, .03), (-.90, -.09), (-.91, -.24))),
        (.018, ((.31, .26), (.43, .16), (.56, .13), (.65, .04))),
        (.015, ((.64, -.16), (.78, -.18), (.91, -.14))),
    ):
        spline = rounded_curve("Uneven marbling", [(x, y, .283) for x, y in path], width, seam)
        for index, point in enumerate(spline.bezier_points):
            point.radius = .30 if index in (0, len(path) - 1) else (.74, 1.0, .57)[index % 3]


def hand_tools():
    steel = material("Weathered saw steel", "4d4e4e", .46, "9a9c97", 30)
    iron = material("Forged hammer head", "333235", .56, "69686a", 26)
    wood = material("Oiled hardwood", "5a3219", .74, "a17341", 19)
    rivet = material("Dull brass rivets", "796143", .51, "b89764", 31)

    def slab(name, profile, height, mat, origin, angle, edge):
        size = len(profile)
        vertices = [(x, y, z) for z in (-height / 2, height / 2) for x, y in profile]
        faces = [tuple(reversed(range(size))), tuple(range(size, 2 * size))]
        for side in range(size):
            after = (side + 1) % size
            faces.append((side, after, after + size, side + size))
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata(vertices, [], faces)
        mesh.update()
        obj = bpy.data.objects.new(name, mesh)
        bpy.context.collection.objects.link(obj)
        obj.location = origin
        obj.rotation_euler.z = angle
        mesh.materials.append(mat)
        soft_edges(obj, edge)

    saw_origin = Vector((-.69, -.94, .08))
    saw_angle = radians(53)
    saw_pose = Quaternion((0, 0, 1), saw_angle)
    teeth = []
    for tooth in range(12):
        x = .38 + .169 * tooth
        root = -.31 + .073 * x
        teeth.extend(((x, root), (x + .099, root - .103), (x + .119, root)))
    slab("Tapered steel blade with filed teeth",
         [(.08, -.34), *teeth, (2.43, -.15), (2.46, .14), (.12, .29)],
         .068, steel, saw_origin, saw_angle, .012)
    grip = ((.30, -.21), (.17, -.28), (-.36, -.28), (-.47, -.20),
            (-.47, .12), (-.38, .20), (.14, .20), (.29, .11))
    rounded_curve("Open wooden saw handle",
                  [saw_origin + saw_pose @ Vector((x, y, .047)) for x, y in grip],
                  .094, wood, closed=True)
    for y in (-.11, .13):
        bpy.ops.mesh.primitive_cylinder_add(
            vertices=16, radius=.033, depth=.013,
            location=saw_origin + saw_pose @ Vector((.24, y, .136)),
        )
        bpy.context.object.name = "Saw handle rivet"
        bpy.context.object.data.materials.append(rivet)

    hammer_origin = Vector((-.82, .64, .30))
    hammer_angle = radians(-36)
    slab("Shaped hammer shaft", [(-.08, -.071), (.91, -.079), (1.90, -.119),
                                (2.14, -.13), (2.23, -.081), (2.24, .066),
                                (2.15, .108), (1.38, .082), (.63, .064), (-.08, .069)],
         .141, wood, hammer_origin, hammer_angle, .048)
    slab("Hammer head with round peen and broad face",
         [(-.64, -.079), (-.62, -.174), (-.45, -.22), (-.28, -.176), (-.12, -.136),
          (.23, -.128), (.33, -.205), (.48, -.20), (.50, .20), (.33, .20),
          (.23, .128), (-.14, .148), (-.40, .175), (-.56, .123), (-.64, .054)],
         .244, iron, hammer_origin, hammer_angle + pi / 2, .049)


def meadow_grass():
    turf = material("Moist earth below the grass", "3e3623", .97, "716348", 22, bump_strength=.52)
    greens = [
        material("Shaded grass", "263413", .90, "52682a", 12),
        material("Meadow grass", "3e541d", .87, "748c3c", 14),
        material("Sunlit blade tips", "576b25", .84, "9eae61", 17),
        material("Dry grass mixed with new growth", "72632d", .91, "a99c58", 18),
    ]
    sod = turned("Broken edge of the turf", (0, 0, -.09),
                 ((.67, .0), (.97, .04), (1.12, .11), (.90, .20), (.70, .225)), turf)
    for vertex in sod.data.vertices:
        x, y, z = vertex.co
        angle = atan2(y, x)
        edge = 1 + .088 * sin(7 * angle) + .065 * cos(11 * angle)
        vertex.co = (.93 * x * edge, .74 * y * edge, .73 * z + .019 * sin(4 * x + 5 * y))

    rng = Random(31)
    vertices, faces, shades = [], [], []
    for x, y, size, blades in (
        (-.53, -.27, .78, 11), (-.56, .38, 1.03, 13), (-.11, .43, 1.32, 15),
        (.52, .26, 1.17, 13), (.59, -.29, .93, 10), (.08, -.37, 1.08, 14),
        (-.05, .02, 1.20, 14),
    ):
        for blade in range(blades):
            angle = 2 * pi * blade / blades + rng.uniform(-.38, .38)
            dx, dy = cos(angle), sin(angle)
            base_x, base_y = x + .12 * dx, y + .12 * dy
            height, lean = size * rng.uniform(.68, 1.26), rng.uniform(.17, .58)
            width = rng.uniform(.047, .092)
            shade = rng.choices((0, 1, 2, 3), (3, 8, 4, 1))[0]
            start = len(vertices)
            for step in range(7):
                t = step / 6
                bend = lean * t ** 1.6
                z = .056 + height * (t - .23 * t ** 3)
                edge = width * (.32 + .68 * sin(pi * t)) * max(.025, 1 - t ** 3)
                cx, cy = base_x + dx * bend, base_y + dy * bend
                vertices.extend(((cx - dy * edge, cy + dx * edge, z),
                                 (cx + .022 * dx * (1 - t), cy + .022 * dy * (1 - t), z),
                                 (cx + dy * edge, cy - dx * edge, z)))
            for step in range(6):
                offset = start + step * 3
                faces.extend(((offset, offset + 1, offset + 4, offset + 3),
                              (offset + 1, offset + 2, offset + 5, offset + 4)))
                shades.extend((shade, shade))
    grass = bpy.data.meshes.new("Folded grass blades")
    grass.from_pydata(vertices, [], faces)
    grass.update()
    obj = bpy.data.objects.new(grass.name, grass)
    bpy.context.collection.objects.link(obj)
    for mat in greens:
        grass.materials.append(mat)
    for polygon, shade in zip(grass.polygons, shades):
        polygon.material_index = shade
        polygon.use_smooth = True


def wool_yarn():
    core = material("Wool visible beneath the windings", "635849", .95, "95856c", 26)
    yarn = [
        material("Undyed ivory yarn", "a99b80", .95, "e9e1d2", 28, bump_strength=.49),
        material("Lighter windings", "c4b8a1", .93, "f3ece0", 25, bump_strength=.47),
        material("Warm grey windings", "948574", .94, "c4b9a2", 29, bump_strength=.45),
    ]
    for mat in yarn:
        shader = mat.node_tree.nodes["Principled BSDF"]
        shader.inputs["Sheen Weight"].default_value = .25
        shader.inputs["Sheen Roughness"].default_value = .64

    centre = Vector((-.14, .03, .17))
    bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, location=centre)
    ball = bpy.context.object
    ball.name = "Wound yarn core"
    ball.scale = (.84, .75, .79)
    ball.data.materials.append(core)
    for face in ball.data.polygons:
        face.use_smooth = True

    curve = bpy.data.curves.new("Cross-wound wool strands", "CURVE")
    curve.dimensions = "3D"
    curve.bevel_depth = .041
    curve.bevel_resolution = 3
    for mat in yarn:
        curve.materials.append(mat)
    for axis, tilt, radius, count in (
        ((1, 0, 0), 16, .95, 17), ((0, 1, 0), 57, .98, 15),
        ((0, 1, 0), 101, 1.025, 9),
    ):
        orientation = Quaternion(axis, radians(tilt))
        for strand in range(count):
            step = 2 * strand / (count - 1) - 1
            altitude = step * (.85 if count > 10 else .34)
            latitude = (1 - altitude * altitude) ** .5
            spline = curve.splines.new("POLY")
            spline.points.add(95)
            spline.use_cyclic_u = True
            spline.material_index = (strand * 5 + count) % len(yarn)
            for index, point in enumerate(spline.points):
                turn = 2 * pi * index / len(spline.points)
                wave = .017 * sin(2 * turn + strand * .8)
                x, y, z = orientation @ Vector((
                    latitude * cos(turn), latitude * sin(turn), altitude + wave,
                ))
                pos = centre + Vector((.85 * x, .79 * y, .86 * z)) * radius
                point.co = (*pos, 1)
                point.radius = 1 + .11 * sin(5 * turn + strand)
    wraps = bpy.data.objects.new(curve.name, curve)
    bpy.context.collection.objects.link(wraps)
    tail = rounded_curve("Loose end of the wool",
                         ((.30, -.45, -.34), (.36, -.55, -.57), (.44, -.62, -.73),
                          (.63, -.65, -.81), (.70, -.68, -.94), (.90, -.67, -1.02)),
                         .035, yarn[0])
    tail.bezier_points[-1].radius = .61


def faith_cross():
    timber = material("Weathered grey oak", "3e3426", .85, "79674c", 20, bump_strength=.38)
    bar = material("Worn oak crossbar", "524431", .84, "8c7855", 21, bump_strength=.33)
    plinth = material("Rounded weathered stone footing", "494034", .89, "85745d", 21)
    peg = material("Exposed end of the oak pin", "67523a", .80, "9e865d", 22)
    for name, position, dimensions, bevel, mat in (
        ("Oak upright", (0, 0, 1.082), (.267, .238, 1.91), .047, timber),
        ("Oak crossbar", (0, -.048, 1.47), (1.32, .225, .249), .044, bar),
    ):
        bpy.ops.mesh.primitive_cube_add(size=1, location=position)
        obj = bpy.context.object
        obj.name = name
        obj.dimensions = dimensions
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        obj.data.materials.append(mat)
        soft_edges(obj, bevel)
    bpy.ops.mesh.primitive_cylinder_add(vertices=16, radius=.047, depth=.021,
                                        location=(0, -.168, 1.47), rotation=(pi / 2, 0, 0))
    bpy.context.object.name = "Crossbar joinery pin"
    bpy.context.object.data.materials.append(peg)
    turned("Low round footing", (0, 0, 0),
           ((.312, 0), (.388, .041), (.400, .097), (.365, .158), (.277, .210), (.196, .224)),
           plinth, lambda angle, height: .010 * sin(5 * angle) * (height / .224))


def forage():
    nut = material("Brown hazelnut shell", "4d2b17", .66, "936237", 16, bump_strength=.39)
    scar = material("Rough basal scar of the hazelnut", "8d6a45", .86, "bd9665", 26)
    kernel = material("Pale exposed hazelnut kernel", "bc9e6d", .74, "f1deb3", 19)
    berry = [
        material("Dark raspberry drupelets", "420611", .45, "991830", 25),
        material("Ripe raspberry drupelets", "740b23", .43, "cb2541", 23),
    ]
    leaf = material("Forest leaf", "234514", .79, "53762b", 21)
    leaf_vein = material("Fine olive veins", "47692a", .89, "739149", 22)
    for location, pitch, tilt, size, opened in (
        ((-.57, .15, .16), -12, -38, .94, False),
        ((-.09, .43, .22), 24, 13, 1.10, True),
        ((.59, -.62, .32), -113, -23, .95, False),
    ):
        profile = [(.24, .045), (.30, .08), (.36, .22), (.39, .39), (.355, .54)]
        if opened:
            profile.extend(((.319, .68), (.284, .685), (.250, .55), (.052, .54)))
        else:
            profile.extend(((.28, .68), (.18, .786), (.052, .856), (.021, .876)))

        def chipped_lip(angle, height):
            return (height - .55) * (.30 * sin(3 * angle) + .13 * sin(11 * angle))

        shell = turned("Opened hazelnut" if opened else "Whole hazelnut", location, profile, nut,
                       chipped_lip if opened else None)
        rotation = Quaternion((0, 1, 0), radians(tilt)) @ Quaternion((1, 0, 0), radians(pitch))
        shell.scale = (size, size * .92, size)
        shell.rotation_euler = rotation.to_euler()
        for vertex in shell.data.vertices:
            x, y, z = vertex.co
            angle = atan2(y, x)
            ridge = 1 + .021 * cos(13 * angle) + .033 * sin(3 * angle)
            vertex.co = (x * ridge + .065 * z * z, y * ridge, z)
        if opened:
            centre = Vector(location) + rotation @ Vector((.035, .028, .65 * size))
            bpy.ops.mesh.primitive_uv_sphere_add(segments=28, ring_count=14, location=centre)
            flesh = bpy.context.object
            flesh.name = "Kernel showing through the broken shell"
            flesh.rotation_euler = rotation.to_euler()
            flesh.scale = (.277 * size, .24 * size, .117 * size)
            flesh.data.materials.append(kernel)
            for face in flesh.data.polygons:
                face.use_smooth = True
        else:
            shell.data.materials.append(scar)
            for face in shell.data.polygons[:65]:
                face.material_index = 1

    for base, angle, length, lift in (
        ((-.21, -.08, .51), .08, 1.25, .26),
        ((.10, -.23, .28), -2.55, .91, .095),
    ):
        axis = Vector((cos(angle), sin(angle), 0))
        side = Vector((-axis.y, axis.x, 0))
        base = Vector(base)
        vertices = []
        for row in range(13):
            step = row / 12
            width = (sin(pi * step) ** .86) * (.26 if row % 2 else .28)
            for column in (-1, 0, 1):
                vertices.append(base + length * (axis * step + side * column * width)
                                + Vector((0, 0, lift * sin(pi * step) - .08 * step
                                          - abs(column) * .052 * sin(pi * step))))
        faces = [(3 * row + col, 3 * row + col + 1, 3 * row + col + 4, 3 * row + col + 3)
                 for row in range(12) for col in (0, 1)]
        mesh = bpy.data.meshes.new("Serrated leaf")
        mesh.from_pydata(vertices, [], faces)
        mesh.update()
        obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.collection.objects.link(obj)
        mesh.materials.append(leaf)
        for face in mesh.polygons:
            face.use_smooth = True
        offset = Vector((0, 0, .012))
        rounded_curve("Leaf midrib", [vertices[index] + offset
                                      for index in (1, 10, 19, 28, 37)], .013, leaf_vein)
        for row in (3, 5, 7):
            for edge in (0, 2):
                start = vertices[3 * row + 1]
                end = vertices[3 * (row + 2) + edge]
                rounded_curve("Leaf side vein", (start + offset, (start + end) / 2 + offset,
                                                 start.lerp(end, .87) + offset), .005, leaf_vein)

    rng = Random(52)
    for centre, tilt, size in (
        ((-.63, -.65, .34), -48, 1.13), ((-.15, -.51, .38), 34, 1.04), ((.14, -.35, .42), -17, .78),
    ):
        orientation = Quaternion((0, 1, 0), radians(tilt))
        for layer, (radius, count, height) in enumerate((
            (.068, 4, -.22), (.14, 6, -.11), (.194, 8, .015), (.182, 8, .125),
        )):
            for index in range(count):
                angle = 2 * pi * index / count + .72 * layer
                pos = orientation @ Vector((radius * cos(angle), radius * sin(angle), height))
                bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2,
                                                     location=Vector(centre) + size * pos)
                drupelet = bpy.context.object
                drupelet.name = "Raspberry drupelet"
                scale = rng.uniform(.097, .127) * size
                drupelet.scale = (scale, scale, scale * .96)
                drupelet.data.materials.append(berry[rng.randrange(2)])
                for face in drupelet.data.polygons:
                    face.use_smooth = True


def stag():
    model = Path(__file__).resolve().parents[1] / "resource-icons/models/quaternius-stag.glb"
    bpy.ops.import_scene.gltf(filepath=str(model))
    coat = material("Warm red deer coat", "744929", .88, "a3784c", 2.8)
    chin = material("Pale throat and belly", "83694e", .87, "b69b74", 3.2)
    markings = material("Deep brown markings", "443223", .86, "69513a", 3)
    hooves = material("Dark hooves", "312820", .81)
    eyes = material("Dark nose and eyes", "201914", .62)
    antler = material("Weathered antler bone", "75614a", .84, "c1aa89", 7)
    visible = {"Stag": (chin, coat, markings, hooves, eyes), "Stag_Horns": (antler,)}
    for name, palette in visible.items():
        imported = bpy.data.objects[name]
        geometry = imported.data.copy()
        geometry.transform(imported.matrix_world)
        if name == "Stag":
            # Stagger the legs in the side view while keeping the shoulders and hips in place.
            for vertex in geometry.vertices:
                x, y, z = vertex.co
                weight = max(0, min(1, (2.12 - z) / 2.45))
                offset = (.57 if y < 0 else -.48) * (1 if x > 0 else -1)
                vertex.co.y += weight * offset
        for index, mat in enumerate(palette):
            geometry.materials[index] = mat
        for face in geometry.polygons:
            face.use_smooth = True
        obj = bpy.data.objects.new(f"Icon {name}", geometry)
        bpy.context.collection.objects.link(obj)
        obj.rotation_euler.z = radians(72)
    for obj in list(bpy.context.scene.objects):
        if not obj.name.startswith("Icon "):
            bpy.data.objects.remove(obj, do_unlink=True)


def happiness_mask():
    silver = material("Satin silver mask", "777d79", .49, "bdc1b9", 28, bump_strength=.10)
    silver.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .31
    spokes = 80
    rings = 20

    def relief(x, y):
        nose = .123 * exp(-((x / .141) ** 2 + ((y - .026) / .263) ** 2))
        chin = .043 * exp(-((x / .38) ** 2 + ((y + .63) / .155) ** 2))
        cheeks = .074 * exp(-(((abs(x) - .42) / .18) ** 2 + ((y + .14) / .25) ** 2))
        return nose + chin + cheeks

    vertices = [(0, 0, .35 + relief(0, 0))]
    for row in range(1, rings + 1):
        radius = row / rings
        for side in range(spokes):
            theta = 2 * pi * side / spokes
            u, v = cos(theta) * radius, sin(theta) * radius
            x = .80 * u * (1 + .29 * v)
            y = .96 * v + .17 * u * u * max(0, v)
            z = .35 * (1 - radius * radius) + relief(x, y)
            vertices.append((x, y + .044 * x, z))
    faces = [(0, 1 + side, 1 + (side + 1) % spokes) for side in range(spokes)]
    for row in range(rings - 1):
        start = 1 + row * spokes
        for side in range(spokes):
            after = (side + 1) % spokes
            faces.append((start + side, start + spokes + side, start + spokes + after, start + after))
    mesh = bpy.data.meshes.new("Curved shell of the comedy mask")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    mask = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(mask)
    mesh.materials.append(silver)
    for face in mesh.polygons:
        face.use_smooth = True
    bpy.context.view_layer.objects.active = mask
    shell = mask.modifiers.new("Metal shell thickness", "SOLIDIFY")
    shell.thickness = .059
    bpy.ops.object.modifier_apply(modifier=shell.name)

    left_eye = [(-.67, .30), (-.601, .382), (-.45, .407), (-.31, .372), (-.185, .274),
                (-.286, .224), (-.454, .220), (-.601, .248)]
    smile = [(-.482, -.29), (-.34, -.39), (-.18, -.43), (.034, -.439), (.25, -.39),
             (.43, -.275), (.384, -.413), (.283, -.538), (.10, -.615), (-.077, -.619),
             (-.258, -.536), (-.389, -.427)]
    for profile in (list(reversed(left_eye)), [(-x, y - .024) for x, y in left_eye],
                    list(reversed(smile))):
        count = len(profile)
        cutter_points = [(x, y, z) for z in (-.31, .75) for x, y in profile]
        cutter_faces = [tuple(reversed(range(count))), tuple(range(count, 2 * count))]
        for side in range(count):
            after = (side + 1) % count
            cutter_faces.append((side, after, after + count, side + count))
        cutter_mesh = bpy.data.meshes.new("Cutout")
        cutter_mesh.from_pydata(cutter_points, [], cutter_faces)
        cutter_mesh.update()
        cutter = bpy.data.objects.new(cutter_mesh.name, cutter_mesh)
        bpy.context.collection.objects.link(cutter)
        cut = mask.modifiers.new("Open expression", "BOOLEAN")
        cut.operation = "DIFFERENCE"
        cut.object = cutter
        bpy.ops.object.modifier_apply(modifier=cut.name)
        bpy.data.objects.remove(cutter, do_unlink=True)
    soft_edges(mask, .017)


def sugarcane():
    rind = material("Mature purple-brown cane rind", "4f301e", .59, "9e7951", 17)
    nodes = material("Ochre rings of the cane", "765135", .78, "b79360", 23)
    cut = material("Fibrous cut cane", "b19a65", .87, "e0c58b", 32, bump_strength=.36)
    shoot = material("Pale green cane shoots", "49643b", .73, "a5b484", 25)
    greens = [
        material("Olive sugarcane leaves", "3e562d", .79, "819952", 18),
        material("Young sugarcane leaves", "648956", .75, "a6ba8b", 16),
    ]

    def stalk(name, a, b, radius, mat, cut_end):
        start = Vector(a)
        run = Vector(b) - start
        length = run.length
        profile = [(radius * .94, 0), (radius, length * .048)]
        for fraction in (.25, .48, .70, .88):
            for offset, scale in ((-.019, .95), (-.011, 1.064), (.013, 1.072), (.024, .97)):
                profile.append((radius * scale, length * (fraction + offset)))
        profile.extend(((radius * .86, length * .974), (radius * .79, length)))
        obj = turned(name, start, profile, mat)
        obj.rotation_euler = run.to_track_quat("Z", "Y").to_euler()
        obj.data.materials.append(nodes if cut_end else greens[0])
        obj.data.materials.append(cut if cut_end else mat)
        for face in obj.data.polygons[1:-1]:
            if ((face.index - 1) // 64 - 2) % 4 == 0:
                face.material_index = 1
        if cut_end:
            obj.data.polygons[0].material_index = 2
            obj.data.polygons[-1].material_index = 2

    stalk("First cut cane", (-1.20, -1.35, .02), (-.29, .98, .21), .168, rind, True)
    stalk("Second cut cane", (-.05, -1.22, .21), (-1.29, 1.42, .20), .178, rind, True)
    for x, y, dx, dy, radius in (
        (.24, -1.28, .13, 2.46, .064), (.52, -1.21, .53, 2.53, .057),
        (.46, -1.28, .72, 1.83, .052),
    ):
        base = Vector((x, y, .085))
        run = Vector((dx, dy, .08))
        stalk("Green cane shoot", base, base + run, radius, shoot, False)
        for fraction, spread, length in ((.06, .33, .57), (.22, -.45, .64),
                                         (.41, .47, .77), (.66, -.36, .51)):
            origin = base + run * fraction
            vertices = []
            for step in range(11):
                t = step / 10
                width = .069 * sin(pi * t) ** .68
                point = origin + Vector((spread * t, length * t, .19 * sin(pi * t) - .07 * t))
                vertices.extend((point + Vector((-width, 0, -.024 * t)), point,
                                 point + Vector((width, 0, -.024 * t))))
            faces = [(3 * step + col, 3 * step + col + 1, 3 * step + col + 4, 3 * step + col + 3)
                     for step in range(10) for col in (0, 1)]
            mesh = bpy.data.meshes.new("Arching cane leaf")
            mesh.from_pydata(vertices, [], faces)
            mesh.update()
            obj = bpy.data.objects.new(mesh.name, mesh)
            bpy.context.collection.objects.link(obj)
            mesh.materials.append(greens[int(spread > 0)])
            for face in mesh.polygons:
                face.use_smooth = True


def market_stall():
    oak = material("Dark market stall wood", "34281d", .87, "6d5336", 14)
    crate_wood = material("Rough crate planks", "624527", .86, "99784e", 18)
    blue = material("Faded indigo canvas", "284b69", .89, "5f8bb0", 27)
    linen = material("Undyed awning canvas", "b2b1a2", .93, "eee9d9", 28)
    iron = material("Dark barrel hoops", "4b4e48", .75, "77766c", 26)
    apple = material("Red and amber apples", "903e22", .64, "cb8245", 26)
    greens = material("Market greens", "375823", .86, "789644", 19)

    def plank(name, centre, dimensions, mat):
        bpy.ops.mesh.primitive_cube_add(size=1, location=centre)
        obj = bpy.context.object
        obj.name = name
        obj.dimensions = dimensions
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        obj.data.materials.append(mat)
        soft_edges(obj, .022)

    for x in (-1.20, 1.20):
        for y, high in ((-.48, 1.46), (.52, 1.89)):
            plank("Awning post", (x, y, high / 2), (.09, .09, high), oak)
    plank("Long market counter", (0, -.05, .72), (2.49, .85, .105), oak)
    plank("Front ledge", (0, -.50, .73), (2.51, .07, .12), crate_wood)
    plank("Long lower brace", (0, .34, .27), (2.44, .095, .09), oak)
    for x in (-1.03, -.33, .38, 1.09):
        plank("Produce basket rim", (x, -.16, .84), (.59, .47, .12), crate_wood)

    awning = bpy.data.meshes.new("Striped pitched awning")
    vertices = []
    across, rows = 54, 18
    for row in range(rows + 1):
        t = row / rows
        hanging = max(0, (t - .88) / .12)
        for column in range(across + 1):
            u = column / across
            x = 2.71 * (u - .5)
            fold = .042 * sin(18 * pi * u) * (.44 + .56 * t)
            edge = .073 * sin(9 * pi * u) ** 2 * hanging
            vertices.append((x, .61 - 1.29 * min(t, .88) / .88 - .028 * hanging,
                             1.91 - .41 * t - .23 * hanging + fold - edge))
    stride = across + 1
    faces = [(row * stride + col, (row + 1) * stride + col,
              (row + 1) * stride + col + 1, row * stride + col + 1)
             for row in range(rows) for col in range(across)]
    awning.from_pydata(vertices, [], faces)
    awning.update()
    obj = bpy.data.objects.new(awning.name, awning)
    bpy.context.collection.objects.link(obj)
    awning.materials.append(blue)
    awning.materials.append(linen)
    for face in awning.polygons:
        face.material_index = ((face.index % across) // 6) % 2
        face.use_smooth = True
    thickness = obj.modifiers.new("Canvas thickness", "SOLIDIFY")
    thickness.thickness = .020

    for x, y, width, produce in ((.62, -.88, .66, greens), (-.23, -1.02, .60, apple)):
        plank("Crate bottom", (x, y, .056), (width, .46, .10), oak)
        for level in (.13, .25):
            for side in (-1, 1):
                plank("Crate front slat", (x, y + side * .222, level), (width, .075, .105), crate_wood)
                plank("Crate end slat", (x + side * (width / 2 - .028), y, level), (.063, .45, .105), crate_wood)
        for row in (-1, 1):
            for slot in (-1, 0, 1):
                bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, radius=.091,
                                                     location=(x + .14 * slot, y + .086 * row, .29))
                bpy.context.object.name = "Crate produce"
                bpy.context.object.data.materials.append(produce)

    barrel_position = (-1.26, -.78, 0)
    turned("Barrel at the market", barrel_position,
           ((.190, 0), (.207, .047), (.244, .255), (.232, .424), (.192, .53)), crate_wood)
    for height, radius in ((.112, .231), (.399, .241)):
        turned("Iron barrel hoop", barrel_position,
               ((radius - .010, height), (radius, height + .014),
                (radius, height + .052), (radius - .010, height + .060)), iron)


def clay_bank():
    soil = material("Ochre clay and grass on a low bank", "716743", .96, "a19058", 10, bump_strength=.55)
    nodes = soil.node_tree.nodes
    links = soil.node_tree.links
    shader = nodes["Principled BSDF"]
    noise = next(node for node in nodes if node.type == "TEX_NOISE")
    broad = nodes.new("ShaderNodeTexNoise")
    broad.inputs["Scale"].default_value = 2.15
    broad.inputs["Detail"].default_value = 2.2
    links.new(noise.inputs["Vector"].links[0].from_socket, broad.inputs["Vector"])
    blend = nodes.new("ShaderNodeMixRGB")
    blend.inputs[0].default_value = .24
    links.new(broad.outputs["Fac"], blend.inputs[1])
    links.new(noise.outputs["Fac"], blend.inputs[2])
    color = nodes.new("ShaderNodeValToRGB")
    color.color_ramp.elements[0].position = .26
    color.color_ramp.elements[0].color = (*linear("536732"), 1)
    color.color_ramp.elements[1].position = .74
    color.color_ramp.elements[1].color = (*linear("b5995d"), 1)
    color.color_ramp.elements.new(.42).color = (*linear("738048"), 1)
    color.color_ramp.elements.new(.55).color = (*linear("9a8650"), 1)
    links.new(blend.outputs[0], color.inputs[0])
    links.new(color.outputs["Color"], shader.inputs["Base Color"])

    perimeter = 80
    rows = 19
    vertices = [(0, 0, .245)]
    for row in range(1, rows + 1):
        radius = row / rows
        for point in range(perimeter):
            angle = 2 * pi * point / perimeter
            lobes = 1 + .127 * sin(3 * angle - .45) + .037 * cos(5 * angle - .9) + .021 * sin(9 * angle)
            x = 1.28 * cos(angle) * radius * lobes
            y = 1.14 * sin(angle) * radius * lobes * (1 + .18 * cos(angle))
            hill = .23 * exp(-(((x - .47) / .82) ** 2 + ((y - .43) / .53) ** 2))
            hollow = .085 * exp(-(((x + .36) / .57) ** 2 + ((y + .30) / .52) ** 2))
            ripple = .017 * sin(9 * x - 4 * y) * cos(11 * y + x)
            height = (.18 + hill - hollow + ripple) * (1 - radius ** 7)
            vertices.append((x + .09 * y, y, height))
    faces = [(0, 1 + point, 1 + (point + 1) % perimeter) for point in range(perimeter)]
    for row in range(rows - 1):
        start = 1 + row * perimeter
        for point in range(perimeter):
            following = (point + 1) % perimeter
            faces.append((start + point, start + perimeter + point, start + perimeter + following,
                          start + following))
    mesh = bpy.data.meshes.new("Irregular low clay bank")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    bank = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(bank)
    mesh.materials.append(soil)
    for face in mesh.polygons:
        face.use_smooth = True
    thickness = bank.modifiers.new("Shallow earth edge", "SOLIDIFY")
    thickness.thickness = .030

    stone = material("Weathered stones in the clay", "4d4e3a", .89, "887b60", 24)
    for x, y, z, width in ((-.06, -.06, .25, .138), (.86, .22, .27, .074), (-.33, -.62, .103, .070)):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, location=(x, y, z))
        pebble = bpy.context.object
        pebble.name = "Embedded pebble"
        pebble.scale = (width, .70 * width, .44 * width)
        pebble.data.materials.append(stone)


def charcoal_sack():
    burlap = material("Soot-marked warm hessian", "5d4c35", .95, "c4ae8a", 16, bump_strength=.46)
    rolled_cloth = material("Dusty folded hessian", "584936", .96, "a48c6a", 36, bump_strength=.45)
    dark_cloth = material("Charcoal dust on the hessian", "302820", .97, "665340", 35, bump_strength=.57)
    charcoal = [
        material("Charred bark", "161515", .90, "35332f", 20, bump_strength=.42),
        material("Splintered charcoal face", "1b1b1b", .84, "544f48", 26, bump_strength=.45),
    ]
    profile = ((.43, 0), (.528, .067), (.566, .21), (.552, .43), (.535, .71),
               (.50, .98), (.472, 1.24), (.493, 1.43), (.544, 1.53), (.565, 1.60),
               (.525, 1.666), (.454, 1.68), (.408, 1.611), (.402, 1.46),
               (.382, 1.29), (.33, 1.22))
    origin = Vector((-.34, .15, .02))
    sack = turned("Open upright burlap charcoal sack", origin, profile, burlap,
                  lambda angle, height: (height / 1.70) ** 5
                  * (.099 * sin(angle) + .057 * sin(3 * angle) + .025 * cos(7 * angle)))
    sack.data.materials.append(rolled_cloth)
    sack.data.materials.append(dark_cloth)
    for vertex in sack.data.vertices:
        x, y, z = vertex.co
        angle = atan2(y, x)
        belly = exp(-((z - .35) / .56) ** 2)
        crease = 1 + .064 * sin(7 * angle + .78 * z) + .038 * sin(11 * angle - 1.2 * z)
        crease += .052 * belly * sin(4 * angle + 4.3 * z)
        vertex.co = (x * crease + .071 * z - .047 * sin(3 * z), y * crease * .85, z)
    count = 64
    for face in sack.data.polygons[1:-1]:
        level = (face.index - 1) // count
        if level >= 8:
            face.material_index = 1 if level <= 11 else 2
    seam = [(-.679, -.18, .07), (-.649, -.267, .20), (-.661, -.257, .43),
            (-.634, -.207, .74), (-.584, -.208, 1.05), (-.55, -.211, 1.32),
            (-.553, -.202, 1.49)]
    rounded_curve("Sewn ridge down the side of the hessian", seam, .017, rolled_cloth)

    rng = Random(23)
    for x, y, z, width, length in (
        (-.53, .02, 1.56, .223, .27), (-.26, -.02, 1.60, .225, .233),
        (-.40, .31, 1.68, .234, .250), (-.22, .30, 1.83, .20, .204),
        (-.08, .11, 1.64, .177, .215), (-.44, .12, 1.80, .147, .181),
        (.14, -.41, .18, .24, .26), (.43, -.49, .16, .23, .21),
        (.55, -.26, .12, .17, .24), (.76, -.43, .114, .14, .18),
        (.88, -.53, .078, .105, .13), (.26, -.64, .10, .145, .131),
        (.42, -.29, .32, .20, .20), (.09, -.38, .36, .155, .18),
    ):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, location=(x, y, z))
        chunk = bpy.context.object
        chunk.name = "Angular piece of split charcoal"
        chunk.scale = (width, length, width * .74)
        chunk.rotation_euler = tuple(rng.uniform(-.62, .62) for _ in range(3))
        for mat in charcoal:
            chunk.data.materials.append(mat)
        for vertex in chunk.data.vertices:
            vertex.co *= rng.uniform(.78, 1.22)
        for face in chunk.data.polygons:
            face.material_index = int(face.normal.z > .56 or rng.random() < .20)


def iron_deposit():
    stone = material("Blue-grey host rock", "54575a", .93, "8c8d89", 18, bump_strength=.55)
    split = material("Fresh fractured surface", "707171", .91, "a19d91", 20, bump_strength=.56)
    ore = material("Red-brown iron oxide seam", "4d2017", .94, "95492a", 19, bump_strength=.47)
    wood = material("Worn oak pick handle", "563a25", .84, "967453", 21)
    steel = material("Dark forged steel", "383f43", .53, "797f80", 24)
    edge = material("Worn steel on the pick tips", "687178", .40, "aab2af", 27)
    for mat in (steel, edge):
        mat.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .40

    lower = [(-1.16, -.43, .02), (-.65, -.59, .0), (-.12, -.54, .03), (.25, -.20, .02),
             (.28, .34, .03), (-.26, .58, .02), (-.84, .50, .04), (-1.20, .16, .05)]
    shoulder = [(-1.14, -.42, .69), (-.69, -.48, .85), (-.20, -.46, .74), (.19, -.19, .45),
                (.12, .29, .58), (-.25, .48, .86), (-.74, .40, 1.00), (-1.16, .14, .84)]
    centre = (-.59, -.035, 1.09)
    faces = [tuple(reversed(range(8)))]
    shades = [0]
    for index in range(8):
        after = (index + 1) % 8
        faces.extend(((index, after, after + 8), (index, after + 8, index + 8),
                      (index + 8, after + 8, 16)))
        shades.extend(((2, 1, 2) if index in (2, 3, 4) else (0, index % 2, index % 2)))
    mesh = bpy.data.meshes.new("Fractured iron-bearing outcrop")
    mesh.from_pydata([*lower, *shoulder, centre], [], faces)
    mesh.update()
    rock = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(rock)
    for mat in (stone, split, ore):
        mesh.materials.append(mat)
    for face, shade in zip(mesh.polygons, shades):
        face.material_index = shade
    soft_edges(rock, .053)

    grip = Vector((1.080, -.12, .78))
    join = Vector((.125, .11, 1.815))
    axis = join - grip
    size = axis.length
    handle = turned("Shaped oak pick handle", grip,
                    ((.062, 0), (.085, .049), (.076, .21 * size), (.064, .51 * size),
                     (.054, .82 * size), (.067, size - .038), (.051, size + .063)), wood)
    handle.rotation_euler = axis.to_track_quat("Z", "Y").to_euler()

    profile = ((-.59, 1.32, .009, .016), (-.47, 1.52, .040, .035),
               (-.28, 1.67, .066, .054), (-.07, 1.763, .091, .079),
               (.124, 1.842, .130, .125), (.287, 1.99, .090, .082),
               (.475, 2.13, .058, .065), (.662, 2.233, .037, .044),
               (.783, 2.271, .011, .018))
    vertices = []
    for index, (x, z, width, depth) in enumerate(profile):
        before = profile[max(0, index - 1)]
        after = profile[min(len(profile) - 1, index + 1)]
        tangent = Vector((after[0] - before[0], after[1] - before[1])).normalized()
        for side in range(8):
            angle = side * pi / 4
            across = width * sin(angle)
            vertices.append((x - tangent.y * across, .112 + depth * cos(angle),
                             z + tangent.x * across))
    faces = [tuple(reversed(range(8)))]
    shades = [1]
    for row in range(len(profile) - 1):
        start = row * 8
        for side in range(8):
            after = (side + 1) % 8
            faces.append((start + side, start + after, start + 8 + after, start + 8 + side))
            shades.append(int(row in (0, 1, 6, 7) or side in (1, 5)))
    faces.append(tuple(range(len(vertices) - 8, len(vertices))))
    shades.append(1)
    mesh = bpy.data.meshes.new("Curved forged pick head")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    head = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(head)
    mesh.materials.append(steel)
    mesh.materials.append(edge)
    for face, shade in zip(mesh.polygons, shades):
        face.material_index = shade
    soft_edges(head, .019)


def iron_ore():
    oak = material("Dark grain on the hammer handles", "593c22", .86, "89623e", 20)
    steel = material("Hammer heads of forged steel", "4b5053", .53, "797e80", 24)
    face_steel = material("Hammer faces worn bright", "656869", .47, "999b97", 31)
    red = material("Rust-red iron ore", "481a12", .91, "9a472b", 9, bump_strength=.66)
    mineral = material("Dark iron-rich fracture", "454343", .79, "72716a", 16, bump_strength=.48)
    for sign, depth in ((-1, .14), (1, .23)):
        base = Vector((-sign * .62, depth, .13))
        end = Vector((sign * .63, depth + .045, 1.61 - .035 * sign))
        run = end - base
        length = run.length
        grip = turned("Hammer handle", base, ((.082, 0), (.106, .048), (.098, .20 * length),
                                             (.073, .79 * length), (.079, length)), oak)
        grip.rotation_euler = run.to_track_quat("Z", "Y").to_euler()
        bpy.ops.mesh.primitive_cube_add(size=1, location=end)
        head = bpy.context.object
        head.name = "Squared hammer head"
        head.dimensions = (.92, .296, .312)
        bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
        head.rotation_euler.y = atan2(run.x, run.z)
        head.data.materials.append(steel)
        head.data.materials.append(face_steel)
        for polygon in head.data.polygons:
            if abs(polygon.normal.x) > .5:
                polygon.material_index = 1
        soft_edges(head, .049)

    rim = ((.55, 0), (.64, .073), (.62, .234), (.52, .326), (.360, .360), (.217, .355))
    lump = turned("Reddish iron ore with an exposed metallic face", (0, .04, .85), rim, red)
    lump.rotation_euler.x = pi / 2
    for vertex in lump.data.vertices:
        x, y, z = vertex.co
        angle = atan2(y, x)
        jag = 1 + .037 * cos(5 * angle) + .028 * sin(8 * angle) + .016 * cos(13 * angle)
        vertex.co = (x * jag, y * jag * .83 + .051 * x, z + .021 * sin(4 * angle))
    lump.data.materials.append(mineral)
    lump.data.polygons[-1].material_index = 1
    for polygon in lump.data.polygons[1:-1]:
        level, sector = divmod(polygon.index - 1, 64)
        if level == 4 and (sector in range(13, 20) or sector in range(39, 43)):
            polygon.material_index = 1


def social_life():
    pewter = material("Dark patinated tankard", "343026", .53, "706046", 21)
    trim = material("Worn pewter lip and foot", "70624a", .49, "afa281", 21)
    foam = material("Ivory ale head", "b6a676", .93, "eee2bf", 38, bump_strength=.51)
    blue = material("Deep cobalt glass", "1b2159", .26, "434996", 17)
    lip = material("Cobalt glass rim and foot", "303a83", .23, "6067ad", 22)
    pewter.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .46
    trim.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .51

    tankard = turned("Dark ale tankard", (-.66, .05, 0), (
        (.362, 0), (.399, .046), (.403, .13), (.371, .20), (.355, 1.32),
        (.383, 1.42), (.388, 1.48), (.347, 1.49), (.319, 1.445),
        (.308, 1.32), (.301, 1.22),
    ), pewter)
    tankard.data.materials.append(trim)
    for face in tankard.data.polygons[1:-1]:
        if ((face.index - 1) // 64) in (0, 5, 6, 7):
            face.material_index = 1
    rounded_curve("Substantial tankard handle", ((-.34, .06, 1.18), (-.12, .06, 1.19),
                                                (.011, .06, 1.014), (.021, .051, .73),
                                                (-.095, .028, .52), (-.326, .025, .48)),
                  .081, pewter)
    turned("Foam just inside the rim", (-.66, .05, 0), ((.277, 1.390), (.321, 1.425),
                                                      (.300, 1.457), (.143, 1.467)),
           foam, lambda angle, height: .006 * sin(8 * angle))

    profile = ((.184, 0), (.204, .028), (.179, .055), (.060, .074), (.044, .090),
               (.036, .233), (.041, .313), (.10, .353), (.176, .385), (.232, .457),
               (.262, .552), (.252, .579), (.218, .568), (.184, .482), (.120, .422),
               (.051, .395))
    for index, (location, tilt, size) in enumerate((
        ((.13, .15, .95), 24, .93), ((.15, -.17, -.039), 20, .94), ((.87, .04, .35), 1, .99),
    )):
        glass = turned(f"Cobalt goblet {index + 1}", location, profile, blue)
        glass.data.materials.append(lip)
        for face in glass.data.polygons[1:-1]:
            if ((face.index - 1) // 64) in (0, 1, 10, 11):
                face.material_index = 1
        glass.rotation_euler.y = radians(tilt)
        glass.scale = (size, size, size)


def tobacco_leaves(dried):
    if dried:
        palette = [
            material("Dried olive tobacco", "423c20", .92, "817343", 24, bump_strength=.55),
            material("Shaded dry leaf", "33331c", .94, "6e6940", 22, bump_strength=.48),
            material("Light on cured folds", "5a5430", .89, "9e8653", 23, bump_strength=.50),
        ]
        stem = material("Ochre dried midribs", "5c4d2a", .89, "998654", 25)
        layout = (
            ((-.18, -.95, .04), 101, 1.86, .333, .06, -.15),
            ((.19, -.99, .10), 95, 2.08, .339, .24, .20),
            ((-.025, -.99, .206), 87, 2.15, .312, .29, -.03),
        )
    else:
        palette = [
            material("Young green tobacco leaf", "225817", .71, "669f3b", 13, bump_strength=.29),
            material("Deep green tobacco leaf", "153d11", .76, "4c7e29", 15, bump_strength=.30),
            material("Sunlit tobacco leaf", "326b1e", .72, "7da74a", 16, bump_strength=.28),
        ]
        stem = material("Green tobacco midribs", "527b2b", .85, "8eac56", 24)
        stalk = material("Dark green tobacco stem", "213f16", .89, "4b7028", 19)
        layout = (
            ((.03, .04, .20), 174, 1.22, .318, .14, -.18),
            ((-.07, -.02, .25), 132, 1.20, .340, .29, .20),
            ((.10, .032, .31), 68, 1.25, .311, .39, -.13),
            ((-.01, -.075, .25), 17, 1.12, .302, .19, -.04),
            ((.17, -.081, .11), -53, 1.29, .337, .21, -.19),
            ((-.02, -.14, .10), -137, .98, .250, .18, .15),
            ((-.01, -.074, .36), 99, .68, .156, .27, .07),
        )
        rounded_curve("Short stem between the overlapping leaves",
                      ((.093, -.23, .04), (.057, -.129, .16), (.028, -.041, .27), (-.03, .022, .48)),
                      .043, stalk)
    for index, (base, angle, length, breadth, lift, curl) in enumerate(layout):
        direction = Vector((cos(radians(angle)), sin(radians(angle)), 0))
        across = Vector((-direction.y, direction.x, 0))
        base = Vector(base)

        def surface(t, side):
            envelope = sin(pi * t) ** (.72 if dried else .67)
            waviness = 1 + (.088 if dried else .060) * sin(27 * t + side * 2.1 + index)
            width = breadth * envelope * (1.13 - .23 * t) * waviness
            bend = curl * sin(pi * t) ** 2
            ridge = lift * sin(pi * t) - .12 * t * t
            if dried:
                depth = .196 * side ** 2 * envelope + .059 * sin(17 * t + 2.6 * side) * envelope * abs(side)
                side = sin(side * 1.19) / sin(1.19)
            else:
                fold = -.135 + .045 * sin(9 * t + index) + .038 * cos(20 * t)
                depth = fold * abs(side) ** 1.4 * envelope + .057 * side * sin(8 * t + index) * envelope
            return (base + direction * (length * t) + across * (bend + side * width)
                    + Vector((0, 0, ridge + depth)))

        rows, columns = 32, 12
        stride = columns + 1
        vertices = [surface(.006 + .988 * row / rows, 2 * col / columns - 1)
                    for row in range(rows + 1) for col in range(stride)]
        faces = [(row * stride + col, row * stride + col + 1,
                  (row + 1) * stride + col + 1, (row + 1) * stride + col)
                 for row in range(rows) for col in range(columns)]
        mesh = bpy.data.meshes.new("Folded tobacco leaf" if dried else "Fresh tobacco leaf")
        mesh.from_pydata(vertices, [], faces)
        mesh.update()
        obj = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.collection.objects.link(obj)
        for mat in palette:
            mesh.materials.append(mat)
        for face in mesh.polygons:
            face.use_smooth = True
            if dried and face.index % columns < columns // 2:
                face.material_index = (index + 2) % 3
            else:
                face.material_index = index % 3
        thickness = obj.modifiers.new("Leaf thickness", "SOLIDIFY")
        thickness.thickness = .011
        offset = Vector((0, 0, .012))
        spline = rounded_curve("Tobacco midrib",
                               [surface(t, 0) + offset for t in (0, .17, .35, .57, .78, .96)],
                               .016 if dried else .024, stem)
        for point, radius in zip(spline.bezier_points, (1.15, .95, .80, .62, .41, .15)):
            point.radius = radius
        for t in (.23, .36, .50, .64, .75):
            for side in (-1, 1):
                curve = rounded_curve("Branching leaf vein",
                                      (surface(t, 0) + offset,
                                       surface(t + .06, .44 * side) + offset,
                                       surface(t + .135, .89 * side) + offset),
                                      .0060 if dried else .0074, stem)
                curve.bezier_points[-1].radius = .30
        rounded_curve("Short tobacco leaf stalk",
                      (base - .13 * direction, base - .052 * direction, base + offset),
                      .025 if dried else .029, stem)


def gold():
    face = material("Muted antique gold faces", "96834a", .41, "c4ad68", 32)
    rim = material("Polished coin rims", "b79545", .23, "e0c267", 27)
    darker = material("Recessed gold edges", "695224", .40, "a58239", 30)
    for mat, metallic in ((face, .61), (rim, .81), (darker, .76)):
        mat.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = metallic
    profile = [
        (.471, 0), (.501, .016), (.520, .040), (.519, .092),
        (.509, .117), (.480, .141), (.447, .143), (.435, .131),
        (.407, .130),
    ]

    def coin(name, centre, scale=1, pitch=0, roll=0):
        disc = turned(name, centre, profile, darker)
        disc.scale = (scale, scale, 1)
        disc.rotation_euler = (radians(pitch), radians(roll), 0)
        disc.data.materials.append(rim)
        disc.data.materials.append(face)
        for polygon in disc.data.polygons:
            row = (polygon.index - 1) // 64
            if row in (1, 3, 4, 5):
                polygon.material_index = 1
            elif row >= 6:
                polygon.material_index = 2
        return disc

    for index, (x, y) in enumerate(((-.63, .72), (-.66, .74), (-.69, .78))):
        coin("Coin in the short stack", (x, y, .143 * index), 1.0, -3, 2)
    for index, (x, y) in enumerate((
        (.51, .51), (.41, .55), (.29, .60), (.31, .65), (.30, .70),
    )):
        coin("Coin in the tall stack", (x, y, .143 * index), 1.03 if index == 0 else .99)
    coin("Loose gold coin on the right", (.67, -1.26, .032), 1.0, -4, 9)
    coin("Loose overlapping gold coin", (.12, -1.11, .129), .97, 8, -8)


def grapes():
    skins = [
        material("Deep aubergine grape", "280b2c", .32, "5b1362", 12),
        material("Violet ripe grape", "501255", .32, "91269a", 12),
        material("Magenta ripe grape", "6b1672", .33, "b437b5", 13),
        material("Purple grape in the light", "771985", .32, "cc3fca", 15),
    ]
    for mat in skins:
        shader = mat.node_tree.nodes["Principled BSDF"]
        shader.inputs["Coat Weight"].default_value = .12
        shader.inputs["Coat Roughness"].default_value = .29
        shader.inputs["Specular IOR Level"].default_value = .34
    stem = material("Dry brown grape stem", "705237", .83, "b69a76", 18)
    rounded_curve("Curved exposed grape stem", [(-.08, .08, 1.82), (.015, .07, 2.20),
                                                (.16, .08, 2.70), (.20, .09, 2.78)],
                  .041, stem)

    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=1)
    sample = bpy.context.object
    meshes = [sample.data] + [sample.data.copy() for _ in range(3)]
    bpy.data.objects.remove(sample, do_unlink=True)
    for mesh, mat in zip(meshes, skins):
        mesh.materials.append(mat)
        for polygon in mesh.polygons:
            polygon.use_smooth = True
    rng = Random(58)
    for index, (z, centre, spread, count, size, offset) in enumerate((
        (.20, -.14, .072, 2, .161, .30),
        (.47, -.11, .219, 5, .192, .34),
        (.75, -.07, .346, 6, .222, .02),
        (1.04, -.04, .425, 7, .241, .14),
        (1.33, -.02, .467, 7, .243, .41),
        (1.62, .05, .413, 6, .221, .04),
        (1.90, .07, .294, 5, .223, .40),
        (2.12, .07, .162, 3, .202, .10),
    )):
        for position in range(count):
            angle = 2 * pi * (position / count + offset)
            radius = size * rng.uniform(.87, 1.10)
            x = centre + spread * cos(angle) + rng.uniform(-.041, .041)
            y = .69 * spread * sin(angle) + rng.uniform(-.036, .036)
            height = z + rng.uniform(-.075, .075)
            color = rng.choices((0, 1, 2, 3), (1.7, 3, 4, 2))[0]
            berry = bpy.data.objects.new(f"Grape {index + 1}.{position + 1}", meshes[color])
            bpy.context.collection.objects.link(berry)
            berry.location = (x, y, height)
            berry.scale = (radius * rng.uniform(.86, 1.10), radius, radius * rng.uniform(.93, 1.16))


def potatoes():
    skins = [
        material("Golden potato skin", "9a7c25", .78, "d4b14c", 10),
        material("Golden-green potato skin", "8e7c2d", .80, "c4a745", 11),
        material("Pale yellow potato skin", "9c8130", .78, "ceb258", 13),
    ]
    for mat in skins:
        nodes = mat.node_tree.nodes
        links = mat.node_tree.links
        color_input = nodes["Principled BSDF"].inputs["Base Color"]
        freckles = nodes.new("ShaderNodeTexVoronoi")
        freckles.inputs["Scale"].default_value = 15
        coords = nodes.new("ShaderNodeTexCoord")
        links.new(coords.outputs["Object"], freckles.inputs["Vector"])
        dots = nodes.new("ShaderNodeValToRGB")
        dots.color_ramp.elements[0].position = .12
        dots.color_ramp.elements[0].color = (.32, .22, .10, 1)
        dots.color_ramp.elements[1].position = .22
        links.new(freckles.outputs["Distance"], dots.inputs[0])
        tint = nodes.new("ShaderNodeMixRGB")
        tint.blend_type = "MULTIPLY"
        tint.inputs[0].default_value = .46
        links.new(color_input.links[0].from_socket, tint.inputs[1])
        links.new(dots.outputs[0], tint.inputs[2])
        links.new(tint.outputs[0], color_input)

    for index, (centre, size, angle) in enumerate((
        ((-.47, -.40, .58), (.89, .65, .68), 28),
        ((.82, .02, .78), (.58, .54, .83), -13),
        ((-.16, .43, .93), (.53, .49, .65), 10),
    )):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=5, radius=1, location=centre)
        tuber = bpy.context.object
        tuber.name = f"Yellow potato {index + 1}"
        eyes = [Vector(point).normalized() for point in (
            (-.63, -.57, .41), (.49, -.8, -.23), (.63, .12, .70), (-.36, .51, .42),
        )]
        for vertex in tuber.data.vertices:
            point = vertex.co.copy()
            x, y, z = point
            swell = 1 + .075 * sin(3 * x + 2.6 * z + index) + .040 * sin(5 * y - 2 * z)
            for eye in eyes:
                swell -= .047 * exp(-(1 - point.dot(eye)) * 210)
            vertex.co = Vector((x * (swell + .034 * z), y * swell, z * swell))
        tuber.scale = size
        tuber.rotation_euler = (radians(-7 + 7 * index), radians(angle), radians(7 - 11 * index))
        tuber.data.materials.append(skins[index])
        for face in tuber.data.polygons:
            face.use_smooth = True


def sugar():
    colors = [
        material("Dark molasses-coated crystals", "793115", .57, "af5724", 22),
        material("Amber sugar crystals", "a04a1d", .53, "d17b36", 23),
        material("Golden sugar crystals", "ba6727", .43, "e6a14e", 26),
        material("Pale raw sugar crystals", "d19b54", .46, "f1ce97", 25),
    ]
    fine_sugar = material("Fine sugar between larger crystals", "893b1a", .94, "c77538", 67,
                          bump_strength=.46)
    fine_sugar.node_tree.nodes["Principled BSDF"].inputs["Specular IOR Level"].default_value = .18
    profile = [
        (1.15, 0), (1.10, .054), (.99, .121), (.84, .222),
        (.64, .352), (.43, .478), (.23, .548), (.065, .596),
    ]
    peak = profile[-1][1]
    heap = turned("Loose mound of raw sugar", (0, 0, 0), profile, fine_sugar)

    def surface(radius, angle, height):
        edge = 1 + .091 * sin(3 * angle) + .061 * cos(5 * angle + .4)
        height *= 1 + .13 * sin(3 * angle + 2.2 * height)
        return (radius * edge * cos(angle) - .16 * height / peak,
                radius * edge * sin(angle) * .75,
                height)

    for vertex in heap.data.vertices:
        x, y, z = vertex.co
        vertex.co = surface(hypot(x, y), atan2(y, x), z)

    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, radius=1)
    sample = bpy.context.object
    for vertex in sample.data.vertices:
        for axis in range(3):
            value = vertex.co[axis]
            if value:
                vertex.co[axis] = value / abs(value) * abs(value) ** .55
    crystal_meshes = [sample.data] + [sample.data.copy() for _ in range(3)]
    bpy.data.objects.remove(sample, do_unlink=True)
    for mesh, mat in zip(crystal_meshes, colors):
        mesh.materials.append(mat)

    rng = Random(1818)
    slopes = list(zip(profile, profile[1:]))
    for band, ring in enumerate((.11, .26, .40, .54, .69, .84, .98, 1.08)):
        count = round(2 * pi * ring / .137)
        for index in range(count):
            angle = 2 * pi * (index + .5 * band + rng.uniform(-.28, .28)) / count
            radius = ring + rng.uniform(-.042, .038)
            (outer, low), (inner, high) = next(pair for pair in slopes
                                              if pair[1][0] <= radius <= pair[0][0])
            height = low + (outer - radius) / (outer - inner) * (high - low)
            x, y, z = surface(radius, angle, height)
            size = rng.uniform(.054, .112)
            pale_edge = 3 if x > .59 or (x < -.63 and radius > 1.0) else .6
            color = rng.choices((0, 1, 2, 3), (2.7, 5.4, 4.1, pale_edge))[0]
            grain = bpy.data.objects.new(f"Sugar grain {band + 1}.{index + 1}", crystal_meshes[color])
            bpy.context.collection.objects.link(grain)
            grain.location = (x, y, max(.035, z - .015))
            grain.rotation_euler = tuple(rng.uniform(0, pi) for _ in range(3))
            grain.scale = (1.05 * size, .94 * size, .83 * size)
    for index, (x, y, size, color) in enumerate((
        (-1.23, -.28, .105, 0), (-1.16, -.43, .095, 1), (-.99, -.64, .073, 2),
        (-.77, -.96, .047, 2), (-.68, -1.05, .079, 3), (-.82, -1.16, .055, 3),
        (-.63, -1.17, .051, 2), (-.88, -1.10, .034, 3), (-.48, -.92, .051, 3),
        (.85, -.75, .075, 2), (1.03, -.66, .101, 3), (1.20, -.54, .094, 3),
        (1.27, -.45, .060, 3), (1.31, -.23, .070, 2), (1.34, .02, .067, 3),
        (1.26, .17, .079, 3), (1.18, .31, .067, 3), (1.27, .32, .044, 3),
    )):
        grain = bpy.data.objects.new(f"Spilled sugar grain {index + 1}", crystal_meshes[color])
        bpy.context.collection.objects.link(grain)
        grain.location = (x, y, size * .31)
        grain.scale = (size * 1.32, size, size * .72)
        grain.rotation_euler.z = rng.uniform(0, pi)


def cacao_beans():
    skin = material("Dark ribbed cacao pod", "50301d", .76, "965a2d", 18, bump_strength=.28)
    rim = material("Golden cut rim of the cacao pod", "b88035", .73, "e2ae53", 19)
    pith = material("Pale pulp inside the cacao pod", "94764c", .86, "d9c292", 13)
    skins = [
        material("Dark raw cacao bean", "362619", .77, "6b5034", 21),
        material("Brown raw cacao bean", "4b3320", .77, "896945", 23),
    ]
    length_steps, arc_steps = 24, 28
    columns = arc_steps + 1
    points = []
    for inside in (False, True):
        for row in range(length_steps + 1):
            t = row / length_steps
            width = max(.009, sin(pi * t) ** .72)
            for column in range(columns):
                angle = pi * column / arc_steps
                rib = 1 + .073 * cos(10 * angle + .3 * sin(pi * t))
                x = (2 * t - 1) * (.83 if inside else .91)
                y = .37 * width * cos(angle) * (.79 if inside else rib)
                depth = (.19 if inside else .35) * width * sin(angle) * rib
                z = -.018 - depth if inside else -depth
                points.append((x, y, z + .032 * sin(3 * x)))
    faces = []
    shades = []
    layer = (length_steps + 1) * columns
    for side in range(2):
        offset = side * layer
        for row in range(length_steps):
            for column in range(arc_steps):
                i = offset + row * columns + column
                face = (i, i + 1, i + columns + 1, i + columns)
                faces.append(tuple(reversed(face)) if side else face)
                shades.append(2 if side else 0)
    for row in range(length_steps):
        for column in (0, arc_steps):
            i = row * columns + column
            face = (i, i + columns, i + columns + layer, i + layer)
            faces.append(tuple(reversed(face)) if column else face)
            shades.append(1)
    for i in (0, length_steps * columns):
        for col in range(arc_steps):
            j = i + col
            face = (j, j + layer, j + layer + 1, j + 1)
            faces.append(tuple(reversed(face)) if i else face)
            shades.append(1)
    mesh = bpy.data.meshes.new("Longitudinally split cacao pod")
    mesh.from_pydata(points, [], faces)
    mesh.update()
    pod = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(pod)
    for mat in (skin, rim, pith):
        mesh.materials.append(mat)
    for face, shade in zip(mesh.polygons, shades):
        face.material_index = shade
        face.use_smooth = True
    pose = Quaternion((0, 0, 1), radians(-36)) @ Quaternion((1, 0, 0), radians(13))
    pod.rotation_euler = pose.to_euler()
    pod.location = (-.43, -.12, -.62)
    pod.scale.x = 1.07
    lining = material("Tan ridges in the pod lining", "a1875c", .86, "cebb8f", 26)
    for i, x in enumerate((-.54, -.37, -.19, -.01, .17, .35, .50)):
        base = Vector((x * 1.07, .006 * sin(i), -.132 + .1 * x * x))
        ridge = [pod.location + pose @ (base + Vector(point))
                 for point in ((-.025, -.089, .005), (0, -.015, .016), (.028, .077, .012))]
        rounded_curve("Subtle ridge in the pod lining", ridge, .025, lining)

    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=3, radius=1)
    sample = bpy.context.object
    for vertex in sample.data.vertices:
        x, y, z = vertex.co
        vertex.co.x = x * (1 + .1 * y)
        vertex.co.z = z * (1 + .16 * x) - .17 * (1 - x * x)
    bean_meshes = [sample.data, sample.data.copy()]
    bpy.data.objects.remove(sample, do_unlink=True)
    for geometry, mat in zip(bean_meshes, skins):
        geometry.materials.append(mat)
        for face in geometry.polygons:
            face.use_smooth = True
    for index, (x, z, tilt, size) in enumerate((
        (-.91, .99, -61, .94), (-.72, .51, 7, .98), (-.37, .73, -22, 1.05),
        (.07, .84, -63, 1.10), (.37, .67, -56, 1.0), (.82, .73, -36, .99),
        (.96, .37, 24, 1.02), (.49, .24, -66, 1.08), (-.11, .24, 7, 1.02),
        (.16, -.01, 46, .94), (.83, -.34, -72, 1.01),
    )):
        grain = bpy.data.objects.new(f"Cacao bean {index + 1}", bean_meshes[index % 2])
        bpy.context.collection.objects.link(grain)
        grain.location = (x, .08 * sin(index * 3), z)
        grain.rotation_euler.y = radians(-tilt)
        grain.rotation_euler.x = radians(16 * sin(index * 3.2))
        grain.scale = (.217 * size, .105 * size, .134 * size)


def clay_barrows():
    boards = material("Dark boards of the barrow", "251910", .83, "55402d", 15)
    handles = material("Weathered wooden handles", "564331", .82, "927957", 14)
    iron = material("Old iron wheel rim", "383436", .71, "737071", 17)
    clay = material("Damp olive clay", "7d7a4a", .93, "c4be79", 11, bump_strength=.32)
    steel = material("Worn shovel blade", "82838c", .46, "ececf1", 23)

    outline = [(-.82, -.62), (-.67, -.74), (.67, -.74), (.82, -.62),
               (.82, .60), (.68, .72), (-.68, .72), (-.82, .60)]
    levels = ((.78, .60), (.91, .70), (1.02, 1.15), (.91, 1.177), (.73, .75))
    vertices = [(x * scale, y * scale, z + .018 * sin(2 * i + z))
                for scale, z in levels for i, (x, y) in enumerate(outline)]
    faces = [tuple(reversed(range(8)))]
    for row in range(len(levels) - 1):
        for index in range(8):
            base = row * 8
            following = (index + 1) % 8
            faces.append((base + index, base + following,
                          base + following + 8, base + index + 8))
    faces.append(tuple(range(len(vertices) - 8, len(vertices))))
    mesh = bpy.data.meshes.new("Deep wooden wheelbarrow tray")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    tray = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(tray)
    mesh.materials.append(boards)
    soft_edges(tray, .030)

    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=4, location=(0, -.02, 1.018))
    load = bpy.context.object
    load.name = "Mound of damp clay"
    for vertex in load.data.vertices:
        x, y, z = vertex.co
        vertex.co *= 1 + .052 * sin(7 * x + 4 * y) + .075 * cos(4 * y - 2 * z)
        vertex.co.z += .14 * sin(4 * x + 2 * y) * max(0, z)
    load.scale = (.69, .65, .25)
    load.data.materials.append(clay)
    for face in load.data.polygons:
        face.use_smooth = True

    for side in (-1, 1):
        rounded_curve("Rail and barrow handle", [(side * .19, -.99, .42), (side * .43, -.45, .64),
                                                (side * .62, .68, .91), (side * .70, 1.26, 1.06)],
                      .064, handles)
        rounded_curve("Wooden parking foot", [(side * .48, .41, .80), (side * .57, .49, .43),
                                              (side * .58, .66, .05)], .074, boards)
    centre = Vector((-.04, -1.02, .42))
    bpy.ops.mesh.primitive_torus_add(major_segments=40, minor_segments=10,
                                     location=centre, major_radius=.349, minor_radius=.053,
                                     rotation=(0, pi / 2, 0))
    tire = bpy.context.object
    tire.name = "Single iron-rimmed wheel"
    tire.data.materials.append(iron)
    bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=.101, depth=.32,
                                        location=centre, rotation=(0, pi / 2, 0))
    axle = bpy.context.object
    axle.name = "Wooden wheel hub"
    axle.data.materials.append(handles)
    soft_edges(axle, .022)
    for index in range(7):
        angle = 2 * pi * index / 7
        radial = Vector((0, .35 * cos(angle), .35 * sin(angle)))
        rounded_curve("Wheel spoke", [centre + radial * .19, centre + radial], .048, handles)

    base = Vector((-1.36, -.02, .13))
    top = Vector((-.02, .01, 2.48))
    shaft = top - base
    direction = shaft.to_track_quat("Z", "Y")
    rounded_curve("Shovel handle", [base + shaft * .14, base + shaft * .67, top], .048, handles)
    blade = [(-.14, .00), (.11, .00), (.211, .095), (.235, .29),
             (.144, .43), (.055, .49), (-.068, .48), (-.18, .38), (-.229, .13)]
    vertices = [base + direction @ Vector((x, y + .048 * sin(pi * z / .49), z))
                for y in (-.023, .023) for x, z in blade]
    count = len(blade)
    faces = [tuple(range(count)), tuple(reversed(range(count, 2 * count)))]
    for i in range(count):
        following = (i + 1) % count
        faces.append((following, i, i + count, following + count))
    mesh = bpy.data.meshes.new("Scooped steel shovel blade")
    mesh.from_pydata(vertices, [], faces)
    mesh.update()
    shovel = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.collection.objects.link(shovel)
    mesh.materials.append(steel)
    soft_edges(shovel, .027)


def timber():
    bark = material("Rough, mottled brown bark", "3e2e23", .91, "af8661", 6.5,
                    bump_strength=.43)
    nodes = bark.node_tree.nodes
    links = bark.node_tree.links
    noise = next(node for node in nodes if node.type == "TEX_NOISE")
    coords = noise.inputs["Vector"].links[0].from_socket
    stretch = nodes.new("ShaderNodeVectorMath")
    stretch.operation = "MULTIPLY"
    stretch.inputs[1].default_value = (1.7, 1.7, .47)
    links.new(coords, stretch.inputs[0])
    links.new(stretch.outputs[0], noise.inputs["Vector"])
    plates = nodes.new("ShaderNodeTexVoronoi")
    plates.feature = "DISTANCE_TO_EDGE"
    plates.inputs["Scale"].default_value = 7.5
    links.new(stretch.outputs[0], plates.inputs["Vector"])
    cracks = nodes.new("ShaderNodeValToRGB")
    cracks.color_ramp.elements[0].position = .016
    cracks.color_ramp.elements[0].color = (.17, .12, .09, 1)
    cracks.color_ramp.elements[1].position = .098
    links.new(plates.outputs["Distance"], cracks.inputs[0])
    bark_color = nodes["Principled BSDF"].inputs["Base Color"]
    mix = nodes.new("ShaderNodeMixRGB")
    mix.blend_type = "MULTIPLY"
    mix.inputs[0].default_value = .58
    links.new(bark_color.links[0].from_socket, mix.inputs[1])
    links.new(cracks.outputs[0], mix.inputs[2])
    links.new(mix.outputs[0], bark_color)

    stump_bark = material("Dark bark around the stump", "251b13", .92, "5a4532", 16,
                          bump_strength=.31)
    cuts = [
        material("Pale cut through the stump", "c6ad72", .83, "f0dda7", 16),
        material("Weathered cut on the long branch", "817350", .89, "b5a379", 19),
    ]
    for mat in cuts:
        nodes = mat.node_tree.nodes
        links = mat.node_tree.links
        noise = next(node for node in nodes if node.type == "TEX_NOISE")
        rings = nodes.new("ShaderNodeTexWave")
        rings.wave_type = "RINGS"
        rings.rings_direction = "Z"
        rings.inputs["Scale"].default_value = 6.7
        rings.inputs["Distortion"].default_value = .60
        links.new(noise.inputs["Vector"].links[0].from_socket, rings.inputs["Vector"])
        color_input = nodes["Principled BSDF"].inputs["Base Color"]
        grain = nodes.new("ShaderNodeMixRGB")
        grain.blend_type = "MULTIPLY"
        grain.inputs[0].default_value = .38
        links.new(color_input.links[0].from_socket, grain.inputs[1])
        links.new(rings.outputs["Color"], grain.inputs[2])
        links.new(grain.outputs[0], color_input)

    branch_profile = (
        (.85, 0), (1.02, .026), (1.03, .112), (.99, .21), (.96, .31),
        (1.01, .40), (.97, .51), (.93, .61), (.92, .73), (.87, .85),
        (.86, .962), (.78, 1),
    )

    def log(name, start, end, radius, lower_cut, upper_cut, knots=(), shape=branch_profile,
            side=None):
        rise = Vector(end) - Vector(start)
        length = rise.length
        profile = [(radius * r, length * h) for r, h in shape]
        obj = turned(name, start, profile, side or bark)
        obj.rotation_euler = rise.to_track_quat("Z", "Y").to_euler()
        for mat in (lower_cut, upper_cut):
            obj.data.materials.append(mat)
        obj.data.polygons[0].material_index = 1
        obj.data.polygons[-1].material_index = 2
        for vertex in obj.data.vertices:
            x, y, z = vertex.co
            angle = atan2(y, x)
            along = z / length
            flare = sum(
                strength * exp(-((along - centre) / spread) ** 2)
                * exp(-3.2 * (1 - cos(angle - heading)))
                for centre, spread, heading, strength in knots
            )
            corrugation = 1 + .068 * sin(13 * angle + z) + .059 * sin(5 * angle - z * 2) + flare
            vertex.co.x = x * corrugation + .23 * radius * sin(2 * pi * along)
            vertex.co.y = y * corrugation + .27 * radius * sin(pi * along)

    start = Vector((-1.58, -1.65, .25))
    end = Vector((1.60, 1.67, .35))
    log("Long fallen branch", start, end, .376, cuts[1], cuts[1],
        knots=((.40, .106, 2.4, .26), (.73, .092, .15, .16)))
    fork = start.lerp(end, .41)
    log("Short branch stub", fork, fork + Vector((-.71, .18, .16)), .145, bark, cuts[1])
    log("Small sawn stump", (.88, -1.16, .025), (.87, -.99, .39),
        .334, cuts[1], cuts[0],
        knots=((.10, .17, -.22, .18), (.14, .17, 2.85, .13)), shape=(
            (.96, 0), (1.12, .07), (1.13, .22), (.99, .41),
            (.92, .65), (.97, .87), (.94, .97), (.84, 1),
        ), side=stump_bark)


def acorns():
    shell = material("Dark ripe acorn shell", "49371e", .62, "8c683d", 14)
    cap = material("Ochre acorn cup", "86633b", .80, "bf965a", 26, bump_strength=.34)
    lip = material("Dark rim of the acorn cup", "4b3923", .87, "8b6a43", 26)
    stalk_mat = material("Short oak stems", "77603b", .85, "aa8757", 18)
    leaf_mat = [
        material("Lower oak leaf", "254f17", .78, "6c9e39", 20),
        material("Dark leaf valleys", "1a3811", .84, "4c7729", 19),
    ]
    vein = material("Olive leaf veins", "446126", .89, "708542", 20)
    contour = (.047, .17, .245, .156, .302, .182, .292, .17, .227, .101, .006)
    for index, (centre, direction, length, lift) in enumerate((
        ((-.20, .28, .046), (-.92, .37), 1.18, .28),
        ((-.10, .15, .039), (-.36, -1.0), .92, .02),
        ((.09, .16, .043), (.43, -1.0), 1.51, 0),
        ((.31, .12, .068), (1.0, -.60), 1.18, .03),
    )):
        base = Vector(centre)
        axis = Vector((*direction, 0)).normalized()
        side = Vector((-axis.y, axis.x, 0))
        vertices = [
            base + axis * (length * row / (len(contour) - 1)) + side * (column * width * length)
            + Vector((0, 0, lift * row / (len(contour) - 1)
                      + (.024 + .033 * sin(row * .76)) * (1 - abs(column))))
            for row, width in enumerate(contour)
            for column in (-1, -.5, 0, .5, 1)
        ]
        faces = [(row * 5 + col, row * 5 + col + 1,
                  (row + 1) * 5 + col + 1, (row + 1) * 5 + col)
                 for row in range(len(contour) - 1) for col in range(4)]
        mesh = bpy.data.meshes.new(f"Lobed oak leaf {index + 1}")
        mesh.from_pydata(vertices, [], faces)
        mesh.update()
        leaf = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.collection.objects.link(leaf)
        for mat in leaf_mat:
            mesh.materials.append(mat)
        for face in mesh.polygons:
            face.use_smooth = True
            face.material_index = int(face.index % 4 in (1, 2))
        thickness = leaf.modifiers.new("Leaf thickness", "SOLIDIFY")
        thickness.thickness = .014
        rounded_curve("Central oak vein", [vertices[row * 5 + 2] + Vector((0, 0, .012))
                                           for row in (0, 3, 6, 9)], .009, vein)

    for index, (position, tilt, size) in enumerate((
        ((-.50, .26, .04), 2, 1.12), ((.37, -.26, .03), 8, 1.07),
    )):
        parts = [
            turned("Ripe acorn", position, [
                (.042, 0), (.136, .068), (.270, .162), (.367, .373), (.386, .565),
                (.375, .716), (.302, .815), (.095, .863),
            ], shell),
            turned("Cup of the acorn", position, [
                (.335, .645), (.398, .669), (.426, .715), (.428, .787), (.399, .863),
                (.319, .943), (.212, .982), (.064, 1.005),
            ], cap),
        ]
        rotation = Quaternion((0, 1, 0), radians(tilt))
        proportions = Vector((size, size, size * 1.25))
        for part in parts:
            part.rotation_euler = rotation.to_euler()
            part.scale = proportions
        cup = parts[-1]
        cup.data.materials.append(lip)
        for face in cup.data.polygons:
            if face.center.z < .719:
                face.material_index = 1
        stem = [Vector(position) + rotation @ Vector(tuple(a * b for a, b in zip(point, proportions)))
                for point in ((0, 0, .97), (.035, .018, 1.086), (.087, .040, 1.161))]
        rounded_curve(f"Stem of acorn {index + 1}", stem, .045, stalk_mat)


def liquor():
    green = material("Bottle green glass", "244e27", .35, "56764a", 9)
    blue = material("Cobalt glass", "191c49", .30, "3d427e", 13)
    turned("Tall green liquor bottle", (-1.10, 0, 0), [
        (.324, 0), (.371, .033), (.393, .102), (.391, .33), (.379, 1.69),
        (.369, 1.96), (.326, 2.14), (.237, 2.25), (.127, 2.34),
        (.103, 2.43), (.095, 2.94), (.107, 2.98), (.104, 3.04),
        (.068, 3.042), (.058, 2.98), (.058, 2.80),
    ], green)

    profile = [
        (.22, 0), (.248, .028), (.241, .061), (.148, .090), (.073, .116),
        (.049, .18), (.050, .37), (.068, .48), (.15, .521), (.248, .573),
        (.319, .651), (.363, .749), (.38, .826), (.372, .849), (.34, .838),
        (.321, .766), (.283, .677), (.216, .608), (.123, .57), (.044, .559),
    ]
    for index, (position, tilt, size) in enumerate((
        ((-.10, .02, 1.61), 28, 1.05),
        ((-.16, -.03, .32), 27, 1.05),
        ((1.01, .07, .90), -3, 1.12),
    )):
        glass = turned(f"Cobalt coupe {index + 1}", position, profile, blue)
        glass.rotation_euler.y = radians(tilt)
        glass.scale = (size, size, size)


def fish():
    source = Path(__file__).resolve().parents[1] / "resource-icons/models/rainbowtrout.blend"
    with bpy.data.libraries.load(str(source), link=False) as (_, loaded):
        loaded.objects = ["Cylinder"]
        loaded.images = ["Rainbow20trout.jpg"]
    trout, = loaded.objects
    skin, = loaded.images
    bpy.context.collection.objects.link(trout)
    bpy.context.view_layer.update()
    mesh = trout.data.copy()
    mesh.transform(trout.matrix_world)
    bpy.data.objects.remove(trout, do_unlink=True)

    low, high = extrema((vertex.co for vertex in mesh.vertices), Vector((1, 0, 0)))
    scale = 2.0 / (high - low)
    for vertex in mesh.vertices:
        vertex.co.x -= (low + high) / 2
        vertex.co *= scale

    mat = material("Trout skin", "948571", .60)
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = skin
    hue = nodes.new("ShaderNodeHueSaturation")
    hue.inputs["Saturation"].default_value = .78
    hue.inputs["Value"].default_value = .79
    links.new(texture.outputs["Color"], hue.inputs["Color"])
    links.new(hue.outputs["Color"], nodes["Principled BSDF"].inputs["Base Color"])
    mesh.materials.clear()
    mesh.materials.append(mat)

    curled = mesh.copy()
    for vertex in curled.vertices:
        x = vertex.co.x
        vertex.co.z += .51 * (1 - x * x)

    for label, geometry, position, tilt, reverse, size, thickness in (
        ("Upper trout", mesh, (-.44, .03, .57), 9, True, 1.0, 1.03),
        ("Lower trout", mesh, (-.04, -.11, -.15), 7, True, .95, 1.08),
        ("Curved trout", curled, (1.13, .12, -.18), 83, False, .82, 1.11),
    ):
        model = bpy.data.objects.new(label, geometry)
        bpy.context.collection.objects.link(model)
        model.location = position
        rotation = Quaternion((0, 1, 0), radians(tilt))
        if reverse:
            rotation @= Quaternion((0, 0, 1), pi)
        model.rotation_euler = rotation.to_euler()
        model.scale = (size, 1.15 * size, thickness * size)


def confectionery():
    plate = material("Stoneware plate", "8b8b7e", .57, "c1bba7", 10)
    ivory = material("Ivory buttercream", "d1c298", .66, "f8ecc8", 16)
    chocolate = material("Chocolate icing", "3e2012", .58, "704326", 16)
    violet = material("Violet icing dots", "753780", .56, "b363a9", 24)
    custard = material("Golden pastry garnish", "bb8521", .58, "f5cf55", 17)
    cherry = material("Red cherry", "901a17", .45, "d9412c", 19)
    origin = (0, 0, 0)
    turned("Stoneware cake plate", origin, [
        (1.01, 0), (1.17, .024), (1.265, .067), (1.30, .100),
        (1.285, .139), (1.16, .155), (.97, .115),
    ], plate)
    turned("Wide iced bottom tier", origin, [
        (1.01, .10), (1.078, .144), (1.12, .209), (1.124, .47),
        (1.097, .565), (1.04, .615), (.96, .635), (.72, .64),
    ], ivory, lambda angle, height: .016 * sin(7 * angle) * (height / .64))
    turned("Chocolate tier", origin, [
        (.691, .599), (.792, .636), (.837, .722), (.837, .896),
        (.789, .975), (.699, 1.035), (.57, 1.063), (.40, 1.07),
    ], chocolate)
    turned("Small cream tier", origin, [
        (.405, 1.001), (.456, 1.053), (.460, 1.239), (.411, 1.290), (.23, 1.299),
    ], ivory)
    turned("Golden crown", origin, [
        (.236, 1.257), (.277, 1.29), (.275, 1.36), (.217, 1.418), (.11, 1.438),
    ], custard)
    turned("Red cherry on the crown", (-.016, .006, 0), [
        (.098, 1.39), (.134, 1.425), (.136, 1.495), (.103, 1.565), (.036, 1.588),
    ], cherry)
    for index in range(12):
        angle = 2 * pi * index / 12 + .14
        bpy.ops.mesh.primitive_uv_sphere_add(segments=16, ring_count=8,
                                             location=(1.017 * cos(angle), 1.017 * sin(angle), .602))
        dot = bpy.context.object
        dot.name = f"Violet icing dot {index + 1}"
        dot.scale = (.108, .132, .087 + .012 * sin(index * 8))
        dot.rotation_euler.z = angle
        dot.data.materials.append(violet)
        for face in dot.data.polygons:
            face.use_smooth = True


def wheat():
    stalk_mat = material("Dried olive-gold stalk", "675e37", .83, "b09c66", 20)
    beard_mat = material("Pale dry awns", "94845c", .86, "baab7b", 26)
    kernels = [
        material("Olive-brown wheat kernels", "493f25", .80, "8c774d", 16),
        material("Golden wheat kernels", "61512d", .82, "ab965d", 18),
    ]
    bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2)
    prototype = bpy.context.object
    kernel_meshes = [prototype.data, prototype.data.copy()]
    for mesh, mat in zip(kernel_meshes, kernels):
        mesh.materials.append(mat)
        for face in mesh.polygons:
            face.use_smooth = True
    bpy.data.objects.remove(prototype, do_unlink=True)

    heads = [
        ((.34, -.22, .02), (-1.24, -.25, 1.69), .23),
        ((.55, .03, .00), (-1.07, .05, 2.24), .22),
        ((.91, .14, .02), (-.50, .14, 2.57), .22),
        ((1.23, -.03, .03), (.10, -.03, 2.84), .19),
        ((1.38, -.11, .01), (1.06, -.09, 2.84), .21),
    ]
    for index, (base, end, lower) in enumerate(heads):
        start, tip = Vector(base), Vector(end)
        axis = (tip - start).normalized()
        sideways = axis.cross(Vector((0, -1, 0))).normalized()
        mid = start.lerp(tip, lower)
        mid.x += .048
        rounded_curve(f"Wheat stalk {index + 1}", [start, mid, tip], .049, stalk_mat)
        for row in range(8):
            part = row / 8
            width = (.76 + .25 * sin(pi * part)) * (1 - .40 * part)
            for side in (-1, 1):
                position = mid.lerp(tip, .07 + part * .90) + side * sideways * (.118 * width)
                position.y -= .025 + .018 * (side == 1)
                angle = axis + side * .56 * sideways
                mesh = kernel_meshes[(row + index + int(side > 0)) % 2]
                grain = bpy.data.objects.new(f"Kernel on head {index + 1}", mesh)
                bpy.context.collection.objects.link(grain)
                grain.location = position
                grain.rotation_euler = angle.to_track_quat("Z", "Y").to_euler()
                grain.scale = (.115 * width, .084 * width, .186 * width)
                awn_base = position + angle.normalized() * (.118 * width)
                awn_tip = awn_base + .20 * axis + side * (.061 * width) * sideways
                rounded_curve("Dry awn", [awn_base, awn_tip], .0065, beard_mat)
        collar = start.lerp(mid, .64)
        leaf_tip = collar - .27 * axis + (.22 + .02 * index) * sideways
        rounded_curve("Narrow dry leaf", [collar, collar.lerp(leaf_tip, .47), leaf_tip], .012, beard_mat)


def flame_material():
    mat = material("Flame", "fff121")
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    coords = nodes.new("ShaderNodeTexCoord")
    separate = nodes.new("ShaderNodeSeparateXYZ")
    links.new(coords.outputs["Generated"], separate.inputs["Vector"])
    gradient = nodes.new("ShaderNodeValToRGB")
    gradient.color_ramp.elements.remove(gradient.color_ramp.elements[1])
    colors = [(0, "9e521c"), (.23, "ffac14"), (.57, "fff121"), (1, "ffec79")]
    gradient.color_ramp.elements[0].color = (*linear(colors[0][1]), 1)
    for position, color in colors[1:]:
        gradient.color_ramp.elements.new(position).color = (*linear(color), 1)
    links.new(separate.outputs["Z"], gradient.inputs["Fac"])
    emission = nodes.new("ShaderNodeEmission")
    links.new(gradient.outputs["Color"], emission.inputs["Color"])
    links.new(emission.outputs[0], nodes["Material Output"].inputs["Surface"])
    return mat


def candle():
    gold = material("Yellow chamberstick", "dcb525", .52, "ffde38", 7)
    gold_shader = gold.node_tree.nodes["Principled BSDF"]
    gold_shader.inputs["Emission Color"].default_value = (*linear("ffdc2f"), 1)
    gold_shader.inputs["Emission Strength"].default_value = .12
    wax = material("Scarlet wax", "99291f", .66, "f05c40", 7)
    drip_wax = material("Deeper red wax drips", "742119", .69, "b03b25", 8)
    char = material("Charred wick", "382319", .95)
    turned("Chamberstick saucer", (0, 0, 0),
           [(.70, 0), (.83, .028), (.91, .104), (.97, .25), (1.0, .29),
            (1.0, .351), (.975, .368), (.93, .347), (.87, .27), (.64, .223)], gold)
    bpy.ops.mesh.primitive_torus_add(major_segments=64, minor_segments=16,
                                     location=(-1.12, -.01, .48),
                                     major_radius=.30, minor_radius=.106,
                                     rotation=(pi / 2, 0, 0))
    loop = bpy.context.object
    loop.name = "Finger loop on the left"
    loop.scale.x = 1.08
    loop.data.materials.append(gold)
    for face in loop.data.polygons:
        face.use_smooth = True
    rounded_curve("Finger loop joint", [(-.82, -.01, .36), (-.75, -.02, .29),
                                        (-.64, -.02, .26)], .091, gold)

    def wax_rim(angle, height):
        weight = max(0, (height - .86) / .70)
        waves = .020 * sin(3 * angle) + .024 * cos(5 * angle + .2)
        raised_edge = .21 * max(0, cos(angle - .1)) ** 16
        return weight * (waves + raised_edge)

    turned("One partly melted red candle", (0, 0, .25),
           [(.46, 0), (.51, .06), (.50, .33), (.51, .70), (.55, 1.09),
            (.55, 1.30), (.53, 1.47), (.49, 1.51), (.43, 1.46),
            (.38, 1.35), (.22, 1.29), (.04, 1.30)], wax, wax_rim)
    # Thick drips on the front are part of the silhouette and break up the red face.
    # Position and flatten each drip against the cylindrical candle.
    for index, (angle, height, length, radius) in enumerate((
        (-2.77, 1.21, .63, .112), (-1.84, 1.36, .39, .092),
        (-1.19, 1.23, .54, .083), (-.22, 1.38, .48, .097),
    )):
        centre = (.51 * cos(angle), .51 * sin(angle), .25 + height - length / 2)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=centre)
        drip = bpy.context.object
        drip.name = f"Wax drip {index + 1}"
        drip.scale = (.065, radius, length / 2)
        drip.rotation_euler.z = angle
        drip.data.materials.append(drip_wax)
        for face in drip.data.polygons:
            face.use_smooth = True
    rounded_curve("Wick", [(-.06, 0, 1.56), (-.075, 0, 1.79), (-.09, 0, 2.03)], .036, char)
    flame = turned("Teardrop flame", (-.085, 0, 1.91),
                   [(.023, 0), (.10, .055), (.156, .155), (.155, .245),
                    (.116, .35), (.058, .437), (.005, .546)], flame_material())
    for vertex in flame.data.vertices:
        vertex.co.x -= .17 * vertex.co.z ** 2


def flour_stamp(mat):
    """Paint the worn brown marks on the face of the bag in sack coordinates."""
    strokes = (
        ((.23, .36), (.32, .43), (.35, .50), (.46, .59), (.55, .55)),
        ((.60, .46), (.66, .53), (.74, .55), (.79, .59)),
        ((.33, .57), (.44, .54), (.52, .57), (.53, .62), (.56, .55), (.62, .48)),
        ((.34, .32), (.44, .40), (.50, .39)),
        ((.52, .34), (.61, .30), (.67, .32)),
        ((.72, .31), (.83, .37)),
        ((.43, .18), (.51, .19), (.55, .20)),
    )
    segments = [(start, end) for stroke in strokes for start, end in zip(stroke, stroke[1:])]

    def distance(x, z, start, end):
        dx, dz = end[0] - start[0], end[1] - start[1]
        offset_x, offset_z = x - start[0], z - start[1]
        t = min(1, max(0, (offset_x * dx + offset_z * dz) / (dx * dx + dz * dz)))
        return hypot(offset_x - t * dx, offset_z - t * dz)

    resolution = 128
    image = bpy.data.images.new("Faded flour sack mark", resolution, resolution, alpha=True)
    pixels = []
    for row in range(resolution):
        for column in range(resolution):
            x, z = (column + .5) / resolution, (row + .5) / resolution
            width = .022 + .009 * sin(113 * x + 49 * z) * cos(82 * z)
            gap = min(distance(x, z, start, end) for start, end in segments)
            wear = .64 + .14 * sin(32 * x - 27 * z) * cos(41 * z)
            alpha = (wear + .23 * z) * exp(-((gap / width) ** 2))
            pixels.extend((1, 1, 1, alpha))
    image.pixels.foreach_set(pixels)
    image.pack()

    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    coords = nodes.new("ShaderNodeTexCoord")
    separate = nodes.new("ShaderNodeSeparateXYZ")
    plane = nodes.new("ShaderNodeCombineXYZ")
    texture = nodes.new("ShaderNodeTexImage")
    texture.image = image
    links.new(coords.outputs["Generated"], separate.inputs[0])
    links.new(separate.outputs["X"], plane.inputs["X"])
    links.new(separate.outputs["Z"], plane.inputs["Y"])
    links.new(plane.outputs[0], texture.inputs["Vector"])
    shader_color = nodes["Principled BSDF"].inputs["Base Color"]
    burlap = shader_color.links[0].from_socket
    ink = nodes.new("ShaderNodeMixRGB")
    ink.blend_type = "MULTIPLY"
    ink.inputs[2].default_value = (*linear("765339"), 1)
    links.new(texture.outputs["Alpha"], ink.inputs[0])
    links.new(burlap, ink.inputs[1])
    links.new(ink.outputs[0], shader_color)


def flour_sack():
    burlap = material("Light flour-dusted burlap", "9c7353", .87, "e1c4ad", 21)
    flour_stamp(burlap)
    tie = material("Pink flax tie", "ac7967", .9, "c59780", 22)
    sack = turned("Tied flour sack", (0, 0, 0), [
        (.96, 0), (1.14, .035), (1.10, .086), (.91, .16), (.81, .34),
        (.78, .58), (.79, .85), (.81, 1.17), (.82, 1.39), (.79, 1.59),
        (.68, 1.77), (.48, 1.93), (.24, 2.05), (.157, 2.14),
        (.164, 2.21), (.232, 2.27), (.244, 2.31), (.20, 2.33),
    ], burlap)
    for vertex in sack.data.vertices:
        x, y, z = vertex.co
        angle = atan2(y, x)
        gather = exp(-((z - 2.21) / .31) ** 2)
        base = exp(-((z - .17) / .18) ** 2)
        fold = 1 + .040 * sin(5 * angle + 1.5 * z) + .13 * gather * sin(7 * angle)
        fold += .065 * base * sin(3 * angle + .2)
        fold += .085 * exp(-((z - .48) / .55) ** 2) * sin(5 * angle - 2.6 * z)
        vertex.co.x = x * fold + .10 * (z / 2.37) ** 2 - .095 * base
        vertex.co.y = y * fold * .59
        vertex.co.z += (.026 * gather + .020 * base) * sin(4 * angle + .7)
    bpy.ops.mesh.primitive_torus_add(major_segments=48, minor_segments=10,
                                     location=(.084, 0, 2.16),
                                     major_radius=.147, minor_radius=.026)
    knot = bpy.context.object
    knot.name = "Cord around the gathered neck"
    knot.scale.y = .68
    knot.rotation_euler.y = -.14
    knot.data.materials.append(tie)
    rounded_curve("Loose cord ends", [(.08, -.12, 2.16), (.20, -.14, 2.15),
                                       (.28, -.16, 2.11)], .024, tie)


def salt_barrel():
    wood = [
        material("Honey-colored oak staves", "765735", .77, "bb9b67", 12),
        material("Dark aged oak staves", "665035", .78, "a78a59", 12),
        material("Light oak staves", "8e7047", .76, "c1a577", 12),
    ]
    iron = material("Dark iron hoops", "252633", .70, "555866", 13)
    sea_salt = material("Pale salt in the barrel", "d8cc99", .86, "fff5ce", 52, bump_strength=.28)
    white_salt = material("Spilled salt crystals", "adb0a7", .79, "f7f8ed", 33, bump_strength=.36)
    shape = ((.61, .04), (.65, .14), (.73, .49), (.758, .94),
             (.731, 1.40), (.667, 1.77), (.622, 1.97))
    count = 14
    for index in range(count):
        middle = 2 * pi * index / count
        outer = [
            (radius * cos(angle), radius * sin(angle), z)
            for radius, z in shape
            for angle in (middle - pi / count + .012, middle + pi / count - .012)
        ]
        inner = [(x * .88, y * .88, z) for x, y, z in outer]
        size = len(outer)
        faces = [(0, size, size + 1, 1), (size - 2, size - 1, 2 * size - 1, 2 * size - 2)]
        for side in range(0, size - 2, 2):
            following = side + 2
            faces.extend(((side, side + 1, following + 1, following),
                          (side, following, following + size, side + size),
                          (side + 1, side + size + 1, following + size + 1, following + 1),
                          (side + size, following + size, following + size + 1, side + size + 1)))
        mesh = bpy.data.meshes.new(f"Barrel stave {index + 1}")
        mesh.from_pydata(outer + inner, [], faces)
        mesh.update()
        stave = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.collection.objects.link(stave)
        mesh.materials.append(wood[(1, 0, 0, 2, 0, 1, 2)[index % 7]])
        soft_edges(stave, .013)
    for z, radius in ((.33, .71), (1.45, .735)):
        # A low-profile metal band follows the curve of the staves.
        turned("Iron barrel hoop", (0, 0, z), [
            (radius - .048, -.014), (radius + .015, 0), (radius + .028, .016),
            (radius + .028, .106), (radius + .013, .122), (radius - .066, .122),
        ], iron)
    turned("Filled salt barrel", (0, 0, 1.83), [
        (.60, 0), (.593, .065), (.47, .115), (.30, .143), (.115, .151),
    ], sea_salt)
    for part in bpy.context.scene.objects:
        part.location.z *= .92
        part.scale.z *= .92

    # Loose grains spread outward into a thin apron around the rounded crest.
    heap = turned("Low spill of coarse salt", (.84, -.78, 0), [
        (.61, .012), (.56, .046), (.47, .092), (.37, .149),
        (.25, .218), (.13, .269), (.045, .283),
    ], white_salt)
    for vertex in heap.data.vertices:
        x, y, z = vertex.co
        angle = atan2(y, x)
        edge = 1 + .095 * sin(3 * angle + .2) + .061 * cos(5 * angle - .9)
        vertex.co.x = x * edge - .10 * (z / .283) ** 2
        vertex.co.y = y * edge * .86 + .07 * (z / .283) ** 2
        vertex.co.z += z * .085 * sin(4 * angle + z * 9)

    for index, (x, y, z, width) in enumerate((
        (.55, -1.04, .118, .061), (.68, -1.13, .092, .052), (.81, -1.03, .157, .067),
        (1.00, -1.07, .100, .049), (1.18, -.95, .111, .057), (1.24, -.74, .087, .055),
        (1.10, -.77, .155, .054), (.88, -.74, .258, .047), (.74, -.88, .226, .041),
        (.37, -1.02, .025, .038), (.58, -1.24, .021, .034), (.80, -1.29, .022, .040),
        (1.00, -1.26, .023, .039), (1.17, -1.17, .022, .045), (1.35, -1.01, .018, .032),
        (1.42, -.85, .018, .036), (1.26, -.54, .02, .035),
    )):
        bpy.ops.mesh.primitive_cube_add(size=1, location=(x, y, z))
        grain = bpy.context.object
        grain.name = f"Salt crystal {index + 1}"
        grain.dimensions = (width, .82 * width, .74 * width)
        grain.rotation_euler = (.1 * index, .31 * index, .79 * index)
        grain.data.materials.append(white_salt)


def stone_blocks():
    stones = [
        (material("Pale chiseled limestone", "777b7a", .88, "d7d9d3", 9),
         material("Pale stone fracture", "727676", .87, "cdd0ca", 18)),
        (material("Weathered gray capstone", "4b4945", .84, "949087", 8),
         material("Lighter fresh edges on capstone", "666259", .88, "b0a697", 15)),
    ]
    sections = [
        ((-1.11, -.57), (-.81, -.83), (.66, -.83), (1.08, -.61),
         (1.17, .41), (.87, .70), (-.74, .78), (-1.13, .52)),
        ((-.84, -.36), (-.64, -.62), (.52, -.56), (.84, -.33),
         (.857, .32), (.65, .56), (-.60, .54), (-.87, .36)),
    ]
    layers = [
        ((.86, .03), (1.0, .13), (.98, .44), (.85, .58)),
        ((.88, .56), (1.0, .65), (.98, .99), (.85, 1.11)),
    ]
    for tier, (section, levels, materials) in enumerate(zip(sections, layers, stones)):
        count = len(section)
        vertices = [
            (size * x -.11 * tier + .024 * sin(index * 2.3 + row),
             size * y + .10 * tier + .028 * sin(index * 1.7 + row),
             height + .030 * cos(index * 2.7 + row))
            for row, (size, height) in enumerate(levels)
            for index, (x, y) in enumerate(section)
        ]
        faces = [tuple(reversed(range(count)))]
        for row in range(len(levels) - 1):
            for index in range(count):
                first = row * count
                following = (index + 1) % count
                faces.append((first + index, first + following,
                              first + count + following, first + count + index))
        faces.append(tuple(range(len(vertices) - count, len(vertices))))
        mesh = bpy.data.meshes.new(("Wide limestone base", "Dark capstone")[tier])
        mesh.from_pydata(vertices, [], faces)
        mesh.update()
        block = bpy.data.objects.new(mesh.name, mesh)
        bpy.context.collection.objects.link(block)
        for mat in materials:
            mesh.materials.append(mat)
        for face in mesh.polygons[1:-1]:
            if face.index <= count or face.index > count * 2:
                face.material_index = 1
        soft_edges(block, .037)


def beehives():
    straw = material("Honey-colored coiled straw", "966024", .74, "e6ad53", 24)
    crown = material("Sunlit straw on the crown", "be7d2c", .73, "f3be57", 17)
    entrance = material("Shadow inside the hive", "372717", .90)
    binding = material("Dark bound straw in the grooves", "7c501e", .78, "c09048", 23)
    insect = material("Bees around the hives", "483c29", .82, "84745a", 13)
    wings = material("Pale wings in flight", "9d947d", .58, "d9cdb5", 18)
    rings = (.63, .65, .638, .61, .566, .50, .414, .302)
    for index, (position, scale) in enumerate((((-.54, -.37, 0), .90), ((.50, .47, 0), 1.03))):
        profile = [(rings[0] * .91, 0)]
        for tier, radius in enumerate(rings):
            height = .174 * tier
            profile.extend(((radius - .036, height + .014),
                            (radius, height + .064),
                            (radius - .005, height + .119),
                            (radius - .045, height + .161)))
        profile.extend(((.17, 1.407), (.072, 1.426)))
        skep = turned(f"Coiled skep {index + 1}", position,
                      [(radius * scale, height * scale) for radius, height in profile], straw)
        skep.data.materials.append(crown)
        skep.data.materials.append(binding)
        for face in skep.data.polygons:
            if face.center.z > 1.02 * scale:
                face.material_index = 1
            elif face.index > 0 and ((face.index - 1) // 64) % 4 == 0:
                face.material_index = 2
        # A recess in the front side cuts across two coils. Its lining is dark straw.
        angle = -1.11 if index == 0 else -2.31
        x, y, _ = position
        hole = (x + .594 * scale * cos(angle), y + .594 * scale * sin(angle), .52 * scale)
        bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, location=hole)
        cutter = bpy.context.object
        cutter.scale = (.24 * scale, .153 * scale, .119 * scale)
        cutter.rotation_euler.z = angle
        cutter.data.materials.append(entrance)
        skep.data.materials.append(entrance)
        recess = skep.modifiers.new("Hive entrance", "BOOLEAN")
        recess.operation = "DIFFERENCE"
        recess.object = cutter
        recess.material_mode = "TRANSFER"
        bpy.context.view_layer.objects.active = skep
        bpy.ops.object.modifier_apply(modifier=recess.name)
        bpy.data.objects.remove(cutter, do_unlink=True)

    for index, (x, y, z, angle) in enumerate((
        (-1.13, .36, 1.19, .9), (-.97, .59, 1.51, 2.4), (-.66, .32, 1.73, .4),
        (-.27, .61, 1.62, 1.6), (.31, .75, 1.93, .8), (.86, .86, 1.81, 2.1),
        (1.24, .38, 1.36, 1.8), (1.21, -.13, .95, .6), (.99, -.58, .38, 2.4),
        (.49, -.74, .11, .0), (-.02, -.90, .26, 2.7), (.74, -.33, .72, .9),
        (-.93, -.34, 1.39, .3), (-.43, -.31, 1.49, 2.1), (.05, -.13, 1.63, 1.1),
        (.67, .03, 1.69, .2), (1.10, -.21, 1.16, 2.2), (.74, -.83, .20, 1.6),
    )):
        bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=2, location=(x, y, z))
        bee = bpy.context.object
        bee.name = f"Flying bee {index + 1}"
        bee.scale = (.047, .020, .019)
        bee.rotation_euler.y = angle
        bee.data.materials.append(insect)
        for side in (-1, 1):
            bpy.ops.mesh.primitive_ico_sphere_add(subdivisions=1, location=(
                x + side * .025 * sin(angle), y + side * .014, z + .024 + side * .022 * cos(angle),
            ))
            wing = bpy.context.object
            wing.name = f"Wing {side:+d} on bee {index + 1}"
            wing.scale = (.026, .012, .008)
            wing.rotation_euler.y = angle + side * .7
            wing.data.materials.append(wings)


def camera_for(scene, direction, fill, vertical_offset, roll=0):
    rotation = (-direction).to_track_quat("-Z", "Y")
    if roll:
        rotation @= Quaternion((0, 0, 1), radians(roll))
    right = rotation @ Vector((1, 0, 0))
    up = rotation @ Vector((0, 1, 0))
    bpy.context.view_layer.update()
    view = bpy.context.evaluated_depsgraph_get()
    points = []
    for obj in scene.objects:
        model = obj.evaluated_get(view)
        mesh = model.to_mesh()
        points.extend(model.matrix_world @ vertex.co for vertex in mesh.vertices)
        model.to_mesh_clear()
    left, right_edge = extrema(points, right)
    bottom, top = extrema(points, up)
    span = max(right_edge - left, top - bottom) / fill
    target = right * ((left + right_edge) / 2) + up * ((bottom + top) / 2 - span * vertical_offset)
    data = bpy.data.cameras.new("Orthographic icon camera")
    data.type = "ORTHO"
    data.ortho_scale = span
    scene.camera = bpy.data.objects.new(data.name, data)
    scene.collection.objects.link(scene.camera)
    scene.camera.location = target + direction * 10
    scene.camera.rotation_euler = rotation.to_euler()


def extrema(points, axis):
    coordinates = [point.dot(axis) for point in points]
    return min(coordinates), max(coordinates)


def light(scene, name, location, energy, size):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = energy
    data.shape = "DISK"
    data.size = size
    obj = bpy.data.objects.new(name, data)
    scene.collection.objects.link(obj)
    obj.location = location
    obj.rotation_euler = (Vector((0, 0, 1)) - obj.location).to_track_quat("-Z", "Y").to_euler()


def render(icon, output):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    if icon == "001":
        gold()
        camera_for(scene, Vector((.018, -1, 1.35)).normalized(), .98, 0)
        light(scene, "Warm highlights on the coin rims", (-3.0, -4.3, 4.9), 675, 2.6)
        light(scene, "Low coin face reflection", (-1.6, -3.2, 1.5), 84, 1.85)
        ambient = .35
    elif icon == "002":
        raw_wool()
        camera_for(scene, Vector((1, -1, 1.24)).normalized(), .96, .009)
        light(scene, "Soft directional light over the fleece", (-2.8, -3.2, 5.5), 445, 3.1)
        ambient = .30
    elif icon == "003":
        textile()
        camera_for(scene, Vector((.80, -1, 1.02)).normalized(), .98, -.004)
        light(scene, "Daylight on the linen", (-2.0, -3.2, 5.4), 565, 3.5)
        light(scene, "Soft light on the rolled end", (3.4, -1.6, 2.0), 72, 2.9)
        ambient = .27
    elif icon == "007":
        bricks()
        camera_for(scene, Vector((1, -1, .61)).normalized(), .97, .012)
        light(scene, "Low light from the left", (-2, -4, 2.4), 390, 2.4)
        ambient = .22
    elif icon == "004":
        boards()
        camera_for(scene, Vector((0, -1, 1.58)).normalized(), .94, 0)
        light(scene, "Daylight on the sawn wood", (-2.8, -4.1, 5.2), 480, 3.3)
        ambient = .33
    elif icon == "005":
        meat()
        camera_for(scene, Vector((.05, -1, 1.72)).normalized(), .98, -.018)
        light(scene, "Soft light on the cut surface", (-2.5, -2.2, 5.2), 500, 3.3)
        ambient = .28
    elif icon == "006":
        hand_tools()
        camera_for(scene, Vector((.02, -1, 2.75)).normalized(), .94, .002)
        light(scene, "Window light over steel and wood", (-3.0, -2.8, 5.4), 500, 3.6)
        ambient = .34
    elif icon == "008":
        timber()
        camera_for(scene, Vector((0, -1, 1.38)).normalized(), .98, -.004)
        light(scene, "Warm raking light over the branch", (-3.9, -1.7, 4.7), 565, 2.8)
        ambient = .23
    elif icon == "009":
        meadow_grass()
        camera_for(scene, Vector((.02, -1, .47)).normalized(), .86, -.055)
        light(scene, "Daylight on the grass", (-2.7, -3.2, 5.0), 610, 3.1)
        ambient = .43
    elif icon == "010":
        wool_yarn()
        camera_for(scene, Vector((.08, -1, .32)).normalized(), .94, -.003)
        light(scene, "Soft daylight on ivory yarn", (-2.1, -3.2, 4.7), 535, 3.2)
        ambient = .27
    elif icon == "011":
        faith_cross()
        camera_for(scene, Vector((.24, -1, .29)).normalized(), .95, -.008, roll=5)
        light(scene, "Side light over oak and stone", (-3.0, -3.5, 5.1), 385, 3.4)
        ambient = .28
    elif icon == "012":
        forage()
        camera_for(scene, Vector((.018, -1, 1.13)).normalized(), .93, -.006)
        light(scene, "Daylight on berries and nut shells", (-2.4, -3.0, 5.3), 490, 3.1)
        ambient = .31
    elif icon == "013":
        stag()
        camera_for(scene, Vector((0, -1, .14)).normalized(), .96, 0)
        light(scene, "Daylight on the red deer coat", (-4.2, -7.5, 12.5), 1850, 5.3)
        ambient = .38
    elif icon == "014":
        happiness_mask()
        camera_for(scene, Vector((.075, -.35, 1)).normalized(), .80, 0)
        light(scene, "Soft glint along the silver mask", (-3.5, 1.0, 5.2), 420, 4.1)
        light(scene, "Faint edge reflection", (3.3, .9, 3.1), 100, 3.3)
        ambient = .42
    elif icon == "015":
        potatoes()
        camera_for(scene, Vector((.035, -1, .34)).normalized(), .94, -.034)
        light(scene, "Soft light over the yellow potatoes", (-2.8, -3.2, 4.7), 510, 3.2)
        ambient = .18
    elif icon == "021":
        clay_barrows()
        camera_for(scene, Vector((-.67, -1, .86)).normalized(), .985, .0)
        light(scene, "Diffuse daylight on the clay and shovel", (-3.0, -3.5, 5.3), 570, 3.2)
        ambient = .22
    elif icon == "018":
        sugar()
        camera_for(scene, Vector((.018, -1, .80)).normalized(), .98, -.038)
        light(scene, "Bright edges on the amber crystals", (2.85, -3.3, 5.0), 550, 2.45)
        ambient = .30
    elif icon == "016":
        education_book()
        camera_for(scene, Vector((-.69, -1, .99)).normalized(), .985, .0, roll=7)
        light(scene, "Soft light across the leather", (-3, -4, 5), 535, 4)
        ambient = .45
    elif icon == "017":
        sugarcane()
        camera_for(scene, Vector((.03, -1, 3.05)).normalized(), .98, .002)
        light(scene, "Filtered daylight across the cane", (-2.7, -3.1, 5.0), 485, 3.5)
        ambient = .41
    elif icon == "019":
        market_stall()
        camera_for(scene, Vector((-.91, -1, .75)).normalized(), .95, .002)
        light(scene, "Market daylight from above the canopy", (-2.4, -4.1, 6.1), 580, 3.7)
        ambient = .35
    elif icon == "020":
        clay_bank()
        camera_for(scene, Vector((-.05, -1, 2.35)).normalized(), .94, .007)
        light(scene, "Diffuse daylight on the clay bank", (-2.6, -2.0, 5.2), 435, 4)
        ambient = .48
    elif icon == "022":
        liquor()
        camera_for(scene, Vector((-.01, -1, .135)).normalized(), .98, 0)
        light(scene, "Soft reflection on the green glass", (-2.4, -4.7, 4.0), 435, 3.1)
        light(scene, "Blue glass edge light", (3.1, -1.6, 3.5), 105, 2.4)
        ambient = .42
    elif icon == "023":
        charcoal_sack()
        camera_for(scene, Vector((.07, -1, .41)).normalized(), .94, -.003)
        light(scene, "Side light across burlap and coal", (-2.4, -3.2, 4.7), 535, 3.4)
        ambient = .28
    elif icon == "024":
        iron_deposit()
        camera_for(scene, Vector((-.04, -1, .33)).normalized(), .95, .001)
        light(scene, "Daylight on the fractured iron stone", (-3.0, -3.7, 5.3), 570, 3.6)
        ambient = .37
    elif icon == "025":
        iron_ore()
        camera_for(scene, Vector((.035, -1, .17)).normalized(), .94, .012)
        light(scene, "Soft daylight over the iron and oak", (-2.4, -3.4, 4.9), 505, 3.2)
        ambient = .34
    elif icon == "027":
        social_life()
        camera_for(scene, Vector((.016, -1, .24)).normalized(), .95, -.008)
        light(scene, "Warm glint on tankard and glass", (-2.4, -3.8, 4.7), 425, 3.2)
        light(scene, "Cool reflection on the cobalt rims", (3.4, -1.5, 3.2), 125, 2.6)
        ambient = .40
    elif icon == "056":
        candle()
        camera_for(scene, Vector((0, -1, .19)).normalized(), .97, 0)
        light(scene, "Warm frontal light", (-2, -4, 4), 475, 2.8)
        light(scene, "Right fill", (2, -2, 3), 94, 3.0)
        ambient = .43
    elif icon == "026":
        iron_ingots()
        camera_for(scene, Vector((.46, -1, .429)).normalized(), .97, -.068)
        light(scene, "Foundry light from the left", (-2.4, -4.5, 5.5), 490, 3.5)
        ambient = .46
    elif icon == "044":
        flour_sack()
        camera_for(scene, Vector((.015, -1, .13)).normalized(), .97, -.005)
        light(scene, "Soft light on the flour sack", (-2.7, -4.3, 4.7), 405, 3.5)
        light(scene, "Reflected light on the cloth", (3, -2.7, 2.0), 52, 4.0)
        ambient = .44
    elif icon == "029":
        salt_barrel()
        camera_for(scene, Vector((.04, -1, .49)).normalized(), .98, 0)
        light(scene, "Salt and oak from the upper left", (-4.2, -3.4, 4.8), 625, 2.7)
        ambient = .23
    elif icon == "030":
        tobacco_leaves(dried=False)
        camera_for(scene, Vector((.046, -.49, 1)).normalized(), .94, -.003)
        light(scene, "Soft daylight over the tobacco plant", (-3.0, -2.6, 5.0), 540, 2.9)
        ambient = .31
    elif icon == "031":
        tobacco_leaves(dried=True)
        camera_for(scene, Vector((.02, -.28, 1)).normalized(), .95, -.004)
        light(scene, "Raking light across cured leaf folds", (-3.7, -1.7, 4.4), 490, 3.0)
        ambient = .33
    elif icon == "028":
        fish()
        camera_for(scene, Vector((.01, -1, .19)).normalized(), .81, -.078)
        light(scene, "Soft light over the three trout", (-2.7, -3.6, 4.8), 470, 3.8)
        ambient = .35
    elif icon == "052":
        stone_blocks()
        camera_for(scene, Vector((.53, -1, .70)).normalized(), .91, -.016)
        light(scene, "Daylight on the chisel faces", (-2.7, -4.0, 4.6), 690, 3.2)
        ambient = .28
    elif icon == "042":
        wheat()
        camera_for(scene, Vector((.018, -1, .10)).normalized(), .98, -.02)
        light(scene, "Bright dry stalks from the upper left", (-2.2, -3.2, 4.8), 470, 3.2)
        ambient = .36
    elif icon == "039":
        acorns()
        camera_for(scene, Vector((-.06, -1, .49)).normalized(), .96, .025)
        light(scene, "Forest light across the acorn cups", (-2.6, -3.9, 5.1), 525, 3.2)
        ambient = .29
    elif icon == "055":
        confectionery()
        camera_for(scene, Vector((.04, -1, .49)).normalized(), .88, -.064)
        light(scene, "Soft pastry light from the left", (-2.4, -4.0, 5.0), 550, 3.1)
        ambient = .38
    elif icon == "053":
        cacao_beans()
        camera_for(scene, Vector((.02, -1, .50)).normalized(), .94, -.025)
        light(scene, "Warm side light across the cacao", (-2.8, -3.5, 4.8), 535, 3.2)
        ambient = .31
    elif icon == "058":
        grapes()
        camera_for(scene, Vector((.013, -1, .10)).normalized(), .94, 0)
        light(scene, "Bright reflections on purple grapes", (-2.9, -3.8, 4.5), 540, 2.3)
        light(scene, "Soft edge light on the bunch", (2.4, .45, 3.0), 120, 2.1)
        ambient = .26
    else:
        beehives()
        camera_for(scene, Vector((-.03, -1, .40)).normalized(), .82, .012)
        light(scene, "Warm side light across the coils", (-3.5, -4.5, 5.0), 620, 2.4)
        ambient = .31
    scene.world = bpy.data.worlds.new("Ambient light")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (.78, .78, .78, 1)
    background.inputs["Strength"].default_value = ambient
    scene.view_settings.view_transform = "Standard"
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.render.resolution_x = scene.render.resolution_y = 64
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(output / f"{icon}@2x.png")
    bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    icons = ("001", "002", "003", "004", "005", "006", "007", "008", "009", "010", "011", "012", "013",
             "014", "015", "016", "017", "018", "019", "020", "021", "022", "023", "024",
             "025", "026", "027", "028", "029", "030", "031",
             "039", "042", "044", "052", "053", "055", "056", "058", "059")
    parser.add_argument("--icon", action="append", choices=icons)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    args.out.mkdir(parents=True, exist_ok=True)
    for icon in args.icon or icons:
        render(icon, args.out.resolve())


if __name__ == "__main__":
    main()
