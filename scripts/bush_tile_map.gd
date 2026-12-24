extends RefCounted
class_name BushTileMap

## 모서리 4개를 공유하면 마지막 타일까지 양쪽 이음새를 확정할 수 있다.
## 비트 순서는 왼쪽 위, 오른쪽 위, 오른쪽 아래, 왼쪽 아래다.
const VARIANTS := [
	"t30", "t20_r270", "t20", "t01_r270",
	"t20_r90", "t32_r90", "t01", "t02_r180",
	"t20_r180", "t01_r180", "t32", "t02_r90",
	"t01_r90", "t02", "t02_r270", "t12"
]
# t20 원본에서 모서리 색이 바뀌는 지점이 중앙보다 8픽셀 치우쳐 있다.
const OFFSETS := {"t20":Vector2(8,0), "t20_r90":Vector2(0,8),
	"t20_r180":Vector2(-8,0), "t20_r270":Vector2(0,-8)}

const CATALOG_PATH := "res://assets/tiles/bush/catalog.json"
const TILES_DIR := "res://assets/tiles/bush/"

var edge_samples: int = 8
var tiles: Dictionary = {}  # id -> {N,E,S,W,file,bush_fill}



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
	for key in VARIANTS:
		if not tiles.has(key) or not ResourceLoader.exists(texture_path(key)):
			push_error("Missing terrain tile " + key)
			return false
	return true


func generate(width: int, height: int, map_seed: int = 7, prefer_bush: float = -1.0) -> Array:
	return _fill_grid(width,height,map_seed,prefer_bush,false)


func generate_wrapped(width: int, height: int, map_seed: int = 7, prefer_bush: float = -1.0) -> Array:
	return _fill_grid(width,height,map_seed,prefer_bush,true)


func _fill_grid(w: int, h: int, map_seed: int, density: float, wrap: bool) -> Array:
	if w <= 0 or h <= 0 or (tiles.is_empty() and not load_catalog()):
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = map_seed
	var stride := w if wrap else w+1
	var rows := h if wrap else h+1
	var noise := PackedFloat32Array()
	for i in stride*rows:
		noise.append(rng.randf())
	var corners := PackedByteArray()
	# 인접 교차점의 영향을 섞어 잘게 흩어진 풀 대신 길게 이어지는 군락을 만든다.
	for y in rows:
		for x in stride:
			var n := y*stride+x
			var left := y*stride+posmod(x-1,stride)
			var up := posmod(y-1,rows)*stride+x
			var value := noise[n]*0.6 + (noise[left]+noise[up])*0.2
			var threshold := 0.5 if density < 0 else lerpf(0.2,0.8,clampf(density,0,1))
			corners.append(int(value < threshold))
	var grid := []
	for y in h:
		var row := []
		for x in w:
			var a := y*stride
			var b := ((y+1)%rows)*stride
			var r := (x+1)%stride
			var mask := corners[a+x]+2*corners[a+r]+4*corners[b+r]+8*corners[b+x]
			row.append(VARIANTS[mask])
		grid.append(row)
	return grid


func _wrap_mismatches(grid: Array) -> int:
	var bad := 0
	var h := grid.size()
	if h == 0:
		return 0
	var w: int = grid[0].size()
	for y in range(h):
		var left: Dictionary = tiles[str(grid[y][0])]
		var right: Dictionary = tiles[str(grid[y][w - 1])]
		if not edges_compatible(right["E"], left["W"], 0):
			bad += 1
	for x in range(w):
		var top: Dictionary = tiles[str(grid[0][x])]
		var bot: Dictionary = tiles[str(grid[h - 1][x])]
		if not edges_compatible(bot["S"], top["N"], 0):
			bad += 1
	return bad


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


func _bits_from_any(v) -> Array:
	var out: Array = []
	if typeof(v) == TYPE_ARRAY:
		for x in v:
			out.append(int(x))
	elif typeof(v) == TYPE_STRING:
		for ch in str(v):
			out.append(1 if ch == "B" or ch == "1" else 0)
	return out
