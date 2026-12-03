extends RefCounted
class_name BushTileMap

## Visual bush/grass tile continuity (not walkability).
## Edge contract mirrors tools/bush_tile_kit.py:
##   neighbor below.N must match this.S
##   neighbor right.W must match this.E
## Edge codes are strings of B/G (bush/grass), length = edge_samples.

const CATALOG_PATH := "res://assets/tiles/bush/catalog.json"
const TILES_DIR := "res://assets/tiles/bush/"

var edge_samples: int = 8
var tiles: Dictionary = {}  # id -> {N,E,S,W,file,bush_fill}
var _rng := RandomNumberGenerator.new()


func load_catalog(path: String = CATALOG_PATH) -> bool:
	if not FileAccess.file_exists(path):
		push_warning("BushTileMap: catalog missing: %s (run tools/bush_tile_kit.py)" % path)
		return false
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return false
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return false
	edge_samples = int(data.get("edge_samples", 8))
	tiles.clear()
	for item in data.get("tiles", []):
		if typeof(item) != TYPE_DICTIONARY:
			continue
		var id := str(item.get("id", ""))
		if id == "":
			continue
		tiles[id] = {
			"id": id,
			"file": str(item.get("file", "")),
			"N": _bits_from_any(item.get("N", [])),
			"E": _bits_from_any(item.get("E", [])),
			"S": _bits_from_any(item.get("S", [])),
			"W": _bits_from_any(item.get("W", [])),
			"bush_fill": float(item.get("bush_fill", 0.0)),
		}
	return not tiles.is_empty()


func generate(width: int, height: int, map_seed: int = 7, prefer_bush: float = -1.0) -> Array:
	## Returns Array[Array[String]] of tile ids.
	if tiles.is_empty() and not load_catalog():
		return []
	_rng.seed = map_seed
	var ids: Array = tiles.keys()
	var grid: Array = []
	for y in range(height):
		var row: Array = []
		for x in range(width):
			var n = tiles[grid[y - 1][x]]["S"] if y > 0 else null
			var w = tiles[row[x - 1]]["E"] if x > 0 else null
			row.append(pick_for_neighbors(n, null, null, w, prefer_bush, -1))
		grid.append(row)
	return grid


## 좌우/상하가 맞물리도록 가장자리를 한 번 더 고른다.
func generate_wrapped(width: int, height: int, map_seed: int = 7, prefer_bush: float = -1.0) -> Array:
	var grid: Array = generate(width, height, map_seed, prefer_bush)
	if grid.is_empty() or width < 2 or height < 2:
		return grid
	for y in range(height):
		grid[y][0] = _repick_wrapped(grid, 0, y, width, height, prefer_bush, map_seed)
	for x in range(width):
		grid[0][x] = _repick_wrapped(grid, x, 0, width, height, prefer_bush, map_seed)
	grid[0][0] = _repick_wrapped(grid, 0, 0, width, height, prefer_bush, map_seed)
	return grid


func _repick_wrapped(grid: Array, x: int, y: int, width: int, height: int, prefer_bush: float, map_seed: int) -> String:
	var n = tiles[grid[posmod(y - 1, height)][x]]["S"]
	var s = tiles[grid[posmod(y + 1, height)][x]]["N"]
	var e = tiles[grid[y][posmod(x + 1, width)]]["W"]
	var w = tiles[grid[y][posmod(x - 1, width)]]["E"]
	var cell_seed := int(hash(Vector3i(x, y, map_seed + 97)))
	return pick_for_neighbors(n, e, s, w, prefer_bush, cell_seed)


func pick_for_neighbors(n, e, s, w, prefer_bush: float = -1.0, cell_seed: int = -1) -> String:
	## n/e/s/w: edge bit arrays from neighbors, or null if missing.
	if tiles.is_empty() and not load_catalog():
		return ""
	var seed_i := cell_seed if cell_seed >= 0 else int(_rng.randi())
	var ids: Array = tiles.keys()
	var cands: Array = _candidates4(ids, n, e, s, w, 0)
	if cands.is_empty():
		cands = _candidates4(ids, n, e, s, w, 1)
	if cands.is_empty():
		cands = ids.duplicate()
	var best := str(cands[0])
	var best_score := _score_seeded(best, prefer_bush, seed_i)
	for i in range(1, cands.size()):
		var tid := str(cands[i])
		var sc := _score_seeded(tid, prefer_bush, seed_i)
		if sc > best_score:
			best = tid
			best_score = sc
	return best


func texture_path(tile_id: String) -> String:
	if not tiles.has(tile_id):
		return ""
	return TILES_DIR + str(tiles[tile_id]["file"])


func edges_compatible(a: Array, b: Array, max_mismatch: int = 0) -> bool:
	if a.size() != b.size():
		return false
	var bad := 0
	for i in range(a.size()):
		if int(a[i]) != int(b[i]):
			bad += 1
			if bad > max_mismatch:
				return false
	return true


func verify(grid: Array, max_mismatch: int = 0) -> int:
	var bad := 0
	var h := grid.size()
	if h == 0:
		return 0
	var w: int = grid[0].size()
	for y in range(h):
		for x in range(w):
			var t: Dictionary = tiles[str(grid[y][x])]
			if x + 1 < w:
				var r: Dictionary = tiles[str(grid[y][x + 1])]
				if not edges_compatible(t["E"], r["W"], max_mismatch):
					bad += 1
			if y + 1 < h:
				var d: Dictionary = tiles[str(grid[y + 1][x])]
				if not edges_compatible(t["S"], d["N"], max_mismatch):
					bad += 1
	return bad


func _candidates4(ids: Array, n, e, s, w, allow: int) -> Array:
	var out: Array = []
	for tid in ids:
		var t: Dictionary = tiles[tid]
		if n != null and not edges_compatible(t["N"], n, allow):
			continue
		if e != null and not edges_compatible(t["E"], e, allow):
			continue
		if s != null and not edges_compatible(t["S"], s, allow):
			continue
		if w != null and not edges_compatible(t["W"], w, allow):
			continue
		out.append(tid)
	return out


func _score(tid: String, prefer_bush: float) -> float:
	return _score_seeded(tid, prefer_bush, int(_rng.randi()))


func _score_seeded(tid: String, prefer_bush: float, seed_i: int) -> float:
	# Stable jitter from ids (no RNG during compare).
	var h := int(hash(tid) ^ seed_i)
	var jitter := float(absi(h) % 1000) / 1000.0
	if prefer_bush < 0.0:
		return jitter
	var fill := float(tiles[tid]["bush_fill"])
	return -absf(fill - prefer_bush) + jitter * 0.15


func _bits_from_any(v) -> Array:
	var out: Array = []
	if typeof(v) == TYPE_ARRAY:
		for x in v:
			out.append(int(x))
	elif typeof(v) == TYPE_STRING:
		for ch in str(v):
			out.append(1 if ch == "B" or ch == "1" else 0)
	return out
