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
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	print("DPS CHECK PASSED")
	quit(0)
