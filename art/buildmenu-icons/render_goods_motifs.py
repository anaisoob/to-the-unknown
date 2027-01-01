# SPDX-License-Identifier: GPL-2.0-or-later
"""Blender 4.5: build-menu icons that had no scene of their own left (see README.md), at 92 px.

019, 022, 037, 040, 062 and 063 were the same pictures as the goods icons 015, 017, 032, 038,
060 and 055 in Unknown Horizons; they are those goods' new motifs from
art/resource-icon-reconstructions, rendered at the build menu's size. 009 is the goods deer
(013) cut to a head and neck. 020 (hoe) and 042 (staff of Asclepius) are modelled here.

    blender -b --factory-startup --python art/buildmenu-icons/render_goods_motifs.py -- --out DIR
"""
import argparse
import sys
from math import pi, cos, sin, radians
from pathlib import Path

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = Path(__file__).resolve().parent
GOODS = HERE.parent / "resource-icon-reconstructions"
SIZE = 92


def load(path, **replace):
    source = path.read_text()
    for old, new in replace.items():
        assert old in source, old
        source = source.replace(old, new)
    module = {"__name__": "icons", "__file__": str(path)}
    exec(compile(source, str(path), "exec"), module)
    return module


# the goods' scripts, render.py made to draw at the build menu's size
GOODS_MAIN = load(GOODS / "render.py", **{
    "scene.render.resolution_x = scene.render.resolution_y = 64":
    f"scene.render.resolution_x = scene.render.resolution_y = {SIZE}"})
GOODS_EXTRA = load(GOODS / "render_extra.py")
material, camera_for, light = GOODS_MAIN["material"], GOODS_MAIN["camera_for"], GOODS_MAIN["light"]
rounded_curve, soft_edges = GOODS_MAIN["rounded_curve"], GOODS_MAIN["soft_edges"]

# build-menu icon: (script, goods icon or setup) for the shared pictures
SHARED = {"019": (GOODS_MAIN, "015"), "063": (GOODS_MAIN, "055"), "022": (GOODS_EXTRA, "017a"),
          "037": (GOODS_EXTRA, "032a"), "040": (GOODS_EXTRA, "038d"), "062": (GOODS_EXTRA, "060a")}


def deer_head():
    """The goods deer (Quaternius's Stag, CC0) cut by a slanted plane behind the neck."""
    bpy.ops.import_scene.gltf(filepath=str(HERE.parent / "resource-icons/models/quaternius-stag.glb"))
    coat = material("Warm red deer coat", "744929", .88, "a3784c", 2.8)
    chin = material("Pale throat and belly", "83694e", .87, "b69b74", 3.2)
    markings = material("Deep brown markings", "443223", .86, "69513a", 3)
    hooves = material("Dark hooves", "312820", .81)
    eyes = material("Dark nose and eyes", "201914", .62)
    antler = material("Weathered antler bone", "75614a", .84, "c1aa89", 7)
    for name, palette in {"Stag": (chin, coat, markings, hooves, eyes), "Stag_Horns": (antler,)}.items():
        imported = bpy.data.objects[name]
        geometry = imported.data.copy()
        geometry.transform(imported.matrix_world)
        if name == "Stag":
            bm = bmesh.new()
            bm.from_mesh(geometry)
            cut = bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:],
                                         plane_co=Vector((0, -1.35, 2.75)),
                                         plane_no=Vector((0, -1, .8)).normalized(), clear_inner=True)
            edges = [e for e in cut["geom_cut"] if isinstance(e, bmesh.types.BMEdge)]
            for face in bmesh.ops.edgenet_fill(bm, edges=edges)["faces"]:
                face.material_index = 1
            bm.to_mesh(geometry)
            bm.free()
        for index, mat in enumerate(palette):
            geometry.materials[index] = mat
        for face in geometry.polygons:
            face.use_smooth = True
        obj = bpy.data.objects.new(f"Icon {name}", geometry)
        bpy.context.collection.objects.link(obj)
    for obj in list(bpy.context.scene.objects):
        if not obj.name.startswith("Icon "):
            bpy.data.objects.remove(obj, do_unlink=True)


def plate(name, outline, thickness, mat, matrix):
    bm = bmesh.new()
    face = bm.faces.new([bm.verts.new((x, 0, z)) for x, z in outline])
    extruded = bmesh.ops.extrude_face_region(bm, geom=[face])
    for v in extruded["geom"]:
        if isinstance(v, bmesh.types.BMVert):
            v.co.y += thickness
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.transform(matrix)
    mesh.materials.append(mat)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    soft_edges(obj, .008)


def hoe():
    wood = material("Worn ash handle", "7a5a3a", .74, "a3845c", 9)
    iron = material("Dark forged iron", "3b3d42", .55, "5c6068", 18)
    edge = material("Ground steel edge", "8d939b", .38, "b7bcc2", 30)
    for mat in (iron, edge):
        mat.node_tree.nodes["Principled BSDF"].inputs["Metallic"].default_value = .7
    handle = rounded_curve("Handle", [(-.32, 0, -.04), (-.08, 0, .14), (.14, 0, .26), (.30, 0, .40),
                                      (.42, 0, .62)], .052, wood)
    for point, radius in zip(handle.bezier_points, (1.15, 1.05, 1, .95, .9)):
        point.radius = radius
    blade = Matrix.Rotation(radians(28), 4, "Z") @ Matrix.Translation((-.42, -.02, 0)) @ Matrix.Scale(1.3, 4)
    plate("Blade", [(-.17, -.50), (.17, -.50), (.13, -.12), (.04, -.03), (-.04, -.03), (-.13, -.12)],
          .035, iron, blade)
    plate("Edge", [(-.171, -.505), (.171, -.505), (.165, -.45), (-.165, -.45)], .037, edge,
          blade @ Matrix.Translation((0, -.001, 0)))
    rounded_curve("Socket", [(-.43, 0, -.10), (-.34, 0, -.02)], .07, iron)


def staff():
    wood = material("Polished olive staff", "6b4a2c", .6, "94703f", 8)
    skin = material("Dark snake skin", "2a3324", .45, "4d5a3c", 40)
    axis = Vector((.24, 0, -1)).normalized()
    top = Vector((-.12, 0, .95))
    bottom = top + axis * 1.95
    rod = rounded_curve("Staff", [top, (top + bottom) / 2, bottom], .04, wood)
    for point, radius in zip(rod.bezier_points, (1.15, 1, .85)):
        point.radius = radius
    side = Vector((1, 0, .24)).normalized()
    depth = Vector((0, 1, 0))
    coil = []
    for i in range(23):
        t = i / 22
        angle = 2 * pi * 2.2 * t + pi / 2
        r = .30 * (1 - .3 * t)
        coil.append(top + axis * (.18 + 1.55 * t) + side * (r * cos(angle)) + depth * (r * sin(angle)))
    head = coil[0] + Vector((-.13, -.05, .08))
    snake = rounded_curve("Snake", [head] + coil, .075, skin)
    count = len(snake.bezier_points)
    for k, point in enumerate(snake.bezier_points):
        point.radius = 1.25 if k == 0 else max(.25, 1 - .75 * (k / count) ** 1.5)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=.10, location=head + Vector((-.04, 0, .02)))
    bpy.context.object.scale = (1.35, .9, .8)
    bpy.context.object.data.materials.append(skin)
    bpy.ops.object.shade_smooth()


OWN = {"009": (deer_head, (-.75, -1, .20), [((-4.2, -7.5, 12.5), 1850, 5.3)], .38),
       "020": (hoe, (0, -1, .25), [((-2.6, -3.4, 4.8), 520, 3.0), ((2.4, .6, 3.0), 110, 2.1)], .34),
       "042": (staff, (0, -1, .15), [((-2.6, -3.4, 4.8), 520, 3.0), ((2.4, .6, 3.0), 110, 2.1)], .34)}


def render_own(icon, out):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    builder, view, lights, ambient = OWN[icon]
    builder()
    camera_for(scene, Vector(view).normalized(), .96 if icon == "009" else .94, 0)
    for k, (location, energy, size) in enumerate(lights):
        light(scene, f"Light {k}", location, energy, size)
    scene.world = bpy.data.worlds.new("Ambient light")
    scene.world.use_nodes = True
    background = scene.world.node_tree.nodes["Background"]
    background.inputs["Color"].default_value = (.78, .78, .78, 1)
    background.inputs["Strength"].default_value = ambient
    scene.view_settings.view_transform = "Standard"
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.render.resolution_x = scene.render.resolution_y = SIZE
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(out / f"{icon}@2x.png")
    bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--icon", action="append", choices=sorted(set(SHARED) | set(OWN)))
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else [])
    out = args.out.resolve()
    out.mkdir(parents=True, exist_ok=True)
    for icon in args.icon or sorted(set(SHARED) | set(OWN)):
        if icon in OWN:
            render_own(icon, out)
            continue
        script, goods = SHARED[icon]
        if script is GOODS_MAIN:
            script["render"](goods, out)
            (out / f"{goods}@2x.png").rename(out / f"{icon}@2x.png")
        else:
            script["render"](goods, out, SIZE)
            (out / f"{goods}.png").rename(out / f"{icon}@2x.png")


if __name__ == "__main__":
    main()
