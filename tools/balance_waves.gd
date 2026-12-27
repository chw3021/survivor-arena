extends SceneTree
## Export the normal-run field supply curve. Use --headless --fixed-fps 60
## with APPDATA or XDG_DATA_HOME under .godot/ui-preview/.

const SECONDS := 30
const FPS := 60
const RNG_SEED := 1701
const Pace := preload("res://scripts/battle_pace.gd")
const OUTPUT := "res://.godot/balance-waves.json"


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	call_deferred("run")


func run() -> void:
	var game = root.get_node("Game")
	var loadout = root.get_node("Loadout")
	loadout.options.autosave = false
	loadout.options.low = true
	loadout.stage = "oval"
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game.reset()
	# Load only after autoloads are available to the game scripts.
	var probe = load("res://tools/wave_probe.gd").new()
	current_scene.add_child(probe)
	seed(RNG_SEED)
	var data := {
		"seconds": SECONDS, "samples": probe.SAMPLES, "seed": RNG_SEED,
		"duration": game.final_time(), "midBossCount": game.MID_BOSS_COUNT,
		"spawnMul": loadout.spawn_mul, "baseXpMul": loadout.xp_mul, "xpMul": pickup_scale(),
		"costs": [], "drops": [], "modes": [],
		"pace": {
			"SECONDS": Pace.SECONDS, "BASE_SPAWN": Pace.BASE_SPAWN,
			"ARRIVALS": Pace.ARRIVALS, "HEALTH": Pace.HEALTH, "MID_HP": Pace.MID_HP,
			"GUARDIAN_HP": Pace.GUARDIAN_HP, "FINAL_HP": Pace.FINAL_HP,
		},
	}
	probe.read_rules(current_scene, data.costs, data.drops)
	assert(data.costs[0] == current_scene.player.xp_to_next)
	for trial in ["", loadout.ASCENSIONS.back()]:
		loadout.trial = trial
		assert(game.final_time() == data.duration and pickup_scale() == data.xpMul)
		var mode := {
			"id": "normal" if trial == "" else "ascended",
			"name": "일반" if trial == "" else "심연 1~10",
			"rows": [], "finals": [],
		}
		record_waves(mode, game, probe)
		estimate_growth(mode.rows, data)
		data.modes.append(mode)
	validate_modes(data, game)
	var out := FileAccess.open(OUTPUT, FileAccess.WRITE)
	out.store_string(JSON.stringify(data))
	out.close()
	print("Exported ", OUTPUT)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	quit(0)


# Shortened runs may apply a progression multiplier in addition to Loadout.xp_mul.
func pickup_scale() -> float:
	var p = current_scene.player.get_script().new()
	p.add_xp_scaled(1)
	var scale: float = p.xp + p._xp_fraction
	p.free()
	return scale


func record_waves(mode: Dictionary, game, probe) -> void:
	game.reset()
	seed(RNG_SEED)
	probe.setup(current_scene.player)
	var end := int(game.final_time())
	for t in range(0, end, SECONDS):
		mode.rows.append({
			"start": t, "normal": 0.0, "elite": 0, "hp": 0.0,
			"boss": 0, "bossHp": 0, "bossName": "",
		})
	for frame in range(1, end * FPS):
		game.elapsed = frame / float(FPS)
		probe.row = mode.rows[frame / (FPS * SECONDS)]
		probe._process(1.0 / FPS)
		# Expedition changes storm state after EnemySpawner in the scene tree.
		game.storm = fmod(game.elapsed, 240.0) >= 215.0
	# Let the boss scheduler choose the encounter. Longer schedules cycle
	# through the available kinds, while the last kind is final-only.
	var battle = current_scene.field.battle
	battle.next_index = 0
	for i in game.MID_BOSS_COUNT:
		game.elapsed = game.next_boss_time(i)
		var row: Dictionary = mode.rows[int(game.elapsed / SECONDS)]
		battle._process(0.0)
		var boss := take_boss(battle)
		row.boss = 1
		row.bossName = boss.name
		row.bossHp = boss.hp
		row.hp += boss.hp
	game.elapsed = game.final_time()
	game.boss_phase = true
	var pos := Vector2(0, -235)
	current_scene.field.begin_final(pos)
	if mode.id == "ascended":
		mode.guardian = take_boss(battle)
		# Compare both final bosses at the same time, independent of kill speed.
		battle.begin(battle.NAMES.size() - 1, pos)
	mode.finals.append(take_boss(battle))


func take_boss(battle) -> Dictionary:
	var result := {"name": battle.boss.cultist_title, "hp": battle.boss.max_hp}
	battle.boss.free()
	battle.boss = null
	battle.index = -1
	return result


# Full collection reference for the UI. Fractional XP carries across levels.
# Split each interval at tier changes assuming uniform kills within it.
func estimate_growth(rows: Array, data: Dictionary) -> void:
	var level := 1
	var progress := 0.0
	var total := 0.0
	for row in rows:
		row.count = row.normal + row.elite + row.boss
		row.dps = row.hp / SECONDS
		assert(row.count > 0 and row.dps > 0)
		row.xp = 0.0
		var remaining := 1.0
		while remaining > 0:
			var drop: Dictionary = data.drops[level - 1]
			var rate: float = (
				row.normal * drop.normal + row.elite * drop.elite + row.boss * drop.boss
			) * data.xpMul
			assert(rate > 0)
			var need: float = data.costs[level - 1] - progress
			var gain := minf(rate * remaining, need)
			row.xp += gain
			if gain < need:
				progress += gain
				break
			remaining -= gain / rate
			progress = 0.0
			level += 1
		row.level = level
		total += row.xp
	print("Full collection ", total, " XP, level ", level)


func validate_modes(data: Dictionary, game) -> void:
	var normal: Array = data.modes[0].rows
	var ascended: Array = data.modes[1].rows
	var extra := 0
	var bosses := 0
	for i in normal.size():
		var row: Dictionary = normal[i]
		assert(row.normal == ascended[i].normal)
		assert(row.bossHp == ascended[i].bossHp and row.hp > row.bossHp)
		extra += int(ascended[i].elite - row.elite)
		bosses += int(row.boss)
	assert(bosses == game.MID_BOSS_COUNT)
	assert(extra == ceili(game.final_time() / current_scene.spawner.PATTERN_INTERVAL) - 1)
