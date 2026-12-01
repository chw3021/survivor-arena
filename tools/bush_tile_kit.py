# -*- coding: utf-8 -*-
"""Bush/grass tile continuity kit.

Goal: place low-fi tiles so dark bush blobs continue across tile borders
(visual only - not walkable pathfinding).

Pipeline:
  1) slice a blue-grid reference sheet into individual tiles
  2) fingerprint N/E/S/W edges (bush=1, grass=0)
  3) generate a WxH map by edge-matching against the catalog
  4) stitch a preview PNG

Later: drop hand-made tiles into assets/tiles/bush/tiles/ with the same
edge contract; re-run analyze + generate.
"""
from __future__ import annotations

import json
import math
import random
from dataclasses import asdict, dataclass
from pathlib import Path

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
OUT_DIR = ROOT / "assets" / "tiles" / "bush"
TILES_DIR = OUT_DIR / "tiles"
DEFAULT_SHEET = Path(
	r"C:\Users\nohyo\.cursor\projects\c-Users-nohyo-Projects-survivor-arena\assets"
	r"\image-567e56a4-e7c0-4dd1-b515-a4a63cee0002.png"
)
# Measured from the attached 4x4 sheet (blue guides).
GRID_XS = [33, 161, 289, 417, 545]
GRID_YS = [20, 148, 276, 404, 532]
GRASS = (139, 163, 122)
BUSH = (109, 134, 105)
EDGE_SAMPLES = 8  # bins per edge; keep small so hand tiles stay manageable
INSET = 2  # skip blue guide bleed


@dataclass
class TileSpec:
	id: str
	file: str
	row: int
	col: int
	# edge fingerprints: length EDGE_SAMPLES, 1=bush 0=grass, left->right / top->bottom
	N: list[int]
	E: list[int]
	S: list[int]
	W: list[int]
	bush_fill: float  # 0..1


def _dist(a: tuple[int, int, int], b: tuple[int, int, int]) -> float:
	return math.sqrt(sum((x - y) ** 2 for x, y in zip(a, b)))


def is_bush(rgb: tuple[int, int, int]) -> bool:
	return _dist(rgb, BUSH) <= _dist(rgb, GRASS)


def _pack_edge(bits: list[int], n: int = EDGE_SAMPLES) -> list[int]:
	out: list[int] = []
	for i in range(n):
		a = int(i * len(bits) / n)
		b = int((i + 1) * len(bits) / n)
		chunk = bits[a:b] or [0]
		out.append(1 if (sum(chunk) / len(chunk)) >= 0.45 else 0)
	return out


def edge_key(bits: list[int]) -> str:
	return "".join("B" if v else "G" for v in bits)


def edges_compatible(a: list[int], b: list[int], max_mismatch: int = 0) -> bool:
	if len(a) != len(b):
		return False
	return sum(1 for x, y in zip(a, b) if x != y) <= max_mismatch


def slice_sheet(sheet: Path = DEFAULT_SHEET) -> list[Image.Image]:
	im = Image.open(sheet).convert("RGB")
	OUT_DIR.mkdir(parents=True, exist_ok=True)
	TILES_DIR.mkdir(parents=True, exist_ok=True)
	# keep a local copy of the reference sheet
	im.save(OUT_DIR / "reference_sheet.png")
	tiles: list[Image.Image] = []
	for r in range(4):
		for c in range(4):
			x0, x1 = GRID_XS[c] + INSET, GRID_XS[c + 1] - INSET
			y0, y1 = GRID_YS[r] + INSET, GRID_YS[r + 1] - INSET
			tile = im.crop((x0, y0, x1, y1))
			# normalize to square power-ish size for later swaps
			tile = tile.resize((128, 128), Image.NEAREST)
			tid = f"t{r}{c}"
			tile.save(TILES_DIR / f"{tid}.png")
			tiles.append(tile)
			print("sliced", tid, tile.size)
	return tiles


def analyze_tile(im: Image.Image, tid: str, row: int, col: int) -> TileSpec:
	px = im.load()
	w, h = im.size
	N = _pack_edge([1 if is_bush(px[x, 0]) else 0 for x in range(w)])
	S = _pack_edge([1 if is_bush(px[x, h - 1]) else 0 for x in range(w)])
	W = _pack_edge([1 if is_bush(px[0, y]) else 0 for y in range(h)])
	E = _pack_edge([1 if is_bush(px[w - 1, y]) else 0 for y in range(h)])
	bush = 0
	total = 0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			total += 1
			if is_bush(px[x, y]):
				bush += 1
	return TileSpec(
		id=tid,
		file=f"tiles/{tid}.png",
		row=row,
		col=col,
		N=N,
		E=E,
		S=S,
		W=W,
		bush_fill=round(bush / max(1, total), 3),
	)


def _rotate_bits_cw(n: list[int], e: list[int], s: list[int], w: list[int]) -> tuple:
	# 90deg CW: newN=oldW reversed, newE=oldN, newS=oldE reversed, newW=oldS
	return (list(reversed(w)), list(n), list(reversed(e)), list(s))


def expand_rotations(specs: list[TileSpec]) -> list[TileSpec]:
	"""Write rotated PNGs and return base+rotation TileSpecs (dedup by edges)."""
	out: list[TileSpec] = []
	seen: set[tuple] = set()
	for spec in specs:
		im = Image.open(TILES_DIR / f"{spec.id}.png").convert("RGB")
		n, e, s, w = list(spec.N), list(spec.E), list(spec.S), list(spec.W)
		cur = im
		for rot in range(4):
			sig = (tuple(n), tuple(e), tuple(s), tuple(w))
			if sig not in seen:
				seen.add(sig)
				tid = spec.id if rot == 0 else f"{spec.id}_r{rot * 90}"
				if rot > 0:
					cur.save(TILES_DIR / f"{tid}.png")
				out.append(
					TileSpec(
						id=tid,
						file=f"tiles/{tid}.png",
						row=spec.row,
						col=spec.col,
						N=n,
						E=e,
						S=s,
						W=w,
						bush_fill=spec.bush_fill,
					)
				)
			n, e, s, w = _rotate_bits_cw(n, e, s, w)
			cur = cur.transpose(Image.Transpose.ROTATE_270)  # CW visually = ROTATE_270 in PIL? 
			# PIL ROTATE_90 is CCW; ROTATE_270 is CW.
	print("catalog tiles after rotations:", len(out))
	return out


def build_catalog(sheet: Path = DEFAULT_SHEET, with_rotations: bool = True) -> dict:
	slice_sheet(sheet)
	specs: list[TileSpec] = []
	for r in range(4):
		for c in range(4):
			tid = f"t{r}{c}"
			im = Image.open(TILES_DIR / f"{tid}.png").convert("RGB")
			specs.append(analyze_tile(im, tid, r, c))
	if with_rotations:
		specs = expand_rotations(specs)
	# adjacency index: which tiles can sit south of a given N-edge key, etc.
	by_edge = {"N": {}, "E": {}, "S": {}, "W": {}}
	for spec in specs:
		for side in ("N", "E", "S", "W"):
			key = edge_key(getattr(spec, side))
			by_edge[side].setdefault(key, []).append(spec.id)
	catalog = {
		"edge_samples": EDGE_SAMPLES,
		"grass_rgb": list(GRASS),
		"bush_rgb": list(BUSH),
		"tiles": [asdict(s) for s in specs],
		"by_edge": by_edge,
		"notes": (
			"Edges must match across shared borders: "
			"tile.S == neighbor_below.N, tile.E == neighbor_right.W. "
			"B=bush, G=grass. "
			"Later: drop hand-made 128x128 PNGs into tiles/ and re-run analyze."
		),
	}
	path = OUT_DIR / "catalog.json"
	path.write_text(json.dumps(catalog, indent=2), encoding="utf-8")
	print("wrote", path)
	return catalog


def load_catalog() -> dict:
	path = OUT_DIR / "catalog.json"
	if not path.exists():
		return build_catalog()
	return json.loads(path.read_text(encoding="utf-8"))


def _generate_once(
	tiles: dict,
	ids: list[str],
	width: int,
	height: int,
	rng: random.Random,
	max_mismatch: int,
	prefer_bush: float | None,
) -> list[list[str]] | None:
	grid: list[list[str | None]] = [[None] * width for _ in range(height)]

	def score(tid: str) -> float:
		if prefer_bush is None:
			return rng.random()
		fill = float(tiles[tid]["bush_fill"])
		return -abs(fill - prefer_bush) + rng.random() * 0.15

	for y in range(height):
		for x in range(width):
			need_n = tiles[grid[y - 1][x]]["S"] if y > 0 else None  # type: ignore[index]
			need_w = tiles[grid[y][x - 1]]["E"] if x > 0 else None  # type: ignore[index]
			cands = [
				tid
				for tid in ids
				if (need_n is None or edges_compatible(tiles[tid]["N"], need_n, max_mismatch))
				and (need_w is None or edges_compatible(tiles[tid]["W"], need_w, max_mismatch))
			]
			if not cands:
				return None
			cands.sort(key=score, reverse=True)
			grid[y][x] = cands[0]
	return [[cell if cell is not None else ids[0] for cell in row] for row in grid]


def generate_map(
	width: int,
	height: int,
	seed: int = 7,
	max_mismatch: int = 0,
	prefer_bush: float | None = None,
	attempts: int = 32,
) -> list[list[str]]:
	"""Scanline place tiles so shared edges match.

	prefer_bush: if set (0..1), bias toward tiles whose bush_fill is near that value.
	Retries with new RNG streams until an exact-fit map is found (or softens mismatch).
	"""
	cat = load_catalog()
	tiles = {t["id"]: t for t in cat["tiles"]}
	ids = list(tiles.keys())
	for allow in range(max_mismatch, EDGE_SAMPLES + 1):
		for attempt in range(attempts if allow == max_mismatch else max(4, attempts // 4)):
			rng = random.Random(seed + attempt * 17 + allow * 1009)
			grid = _generate_once(tiles, ids, width, height, rng, allow, prefer_bush)
			if grid is not None:
				if allow > max_mismatch:
					print("warn: generated with edge mismatch allowance", allow)
				return grid
	# last resort: unconstrained random (should never hit with grass tile t30)
	rng = random.Random(seed)
	return [[rng.choice(ids) for _ in range(width)] for _ in range(height)]


def stitch_preview(grid: list[list[str]], out_name: str = "preview_map.png") -> Path:
	cat = load_catalog()
	tiles = {t["id"]: t for t in cat["tiles"]}
	h = len(grid)
	w = len(grid[0]) if h else 0
	ts = 128
	canvas = Image.new("RGB", (w * ts, h * ts), GRASS)
	for y, row in enumerate(grid):
		for x, tid in enumerate(row):
			im = Image.open(OUT_DIR / tiles[tid]["file"]).convert("RGB")
			if im.size != (ts, ts):
				im = im.resize((ts, ts), Image.NEAREST)
			canvas.paste(im, (x * ts, y * ts))
	out = OUT_DIR / out_name
	canvas.save(out)
	print("wrote", out, "grid", w, "x", h)
	return out


def verify_grid(grid: list[list[str]], max_mismatch: int = 0, quiet: bool = False) -> int:
	cat = load_catalog()
	tiles = {t["id"]: t for t in cat["tiles"]}
	bad = 0
	h = len(grid)
	w = len(grid[0]) if h else 0
	for y in range(h):
		for x in range(w):
			t = tiles[grid[y][x]]
			if x + 1 < w:
				r = tiles[grid[y][x + 1]]
				if not edges_compatible(t["E"], r["W"], max_mismatch):
					bad += 1
			if y + 1 < h:
				d = tiles[grid[y + 1][x]]
				if not edges_compatible(t["S"], d["N"], max_mismatch):
					bad += 1
	if not quiet:
		print("edge mismatches:", bad)
	return bad


def self_check() -> None:
	build_catalog()
	g = generate_map(8, 6, seed=42, prefer_bush=0.35)
	verify_grid(g, max_mismatch=0)
	stitch_preview(g, "preview_map.png")
	# also dump edge legend
	cat = load_catalog()
	print("--- tile edges ---")
	for t in cat["tiles"]:
		print(
			t["id"],
			"N",
			edge_key(t["N"]),
			"E",
			edge_key(t["E"]),
			"S",
			edge_key(t["S"]),
			"W",
			edge_key(t["W"]),
			"fill",
			t["bush_fill"],
		)


if __name__ == "__main__":
	self_check()
