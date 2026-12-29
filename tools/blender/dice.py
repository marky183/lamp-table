#!/usr/bin/env python3
"""Render Lamp Table ivory dice sprites with Blender (bpy).

Run from the repo root:

    blender -b -P tools/blender/dice.py

Writes transparent PNGs to tools/blender/out/, then converts them to WebP
under assets/dice/. Re-running the script rebuilds every sprite.

The die is a rounded cube with drilled pips, lit by a warm key from the
upper left to match the table lamp. Resting faces are shot at a slight
3/4 angle. Tumble frames step through combined rotations so the roll
animation can pick the nearest pose, then land on the engine face.
"""

from __future__ import annotations

import json
import math
import os
import shutil
import subprocess
import sys

import bpy
from mathutils import Euler, Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_PNG = os.path.join(ROOT, "tools", "blender", "out")
OUT_WEBP = os.path.join(ROOT, "assets", "dice")
RENDER_PX = 192
WEBP_QUALITY = 78

# Opposite faces sum to 7. +Z=1, -Z=6, +Y=2, -Y=5, +X=3, -X=4.
# Rotations that put each value on +Z, measured from zero-yaw renders.
FACE_EULER = {
    1: (0.0, 0.0, 0.0),
    2: (math.pi / 2, 0.0, 0.0),
    3: (0.0, -math.pi / 2, 0.0),
    4: (0.0, math.pi / 2, 0.0),
    5: (-math.pi / 2, 0.0, 0.0),
    6: (math.pi, 0.0, 0.0),
}

# Kept-row dice sit a little more turned than tray dice.
KEPT_YAW = 0.42
REST_YAW = 0.18

TUMBLE_COUNT = 32


def _clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def _look_at(obj, target):
    direction = Vector(target) - obj.location
    obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()


def _link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def _ivory_material():
    mat = bpy.data.materials.new("Ivory")
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()
    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    noise = nodes.new("ShaderNodeTexNoise")
    ramp = nodes.new("ShaderNodeValToRGB")
    mix = nodes.new("ShaderNodeMix")
    mix.data_type = "RGBA"
    noise.inputs["Scale"].default_value = 18.0
    noise.inputs["Detail"].default_value = 8.0
    noise.inputs["Roughness"].default_value = 0.55
    ramp.color_ramp.elements[0].position = 0.35
    ramp.color_ramp.elements[0].color = (0.86, 0.78, 0.62, 1)
    ramp.color_ramp.elements[1].position = 0.72
    ramp.color_ramp.elements[1].color = (0.96, 0.91, 0.80, 1)
    mix.inputs["Factor"].default_value = 0.22
    mix.inputs["A"].default_value = (0.93, 0.87, 0.74, 1)
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], mix.inputs["B"])
    links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.34
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.42
    if "Subsurface Weight" in bsdf.inputs:
        bsdf.inputs["Subsurface Weight"].default_value = 0.12
        bsdf.inputs["Subsurface Radius"].default_value = (0.8, 0.5, 0.3)
    if "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.08
        bsdf.inputs["Coat Roughness"].default_value = 0.25
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    return mat


def _pip_material():
    mat = bpy.data.materials.new("Pip")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    # Near-black walnut so a pip still reads at kept-row size.
    bsdf.inputs["Base Color"].default_value = (0.008, 0.004, 0.003, 1)
    bsdf.inputs["Roughness"].default_value = 0.78
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.18
    return mat


def _pip_points(face):
    o = 0.40
    table = {
        1: [(0.0, 0.0)],
        2: [(-o, -o), (o, o)],
        3: [(-o, -o), (0.0, 0.0), (o, o)],
        4: [(-o, -o), (-o, o), (o, -o), (o, o)],
        5: [(-o, -o), (-o, o), (0.0, 0.0), (o, -o), (o, o)],
        6: [(-o, -o), (-o, 0.0), (-o, o), (o, -o), (o, 0.0), (o, o)],
    }
    return table[face]


def _face_pip_locations(face):
    pts = _pip_points(face)
    out = []
    for u, v in pts:
        if face == 1:
            out.append((u, v, 1.0))
        elif face == 6:
            out.append((u, -v, -1.0))
        elif face == 2:
            out.append((u, 1.0, -v))
        elif face == 5:
            out.append((u, -1.0, v))
        elif face == 3:
            out.append((1.0, -u, v))
        elif face == 4:
            out.append((-1.0, u, v))
    return out


def _build_die():
    bpy.ops.mesh.primitive_cube_add(size=2.0, location=(0, 0, 0))
    die = bpy.context.active_object
    die.name = "Die"
    bevel = die.modifiers.new("Bevel", "BEVEL")
    bevel.width = 0.16
    bevel.segments = 5
    bevel.limit_method = "ANGLE"
    bpy.context.view_layer.objects.active = die
    bpy.ops.object.modifier_apply(modifier="Bevel")

    ivory = _ivory_material()
    pip_mat = _pip_material()
    die.data.materials.append(ivory)

    cutters = []
    for face in range(1, 7):
        for loc in _face_pip_locations(face):
            # Sit the cutter slightly outside the face so the hole reads as drilled.
            ox, oy, oz = loc
            length = math.sqrt(ox * ox + oy * oy + oz * oz) or 1.0
            drilled = (
                ox + ox / length * 0.018,
                oy + oy / length * 0.018,
                oz + oz / length * 0.018,
            )
            bpy.ops.mesh.primitive_uv_sphere_add(
                radius=0.188, location=drilled, segments=20, ring_count=14
            )
            cutter = bpy.context.active_object
            cutter.data.materials.append(pip_mat)
            cutters.append(cutter)

    bpy.ops.object.select_all(action="DESELECT")
    for cutter in cutters:
        cutter.select_set(True)
    bpy.context.view_layer.objects.active = cutters[0]
    bpy.ops.object.join()
    joined = bpy.context.active_object
    joined.name = "PipCutters"

    bpy.context.view_layer.objects.active = die
    boolean = die.modifiers.new("Pips", "BOOLEAN")
    boolean.operation = "DIFFERENCE"
    boolean.object = joined
    boolean.solver = "EXACT"
    bpy.ops.object.modifier_apply(modifier="Pips")
    bpy.data.objects.remove(joined, do_unlink=True)

    # Boolean leaves ivory walls. Seat a dark insert so the pit reads as ink.
    for face in range(1, 7):
        for loc in _face_pip_locations(face):
            ox, oy, oz = loc
            length = math.sqrt(ox * ox + oy * oy + oz * oz) or 1.0
            inset = (
                ox - ox / length * 0.055,
                oy - oy / length * 0.055,
                oz - oz / length * 0.055,
            )
            bpy.ops.mesh.primitive_uv_sphere_add(
                radius=0.162, location=inset, segments=18, ring_count=12
            )
            pip = bpy.context.active_object
            pip.data.materials.append(pip_mat)
            pip.parent = die

    # Shade smooth on the rounded rim; keep faces readable.
    bpy.context.view_layer.objects.active = die
    bpy.ops.object.shade_smooth()
    die.data.use_auto_smooth = True
    die.data.auto_smooth_angle = math.radians(40)
    return die


def _setup_world_and_lights():
    scene = bpy.context.scene
    world = bpy.data.worlds.new("LampWorld")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.18, 0.12, 0.07, 1)
    bg.inputs["Strength"].default_value = 0.18

    key = bpy.data.lights.new("Key", "AREA")
    key.energy = 280
    key.color = (1.0, 0.86, 0.64)
    key.size = 2.8
    key_obj = _link(bpy.data.objects.new("Key", key))
    key_obj.location = (-3.4, -2.2, 4.6)
    _look_at(key_obj, (0, 0, 0))

    fill = bpy.data.lights.new("Fill", "AREA")
    fill.energy = 90
    fill.color = (0.72, 0.78, 0.70)
    fill.size = 4.0
    fill_obj = _link(bpy.data.objects.new("Fill", fill))
    fill_obj.location = (3.2, 1.4, 1.6)
    _look_at(fill_obj, (0, 0, 0))

    bounce = bpy.data.lights.new("Bounce", "AREA")
    bounce.energy = 40
    bounce.color = (0.55, 0.72, 0.58)
    bounce.size = 3.5
    bounce_obj = _link(bpy.data.objects.new("Bounce", bounce))
    bounce_obj.location = (0.4, 0.2, -2.8)
    _look_at(bounce_obj, (0, 0, 0))


def _setup_camera():
    cam = bpy.data.cameras.new("Cam")
    cam.type = "PERSP"
    cam.lens = 62
    cam_obj = _link(bpy.data.objects.new("Cam", cam))
    cam_obj.location = (1.85, -2.15, 4.55)
    _look_at(cam_obj, (0, 0, 0.0))
    bpy.context.scene.camera = cam_obj
    return cam_obj


def _setup_render():
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.eevee.taa_render_samples = 32
    scene.eevee.use_gtao = True
    scene.eevee.gtao_distance = 0.4
    scene.render.resolution_x = RENDER_PX
    scene.render.resolution_y = RENDER_PX
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.compression = 15
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "None"
    scene.view_settings.exposure = -0.15


def _render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def _set_euler(die, rx, ry, rz):
    die.rotation_mode = "XYZ"
    die.rotation_euler = Euler((rx, ry, rz), "XYZ")
    bpy.context.view_layer.update()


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


def main():
    os.makedirs(OUT_PNG, exist_ok=True)
    os.makedirs(OUT_WEBP, exist_ok=True)
    _clear()
    die = _build_die()
    _setup_world_and_lights()
    _setup_camera()
    _setup_render()

    manifest = {"rest": {}, "kept": {}, "tumble": []}
    preview = os.environ.get("DICE_PREVIEW") == "1"
    preview_faces = {1, 5, 6}

    for face, euler in FACE_EULER.items():
        if preview and face not in preview_faces:
            continue
        rx, ry, rz = euler
        _set_euler(die, rx, ry, rz + REST_YAW)
        png = os.path.join(OUT_PNG, f"rest_{face}.png")
        _render(png)
        webp = os.path.join(OUT_WEBP, f"rest_{face}.webp")
        _to_webp(png, webp)
        manifest["rest"][str(face)] = f"assets/dice/rest_{face}.webp"

        _set_euler(die, rx, ry, rz + KEPT_YAW)
        png = os.path.join(OUT_PNG, f"kept_{face}.png")
        _render(png)
        webp = os.path.join(OUT_WEBP, f"kept_{face}.webp")
        _to_webp(png, webp)
        manifest["kept"][str(face)] = f"assets/dice/kept_{face}.webp"

    tumble_n = 0 if preview else TUMBLE_COUNT
    for i in range(tumble_n):
        t = i / TUMBLE_COUNT
        rx = t * math.tau * 1.00
        ry = t * math.tau * 0.62
        rz = t * math.tau * 0.38
        _set_euler(die, rx, ry, rz)
        png = os.path.join(OUT_PNG, f"tumble_{i:02d}.png")
        _render(png)
        webp = os.path.join(OUT_WEBP, f"tumble_{i:02d}.webp")
        _to_webp(png, webp)
        manifest["tumble"].append(
            {
                "i": i,
                "rx": rx,
                "ry": ry,
                "rz": rz,
                "asset": f"assets/dice/tumble_{i:02d}.webp",
            }
        )

    manifest_path = os.path.join(OUT_WEBP, "manifest.json")
    with open(manifest_path, "w", encoding="utf-8") as fh:
        json.dump(manifest, fh, indent=2)
        fh.write("\n")

    total = 0
    for name in os.listdir(OUT_WEBP):
        if name.endswith(".webp"):
            total += os.path.getsize(os.path.join(OUT_WEBP, name))
    print(f"DICE_WEBP_BYTES {total}")
    print(f"DICE_WEBP_KB {total / 1024:.1f}")


if __name__ == "__main__":
    try:
        main()
    except Exception as exc:
        print(f"DICE_RENDER_FAILED {exc}", file=sys.stderr)
        raise
