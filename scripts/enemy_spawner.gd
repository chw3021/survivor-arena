extends Node2D

## Vampire Survivors-style timed waves: old enemies stay, next wave stacks on top.
## Spawns just outside the camera view around the player.

@export var enemy_scene: PackedScene
@export var max_enemies: int = 80
@export var wave_duration: float = 25.0
@export var spawn_margin: float = 48.0
@export var base_spawn_interval: float = 1.25
@export var min_spawn_interval: float = 0.28

var player: Node2D
var _spawn_timer: float = 0.0
var _wave_timer: float = 0.0
var _wave: int = 1
var _spawn_count: int = 0
var _elite_every: int = 10


func setup(p: Node2D) -> void:
	player = p
	_wave = 1
	_wave_timer = wave_duration
	_spawn_timer = 0.35
	_spawn_count = 0
	Game.set_wave(_wave)


func _process(delta: float) -> void:
	if player == null or not is_instance_valid(player):
		return
	if not Game.running or Game.screen_lock:
		return
	if Game.boss_phase:
		return
	if not ("alive" in player) or not player.alive:
		return

	_wave_timer -= delta
	if _wave_timer <= 0.0:
		_advance_wave()

	_spawn_timer -= delta
	if _spawn_timer > 0.0:
		return

	_spawn_timer = _current_interval()
	_spawn_batch(_batch_size())


func _advance_wave() -> void:
	_wave += 1
	_wave_timer = wave_duration
	Game.set_wave(_wave)
	_spawn_batch(_batch_size() + 2)
	_spawn_timer = _current_interval() * 0.55


func clear_all_enemies() -> void:
	for node in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(node):
			node.queue_free()


func spawn_boss_at(pos: Vector2) -> Node2D:
	if enemy_scene == null or player == null:
		return null
	var enemy := enemy_scene.instantiate() as Node2D
	enemy.global_position = pos
	_entities_root().add_child(enemy)
	enemy.set("y_sort_origin", 12.0)
	if enemy.has_method("setup"):
		var difficulty := (1.0 + float(_wave - 1) * 0.18 + Game.elapsed / 50.0) * Loadout.difficulty_mult()
		enemy.setup(player, difficulty, -1, "boss")
	return enemy


func _current_interval() -> float:
	var by_wave := base_spawn_interval - float(_wave - 1) * 0.08
	var by_time := Game.elapsed * 0.012
	return maxf(min_spawn_interval, by_wave - by_time)


func _batch_size() -> int:
	return mini(6, 1 + (_wave - 1) / 2 + (1 if _wave >= 3 else 0))


func _spawn_batch(count: int) -> void:
	var live := get_tree().get_nodes_in_group("enemies").size()
	var room := max_enemies - live
	if room <= 0:
		return
	for _i in mini(count, room):
		_spawn_count += 1
		var rank := "normal"
		if _spawn_count % _elite_every == 0:
			rank = "elite"
		_spawn_one(rank)


func _spawn_one(rank: String = "normal") -> void:
	if enemy_scene == null:
		return
	var enemy := enemy_scene.instantiate() as Node2D
	enemy.global_position = _spawn_pos_outside_view()
	_entities_root().add_child(enemy)
	enemy.set("y_sort_origin", 12.0)
	if enemy.has_method("setup"):
		var difficulty := (1.0 + float(_wave - 1) * 0.18 + Game.elapsed / 50.0) * Loadout.difficulty_mult()
		var archetype := _pick_archetype(rank)
		enemy.setup(player, difficulty, -1, rank, archetype)


func _entities_root() -> Node:
	var root := get_parent()
	if root == null:
		return self
	var entities := root.get_node_or_null("Entities")
	return entities if entities != null else root


func _pick_archetype(rank: String) -> String:
	if rank != "normal":
		return "bruiser"
	# wave가 오를수록 폭격/브루저 비중 증가
	var r := randf()
	var bomber_w := 0.0 if _wave < 2 else clampf(0.08 + float(_wave - 2) * 0.025, 0.08, 0.10)
	var bruiser_w := clampf(0.28 + float(_wave - 1) * 0.02, 0.28, 0.42)
	if r < bomber_w:
		return "bomber"
	if r < bomber_w + bruiser_w:
		return "bruiser"
	return "runner"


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
	if not open_x or not open_y:
		pos = WorldWrap.clamp_closed(pos, WorldWrap.room_of(player.global_position), 48.0)
	return pos


func _view_half_extents() -> Vector2:
	var rect := get_viewport().get_visible_rect()
	return rect.size * 0.5
