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
		for i in 4:
			var pos = p.position+aim*70 if i==0 else -aim*1500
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


# 네 표적 중 하나는 조준선에 고정하고 나머지는 근거리와 외곽을 순환시킨다.
func check_supports(loadout, game):
	loadout.practice = "pierce_pistol"
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	var field = current_scene.field
	var p = current_scene.player
	assert(is_equal_approx(p.sheet()["재장전"], 2.1))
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
			field.targets[i][0].armor = DamageTypes.Armor.NONE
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
	p.augments = {"pp_precise_load":1, "pp_dual":1, "pp_style":1}
	assert(is_equal_approx(p.sheet()["피해"], base * 1.65))
	var mine = p.support_power("auto_mine")
	var turret = p.support_power("auto_turret")
	p.passive_augments = {"am_chain":1, "am_cluster":1, "am_nuke":1}
	assert(is_equal_approx(p.support_power("auto_mine"), mine * 1.65))
	assert(is_equal_approx(p.support_power("auto_turret"), turret))
