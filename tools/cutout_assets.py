# -*- coding: utf-8 -*-
"""JPG/PNG source -> transparent PNG cutout for in-game sprites."""
from __future__ import annotations

from collections import deque
from pathlib import Path

from PIL import Image

SRC = Path(r"C:\Users\chw3021\.cursor\projects\c-Users-chw3021-survivor-arena\assets")
ROOT = Path(r"c:\Users\chw3021\survivor-arena")

MAP = {
	"held_pistol.jpg": "assets/icons/held/pistol.png",
	"held_shotgun.jpg": "assets/icons/held/shotgun.png",
	"held_assault_rifle.jpg": "assets/icons/held/assault_rifle.png",
	"held_sniper.jpg": "assets/icons/held/sniper.png",
	"held_machine_gun.jpg": "assets/icons/held/machine_gun.png",
	"held_flamethrower.jpg": "assets/icons/held/flamethrower.png",
	"held_grenade_launcher.jpg": "assets/icons/held/grenade_launcher.png",
	"held_emp_launcher.jpg": "assets/icons/held/emp_launcher.png",
	"held_taser.jpg": "assets/icons/held/taser.png",
	"held_pierce_pistol.jpg": "assets/icons/held/pierce_pistol.png",
	"summon_combat_drone.jpg": "assets/icons/augments/combat_drone.png",
	"summon_auto_turret.jpg": "assets/icons/augments/auto_turret.png",
	"summon_auto_mine.jpg": "assets/icons/augments/auto_mine.png",
	"summon_mortar.jpg": "assets/icons/augments/mortar_support.png",
	"summon_bomb.jpg": "assets/icons/augments/bomb_support.png",
	"ui_panel_9slice.jpg": "assets/ui/skins/cult/panel_9slice.png",
	"ui_btn_cta.jpg": "assets/ui/skins/cult/button_9slice.png",
}


def is_near_white(r: int, g: int, b: int) -> bool:
	return r >= 210 and g >= 210 and b >= 210


def is_flat_gray(r: int, g: int, b: int) -> bool:
	# checker tiles only (light mid-gray). darker metal stays.
	return abs(r - g) < 22 and abs(g - b) < 22 and 155 <= r <= 209


def is_near_black(r: int, g: int, b: int) -> bool:
	return r < 42 and g < 42 and b < 48


def is_subject_color(r: int, g: int, b: int, a: int) -> bool:
	"""Non-backdrop paint that belongs to the sprite (tan/metal/accent)."""
	if a == 0:
		return False
	if is_near_white(r, g, b) or is_flat_gray(r, g, b) or is_near_black(r, g, b):
		return False
	return True


def cutout(src: Path, dst: Path, keep_dark_frame: bool = False) -> None:
	im = Image.open(src).convert("RGBA")
	w, h = im.size
	px = im.load()

	# 1) kill studio white + checkerboard everywhere
	for y in range(h):
		for x in range(w):
			r, g, b, a = px[x, y]
			if a == 0:
				continue
			if is_near_white(r, g, b) or is_flat_gray(r, g, b):
				px[x, y] = (0, 0, 0, 0)

	if not keep_dark_frame:
		# 2) mark subject-color pixels; protect near-black adjacent to them
		protect = [[False] * w for _ in range(h)]
		for y in range(h):
			for x in range(w):
				r, g, b, a = px[x, y]
				if is_subject_color(r, g, b, a):
					for dy in range(-2, 3):
						for dx in range(-2, 3):
							nx, ny = x + dx, y + dy
							if 0 <= nx < w and 0 <= ny < h:
								protect[ny][nx] = True

		# 3) flood near-black / empty from edges, skip protected gun body
		visited = [[False] * w for _ in range(h)]
		q: deque = deque()

		def try_push(x: int, y: int) -> None:
			if not (0 <= x < w and 0 <= y < h) or visited[y][x] or protect[y][x]:
				return
			r, g, b, a = px[x, y]
			if a == 0 or is_near_black(r, g, b):
				visited[y][x] = True
				q.append((x, y))

		for x in range(w):
			try_push(x, 0)
			try_push(x, h - 1)
		for y in range(h):
			try_push(0, y)
			try_push(w - 1, y)

		while q:
			x, y = q.popleft()
			r, g, b, a = px[x, y]
			if a != 0 and is_near_black(r, g, b):
				px[x, y] = (0, 0, 0, 0)
			for nx, ny in ((x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)):
				try_push(nx, ny)

	bbox = im.getbbox()
	if bbox:
		im = im.crop(bbox)
	out = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
	iw, ih = im.size
	pad = 8
	scale = min((128 - pad * 2) / max(1, iw), (128 - pad * 2) / max(1, ih))
	nw, nh = max(1, int(iw * scale)), max(1, int(ih * scale))
	im2 = im.resize((nw, nh), Image.NEAREST)
	out.paste(im2, ((128 - nw) // 2, (128 - nh) // 2), im2)
	dst.parent.mkdir(parents=True, exist_ok=True)
	out.save(dst, "PNG")
	print("wrote", dst)


def main() -> None:
	for name, rel in MAP.items():
		src = SRC / name
		if not src.exists():
			alt = SRC / name.replace(".jpg", ".png")
			if alt.exists():
				src = alt
			else:
				print("missing", name)
				continue
		keep = name.startswith("ui_")
		cutout(src, ROOT / rel, keep_dark_frame=keep)


if __name__ == "__main__":
	main()
