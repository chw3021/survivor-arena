# -*- coding: utf-8 -*-
"""Fill internal alpha holes + mild dilate, then chunky pixelate.

Restores from a git revision (pre-pixelate HD cutouts) when available,
so over-aggressive nukki can be softened before downsampling.
"""
from __future__ import annotations

import io
import subprocess
from pathlib import Path

from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parents[1]
REV = "32839d6"
LOGICAL = 48
OUT = 128
# Extra dilate passes for badly chewed silhouettes.
EXTRA_DILATE = {
	"assets/icons/held/pistol.png": 2,
	"assets/icons/held/pierce_pistol.png": 2,
	"assets/icons/augments/auto_turret.png": 2,
	"assets/icons/augments/combat_drone.png": 1,
	"assets/icons/held/machine_gun.png": 1,
	"assets/icons/held/assault_rifle.png": 1,
}

TARGETS = [
	"assets/icons/held/pistol.png",
	"assets/icons/held/pierce_pistol.png",
	"assets/icons/held/assault_rifle.png",
	"assets/icons/held/shotgun.png",
	"assets/icons/held/sniper.png",
	"assets/icons/held/machine_gun.png",
	"assets/icons/held/flamethrower.png",
	"assets/icons/held/grenade_launcher.png",
	"assets/icons/held/emp_launcher.png",
	"assets/icons/held/taser.png",
	"assets/icons/augments/auto_turret.png",
	"assets/icons/augments/combat_drone.png",
	"assets/icons/augments/auto_mine.png",
	"assets/icons/augments/mortar_support.png",
	"assets/icons/augments/bomb_support.png",
	"assets/icons/augments/stat_ammo.png",
	"assets/icons/augments/stat_aspeed.png",
	"assets/icons/augments/stat_crit_dmg.png",
	"assets/icons/augments/stat_damage.png",
	"assets/icons/augments/stat_range.png",
	"assets/icons/augments/stat_reload.png",
]


def load_rev(rel: str) -> Image.Image | None:
	try:
		data = subprocess.check_output(["git", "show", f"{REV}:{rel}"], cwd=ROOT)
		return Image.open(io.BytesIO(data)).convert("RGBA")
	except subprocess.CalledProcessError:
		return None


def fill_holes(im: Image.Image) -> Image.Image:
	w, h = im.size
	px = im.load()
	from collections import deque

	vis = [[False] * w for _ in range(h)]
	q: deque = deque()

	def push(x: int, y: int) -> None:
		if not (0 <= x < w and 0 <= y < h) or vis[y][x]:
			return
		if px[x, y][3] >= 128:
			return
		vis[y][x] = True
		q.append((x, y))

	for x in range(w):
		push(x, 0)
		push(x, h - 1)
	for y in range(h):
		push(0, y)
		push(w - 1, y)
	while q:
		x, y = q.popleft()
		for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
			push(nx, ny)
	# enclosed transparent -> opaque using nearby color
	for y in range(h):
		for x in range(w):
			if px[x, y][3] < 128 and not vis[y][x]:
				# sample neighbor opaque
				col = (80, 80, 80, 255)
				for dy in range(-2, 3):
					for dx in range(-2, 3):
						nx, ny = x + dx, y + dy
						if 0 <= nx < w and 0 <= ny < h and px[nx, ny][3] >= 128:
							col = (*px[nx, ny][:3], 255)
							break
				px[x, y] = col
	return im


def dilate_alpha(im: Image.Image, times: int = 1) -> Image.Image:
	for _ in range(max(0, times)):
		a = im.getchannel("A").filter(ImageFilter.MaxFilter(3))
		rgb = im.convert("RGB")
		# where new alpha grew, sample nearest opaque rgb
		out = Image.new("RGBA", im.size, (0, 0, 0, 0))
		op = out.load()
		ip = im.load()
		ap = a.load()
		rp = rgb.load()
		w, h = im.size
		for y in range(h):
			for x in range(w):
				if ap[x, y] < 128:
					continue
				if ip[x, y][3] >= 128:
					op[x, y] = ip[x, y]
				else:
					# grown edge: take nearby opaque color or rgb
					col = rp[x, y]
					for dy in range(-2, 3):
						for dx in range(-2, 3):
							nx, ny = x + dx, y + dy
							if 0 <= nx < w and 0 <= ny < h and ip[nx, ny][3] >= 128:
								col = ip[nx, ny][:3]
								break
					op[x, y] = (*col, 255)
		im = out
	return im


def pixelate_fit(im: Image.Image, logical: int = LOGICAL) -> Image.Image:
	bbox = im.getbbox()
	if bbox:
		im = im.crop(bbox)
	alpha = im.getchannel("A")
	rgb = im.convert("RGB")
	iw, ih = rgb.size
	if iw >= ih:
		tw, th = logical, max(1, int(round(logical * ih / max(1, iw))))
	else:
		th, tw = logical, max(1, int(round(logical * iw / max(1, ih))))
	small = rgb.resize((tw, th), Image.BILINEAR)
	pal = small.quantize(colors=28, method=Image.Quantize.MEDIANCUT).convert("RGB")
	a_small = alpha.resize((tw, th), Image.BILINEAR)
	ap = a_small.load()
	for y in range(th):
		for x in range(tw):
			ap[x, y] = 255 if ap[x, y] >= 72 else 0  # softer than 96
	rgba = pal.convert("RGBA")
	rgba.putalpha(a_small)
	# fill holes again at low res
	rgba = fill_holes(rgba)
	canvas = Image.new("RGBA", (OUT, OUT), (0, 0, 0, 0))
	pad = 8
	scale = max(1, min((OUT - pad * 2) // max(1, tw), (OUT - pad * 2) // max(1, th)))
	nw, nh = tw * scale, th * scale
	big = rgba.resize((nw, nh), Image.NEAREST)
	canvas.paste(big, ((OUT - nw) // 2, (OUT - nh) // 2), big)
	return canvas


def main() -> None:
	root_icons = ROOT / "assets" / "icons"
	for rel in TARGETS:
		src = load_rev(rel)
		if src is None:
			p = ROOT / rel
			if not p.exists():
				print("missing", rel)
				continue
			src = Image.open(p).convert("RGBA")
			print("fallback current", rel)
		else:
			print("from", REV, rel)
		im = fill_holes(src)
		im = dilate_alpha(im, 1 + EXTRA_DILATE.get(rel, 0))
		out = pixelate_fit(im)
		dst = ROOT / rel
		dst.parent.mkdir(parents=True, exist_ok=True)
		out.save(dst, "PNG")
		# mirror held -> root inventory icons
		name = Path(rel).name
		if "/held/" in rel.replace("\\", "/"):
			(root_icons / name).write_bytes(dst.read_bytes())
			print("  mirrored", name)
		print("  wrote", rel, "opaque", sum(1 for p in out.getdata() if p[3] > 0))


if __name__ == "__main__":
	main()
