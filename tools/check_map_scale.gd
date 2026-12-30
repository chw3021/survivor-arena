extends SceneTree
## Exercise the real menu and battlefield at the default and minimum slider settings.

var game
var loadout


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(90.0, true, false, true).timeout.connect(func(): quit(1))
	call_deferred("run")


func run():
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	loadout.options.autosave = false
	loadout.options.guide = false
	loadout.options.low = true
	assert(is_equal_approx(loadout.map_scale, 0.5))
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	current_scene._open_selection("normal")
	await process_frame
	var sliders = current_scene._selection.find_children("*", "HSlider", true, false)
	assert(sliders.size() == 1)
	var slider: HSlider = sliders[0]
	assert(slider.min_value == 0.0 and is_equal_approx(slider.max_value, 1.6))
	assert(is_equal_approx(slider.value, 0.5))
	var previous := Vector2.ZERO
	for i in 33:
		var value := i * 0.05
		slider.value = value
		assert(is_equal_approx(loadout.map_scale, value))
		WorldWrap.apply_map_scale(loadout.map_scale)
		assert(WorldWrap.ROOM.x > previous.x and WorldWrap.ROOM.y > previous.y)
		previous = WorldWrap.ROOM
	slider.value = 0.5
	current_scene._set_stage("oval")
	current_scene._normal_start.pressed.emit()
	await scene_changed
	for scale in [0.5, 0.0]:
		for stage in ["oval", "grid", "ew", "ns", "open", "room"]:
			if stage != "oval" or scale != 0.5:
				loadout.stage = stage
				loadout.set_map_scale(scale)
				change_scene_to_file("res://scenes/main.tscn")
				await scene_changed
			for i in 4:
				await process_frame
			current_scene.hud._select_card(0)
			await process_frame
			assert(current_scene.player._active_offer_kind == "lab")
			current_scene.hud._select_card(0)
			assert(game.running and current_scene.player.weapon_picked)
			seed(450)
			check_map(stage, scale)
	# The final iteration leaves the smallest enclosed room active.
	await check_resume_and_boss()
	current_scene.hud._go_menu()
	await scene_changed
	game.book.discard(game.book.SLOT)
	quit(0)


func check_map(stage: String, scale: float):
	var player = current_scene.player
	var field = current_scene.field
	var spawner = current_scene.spawner
	var expected := Vector2(1280, 720) * (0.35 if scale == 0.0 else 0.5)
	if stage == "oval":
		expected *= sqrt(2.0)
	assert(WorldWrap.layout == stage and is_equal_approx(loadout.map_scale, scale))
	assert(WorldWrap.ROOM.is_equal_approx(expected))
	assert(field.sites.size() == 3)
	for i in field.sites.size():
		var pos: Vector2 = field.sites[i].pos
		player.global_position = pos
		current_scene._clamp_player_bounds()
		assert(pos.is_finite() and player.global_position.is_equal_approx(pos), "%s %s site %d unreachable" % [stage, scale, i])
		field._process(0.02)
		assert(field.nearby == i, "%s %s site %d shadowed by %d" % [stage, scale, i, field.nearby])
	if WorldWrap.is_boxed():
		for dir in [Vector2.RIGHT, Vector2.UP, Vector2.ONE]:
			player.global_position = WorldWrap.clamp_box(dir * 10000.0, WorldWrap.box_pad())
			for j in 10:
				var spawn: Vector2 = spawner._spawn_pos_outside_view()
				assert(spawn.is_finite() and spawn.distance_to(player.global_position) >= 164.999,
					"%s %s spawn too close at %s" % [stage, scale, player.global_position])
	player.global_position = Vector2.ZERO
	var before := get_node_count_in_group("enemies")
	spawner._spawn_one()
	assert(get_node_count_in_group("enemies") == before + 1)
	var enemy = get_nodes_in_group("enemies").back()
	assert(is_equal_approx(enemy._step_speed(), enemy.move_speed))
	print("Map passed ", stage, " scale ", scale, " room ", WorldWrap.ROOM)


func check_resume_and_boss():
	var size := WorldWrap.ROOM
	assert(game.book.suspend(current_scene))
	assert(game.book.read_data(game.book.SLOT).rules.map_scale == 0.0)
	current_scene.hud._go_menu()
	await scene_changed
	loadout.set_map_scale(0.5)
	current_scene._resume()
	await scene_changed
	assert(loadout.map_scale == 0.0 and WorldWrap.layout == "room" and WorldWrap.ROOM.is_equal_approx(size))
	var old = game.book.read_data(game.book.SLOT)
	old.erase("rules_version")
	old.rules.enemy_speed_mul = 0.7
	old.rules.player_speed_mul = 0.75
	old.player.move_speed *= 0.75
	assert(game.book.write_data(game.book.SLOT, old))
	current_scene.hud._go_menu()
	await scene_changed
	current_scene._resume()
	await scene_changed
	assert(loadout.enemy_speed_mul == 1.0 and loadout.player_speed_mul == 1.0)
	assert(current_scene.player.move_speed == current_scene.player._base_move_speed)
	assert(get_node_count_in_group("lane_barriers") > 0)
	# 첫 1분의 보조 무기 선택만 보장하고, 시간이 지나도 특성을 중복 지급하지 않는다.
	var p = current_scene.player
	for t in [0,55,90,240]:
		game.elapsed = t
		p.lab.growth.schedule()
		p._offer_passive_choice_if_needed()
		assert(p.choosing_passive == (t == 55))
		if t == 55:
			assert(p._active_offer_kind == "reserve")
			current_scene.hud._select_card(p.peek_offer_options().find(AugmentCatalog.heal_choice_id()))
	current_scene.field.battle.next_index = game.MID_BOSS_COUNT
	game.elapsed = game.final_time()
	for i in 4:
		await process_frame
	assert(game.boss_phase and get_node_count_in_group("boss") == 1)
	assert(get_node_count_in_group("lane_barriers") == 0)
	assert(get_node_count_in_group("boss_barriers") > 0)
	print("Minimum map save and boss arena passed")
