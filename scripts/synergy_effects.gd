extends RefCounted
## 연계로 나온 공격은 원래 무기의 피해로 집계하되 직접 공격 판정을 다시 거치지 않는다.
const FIRE := Color("ff9245")
const ARC := Color("68dbfa")
const GOLD := Color("ffdb8a")
const STEEL := Color("bbe3ff")
var p: CharacterBody2D
var now := 0.0


func _live(e) -> bool:
	return is_instance_valid(e) and e.is_inside_tree() and not e.is_queued_for_deletion() and e.hp > 0 and not e.ward


func _unit(id: int):
	return instance_from_id(id) if is_instance_id_valid(id) else null


func _near(at: Vector2, radius: float, exclude := 0) -> Array:
	var result := []
	for e in p.get_tree().get_nodes_in_group("enemies"):
		if _live(e) and e.get_instance_id() != exclude and e.global_position.distance_squared_to(at) <= radius * radius:
			result.append(e)
	return result


func _nearest(at: Vector2, radius: float, exclude: int):
	var best = null
	for e in _near(at, radius, exclude):
		var d: float = at.distance_to(e.global_position)
		if d <= radius:
			best = e
			radius = d
	return best


func _hit(e, amount: float, source: String, at := Vector2.ZERO, force := 0.0) -> void:
	if not _live(e) or amount <= 0 or not Game.running:
		return
	DmgNumbers.pending_crit = false
	var style := int(WeaponCatalog.get_by_id(source).get("fx_style", 0))
	e.take_damage(amount, at, style, source == "emp_launcher", force, source)


func _slow(e, duration: float, speed: float) -> void:
	if _live(e) and e.has_method("apply_slow"):
		e.apply_slow(duration, speed)


func _pull(e, at: Vector2, strength: float) -> void:
	if e.get("rank") != "boss" and not e.is_in_group("shrine_guard") and e.get("dummy") != true:
		e.global_position = e.global_position.lerp(at, strength)
