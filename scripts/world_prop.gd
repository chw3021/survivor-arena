extends StaticBody2D

## 부쉬의 밑동을 기준으로 정렬한다. 울타리는 이동만 막고 보상을 주지 않는다.
signal hp_changed(value: float)

const XP_GEM_SCENE := preload("res://scenes/xp_gem.tscn")
const BUSH_HP := 28.0
const BUSH_SIZE := Vector2(54, 42)

@export var prop_kind := "bush"
@export var max_hp := BUSH_HP
var indestructible := false
var hp := BUSH_HP
var _sprite: Sprite2D
var _flash_left := 0.0


func _ready() -> void:
	collision_layer = 16
	collision_mask = 0
	if not indestructible:
		add_to_group("world_props")
	_sprite = Sprite2D.new()
	_sprite.name = "Sprite"
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.texture = load("res://assets/props/" + prop_kind + ".png")
	add_child(_sprite)
	var base := CollisionShape2D.new()
	base.name = "BaseCollision"
	var circle := CircleShape2D.new()
	base.shape = circle
	add_child(base)
	match prop_kind:
		"statue":
			max_hp = 80.0
			circle.radius = 8.0
			base.position = Vector2(0, -4)
		"campfire":
			max_hp = 25.0
			circle.radius = 7.0
			base.position = Vector2(0, -3)
		_:
			var size := _sprite.texture.get_size()
			_sprite.scale = Vector2.ONE * minf(BUSH_SIZE.x / size.x, BUSH_SIZE.y / size.y)
			circle.radius = 20.0
			base.position = Vector2(0, -2 if indestructible else -14)
	_sprite.position.y = -_sprite.texture.get_height() * _sprite.scale.y * 0.5
	hp = max_hp
	set_process(false)


func _process(delta: float) -> void:
	_flash_left -= delta
	if _flash_left <= 0.0:
		_sprite.modulate = Color.WHITE
		set_process(false)


func hit_anchor() -> Vector2:
	return global_position + _sprite.position


func take_damage(
	amount: float,
	_from_pos: Vector2 = Vector2.ZERO,
	dmg_type: int = DamageTypes.Type.NONE,
	_is_emp: bool = false,
	_knock_force: float = 0.0
) -> void:
	if indestructible or hp <= 0.0 or is_queued_for_deletion():
		return
	hp = maxf(0.0, hp - amount)
	hp_changed.emit(hp)
	Vfx.hit_spark(hit_anchor(), DamageTypes.TYPE_COLORS.get(dmg_type, Color.WHITE))
	if hp > 0.0:
		_sprite.modulate = Color(1.6, 1.6, 1.6)
		_flash_left = 0.14
		set_process(true)
		return
	if prop_kind == "bush":
		var gem := Game.take_gem(XP_GEM_SCENE)
		gem.setup_loot(get_tree().get_first_node_in_group("player"), "berry")
		gem.position = position
		get_parent().call_deferred("add_child", gem)
	Vfx.burst(hit_anchor(), Color("7ebd4d"), 5, 50.0, 0.18)
	queue_free()
