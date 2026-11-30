extends Area2D

## 필드 드랍: xp / gold / magnet / heart

@export var amount: int = 1
@export var attract_radius: float = 110.0
@export var collect_radius: float = 26.0
@export var attract_speed: float = 320.0

var kind: String = "xp" # xp | gold | magnet | heart
var _player: Node2D
var _pulse: float = 0.0
var _collecting: bool = false

@onready var visual: Polygon2D = $Visual


func _ready() -> void:
	collision_layer = 8
	collision_mask = 1
	monitoring = true
	monitorable = false
	body_entered.connect(_on_body_entered)
	add_to_group("xp_gems")
	_apply_visual()


func setup(player: Node2D, xp_amount: int = 1) -> void:
	setup_loot(player, "xp", xp_amount)


func setup_loot(player: Node2D, loot_kind: String, loot_amount: int = 1) -> void:
	_player = player
	kind = loot_kind
	amount = maxi(1, loot_amount)
	_apply_visual()


func force_collect(player: Node2D) -> void:
	_player = player
	attract_radius = 9999.0
	attract_speed = 1000.0
	_collect()


func _apply_visual() -> void:
	if visual == null:
		return
	match kind:
		"gold":
			visual.color = Color(1.0, 0.82, 0.25, 0.95)
		"magnet":
			visual.color = Color(0.45, 0.75, 1.0, 0.95)
		"heart":
			visual.color = Color(1.0, 0.35, 0.45, 0.95)
		_:
			visual.color = Color(0.35, 0.95, 0.7, 0.95)


func _process(delta: float) -> void:
	if not Game.running:
		return
	_pulse += delta * 6.0
	if visual:
		var s := 1.0 + sin(_pulse) * 0.08
		visual.scale = Vector2(s, s)
	if _player == null or not is_instance_valid(_player):
		return
	var dist := global_position.distance_to(_player.global_position)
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
		call_deferred("queue_free")
		return
	match kind:
		"gold":
			if _player.has_method("add_gold"):
				_player.add_gold(amount)
			Sfx.play("pickup", randf_range(1.1, 1.25), -6.0)
			Vfx.burst(global_position, Color(1.0, 0.82, 0.25), 6, 70.0, 0.2)
		"magnet":
			if _player.has_method("apply_magnet"):
				_player.apply_magnet()
			else:
				Sfx.play("pickup", 1.4, -2.0)
		"heart":
			if _player.has_method("apply_heart_heal"):
				_player.apply_heart_heal()
			elif "hp" in _player and "max_hp" in _player:
				_player.hp = minf(float(_player.max_hp), float(_player.hp) + float(_player.max_hp) * 0.2)
			Sfx.play("pickup", 1.1, -4.0)
			Vfx.burst(global_position, Color(1.0, 0.35, 0.45), 8, 80.0, 0.25)
		_:
			if _player.has_method("add_xp"):
				_player.add_xp(amount)
			Sfx.play("pickup", randf_range(1.05, 1.2), -8.0)
			Vfx.burst(global_position, Color(0.4, 1.0, 0.75), 6, 70.0, 0.2)
	call_deferred("queue_free")


func _retire_collision() -> void:
	set_deferred("monitoring", false)
	set_deferred("monitorable", false)
	var shape := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if shape != null:
		shape.set_deferred("disabled", true)
