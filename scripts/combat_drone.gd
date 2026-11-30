extends Node2D

var owner_player: Node2D
var rank: int = 1
var awakened: bool = false
var fire_cd: float = 0.0
var _angle: float = 0.0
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
	glow = Polygon2D.new()
	glow.color = Color(0.35, 0.7, 0.85, 0.35)
	glow.polygon = PackedVector2Array([
		Vector2(-10, -6), Vector2(10, -6), Vector2(12, 6), Vector2(-12, 6)
	])
	add_child(glow)

	body = Sprite2D.new()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.centered = true
	var path := "res://assets/icons/augments/combat_drone.png"
	if ResourceLoader.exists(path):
		body.texture = load(path)
	# 128px 누끼 아이콘 → 인게임은 플레이어보다 조금 작게
	if body.texture != null:
		var long_axis := maxf(body.texture.get_size().x, body.texture.get_size().y)
		var s := 28.0 / maxf(1.0, long_axis)
		body.scale = Vector2(s, s)
	else:
		body.scale = Vector2(0.22, 0.22)
	add_child(body)
	Vfx.ring(global_position, Color(0.45, 0.8, 0.95, 0.7), 16.0, 0.2)
	Sfx.play("support_deploy", 1.2, -6.0, 80)


func _physics_process(delta: float) -> void:
	if not Game.running:
		return
	if owner_player == null or not is_instance_valid(owner_player):
		queue_free()
		return
	_angle += delta * (2.4 if awakened else 1.7)
	var orbit_r: float = 46.0 if awakened else 38.0
	var bob: float = sin(Game.elapsed * 4.0) * 5.0
	var target: Vector2 = owner_player.global_position + Vector2.RIGHT.rotated(_angle) * orbit_r + Vector2(0, -18.0 + bob)
	global_position = global_position.lerp(target, clampf(delta * 8.0, 0.0, 1.0))

	fire_cd = maxf(0.0, fire_cd - delta)
	var range_mul := 1.0
	var dmg_mul := 1.0
	var cd_mul := 1.0
	if owner_player.has_method("support_area_scale"):
		range_mul = float(owner_player.call("support_area_scale", "combat_drone"))
	if owner_player.has_method("support_power") and owner_player.has_method("_support_band_for"):
		var tier_mul := AugmentCatalog.support_tier_mul(str(owner_player.call("_support_band_for", "combat_drone")))
		dmg_mul = float(owner_player.call("support_power", "combat_drone")) / maxf(0.01, tier_mul)
	if owner_player.has_method("support_cd_scale"):
		cd_mul = float(owner_player.call("support_cd_scale", "combat_drone"))
	var enemy: Node2D = _nearest_enemy((200.0 if awakened else 160.0) * range_mul)
	if enemy == null or fire_cd > 0.0:
		return
	fire_cd = maxf(0.16, 0.48 - 0.035 * float(rank) - (0.08 if awakened else 0.0)) * cd_mul
	var dir: Vector2 = (enemy.global_position - global_position).normalized()
	body.rotation = dir.angle()
	var dmg: float = (5.0 + 2.6 * float(rank) + (4.0 if awakened else 0.0)) * dmg_mul
	var dtype: int = DamageTypes.Type.PIERCE if awakened else [DamageTypes.Type.EXPLOSION, DamageTypes.Type.PIERCE, DamageTypes.Type.ELECTRIC][randi() % 3]
	if owner_player.has_method("_deal_to"):
		owner_player.call("_deal_to", enemy, dmg, dtype, false, 10.0)
	Vfx.muzzle_flash(global_position + dir * 12.0, dir, DamageTypes.TYPE_COLORS[dtype])
	Vfx.trail_streak(enemy.global_position, dir, DamageTypes.TYPE_COLORS[dtype], 22.0)
	Sfx.play("shot_pistol", 1.25, -10.0, 35)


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
