# -*- coding: utf-8 -*-
"""Cutout generated JPG/PNG (checker/white bg) then chunky pixelate to 128 RGBA."""
from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
GEN_DIR = Path(r"C:\Users\nohyo\.cursor\projects\c-Users-nohyo-Projects-survivor-arena\assets")
OUT = 128
LOGICAL = 40

MAP = {
	"gen_orbit_laser.jpg": ROOT / "assets/icons/augments/orbit_laser.png",
	"gen_tesla_coil.jpg": ROOT / "assets/icons/augments/tesla_coil.png",
	"gen_emp_shockwave.jpg": ROOT / "assets/icons/augments/emp_shockwave.png",
	"gen_explosive_rounds.jpg": ROOT / "assets/icons/augments/explosive_rounds.png",
	"gen_sniper_support.jpg": ROOT / "assets/icons/augments/sniper_support.png",
	"gen_vfx_explosion.jpg": ROOT / "assets/vfx/explosion.png",
	"gen_vfx_laser.jpg": ROOT / "assets/vfx/laser_beam.png",
}


def is_checker_or_white(r: int, g: int, b: int) -> bool:
	# pure-ish white / light grey checker
	if r >= 200 and g >= 200 and b >= 200:
		return True
	if abs(r - g) < 18 and abs(g - b) < 18 and 140 <= r <= 210:
		return True
	return False


def cutout_rgba(src: Path) -> Image.Image:
	im = Image.open(src).convert("RGBA")
	w, h = im.size
	px = im.load()
	for y in range(h):
		for x in range(w):
			r, g, b, a = px[x, y]
			if a == 0 or is_checker_or_white(r, g, b):
				px[x, y] = (0, 0, 0, 0)
	# flood near-black edges as bg if not attached to colored subject
	protect = [[False] * w for _ in range(h)]
	for y in range(h):
		for x in range(w):
			r, g, b, a = px[x, y]
			if a == 0:
				continue
			if not (r < 40 and g < 40 and b < 45) and not is_checker_or_white(r, g, b):
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						nx, ny = x + dx, y + dy
						if 0 <= nx < w and 0 <= ny < h:
							protect[ny][nx] = True
	visited = [[False] * w for _ in range(h)]
	q: deque = deque()

	def push(x: int, y: int) -> None:
		if not (0 <= x < w and 0 <= y < h) or visited[y][x] or protect[y][x]:
			return
		r, g, b, a = px[x, y]
		if a == 0 or (r < 40 and g < 40 and b < 45) or is_checker_or_white(r, g, b):
			visited[y][x] = True
			q.append((x, y))

	for x in range(w):
		push(x, 0)
		push(x, h - 1)
	for y in range(h):
		push(0, y)
		push(w - 1, y)
	while q:
		x, y = q.popleft()
		r, g, b, a = px[x, y]
		if a != 0:
			px[x, y] = (0, 0, 0, 0)
		for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
			push(nx, ny)
	return im


def pixelate_fit(im: Image.Image, logical: int = LOGICAL) -> Image.Image:
	bbox = im.getbbox()
	if bbox:
		im = im.crop(bbox)
	alpha = im.getchannel("A")
	rgb = im.convert("RGB")
	# target logical size preserving aspect
	iw, ih = rgb.size
	if iw >= ih:
		tw, th = logical, max(1, int(round(logical * ih / max(1, iw))))
	else:
		th, tw = logical, max(1, int(round(logical * iw / max(1, ih))))
	small = rgb.resize((tw, th), Image.BILINEAR)
	pal = small.quantize(colors=20, method=Image.Quantize.MEDIANCUT).convert("RGB")
	a_small = alpha.resize((tw, th), Image.NEAREST)
	ap = a_small.load()
	for y in range(th):
		for x in range(tw):
			ap[x, y] = 255 if ap[x, y] >= 90 else 0
	rgba = pal.convert("RGBA")
	rgba.putalpha(a_small)
	canvas = Image.new("RGBA", (OUT, OUT), (0, 0, 0, 0))
	pad = 8
	scale = max(1, min((OUT - pad * 2) // max(1, tw), (OUT - pad * 2) // max(1, th)))
	nw, nh = tw * scale, th * scale
	big = rgba.resize((nw, nh), Image.NEAREST)
	canvas.paste(big, ((OUT - nw) // 2, (OUT - nh) // 2), big)
	return canvas


def main() -> None:
	for name, dst in MAP.items():
		src = GEN_DIR / name
		if not src.exists():
			alt = GEN_DIR / name.replace(".jpg", ".png")
			src = alt if alt.exists() else src
		if not src.exists():
			print("missing", name)
			continue
		cut = cutout_rgba(src)
		out = pixelate_fit(cut)
		dst.parent.mkdir(parents=True, exist_ok=True)
		out.save(dst, "PNG")
		print("wrote", dst.relative_to(ROOT), "from", src.name)


if __name__ == "__main__":
	main()
