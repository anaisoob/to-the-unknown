# SPDX-License-Identifier: GPL-2.0-or-later
"""Compose build-menu images from preserved meshes in original Blender scenes.

Runs in Blender 2.79. All geometry is extracted or copied from the sources;
the functions below only select, crop, transform, recolour and render it.
"""

import json
import math
import os
import re
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

OPTIONS = json.loads(sys.argv[sys.argv.index("--") + 1])
SCENE = bpy.context.scene
ICON = OPTIONS["icon"]


def restore_images():
    folder = os.path.dirname(bpy.data.filepath)
    for image in bpy.data.images:
        if image.source != "FILE" or image.packed_file:
            continue
        name = os.path.basename(image.filepath.replace("\\", "/"))
        path = OPTIONS.get("textures", {}).get(name)
        if not path and os.path.exists(bpy.path.abspath(image.filepath)):
            continue
        if not path:
            for directory, _, files in os.walk(folder):
                if name in files:
                    path = os.path.join(directory, name)
                    break
        if path and os.path.isfile(path):
            image.filepath = path
            image.reload()


def objects(*names):
    return [SCENE.objects[name] for name in names]


def matching(pattern):
    return [obj for obj in SCENE.objects if obj.type in ("MESH", "CURVE", "SURFACE")
            and re.match(pattern, obj.name)]


def isolate(selected, frame=None):
    if frame is not None:
        SCENE.frame_set(frame)
    names = {obj.name for obj in selected}
    for obj in SCENE.objects:
        if obj.type in ("MESH", "CURVE", "SURFACE", "META", "FONT"):
            obj.hide_render = obj.name not in names
    # Some original files have many layers for growth stages and compositor
    # passes. Isolate the source components and the original light rig.
    SCENE.layers = [True] * 20
    for layer in SCENE.render.layers:
        layer.layers = [True] * 20
        layer.layers_exclude = [False] * 20
        layer.use = layer == SCENE.render.layers[0]
    SCENE.use_nodes = False
    SCENE.update()


def bake(obj):
    """Freeze the source mesh in its current pose and world transform."""
    SCENE.update()
    mesh = obj.to_mesh(SCENE, True, "RENDER")
    mesh.transform(obj.matrix_world)
    copy = bpy.data.objects.new(obj.name + " source pose", mesh)
    SCENE.objects.link(copy)
    obj.hide_render = True
    return copy


def crop(obj, keep):
    """Keep the original vertices of the required component."""
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if not keep(v.co)], context=1)
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def crop_components(obj, keep, enlarge=1):
    """Select whole connected source pieces by their world-space centre."""
    SCENE.update()
    bm = bmesh.new()
    bm.from_mesh(obj.data)
    remaining = set(bm.verts)
    discard = []
    while remaining:
        start = remaining.pop()
        component = [start]
        pending = [start]
        while pending:
            vertex = pending.pop()
            for edge in vertex.link_edges:
                other = edge.other_vert(vertex)
                if other in remaining:
                    remaining.remove(other)
                    component.append(other)
                    pending.append(other)
        centre = sum((obj.matrix_world * v.co for v in component), Vector()) / len(component)
        if not keep(centre):
            discard.extend(component)
        elif enlarge != 1 and len(component) <= 100:
            local = sum((v.co for v in component), Vector()) / len(component)
            for vertex in component:
                vertex.co = local + (vertex.co - local) * enlarge
    bmesh.ops.delete(bm, geom=discard, context=1)
    bm.to_mesh(obj.data)
    bm.free()
    obj.data.update()


def points_for(selected):
    SCENE.update()
    points = []
    for obj in selected:
        if obj.type == "MESH":
            mesh = obj.to_mesh(SCENE, True, "RENDER")
            points.extend(obj.matrix_world * v.co for v in mesh.vertices)
            bpy.data.meshes.remove(mesh)
        else:
            points.extend(obj.matrix_world * Vector(v) for v in obj.bound_box)
    return points


def frame(selected, occupancy=.84, direction=None, centre=None, span=None, offset=(0, 0)):
    """Keep the model's proportions and choose the reference icon's view and crop."""
    points = points_for(selected)
    camera = SCENE.camera
    if direction:
        view = Vector(direction).normalized()
        rotation = (-view).to_track_quat("-Z", "Y")
    else:
        rotation = camera.matrix_world.to_quaternion()
        view = rotation * Vector((0, 0, 1))
    right = rotation * Vector((1, 0, 0))
    up = rotation * Vector((0, 1, 0))
    horizontal = [vertex.dot(right) for vertex in points]
    vertical = [vertex.dot(up) for vertex in points]
    depth = [vertex.dot(view) for vertex in points]
    if span is None:
        span = max(max(horizontal) - min(horizontal), max(vertical) - min(vertical)) / occupancy
    if centre is None:
        centre = (right * ((min(horizontal) + max(horizontal))/2) +
                  up * ((min(vertical) + max(vertical))/2) +
                  view * ((min(depth) + max(depth))/2))
    else:
        centre = Vector(centre)
    centre -= right * span * offset[0]
    centre -= up * span * offset[1]
    distance = max(10, max(depth) - min(depth) + 10)
    camera.animation_data_clear()
    camera.parent = None
    camera.matrix_world = Matrix.Translation(centre + view * distance) * rotation.to_matrix().to_4x4()
    camera.data.type = "ORTHO"
    camera.data.ortho_scale = span
    camera.data.shift_x = camera.data.shift_y = 0
    camera.data.clip_start = .01
    camera.data.clip_end = distance * 10
    SCENE.update()



def place_group(selected, centre, scale=1, rotation=None):
    """Rigidly place the existing geometry of one source object or assembly."""
    pts = points_for(selected)
    midpoint = Vector([(min(v[i] for v in pts)+max(v[i] for v in pts))/2 for i in range(3)])
    transform = Matrix.Translation(Vector(centre))
    if rotation is not None:
        transform *= rotation
    transform *= Matrix.Scale(scale, 4) * Matrix.Translation(-midpoint)
    for obj in selected:
        obj.matrix_world = transform * obj.matrix_world
    SCENE.update()


def copy_region(obj, keep):
    piece = bake(obj)
    crop_components(piece, keep)
    return piece


def place(obj, centre, scale=1, rotation=None):
    place_group([obj], centre, scale, rotation)
    return obj


def recolour(mat, rgb, intensity=.8, specular=.12, clear_diffuse=False):
    mat.diffuse_color = rgb
    mat.diffuse_intensity = intensity
    mat.specular_intensity = specular
    if clear_diffuse:
        for slot in mat.texture_slots:
            if slot and slot.texture and slot.use_map_color_diffuse:
                slot.use_map_color_diffuse = False


def fire():
    selected = objects("Cylinder", "Cube")
    isolate(selected, 1)
    frame(selected, .85, (1, -1, .72))




def books():
    selected = objects("Cube", "Cube.001", "Cube.002", "Cylinder")
    isolate(selected, 1)
    recolour(bpy.data.materials["book_cover"], (.62, .225, .025), .9, .12, True)
    pages = bpy.data.materials["book_pages"]
    recolour(pages, (.83, .62, .40), .88, .04, True)
    pages.emit = .55
    for slot in pages.texture_slots:
        if slot and slot.texture:
            slot.normal_factor = .018
            slot.use_map_normal = True
    page = SCENE.objects["Cube.002"]
    rotation = page.matrix_world.to_quaternion().to_matrix().to_4x4()
    pts = points_for([page])
    pivot = sum(pts, Vector()) / len(pts)
    # The school icon shows a thicker book. Scale the original bound book
    # along its page-normal axis as a single assembly.
    scale = Matrix.Identity(4)
    scale[2][2] = 2.4
    transform = Matrix.Translation(pivot) * rotation * scale * rotation.inverted() * Matrix.Translation(-pivot)
    selected = [bake(obj) for obj in selected]
    for obj in selected:
        obj.matrix_world = transform * obj.matrix_world
    isolate(selected)
    frame(selected, .83, (.3, 1, 1.3))


def wheelbarrow():
    source_cart = matching(r"^wheelbarrow(?:\.|$)")
    source_spade = objects("spade_01", "spade_01.005", "spade_01.004")
    isolate(source_cart + source_spade, 1)
    selected = [bake(obj) for obj in source_cart]
    spade = [bake(obj) for obj in source_spade]
    # Each source shovel piece has its own object origin. Assemble the
    # original blade, shaft and cross handle along the same leaning axis.
    blade, shaft, handle = spade
    place(blade, (-.055, -.91, .073), 1.22, Matrix.Rotation(.56, 4, "Y"))
    place(shaft, (.005, -.90, .179), 1.23, Matrix.Rotation(.56, 4, "Y"))
    place(handle, (.066, -.90, .284), 1.22, Matrix.Rotation(.56, 4, "Y"))
    # Broaden the original barrow a little to match the button's composition.
    stretch = Matrix.Identity(4)
    stretch[0][0] = .86
    stretch[1][1] = 1.18
    centre = Vector((.15, -.77, .10))
    for obj in selected:
        obj.matrix_world = (Matrix.Translation(centre) * stretch *
                            Matrix.Translation(-centre) * obj.matrix_world)
    steel = bpy.data.materials["dirty steel"]
    recolour(steel, (.36, .34, .29), .85, .18, True)
    clay = bpy.data.materials["Clay"].copy()
    clay.name = "Clay inside original barrow"
    recolour(clay, (.42, .45, .25), .78, .06)
    for slot in clay.texture_slots:
        if slot and slot.texture:
            slot.color = (.23, .27, .12)
            slot.diffuse_color_factor = .78
    bowl = next(obj for obj in selected if obj.name.startswith("wheelbarrow source"))
    bowl.data.materials.append(clay)
    for face in bowl.data.polygons:
        if face.normal.z > .25:
            face.material_index = len(bowl.data.materials)-1
    blade = next(obj for obj in spade if obj.name.startswith("spade_01 source"))
    blade.data.materials[0] = steel.copy()
    recolour(blade.data.materials[0], (.64, .66, .68), .82, .35, True)
    isolate(selected + spade)
    frame(selected + spade, .85, (1.0, -.85, 1.0))


def windmill():
    selected = objects("sails", "roof", "woodenparts2", "wheel", "millground",
                       "woodenparts1", "stones_ground", "stonebuilding")
    isolate(selected, 18)
    # The shipped icon shows the four sails nearly head-on.
    recolour(bpy.data.materials["sails"], (.46, .045, .032), .88, .10, True)
    frame(selected, .86, (1, -.06, .12))


def tower():
    selected = [o for o in SCENE.objects if o.type == "MESH" and o.layers[0]
                and o.name not in ("Plane.001",)]
    isolate(selected, 10)
    # The shipped button is a close-up of the eaves and upper wall, not the
    # entire tall tower. Use the same native source scene and a tight camera.
    frame(selected, direction=(1, -1, .82), centre=(-.6, -.15, 9.5), span=6.7)


def wheat():
    names = ["corn_array1.%03d" % i for i in range(15, 20)]
    selected = objects(*(names + ["handle.004", "hair2.001"]))
    isolate(selected, 1)
    original = [bake(obj) for obj in selected]
    material = bpy.data.materials["corn.001"]
    recolour(material, (.98, .72, .10), .98, .08, True)
    material.emit = .22
    for slot in material.texture_slots:
        if slot and slot.texture:
            slot.use_map_normal = False
    # Duplicate one upright ear from the original wheat model. The source
    # icon uses a close-up of three yellow ears side by side.
    groups = []
    for index in range(3):
        group = []
        for obj in original:
            duplicate = obj.copy()
            duplicate.data = obj.data.copy()
            SCENE.objects.link(duplicate)
            group.append(duplicate)
        place_group(group, ((index-1)*.75, 0, 0), 1.28)
        stretch = Matrix.Identity(4)
        stretch[0][0] = 1.38
        stretch[1][1] = 1.22
        origin = Vector(((index-1)*.75, 0, 0))
        for obj in group:
            obj.matrix_world = (Matrix.Translation(origin) * stretch *
                                Matrix.Translation(-origin) * obj.matrix_world)
        groups.extend(group)
    isolate(groups)
    frame(groups, .88, (.03, -1, .10), centre=(0, 0, .53), span=2.40)


def sheep():
    source, = objects("sheep 1")
    isolate([source], 50)
    model = bake(source)
    for mat in model.data.materials:
        recolour(mat, (.83, .83, .80), .92, .025)
        for slot in mat.texture_slots:
            if slot and slot.texture:
                slot.use_map_normal = True
                slot.normal_factor = .025
                slot.use_map_color_diffuse = True
                slot.color = (.69, .69, .66)
                slot.diffuse_color_factor = .16
    isolate([model])
    frame([model], .74, (-.75, -1, 1.15), offset=(0, .02))


def cow():
    source, = objects("cow1_female")
    isolate([source], 16)
    model = bake(source)
    # The original animal's head is at the negative X end of the posed mesh.
    crop(model, lambda v: v.x < .486 and v.z > .065)
    pts = points_for([model])
    pivot = sum(pts, Vector()) / len(pts)
    model.matrix_world = (Matrix.Translation(pivot) * Matrix.Rotation(-.23, 4, "Y") *
                          Matrix.Translation(-pivot) * model.matrix_world)
    isolate([model])
    frame([model], .78, (-.35, -1, .52), offset=(.07, .04))


def warehouse():
    original = objects("bridge1", "bridge2", "mainbase", "barrels", "boxes")
    isolate(original, 4)
    dock = [bake(obj) for obj in original[:3]]
    barrels, crates = original[3:]
    # A complete barrel consists of its separate oak body and two iron hoops.
    first = copy_region(barrels, lambda v: abs(v.x+.187)<.11 and abs(v.y-.108)<.07)
    second = copy_region(barrels, lambda v: abs(v.x+.195)<.11 and abs(v.y-.263)<.07)
    cargo = copy_region(crates, lambda v: abs(v.x-.462)<.12 and abs(v.y-.328)<.12)
    box = copy_region(crates, lambda v: abs(v.x+.608)<.12 and abs(v.y-.389)<.12)
    place(first, (-.22, .30, .28), 1.17)
    place(second, (-.18, -.35, .28), 1.19)
    place(cargo, (-.46, .25, .31), .80)
    place(box, (-.51, -.18, .24), .85)
    selected = dock + [first, second, cargo, box]
    isolate(selected)
    frame(selected, .89, (.04, -1, .66))


def bricks():
    centre = Vector((.44, 1.465, .3))
    selected = []
    for obj in SCENE.objects:
        if obj.type != "MESH" or obj.hide_render:
            continue
        if not any(mat and mat.name.startswith("stone_") for mat in obj.data.materials):
            continue
        pts = [obj.matrix_world * Vector(v) for v in obj.bound_box]
        mid = sum(pts, Vector()) / len(pts)
        if abs(mid.x-centre.x)<.58 and abs(mid.y-centre.y)<.58 and min(p.z for p in pts) > -.10:
            selected.append(obj)
    inner, = objects("Cylinder")
    selected.append(inner)
    wood = objects("Wood_staple", "Wood_staple.001", "Wood_staple.002")
    isolate(selected + wood, 1)
    wood = [bake(obj) for obj in wood]
    place_group(wood, (.26, 1.02, .10), .55)
    for obj in selected:
        for mat in obj.data.materials:
            if not mat:
                continue
            if mat.name.startswith("stone_"):
                if "light" in mat.name:
                    mat.diffuse_color = (.56, .53, .43)
                elif "medium" in mat.name:
                    mat.diffuse_color = (.44, .41, .34)
                else:
                    mat.diffuse_color = (.34, .31, .25)
                mat.diffuse_intensity = .91
                mat.specular_intensity = .03
                for slot in mat.texture_slots:
                    if slot and slot.texture:
                        slot.diffuse_color_factor *= .48
            elif mat.name == "Black":
                recolour(mat, (.09, .08, .07), .8, .03, True)
    isolate(selected + wood)
    frame(selected + wood, .86, (1, -1, .67))


def barracks():
    source = objects("dummy", "Cylinder.002", "Cylinder.001", "Cylinder")
    isolate(source, 1)
    dummy, main_target, small_target, target = [bake(obj) for obj in source]
    selected = [dummy, main_target, small_target, target]
    # The original training dummy already includes a raised wooden sword.
    place(dummy, (0, .03, .24), 1.45)
    front = Matrix.Rotation(math.pi/2, 4, "Z")
    place(main_target, (.10, -.18, .135), 1.02, front)
    place(small_target, (.31, -.19, .080), .94, front)
    place(target, (-.21, -.18, .106), .99, front)
    target_material = bpy.data.materials.get("Archery target")
    if target_material:
        target_material.diffuse_intensity = .70
        target_material.ambient = .8
        for slot in target_material.texture_slots:
            if slot and slot.texture:
                slot.diffuse_color_factor = .63
        target_material.specular_intensity = .045
    isolate(selected)
    frame(selected, .86, (.10, -1, .25))


def weaponsmith():
    source = objects("Cube.003", "barrel2.002", "KingdomLongsword.005", "hammer.001")
    isolate(source, 19)
    anvil, support, sword, hammer = [bake(obj) for obj in source]
    selected = [anvil, support, sword, hammer]
    place(support, (-.11, 0, .08), .98)
    stretch = Matrix.Identity(4)
    stretch[2][2] = .71
    stretch[0][0] = 1.10
    stretch[1][1] = 1.10
    pivot = Vector((-.11, 0, 0))
    support.matrix_world = Matrix.Translation(pivot) * stretch * Matrix.Translation(-pivot) * support.matrix_world
    place(anvil, (-.11, 0, .19), 1.0, Matrix.Rotation(math.pi/2, 4, "Z"))
    place(hammer, (-.13, -.02, .33), .58)
    place(sword, (.035, -.13, .23), .95, Matrix.Rotation(-.32, 4, "Y"))
    for mat in sword.data.materials:
        if mat and "Silver" in mat.name:
            recolour(mat, (.77, .77, .74), .87, .36, True)
            mat.emit = .22
    for mat in support.data.materials:
        if mat and mat.name not in ("steel",):
            recolour(mat, (.16, .13, .085), .72, .07, True)
    isolate(selected)
    frame(selected, .85, (.15, -1, .35))


def foundry():
    source = objects("foundry mold_outside", "foundry mold", "foundry mold_top", "cannon")
    isolate(source, 1)
    outside, inside, lid, cannon = [bake(obj) for obj in source]
    selected = [outside, inside, lid, cannon]
    lid_points = points_for([lid])
    centre = sum(lid_points, Vector()) / len(lid_points)
    xx = sum((v.x-centre.x)**2 for v in lid_points)
    yy = sum((v.y-centre.y)**2 for v in lid_points)
    xy = sum((v.x-centre.x)*(v.y-centre.y) for v in lid_points)
    angle = .5 * math.atan2(2*xy, xx-yy)
    hinge = Vector((math.cos(angle), math.sin(angle), 0))
    transverse = Vector((-hinge.y, hinge.x, 0))
    if transverse.dot(Vector((.65, -1, 0))) > 0:
        transverse = -transverse
    rear = max(v.dot(transverse) for v in lid_points)
    pivot = centre + transverse * (rear-centre.dot(transverse))
    pivot.z = min(v.z for v in lid_points)
    rotation = Matrix.Rotation(1.15, 4, hinge)
    if (rotation * (centre-pivot)).z < 0:
        rotation = Matrix.Rotation(-1.15, 4, hinge)
    lid.matrix_world = Matrix.Translation(pivot) * rotation * Matrix.Translation(-pivot) * lid.matrix_world
    place(cannon, (.27, .02, .06), .95)
    molten = bpy.data.materials["foundrymold"].copy()
    molten.name = "Hot bronze in the original casting trough"
    recolour(molten, (.85, .30, .045), .90, .14, True)
    molten.emit = .35
    inside.data.materials.append(molten)
    for face in inside.data.polygons:
        if face.normal.z > .40:
            face.material_index = len(inside.data.materials)-1
    isolate(selected)
    frame(selected, .87, (.65, -1, .42))


def hops():
    # Select two neighbouring poles and the complete original leaf and hop
    # components around them from the mature field layer.
    pole1, pole2 = objects("wood.118", "wood.111")
    leaves, fruit = objects("leaves.024", "hop")
    selected = [pole1, pole2, leaves, fruit]
    isolate(selected, 219)
    for obj in (leaves, fruit):
        obj.data = obj.data.copy()
        crop_components(obj, lambda v: -.91 < v.x < -.25 and -.94 < v.y < -.60, enlarge=2.35)
    selected = [bake(obj) for obj in selected]
    pts = points_for(selected)
    pivot = sum(pts, Vector()) / len(pts)
    stretch = Matrix.Identity(4)
    stretch[0][0] = 1.55
    stretch[1][1] = 1.28
    for obj in selected:
        obj.matrix_world = Matrix.Translation(pivot) * stretch * Matrix.Translation(-pivot) * obj.matrix_world
    for name in ("hop_leaf", "hop_leaf2"):
        mat = bpy.data.materials.get(name)
        if mat:
            mat.diffuse_intensity = .95
            mat.emit = .10
    isolate(selected)
    frame(selected, .88, (.15, -1, .16))


def bath():
    water, stone = objects("waterplane", "Grid.007")
    isolate([water, stone], 1)
    mat = water.data.materials[0]
    if mat.use_nodes:
        nodes = mat.node_tree.nodes
        links = mat.node_tree.links
        diffuse = nodes.new("ShaderNodeBsdfDiffuse")
        diffuse.inputs["Color"].default_value = (.085, .15, .20, 1)
        mix = next(n for n in nodes if n.type == "MIX_SHADER")
        mix.inputs[0].default_value = .30
        links.new(diffuse.outputs[0], mix.inputs[1])
        for node in nodes:
            if node.type == "BSDF_GLOSSY":
                node.inputs["Color"].default_value = (.085, .17, .24, 1)
                node.inputs["Roughness"].default_value = .38
            elif node.type == "BSDF_GLASS":
                node.inputs["Color"].default_value = (.075, .15, .20, 1)
                node.inputs["Roughness"].default_value = .22
        wave = next(n for n in nodes if n.type == "TEX_WAVE")
        output = next(n for n in nodes if n.type == "OUTPUT_MATERIAL")
        scale = nodes.new("ShaderNodeMath")
        scale.operation = "MULTIPLY"
        scale.inputs[1].default_value = .20
        links.new(wave.outputs["Fac"], scale.inputs[0])
        links.new(scale.outputs[0], output.inputs["Displacement"])
    # Retain just the original paving and the pool; the camera crops the
    # nearest corner so the blue water and coping fill the button.
    frame([water, stone], direction=(.85, -1, .67), centre=(.24, -.09, .08), span=.83)


def road():
    selected = objects("ACGround", "AGround") if ICON == "015" else objects("ACGround")
    isolate(selected, 0)
    for obj in selected:
        mesh = obj.data
        mesh.uv_textures.new(name="Icon stencil")
        uv = mesh.uv_layers["Icon stencil"]
        for loop in mesh.loops:
            co = mesh.vertices[loop.vertex_index].co
            uv.data[loop.index].uv = (co.y + .5, .5 - co.x)
        material = mesh.materials[0]
        stencil = material.texture_slots[0]
        stencil.texture_coords = "UV"
        stencil.uv_layer = uv.name
        stencil.texture.extension = "CLIP"
        stencil.texture.use_alpha = False
        stencil.use_stencil = False
        stencil.scale = (1, 1, 1)
        material.diffuse_color = (.63, .49, .28) if ICON == "015" else (.32, .25, .16)
        material.texture_slots[1].diffuse_color_factor = .40
        material.use_shadows = False
        material.use_cast_shadows = False
        obj.scale.x *= .55
    if ICON == "015":
        branch = selected[1]
        branch.rotation_euler.z -= math.pi / 2
        branch.location.z += .001
    SCENE.update()
    frame(selected, .99, (1, -1, 1.05))


BUILDERS = {"001": warehouse, "006": fire, "015": road,
            "018": sheep, "021": books, "024": bricks, "025": wheelbarrow,
            "038": cow, "043": road, "044": tower, "046": wheat, "047": windmill,
            "053": barracks, "066": weaponsmith, "067": foundry, "069": hops, "087": bath}

restore_images()
BUILDERS[ICON]()
SCENE.render.use_border = False
SCENE.render.resolution_x = SCENE.render.resolution_y = 92
SCENE.render.resolution_percentage = 100
SCENE.render.image_settings.file_format = "PNG"
SCENE.render.image_settings.color_mode = "RGBA"
SCENE.render.alpha_mode = "TRANSPARENT"
SCENE.render.use_antialiasing = True
SCENE.render.antialiasing_samples = "16"
SCENE.render.use_stamp = False
if SCENE.render.engine == "CYCLES":
    SCENE.cycles.device = "CPU"
    SCENE.cycles.samples = 64
SCENE.render.filepath = OPTIONS["output"]
bpy.ops.render.render(write_still=True)
