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
var _prop_field: Node
var _lane_walls: Node2D
var _room: Vector2i = Vector2i.ZERO
var _screen_moving: bool = false
var _screen_from: Vector2 = Vector2.ZERO
var _screen_to: Vector2 = Vector2.ZERO
var _screen_t: float = 0.0
var _screen_shift: Vector2 = Vector2.ZERO
var _shifted: Array = []
const SCREEN_SLIDE := 0.32


func _ready() -> void:
	WorldWrap.configure(Loadout.stage)
	Loadout.set_difficulty("normal")
	Game.reset()
	Sfx.ensure_web_unlocked()
	Sfx.play_bgm(Sfx.BGM_ARENA, true)
	if entities:
		entities.y_sort_enabled = true
	spawner.setup(player)
	hud.setup(player)
	camera.make_current()
	_detach_camera()
	_setup_bush_ground()
	_spawn_world_props()
	_keep_floor_under_camera()
	if not Game.boss_phase_started.is_connected(_on_boss_phase_started):
		Game.boss_phase_started.connect(_on_boss_phase_started)
	if player.has_method("_offer_passive_choice_if_needed"):
		player.call_deferred("_offer_passive_choice_if_needed")


func _process(delta: float) -> void:
	if Game.boss_phase:
		_clamp_to_arena(player)
		if camera != null and player != null:
			camera.global_position = player.global_position
		_keep_floor_on_arena()
		return
	if _screen_moving:
		_slide_screen(delta)
	else:
		_clamp_player_lane()
		_try_screen_edge()
	_keep_floor_under_camera()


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
	if _lane_walls != null:
		_lane_walls.visible = false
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
	_prop_field = Node2D.new()
	_prop_field.set_script(load("res://scripts/prop_field.gd"))
	_prop_field.name = "PropField"
	add_child(_prop_field)
	_on_room_settled()


func _sync_bush_ground(center: Vector2, half: Vector2) -> void:
	if _bush_ground != null and is_instance_valid(_bush_ground) and _bush_ground.has_method("sync_cover"):
		_bush_ground.call("sync_cover", center, half, 7)


func _detach_camera() -> void:
	if camera == null:
		return
	var xf := camera.global_transform
	var parent := camera.get_parent()
	if parent != self:
		parent.remove_child(camera)
		add_child(camera)
	camera.global_transform = xf
	camera.position_smoothing_enabled = false
	_room = WorldWrap.room_of(player.global_position) if player != null else Vector2i.ZERO
	camera.global_position = WorldWrap.room_center(_room)


func _try_screen_edge() -> void:
	if player == null or not is_instance_valid(player) or Game.screen_lock:
		return
	if not player.alive or bool(player.get("choosing_passive")):
		return
	var rect := WorldWrap.room_rect(_room)
	var pos := player.global_position
	var dir := Vector2i.ZERO
	if pos.x < rect.position.x:
		dir.x = -1
	elif pos.x >= rect.end.x:
		dir.x = 1
	if pos.y < rect.position.y:
		dir.y = -1
	elif pos.y >= rect.end.y:
		dir.y = 1
	if dir == Vector2i.ZERO:
		return
	if dir.x != 0 and dir.y != 0:
		var ox := (pos.x - rect.end.x) if dir.x > 0 else (rect.position.x - pos.x)
		var oy := (pos.y - rect.end.y) if dir.y > 0 else (rect.position.y - pos.y)
		if ox >= oy:
			dir.y = 0
		else:
			dir.x = 0
	if dir.x != 0 and not WorldWrap.open_x():
		dir.x = 0
	if dir.y != 0 and not WorldWrap.open_y():
		dir.y = 0
	if dir == Vector2i.ZERO:
		return
	_begin_screen_slide(dir)


func _begin_screen_slide(dir: Vector2i) -> void:
	if dir.x != 0 and not WorldWrap.open_x():
		return
	if dir.y != 0 and not WorldWrap.open_y():
		return
	var raw := _room + dir
	var dest := raw
	if WorldWrap.is_grid():
		dest = WorldWrap.wrap_cell(raw)
	_screen_shift = Vector2.ZERO
	_shifted.clear()
	if _prop_field != null and _prop_field.has_method("ensure_room"):
		_prop_field.call("ensure_room", entities, dest)
	if WorldWrap.is_grid():
		var phantom := WorldWrap.room_center(raw)
		var canonical := WorldWrap.room_center(dest)
		_screen_shift = phantom - canonical
		if _screen_shift != Vector2.ZERO and entities != null:
			for child in entities.get_children():
				if child == player or not (child is Node2D):
					continue
				var body := child as Node2D
				if WorldWrap.room_of(body.global_position) != dest:
					continue
				body.global_position += _screen_shift
				_shifted.append(body)
		_screen_to = phantom
	else:
		_screen_to = WorldWrap.room_center(dest)
	player.global_position = WorldWrap.entry_pos(raw, dir, player.global_position)
	player.velocity = Vector2.ZERO
	_screen_from = WorldWrap.room_center(_room)
	_screen_t = 0.0
	_screen_moving = true
	_room = dest
	Game.screen_lock = true
	camera.global_position = _screen_from
	_sync_lane_walls()


func _slide_screen(delta: float) -> void:
	_screen_t = minf(1.0, _screen_t + delta / SCREEN_SLIDE)
	var k := _screen_t * _screen_t * (3.0 - 2.0 * _screen_t)
	camera.global_position = _screen_from.lerp(_screen_to, k)
	if _screen_t < 1.0:
		return
	if _screen_shift != Vector2.ZERO:
		camera.global_position -= _screen_shift
		if player != null and is_instance_valid(player):
			player.global_position -= _screen_shift
		for node in _shifted:
			if is_instance_valid(node):
				(node as Node2D).global_position -= _screen_shift
	_shifted.clear()
	_screen_shift = Vector2.ZERO
	_screen_moving = false
	Game.screen_lock = false
	if camera != null:
		camera.global_position = WorldWrap.room_center(_room)
	_on_room_settled()


func _keep_floor_under_camera() -> void:
	if camera == null:
		return
	var half := _cover_half() + WorldWrap.ROOM * 0.5
	var p := camera.global_position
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


func _cover_half() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	var zoom := camera.zoom if camera != null else Vector2.ONE
	return Vector2(vp.x / zoom.x, vp.y / zoom.y) * 0.5 + Vector2(FLOOR_MARGIN, FLOOR_MARGIN)


func _clamp_player_lane() -> void:
	if player == null or not is_instance_valid(player):
		return
	if WorldWrap.open_x() and WorldWrap.open_y():
		return
	player.global_position = WorldWrap.clamp_closed(player.global_position, _room, 40.0)


func _on_room_settled() -> void:
	if _prop_field != null and _prop_field.has_method("ensure_room"):
		_prop_field.call("ensure_room", entities, _room)
	if _prop_field != null and _prop_field.has_method("cull_far"):
		_prop_field.call("cull_far", _room)
	_cull_far_actors(_room)
	_sync_lane_walls()


func _cull_far_actors(cell: Vector2i) -> void:
	for group_name in ["enemies", "xp_gems"]:
		for node in get_tree().get_nodes_in_group(group_name):
			if not is_instance_valid(node) or not (node is Node2D):
				continue
			if node.is_in_group("boss"):
				continue
			var rc := WorldWrap.room_of((node as Node2D).global_position)
			if maxi(absi(rc.x - cell.x), absi(rc.y - cell.y)) > 2:
				node.queue_free()


func _sync_lane_walls() -> void:
	if _lane_walls == null or not is_instance_valid(_lane_walls):
		_lane_walls = Node2D.new()
		_lane_walls.name = "LaneWalls"
		_lane_walls.z_index = -2
		$Arena.add_child(_lane_walls)
	for child in _lane_walls.get_children():
		_lane_walls.remove_child(child)
		child.free()
	if Game.boss_phase or (WorldWrap.open_x() and WorldWrap.open_y()):
		return
	var rect := WorldWrap.room_rect(_room)
	if WorldWrap.open_x():
		rect.position.x -= WorldWrap.ROOM.x
		rect.size.x += WorldWrap.ROOM.x * 2.0
	if WorldWrap.open_y():
		rect.position.y -= WorldWrap.ROOM.y
		rect.size.y += WorldWrap.ROOM.y * 2.0
	var t := 28.0
	if not WorldWrap.open_y():
		_add_lane_wall(Rect2(rect.position.x, rect.position.y, rect.size.x, t))
		_add_lane_wall(Rect2(rect.position.x, rect.end.y - t, rect.size.x, t))
	if not WorldWrap.open_x():
		_add_lane_wall(Rect2(rect.position.x, rect.position.y, t, rect.size.y))
		_add_lane_wall(Rect2(rect.end.x - t, rect.position.y, t, rect.size.y))


func _add_lane_wall(rect: Rect2) -> void:
	var body := StaticBody2D.new()
	body.collision_layer = 16
	body.collision_mask = 0
	var shape_node := CollisionShape2D.new()
	var box := RectangleShape2D.new()
	box.size = rect.size
	shape_node.shape = box
	shape_node.position = rect.position + rect.size * 0.5
	body.add_child(shape_node)
	var poly := Polygon2D.new()
	poly.color = Color(0.18, 0.09, 0.1, 0.94)
	poly.polygon = PackedVector2Array([
		rect.position,
		rect.position + Vector2(rect.size.x, 0),
		rect.position + rect.size,
		rect.position + Vector2(0, rect.size.y),
	])
	body.add_child(poly)
	_lane_walls.add_child(body)
