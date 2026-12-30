#!/usr/bin/env python3
"""Render shared card stock, Run board, and clay chips.

    blender -b -P tools/blender/cards.py

Writes WebP sprites under assets/props/. Text stays in Flutter.
"""

from __future__ import annotations

import math
import os
import subprocess

import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "tools", "blender", "out")
PROPS = os.path.join(ROOT, "assets", "props")


def _clear():
    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.object.delete()
    for block in (bpy.data.meshes, bpy.data.materials, bpy.data.lights, bpy.data.cameras):
        for item in list(block):
            block.remove(item)


def _mat(name, color, rough=0.55, spec=0.3):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (*color, 1)
    bsdf.inputs["Roughness"].default_value = rough
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = spec
    return mat


def _grain(mat, scale=18.0, strength=0.08):
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    bsdf = nodes["Principled BSDF"]
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 8
    ramp = nodes.new("ShaderNodeValToRGB")
    base = bsdf.inputs["Base Color"].default_value
    ramp.color_ramp.elements[0].color = (
        max(0, base[0] - strength),
        max(0, base[1] - strength),
        max(0, base[2] - strength),
        1,
    )
    ramp.color_ramp.elements[1].color = (
        min(1, base[0] + strength),
        min(1, base[1] + strength * 0.6),
        min(1, base[2] + strength * 0.4),
        1,
    )
    links.new(noise.outputs["Fac"], ramp.inputs["Fac"])
    links.new(ramp.outputs["Color"], bsdf.inputs["Base Color"])


def _setup(ortho, res):
    scene = bpy.context.scene
    scene.render.engine = "BLENDER_EEVEE"
    scene.render.resolution_x = res[0]
    scene.render.resolution_y = res[1]
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    world = bpy.data.worlds.new("lamp")
    scene.world = world
    world.use_nodes = True
    world.node_tree.nodes["Background"].inputs[0].default_value = (0.08, 0.04, 0.02, 1)
    world.node_tree.nodes["Background"].inputs[1].default_value = 0.4

    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam_data.ortho_scale = ortho
    cam = bpy.data.objects.new("cam", cam_data)
    bpy.context.collection.objects.link(cam)
    cam.location = (0, 0, 4)
    scene.camera = cam

    key = bpy.data.lights.new("key", "AREA")
    key.energy = 250
    key.color = (1.0, 0.86, 0.68)
    key.size = 3
    key_ob = bpy.data.objects.new("key", key)
    bpy.context.collection.objects.link(key_ob)
    key_ob.location = (-1.4, 1.6, 3.2)

    fill = bpy.data.lights.new("fill", "AREA")
    fill.energy = 60
    fill.color = (1.0, 0.72, 0.45)
    fill.size = 4
    fill_ob = bpy.data.objects.new("fill", fill)
    bpy.context.collection.objects.link(fill_ob)
    fill_ob.location = (1.8, -1.2, 2.4)


def _card(back: bool):
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0))
    card = bpy.context.active_object
    card.scale = (0.72, 1.0, 0.018)
    bpy.ops.object.transform_apply(scale=True)
    bevel = card.modifiers.new("round", "BEVEL")
    bevel.width = 0.06
    bevel.segments = 4
    if back:
        mat = _mat("back", (0.28, 0.14, 0.07), rough=0.42)
        _grain(mat, 22, 0.05)
    else:
        mat = _mat("face", (0.93, 0.86, 0.70), rough=0.62, spec=0.18)
        _grain(mat, 28, 0.045)
    card.data.materials.append(mat)

    if back:
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.02))
        plate = bpy.context.active_object
        plate.scale = (0.46, 0.68, 0.004)
        bpy.ops.object.transform_apply(scale=True)
        brass = _mat("brass", (0.72, 0.55, 0.26), rough=0.28, spec=0.7)
        plate.data.materials.append(brass)
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.026))
        inset = bpy.context.active_object
        inset.scale = (0.36, 0.56, 0.003)
        bpy.ops.object.transform_apply(scale=True)
        inset.data.materials.append(_mat("inset", (0.22, 0.10, 0.05), rough=0.5))


def _board():
    bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0))
    board = bpy.context.active_object
    board.scale = (1.15, 1.15, 0.03)
    bpy.ops.object.transform_apply(scale=True)
    mat = _mat("board", (0.55, 0.36, 0.18), rough=0.48)
    _grain(mat, 9, 0.07)
    board.data.materials.append(mat)


def _chip(color, shape):
    bpy.ops.mesh.primitive_cylinder_add(vertices=48, radius=0.72, depth=0.16, location=(0, 0, 0))
    chip = bpy.context.active_object
    mat = _mat("clay", color, rough=0.38, spec=0.45)
    chip.data.materials.append(mat)
    # Raised mark so teams stay distinct without relying on color alone.
    if shape == "circle":
        bpy.ops.mesh.primitive_cylinder_add(vertices=32, radius=0.28, depth=0.04, location=(0, 0, 0.09))
    elif shape == "square":
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.09))
        bpy.context.active_object.scale = (0.34, 0.34, 0.02)
    elif shape == "triangle":
        bpy.ops.mesh.primitive_cone_add(vertices=3, radius1=0.34, depth=0.05, location=(0, 0, 0.09))
    else:
        bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0, 0.09))
        mark = bpy.context.active_object
        mark.scale = (0.28, 0.28, 0.02)
        mark.rotation_euler[2] = math.pi / 4
        mark.data.materials.append(_mat("mark", (0.95, 0.90, 0.78), rough=0.4))
        return
    mark = bpy.context.active_object
    mark.data.materials.append(_mat("mark", (0.95, 0.90, 0.78), rough=0.4))


def _render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def _webp(png, webp, quality=80):
    subprocess.check_call(
        [
            "ffmpeg",
            "-y",
            "-i",
            png,
            "-c:v",
            "libwebp",
            "-quality",
            str(quality),
            "-compression_level",
            "6",
            "-pix_fmt",
            "yuva420p",
            webp,
        ],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    )


def _shot(name, builder, ortho, res, opaque=False):
    _clear()
    builder()
    _setup(ortho, res)
    if opaque:
        bpy.context.scene.render.film_transparent = False
    png = os.path.join(OUT, f"{name}.png")
    _render(png)
    _webp(png, os.path.join(PROPS, f"{name}.webp"))


def main():
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(PROPS, exist_ok=True)
    _shot("card_face", lambda: _card(False), 2.3, (256, 360))
    _shot("card_back", lambda: _card(True), 2.3, (256, 360))
    _shot("run_board", _board, 2.5, (512, 512), opaque=True)
    chips = [
        ((0.93, 0.86, 0.68), "circle"),
        ((0.55, 0.18, 0.14), "square"),
        ((0.72, 0.55, 0.24), "triangle"),
        ((0.22, 0.38, 0.42), "diamond"),
    ]
    for i, (color, shape) in enumerate(chips):
        _shot(f"run_chip_{i}", lambda c=color, s=shape: _chip(c, s), 1.8, (160, 160))


if __name__ == "__main__":
    main()
