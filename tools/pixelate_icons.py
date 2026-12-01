# -*- coding: utf-8 -*-
"""Downsample cutout icons to chunkier lo-fi dots, then NEAREST upscale to 128."""
from __future__ import annotations

from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
LOGICAL = 44  # slightly lower than current HD pixel detail
OUT = 128
COLORS = 24  # flatten shading a bit


def pixelate(src: Path, dst: Path, logical: int = LOGICAL) -> None:
	im = Image.open(src).convert("RGBA")
	# keep alpha separate while quantizing RGB
	alpha = im.getchannel("A")
	rgb = im.convert("RGB")
	small = rgb.resize((logical, logical), Image.BILINEAR)
	# posterize via adaptive palette
	pal = small.quantize(colors=COLORS, method=Image.Quantize.MEDIANCUT)
	small = pal.convert("RGB")
	a_small = alpha.resize((logical, logical), Image.NEAREST)
	# hard alpha: kill soft fringe
	a_px = a_small.load()
	for y in range(logical):
		for x in range(logical):
			a_px[x, y] = 255 if a_px[x, y] >= 96 else 0
	small_rgba = small.convert("RGBA")
	small_rgba.putalpha(a_small)
	# crop to opaque bbox then fit
	bbox = small_rgba.getbbox()
	if bbox:
		small_rgba = small_rgba.crop(bbox)
	canvas = Image.new("RGBA", (OUT, OUT), (0, 0, 0, 0))
	iw, ih = small_rgba.size
	pad = 6
	scale = min((OUT - pad * 2) / max(1, iw), (OUT - pad * 2) / max(1, ih))
	# keep integer pixel scale for chunkiness
	scale = max(1, int(round(scale)))
	nw, nh = max(1, iw * scale), max(1, ih * scale)
	if nw > OUT - pad * 2 or nh > OUT - pad * 2:
		scale = max(1, min((OUT - pad * 2) // max(1, iw), (OUT - pad * 2) // max(1, ih)))
		nw, nh = max(1, iw * scale), max(1, ih * scale)
	big = small_rgba.resize((nw, nh), Image.NEAREST)
	canvas.paste(big, ((OUT - nw) // 2, (OUT - nh) // 2), big)
	dst.parent.mkdir(parents=True, exist_ok=True)
	canvas.save(dst, "PNG")
	print("pixelated", src.name, "->", dst.relative_to(ROOT), "logical~", logical)


def main() -> None:
	held = ROOT / "assets" / "icons" / "held"
	root_icons = ROOT / "assets" / "icons"
	aug = ROOT / "assets" / "icons" / "augments"
	weapons = [
		"pistol", "shotgun", "assault_rifle", "sniper", "machine_gun",
		"flamethrower", "grenade_launcher", "emp_launcher", "taser", "pierce_pistol",
	]
	summons = [
		"auto_mine", "auto_turret", "combat_drone", "mortar_support", "bomb_support",
		"stat_ammo", "stat_aspeed", "stat_crit_dmg", "stat_damage", "stat_range", "stat_reload",
	]
	for wid in weapons:
		src = held / f"{wid}.png"
		if not src.exists():
			print("missing", src)
			continue
		pixelate(src, src)
		# mirror already-pixelated held into root inventory icon
		Image.open(src).save(root_icons / f"{wid}.png", "PNG")
		print("copied", wid, "-> icons/")
	for sid in summons:
		src = aug / f"{sid}.png"
		if not src.exists():
			print("missing", src)
			continue
		pixelate(src, src)


if __name__ == "__main__":
	main()
