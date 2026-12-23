extends Area2D

## 필드 드랍: xp / gold / magnet / heart / apple / chest

const LOOT_DIR := "res://assets/icons/loot/"
## 예전 64px PNG * 0.24 * 1.1 * 1.5 를 다시 0.8배. SVG는 더 크게 구워지므로 픽셀 수로 나눈다.
const FIELD_PX := 64.0 * 0.24 * 1.1 * 1.5 * 0.8

@export var amount: int = 1
@export var attract_radius: float = 110.0
@export var collect_radius: float = 26.0
@export var attract_speed: float = 320.0

var kind: String = "xp" # xp | gold | magnet | heart | apple | chest
var xp_tier: int = 0 # 0 common .. 3 epic
var _player: Node2D
var _pulse: float = 0.0
var _collecting: bool = false
var stack := 1
var _pulling: bool = false
var _pull_speed: float = 0.0

@onready var visual: Polygon2D = $Visual
@onready var glow: Polygon2D = $Glow
var _sprite: Sprite2D


func _sprite_base_scale() -> float:
	var tex_px := 64.0
	if _sprite != null and _sprite.texture != null:
		tex_px = maxf(_sprite.texture.get_width(), _sprite.texture.get_height())
	var base := FIELD_PX / maxf(1.0, tex_px)
	if kind == "xp":
		return base * (0.85 + 0.12 * float(xp_tier))
	if kind == "chest":
		return 48.0 * 1.5 * 0.8 / maxf(1.0, tex_px)
	return base * 0.95


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	monitoring = true
	monitorable = false
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)
	$CollisionShape2D.disabled = false
	add_to_group("xp_gems")
	_ensure_sprite()
	_apply_visual()


func setup(player: Node2D, xp_amount: int = 1) -> void:
	setup_loot(player, "xp", xp_amount, 0)


func setup_loot(player: Node2D, loot_kind: String, loot_amount: int = 1, tier: int = 0) -> void:
	_player = player
	kind = loot_kind
	stack = 1
	amount = maxi(1, loot_amount)
	xp_tier = clampi(tier, 0, 3)
	_ensure_sprite()
	_apply_visual()


func force_collect(player: Node2D) -> void:
	begin_pull(player)


func begin_pull(player: Node2D) -> void:
	if player == null or not is_instance_valid(player):
		return
	if kind == "magnet":
		return
	_player = player
	_pulling = true
	_pull_speed = maxf(_pull_speed, 70.0)


func _ensure_sprite() -> void:
	if _sprite != null and is_instance_valid(_sprite):
		return
	_sprite = Sprite2D.new()
	_sprite.name = "LootSprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sprite.centered = true
	_sprite.z_index = 1
	add_child(_sprite)


func _loot_tex_path() -> String:
	var stem := "xp_common"
	match kind:
		"gold":
			stem = "coin"
		"heart":
			stem = "heart"
		"magnet":
			stem = "magnet"
		_:
			match xp_tier:
				1:
					stem = "xp_uncommon"
				2:
					stem = "xp_rare"
				3:
					stem = "xp_epic"
				_:
					stem = "xp_common"
	# 하트/자석은 128px 도트 PNG. SVG는 가장자리가 매끈해서 건너뛴다.
	if kind == "heart" or kind == "magnet":
		var png := LOOT_DIR + stem + ".png"
		if ResourceLoader.exists(png):
			return png
	var svg := LOOT_DIR + stem + ".svg"
	if ResourceLoader.exists(svg):
		return svg
	return LOOT_DIR + stem + ".png"


func _apply_visual() -> void:
	if kind == "apple" or kind == "chest":
		_draw_builtin_loot()
		return
	_ensure_sprite()
	var path := _loot_tex_path()
	if ResourceLoader.exists(path):
		_sprite.texture = load(path)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if path.ends_with(".png") else CanvasItem.TEXTURE_FILTER_LINEAR
		_sprite.visible = true
		if visual:
			visual.visible = false
		if glow:
			glow.visible = false
		var scale_mul := _sprite_base_scale()
		_sprite.scale = Vector2(scale_mul, scale_mul)
		return
	# fallback polygons
	if _sprite:
		_sprite.visible = false
	if visual == null:
		return
	visual.visible = true
	if glow:
		glow.visible = true
	match kind:
		"gold":
			visual.color = Color(1.0, 0.82, 0.25, 0.95)
			visual.polygon = _circle_poly(8.0, 12)
		"magnet":
			visual.color = Color(0.45, 0.75, 1.0, 0.95)
			visual.polygon = PackedVector2Array([
				Vector2(-7, -8), Vector2(-3, -8), Vector2(-3, 2), Vector2(3, 2), Vector2(3, -8), Vector2(7, -8),
				Vector2(7, 6), Vector2(3, 9), Vector2(-3, 9), Vector2(-7, 6),
			])
		"heart":
			visual.color = Color(1.0, 0.35, 0.45, 0.95)
			visual.polygon = PackedVector2Array([
				Vector2(0, 8), Vector2(8, 0), Vector2(6, -5), Vector2(3, -7), Vector2(0, -4),
				Vector2(-3, -7), Vector2(-6, -5), Vector2(-8, 0),
			])
		_:
			match xp_tier:
				1:
					visual.color = Color(0.4, 0.7, 1.0, 0.95)
				2:
					visual.color = Color(0.75, 0.45, 1.0, 0.95)
				3:
					visual.color = Color(1.0, 0.75, 0.25, 0.95)
				_:
					visual.color = Color(0.35, 0.95, 0.7, 0.95)
			visual.polygon = PackedVector2Array([Vector2(0, -9), Vector2(7, 0), Vector2(0, 9), Vector2(-7, 0)])


func _draw_builtin_loot() -> void:
	_ensure_sprite()
	var path := ""
	if kind == "chest":
		path = "res://assets/ui/chest_closed.png"
	elif kind == "apple":
		path = LOOT_DIR + "apple.png"
	if path != "" and _sprite and ResourceLoader.exists(path):
		_sprite.texture = load(path)
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_sprite.visible = true
		if visual:
			visual.visible = false
		if glow:
			glow.visible = false
		var s := _sprite_base_scale()
		_sprite.scale = Vector2(s, s)
		return
	if _sprite:
		_sprite.visible = false
	if visual == null:
		return
	visual.visible = true
	if kind == "apple":
		visual.color = Color(0.86, 0.16, 0.18, 0.95)
		visual.polygon = _circle_poly(8.0, 10)
		if glow:
			glow.visible = true
			glow.color = Color(0.35, 0.75, 0.28, 0.95)
			glow.polygon = PackedVector2Array([
				Vector2(-2, -9), Vector2(2, -9), Vector2(3, -3), Vector2(-1, -3),
			])
		return
	visual.color = Color(0.95, 0.74, 0.22, 0.95)
	visual.polygon = PackedVector2Array([
		Vector2(-8, -5), Vector2(8, -5), Vector2(8, 7), Vector2(-8, 7),
	])
	if glow:
		glow.visible = true
		glow.color = Color(0.45, 0.26, 0.08, 0.95)
		glow.polygon = PackedVector2Array([
			Vector2(-8, -7), Vector2(8, -7), Vector2(8, -2), Vector2(-8, -2),
		])


func _circle_poly(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		var a := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


func _process(delta: float) -> void:
	if not Game.running:
		return
	_pulse += delta * 6.0
	if _collecting:
		return
	if is_instance_valid(_player) and not _pulling and global_position.distance_squared_to(_player.global_position) > maxf(1200,attract_radius)*maxf(1200,attract_radius):
		return
	var s := 1.0 if Loadout.options.low else 1.0 + sin(_pulse) * 0.08
	if _sprite and _sprite.visible:
		var base := _sprite_base_scale()
		_sprite.scale = Vector2(base * s, base * s)
	elif visual:
		# 스프라이트 없는 폴백 폴리곤도 같은 배율.
		var vis := s * 1.5 * 0.8
		visual.scale = Vector2(vis, vis)
		if glow and glow.visible:
			glow.scale = Vector2(vis, vis)
	if _player == null or not is_instance_valid(_player):
		return
	var dist := global_position.distance_to(_player.global_position)
	if _pulling:
		if dist <= collect_radius:
			_collect()
			return
		_pull_speed = minf(520.0, _pull_speed + 340.0 * delta)
		var near := clampf(1.0 - dist / 720.0, 0.0, 1.0)
		var spd := _pull_speed * lerpf(0.42, 1.2, near)
		var pull_dir := (_player.global_position - global_position).normalized()
		global_position += pull_dir * spd * delta
		return
	if dist <= collect_radius:
		_collect()
		return
	if dist <= attract_radius:
		var dir := (_player.global_position - global_position).normalized()
		global_position += dir * attract_speed * delta * (1.2 - dist / attract_radius)


func _on_body_entered(body: Node) -> void:
	if body.has_method("add_xp") or body.has_method("add_gold"):
		_player = body as Node2D
		_collect()


func _collect() -> void:
	if _collecting:
		return
	_collecting = true
	# body_entered / physics flush: never free Area2D or flip monitoring inline.
	_retire_collision()
	if _player == null or not is_instance_valid(_player):
		Game.call_deferred("release_gem", self)
		return
	match kind:
		"gold":
			if _player.has_method("add_gold"):
				_player.add_gold(amount)
			Sfx.play("gold", randf_range(0.98, 1.02), -6.0, 90)
			Vfx.burst(global_position, Color(1.0, 0.82, 0.25), 6, 70.0, 0.2)
		"magnet":
			if _player.has_method("apply_magnet"):
				_player.apply_magnet()
			else:
				Sfx.play("magnet", 1.0, -4.0, 220)
		"heart":
			if _player.has_method("apply_heart_heal"):
				_player.apply_heart_heal()
			elif "hp" in _player and "max_hp" in _player:
				_player.hp = minf(float(_player.max_hp), float(_player.hp) + float(_player.max_hp) * 0.2)
				Sfx.play("heal", 1.0, -4.0, 160)
			Vfx.burst(global_position, Color(1.0, 0.35, 0.45), 8, 80.0, 0.25)
		"apple":
			if _player.has_method("apply_apple_heal"):
				_player.apply_apple_heal()
		"chest":
			if _player.has_method("open_treasure"):
				_player.open_treasure()
		_:
			if _player.has_method("add_xp_scaled"):
				for i in stack:
					_player.add_xp_scaled(amount)
			elif _player.has_method("add_xp"):
				for i in stack:
					_player.add_xp(amount)
			Sfx.play("xp", 1.0, -7.0, 75)
			var col := Color(0.4, 1.0, 0.75)
			match xp_tier:
				1:
					col = Color(0.45, 0.75, 1.0)
				2:
					col = Color(0.8, 0.5, 1.0)
				3:
					col = Color(1.0, 0.8, 0.3)
			Vfx.burst(global_position, col, 6, 70.0, 0.2)
	Game.call_deferred("release_gem", self)


func _retire_collision() -> void:
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", true)
