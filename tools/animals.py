#!/usr/bin/env python3
"""Draw the Go Fish storybook animals. Original shapes, no downloaded art.

    python3 tools/animals.py
"""

from __future__ import annotations

import math
import os

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
OUT = os.path.join(ROOT, "assets", "props")
SIZE = 192

INK = (62, 38, 22, 255)
CREAM = (244, 228, 196, 255)


def canvas():
    im = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
    return im, ImageDraw.Draw(im)


def eye(draw, x, y, r=5):
    draw.ellipse((x - r, y - r, x + r, y + r), fill=(36, 22, 14, 255))
    draw.ellipse((x - 1, y - 2, x + 2, y + 1), fill=(255, 246, 230, 255))


def save(im, name):
    shadow = Image.new("RGBA", im.size, (0, 0, 0, 0))
    blob = im.split()[-1].point(lambda a: 70 if a > 20 else 0)
    shadow.paste((40, 22, 12, 90), mask=blob)
    shadow = shadow.filter(ImageFilter.GaussianBlur(3))
    out = Image.new("RGBA", im.size, (0, 0, 0, 0))
    out.alpha_composite(shadow, (2, 3))
    out.alpha_composite(im)
    path = os.path.join(OUT, f"animal_{name}.webp")
    out.save(path, "WEBP", quality=82, method=6)


def fish():
    im, d = canvas()
    d.ellipse((36, 62, 138, 128), fill=(92, 132, 148, 255), outline=INK, width=3)
    d.polygon([(128, 78), (168, 58), (168, 132), (128, 112)], fill=(74, 112, 128, 255), outline=INK)
    d.ellipse((58, 86, 78, 104), fill=(214, 168, 92, 255))
    eye(d, 62, 88)
    save(im, "fish")


def fox():
    im, d = canvas()
    d.polygon([(48, 78), (62, 28), (86, 70)], fill=(184, 98, 48, 255), outline=INK)
    d.polygon([(106, 70), (132, 28), (146, 78)], fill=(184, 98, 48, 255), outline=INK)
    d.ellipse((46, 62, 148, 150), fill=(196, 112, 56, 255), outline=INK, width=3)
    d.ellipse((78, 100, 116, 138), fill=(236, 214, 180, 255))
    d.polygon([(90, 112), (104, 112), (97, 124)], fill=(62, 38, 22, 255))
    eye(d, 74, 96)
    eye(d, 118, 96)
    save(im, "fox")


def owl():
    im, d = canvas()
    d.ellipse((48, 46, 144, 156), fill=(156, 118, 72, 255), outline=INK, width=3)
    d.ellipse((58, 70, 96, 108), fill=CREAM, outline=INK, width=2)
    d.ellipse((96, 70, 134, 108), fill=CREAM, outline=INK, width=2)
    eye(d, 77, 90, 6)
    eye(d, 115, 90, 6)
    d.polygon([(88, 104), (104, 104), (96, 118)], fill=(184, 122, 48, 255))
    save(im, "owl")


def bear():
    im, d = canvas()
    d.ellipse((40, 42, 78, 80), fill=(122, 78, 46, 255), outline=INK, width=3)
    d.ellipse((114, 42, 152, 80), fill=(122, 78, 46, 255), outline=INK, width=3)
    d.ellipse((42, 58, 150, 158), fill=(138, 88, 50, 255), outline=INK, width=3)
    d.ellipse((74, 100, 118, 136), fill=(196, 154, 108, 255))
    eye(d, 74, 96)
    eye(d, 118, 96)
    save(im, "bear")


def frog():
    im, d = canvas()
    d.ellipse((48, 70, 144, 150), fill=(92, 132, 72, 255), outline=INK, width=3)
    d.ellipse((52, 48, 88, 84), fill=(108, 148, 82, 255), outline=INK, width=2)
    d.ellipse((104, 48, 140, 84), fill=(108, 148, 82, 255), outline=INK, width=2)
    eye(d, 70, 66, 6)
    eye(d, 122, 66, 6)
    d.arc((78, 100, 114, 128), 20, 160, fill=INK, width=3)
    save(im, "frog")


def cat():
    im, d = canvas()
    d.polygon([(50, 78), (58, 32), (88, 68)], fill=(196, 154, 96, 255), outline=INK)
    d.polygon([(104, 68), (136, 32), (144, 78)], fill=(196, 154, 96, 255), outline=INK)
    d.ellipse((46, 60, 148, 152), fill=(206, 164, 104, 255), outline=INK, width=3)
    eye(d, 76, 98)
    eye(d, 116, 98)
    d.polygon([(90, 112), (102, 112), (96, 122)], fill=(120, 64, 48, 255))
    save(im, "cat")


def dog():
    im, d = canvas()
    d.ellipse((28, 78, 70, 140), fill=(150, 104, 64, 255), outline=INK, width=3)
    d.ellipse((122, 78, 164, 140), fill=(150, 104, 64, 255), outline=INK, width=3)
    d.ellipse((48, 52, 144, 150), fill=(168, 118, 72, 255), outline=INK, width=3)
    d.ellipse((78, 104, 114, 136), fill=(214, 180, 140, 255))
    eye(d, 76, 92)
    eye(d, 116, 92)
    save(im, "dog")


def bunny():
    im, d = canvas()
    d.ellipse((62, 18, 86, 88), fill=(214, 176, 168, 255), outline=INK, width=3)
    d.ellipse((106, 18, 130, 88), fill=(214, 176, 168, 255), outline=INK, width=3)
    d.ellipse((50, 70, 142, 158), fill=(222, 188, 176, 255), outline=INK, width=3)
    eye(d, 78, 108)
    eye(d, 114, 108)
    d.ellipse((88, 120, 104, 132), fill=(168, 96, 96, 255))
    save(im, "bunny")


def duck():
    im, d = canvas()
    d.ellipse((46, 70, 140, 150), fill=(214, 176, 72, 255), outline=INK, width=3)
    d.ellipse((96, 42, 150, 96), fill=(222, 186, 82, 255), outline=INK, width=3)
    d.polygon([(142, 64), (176, 74), (142, 84)], fill=(196, 112, 48, 255), outline=INK)
    eye(d, 124, 64)
    save(im, "duck")


def turtle():
    im, d = canvas()
    d.ellipse((40, 62, 152, 148), fill=(78, 112, 78, 255), outline=INK, width=3)
    d.ellipse((62, 78, 130, 132), fill=(108, 138, 86, 255), outline=INK, width=2)
    d.ellipse((128, 88, 168, 122), fill=(92, 124, 78, 255), outline=INK, width=2)
    eye(d, 150, 102, 4)
    save(im, "turtle")


def lion():
    im, d = canvas()
    for i in range(12):
        a = i * math.tau / 12
        x = 96 + math.cos(a) * 52
        y = 100 + math.sin(a) * 52
        d.ellipse((x - 16, y - 16, x + 16, y + 16), fill=(168, 104, 42, 255))
    d.ellipse((52, 58, 140, 146), fill=(206, 154, 72, 255), outline=INK, width=3)
    eye(d, 78, 96)
    eye(d, 114, 96)
    d.polygon([(90, 110), (102, 110), (96, 122)], fill=(92, 48, 28, 255))
    save(im, "lion")


def elephant():
    im, d = canvas()
    d.ellipse((28, 70, 78, 140), fill=(150, 154, 148, 255), outline=INK, width=3)
    d.ellipse((114, 70, 164, 140), fill=(150, 154, 148, 255), outline=INK, width=3)
    d.ellipse((52, 48, 140, 140), fill=(164, 166, 158, 255), outline=INK, width=3)
    d.polygon([(86, 118), (106, 118), (112, 168), (80, 168)], fill=(150, 152, 146, 255), outline=INK)
    eye(d, 78, 88)
    eye(d, 114, 88)
    save(im, "elephant")


def pig():
    im, d = canvas()
    d.ellipse((48, 58, 144, 150), fill=(206, 146, 138, 255), outline=INK, width=3)
    d.ellipse((74, 96, 118, 128), fill=(186, 112, 108, 255), outline=INK, width=2)
    d.ellipse((86, 108, 94, 116), fill=INK)
    d.ellipse((100, 108, 108, 116), fill=INK)
    eye(d, 76, 88)
    eye(d, 116, 88)
    save(im, "pig")


def main():
    os.makedirs(OUT, exist_ok=True)
    for fn in (fish, fox, owl, bear, frog, cat, dog, bunny, duck, turtle, lion, elephant, pig):
        fn()
    print("animals written")


if __name__ == "__main__":
    main()
