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

var merge_clock := 0.0
var auto_clock := 0.0
var field
var _edge: ColorRect
var _arena_center: Vector2 = Vector2.ZERO
var _arena_half: Vector2 = ARENA_HALF
var _wall_root: Node2D
var _boss_started: bool = false
var _bush_ground: Node2D
var _prop_field: Node
var _lane_walls: Node2D
var _room: Vector2i = Vector2i.ZERO


func _enter_tree() -> void:
	if Game.series in ["seed","daily"]:
		seed(Game.code.hash())
	var normal := Loadout.is_normal_run()
	var use_run_scale: bool = normal or not Game.book.pending.is_empty()
	WorldWrap.apply_map_scale(Loadout.map_scale if use_run_scale else WorldWrap.DEFAULT_MAP_SCALE)
	WorldWrap.configure(Loadout.stage if normal else "oval")


func _ready() -> void:
	Game.reset()
	Sfx.ensure_web_unlocked()
	Sfx.play_bgm(Sfx.BGM_ARENA, true)
	if entities:
		entities.y_sort_enabled = true
	spawner.setup(player)
	hud.setup(player)
	_setup_touch_controls()
	camera.make_current()
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 8.0
	_room = WorldWrap.room_of(player.global_position) if player != null else Vector2i.ZERO
	_setup_bush_ground()
	if WorldWrap.layout == "oval":
		_set_oval_edge(Vector2.ZERO, WorldWrap.ROOM)
	if Loadout.practice.is_empty() and Game.series != "rush":
		_spawn_world_props()
		_fill_nearby_rooms(_room)
	_sync_lane_walls()
	_keep_floor_under_camera()
	if not Game.boss_phase_started.is_connected(_on_boss_phase_started):
		Game.boss_phase_started.connect(_on_boss_phase_started)
	field = preload("res://scripts/expedition.gd").new()
	add_child(field)
	if not Game.book.pending.is_empty():
		Game.book.restore(self)
	elif not Loadout.practice.is_empty():
		field.setup_range()
	else:
		if Loadout.bonus("silent"):
			player.add_gold(25)
		if Loadout.bonus("march"):
			player.shield_left = 20.0
		player.call_deferred("_offer_passive_choice_if_needed")


func _setup_touch_controls() -> void:
	var controls := CanvasLayer.new()
	controls.name = "TouchControls"
	controls.set_script(load("res://scripts/touch_controls.gd"))
	add_child(controls)
	if controls.has_method("bind_game"):
		controls.call("bind_game", player, hud)


func _process(_delta: float) -> void:
	if Game.running:
		Game.book.sample(player)
		merge_clock += _delta
		if merge_clock >= 2.0:
			merge_clock = 0
			_merge_gems()
	if Game.running and Loadout.options.autosave and not Loadout.developer and Loadout.practice.is_empty():
		auto_clock += _delta
		if auto_clock >= 60:
			# 같은 프레임의 자식 노드가 진형과 보스를 소환한 뒤 저장한다.
			_autosave.call_deferred()
	if Game.boss_phase:
		_clamp_to_arena(player)
		_keep_floor_on_arena()
		return
	_clamp_player_bounds()
	_stream_around_player()
	_keep_floor_under_camera()


func _autosave() -> void:
	if not is_inside_tree() or is_queued_for_deletion() or not Game.running:
		return
	if field.battle.transition > 0 or player.choosing_passive or not player.alive:
		return
	auto_clock = 0
	if not Game.book.suspend(self, true):
		Game.notice.emit("자동 저장 실패  ·  저장 공간을 확인하세요")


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
	if WorldWrap.layout == "oval":
		_arena_half = Vector2(580, 360)
		_set_oval_edge(_arena_center, _arena_half)
		for group in ["world_props", "xp_gems"]:
			for node in get_tree().get_nodes_in_group(group):
				var pos: Vector2 = node.global_position
				if WorldWrap.clamp_ellipse(pos, _arena_center, _arena_half - Vector2.ONE * WorldWrap.box_pad()) != pos:
					node.queue_free()
	else:
		# 작은 방의 물리 벽이 최종전 경기장 안에 남지 않게 한다.
		_clear_group("lane_barriers")
		_build_arena_walls()
	if _lane_walls != null:
		_lane_walls.visible = false
	_keep_floor_on_arena()
	# 보스 소환 (중앙 약간 위)
	var boss_pos := _arena_center + Vector2(0, -235)
	if spawner.has_method("spawn_boss_at"):
		field.begin_final(boss_pos)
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
		pad = WorldWrap.box_pad()
	if WorldWrap.layout == "oval":
		node.global_position = WorldWrap.clamp_ellipse(node.global_position, _arena_center, _arena_half - Vector2.ONE * pad)
		return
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

	_clear_group("boss_barriers")
	var amin := _arena_min()
	var amax := _arena_max()
	var t := WALL_THICK
	_add_tree_barrier(Rect2(amin.x - t, amin.y - t, (amax.x - amin.x) + t * 2.0, t), "boss_barriers")
	_add_tree_barrier(Rect2(amin.x - t, amax.y, (amax.x - amin.x) + t * 2.0, t), "boss_barriers")
	_add_tree_barrier(Rect2(amin.x - t, amin.y, t, amax.y - amin.y), "boss_barriers")
	_add_tree_barrier(Rect2(amax.x, amin.y, t, amax.y - amin.y), "boss_barriers")


func _set_oval_edge(center: Vector2, radii: Vector2) -> void:
	if _edge == null:
		_edge = ColorRect.new()
		_edge.name = "OvalEdge"
		_edge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_edge.z_index = -1
		_edge.material = ShaderMaterial.new()
		_edge.material.shader = preload("res://scripts/oval_edge.gdshader")
		$Arena.add_child(_edge)
	_edge.size = Vector2(16384, 16384)
	_edge.position = center - _edge.size * 0.5
	_edge.material.set_shader_parameter("radii", radii)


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


func _clamp_player_bounds() -> void:
	if player == null or not is_instance_valid(player):
		return
	if WorldWrap.is_boxed():
		player.global_position = WorldWrap.clamp_box(player.global_position, WorldWrap.box_pad())
		return
	if WorldWrap.open_x() and WorldWrap.open_y():
		return
	player.global_position = WorldWrap.clamp_closed(player.global_position, _room, WorldWrap.box_pad())


func _stream_around_player() -> void:
	if player == null or not is_instance_valid(player):
		return
	var cell := WorldWrap.room_of(player.global_position)
	if cell == _room:
		return
	_room = cell
	_on_room_settled()
	_fill_nearby_rooms(cell)


func _fill_nearby_rooms(cell: Vector2i) -> void:
	if _prop_field == null or not _prop_field.has_method("ensure_room"):
		return
	for y in range(-1, 2):
		for x in range(-1, 2):
			var near := cell + Vector2i(x, y)
			if WorldWrap.is_boxed():
				var span := WorldWrap.box_span()
				if near.x < 0 or near.y < 0 or near.x >= span.x or near.y >= span.y:
					if span.x <= 1 and span.y <= 1:
						continue
					near = WorldWrap.wrap_cell(near)
			_prop_field.call("ensure_room", entities, near)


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
			if node.is_in_group("boss") or node.is_in_group("pattern_units"):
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
	_clear_group("lane_barriers")
	if Game.boss_phase or WorldWrap.layout == "oval":
		return
	if WorldWrap.is_boxed():
		var bounds := WorldWrap.grid_bounds()
		var edge := 28.0
		_add_tree_barrier(Rect2(bounds.position.x - edge, bounds.position.y - edge, bounds.size.x + edge * 2.0, edge), "lane_barriers")
		_add_tree_barrier(Rect2(bounds.position.x - edge, bounds.end.y, bounds.size.x + edge * 2.0, edge), "lane_barriers")
		_add_tree_barrier(Rect2(bounds.position.x - edge, bounds.position.y, edge, bounds.size.y), "lane_barriers")
		_add_tree_barrier(Rect2(bounds.end.x, bounds.position.y, edge, bounds.size.y), "lane_barriers")
		return
	if WorldWrap.open_x() and WorldWrap.open_y():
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
		_add_tree_barrier(Rect2(rect.position.x, rect.position.y, rect.size.x, t), "lane_barriers")
		_add_tree_barrier(Rect2(rect.position.x, rect.end.y - t, rect.size.x, t), "lane_barriers")
	if not WorldWrap.open_x():
		_add_tree_barrier(Rect2(rect.position.x, rect.position.y, t, rect.size.y), "lane_barriers")
		_add_tree_barrier(Rect2(rect.end.x - t, rect.position.y, t, rect.size.y), "lane_barriers")


func _clear_group(group_name: String) -> void:
	var nodes := get_tree().get_nodes_in_group(group_name)
	for node in nodes:
		if is_instance_valid(node):
			node.free()


const BARRIER_STEP := 32.0
const BARRIER_INSET := 30.0
const PROP_SCRIPT := preload("res://scripts/world_prop.gd")


func _add_tree_barrier(rect: Rect2, group_name: String) -> void:
	var horizontal := rect.size.x >= rect.size.y
	var along := rect.size.x if horizontal else rect.size.y
	var tangent := Vector2.RIGHT if horizontal else Vector2.DOWN
	var mid := rect.get_center()
	var focus := _arena_center if Game.boss_phase else (WorldWrap.grid_bounds().get_center() if WorldWrap.is_boxed() else WorldWrap.room_center(_room))
	var to_focus := focus - mid
	var inward := Vector2(0, signf(to_focus.y)) if horizontal else Vector2(signf(to_focus.x), 0)
	if inward == Vector2.ZERO:
		inward = Vector2.DOWN if horizontal else Vector2.RIGHT
	var count := maxi(1, int(floor(along / BARRIER_STEP)))
	var start := mid - tangent * ((float(count) - 1.0) * BARRIER_STEP * 0.5) + inward * BARRIER_INSET
	for i in count:
		_spawn_barrier_tree(start + tangent * BARRIER_STEP * float(i), group_name)


func _spawn_barrier_tree(at: Vector2, group_name: String) -> void:
	if entities == null:
		return
	var prop := StaticBody2D.new()
	prop.set_script(PROP_SCRIPT)
	prop.set("prop_kind", "tree")
	prop.set("indestructible", true)
	entities.add_child(prop)
	prop.setup("tree", at)
	if prop.has_method("seal_as_barrier"):
		prop.seal_as_barrier()
	prop.add_to_group(group_name)


func _merge_gems() -> void:
	# 한 지점의 같은 보석만 합치고 경험치의 소수점 계산과 레벨업 순서를 유지한다.
	var positions := {}
	for item in get_tree().get_nodes_in_group("xp_gems"):
		if item.kind != "xp" or item._pulling or item._collecting or item.is_queued_for_deletion():
			continue
		var pos: Vector2 = item.global_position
		if positions.has(pos):
			var other = positions[pos]
			if other.amount == item.amount and other.xp_tier == item.xp_tier:
				other.stack += item.stack
				item._collecting = true
				Game.release_gem(item)
		else:
			positions[pos] = item
