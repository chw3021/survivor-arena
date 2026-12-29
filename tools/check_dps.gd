extends SceneTree
## Single-target firing test. Run with --fixed-fps 60 in isolated user storage.

func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	call_deferred("run_benchmark")


func run_benchmark():
	var loadout = root.get_node("Loadout")
	var game = root.get_node("Game")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.low = true
	await check_neutral_damage(loadout, game)
	var duration := 10
	if "--soak" in OS.get_cmdline_user_args():
		duration = 210
	var file := FileAccess.open("res://.godot/soak.csv" if duration>10 else "res://.godot/dps.csv", FileAccess.WRITE)
	file.store_csv_line(["weapon","seconds","damage","dps","nodes","memory"])
	for id in WeaponCatalog.pickable_ids():
		loadout.practice = id
		change_scene_to_file("res://scenes/main.tscn")
		await scene_changed
		var field = current_scene.field
		var p = current_scene.player
		await process_frame
		var aim = p.get_aim_dir()
		# 정지 유탄은 마우스 위치를 겨냥하므로 사격장 카메라의 실제 조준점을 사용한다.
		var impact = p.lab.grenades.destination(aim,p._current_weapon().range) if id=="grenade_launcher" else p.position+aim*70
		for i in 4:
			var pos = impact if i==0 else -aim*1500
			field.targets[i][1] = pos
			field.targets[i][0].position = pos
		seed(1701)
		var fire := InputEventMouseButton.new()
		fire.button_index = MOUSE_BUTTON_LEFT
		fire.position = root.get_mouse_position()
		fire.pressed = true
		Input.parse_input_event(fire)
		for frame in duration*60:
			await physics_frame
			if frame%600==599:
				file.store_csv_line([id,str((frame+1)/60),str(field.total),str(field.total*60/(frame+1)),str(get_node_count()),str(Performance.get_monitor(Performance.MEMORY_STATIC))])
				file.flush()
		fire.pressed = false
		Input.parse_input_event(fire)
		print(id," DPS ",field.total/duration)
		if field.total <= 0 or game.book.active_slot:
			push_error(id+" failed to hit target")
			quit(1)
			return
	file.close()
	await check_supports(loadout, game)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	print("DPS CHECK PASSED")
	quit(0)


# 구버전 장갑이 있는 저장본을 불러와도 일반 적, 엘리트, 보스 모두 원피해를 받는다.
func check_neutral_damage(loadout, game):
	loadout.practice = ""
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	await process_frame
	current_scene.hud._select_card(0)
	assert(game.running)
	var field = current_scene.field
	field.spawner._spawn_formed(Vector2(250, 0), "walker")
	field.spawner._spawn_formed(Vector2(-250, 0), "bruiser", "elite")
	field.battle.begin(0, Vector2(0, 250))
	var saved = field.snapshot()
	assert(saved.enemies.size() == 2 and saved.has("boss"))
	for record in saved.enemies + [saved.boss]:
		assert(not record.has("armor"))
		record["armor"] = 2
	for enemy in get_nodes_in_group("enemies"):
		enemy.free()
	field.restore(saved)
	var ranks := ["normal", "elite", "boss"]
	for enemy in get_nodes_in_group("enemies"):
		assert(enemy.rank in ranks and not enemy.has_node("Weakness"))
		ranks.erase(enemy.rank)
		var full_hp: float = enemy.hp
		for color in DamageTypes.Type.values():
			for emp in [false, true]:
				enemy.hp = full_hp
				enemy.take_damage(4.0, Vector2.ZERO, color, emp, 0.0, "neutral_test")
				assert(is_equal_approx(full_hp - enemy.hp, 4.0), enemy.rank)
		# 취약과 무적은 별도 상태 효과로 유지한다.
		enemy.hp = full_hp
		enemy.apply_vuln(3.0)
		enemy.take_damage(4.0)
		assert(is_equal_approx(full_hp - enemy.hp, 5.0))
		enemy.ward = true
		enemy.take_damage(1.0)
		assert(is_equal_approx(full_hp - enemy.hp, 5.0))
	assert(ranks.is_empty())
	assert(is_equal_approx(game.book.stats.damage.neutral_test, 3 * DamageTypes.Type.size() * 2 * 4.0))
	print("NEUTRAL DAMAGE CHECK PASSED")


# 네 표적 중 하나는 조준선에 고정하고 나머지는 근거리와 외곽을 순환시킨다.
func check_supports(loadout, game):
	loadout.practice = "pierce_pistol"
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	var field = current_scene.field
	var p = current_scene.player
	assert(field.targets.size() == 4)
	for target in field.targets:
		assert(target[0].dummy and not target[0].has_node("Weakness"))
		for color in DamageTypes.Type.values():
			target[0].take_damage(10.0, Vector2.ZERO, color, false, 0.0, "range_test")
	assert(is_equal_approx(game.book.stats.damage.range_test, 4 * DamageTypes.Type.size() * 10.0))
	field.reset_meter()
	assert(is_equal_approx(p.sheet()["재장전"], float(WeaponCatalog.get_by_id("pierce_pistol").reload)))
	# 측정용으로만 슬롯 제한을 건너뛰어 모든 장비에 같은 표적을 제공한다.
	for support in PassiveCatalog.PASSIVES:
		p.passives[support.id] = 1
	var aim = p.get_aim_dir()
	seed(1701)
	var fire := InputEventMouseButton.new()
	fire.button_index = MOUSE_BUTTON_LEFT
	fire.position = root.get_mouse_position()
	fire.pressed = true
	Input.parse_input_event(fire)
	for frame in 3600:
		for i in 4:
			var angle := 0.0 if i == 0 else (i - 2) * 2.09 + frame * 0.003
			var dist := 85.0 if i == 0 else 35.0 + fmod(frame * 0.6 + i * 61, 185)
			var pos = p.position + aim.rotated(angle) * dist
			field.targets[i][1] = pos
			field.targets[i][0].position = pos
		await physics_frame
	fire.pressed = false
	Input.parse_input_event(fire)
	for support in PassiveCatalog.PASSIVES:
		var dps := float(game.book.stats.damage.get(support.id, 0.0)) / 60.0
		print(support.id, " DPS ", snappedf(dps, 0.1))
		assert(dps > 0.0, support.id)
	var base = p.sheet()["피해"]
	p._grant_offer_card("lab:pp_magnum")
	assert(is_equal_approx(p.sheet()["피해"], base * 1.65))
	var mine = p.support_power("auto_mine")
	var turret = p.support_power("auto_turret")
	p.passive_augments = {"am_chain":1, "am_cluster":1, "am_nuke":1}
	assert(is_equal_approx(p.support_power("auto_mine"), mine))
	assert(is_equal_approx(p.support_power("auto_turret"), turret))
