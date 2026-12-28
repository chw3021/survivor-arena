extends SceneTree
## 고정 표적 전투. 실제 적의 생명력·투사체·사망·처치 이벤트를 사용한다.
const STEP := 1.0 / 60.0
const Pace := preload("res://scripts/battle_pace.gd")
const OFFSETS := [
	Vector2(92, 0), Vector2(135, 0), Vector2(108, 32), Vector2(108, -32),
	Vector2(158, 24), Vector2(65, -30), Vector2(-115, 0), Vector2(0, 136)
]
var player_scene: PackedScene
var enemy_scene: PackedScene
var target_script: Script
var game


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	call_deferred("run")


func run() -> void:
	var args := OS.get_cmdline_user_args()
	player_scene = load("res://scenes/player.tscn")
	enemy_scene = load("res://scenes/enemy.tscn")
	target_script = load("res://tools/synergy_target.gd")
	if not target_script or not target_script.can_instantiate():
		quit(2)
		return
	game = root.get_node("Game")
	game.set_process(false)
	var loadout = root.get_node("Loadout")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.autosave = false
	loadout.options.low = true
	loadout.options.motion = false
	loadout.options.flash = false
	loadout.numbers = 0
	root.get_node("Sfx").volume_master = 0
	assert(Engine.physics_ticks_per_second == 60)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(492,300)
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var tasks: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var file := FileAccess.open(args[1], FileAccess.WRITE)
	for job in tasks:
		var row: Dictionary = await measure(job)
		job.merge(row)
		file.store_line(JSON.stringify(job))
		file.flush()
	file.close()
	quit()


func equip(p, wid: String, count: int) -> void:
	p._equip_run_weapon(wid)
	assert(p.weapon_id == wid)
	for i in count:
		var band: String = AugmentCatalog.BANDS[i / 4]
		if i % 4 == 0:
			var pool := AugmentCatalog._filter_augments(wid, band, p.augments)
			for card in AugmentCatalog.CHOICES:
				if card.id in pool and not card.has("unlock"):
					p._grant_offer_card(card.id)
					break
		else:
			p._grant_offer_card(AugmentCatalog.wstat_id(wid, ["stat_damage","stat_aspeed","stat_reload"][i % 4 - 1]))
	assert(p.weapon_upgrade_count(wid) == count, wid)
	p.magazine_count = 0
	p._reset_ammo()
	p._save_active_weapon_bag()


func spawn_target(p, at: Vector2, boss: bool, block: int, index: int):
	var e = enemy_scene.instantiate()
	e.set_script(target_script)
	e.target = p
	e.rank = "boss" if boss else "normal"
	if boss:
		e.max_hp = float(Pace.MID_HP[mini(block / 2, Pace.MID_HP.size() - 1)])
	else:
		e.archetype = ["walker", "bruiser", "walker", "puller", "runner", "walker", "walker", "walker"][index]
		e.max_hp = 30.0 * Pace.HEALTH[block] * float(e.profiles[e.archetype].hp)
	e.position = at
	current_scene.add_child(e)
	e.set_physics_process(false)
	return e


func measure(job: Dictionary) -> Dictionary:
	game.reset()
	seed(int(job.seed))
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var p = player_scene.instantiate()
	if not p.has_method("_equip_run_weapon"):
		p.free()
		quit(2)
		return {}
	if job.control:
		p.synergy = load("res://tools/synergy_off.gd").new(p)
	scene.add_child(p)
	p.set_physics_process(false)
	p.god_mode = true
	p.get_node("Camera2D").enabled = false
	var origin: Vector2 = p.get_global_mouse_position() - OFFSETS[0]
	p.position = origin
	p.level = int(job.level)
	equip(p, job.b, int(job.picks))
	equip(p, job.a, int(job.picks))
	p._pending_levels.clear()
	p._offer_kinds.clear()
	p._pending_passive_picks = 0
	var count := int(job.targets)
	var targets := []
	targets.resize(count)
	var block := int(job.block)
	var swaps := 0
	var dashes := 0
	var max_stacks := 0
	var active_frames := 0
	var frames := int(job.seconds) * 60
	var swap_frames := int(job.swap) * 60
	await physics_frame
	assert(p._wants_fire() and p.get_aim_dir().dot(Vector2.RIGHT) > 0.999)
	seed(int(job.seed))
	for frame in frames:
		game.elapsed = frame * STEP
		for i in count:
			var at: Vector2 = origin + OFFSETS[i]
			var t = targets[i]
			if not is_instance_valid(t) or t.hp <= 0:
				targets[i] = spawn_target(p, at, count == 1, block, i)
			else:
				t.position = at
				t.vuln_left = maxf(0, t.vuln_left - STEP)
		if swap_frames > 0 and frame > 0 and frame % swap_frames == 0:
			p._try_switch_weapon()
			swaps += 1
		# 3초마다 적진을 향해 대시하고 종료 후 사격 원점으로 복귀한다.
		if frame % 180 == 90:
			p._try_dash()
			dashes += 1
		if p.dash_left <= 0:
			p.position = origin
		p._physics_process(STEP)
		max_stacks = maxi(max_stacks, p.synergy.stacks)
		active_frames += int(p.synergy.active_left > 0)
		await physics_frame
	var damage := 0.0
	for amount in game.book.stats.damage.values():
		damage += amount
	assert(damage > 0, str(job))
	assert(p.synergy.key() == ("" if job.control else job.role), str(job))
	assert(job.control or p.synergy.grade() == int(job.picks) / 4)
	var result := {
		"dps":snappedf(damage / job.seconds, 0.01), "activations":p.synergy.activations,
		"swaps":swaps, "dashes":dashes, "kills":game.kills, "max_stacks":max_stacks,
		"direct":snappedf(game.book.stats.damage.get("synergy", 0.0) / job.seconds, 0.01),
		"uptime":snappedf(float(active_frames) / frames, 0.001)
	}
	if job.control:
		assert(result.activations == 0 and result.direct == 0 and max_stacks == 0, str(job))
	scene.queue_free()
	await process_frame
	return result
