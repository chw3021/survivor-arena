extends Node2D

const FLOOR_MARGIN := 160.0
const ARENA_HALF := Vector2(480, 360)
const WALL_THICK := 28.0

@onready var entities: Node2D = $Entities
@onready var player: CharacterBody2D = $Entities/Player
@onready var spawner: Node2D = $EnemySpawner
@onready var hud: CanvasLayer = $HUD
@onready var camera: Camera2D = $Entities/Player/Camera2D
@onready var floor_poly: Polygon2D = $Arena/Floor

var _arena_center: Vector2 = Vector2.ZERO
var _arena_half: Vector2 = ARENA_HALF
var _wall_root: Node2D
var _boss_started: bool = false
var _bush_ground: Node2D


func _ready() -> void:
	Game.reset()
	Sfx.ensure_web_unlocked()
	Sfx.play_bgm(Sfx.BGM_ARENA, true)
	if entities:
		entities.y_sort_enabled = true
	spawner.setup(player)
	hud.setup(player)
	camera.make_current()
	_setup_bush_ground()
	_spawn_world_props()
	_keep_floor_under_player()
	if not Game.boss_phase_started.is_connected(_on_boss_phase_started):
		Game.boss_phase_started.connect(_on_boss_phase_started)
	if player.has_method("_offer_passive_choice_if_needed"):
		player.call_deferred("_offer_passive_choice_if_needed")


func _process(_delta: float) -> void:
	if Game.boss_phase:
		_clamp_to_arena(player)
		_keep_floor_on_arena()
	else:
		_wrap_field_to_player()
		_keep_floor_under_player()


func _on_boss_phase_started() -> void:
	if _boss_started:
		return
	_boss_started = true
	_begin_boss_arena()


func _begin_boss_arena() -> void:
	if player == null or not is_instance_valid(player):
		return
	# 필드 적 전부
	if spawner.has_method("clear_all_enemies"):
		spawner.clear_all_enemies()
	# 아레나 고정
	_arena_center = player.global_position
	_arena_half = ARENA_HALF
	_build_arena_walls()
	_keep_floor_on_arena()
	# 보스 소환 (중앙 약간 위)
	var boss_pos := _arena_center + Vector2(0, -80)
	if spawner.has_method("spawn_boss_at"):
		spawner.spawn_boss_at(boss_pos)
	Sfx.play("explosion", 0.7, 2.0)
	Vfx.ring(_arena_center, Color(0.9, 0.3, 0.35), 120.0, 0.6)


func _arena_min() -> Vector2:
	return _arena_center - _arena_half


func _arena_max() -> Vector2:
	return _arena_center + _arena_half


func clamp_to_boss_arena(node: Node2D, pad: float = -1.0) -> void:
	if node == null or not is_instance_valid(node) or not Game.boss_phase:
		return
	if pad < 0.0:
		pad = WALL_THICK * 0.5 + 16.0
	var p := node.global_position
	var amin := _arena_min()
	var amax := _arena_max()
	p.x = clampf(p.x, amin.x + pad, amax.x - pad)
	p.y = clampf(p.y, amin.y + pad, amax.y - pad)
	node.global_position = p


func _clamp_to_arena(node: Node2D) -> void:
	clamp_to_boss_arena(node)


func _build_arena_walls() -> void:
	if _wall_root != null and is_instance_valid(_wall_root):
		_wall_root.queue_free()
	_wall_root = Node2D.new()
	_wall_root.name = "BossArenaWalls"
	_wall_root.z_index = 5
	$Arena.add_child(_wall_root)

	var amin := _arena_min()
	var amax := _arena_max()
	var t := WALL_THICK
	# top, bottom, left, right
	_add_wall_poly(Rect2(amin.x - t, amin.y - t, (amax.x - amin.x) + t * 2.0, t))
	_add_wall_poly(Rect2(amin.x - t, amax.y, (amax.x - amin.x) + t * 2.0, t))
	_add_wall_poly(Rect2(amin.x - t, amin.y, t, amax.y - amin.y))
	_add_wall_poly(Rect2(amax.x, amin.y, t, amax.y - amin.y))

	# 안쪽 경계선
	var border := Line2D.new()
	border.width = 3.0
	border.default_color = Color(0.95, 0.35, 0.4, 0.95)
	border.points = PackedVector2Array([
		Vector2(amin.x, amin.y),
		Vector2(amax.x, amin.y),
		Vector2(amax.x, amax.y),
		Vector2(amin.x, amax.y),
		Vector2(amin.x, amin.y),
	])
	_wall_root.add_child(border)


func _add_wall_poly(rect: Rect2) -> void:
	var poly := Polygon2D.new()
	poly.color = Color(0.35, 0.12, 0.14, 0.92)
	poly.polygon = PackedVector2Array([
		rect.position,
		rect.position + Vector2(rect.size.x, 0),
		rect.position + rect.size,
		rect.position + Vector2(0, rect.size.y),
	])
	_wall_root.add_child(poly)


func _setup_bush_ground() -> void:
	# Solid floor becomes grass underlay; bush tiles stream above it.
	floor_poly.color = Color(0.545, 0.639, 0.478, 1.0)
	floor_poly.z_index = -10
	var script := load("res://scripts/bush_ground.gd")
	if script == null:
		return
	_bush_ground = Node2D.new()
	_bush_ground.set_script(script)
	_bush_ground.name = "BushGround"
	$Arena.add_child(_bush_ground)


func _spawn_world_props() -> void:
	if entities == null:
		return
	var field := Node2D.new()
	field.set_script(load("res://scripts/prop_field.gd"))
	field.name = "PropField"
	add_child(field)
	if field.has_method("ensure_props"):
		field.call("ensure_props", entities, Vector2.ZERO)


func _sync_bush_ground(center: Vector2, half: Vector2) -> void:
	if _bush_ground != null and is_instance_valid(_bush_ground) and _bush_ground.has_method("sync_cover"):
		_bush_ground.call("sync_cover", center, half, 7)


func _keep_floor_under_player() -> void:
	if player == null or not is_instance_valid(player):
		return
	var half := _cover_half()
	var p := player.global_position
	floor_poly.polygon = PackedVector2Array([
		p + Vector2(-half.x, -half.y),
		p + Vector2(half.x, -half.y),
		p + Vector2(half.x, half.y),
		p + Vector2(-half.x, half.y),
	])
	_sync_bush_ground(p, half)


func _keep_floor_on_arena() -> void:
	var amin := _arena_min() - Vector2(FLOOR_MARGIN, FLOOR_MARGIN)
	var amax := _arena_max() + Vector2(FLOOR_MARGIN, FLOOR_MARGIN)
	floor_poly.polygon = PackedVector2Array([
		Vector2(amin.x, amin.y),
		Vector2(amax.x, amin.y),
		Vector2(amax.x, amax.y),
		Vector2(amin.x, amax.y),
	])
	var center := (amin + amax) * 0.5
	var half := (amax - amin) * 0.5
	_sync_bush_ground(center, half)


func _wrap_field_to_player() -> void:
	if player == null or not is_instance_valid(player) or entities == null:
		return
	var origin := player.global_position
	for child in entities.get_children():
		if child == player or not (child is Node2D):
			continue
		var body := child as Node2D
		body.global_position = WorldWrap.wrap_near(body.global_position, origin)


func _cover_half() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	var zoom := camera.zoom if camera != null else Vector2.ONE
	return Vector2(vp.x / zoom.x, vp.y / zoom.y) * 0.5 + Vector2(FLOOR_MARGIN, FLOOR_MARGIN)
