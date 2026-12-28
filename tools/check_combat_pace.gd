extends SceneTree
## Isolated, fixed-60-FPS benchmark. Optional arguments after -- are four
## comma-separated levels, minute (0 = all), avoid or orbit, optional focus
## for priority fire on bosses and shield altars instead of nearby threats.
## The player can take damage but is healed for the test. This measures pressure,
## not survival probability. Separate windows start without an enemy backlog.
const FPS := 60
const RUN_SEED := 1701
const MINUTES := [1, 5, 9, 10]
const KIT := ["assault_rifle", "auto_turret", "tesla_coil", "bomb_support", "combat_drone"]
const BENCH = preload("res://tools/measure_balance.gd")
var avoid := true
var focus := false
var paths := []
var game
var loadout


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	call_deferred("run")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var levels := (args[0] if args.size() else "8,33,56,60").split(",")
	focus = args.size() > 3 and args[3] == "focus"
	avoid = args.size() < 3 or args[2] != "orbit"
	assert(levels.size() == MINUTES.size() and Engine.physics_ticks_per_second == FPS)
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.autosave = false
	loadout.options.low = true
	loadout.options.motion = false
	loadout.options.flash = false
	loadout.numbers = 0
	loadout.shake = false
	loadout.stage = "oval"
	root.get_node("Sfx").volume_master = 0
	var benchmark = BENCH.new()
	for id in KIT:
		paths.append(benchmark.build_path(id, id != KIT[0]))
	benchmark.free()
	for i in MINUTES.size():
		if args.size() > 1 and int(args[1]) not in [0, MINUTES[i]]:
			continue
		for factor in [1.0, 0.6]:
			var level := maxi(1, roundi(int(levels[i]) * factor))
			var bench := await range_dps(level, MINUTES[i] == 10)
			var stats := await fight(level, MINUTES[i])
			stats.range_dps = snappedf(bench, 0.1)
			stats.realized_pct = snappedf(stats.dps * 100 / bench, 0.1)
			print("PACE ", JSON.stringify(stats))
			assert(stats.spawned >= stats.kills and stats.kills >= 0)
			assert(stats.dps > 0 and bench > 0 and stats.boss_max > 0)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	print("COMBAT PACE PASSED")
	quit(0)


# Same first non-unlock traits and evenly distributed cards as the web simulator.
func prepare(level: int, practice: bool):
	loadout.practice = KIT[0] if practice else ""
	seed(RUN_SEED)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	var p = current_scene.player
	current_scene.hud.process_mode = Node.PROCESS_MODE_DISABLED
	p.passive_choice_offered.disconnect(current_scene.hud._on_passive_choice_offered)
	p.passive_choice_offered.connect(func(_choices, _title): p._close_offer())
	p._pending_levels.clear()
	p._offer_kinds.clear()
	p._pending_passive_picks = 0
	p.choosing_passive = false
	game.running = true
	p.level = level
	p.xp_to_next = 100000000 # Keep equipment and drop tiers fixed for this window.
	for i in KIT.size():
		var id: String = KIT[i]
		var count := clampi(ceili(float(level - i) / KIT.size()), 0, 13)
		if count == 0:
			continue
		p._grant_offer_card("weapon:"+id if i==0 else id)
		var cards := count - 1
		for card in paths[i].slice(0, cards):
			p._grant_offer_card(card)
		var fills: Array = p.weapon_band_fills() if i == 0 else p.support_band_fills(id)
		assert(fills.reduce(func(total, n): return total + n, 0) == cards, id)
	seed(RUN_SEED)
	p.magazine_count = 0
	p._reset_ammo()
	current_scene.get_node("TouchControls").enabled = true
	return p


func total_damage() -> float:
	var total := 0.0
	for dmg in game.book.stats.damage.values():
		total += dmg
	return total


func range_dps(level: int, single: bool) -> float:
	var p = await prepare(level, true)
	var control = current_scene.get_node("TouchControls")
	control.aim_held = true
	control.aim_vector = Vector2.RIGHT
	current_scene.field.set_process(false)
	var targets: Array = current_scene.field.targets
	var count := 1 if single else BENCH.OFFSETS.size()
	for i in targets.size():
		var e = targets[i][0]
		if i >= count:
			e.remove_from_group("enemies")
			e.queue_free()
			continue
		e.position = p.position + BENCH.OFFSETS[i]
	var frames := 30 * FPS
	for frame in frames:
		game.elapsed = float(frame) / FPS
		for i in count:
			var e = targets[i][0]
			e.hp = e.max_hp * (1.0 - fmod(float(frame) / frames + i * 0.25, 1.0))
		await physics_frame
	return total_damage() / 30.0


# Fast-forward the real spawn timers and elite cadence, discarding early units.
func advance_clock(start: int) -> void:
	var s = current_scene.spawner
	var packed = s.enemy_scene
	s.enemy_scene = null
	for frame in range(1, start * FPS + 1):
		game.elapsed = float(frame) / FPS
		s._process(1.0 / FPS)
		game.storm = fmod(game.elapsed, 240.0) >= 215.0
	s.enemy_scene = packed
	current_scene.field.battle.next_index = start / 60


# Isolate the spawn stream from weapon-specific random calls in physics frames.
func wave_seed(t: float) -> void:
	seed(RUN_SEED + roundi(t * FPS))


# Re-evaluate ordinary stick movement ten times a second. Steer away from
# predicted contact, but do not dodge telegraphs, dash or manipulate position.
func steer(p, enemies: Array, preferred: Vector2) -> Vector2:
	var near: Array[Vector2] = []
	for e in enemies:
		var offset: Vector2 = e.position - p.position
		if offset.length_squared() < 140.0 * 140.0 and e.hp > 0:
			near.append(offset + e.velocity.limit_length(220.0) * 0.24)
	var forward: Vector2 = p.velocity.normalized()
	if near.is_empty() and preferred.dot(forward) > 0.5:
		return preferred
	var best := INF
	var direction := preferred
	for j in 12:
		var heading := preferred.rotated(j * TAU / 12)
		var step: Vector2 = heading * p.move_speed * 0.24
		# Avoid reversing every tick and standing still in delayed blasts.
		var risk := 1.0 - preferred.dot(heading) + 1.5 * (1.0 - forward.dot(heading))
		for at in near:
			var d := step.distance_squared_to(at)
			risk += 8.0 / (1.0 + d / 650.0)
		if risk < best:
			best = risk
			direction = heading
	return direction


func fight(level: int, minute: int) -> Dictionary:
	var p = await prepare(level, false)
	var final := minute == 10
	var start := minute * 60 - (0 if final else 10)
	var stats := {"focus":focus, "motion":"avoid" if avoid else "orbit", "minute":minute, "level":level, "spawned":0, "peak":0, "boss_max":0,
		"boss_left":0, "boss_seconds":-1.0, "hurt":{}}
	var control = current_scene.get_node("TouchControls")
	control.move_held = true
	p.stats_changed.connect(func():
		if p.hp < p.max_hp:
			var cause: String = game.book.stats.cause
			stats.hurt[cause] = snappedf(stats.hurt.get(cause, 0.0) + p.max_hp - p.hp, 0.1)
			p.hp = p.max_hp)
	current_scene.entities.child_entered_tree.connect(func(node):
		if node.scene_file_path == "res://scenes/enemy.tscn":
			stats.spawned += 1)
	advance_clock(start)
	game.time_changed.connect(wave_seed)
	var killed := func(enemy):
		if enemy.rank == "boss":
			stats.boss_seconds = snappedf(game.elapsed - minute * 60.0, 0.01)
			stats.boss_left = 0
	game.slain.connect(killed)
	# Exclude the 90 s formation on the exact right edge of the first window.
	for frame in (60 * FPS if final else 40 * FPS - 1):
		if game.cleared:
			break
		var waypoint := Vector2.from_angle(frame / 60.0 * 0.86) * 180.0
		var best := INF
		var enemies := get_nodes_in_group("enemies")
		if not avoid or frame % 6 == 0:
			var desired: Vector2 = p.position.direction_to(waypoint)
			control.move_vector = steer(p, enemies, desired) if avoid else desired
		stats.peak = maxi(stats.peak, enemies.size())
		control.aim_held = false
		for e in enemies:
			if e.hp <= 0 or e.is_queued_for_deletion():
				continue
			var delta: Vector2 = e.position - p.position
			if e.rank == "boss":
				stats.boss_max = roundi(e.max_hp)
				stats.boss_left = roundi(e.hp)
			if e.ward:
				continue
			var score := delta.length() * (0.35 if e.rank == "boss" else 1.0)
			if focus and (e.rank == "boss" or e.is_in_group("shrine_guard")):
				score = 0.0
			if score < best:
				best = score
				control.aim_vector = delta.normalized()
				control.aim_held = true
		await physics_frame
	game.slain.disconnect(killed)
	game.time_changed.disconnect(wave_seed)
	stats.duration = snappedf(game.elapsed - start, 0.01)
	stats.kills = game.kills
	stats.killed_pct = snappedf(100.0 * game.kills / maxi(1, stats.spawned), 0.1)
	stats.left = get_nodes_in_group("enemies").filter(func(e): return e.hp > 0 and not e.is_queued_for_deletion()).size()
	stats.escaped = stats.spawned - stats.kills - stats.left
	stats.peak = maxi(stats.peak, stats.left)
	stats.xp = p.xp
	stats.received = snappedf(game.book.stats.received, 0.1)
	stats.dps = snappedf(total_damage() / stats.duration, 0.1)
	return stats
