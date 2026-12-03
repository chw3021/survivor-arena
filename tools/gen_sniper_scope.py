# -*- coding: utf-8 -*-
"""31px sniper scope reticle. White pixels, tinted in game."""
from pathlib import Path

from PIL import Image

SIZE = 31
C = 15
RING = (255, 255, 255, 255)
POST = (236, 244, 255, 255)
HAIR = (255, 255, 255, 230)
TICK = (210, 226, 245, 220)


def plot(px, x, y, col):
    if 0 <= x < SIZE and 0 <= y < SIZE:
        px[x, y] = col


def ring(px, r, col):
    x = r
    y = 0
    d = 1 - r
    while x >= y:
        for a, b in (
            (x, y), (y, x), (-x, y), (-y, x),
            (x, -y), (y, -x), (-x, -y), (-y, -x),
        ):
            plot(px, C + a, C + b, col)
        y += 1
        if d < 0:
            d += 2 * y + 1
        else:
            x -= 1
            d += 2 * (y - x) + 1


img = Image.new("RGBA", (SIZE, SIZE), (0, 0, 0, 0))
px = img.load()
ring(px, 14, RING)
ring(px, 13, RING)

# Cardinal posts stop before the center so the target stays visible.
for i in range(6, 12):
    for w in (-1, 0, 1):
        plot(px, C + w, C - i, POST)
        plot(px, C + w, C + i, POST)
        plot(px, C - i, C + w, POST)
        plot(px, C + i, C + w, POST)

# Open-center crosshair.
for i in (3, 4):
    plot(px, C, C - i, HAIR)
    plot(px, C, C + i, HAIR)
    plot(px, C - i, C, HAIR)
    plot(px, C + i, C, HAIR)

# Bezel ticks, including diagonals, so it reads as a scope and not a plain ring.
for dx, dy in (
    (0, -1), (0, 1), (-1, 0), (1, 0),
    (-1, -1), (1, -1), (-1, 1), (1, 1),
):
    for step in (11, 12):
        plot(px, C + dx * step, C + dy * step, TICK)

out = Path(__file__).resolve().parents[1] / "assets" / "vfx" / "sniper_scope.png"
img.save(out)
print(out, img.size)
