extends SceneTree
## Run in isolated storage at 60 fixed FPS. Keep the player still to measure arrivals.

func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	call_deferred("run")


func run():
	root.size = Vector2i(1280, 720)
	var game = root.get_node("Game")
	var loadout = root.get_node("Loadout")
	loadout.options.autosave = false
	loadout.options.low = true
	loadout.stage = "oval"
	loadout.spawn_mul = 0.85
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 5:
		await process_frame
	var s = current_scene.spawner
	var p = current_scene.player
	current_scene.hud._select_card(0)
	current_scene.field.battle.next_index = game.MID_BOSS_COUNT
	p.god_mode = true
	p.set_physics_process(false)
	seed(752)
	var last_cap := 0
	var last_rate := 0.0
	for minute in [0, 5, 10, 15, 20, 25, 28, 29]:
		var rate := 0.0
		for second in 60:
			game.elapsed = minute * 60.0 + second
			rate += s._batch_size() / s._current_interval() / 60.0
		var capacity = s._spawn_room()
		print("Minute ",minute,": cap ",capacity,", avg offered/s ",snappedf(rate,0.01))
		assert(capacity >= last_cap and rate > last_rate)
		last_cap = capacity
		last_rate = rate
	assert(last_cap >= 200 and last_rate > 18.0)
	game.elapsed = 1760.0
	assert(s._batch_size() >= 7)
	var normal_cap = s._spawn_room()
	var normal_batch = s._batch_size()
	var normal_interval = s._current_interval()
	for id in loadout.ASCENSIONS:
		loadout.trial = id
		assert(s._spawn_room() == normal_cap and s._batch_size() == normal_batch)
		assert(is_equal_approx(s._current_interval(), normal_interval))
	loadout.trial = ""
	for mode in ["endless","seed","daily","rush"]:
		game.series = mode
		assert(s._spawn_room() == 68 and s._batch_size() == 1)
	game.series = ""
	for trial in loadout.CHALLENGES:
		loadout.trial = trial
		assert(s._spawn_room() == 68 and s._batch_size() == 1)
	loadout.trial = ""
	game.elapsed = 1779.0
	var peak := 0
	var on_screen := 0
	for frame in 1200:
		await process_frame
		if frame % 60 == 59:
			var enemies := get_nodes_in_group("enemies")
			var visible_count := 0
			for e in enemies:
				var pos = e.get_global_transform_with_canvas().origin
				if e.is_visible_in_tree() and root.get_visible_rect().has_point(pos):
					visible_count += 1
			peak = maxi(peak, enemies.size())
			on_screen = maxi(on_screen, visible_count)
			assert(s._spawn_room() >= 0)
			if frame % 300 == 299:
				print("At ",game.elapsed," live ",enemies.size()," on-screen ",visible_count)
	assert(peak >= 200 and on_screen >= 120)
	game.elapsed = game.final_time() - 0.005
	for i in 6:
		await process_frame
	assert(game.boss_phase)
	assert(get_nodes_in_group("enemies").size() == 1 and get_nodes_in_group("boss").size() == 1)
	print("Crowd check passed. Peak ",peak,", on-screen ",on_screen)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	quit(0)
