extends Node2D

## 방 좌표 시드로 나무와 자판기를 깔고, 멀리 떨어진 방은 치운다.

const PROP_SCRIPT := preload("res://scripts/world_prop.gd")

var _live: Dictionary = {}


func ensure_room(parent: Node, cell: Vector2i) -> void:
	if Game.series.is_empty() and Loadout.trial.is_empty() and not Loadout.indoor_structures:
		return
	if parent == null or _live.has(cell):
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = absi(int(cell.x) * 374761393 + int(cell.y) * 668265263 + 17)
	var rect := WorldWrap.room_rect(cell).grow(-78.0)
	var center := WorldWrap.room_center(cell)
	var nodes: Array = []
	var spots: Array[Vector2] = []
	var trees := 2 if rng.randf() < 0.65 else 1
	if cell == Vector2i.ZERO or cell == Vector2i(1, 1):
		trees = 1
	for _i in trees:
		var found := _pick_spot(rng, rect, center, cell, spots)
		if found.is_empty():
			continue
		var pos: Vector2 = found[0]
		spots.append(pos)
		nodes.append(_spawn(parent, "tree", pos))
	# 다섯 방에 하나. 시작 방에는 두지 않는다.
	var vendor_here := absi(int(cell.x) * 13 + int(cell.y) * 29) % 5 == 0
	if vendor_here and cell != Vector2i.ZERO and cell != Vector2i(1, 1):
		var vendor_found := _pick_spot(rng, rect, center, cell, spots)
		if not vendor_found.is_empty():
			nodes.append(_spawn(parent, "vendor", vendor_found[0]))
	_live[cell] = nodes


func cull_far(keep: Vector2i) -> void:
	var drop: Array = []
	for key in _live.keys():
		var cell: Vector2i = key
		if maxi(absi(cell.x - keep.x), absi(cell.y - keep.y)) > 2:
			drop.append(cell)
	for cell in drop:
		for node in _live[cell]:
			if is_instance_valid(node):
				node.queue_free()
		_live.erase(cell)


func _pick_spot(rng: RandomNumberGenerator, rect: Rect2, center: Vector2, cell: Vector2i, spots: Array[Vector2]) -> Array:
	for _try in 8:
		var pos := Vector2(
			rng.randf_range(rect.position.x, rect.end.x),
			rng.randf_range(rect.position.y, rect.end.y)
		)
		if WorldWrap.layout == "oval" and WorldWrap.clamp_box(pos, 125.0) != pos:
			continue
		if (WorldWrap.layout == "oval" and pos.length() < 150.0) or (cell == Vector2i.ZERO and pos.distance_to(center) < 150.0):
			continue
		var crowded := false
		for other in spots:
			if pos.distance_to(other) < 220.0:
				crowded = true
				break
		if crowded:
			continue
		return [pos]
	return []


func _spawn(parent: Node, kind: String, at: Vector2) -> Node:
	var prop := StaticBody2D.new()
	prop.set_script(PROP_SCRIPT)
	prop.set("prop_kind", kind)
	parent.add_child(prop)
	if prop.has_method("setup"):
		prop.call("setup", kind, at)
	return prop
