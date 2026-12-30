extends "res://scripts/enemy_spawner.gd"
## Run by balance_waves.gd after the autoloads are available. Use the normal
## timers, rank counters, patterns and enemy profiles. Count arrivals in place
## of adding enemies, i.e. sufficient damage to never reach the population cap.

const SAMPLES := 64
var row: Dictionary
var unit_hp := {}
var weight := 1.0


# Collect XP directly from the normal loot function.
class EnemyProbe extends "res://scripts/enemy.gd":
	var reward := 0

	func _spawn_pickup(_parent: Node, kind: String, amount: int, _tier: int = 0) -> void:
		if kind == "xp":
			reward += amount

	func expected_reward(enemy_rank: String) -> float:
		rank = enemy_rank
		# Elite bonus XP uses a uniform integer range. Recover its midpoint
		# from the endpoints and check it against the sampled mean.
		var n := 1024 if rank == "elite" else 1
		var smallest := 100000
		var largest := 0
		var total := 0
		for i in n:
			reward = 0
			_drop_loot()
			smallest = mini(smallest, reward)
			largest = maxi(largest, reward)
			total += reward
		var midpoint := (smallest + largest) / 2.0
		assert(absf(total / float(n) - midpoint) < 0.5)
		return midpoint


func read_rules(world, costs: Array, drops: Array) -> void:
	# Go through the actual spawner so it supplies the right setup parameters.
	# Verify the linear HP scaling before using unit HP in the sampled runs.
	for t in [0.0, Game.final_time() * 0.5]:
		Game.elapsed = t
		var scale: float = world.spawner._health_scale()
		for key in EnemyProbe.profiles:
			var rank := str(key) if key in ["elite", "boss"] else "normal"
			var actor = world.spawner._spawn_formed(Vector2.ZERO, key, rank)
			if t == 0.0:
				unit_hp[key] = actor.max_hp / scale
			else:
				assert(is_equal_approx(actor.max_hp, unit_hp[key] * scale))
			actor.free()
	# 세 사수 변형은 사격 신도의 체력 계수를 공유한다.
	for variant in ["sniper", "skirmisher", "suppressor"]:
		unit_hp[variant] = unit_hp.shooter
	Game.elapsed = 0.0
	var enemy := EnemyProbe.new()
	enemy.target = world.player
	# _drop_loot needs a parent but no SceneTree. Avoid rendering the probe.
	var holder := Node.new()
	holder.add_child(enemy)
	for level in range(1, 129):
		world.player.level = level
		costs.append(WorldWrap.xp_required(level, Loadout.is_normal_run()))
		drops.append({
			"normal": enemy.expected_reward("normal"),
			"elite": enemy.expected_reward("elite"),
			"boss": enemy.expected_reward("boss"),
		})
	world.player.level = 1
	holder.free()


# Only the randomly chosen archetype and the special formation vary between
# replays. Sample those choices independently, sharing the 60 Hz timer trace.
func _spawn_one(rank: String = "normal") -> void:
	if rank != "normal":
		_spawn_formed(Vector2.ZERO, _pick_archetype(rank), rank)
		return
	var total := 0.0
	for i in SAMPLES:
		total += unit_hp[_pick_archetype(rank)]
	row.normal += 1
	row.hp += total / SAMPLES * _health_scale()


func _try_spawn_pattern() -> bool:
	weight = 1.0 / SAMPLES
	for i in SAMPLES:
		super._try_spawn_pattern()
	weight = 1.0
	return true


func _spawn_pos_outside_view() -> Vector2:
	return Vector2.ZERO


func _spawn_formed(_pos: Vector2, archetype: String, rank: String = "normal") -> Node2D:
	var key := archetype if rank == "normal" else rank
	row[rank] += weight
	row.hp += weight * unit_hp[key] * _health_scale()
	return null
