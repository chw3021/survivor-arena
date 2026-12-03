# -*- coding: utf-8 -*-
"""Pixel flame triangle. Left-center is the nozzle, right edge is the full mouth."""
import random
from pathlib import Path

from PIL import Image

W, H = 96, 64
BLOCK = 4
rng = random.Random(4)
img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
px = img.load()

HOT = (255, 248, 210, 255)
YELLOW = (255, 196, 48, 255)
ORANGE = (255, 112, 24, 255)
RED = (176, 36, 16, 245)
DARK = (96, 16, 12, 220)


def put(x: int, y: int, color: tuple) -> None:
    for dy in range(BLOCK):
        for dx in range(BLOCK):
            xx, yy = x + dx, y + dy
            if 0 <= xx < W and 0 <= yy < H:
                px[xx, yy] = color


for x in range(0, W, BLOCK):
    t = x / float(max(1, W - BLOCK))
    # Triangle: a few pixels at the nozzle, full height at the tip.
    half = 2.0 + t * (H * 0.5 - 2.0)
    cy = (H - 1) * 0.5
    for y in range(0, H, BLOCK):
        dy = abs((y + BLOCK * 0.5) - cy)
        if dy > half:
            continue
        edge = dy / max(1.0, half)
        if t > 0.55 and edge > 0.82 and rng.random() > 0.35:
            continue
        if edge < 0.28 and t < 0.62:
            col = HOT if t < 0.22 else YELLOW
        elif edge < 0.55:
            col = ORANGE
        elif edge < 0.82:
            col = RED
        else:
            col = DARK
        put(x, y, col)

out = Path(__file__).resolve().parents[1] / "assets" / "vfx" / "flame_jet.png"
img.save(out)
print(out, img.size)
