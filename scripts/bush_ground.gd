extends Node2D

## Streams bush/grass tiles under the camera. Visual only.

const TILE_SIZE := 128
const PREFER_BUSH := 0.4
## Extra cells beyond the cover rect so scrolling doesn't pop.
const PAD_CELLS := 2

var _map := BushTileMap.new()
var _tex_cache: Dictionary = {}  # tile_id -> Texture2D
var _cell_id: Dictionary = {}  # Vector2i -> String
var _sprites: Dictionary = {}  # Vector2i -> Sprite2D
var _map_seed: int = 7
var _ready_ok: bool = false
var _last_cmin: Vector2i = Vector2i(2147483647, 2147483647)
var _last_cmax: Vector2i = Vector2i(-2147483648, -2147483648)


func _ready() -> void:
	z_index = -9
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_ensure_catalog()


func _ensure_catalog() -> bool:
	if _ready_ok:
		return true
	_ready_ok = _map.load_catalog()
	if not _ready_ok:
		push_warning("BushGround: catalog load failed")
	return _ready_ok


func sync_cover(center: Vector2, half: Vector2, map_seed: int = -1) -> void:
	if not _ensure_catalog():
		return
	z_index = -9
	if map_seed >= 0:
		_map_seed = map_seed
	var amin := center - half
	var amax := center + half
	var cmin := Vector2i(
		int(floor(amin.x / float(TILE_SIZE))) - PAD_CELLS,
		int(floor(amin.y / float(TILE_SIZE))) - PAD_CELLS
	)
	var cmax := Vector2i(
		int(floor(amax.x / float(TILE_SIZE))) + PAD_CELLS,
		int(floor(amax.y / float(TILE_SIZE))) + PAD_CELLS
	)
	if cmin == _last_cmin and cmax == _last_cmax:
		return
	_last_cmin = cmin
	_last_cmax = cmax
	# Assign missing cells first (any order, 4-neighbor aware).
	for cy in range(cmin.y, cmax.y + 1):
		for cx in range(cmin.x, cmax.x + 1):
			var cell := Vector2i(cx, cy)
			if not _cell_id.has(cell):
				_cell_id[cell] = _pick_cell(cell)
			if not _sprites.has(cell):
				_spawn_sprite(cell)
	_cull_outside(cmin, cmax)


func clear_all() -> void:
	for key in _sprites.keys():
		var spr: Sprite2D = _sprites[key]
		if is_instance_valid(spr):
			spr.queue_free()
	_sprites.clear()
	_cell_id.clear()


func _pick_cell(cell: Vector2i) -> String:
	var n = _edge_of(cell + Vector2i(0, -1), "S")
	var e = _edge_of(cell + Vector2i(1, 0), "W")
	var s = _edge_of(cell + Vector2i(0, 1), "N")
	var w = _edge_of(cell + Vector2i(-1, 0), "E")
	# Deterministic jitter per cell so revisits stay stable.
	var cell_seed := int(hash(Vector3i(cell.x, cell.y, _map_seed)))
	return _map.pick_for_neighbors(n, e, s, w, PREFER_BUSH, cell_seed)


func _edge_of(cell: Vector2i, side: String):
	if not _cell_id.has(cell):
		return null
	var tid: String = _cell_id[cell]
	if not _map.tiles.has(tid):
		return null
	return _map.tiles[tid][side]


func _spawn_sprite(cell: Vector2i) -> void:
	var tid: String = str(_cell_id.get(cell, ""))
	var tex := _texture_for(tid)
	var spr := Sprite2D.new()
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.texture = tex
	spr.position = Vector2(cell.x * TILE_SIZE, cell.y * TILE_SIZE)
	if tex != null:
		var sz := tex.get_size()
		if sz.x > 0.0 and sz.y > 0.0:
			spr.scale = Vector2(float(TILE_SIZE) / sz.x, float(TILE_SIZE) / sz.y)
	add_child(spr)
	_sprites[cell] = spr


func _texture_for(tile_id: String) -> Texture2D:
	if tile_id == "":
		return null
	if _tex_cache.has(tile_id):
		return _tex_cache[tile_id]
	var path := _map.texture_path(tile_id)
	if path == "" or not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	_tex_cache[tile_id] = tex
	return tex


func _cull_outside(cmin: Vector2i, cmax: Vector2i) -> void:
	var drop: Array[Vector2i] = []
	for key in _sprites.keys():
		var cell: Vector2i = key
		if cell.x < cmin.x or cell.x > cmax.x or cell.y < cmin.y or cell.y > cmax.y:
			drop.append(cell)
	for cell in drop:
		var spr: Sprite2D = _sprites[cell]
		_sprites.erase(cell)
		if is_instance_valid(spr):
			spr.queue_free()
		# Keep _cell_id so returning to an area stays seamless.
