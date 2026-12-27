extends Node2D

## 방을 벗어나면 물리 노드만 정리한다. 남은 체력과 재생 시각은 게임 시간 기준이다.
const PROP := preload("res://scripts/world_prop.gd")
const REGROW_MIN := 25.0
const REGROW_MAX := 55.0

var _rooms := {} # Vector2i -> [{pos, hp, due}]
var _live := {} # 현재 방들과 인근 방의 부쉬 노드
var _rng := RandomNumberGenerator.new()
var _next_check := 0.0


func _ready() -> void:
	if Game.series in ["seed", "daily"]:
		_rng.seed = Game.code.hash()


func snapshot() -> Dictionary:
	return {"rooms": _rooms.duplicate(true), "seed": _rng.seed, "state": _rng.state}


func restore(saved: Dictionary) -> void:
	if not saved.get("rooms") is Dictionary or not saved.get("seed") is int or not saved.get("state") is int:
		return
	for cell in saved.rooms:
		var slots = saved.rooms[cell]
		if cell is Vector2i and slots is Array and slots.size() in [1, 2] and slots.all(_valid_slot):
			_rooms[cell] = slots.duplicate(true)
	_rng.seed = saved.seed
	_rng.state = saved.state


func _valid_slot(slot) -> bool:
	if not slot is Dictionary or not slot.get("pos") is Vector2 or not slot.pos.is_finite():
		return false
	for key in ["hp", "due"]:
		if not slot.get(key) is float or not is_finite(slot[key]) or slot[key] < 0:
			return false
	return slot.hp <= PROP.BUSH_HP


func ensure_room(cell: Vector2i) -> void:
	if _live.has(cell):
		return
	if not _rooms.has(cell):
		var count := 1 if cell == WorldWrap.room_of(Vector2.ZERO) or _rng.randf() >= 0.65 else 2
		var slots := []
		for i in count:
			slots.append({"pos": Vector2.ZERO, "hp": 0.0, "due": 0.0})
		_rooms[cell] = slots
	var nodes := []
	nodes.resize(_rooms[cell].size())
	_live[cell] = nodes
	_fill(cell)


func cull_far(keep: Vector2i) -> void:
	for cell: Vector2i in _live.keys():
		if maxi(absi(cell.x - keep.x), absi(cell.y - keep.y)) <= 2:
			continue
		for node in _live[cell]:
			if is_instance_valid(node):
				node.queue_free()
		_live.erase(cell)


func _process(_delta: float) -> void:
	if not Game.running or Game.boss_phase or Game.elapsed < _next_check:
		return
	_next_check = Game.elapsed + 0.5
	for cell in _live:
		_fill(cell)


func _fill(cell: Vector2i) -> void:
	var world = get_parent()
	for i in _rooms[cell].size():
		if is_instance_valid(_live[cell][i]):
			continue
		var slot: Dictionary = _rooms[cell][i]
		if slot.hp <= 0:
			if Game.boss_phase or Game.elapsed < slot.due:
				continue
			var point := _pick_spot(cell, slot.pos)
			if not point.is_finite():
				# 공간이 부족하면 적이나 플레이어 위에 강제로 만들지 않는다.
				slot.due = Game.elapsed + 2.0
				continue
			slot.pos = point
			slot.hp = PROP.BUSH_HP
			slot.due = 0.0
		if Game.boss_phase and WorldWrap.layout == "oval":
			var radii: Vector2 = world._arena_half - Vector2.ONE * WorldWrap.box_pad()
			if WorldWrap.clamp_ellipse(slot.pos, world._arena_center, radii) != slot.pos:
				continue
		var bush := PROP.new()
		bush.position = slot.pos
		world.entities.add_child(bush)
		bush.hp = slot.hp
		bush.hp_changed.connect(_on_hp_changed.bind(slot))
		_live[cell][i] = bush


func _on_hp_changed(value: float, slot: Dictionary) -> void:
	slot.hp = value
	if value <= 0:
		slot.due = Game.elapsed + _rng.randf_range(REGROW_MIN, REGROW_MAX)


func _pick_spot(cell: Vector2i, previous: Vector2) -> Vector2:
	var world = get_parent()
	var area := WorldWrap.room_rect(cell).grow(-80.0)
	var actors := get_tree().get_nodes_in_group("enemies")
	var bushes := get_tree().get_nodes_in_group("world_props")
	var safe_distance := minf(145.0, WorldWrap.ROOM.y * 0.32)
	var site_distance := maxf(48.0, 85.0 * world.field.site_scale)
	for attempt in 96:
		var pos := Vector2(_rng.randf_range(area.position.x, area.end.x), _rng.randf_range(area.position.y, area.end.y))
		if WorldWrap.layout == "oval" and WorldWrap.clamp_box(pos, 90.0) != pos:
			continue
		if pos.distance_to(previous) < 56.0 or pos.distance_to(world.player.global_position) < safe_distance:
			continue
		if world.field.sites.any(func(site): return pos.distance_to(site.pos) < site_distance):
			continue
		if bushes.any(func(b): return pos.distance_to(b.position) < 110.0):
			continue
		if actors.any(func(e): return pos.distance_to(e.position) < (80.0 if e.rank == "boss" else 52.0)):
			continue
		return pos
	return Vector2.INF
