# SPDX-License-Identifier: GPL-2.0-or-later
"""The doctor's house with a sign of its time: a dark mortar and pestle on the banners of both
gables, the apothecaries' sign of about 1650 to 1800.

Dauerflucher's model (uh-gfx pioneer-static/doctor.blend) has a red cross there, the emblem of
1863, which is protected. The cross is left out and its white cloth made wider; the rest of the
model, its materials, light and camera stay as they are (framing and double size as in the
fork's development/render_hd_doctor.py).

blender-2.79b -b doctor.blend --disable-autoexec --python render.py -- OUT [ANGLES]
"""
import math
import os
import sys

import bpy
from mathutils import Vector

X, GABLE = -.335, .904   # where the banners hung, on both gables (y = +-GABLE)


def paint(name, color, spec=.0):
    mat = bpy.data.materials.new(name)
    mat.diffuse_color, mat.diffuse_intensity = color, 1.0
    mat.specular_intensity, mat.specular_hardness = spec, 40
    return mat


class Sign:
    """Faces given on a gable: u to the right as seen from outside, z up, d outward."""

    def __init__(self):
        self.verts, self.faces, self.mats, self.index = [], [], [], []

    def slab(self, outline, d0, d1, mat):
        if mat not in self.mats:
            self.mats.append(mat)
        k = self.mats.index(mat)
        for side in (-1, 1):
            n, at = len(outline), len(self.verts)
            for d in (d0, d1):
                for u, z in outline:
                    self.verts.append((X - side * u, side * (GABLE + d), z))
            front = list(range(at + n, at + 2 * n))
            self.faces.append(front if side < 0 else front[::-1])
            self.index.append(k)
            for i in range(n):
                j = (i + 1) % n
                quad = [at + i, at + j, at + n + j, at + n + i]
                self.faces.append(quad if side < 0 else quad[::-1])
                self.index.append(k)

    def create(self):
        mesh = bpy.data.meshes.new('doctor sign')
        mesh.from_pydata(self.verts, [], self.faces)
        for mat in self.mats:
            mesh.materials.append(mat)
        for polygon, k in zip(mesh.polygons, self.index):
            polygon.material_index = k
        mesh.update()
        obj = bpy.data.objects.new('doctor sign', mesh)
        bpy.context.scene.objects.link(obj)
        obj.layers = bpy.data.objects['banners'].layers
        return obj


def strip(points, width):
    """A band along points (u, z), its width at each end and between."""
    left, right = [], []
    for i, p in enumerate(points):
        a, b = points[max(0, i - 1)], points[min(len(points) - 1, i + 1)]
        t = Vector((b[0] - a[0], b[1] - a[1])).normalized()
        w = width(i / (len(points) - 1)) / 2 if callable(width) else width / 2
        left.append((p[0] - t.y * w, p[1] + t.x * w))
        right.append((p[0] + t.y * w, p[1] - t.x * w))
    return left[::-1] + right


def bold_mortar(sign, u, z, s, d, mat):
    """A mortar and its pestle, s wide, its middle at (u, z): plain, to read on the small house."""
    def at(points):
        return [(u + a * s, z + b * s) for a, b in points]
    sign.slab(strip(at([(-.02, .05), (.30, .62)]), lambda t: s * (.13 + .08 * t)), d, d + .014, mat)
    sign.slab(at([(.50, .22), (.50, .07), (.41, .07), (.31, -.28), (.13, -.36), (.13, -.43), (.33, -.49), (.33, -.60),
                  (-.33, -.60), (-.33, -.49), (-.13, -.43), (-.13, -.36), (-.31, -.28), (-.41, .07), (-.50, .07), (-.50, .22)]),
              d + .014, d + .034, mat)


def widen_banners(factor):
    """The cloth on both gables wider about its middle (the mesh's y runs along the gable)."""
    vertices = bpy.data.objects['banners'].data.vertices
    across = [v.co.y for v in vertices]
    middle = (min(across) + max(across)) / 2
    for v in vertices:
        v.co.y = middle + (v.co.y - middle) * factor


def build():
    scene = bpy.context.scene
    scene.objects.unlink(bpy.data.objects['Plane'])   # the red cross
    widen_banners(1.55)
    sign = Sign()
    bold_mortar(sign, 0, 1.17, .44, .006, paint('dark paint', (.035, .016, .008)))
    sign.create()


def main():
    args = sys.argv[sys.argv.index('--') + 1:]
    out, angles = os.path.abspath(args[0]), [int(a) for a in (args[1] if len(args) > 1 else '45,135,225,315').split(',')]
    resources = os.path.join(os.path.dirname(bpy.data.filepath), 'doctor-resources')
    for image in bpy.data.images:
        path = os.path.join(resources, os.path.basename(image.filepath))
        if image.source == 'FILE' and not image.packed_file and os.path.isfile(path):
            image.filepath = path
            image.reload()
    build()
    for material in bpy.data.materials:   # the native double size, as the fork's render_hd_doctor.py
        if not material.strand.use_blender_units:
            material.strand.root_size *= 2
            material.strand.tip_size *= 2
    scene = bpy.context.scene
    scene.camera.data.sensor_fit = 'VERTICAL'
    scene.camera.data.ortho_scale *= 160 / 128
    scene.camera.data.shift_y *= 128 / 160
    render = scene.render
    render.resolution_x, render.resolution_y, render.resolution_percentage = 384, 320, 100
    render.image_settings.file_format, render.image_settings.color_mode = 'PNG', 'RGBA'
    render.alpha_mode, render.use_stamp = 'TRANSPARENT', False
    render.use_antialiasing, render.antialiasing_samples = True, '16'
    render.threads_mode, render.threads = 'FIXED', 3
    rig = scene.camera.parent
    turn = rig.rotation_euler.z
    for index, angle in enumerate((45, 135, 225, 315)):
        if angle in angles:
            rig.rotation_euler.z = turn - math.radians(index * 90)
            scene.update()
            render.filepath = os.path.join(out, '%d.png' % angle)
            bpy.ops.render.render(write_still=True)


main()
