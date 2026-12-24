extends Node2D

## Streams bush/grass tiles under the camera. Visual only.

const TILE_SIZE := 128
const PREFER_BUSH := 0.28
## Extra cells beyond the cover rect so scrolling doesn't pop.
const PAD_CELLS := 2

var _map := BushTileMap.new()
var _materials := {}
var _tex_cache: Dictionary = {}  # tile_id -> Texture2D
var _sprites: Dictionary = {}  # Vector2i -> Sprite2D
var _grid: Array = []
var _grid_w: int = 0
var _grid_h: int = 0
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
	if map_seed >= 0 and map_seed != _map_seed:
		_map_seed = map_seed
		clear_all()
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
	_ensure_wrapped_grid()
	for cy in range(cmin.y, cmax.y + 1):
		for cx in range(cmin.x, cmax.x + 1):
			var cell := Vector2i(cx, cy)
			if not _sprites.has(cell):
				_spawn_sprite(cell)
	_cull_outside(cmin, cmax)


func clear_all() -> void:
	for key in _sprites.keys():
		var spr: Sprite2D = _sprites[key]
		if is_instance_valid(spr):
			spr.queue_free()
	_sprites.clear()
	_grid.clear()
	_last_cmin = Vector2i(2147483647,2147483647)


func _ensure_wrapped_grid() -> void:
	if not _grid.is_empty():
		return
	_grid_w = WorldWrap.CELLS.x
	_grid_h = WorldWrap.CELLS.y
	_grid = _map.generate_wrapped(_grid_w, _grid_h, _map_seed, PREFER_BUSH)


func _wrapped_tile(cell: Vector2i) -> String:
	if _grid.is_empty() or _grid_w <= 0 or _grid_h <= 0:
		return ""
	var x := posmod(cell.x, _grid_w)
	var y := posmod(cell.y, _grid_h)
	return str(_grid[y][x])


func _spawn_sprite(cell: Vector2i) -> void:
	var tid: String = _wrapped_tile(cell)
	var tex := _texture_for(tid)
	var spr := Sprite2D.new()
	spr.centered = false
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.texture = tex
	if BushTileMap.OFFSETS.has(tid):
		if not _materials.has(tid):
			var mat := ShaderMaterial.new()
			mat.shader = preload("res://scripts/bush_seam.gdshader")
			mat.set_shader_parameter("shift",BushTileMap.OFFSETS[tid])
			_materials[tid] = mat
		spr.material = _materials[tid]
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
