extends Node2D

var owner_player: Node2D
var rank: int = 1
var awakened: bool = false
var fire_cd: float = 0.0
var _angle: float = 0.0
var shots := 0
var body: Sprite2D
var glow: Polygon2D


func setup(player: Node2D, drone_rank: int = 1, is_awakened: bool = false) -> void:
	owner_player = player
	rank = maxi(1, drone_rank)
	awakened = is_awakened
	fire_cd = 0.2
	_angle = randf() * TAU


func set_rank(drone_rank: int) -> void:
	rank = maxi(1, drone_rank)


func _ready() -> void:
	# 판때기 글로우 제거. 스프라이트만 띄운다.
	glow = null

	body = Sprite2D.new()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.centered = true
	var path := "res://assets/icons/augments/combat_drone.png"
	if ResourceLoader.exists(path):
		body.texture = load(path)
	if body.texture != null:
		var long_axis := maxf(body.texture.get_size().x, body.texture.get_size().y)
		var s := 56.0 / maxf(1.0, long_axis)
		body.scale = Vector2(s, s)
	else:
		body.scale = Vector2(0.44, 0.44)
	add_child(body)
	Vfx.ring(global_position, Color(0.45, 0.8, 0.95, 0.55), 12.0, 0.18)
	Sfx.play("support_deploy", 1.2, -6.0, 80)


func _physics_process(delta: float) -> void:
	if not Game.running:
		return
	if owner_player == null or not is_instance_valid(owner_player):
		queue_free()
		return
	_angle += delta * (2.4 if awakened else 1.7)
	var guard := owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "combat_drone", "drone_guard"))
	var overclock := owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "combat_drone", "drone_overclock"))
	var orbit_r: float = (46.0 if awakened else 38.0) * (0.72 if guard else 1.0)
	var bob: float = sin(Game.elapsed * 4.0) * 5.0
	var target: Vector2 = owner_player.global_position + Vector2.RIGHT.rotated(_angle) * orbit_r + Vector2(0, -18.0 + bob)
	global_position = global_position.lerp(target, clampf(delta * 8.0, 0.0, 1.0))

	fire_cd = maxf(0.0, fire_cd - delta)
	var range_mul := 1.0
	var dmg_mul := 1.0
	var cd_mul := 1.0
	if owner_player.has_method("support_area_scale"):
		range_mul = float(owner_player.call("support_area_scale", "combat_drone"))
	if owner_player.has_method("support_power"):
		dmg_mul = float(owner_player.call("support_power", "combat_drone"))
	if owner_player.has_method("support_cd_scale"):
		cd_mul = float(owner_player.call("support_cd_scale", "combat_drone"))
	var enemy: Node2D = _nearest_enemy((220.0 if awakened else 185.0) * range_mul)
	if enemy == null or fire_cd > 0.0:
		return
	fire_cd = maxf(0.12 if overclock else 0.16, 0.48 - 0.035 * float(rank) - (0.08 if awakened else 0.0) - (0.1 if overclock else 0.0)) * cd_mul
	var dir: Vector2 = (enemy.global_position - global_position).normalized()
	body.rotation = dir.angle()
	shots += 1
	var dmg: float = (5.0 + 2.6 * float(rank) + (4.0 if awakened else 0.0)) * dmg_mul * (1.25 if overclock else 1.0)
	var dtype: int = DamageTypes.Type.PIERCE if awakened else [DamageTypes.Type.EXPLOSION, DamageTypes.Type.PIERCE, DamageTypes.Type.ELECTRIC][randi() % 3]
	var zap := owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "combat_drone", "drone_zap"))
	if zap:
		dtype = DamageTypes.Type.ELECTRIC
	if owner_player.has_method("_deal_to"):
		owner_player.call("_deal_to", enemy, dmg, dtype, false, 10.0, "combat_drone")
	Vfx.muzzle_flash(global_position + dir * 12.0, dir, DamageTypes.TYPE_COLORS[dtype])
	Vfx.trail_streak(enemy.global_position, dir, DamageTypes.TYPE_COLORS[dtype], 28.0 if overclock else 22.0)
	if dtype == DamageTypes.Type.ELECTRIC:
		Vfx.lightning(global_position, enemy.global_position, DamageTypes.TYPE_COLORS[dtype], 0.1)
		Sfx.play("electric", 1.2, -10.0, 40)
	if zap and owner_player.has_method("_explode_at"):
		owner_player.call("_explode_at", enemy.global_position, 48.0 * range_mul, dmg * 0.55, DamageTypes.Type.ELECTRIC, 8.0, false, "combat_drone")
	else:
		Sfx.play("shot_pistol", 1.25, -10.0, 35)
	if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "combat_drone", "drone_mark")) and enemy.has_method("show_mark"):
		enemy.show_mark("pierce", 2.4)
		if shots % 3 == 0:
			Vfx.sky_beam(enemy.global_position + Vector2(0, -160), enemy.global_position, Color.GOLD, 0.15)
			owner_player.call("_explode_at", enemy.global_position, 65.0 * range_mul, dmg * 1.3, DamageTypes.Type.PIERCE, 10.0, false, "combat_drone")
	if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "combat_drone", "drone_pierce")) and owner_player.has_method("_deal_to"):
		var pierced: Node2D = null
		var pierce_d := 210.0 * 210.0
		for body_node in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(body_node) or body_node == enemy:
				continue
			var pe := body_node as Node2D
			var rel := pe.global_position - enemy.global_position
			if rel.dot(dir) < 18.0 or rel.length_squared() > pierce_d:
				continue
			if absf(rel.angle_to(dir)) > 0.7:
				continue
			pierced = pe
			pierce_d = rel.length_squared()
		if pierced != null:
			Vfx.sky_beam(enemy.global_position, pierced.global_position, DamageTypes.TYPE_COLORS[dtype], 0.12)
			owner_player.call("_deal_to", pierced, dmg * 0.85, dtype, false, 6.0, "combat_drone")
			owner_player.call("_explode_at", pierced.global_position, 52.0 * range_mul, dmg * 0.6, dtype, 6.0, false, "combat_drone")
			Vfx.trail_streak(pierced.global_position, dir, DamageTypes.TYPE_COLORS[dtype], 16.0)
	if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "combat_drone", "drone_echo")) and owner_player.has_method("_deal_to"):
		owner_player.call("_deal_to", enemy, dmg * 0.55, dtype, false, 4.0, "combat_drone")
		Vfx.trail_streak(enemy.global_position, dir, DamageTypes.TYPE_COLORS[dtype], 12.0)
		var echo := _nearest_enemy_except(enemy, 170.0 * range_mul)
		if echo != null:
			Vfx.lightning(enemy.global_position, echo.global_position, DamageTypes.TYPE_COLORS[dtype], 0.1)
			owner_player.call("_deal_to", echo, dmg * 0.6, dtype, false, 4.0, "combat_drone")
	if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "combat_drone", "drone_dive")) and shots % 5 == 0 and owner_player.has_method("_delayed_support_explode"):
		Vfx.sky_beam(global_position, enemy.global_position, Color("ffb25d"), 0.2)
		Vfx.telegraph_strike(enemy.global_position, Color("ffb25d"), 0.2, 65.0 * range_mul)
		owner_player.call("_delayed_support_explode", enemy.global_position, 65.0 * range_mul, dmg * 2.0, DamageTypes.Type.EXPLOSION, 0.2, "support_bomb", 0, "combat_drone")
	if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "combat_drone", "drone_twin")):
		var other: Node2D = _nearest_enemy_except(enemy, 180.0 * range_mul)
		if other != null and owner_player.has_method("_deal_to"):
			owner_player.call("_deal_to", other, dmg * 0.95, dtype, false, 8.0, "combat_drone")
			Vfx.trail_streak(other.global_position, (other.global_position - global_position).normalized(), DamageTypes.TYPE_COLORS[dtype], 18.0)
	if owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "combat_drone", "drone_missile")) and shots % 4 == 0:
		if owner_player.has_method("_delayed_support_explode"):
			Vfx.launch_mortar_shell(global_position, enemy.global_position, 0.35)
			owner_player.call("_delayed_support_explode", enemy.global_position, 52.0 * range_mul, dmg * 1.5, DamageTypes.Type.EXPLOSION, 0.35, "support_bomb", 0, "combat_drone")
			Vfx.telegraph_strike(enemy.global_position, Color(1.0, 0.45, 0.2), 0.35, 36.0 * range_mul)


func _nearest_enemy(max_dist: float) -> Node2D:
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
