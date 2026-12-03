# -*- coding: utf-8 -*-
"""Chunky pixel flamethrower jet. Left = nozzle, right = tip."""
import random
from pathlib import Path

from PIL import Image

W, H = 96, 64
BLOCK = 2
rng = random.Random(11)
img = Image.new("RGBA", (W, H), (0, 0, 0, 0))
px = img.load()

def put(x: int, y: int, color: tuple) -> None:
    for dy in range(BLOCK):
        for dx in range(BLOCK):
            xx, yy = x + dx, y + dy
            if 0 <= xx < W and 0 <= yy < H:
                px[xx, yy] = color

HOT = (255, 244, 186, 255)
YELLOW = (255, 186, 48, 255)
ORANGE = (255, 112, 24, 255)
RED = (196, 42, 18, 240)
DARK = (92, 18, 12, 200)

for x in range(0, W, BLOCK):
    t = x / float(W - BLOCK)
    # Narrow at the nozzle, widest mid-jet, broken licks at the tip.
    if t < 0.18:
        half = 4 + t * 28
    elif t < 0.72:
        half = 9 + t * 22
    else:
        half = (9 + 0.72 * 22) * (1.0 - (t - 0.72) / 0.28) * 0.85
    cy = H * 0.5
    for y in range(0, H, BLOCK):
        dy = abs((y + BLOCK * 0.5) - cy)
        if dy > half:
            continue
        edge = dy / max(1.0, half)
        hole = rng.random()
        if t > 0.55 and hole > 0.72:
            continue
        if t > 0.82 and hole > 0.45:
            continue
        # Side flicker so the outline is not a smooth triangle.
        if edge > 0.72 and rng.random() > 0.55:
            continue
        if edge < 0.22 and t < 0.55:
            col = HOT if t < 0.28 else YELLOW
        elif edge < 0.5:
            col = ORANGE
        elif edge < 0.78:
            col = RED
        else:
            col = DARK
        put(x, y, col)

out = Path(__file__).resolve().parents[1] / "assets" / "vfx" / "flame_jet.png"
img.save(out)
print(out, img.size)
