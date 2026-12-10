extends StaticBody2D

## Y-sorted world structure. Collision is base-only; sprite occludes via y-sort.

const PROP_DIR := "res://assets/props/"
const XP_GEM_SCENE := preload("res://scenes/xp_gem.tscn")

@export var prop_kind: String = "bush" # bush | statue | campfire | tree | vendor
@export var max_hp: float = 40.0
var indestructible: bool = false

var hp: float = 40.0
var _broken: bool = false
var _flash_left: float = 0.0
var _sprite: Sprite2D
var _base_modulate: Color = Color.WHITE
var _gfx: Node2D


func _ready() -> void:
	collision_layer = 16 # world
	collision_mask = 0
	# 경계 나무는 이동만 막는다. 탄환 그룹에 넣으면 근처 적에게 맞기 전에 총알이 사라진다.
	if not indestructible:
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
	_clear_gfx()
	if prop_kind == "tree" or prop_kind == "vendor":
		_sprite.visible = false
		_build_prop_gfx()
		return
	_sprite.visible = true
	var path := PROP_DIR + prop_kind + ".png"
	if not ResourceLoader.exists(path):
		path = PROP_DIR + "bush.png"
	_sprite.texture = load(path)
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


func _clear_gfx() -> void:
	if _gfx != null and is_instance_valid(_gfx):
		_gfx.free()
	_gfx = null


func _build_prop_gfx() -> void:
	_gfx = Node2D.new()
	_gfx.name = "PropGfx"
	add_child(_gfx)
	if prop_kind == "vendor":
		_poly(PackedVector2Array([Vector2(-16, -8), Vector2(16, -8), Vector2(16, -46), Vector2(-16, -46)]), Color(0.28, 0.3, 0.34))
		_poly(PackedVector2Array([Vector2(-12, -14), Vector2(12, -14), Vector2(12, -40), Vector2(-12, -40)]), Color(0.45, 0.82, 0.95))
		_poly(PackedVector2Array([Vector2(-16, -4), Vector2(16, -4), Vector2(14, 2), Vector2(-14, 2)]), Color(0.18, 0.18, 0.2))
		max_hp = 55.0
	else:
		_poly(PackedVector2Array([Vector2(-5, 0), Vector2(5, 0), Vector2(4, -18), Vector2(-4, -18)]), Color(0.38, 0.24, 0.12))
		_poly(_canopy(0, -28, 16), Color(0.22, 0.48, 0.2))
		_poly(_canopy(-10, -22, 11), Color(0.28, 0.55, 0.22))
		_poly(_canopy(9, -20, 10), Color(0.16, 0.4, 0.16))
		max_hp = 28.0
	hp = max_hp


func _poly(points: PackedVector2Array, color: Color) -> void:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	_gfx.add_child(poly)


func _canopy(cx: float, cy: float, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 8:
		var a := TAU * float(i) / 8.0
		pts.append(Vector2(cx, cy) + Vector2(cos(a), sin(a)) * radius)
	return pts


func _build_base_collision() -> void:
	var shape_node := get_node_or_null("BaseCollision") as CollisionShape2D
	if shape_node == null:
		shape_node = CollisionShape2D.new()
		shape_node.name = "BaseCollision"
		add_child(shape_node)
	var circle := CircleShape2D.new()
	shape_node.shape = circle
	match prop_kind:
		"statue":
			circle.radius = 8.0
			shape_node.position = Vector2(0, -4)
		"campfire":
			circle.radius = 7.0
			shape_node.position = Vector2(0, -3)
		"vendor":
			circle.radius = 22.0
			shape_node.position = Vector2(0, -24)
		"tree":
			circle.radius = 26.0
			shape_node.position = Vector2(0, -22)
		_:
			circle.radius = 6.0
			shape_node.position = Vector2(0, -3)


func _process(delta: float) -> void:
	if _flash_left <= 0.0:
		return
	_flash_left = maxf(0.0, _flash_left - delta)
	if _flash_left <= 0.0:
		if _sprite:
			_sprite.modulate = _base_modulate
		if _gfx:
			_gfx.modulate = Color.WHITE


func hit_anchor() -> Vector2:
	return global_position + Vector2(0, -22)


func seal_as_barrier() -> void:
	indestructible = true
	if is_in_group("world_props"):
		remove_from_group("world_props")
	var shape_node := get_node_or_null("BaseCollision") as CollisionShape2D
	if shape_node != null and shape_node.shape is CircleShape2D:
		(shape_node.shape as CircleShape2D).radius = 20.0
		shape_node.position = Vector2(0, -2)


func take_damage(
	amount: float,
	_from_pos: Vector2 = Vector2.ZERO,
	dmg_type: int = DamageTypes.Type.NONE,
	_is_emp: bool = false,
	_knock_force: float = 0.0
) -> void:
	if indestructible or _broken:
		return
	hp = maxf(0.0, hp - amount)
	_hit_flash()
	Vfx.hit_spark(hit_anchor(), DamageTypes.TYPE_COLORS.get(dmg_type, Color.WHITE))
	if hp <= 0.0:
		_broken = true
		_drop_break_loot()
		Vfx.burst(global_position + Vector2(0, -12), Color(0.55, 0.5, 0.45), 5, 50.0, 0.18)
		call_deferred("queue_free")


func _drop_break_loot() -> void:
	var loot := ""
	var loot_amount := 1
	var loot_tier := 0
	if prop_kind == "tree":
		loot = "apple"
	elif prop_kind == "vendor":
		loot = "xp"
		loot_amount = randi_range(8, 18)
		loot_tier = 2
	if loot == "":
		return
	var parent := get_parent()
	if parent == null:
		return
	var gem := XP_GEM_SCENE.instantiate() as Node2D
	var player := get_tree().get_first_node_in_group("player")
	if gem.has_method("setup_loot"):
		gem.call("setup_loot", player, loot, loot_amount, loot_tier)
	gem.position = global_position + Vector2(randf_range(-8, 8), randf_range(-6, 6))
	parent.call_deferred("add_child", gem)


func _hit_flash() -> void:
	if _sprite:
		_sprite.modulate = Color(1.6, 1.6, 1.6, 1.0)
	if _gfx:
		_gfx.modulate = Color(1.6, 1.6, 1.6, 1.0)
	_flash_left = 0.14
