#!/usr/bin/env python3
"""Render the Lamp Table dice cup with Blender (bpy).

Run from the repo root:

    blender -b -P tools/blender/cup.py

Writes transparent PNGs to tools/blender/out/, then WebP with real alpha
under assets/props/. Rest pose plus pour tilts, lit from the upper left.
"""

from __future__ import annotations

import math
import os
import subprocess
import sys

import bpy
from mathutils import Euler, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_PNG = os.path.join(ROOT, "tools", "blender", "out")
OUT_WEBP = os.path.join(ROOT, "assets", "props")
RENDER_PX = 256
WEBP_QUALITY = 80

# Rest, then the pour: rattle, lip tip, recover. Flutter picks by pour t.
POUR_TILTS = (0.00, 0.06, -0.05, 0.18, 0.42, 0.22, 0.04)


def _clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _look_at(obj, target):
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def _walnut():
    mat = bpy.data.materials.new("Walnut")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    wave = nodes.new("ShaderNodeTexWave")
    noise = nodes.new("ShaderNodeTexNoise")
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    wave.wave_type = "BANDS"
    wave.bands_direction = "Z"
    wave.inputs["Scale"].default_value = 7.5
    wave.inputs["Distortion"].default_value = 4.2
    wave.inputs["Detail"].default_value = 3.0
    noise.inputs["Scale"].default_value = 18.0
    noise.inputs["Detail"].default_value = 6.0
    mix.inputs["Factor"].default_value = 0.35
    mix.inputs["A"].default_value = (0.18, 0.08, 0.035, 1)
    mix.inputs["B"].default_value = (0.38, 0.20, 0.09, 1)
    links.new(wave.outputs["Color"], mix.inputs["Factor"])
    links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.42
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.12
        bsdf.inputs["Coat Roughness"].default_value = 0.28
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _leather():
    mat = bpy.data.materials.new("Leather")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.16, 0.07, 0.035, 1)
    bsdf.inputs["Roughness"].default_value = 0.62
    return mat


def _brass():
    mat = bpy.data.materials.new("Brass")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.72, 0.52, 0.22, 1)
    bsdf.inputs["Metallic"].default_value = 1.0
    bsdf.inputs["Roughness"].default_value = 0.28
    return mat


def _build_cup():
    bpy.ops.mesh.primitive_cylinder_add(
        radius=1.02, depth=2.28, vertices=64, location=(0, 0, 0)
    )
    cup = bpy.context.active_object
    cup.name = "Cup"
    bpy.ops.mesh.primitive_cylinder_add(
        radius=0.80, depth=2.10, vertices=64, location=(0, 0, 0.16)
    )
    inner = bpy.context.active_object
    inner.name = "CupHollow"
    bpy.context.view_layer.objects.active = cup
    boolean = cup.modifiers.new("Hollow", "BOOLEAN")
    boolean.operation = "DIFFERENCE"
    boolean.object = inner
    boolean.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier="Hollow")
    bpy.data.objects.remove(inner, do_unlink=True)

    bevel = cup.modifiers.new("Rim", "BEVEL")
    bevel.width = 0.035
    bevel.segments = 3
    bevel.limit_method = "ANGLE"
    bpy.ops.object.modifier_apply(modifier="Rim")
    cup.data.materials.append(_walnut())
    bpy.ops.object.shade_smooth()

    # Leather collar just under the lip.
    bpy.ops.mesh.primitive_cylinder_add(
        radius=1.045, depth=0.16, vertices=64, location=(0, 0, 0.98)
    )
    collar = bpy.context.active_object
    collar.name = "Collar"
    collar.data.materials.append(_leather())
    collar.parent = cup

    # Brass emblem on the camera-facing wall.
    bpy.ops.mesh.primitive_cylinder_add(
        radius=0.34, depth=0.045, vertices=48, location=(0, -1.03, 0.08)
    )
    badge = bpy.context.active_object
    badge.name = "Emblem"
    badge.rotation_euler = Euler((math.pi / 2, 0, 0), "XYZ")
    badge.data.materials.append(_brass())
    badge.parent = cup

    # Three small brass pips under the disk so the emblem reads at tray size.
    for i, x in enumerate((-0.12, 0.0, 0.12)):
        bpy.ops.mesh.primitive_uv_sphere_add(
            radius=0.035, location=(x, -1.06, -0.16), segments=12, ring_count=8
        )
        pip = bpy.context.active_object
        pip.name = f"EmblemPip{i}"
        pip.data.materials.append(_brass())
        pip.parent = cup

    return cup


def _setup_world_and_lights():
    scene = bpy.context.scene
    world = bpy.data.worlds.new("LampWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.18, 0.12, 0.07, 1)
    bg.inputs["Strength"].default_value = 0.16

    key = bpy.data.lights.new("Key", "AREA")
    key.energy = 460
    key.color = (1.0, 0.86, 0.64)
    key.size = 3.2
    key_obj = _link(bpy.data.objects.new("Key", key))
    key_obj.location = (-3.6, -2.4, 4.4)
    _look_at(key_obj, (0, 0, 0.2))

    fill = bpy.data.lights.new("Fill", "AREA")
    fill.energy = 80
    fill.color = (0.72, 0.78, 0.70)
    fill.size = 4.2
    fill_obj = _link(bpy.data.objects.new("Fill", fill))
    fill_obj.location = (3.0, 1.6, 1.4)
    _look_at(fill_obj, (0, 0, 0))

    bounce = bpy.data.lights.new("Bounce", "AREA")
    bounce.energy = 36
    bounce.color = (0.55, 0.72, 0.58)
    bounce.size = 3.4
    bounce_obj = _link(bpy.data.objects.new("Bounce", bounce))
    bounce_obj.location = (0.2, 0.1, -2.6)
    _look_at(bounce_obj, (0, 0, 0))


def _setup_camera():
    cam = bpy.data.cameras.new("Cam")
    cam.type = "PERSP"
    cam.lens = 58
    cam_obj = _link(bpy.data.objects.new("Cam", cam))
    cam_obj.location = (2.05, -3.85, 1.22)
    _look_at(cam_obj, (0, 0, 0.12))
    bpy.context.scene.camera = cam_obj


def _setup_render():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 32
    scene.eevee.use_gtao = True
    scene.render.resolution_x = RENDER_PX
    scene.render.resolution_y = RENDER_PX
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.exposure = 0.08

    inner = bpy.data.lights.new("Inner", "POINT")
    inner.energy = 55
    inner.color = (1.0, 0.82, 0.58)
    inner_obj = _link(bpy.data.objects.new("Inner", inner))
    inner_obj.location = (0.0, 0.0, 0.55)


def _to_webp(png_path, webp_path):
    os.makedirs(os.path.dirname(webp_path), exist_ok=True)
    cmd = [
        "ffmpeg",
        "-y",
        "-i",
        png_path,
        "-c:v",
        "libwebp",
        "-quality",
        str(WEBP_QUALITY),
        "-compression_level",
        "6",
        "-pix_fmt",
        "yuva420p",
        webp_path,
    ]
    subprocess.check_call(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def _render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def main():
    os.makedirs(OUT_PNG, exist_ok=True)
    os.makedirs(OUT_WEBP, exist_ok=True)
    _clear()
    cup = _build_cup()
    _setup_world_and_lights()
    _setup_camera()
    _setup_render()

    cup.rotation_mode = "XYZ"
    cup.rotation_euler = Euler((0.0, 0.0, 0.18), "XYZ")
    png = os.path.join(OUT_PNG, "cup_rest.png")
    _render(png)
    _to_webp(png, os.path.join(OUT_WEBP, "cup_rest.webp"))

    for i, tilt in enumerate(POUR_TILTS):
        cup.rotation_euler = Euler((tilt, 0.0, 0.18 + tilt * 0.15), "XYZ")
        bpy.context.view_layer.update()
        png = os.path.join(OUT_PNG, f"cup_pour_{i:02d}.png")
        _render(png)
        _to_webp(png, os.path.join(OUT_WEBP, f"cup_pour_{i:02d}.webp"))

    total = 0
    for name in os.listdir(OUT_WEBP):
        if name.startswith("cup_") and name.endswith(".webp"):
            total += os.path.getsize(os.path.join(OUT_WEBP, name))
    print(f"CUP_WEBP_BYTES {total}")
    print(f"CUP_WEBP_KB {total / 1024:.1f}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"CUP_RENDER_FAILED {exc}", file=sys.stderr)
        raise
