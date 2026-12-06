#!/usr/bin/env python3
"""Paint Lamp Table store icons from the felt / ivory / brass palette.

No third-party brand assets. Regenerates iOS AppIcon + LaunchImage and
Android adaptive / legacy launchers. Run from the repo root:

    python3 tool/generate_store_icons.py
"""

from __future__ import annotations

from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
FELT = (15, 61, 46)
FELT_DEEP = (7, 28, 22)
IVORY = (243, 230, 208)
INK = (26, 18, 8)
BRASS = (201, 162, 74)
GLOW = (255, 197, 106)


def _felt(size: int) -> Image.Image:
    img = Image.new("RGB", (size, size), FELT)
    draw = ImageDraw.Draw(img)
    glow = Image.new("RGB", (size, size), FELT)
    gdraw = ImageDraw.Draw(glow)
    r = int(size * 0.72)
    cx, cy = int(size * 0.28), int(size * 0.30)
    gdraw.ellipse((cx - r, cy - r, cx + r, cy + r), fill=GLOW)
    glow = glow.filter(ImageFilter.GaussianBlur(radius=max(8, size // 10)))
    img = Image.blend(img, glow, 0.22)
    shade = Image.new("RGB", (size, size), FELT_DEEP)
    sdraw = ImageDraw.Draw(shade)
    sdraw.ellipse(
        (int(size * 0.15), int(size * 0.55), int(size * 1.15), int(size * 1.35)),
        fill=FELT_DEEP,
    )
    shade = shade.filter(ImageFilter.GaussianBlur(radius=max(6, size // 12)))
    img = Image.blend(img, shade, 0.28)
    return img


def _die(draw: ImageDraw.ImageDraw, box: tuple[int, int, int, int]) -> None:
    x0, y0, x1, y1 = box
    w = x1 - x0
    r = max(4, w // 7)
    draw.rounded_rectangle(box, radius=r, fill=IVORY)
    inset = max(2, w // 28)
    draw.rounded_rectangle(
        (x0 + inset, y0 + inset, x1 - inset, y1 - inset),
        radius=max(3, r - 2),
        outline=BRASS,
        width=max(1, w // 42),
    )
    pip = max(2, w // 11)
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    off = w // 4
    pts = [
        (cx - off, cy - off),
        (cx + off, cy - off),
        (cx, cy),
        (cx - off, cy + off),
        (cx + off, cy + off),
    ]
    for px, py in pts:
        draw.ellipse((px - pip, py - pip, px + pip, py + pip), fill=INK)


def master_icon(size: int = 1024) -> Image.Image:
    img = _felt(size)
    draw = ImageDraw.Draw(img)
    ring_pad = int(size * 0.08)
    draw.ellipse(
        (ring_pad, ring_pad, size - ring_pad, size - ring_pad),
        outline=BRASS,
        width=max(4, size // 64),
    )
    die = int(size * 0.46)
    x0 = (size - die) // 2
    y0 = (size - die) // 2 + int(size * 0.02)
    _die(draw, (x0, y0, x0 + die, y0 + die))
    return img


def foreground(size: int = 432) -> Image.Image:
    img = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    draw = ImageDraw.Draw(img)
    die = int(size * 0.52)
    x0 = (size - die) // 2
    y0 = (size - die) // 2
    _die(draw, (x0, y0, x0 + die, y0 + die))
    return img


def save_rgb(img: Image.Image, path: Path) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    img.convert("RGB").save(path, "PNG")


def main() -> None:
    icon = master_icon(1024)
    ios_icon = ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset"
    sizes = {
        "Icon-App-20x20@1x.png": 20,
        "Icon-App-20x20@2x.png": 40,
        "Icon-App-20x20@3x.png": 60,
        "Icon-App-29x29@1x.png": 29,
        "Icon-App-29x29@2x.png": 58,
        "Icon-App-29x29@3x.png": 87,
        "Icon-App-40x40@1x.png": 40,
        "Icon-App-40x40@2x.png": 80,
        "Icon-App-40x40@3x.png": 120,
        "Icon-App-60x60@2x.png": 120,
        "Icon-App-60x60@3x.png": 180,
        "Icon-App-76x76@1x.png": 76,
        "Icon-App-76x76@2x.png": 152,
        "Icon-App-83.5x83.5@2x.png": 167,
        "Icon-App-1024x1024@1x.png": 1024,
    }
    for name, px in sizes.items():
        save_rgb(icon.resize((px, px), Image.Resampling.LANCZOS), ios_icon / name)

    launch = ROOT / "ios/Runner/Assets.xcassets/LaunchImage.imageset"
    die = foreground(400).convert("RGBA")
    felt_launch = Image.new("RGB", (400, 400), FELT_DEEP)
    felt_launch.paste(die, ((400 - die.width) // 2, (400 - die.height) // 2), die)
    for name, px in (("LaunchImage.png", 168), ("LaunchImage@2x.png", 336), ("LaunchImage@3x.png", 504)):
        save_rgb(felt_launch.resize((px, px), Image.Resampling.LANCZOS), launch / name)

    densities = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    res = ROOT / "android/app/src/main/res"
    for folder, px in densities.items():
        dest = res / folder
        save_rgb(icon.resize((px, px), Image.Resampling.LANCZOS), dest / "ic_launcher.png")
        save_rgb(icon.resize((px, px), Image.Resampling.LANCZOS), dest / "ic_launcher_round.png")

    fg = foreground(432)
    fg_dir = res / "drawable-xxxhdpi"
    fg_dir.mkdir(parents=True, exist_ok=True)
    fg.save(fg_dir / "ic_launcher_foreground.png", "PNG")
    play = ROOT / "android/store"
    play.mkdir(parents=True, exist_ok=True)
    save_rgb(icon.resize((512, 512), Image.Resampling.LANCZOS), play / "ic_launcher_512.png")
    print("Wrote iOS AppIcon / LaunchImage and Android mipmaps.")


if __name__ == "__main__":
    main()
