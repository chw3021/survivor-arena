extends Node2D

## Vampire Survivors-style timed waves: old enemies stay, next wave stacks on top.
## Spawns just outside the camera view around the player.

@export var enemy_scene: PackedScene
@export var max_enemies: int = 80
@export var wave_duration: float = 25.0
@export var spawn_margin: float = 48.0
@export var base_spawn_interval: float = 1.25
@export var min_spawn_interval: float = 0.28

var reserve: Array[Node2D] = []
var player: Node2D
var _spawn_timer: float = 0.0
var _wave_timer: float = 0.0
var _wave: int = 1
var _spawn_count: int = 0
const Pace := preload("res://scripts/battle_pace.gd")
const PATTERN_INTERVAL := 90.0
const CROWD_START := Game.MID_BOSS_INTERVAL * (Game.LONG_RUN_SEC / Game.BOSS_TIME_SEC)
var _pattern_timer: float = PATTERN_INTERVAL
const REST_MINUTES := [2, 5, 8]
const REJOIN_SECONDS := 2.0
var _rest_end := -REJOIN_SECONDS
var _rest_next := 0.0
var _rest_batch := 0
var _rest_dir := Vector2.RIGHT


func setup(p: Node2D) -> void:
	player = p
	if enemy_scene:
		for i in 12:
			reserve.append(enemy_scene.instantiate())
	_wave = 1
	_wave_timer = wave_duration
	_spawn_timer = 0.35
	_spawn_count = 0
	_pattern_timer = PATTERN_INTERVAL
	restore_rest({})
	if not Game.slain.is_connected(_on_slain):
		Game.slain.connect(_on_slain)
	Game.set_wave(_wave)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if not Game.running or Game.screen_lock:
		return
	if Game.boss_phase or Game.series == "rush" or not Loadout.practice.is_empty():
		return
	if not ("alive" in player) or not player.alive:
		return
	# 추적 탄환과 지연 공격은 적의 인스턴스 ID를 기억하므로 새 개체만 준비한다.
	if enemy_scene and reserve.size() < 12:
		reserve.append(enemy_scene.instantiate())

	_wave_timer -= delta * Game.progression_rate()
	if _wave_timer <= 0.0:
		_advance_wave()

	if Loadout.is_normal_run():
		if Game.elapsed < _rest_end:
			_rest_arrivals()
		else:
			_timed_arrivals(delta)
		return

	_pattern_timer -= delta
	if _pattern_timer <= 0.0:
		_try_spawn_pattern()
		_pattern_timer = PATTERN_INTERVAL

	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return

	_spawn_timer = _current_interval()
	_spawn_batch(_batch_size())


func restore_rest(saved: Dictionary) -> void:
	_rest_end = saved.get("_rest_end", -REJOIN_SECONDS)
	_rest_next = saved.get("_rest_next", 0.0)
	_rest_batch = saved.get("_rest_batch", 0)
	_rest_dir = saved.get("_rest_dir", Vector2.RIGHT)


func fire_suspended() -> bool:
	return Game.elapsed < _rest_end + REJOIN_SECONDS


func _on_slain(enemy: Node2D) -> void:
	if not enemy.is_in_group("boss") or Game.boss_phase or not Loadout.is_normal_run():
		return
	if enemy.spawn_minute not in REST_MINUTES:
		return
	# 보스가 겹쳐도 실제 등장 시각을 기준으로 다음 보스 직전까지만 쉰다.
	var next_boss := Game.next_boss_time(enemy.spawn_minute)
	var end := minf(Game.elapsed + 20.0, next_boss - REJOIN_SECONDS)
	if end <= Game.elapsed + 3.0:
		return
	_rest_end = end
	_rest_batch = 0
	_rest_next = Game.elapsed
	_rest_dir = _sweep_dir()
	Game.notice.emit("휴식 웨이브  ·  %d초 동안 원거리 사격 중단" % ceili(end - Game.elapsed))


func _rest_arrivals() -> void:
	if Game.elapsed < _rest_next or Game.elapsed >= _rest_end - 3.0:
		return
	if get_tree().get_node_count_in_group("rest_mob") >= 18:
		_rest_next = Game.elapsed + 0.5
		return
	# 첫 무리는 매번 같은 6열 두 줄. 이후에는 반대쪽에서도 조금씩 넓게 들어온다.
	var cols := mini(10, 6 + _rest_batch)
	var dir := _rest_dir if _rest_batch % 2 == 0 else -_rest_dir
	var center := player.global_position + dir * 285.0
	if _clamp_pattern_pos(center).distance_to(center) > 70:
		dir = -dir
	for i in cols * 2:
		var along := 285.0 if i < cols else 311.0
		var across := (i % cols - (cols - 1) * 0.5) * 24.0
		var pos := player.global_position + dir * along + dir.orthogonal() * across
		_spawn_formed(_clamp_pattern_pos(pos), "straggler")
	_rest_batch += 1
	_rest_next = Game.elapsed + 3.0


func _timed_arrivals(delta: float) -> void:
	# 경과 시간으로부터 복원하므로 일시정지·이어하기 후에도 밀린 수량을 쏟지 않는다.
	var now := Game.elapsed
	var previous := maxf(0.0, now - delta)
	if floori((now + 0.000001) / PATTERN_INTERVAL) > floori((previous + 0.000001) / PATTERN_INTERVAL):
		# 심연 엘리트는 매 특수 웨이브에 한 마리씩, 일반 적 상한과 무관하게 등장한다.
		if Loadout.ascended(1) and not fire_suspended():
			_spawn_one("elite")
		if not fire_suspended():
			_try_spawn_pattern()
	for slot in range(Pace.slots_due(previous), Pace.slots_due(now)):
		var n := Pace.batch(slot, Loadout.spawn_mul)
		if n > 0:
			_spawn_batch(n)


func _advance_wave() -> void:
	_wave += 1
	_wave_timer = wave_duration
	Game.set_wave(_wave)
	if not Loadout.is_normal_run():
		_spawn_timer = _current_interval()


func clear_all_enemies() -> void:
	get_tree().call_group("enemy_flights", "queue_free")
	get_tree().call_group("pattern_units", "queue_free")
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node):
			node.queue_free()


func spawn_boss_at(pos: Vector2) -> Node2D:
	if enemy_scene == null or player == null:
		return null
	var enemy: Node2D = reserve.pop_back() if not reserve.is_empty() else enemy_scene.instantiate()
	enemy.global_position = pos
	_entities_root().add_child(enemy)
	enemy.set("y_sort_origin", 12.0)
	if enemy.has_method("setup"):
		enemy.setup(player, _difficulty(), "boss")
	return enemy


# 일반 전투만 첫 중간 보스 이후부터 가속한다. 이어하기도 경과 시간 기준으로 복구된다.
func _crowd_ramp(t: float) -> float:
	if not Loadout.is_normal_run():
		return 0.0
	var progress := clampf((t - CROWD_START) / (Game.LONG_RUN_SEC - CROWD_START), 0.0, 1.0)
	return progress * progress


# 추가 전투·도전은 기존 타이머와 묶음 수를 유지한다.
func _current_interval() -> float:
	var t := Game.progression_time()
	var by_time := lerpf(1.45, 0.58, clampf(t / 1200.0, 0.0, 1.0))
	if WorldWrap.pressure_at(t) < 0.7:
		by_time *= 1.7
	by_time /= maxf(0.35, Loadout.spawn_mul)
	return maxf(min_spawn_interval, by_time)


func _batch_size() -> int:
	var t := Game.progression_time()
	var n := 1 if WorldWrap.pressure_at(t) < 0.7 else mini(4, 1 + int(t / 220.0))
	return maxi(1, roundi(n * Loadout.spawn_mul))


func _health_scale() -> float:
	if Loadout.is_normal_run():
		return Pace.HEALTH[Pace.block(Game.elapsed)]
	return _difficulty()


func _difficulty() -> float:
	var t := Game.progression_time()
	var scale := 1.0 + t / 160.0
	if WorldWrap.pressure_at(t) < 0.7:
		scale *= 0.55
	return scale


func _spawn_batch(count: int) -> void:
	var room := _spawn_room()
	if room <= 0:
		return
	count = mini(count, room)
	var t := Game.progression_time()
	var elite_every := 18 if t < 480.0 else 12
	var mixed := 1 if WorldWrap.pressure_at(t) < 0.7 else mini(4, 1 + int(t / 220.0))
	var mixed_count := maxi(1, roundi(mixed * Loadout.spawn_mul))
	var normal := Loadout.is_normal_run()
	var ranged := _ranged_budget(count) if normal and not fire_suspended() else 0
	for i in count:
		var rank := "normal"
		if i < mixed_count:
			_spawn_count += 1
			if t >= 90.0 and _spawn_count % elite_every == 0:
				rank = "elite"
		if fire_suspended():
			_spawn_formed(_spawn_pos_outside_view(), "walker")
		elif rank == "elite":
			_spawn_one(rank)
		elif ranged > 0:
			_spawn_formed(_spawn_pos_outside_view(), _pick_ranged())
			ranged -= 1
		elif i >= mixed_count:
			_spawn_formed(_spawn_pos_outside_view(), "walker")
		elif normal:
			var kind := _pick_archetype(rank)
			if kind in ["shooter", "bomber"]:
				kind = "walker"
			_spawn_formed(_spawn_pos_outside_view(), kind)
		else:
			_spawn_one(rank)


func _ranged_budget(arriving: int) -> int:
	# 전장에 남아 있는 사수가 많을수록 충원을 줄인다. 화면 밖의 접근병도
	# 일부 포함해 느린 사수가 발사 거리로 들어오기 전에 중복 충원되는 것을 막는다.
	var total := 0.0
	var ranged := 0.0
	var rect := get_viewport_rect()
	for unit in get_tree().get_nodes_in_group("enemies"):
		if unit.rank != "normal" or unit.hp <= 0 or unit.is_queued_for_deletion():
			continue
		var weight := 1.0 if rect.has_point(unit.get_global_transform_with_canvas().origin) else 0.5
		total += weight
		if unit.is_ranged():
			ranged += weight
	var ratio := 0.175 if Game.elapsed < 120.0 else (0.3 if Game.elapsed < 360.0 else 0.4)
	return clampi(roundi((total + arriving) * ratio - ranged), 0, arriving)


func _pick_ranged() -> String:
	if Game.elapsed < 120.0:
		return "shooter"
	if Game.elapsed < 360.0:
		return ["shooter", "shooter", "bomber", "skirmisher"].pick_random()
	return ["shooter", "bomber", "skirmisher", "sniper", "suppressor"].pick_random()


func spawn_chest_wave(count: int, wave: int) -> void:
	if Game.boss_phase or Game.series == "rush" or not player.alive or fire_suspended():
		return
	var n := mini(count, _spawn_room())
	for i in n:
		var angle := TAU * i / n + wave * 0.73
		var offset := Vector2.from_angle(angle) * (280.0 + 40.0 * (i % 2))
		var pos := _clamp_pattern_pos(player.global_position + offset)
		# 좁은 맵에서 경계에 밀려 플레이어 바로 옆에 생성되는 것을 방지한다.
		if pos.distance_to(player.global_position) < 165.0:
			pos = _clamp_pattern_pos(player.global_position - offset)
			if pos.distance_to(player.global_position) < 165.0:
				continue
		var kind := "runner" if (i + wave) % 3 == 0 else "walker"
		var enemy := _spawn_formed(pos, kind)
		enemy.begin_hold(0.55)
		Vfx.ring(pos, Color("ff995b"), 30, 0.55)


func _spawn_one(rank: String = "normal") -> void:
	var archetype := _pick_archetype(rank)
	_spawn_formed(_spawn_pos_outside_view(), archetype, rank)


func _spawn_room() -> int:
	var live := 0
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node) and not node.is_in_group("pattern_units"):
			live += 1
	var growth := 1.0 + 2.2 * _crowd_ramp(Game.progression_time())
	var cap := maxi(8, roundi(max_enemies * Loadout.spawn_mul * growth))
	return cap - live


func spawn_pattern_now(kind: String) -> void:
	if player == null or not is_instance_valid(player):
		return
	match kind:
		"ring":
			_spawn_ring(30)
		"spiral":
			_spawn_spiral(30)
		"sweep":
			_spawn_sweep(20)
		"pincer":
			_spawn_pincer(30)
		"fan":
			_spawn_fan(30)
		"snake":
			_spawn_snake(50)


func _try_spawn_pattern() -> bool:
	if player == null:
		return false
	var kinds: Array[String] = ["ring", "spiral", "sweep", "pincer", "fan", "snake"]
	spawn_pattern_now(kinds[randi() % kinds.size()])
	return true


func _spawn_ring(count: int) -> void:
	var radius := _ring_radius(0.94)
	for i in count:
		var ang := TAU * float(i) / float(count)
		var pos := _clamp_pattern_pos(player.global_position + Vector2.from_angle(ang) * radius)
		var enemy := _spawn_formed(pos, "walker")
		if enemy != null and enemy.has_method("begin_hold"):
			enemy.begin_hold(0.55)


func _spawn_spiral(count: int) -> void:
	var radius := _ring_radius(0.9)
	var spin := 1.8 if randf() < 0.5 else -1.8
	for i in count:
		var ang := TAU * float(i) / float(count)
		var pos := _clamp_pattern_pos(player.global_position + Vector2.from_angle(ang) * radius)
		var enemy := _spawn_formed(pos, "walker")
		if enemy != null and enemy.has_method("begin_spiral"):
			enemy.begin_spiral(spin)


func _spawn_sweep(count: int) -> void:
	var dir := _sweep_dir()
	var side := Vector2(-dir.y, dir.x)
	var origin := _entry_point(dir)
	for i in count:
		var lateral := (float(i) - float(count - 1) * 0.5) * 34.0
		var pos := origin + side * lateral
		pos += Vector2(randf_range(-10.0, 10.0), randf_range(-8.0, 8.0))
		_march_enemy(pos, dir, 0.0, 0.0, 0.0, 2.6)


func _spawn_pincer(count: int) -> void:
	var dir := _sweep_dir()
	_spawn_sweep_line(dir, count, 32.0)
	_spawn_sweep_line(-dir, count, 32.0)


func _spawn_sweep_line(dir: Vector2, count: int, spacing: float) -> void:
	if count <= 0:
		return
	var side := Vector2(-dir.y, dir.x)
	var origin := _entry_point(dir)
	for i in count:
		var lateral := (float(i) - float(count - 1) * 0.5) * spacing
		_march_enemy(origin + side * lateral, dir, 0.0, 0.0, 0.0, 2.6)


func _spawn_fan(count: int) -> void:
	var dir := _sweep_dir()
	var side := Vector2(-dir.y, dir.x)
	var origin := _entry_point(dir)
	var half := _view_half_extents()
	var along := absf(dir.x) * half.x + absf(dir.y) * half.y
	var far := player.global_position + dir * (along * 0.9)
	for i in count:
		var t := 0.5 if count <= 1 else float(i) / float(count - 1)
		var pos := origin + side * lerpf(-280.0, 280.0, t)
		var aim := far + side * lerpf(-640.0, 640.0, t) - pos
		_march_enemy(pos, aim, 0.0, 0.0, 0.0, 3.05)


func _spawn_snake(count: int) -> void:
	var dir := _sweep_dir()
	var side := Vector2(-dir.y, dir.x)
	var origin := _entry_point(dir)
	var amp := 96.0
	var freq := 0.016
	var spacing := 28.0
	for i in count:
		var phase := -float(i) * spacing * freq
		var pos := origin - dir * float(i) * spacing + side * sin(phase) * amp
		_march_enemy(pos, dir, amp, freq, phase, 2.35)


func _march_enemy(pos: Vector2, dir: Vector2, weave: float, freq: float, phase: float, speed_mul: float) -> void:
	var enemy := _spawn_formed(pos, "walker")
	if enemy != null and enemy.has_method("begin_march"):
		enemy.begin_march(dir, weave, freq, phase, speed_mul)


func _ring_radius(view_mul: float) -> float:
	var half := _view_half_extents()
	var radius := minf(half.x, half.y) * view_mul
	if WorldWrap.is_boxed():
		var inner := WorldWrap.grid_bounds().grow(-WorldWrap.box_pad())
		radius = minf(radius, minf(inner.size.x, inner.size.y) * 0.48)
	return maxf(180.0, radius)


func _entry_point(dir: Vector2) -> Vector2:
	var half := _view_half_extents()
	var along := absf(dir.x) * half.x + absf(dir.y) * half.y
	return player.global_position - dir * (along + spawn_margin + 56.0)


func _sweep_dir() -> Vector2:
	if not WorldWrap.open_x():
		return Vector2.DOWN if randf() < 0.5 else Vector2.UP
	if not WorldWrap.open_y():
		return Vector2.RIGHT if randf() < 0.5 else Vector2.LEFT
	var dirs: Array[Vector2] = [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]
	return dirs[randi() % dirs.size()]


func _spawn_formed(pos: Vector2, archetype: String, rank: String = "normal") -> Node2D:
	if enemy_scene == null or player == null:
		return null
	var enemy: Node2D = reserve.pop_back() if not reserve.is_empty() else enemy_scene.instantiate()
	enemy.global_position = pos
	_entities_root().add_child(enemy)
	enemy.set("y_sort_origin", 12.0)
	if enemy.has_method("setup"):
		var difficulty := _difficulty()
		enemy.spawner = self
		enemy.setup(player, difficulty, rank, archetype)
		if Loadout.is_normal_run() and archetype != "straggler":
			enemy.max_hp *= _health_scale() / difficulty
			enemy.hp = enemy.max_hp
	return enemy


func _clamp_pattern_pos(pos: Vector2) -> Vector2:
	var origin := player.global_position
	var point := pos
	if WorldWrap.is_boxed():
		point = WorldWrap.clamp_box(pos, WorldWrap.box_pad())
	elif not WorldWrap.open_x() or not WorldWrap.open_y():
		point = WorldWrap.clamp_closed(pos, WorldWrap.room_of(origin), WorldWrap.box_pad())
	else:
		return pos
	if point.distance_to(origin) >= 165.0:
		return point
	# 경계에서 소환 지점이 플레이어와 겹치면 긴 축을 따라 안쪽으로 옮긴다.
	if WorldWrap.layout == "oval":
		var inward := -origin.normalized() if not origin.is_zero_approx() else Vector2.RIGHT
		return WorldWrap.clamp_box(origin + inward.rotated(randf_range(-0.65, 0.65)) * 380.0, WorldWrap.box_pad())
	var side := 1.0 if randf() < 0.5 else -1.0
	if WorldWrap.is_boxed():
		side = -1.0 if origin.x > 0.0 else 1.0
		point.x = origin.x + side * 380.0
		return WorldWrap.clamp_box(point, WorldWrap.box_pad())
	if WorldWrap.open_x():
		point.x = origin.x + side * 380.0
	else:
		point.y = origin.y + side * 380.0
	return point


func _entities_root() -> Node:
	var root := get_parent()
	if root == null:
		return self
	var entities := root.get_node_or_null("Entities")
	return entities if entities != null else root


func _pick_archetype(rank: String) -> String:
	if rank != "normal":
		return "bruiser"
	if Game.storm and randf() < 0.65:
		return ["runner", "bomber"].pick_random()
	var t := Game.progression_time()
	return WorldWrap.archetype_at(t, WorldWrap.pressure_at(t), randf())


func _spawn_pos_outside_view() -> Vector2:
	var half := _view_half_extents()
	var outer := half + Vector2(spawn_margin, spawn_margin)
	var local := Vector2.ZERO
	var open_x := WorldWrap.open_x()
	var open_y := WorldWrap.open_y()
	if open_x and not open_y:
		local = Vector2(outer.x if randf() < 0.5 else -outer.x, randf_range(-half.y * 0.7, half.y * 0.7))
	elif open_y and not open_x:
		local = Vector2(randf_range(-half.x * 0.7, half.x * 0.7), outer.y if randf() < 0.5 else -outer.y)
	else:
		var side := randi() % 4
		match side:
			0:
				local = Vector2(randf_range(-outer.x, outer.x), -outer.y)
			1:
				local = Vector2(randf_range(-outer.x, outer.x), outer.y)
			2:
				local = Vector2(-outer.x, randf_range(-outer.y, outer.y))
			_:
				local = Vector2(outer.x, randf_range(-outer.y, outer.y))
	var pos := player.global_position + local
	return _clamp_pattern_pos(pos)


func _view_half_extents() -> Vector2:
	var rect := get_viewport().get_visible_rect()
	return rect.size * 0.5


func _exit_tree() -> void:
	for unit in reserve:
		unit.free()
	reserve.clear()
