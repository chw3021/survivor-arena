# -*- coding: utf-8 -*-
"""16px grenade, nose to the right, 2x blocks."""
from pathlib import Path

from PIL import Image

# . olive, # outline, o nose, f fuse, w highlight
ART = [
    "......##......",
    ".....##ff##...",
    "...###ooo###..",
    "..##oooooo##..",
    ".##ooowooo###.",
    "##oooooooooo#.",
    "##oooooooooo#.",
    ".##ooowooo###.",
    "..##oooooo##..",
    "...###ooo###..",
    ".....##..##...",
    "......####....",
]
PAL = {
    "#": (42, 48, 28, 255),
    "o": (92, 110, 48, 255),
    "w": (168, 186, 92, 255),
    "f": (196, 122, 42, 255),
}
img = Image.new("RGBA", (len(ART[0]), len(ART)), (0, 0, 0, 0))
px = img.load()
for y, row in enumerate(ART):
    for x, ch in enumerate(row):
        if ch in PAL:
            px[x, y] = PAL[ch]
out = Path(__file__).resolve().parents[1] / "assets" / "projectiles" / "grenade.png"
img.save(out)
print(out, img.size)
