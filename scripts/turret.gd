extends Node2D

var owner_player: Node
var rank: int = 1
var damage_type: int = DamageTypes.Type.PIERCE
var lifetime: float = 6.0
var fire_cd: float = 0.0
var body: Sprite2D


func setup(player: Node, turret_rank: int = 1, dtype: int = DamageTypes.Type.PIERCE) -> void:
	owner_player = player
	rank = turret_rank
	damage_type = dtype
	lifetime = 5.0 + float(rank) * 1.4
	fire_cd = 0.25


func _ready() -> void:
	body = Sprite2D.new()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.centered = true
	body.scale = Vector2(1.7, 1.7)
	var path := "res://assets/icons/machine_gun.png"
	if ResourceLoader.exists(path):
		body.texture = load(path)
	add_child(body)

	var pedestal := Polygon2D.new()
	pedestal.color = Color(0.18, 0.12, 0.12)
	pedestal.polygon = PackedVector2Array([
		Vector2(-10, 8), Vector2(10, 8), Vector2(14, 14), Vector2(-14, 14)
	])
	add_child(pedestal)
	Vfx.ring(global_position, Color(0.72, 0.28, 0.22, 0.8), 18.0, 0.25)


func _physics_process(delta: float) -> void:
	if not Game.running:
		return
	lifetime -= delta
	fire_cd = maxf(0.0, fire_cd - delta)
	if lifetime <= 0.0:
		Vfx.burst(global_position, Color(0.7, 0.2, 0.18), 6, 70.0, 0.2)
		queue_free()
		return
	var target := _nearest_enemy(320.0)
	if target == null:
		return
	var dir := (target.global_position - global_position).normalized()
	body.rotation = dir.angle()
	body.flip_v = absf(dir.angle()) > PI * 0.5
	if fire_cd > 0.0:
		return
	fire_cd = maxf(0.12, 0.42 - float(rank) * 0.035)
	if owner_player != null and is_instance_valid(owner_player):
		owner_player.call("_deal_to", target, 8.0 + 4.0 * float(rank), damage_type, false, 10.0)
	Vfx.muzzle_flash(global_position + dir * 16.0, dir, DamageTypes.TYPE_COLORS[damage_type])
	Vfx.trail_streak(target.global_position, dir, DamageTypes.TYPE_COLORS[damage_type], 26.0)
	Sfx.play("shot_mg", 0.9 + float(rank) * 0.02, -8.0, 40)


func _nearest_enemy(max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_dist * max_dist
	for body_node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body_node):
			continue
		var e := body_node as Node2D
		var d := e.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = e
	return best
