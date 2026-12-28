extends Node2D

## 설치된 테슬라 코일. 방전 중심은 코일 위치다.

var owner_player: Node
var rank: int = 1
var lifetime: float = 8.0
var pulse_left: float = 0.25
var feed_left := 4.0
var body: Sprite2D
var ring_fx: Polygon2D


func setup(player: Node, coil_rank: int) -> void:
	owner_player = player
	rank = coil_rank
	lifetime = 7.0 + float(rank) * 1.2


func _ready() -> void:
	ring_fx = Polygon2D.new()
	ring_fx.color = Color(0.35, 0.75, 1.0, 0.28)
	ring_fx.polygon = PackedVector2Array([
		Vector2(-18,5),Vector2(18,5),Vector2(18,9),Vector2(14,9),Vector2(14,12),
		Vector2(10,12),Vector2(10,15),Vector2(-10,15),Vector2(-10,12),Vector2(-14,12),Vector2(-14,9),Vector2(-18,9)
	])
	add_child(ring_fx)
	body = Sprite2D.new()
	body.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	body.centered = true
	var path := "res://assets/icons/augments/tesla_coil.png"
	if ResourceLoader.exists(path):
		body.texture = load(path)
		var long_axis := maxf(body.texture.get_size().x, body.texture.get_size().y)
		var s := 58.0 / maxf(1.0, long_axis)
		body.scale = Vector2(s, s)
	body.position = Vector2(0, -10)
	add_child(body)


func placed() -> void:
	Vfx.ring(global_position, Color(0.45, 0.82, 1.0, 0.9), 22.0, 0.28)
	Sfx.play("support_deploy", 1.05, -6.0, 60)


func _physics_process(delta: float) -> void:
	if not Game.running:
		return
	if owner_player == null or not is_instance_valid(owner_player):
		queue_free()
		return
	lifetime -= delta
	ring_fx.modulate.a = 0.25 + 0.2 * sin(Game.elapsed * 7.0)
	if lifetime <= 0.0:
		Vfx.burst(global_position, Color(0.45, 0.8, 1.0), 10, 90.0, 0.28)
		queue_free()
		return
	pulse_left -= delta
	if pulse_left > 0.0:
		return
	_pulse()


func _pulse() -> void:
	var area := 1.0
	var power := 1.0
	var cd := 1.0
	if owner_player.has_method("support_area_scale"):
		area = float(owner_player.call("support_area_scale", "tesla_coil"))
	if owner_player.has_method("support_power"):
		power = float(owner_player.call("support_power", "tesla_coil"))
	if owner_player.has_method("support_cd_scale"):
		cd = float(owner_player.call("support_cd_scale", "tesla_coil"))
	var god := _effect("tesla_god")
	var storm := _effect("tesla_storm")
	if owner_player.has_method("has_awakened") and bool(owner_player.call("has_awakened", "awaken_storm_lattice")):
		storm = true
	if god:
		area *= 1.4
		power *= 1.2
	var radius := (78.0 + 8.0 * float(rank)) * area
	var dmg := (5.4 + 1.8 * float(rank)) * power
	pulse_left = maxf(0.32, (0.62 if storm else 0.85) * cd)
	var col := Color(0.82, 0.95, 1.0) if god else DamageTypes.TYPE_COLORS[DamageTypes.Type.ELECTRIC]
	var knock := 0.0 if _effect("tesla_pull") else 10.0
	if owner_player.has_method("_explode_at"):
		owner_player.call("_explode_at", global_position, radius, dmg, DamageTypes.Type.ELECTRIC, knock, false, "tesla_coil")
	Vfx.ring(global_position, col, radius * (1.08 if god else 0.92), 0.16)
	Sfx.play("electric", 1.02, -6.0, 40)
	var bolts := 0
	var pull := _effect("tesla_pull")
	for body_n in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body_n):
			continue
		var en := body_n as Node2D
		if en.global_position.distance_to(global_position) > radius:
			continue
		if pull:
			en.global_position = en.global_position.lerp(global_position, 0.28)
		if _effect("tesla_slow") and en.has_method("apply_slow"):
			en.apply_slow(0.45, 0.55)
		if _effect("tesla_flash") and en.has_method("apply_slow"):
			en.apply_slow(0.7, 0.4)
		if bolts < 5:
			Vfx.lightning(global_position, en.global_position, col, 0.12)
			if _effect("tesla_fork") and owner_player.has_method("_nearest_enemy_excluding") and owner_player.has_method("_deal_to"):
				var en2: Node2D = owner_player.call("_nearest_enemy_excluding", en, 140.0, {})
				if en2 != null:
					owner_player.call("_deal_to", en2, dmg * 0.30, DamageTypes.Type.ELECTRIC, false, 8.0, "tesla_coil")
					Vfx.lightning(en.global_position, en2.global_position, col, 0.1)
			bolts += 1
	if _effect("tesla_flash"):
		Vfx.ring(global_position, Color(0.92, 0.96, 1.0, 0.9), radius * 1.05, 0.2)
	if _effect("tesla_twin") and owner_player.has_method("_explode_at"):
		var twin_at := global_position + Vector2.RIGHT.rotated(Game.elapsed) * 48.0
		owner_player.call("_explode_at", twin_at, radius * 0.45, dmg * 0.45, DamageTypes.Type.ELECTRIC, 6.0, false, "tesla_coil")
		Vfx.lightning(global_position, twin_at, col, 0.12)
	if _effect("tesla_feed") and feed_left > 0.0:
		var extra := minf(0.4, feed_left)
		lifetime += extra
		feed_left -= extra
	if _effect("tesla_field") and owner_player.has_method("_delayed_support_explode"):
		owner_player.call("_delayed_support_explode", global_position, radius * 0.65, dmg * 0.45, DamageTypes.Type.ELECTRIC, 0.4, "electric", 0, "tesla_coil")
	if storm and owner_player.has_method("_delayed_explode"):
		for i in range(3):
			var lattice := global_position + Vector2.RIGHT.rotated(TAU * float(i) / 3.0 + Game.elapsed) * 64.0
			owner_player.call("_delayed_explode", lattice, 34.0 * area, dmg * 0.55, DamageTypes.Type.ELECTRIC, 0.16 + float(i) * 0.08, "tesla_coil")


func _effect(effect_id: String) -> bool:
	return owner_player != null and owner_player.has_method("has_support_effect") and bool(owner_player.call("has_support_effect", "tesla_coil", effect_id))
