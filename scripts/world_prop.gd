extends StaticBody2D

## Y-sorted world structure. Collision is base-only; sprite occludes via y-sort.

const PROP_DIR := "res://assets/props/"

@export var prop_kind: String = "bush" # bush | statue | campfire
@export var max_hp: float = 40.0

var hp: float = 40.0
var _flash_left: float = 0.0
var _sprite: Sprite2D
var _base_modulate: Color = Color.WHITE


func _ready() -> void:
	collision_layer = 16 # world
	collision_mask = 0
	add_to_group("world_props")
	hp = max_hp
	_build_visual()
	_build_base_collision()


func setup(kind: String, at: Vector2) -> void:
	prop_kind = kind
	global_position = at
	_build_visual()
	_build_base_collision()


func _build_visual() -> void:
	if _sprite == null or not is_instance_valid(_sprite):
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite"
		_sprite.centered = true
		_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(_sprite)
	_apply_kind()


func _apply_kind() -> void:
	var path := PROP_DIR + prop_kind + ".png"
	if not ResourceLoader.exists(path):
		path = PROP_DIR + "bush.png"
	_sprite.texture = load(path)
	# Feet at node origin: shift sprite up by half height.
	var h := float(_sprite.texture.get_height()) if _sprite.texture else 32.0
	_sprite.position = Vector2(0, -h * 0.5)
	match prop_kind:
		"statue":
			max_hp = 80.0
		"campfire":
			max_hp = 25.0
		_:
			max_hp = 40.0
	hp = max_hp


func _build_base_collision() -> void:
	var shape_node := get_node_or_null("BaseCollision") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "BaseCollision"
		add_child(shape_node)
	var circle := shape_node.shape as CircleShape2D
	if circle == null:
		circle = CircleShape2D.new()
		shape_node.shape = circle
	# Pedestal / trunk only - player can walk behind the upper sprite.
	match prop_kind:
		"statue":
			circle.radius = 8.0
			shape_node.position = Vector2(0, -4)
		"campfire":
			circle.radius = 7.0
			shape_node.position = Vector2(0, -3)
		_:
			circle.radius = 6.0
			shape_node.position = Vector2(0, -3)


func _process(delta: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left = maxf(0.0, _flash_left - delta)
	if _flash_left <= 0.0 and _sprite:
		_sprite.modulate = _base_modulate


func take_damage(
	amount: float,
	_from_pos: Vector2 = Vector2.ZERO,
	dmg_type: int = DamageTypes.Type.NONE,
	_is_emp: bool = false,
	_knock_force: float = 0.0
) -> void:
	hp = maxf(0.0, hp - amount)
	_hit_flash()
	Vfx.hit_spark(global_position + Vector2(0, -10), DamageTypes.TYPE_COLORS.get(dmg_type, Color.WHITE))
	if hp <= 0.0:
		Vfx.burst(global_position + Vector2(0, -12), Color(0.55, 0.5, 0.45), 5, 50.0, 0.18)
		call_deferred("queue_free")


func _hit_flash() -> void:
	if _sprite == null:
		return
	_sprite.modulate = Color(1.6, 1.6, 1.6, 1.0)
	_flash_left = 0.08
