# -*- coding: utf-8 -*-
"""Procedural lo-fi pixel VFX sprites for combat."""
from __future__ import annotations

import math
import random
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1] / "assets" / "vfx"
ROOT.mkdir(parents=True, exist_ok=True)


def save(im: Image.Image, name: str) -> None:
	path = ROOT / name
	im.save(path, "PNG")
	print("wrote", path, im.size)


def laser_beam() -> None:
	lb = Image.new("RGBA", (16, 64), (0, 0, 0, 0))
	px = lb.load()
	for y in range(64):
		for x in range(16):
			d = abs(x - 7.5)
			if d <= 1.2:
				px[x, y] = (255, 255, 255, 255)
			elif d <= 2.6:
				px[x, y] = (120, 230, 255, 230)
			elif d <= 4.2:
				px[x, y] = (40, 140, 220, 180)
			elif d <= 5.5:
				px[x, y] = (180, 40, 40, 120)
	for y in range(4):
		for x in range(5, 11):
			px[x, y] = (255, 200, 200, 255)
	save(lb.resize((32, 128), Image.NEAREST), "laser_beam.png")


def explosion() -> None:
	random.seed(3)
	ex = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
	px = ex.load()
	cx = cy = 23.5
	for y in range(48):
		for x in range(48):
			dx, dy = x - cx, y - cy
			r = math.hypot(dx, dy)
			ang = math.atan2(dy, dx)
			jag = 2.5 * math.sin(ang * 6) + 1.5 * math.sin(ang * 3 + 1)
			if r < 6:
				px[x, y] = (255, 250, 210, 255)
			elif r < 11 + jag * 0.3:
				px[x, y] = (255, 210, 60, 255)
			elif r < 16 + jag:
				px[x, y] = (255, 120, 30, 240)
			elif r < 20 + jag:
				px[x, y] = (180, 40, 20, 200)
	for _ in range(18):
		a = random.random() * 6.28
		rr = 14 + random.random() * 10
		sx = int(cx + math.cos(a) * rr)
		sy = int(cy + math.sin(a) * rr)
		if 0 <= sx < 48 and 0 <= sy < 48:
			px[sx, sy] = (255, 160, 40, 255)
			if 0 <= sx + 1 < 48:
				px[sx + 1, sy] = (255, 80, 20, 220)
	save(ex.resize((96, 96), Image.NEAREST), "explosion.png")


def emp_burst() -> None:
	random.seed(11)
	im = Image.new("RGBA", (48, 48), (0, 0, 0, 0))
	px = im.load()
	cx = cy = 23.5
	for y in range(48):
		for x in range(48):
			dx, dy = x - cx, y - cy
			r = math.hypot(dx, dy)
			# rings
			for ring_r, col in (
				(6, (220, 250, 255, 255)),
				(12, (80, 200, 255, 220)),
				(18, (40, 120, 220, 180)),
				(22, (120, 60, 200, 140)),
			):
				if abs(r - ring_r) < 1.4:
					px[x, y] = col
			if r < 4:
				px[x, y] = (255, 255, 255, 255)
	# jagged arcs
	for i in range(10):
		a0 = i * 0.62
		for t in range(8):
			rr = 8 + t * 1.6
			sx = int(cx + math.cos(a0 + t * 0.08) * rr)
			sy = int(cy + math.sin(a0 + t * 0.08) * rr)
			if 0 <= sx < 48 and 0 <= sy < 48:
				px[sx, sy] = (160, 230, 255, 230)
	save(im.resize((96, 96), Image.NEAREST), "emp_burst.png")


def flame() -> None:
	random.seed(21)
	im = Image.new("RGBA", (32, 48), (0, 0, 0, 0))
	px = im.load()
	# tip at top, base wider bottom - oriented up; gameplay rotates
	for y in range(48):
		t = y / 47.0
		half = 2 + int(10 * (t ** 0.7))
		cx = 16
		for x in range(cx - half, cx + half + 1):
			if not (0 <= x < 32):
				continue
			d = abs(x - cx) / max(1, half)
			if t < 0.25:
				col = (255, 250, 200, 255)
			elif t < 0.55:
				col = (255, 180, 40, 250)
			elif t < 0.8:
				col = (255, 90, 20, 230)
			else:
				col = (160, 40, 20, int(200 * (1.0 - d * 0.5)))
			if d > 0.75:
				col = (col[0], col[1], max(0, col[2] - 40), int(col[3] * 0.7))
			# dither holes for chunk
			if random.random() < 0.08 and t > 0.3:
				continue
			px[x, y] = col
	save(im.resize((48, 72), Image.NEAREST), "flame.png")


def muzzle() -> None:
	im = Image.new("RGBA", (24, 16), (0, 0, 0, 0))
	px = im.load()
	# flash pointing +X
	for y in range(16):
		for x in range(24):
			# diamond-ish
			cy = abs(y - 7.5)
			if x < 4 and cy < 3:
				px[x, y] = (255, 255, 220, 255)
			elif x < 12 and cy < (5 - x * 0.15):
				px[x, y] = (255, 200, 60, 240)
			elif x < 20 and cy < (3.5 - x * 0.08):
				px[x, y] = (255, 120, 30, 200)
	save(im.resize((48, 32), Image.NEAREST), "muzzle.png")


def lightning_bolt() -> None:
	random.seed(33)
	im = Image.new("RGBA", (16, 48), (0, 0, 0, 0))
	px = im.load()
	x = 8
	for y in range(48):
		if y % 5 == 0:
			x = max(2, min(13, x + random.choice([-3, -2, 2, 3])))
		for dx in range(-2, 3):
			xx = x + dx
			if 0 <= xx < 16:
				a = 255 if abs(dx) <= 1 else 160
				col = (220, 245, 255, a) if abs(dx) == 0 else (80, 180, 255, a)
				px[xx, y] = col
		if random.random() < 0.2:
			bx = max(0, min(15, x + random.choice([-4, 4])))
			px[bx, y] = (180, 230, 255, 200)
	save(im.resize((24, 72), Image.NEAREST), "lightning.png")


def hit_spark_sheet() -> None:
	im = Image.new("RGBA", (24, 24), (0, 0, 0, 0))
	px = im.load()
	cx = cy = 11.5
	for a in range(8):
		ang = a * math.pi / 4
		for t in range(1, 9):
			sx = int(cx + math.cos(ang) * t)
			sy = int(cy + math.sin(ang) * t)
			if 0 <= sx < 24 and 0 <= sy < 24:
				px[sx, sy] = (255, 240, 160, 255) if t < 4 else (255, 140, 40, 200)
	for y in range(9, 15):
		for x in range(9, 15):
			px[x, y] = (255, 255, 230, 255)
	save(im.resize((48, 48), Image.NEAREST), "hit_spark.png")


def main() -> None:
	laser_beam()
	explosion()
	emp_burst()
	flame()
	muzzle()
	lightning_bolt()
	hit_spark_sheet()
	print("done vfx sprites")


if __name__ == "__main__":
	main()
