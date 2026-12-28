extends Node2D

var owner_player: Node
var rank: int = 1
var damage_type: int = DamageTypes.Type.PIERCE
var awakened: bool = false
var lifetime: float = 6.0
var fire_cd: float = 0.0
var shots: int = 0
var bastion := false
var body: Sprite2D
var pedestal: Polygon2D
var ring_fx: Polygon2D


func setup(player: Node, turret_rank: int = 1, dtype: int = DamageTypes.Type.PIERCE, is_awakened: bool = false) -> void:
	owner_player = player
	rank = turret_rank
	damage_type = dtype
	awakened = is_awakened
	lifetime = (8.0 if awakened else 5.0) + float(rank)
	bastion = player.has_method("has_support_effect") and player.call("has_support_effect", "auto_turret", "turret_bastion")
	if bastion:
		lifetime *= 1.25
	fire_cd = 0.2


func _ready() -> void:
	pedestal = Polygon2D.new()
	pedestal.color = Color(0.16, 0.1, 0.1, 0.95)
	pedestal.polygon = PackedVector2Array([
		Vector2(-12,8), Vector2(12,8), Vector2(12,12), Vector2(16,12), Vector2(16,16), Vector2(-16,16), Vector2(-16,12), Vector2(-12,12)
	])
	add_child(pedestal)

	ring_fx = Polygon2D.new()
	ring_fx.color = Color(0.72, 0.28, 0.22, 0.25)
	ring_fx.polygon = PackedVector2Array([
		Vector2(-18,5),Vector2(18,5),Vector2(18,9),Vector2(14,9),Vector2(14,12),
		Vector2(10,12),Vector2(10,15),Vector2(-10,15),Vector2(-10,12),Vector2(-14,12),Vector2(-14,9),Vector2(-18,9)
	])
	add_child(ring_fx)

	body = Sprite2D.new()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.centered = true
	var path := "res://assets/icons/augments/auto_turret.png"
	if not ResourceLoader.exists(path):
		path = "res://assets/icons/machine_gun.png"
	if ResourceLoader.exists(path):
		body.texture = load(path)
	# 128px 누끼 아이콘 → 고정포대 크기로 축소
	var target := 72.0 if awakened else 64.0
	if body.texture != null:
		var long_axis := maxf(body.texture.get_size().x, body.texture.get_size().y)
		var s := target / maxf(1.0, long_axis)
		body.scale = Vector2(s, s)
	else:
		body.scale = Vector2(0.5, 0.5)
	add_child(body)
	Vfx.ring(global_position, Color(0.72, 0.28, 0.22, 0.85), 20.0, 0.28)
	Sfx.play("support_deploy", 0.9, -5.0, 70)


func _physics_process(delta: float) -> void:
	if not Game.running:
		return
	lifetime -= delta
	fire_cd = maxf(0.0, fire_cd - delta)
	ring_fx.modulate.a = 0.2 + 0.15 * sin(Game.elapsed * 5.0)
	if lifetime <= 0.0:
		Vfx.burst(global_position, Color(0.7, 0.2, 0.18), 8, 80.0, 0.25)
		queue_free()
		return
	var range_mul := 1.0
	var dmg_mul := 1.0
	var cd_mul := 1.0
	if owner_player != null and is_instance_valid(owner_player):
		if owner_player.has_method("support_area_scale"):
			range_mul = float(owner_player.call("support_area_scale", "auto_turret"))
		if owner_player.has_method("support_power"):
			dmg_mul = float(owner_player.call("support_power", "auto_turret"))
		if owner_player.has_method("support_cd_scale"):
			cd_mul = float(owner_player.call("support_cd_scale", "auto_turret"))
	var target := _nearest_enemy((360.0 if awakened else 320.0) * range_mul)
	if target == null:
		return
	var dir := (target.global_position - global_position).normalized()
	body.rotation = dir.angle()
	body.flip_v = absf(dir.angle()) > PI * 0.5
	if fire_cd > 0.0:
		return
	var gatling := owner_player != null and owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "auto_turret", "turret_gatling"))
	fire_cd = maxf(0.07 if gatling else 0.1, 0.4 - float(rank) * 0.035 - (0.06 if awakened else 0.0) - (0.04 if gatling else 0.0)) * cd_mul
	var dmg := (6.75 + 1.25 * float(rank) + (6.0 if awakened else 0.0)) * dmg_mul
	if bastion:
		dmg *= 1.15
	if owner_player != null and is_instance_valid(owner_player):
		owner_player.call("_deal_to", target, dmg, damage_type, false, 10.0, "auto_turret")
		shots += 1
		if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "auto_turret", "turret_suppress")) and target.has_method("apply_slow"):
			target.apply_slow(0.45, 0.6)
		if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "auto_turret", "turret_slug")) and shots % 4 == 0 and owner_player.has_method("_explode_at"):
			owner_player.call("_explode_at", target.global_position, 58.0 * range_mul, dmg * 0.65, DamageTypes.Type.EXPLOSION, 14.0, false, "auto_turret")
		if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "auto_turret", "turret_link")):
			var spark := _nearest_enemy_except(target, 150.0 * range_mul)
			if spark != null and owner_player.has_method("_deal_to"):
				owner_player.call("_deal_to", spark, dmg * 0.6, DamageTypes.Type.ELECTRIC, false, 6.0, "auto_turret")
				Vfx.lightning(target.global_position, spark.global_position, DamageTypes.TYPE_COLORS[DamageTypes.Type.ELECTRIC], 0.1)
		if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "auto_turret", "turret_siege")) and shots % 6 == 0 and owner_player.has_method("_call_mortar"):
			owner_player.call("_call_mortar", target.global_position, 64.0 * range_mul, dmg * 1.35, 0.45, "auto_turret")
		if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "auto_turret", "turret_twin")):
			var other := _nearest_enemy_except(target, (360.0 if awakened else 320.0) * range_mul)
			if other != null:
				owner_player.call("_deal_to", other, dmg * 0.95, damage_type, false, 8.0, "auto_turret")
				Vfx.trail_streak(other.global_position, (other.global_position - global_position).normalized(), DamageTypes.TYPE_COLORS[damage_type], 22.0)
			else:
				owner_player.call("_deal_to", target, dmg * 0.3, damage_type, false, 4.0, "auto_turret")
				Vfx.trail_streak(target.global_position, dir.rotated(0.12), DamageTypes.TYPE_COLORS[damage_type], 22.0)
		if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "auto_turret", "turret_shred")):
			owner_player.call("_explode_at", target.global_position, 28.0 * range_mul, dmg * 0.35, DamageTypes.Type.EXPLOSION, 12.0, false, "auto_turret")
	Vfx.muzzle_flash(global_position + dir * 16.0, dir, DamageTypes.TYPE_COLORS[damage_type])
	Vfx.trail_streak(target.global_position, dir, DamageTypes.TYPE_COLORS[damage_type], 28.0)
	Sfx.play("shot_mg", 0.92 + float(rank) * 0.02, -7.0, 35)


func _nearest_enemy(max_dist: float) -> Node2D:
	var prefer_far := owner_player != null and owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "auto_turret", "turret_far"))
	if prefer_far:
		var far: Node2D = null
		var far_d := -1.0
		var lim := max_dist * max_dist
		for body_node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(body_node):
				continue
			var e := body_node as Node2D
			var d := e.global_position.distance_squared_to(global_position)
			if d <= lim and d > far_d:
				far_d = d
				far = e
		if far != null:
			return far
	return _nearest_enemy_except(null, max_dist)


func _nearest_enemy_except(exclude: Node2D, max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_dist * max_dist
	for body_node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body_node) or body_node == exclude:
			continue
		var e := body_node as Node2D
		var d := e.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = e
	return best
