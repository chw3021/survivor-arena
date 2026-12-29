extends SceneTree
## 고정 60fps. 실제 스폰과 조준, 경고·피격, 이어하기를 격리된 저장 경로에서 확인한다.
var game
var p
var spawner
var battle


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		push_error("Use isolated APPDATA under .godot/ui-preview")
		quit(2)
		return
	create_timer(55.0, true, false, true).timeout.connect(_timeout)
	call_deferred("_run")


func _timeout() -> void:
	push_error("Enemy attack checks timed out")
	quit(1)


func _frames(n: int) -> void:
	for i in n:
		await physics_frame


func _spawn(kind: String, at: Vector2):
	var e = spawner._spawn_formed(at, kind)
	assert(e.archetype == kind)
	e._dash_cd = 0.0
	e._fire_cd = 0.0
	e._pull_cd = 0.0
	return e


func _reset() -> void:
	spawner.clear_all_enemies()
	await _frames(2)
	assert(get_nodes_in_group("enemy_flights").is_empty())
	p.position = Vector2.ZERO
	p.hp = 100.0
	p.invincible_left = 0.0
	p.shield_left = 0.0


func _run() -> void:
	game = root.get_node("Game")
	var loadout = root.get_node("Loadout")
	loadout.options.guide = false
	loadout.options.autosave = false
	loadout.options.motion = true
	loadout.options.low = true
	loadout.stage = "oval"
	loadout.indoor_structures = false
	loadout.trial = ""
	seed(22018)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	spawner = current_scene.spawner
	spawner.set_process(false)
	p = current_scene.player
	battle = current_scene.field.battle
	await _frames(5)
	current_scene.hud._select_card(0)
	await _frames(5)
	assert(p.choosing_passive and p.lab.growth.grade == 0)
	current_scene.hud._select_card(0)
	await _frames(5)
	p.set_physics_process(false)
	p.god_mode = false
	assert(game.running)
	if DisplayServer.get_name() != "headless" and "--capture" in OS.get_cmdline_user_args():
		await _capture()
		quit(0)
		return
	_test_mix()
	await _test_shot()
	await _test_charge()
	await _test_shell()
	await _test_explosion()
	await _test_restore()
	await _test_density()
	await _test_boss()
	print("ENEMY ATTACKS PASS")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	quit(0)


func _capture() -> void:
	await _reset()
	current_scene.camera.reset_smoothing()
	_spawn("shooter", Vector2(-250,-40))
	_spawn("bomber", Vector2(265,-70))
	_spawn("runner", Vector2(-110,130))
	var blast = _spawn("kamikaze", Vector2(50,40))
	blast._prepare("explode", Vector2.ZERO, 0.9, 88, 18)
	blast.position = Vector2(180,120)
	_spawn("puller", Vector2(-275,155))
	await _frames(23)
	await _snap("prepare")
	await _frames(22)
	await _snap("release")
	await _reset()
	battle.begin(2, Vector2(240,-60))
	battle.pattern("fan")
	await _frames(30)
	await _snap("fan")


func _snap(label: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("res://.godot/ui-preview/enemy-" + label + ".png")


func _test_mix() -> void:
	var found := {}
	for i in 1000:
		found[spawner._pick_archetype("normal")] = true
	assert(found.has("walker") and found.has("shooter") and not found.has("kamikaze"))
	assert(WorldWrap.archetype_at(269.99, 1.0, 0.14) != "kamikaze")
	assert(WorldWrap.archetype_at(270.0, 1.0, 0.14) == "kamikaze")
	print("PASS ranged basic wave, delayed self-destruct spawn")


func _test_shot() -> void:
	await _reset()
	var e = _spawn("shooter", Vector2(-200,0))
	await _frames(12)
	assert(e._attack.kind == "shot" and e.velocity == Vector2.ZERO)
	assert(e.has_meta("art") and e.get_meta("art").has_meta("rest"))
	assert(e._attack.path == Vector2(480,0) and p.hp == 100)
	var charged = e._attack.charge
	game.running = false
	await _frames(50)
	assert(e._attack.charge == charged and get_nodes_in_group("enemy_flights").is_empty())
	game.running = true
	p.position.y = 70
	await _frames(33)
	assert(e._attack == null and not e.get_meta("art").has_meta("rest"))
	var shot = get_first_node_in_group("enemy_flights")
	assert(shot and shot.kind == "shot" and shot.path == Vector2(480,0))
	var distance = shot.flight
	game.screen_lock = true
	await _frames(10)
	assert(shot.flight == distance)
	game.screen_lock = false
	await _frames(105)
	assert(p.hp == 100 and get_nodes_in_group("enemy_flights").is_empty())
	await _reset()
	e = _spawn("shooter", Vector2(-200,0))
	await _frames(44)
	e.queue_free()
	await _frames(45)
	assert(p.hp == 92 and get_nodes_in_group("enemy_flights").is_empty())
	print("PASS stationary windup, locked trajectory, pause, one bullet hit after shooter leaves")


func _test_charge() -> void:
	await _reset()
	var e = _spawn("runner", Vector2(-120,0))
	await _frames(15)
	assert(e._attack.kind == "dash" and e.position == Vector2(-120,0))
	var endpoint = e.position + e._attack.path
	p.position.y = 65
	await _frames(23)
	assert(e.position.x > -120 and e.position.y == 0 and e._dash_left > 0)
	while e._dash_left > 0:
		await physics_frame
	assert(e.position.distance_to(endpoint) < 0.2)
	await _reset()
	e = _spawn("puller", Vector2(100,0))
	await _frames(9)
	assert(e._attack.kind == "pull" and e._attack.radius == 108)
	e.apply_stun(1)
	await _frames(40)
	assert(e._attack == null and not e.get_meta("art").has_meta("rest") and p.hp == 100)
	print("PASS fixed dash path and stun interrupts a pull")


func _test_shell() -> void:
	await _reset()
	var e = _spawn("bomber", Vector2(230,0))
	await _frames(18)
	assert(e._attack.kind == "shell" and e._attack.radius == e._bomb_radius)
	var landing: Vector2 = e._attack.path + e.global_position
	var damage: float = e._bomb_damage
	e.position.y += 30.0
	p.position.y = -100.0
	await _frames(20)
	var shell = get_first_node_in_group("enemy_flights")
	assert(shell and shell.kind == "shell" and shell.global_position + shell.path == landing)
	assert(shell._point(1) == shell.path and shell._point(0.5).y < shell.path.y * 0.5)
	e.queue_free()
	game.running = false
	var age = shell.flight
	await _frames(54)
	assert(shell.flight == age and p.hp == 100)
	game.running = true
	p.position = landing + Vector2.RIGHT * (shell.radius - 1)
	await _frames(53)
	assert(is_equal_approx(p.hp, 100.0 - damage))
	await _reset()
	e = _spawn("bomber", Vector2(230,0))
	await _frames(15)
	p.position = e.global_position + e._attack.path + Vector2.RIGHT * (e._bomb_radius + 1)
	await _frames(80)
	assert(p.hp == 100)
	print("PASS mortar launch, fixed landing, paused flight and exact damage radius")


func _test_explosion() -> void:
	await _reset()
	var kills = game.kills
	var e = _spawn("kamikaze", Vector2(-45,0))
	await _frames(30)
	assert(e._attack.kind == "explode" and e.position == Vector2(-45,0))
	assert(p.hp == 100 and e._attack.radius == 88.0)
	await _frames(29)
	assert(not is_instance_valid(e) and p.hp == 82 and game.kills == kills)
	await _reset()
	e = _spawn("kamikaze", Vector2(-45,0))
	await _frames(27)
	p.position.x = 44
	await _frames(33)
	assert(p.hp == 100 and not is_instance_valid(e))
	await _reset()
	e = _spawn("kamikaze", Vector2(-45,0))
	await _frames(26)
	e.take_damage(99999)
	await _frames(34)
	assert(p.hp == 100 and game.kills == kills + 1)
	print("PASS timed explosion, escape margin, interrupt by kill, no self-destruct credit")


func _test_restore() -> void:
	await _reset()
	_spawn("shooter", Vector2(195,0))
	await _frames(42)
	var charging = _spawn("bomber", Vector2(0,-205))
	await _frames(8)
	game.running = false
	var charge = charging._attack.charge
	var flight = get_first_node_in_group("enemy_flights").flight
	assert(game.book.suspend(current_scene))
	var saved = game.book.read_data(game.book.SLOT)
	assert(game.book.valid_slot(saved) and saved.field.flights.size() == 1)
	spawner.clear_all_enemies()
	await _frames(2)
	current_scene.field.restore(saved.field)
	await _frames(2)
	var restored = get_first_node_in_group("enemy_flights")
	assert(restored and restored.flight == flight)
	assert(get_node_count_in_group("enemy_cast_shot") == 1 and get_node_count_in_group("enemy_cast_shell") == 1)
	var enemy = get_nodes_in_group("enemies").filter(func(unit): return unit.archetype == "bomber").front()
	assert(enemy._attack.charge == charge)
	saved.field.flights[0].windup = 0
	assert(not game.book.valid_slot(saved))
	game.running = true
	await _frames(35)
	# 복원한 총탄은 이미 적중했고 시전 중이던 포탄만 날아가고 있다.
	assert(p.hp == 92 and get_nodes_in_group("enemy_flights").size() == 1)
	assert(get_first_node_in_group("enemy_flights").kind == "shell")
	print("PASS save and restore mid-cast and in flight, reject invalid timers")


func _test_density() -> void:
	await _reset()
	p.god_mode = true
	var queued = []
	for i in 12:
		var at := Vector2.from_angle(TAU * i / 12) * 210
		var gun = _spawn("shooter", at)
		var mortar = _spawn("bomber", -at)
		if i >= 5:
			queued.append(gun)
			queued.append(mortar)
	await _frames(7)
	assert(get_node_count_in_group("enemy_cast_shot") == 5 and get_node_count_in_group("enemy_cast_shell") == 3)
	var next_wave := false
	for frame in 115:
		await physics_frame
		var active := {"shot":0,"shell":0}
		for unit in get_nodes_in_group("enemies"):
			if unit._attack:
				active[unit._attack.kind] += 1
				if unit in queued:
					next_wave = true
		for flight in get_nodes_in_group("enemy_flights"):
			active[flight.kind] += 1
		assert(active.shot <= 5 and active.shell <= 3)
		assert(active.shot == get_node_count_in_group("enemy_cast_shot"))
		assert(active.shell == get_node_count_in_group("enemy_cast_shell"))
	assert(next_wave)
	print("PASS 24 ranged enemies, active casts plus projectiles capped at 5 shots and 3 mortars, waiting enemies retry")


func _test_boss() -> void:
	await _reset()
	p.god_mode = true
	battle.begin(2, Vector2(240,-60))
	battle.pattern("fan")
	await _frames(12)
	assert(battle.boss.commanding and battle.hazards.size() == 9)
	assert(battle.boss.get_meta("art").has_meta("rest"))
	for h in battle.hazards:
		assert(h.t > 0 and is_equal_approx(h.v.length(), 225))
	await _frames(49)
	assert(not battle.boss.commanding and battle.hazards.front().t < 0)
	battle.hazards.clear()
	battle.pattern("rush")
	var at = battle.boss.global_position
	await _frames(26)
	assert(battle.boss.global_position == at and battle.boss.commanding)
	assert(battle.boss.get_meta("art").has_meta("rest"))
	await _frames(53)
	assert(battle.boss.global_position == battle.finish and not battle.boss.commanding)
	assert(not battle.boss.get_meta("art").has_meta("rest"))
	print("PASS boss fan and dash windups")
