#!/usr/bin/env python3
"""Render Lamp Table felt backdrops with Blender (bpy).

Run from the repo root:

    blender -b -P tools/blender/table.py

Writes phone-portrait and tablet-landscape WebP backdrops under
assets/scenes/. Forest felt with nap, walnut rails with grain, and a
warm lamp falloff from the upper left. Static images; UI stays in code.
"""

from __future__ import annotations

import os
import subprocess
import sys

import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_PNG = os.path.join(ROOT, "tools", "blender", "out")
OUT_WEBP = os.path.join(ROOT, "assets", "scenes")
WEBP_QUALITY = 74

SHOTS = (
    ("table_portrait", 824, 1830),
    ("table_landscape", 1536, 1152),
)


def _clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _look_at(obj, target):
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def _felt():
    mat = bpy.data.materials.new("Felt")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    noise = nodes.new("ShaderNodeTexNoise")
    ramp = nodes.new("ShaderNodeValToRGB")
    noise.inputs["Scale"].default_value = 48.0
    noise.inputs["Detail"].default_value = 12.0
    noise.inputs["Roughness"].default_value = 0.62
    ramp.color_ramp.elements[0].position = 0.32
    ramp.color_ramp.elements[0].color = (0.07, 0.16, 0.11, 1)
    ramp.color_ramp.elements[1].position = 0.74
    ramp.color_ramp.elements[1].color = (0.16, 0.32, 0.22, 1)
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.88
    if "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = 0.35
        bsdf.inputs["Sheen Roughness"].default_value = 0.55
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _walnut():
    mat = bpy.data.materials.new("Walnut")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    wave = nodes.new("ShaderNodeTexWave")
    wave_y = nodes.new("ShaderNodeTexWave")
    noise = nodes.new("ShaderNodeTexNoise")
    mix = nodes.new("ShaderNodeMix")
    mix_grain = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    mix_grain.data_type = "FLOAT"
    wave.wave_type = "BANDS"
    wave.bands_direction = "X"
    wave.inputs["Scale"].default_value = 6.4
    wave.inputs["Distortion"].default_value = 4.2
    wave.inputs["Detail"].default_value = 6.0
    wave_y.wave_type = "BANDS"
    wave_y.bands_direction = "Y"
    wave_y.inputs["Scale"].default_value = 7.2
    wave_y.inputs["Distortion"].default_value = 5.0
    wave_y.inputs["Detail"].default_value = 6.0
    noise.inputs["Scale"].default_value = 18.0
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.55
    mix_grain.inputs["Factor"].default_value = 0.48
    links.new(wave.outputs["Fac"], mix_grain.inputs["A"])
    links.new(wave_y.outputs["Fac"], mix_grain.inputs["B"])
    mix_noise = nodes.new("ShaderNodeMix")
    mix_noise.data_type = "FLOAT"
    mix_noise.inputs["Factor"].default_value = 0.28
    links.new(mix_grain.outputs["Result"], mix_noise.inputs["A"])
    links.new(noise.outputs["Fac"], mix_noise.inputs["B"])
    mix.inputs["A"].default_value = (0.12, 0.05, 0.02, 1)
    mix.inputs["B"].default_value = (0.42, 0.22, 0.10, 1)
    links.new(mix_noise.outputs["Result"], mix.inputs["Factor"])
    links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.38
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.10
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _build_table(portrait):
    felt = _felt()
    walnut = _walnut()
    width = 4.2 if portrait else 7.4
    depth = 8.6 if portrait else 5.4
    rail = 0.42 if portrait else 0.62

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, -0.08))
    base = bpy.context.active_object
    base.name = "Rail"
    base.scale = (width + rail * 2, depth + rail * 2, 0.22)
    bpy.ops.object.transform_apply(scale=True)
    bevel = base.modifiers.new("Bevel", "BEVEL")
    bevel.width = 0.06
    bevel.segments = 3
    bpy.ops.object.modifier_apply(modifier="Bevel")
    base.data.materials.append(walnut)

    bpy.ops.mesh.primitive_cube_add(size=1.0, location=(0, 0, 0.04))
    cloth = bpy.context.active_object
    cloth.name = "Felt"
    cloth.scale = (width, depth, 0.04)
    bpy.ops.object.transform_apply(scale=True)
    cloth.data.materials.append(felt)
    return width, depth


def _setup_world_and_lights():
    scene = bpy.context.scene
    world = bpy.data.worlds.new("LampWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.10, 0.06, 0.03, 1)
    bg.inputs["Strength"].default_value = 0.22

    key = bpy.data.lights.new("Key", "AREA")
    key.energy = 520
    key.color = (1.0, 0.84, 0.60)
    key.size = 5.5
    key_obj = _link(bpy.data.objects.new("Key", key))
    key_obj.location = (-3.8, -2.6, 5.4)
    _look_at(key_obj, (0, 0, 0))

    fill = bpy.data.lights.new("Fill", "AREA")
    fill.energy = 90
    fill.color = (0.55, 0.68, 0.58)
    fill.size = 7.0
    fill_obj = _link(bpy.data.objects.new("Fill", fill))
    fill_obj.location = (3.4, 2.2, 2.4)
    _look_at(fill_obj, (0, 0, 0))


def _setup_camera(portrait, width, depth):
    cam = bpy.data.cameras.new("Cam")
    cam.type = "ORTHO"
    cam.ortho_scale = (depth + 1.15) if portrait else (width + 1.15)
    cam_obj = _link(bpy.data.objects.new("Cam", cam))
    cam_obj.location = (0.0, 0.0, 8.0)
    cam_obj.rotation_euler = (0.0, 0.0, 0.0)
    bpy.context.scene.camera = cam_obj


def _setup_render(w, h):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 24
    scene.eevee.use_gtao = True
    scene.render.resolution_x = w
    scene.render.resolution_y = h
    scene.render.film_transparent = False
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.exposure = -0.05


def _to_webp(png_path, webp_path):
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
        webp_path,
    ]
    subprocess.check_call(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def main():
    os.makedirs(OUT_PNG, exist_ok=True)
    os.makedirs(OUT_WEBP, exist_ok=True)
    total = 0
    for name, w, h in SHOTS:
        _clear()
        portrait = h > w
        width, depth = _build_table(portrait)
        _setup_world_and_lights()
        _setup_camera(portrait, width, depth)
        _setup_render(w, h)
        png = os.path.join(OUT_PNG, f"{name}.png")
        bpy.context.scene.render.filepath = png
        bpy.ops.render.render(write_still=True)
        webp = os.path.join(OUT_WEBP, f"{name}.webp")
        _to_webp(png, webp)
        total += os.path.getsize(webp)
        print(f"TABLE_SHOT {name} {os.path.getsize(webp)}")
    print(f"TABLE_WEBP_BYTES {total}")
    print(f"TABLE_WEBP_KB {total / 1024:.1f}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"TABLE_RENDER_FAILED {exc}", file=sys.stderr)
        raise
