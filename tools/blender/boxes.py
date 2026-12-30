#!/usr/bin/env python3
"""Render shelf game boxes.

    blender -b -P tools/blender/boxes.py
"""

from __future__ import annotations

import os
import subprocess

import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "tools", "blender", "out")
PROPS = os.path.join(ROOT, "assets", "props")

BOXES = {
    "box_farkle": (0.42, 0.16, 0.10),
    "box_fish": (0.16, 0.32, 0.28),
    "box_run": (0.28, 0.18, 0.12),
    "box_score": (0.36, 0.28, 0.16),
}


def clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()


def mat(name, color, rough=0.45):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    return m


def setup():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = 256
    scene.render.resolution_y = 192
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = 2.4
    cam = bpy.data.objects.new("cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (1.6, -1.8, 1.5)
    cam.rotation_euler = (1.1, 0.0, 0.7)
    scene.camera = cam
    key = bpy.data.lights.new("key", "AREA")
    key.energy = 280
    key.color = (1.0, 0.86, 0.68)
    key.size = 3
    ob = bpy.data.objects.new("key", key)
    bpy.context.collection.objects.link(ob)
    ob.location = (-1.2, -1.4, 2.6)


def box(lid):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.18))
    body = bpy.context.active_object
    body.scale = (0.9, 0.62, 0.28)
    bpy.ops.object.transform_apply(scale=True)
    body.data.materials.append(mat("walnut", (0.28, 0.14, 0.07), 0.5))
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.36))
    top = bpy.context.active_object
    top.scale = (0.92, 0.64, 0.06)
    bpy.ops.object.transform_apply(scale=True)
    top.data.materials.append(mat("lid", lid, 0.42))
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.32, 0.28))
    clasp = bpy.context.active_object
    clasp.scale = (0.12, 0.03, 0.08)
    bpy.ops.object.transform_apply(scale=True)
    clasp.data.materials.append(mat("brass", (0.72, 0.55, 0.26), 0.28))


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, lid in BOXES.items():
        clear()
        box(lid)
        setup()
        png = os.path.join(OUT, f"{name}.png")
        bpy.context.scene.render.filepath = png
        bpy.ops.render.render(write_still=True)
        subprocess.check_call(
            [
                "ffmpeg",
                "-y",
                "-i",
                png,
                "-c:v",
                "libwebp",
                "-quality",
                "80",
                "-pix_fmt",
                "yuva420p",
                os.path.join(PROPS, f"{name}.webp"),
            ],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
        )


if __name__ == "__main__":
    main()
