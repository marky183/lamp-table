#!/usr/bin/env python3
"""Play icon and feature graphic for Lamp Table. Run from the repo root."""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "docs" / "store"
FELT = (15, 61, 46, 255)
IVORY = (243, 230, 208, 255)
INK = (26, 18, 8, 255)
BRASS = (201, 162, 74, 255)
GLOW = (255, 197, 106)


def _font(path: Path, size: int) -> ImageFont.FreeTypeFont:
    return ImageFont.truetype(str(path), size=size)


def icon_512() -> Image.Image:
    src = ROOT / "android" / "store" / "ic_launcher_512.png"
    img = Image.open(src).convert("RGBA")
    if img.size != (512, 512):
        img = img.resize((512, 512), Image.Resampling.LANCZOS)
    return img


def feature() -> Image.Image:
    canvas = Image.new("RGB", (1024, 500), (18, 10, 6))
    room = Image.open(ROOT / "assets" / "scenes" / "room_landscape.jpg").convert("RGB")
    room = room.resize((1024, 500), Image.Resampling.LANCZOS)
    canvas.paste(room, (0, 0))
    shade = Image.new("RGB", (1024, 500), (12, 8, 4))
    canvas = Image.blend(canvas, shade, 0.38)

    overlay = Image.new("RGBA", (1024, 500), (0, 0, 0, 0))
    draw = ImageDraw.Draw(overlay)
    draw.rounded_rectangle((72, 78, 952, 422), radius=28, fill=(15, 61, 46, 210))
    draw.rounded_rectangle(
        (72, 78, 952, 422), radius=28, outline=BRASS, width=3
    )

    die = Image.open(ROOT / "android" / "store" / "ic_launcher_512.png").convert("RGBA")
    die = die.resize((168, 168), Image.Resampling.LANCZOS)
    overlay.paste(die, (118, 166), die)

    playfair = ROOT / "assets" / "fonts" / "PlayfairDisplay-Variable.ttf"
    outfit = ROOT / "assets" / "fonts" / "Outfit-SemiBold.ttf"
    title = _font(playfair, 72)
    line = _font(outfit, 28)
    draw.text((320, 168), "Lamp Table", font=title, fill=IVORY)
    draw.text(
        (322, 262),
        "Family table games for the living room",
        font=line,
        fill=(232, 214, 176, 255),
    )
    draw.text(
        (322, 308),
        "Farkle  ·  Run  ·  Go Fish  ·  Scorecard",
        font=line,
        fill=BRASS,
    )
    canvas = Image.alpha_composite(canvas.convert("RGBA"), overlay).convert("RGB")
    return canvas.filter(ImageFilter.SMOOTH)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    icon_512().save(OUT / "icon-512.png", "PNG")
    feature().save(OUT / "feature-1024x500.png", "PNG")
    print("wrote", OUT / "icon-512.png")
    print("wrote", OUT / "feature-1024x500.png")


if __name__ == "__main__":
    main()
