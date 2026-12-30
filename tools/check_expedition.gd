extends SceneTree
## Run in a separate user-data directory. The test writes progress and checkpoints.
## PowerShell (new session):
## $env:APPDATA="$PWD/.godot/ui-preview"
## godot --headless -s res://tools/check_expedition.gd

var loadout
var game
var menu


func _initialize():
	create_timer(110.0).timeout.connect(func(): quit(1))
	call_deferred("test")


func wait_for_deal(hud):
	for i in 50:
		await process_frame
		if hud.passive_select.visible and not hud._wait_for_release:
			return
	assert(false, "Card reveal never completed")


func finish_upgrades():
	var p = current_scene.player
	for i in 10:
		p.lab.growth.schedule()
		p._offer_passive_choice_if_needed()
		if not p.choosing_passive or p._active_offer_kind not in ["lab","reserve","solo_support"]:
			return
		var slot = p.peek_offer_options().find(AugmentCatalog.heal_choice_id()) if p._active_offer_kind == "reserve" else 0
		current_scene.hud._select_card(slot)


func show_screen(id):
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/check-"+id+".png")
	print("OK ", id)


func click(item):
	var xy = item.get_global_rect().get_center()
	for down in [true, false]:
		var event = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.position = xy
		event.pressed = down
		event.global_position = xy
		root.push_input(event, true)
		await process_frame


func select_difficulty(id: String):
	var choice = current_scene._selection.find_child(id, true, false)
	assert(choice != null and not choice.disabled)
	choice.pressed.emit()
	await process_frame
	var start = current_scene._selection.find_child("StartNormal", true, false)
	assert(start != null and start.is_visible_in_tree())
	return start


func resume_manual():
	current_scene.hud._go_menu()
	await scene_changed
	current_scene._resume()
	await scene_changed


func check_formation_autosave():
	# 3분 프레임에는 자동 저장, 진형, 중간 보스가 동시에 발생한다.
	var spawner = current_scene.spawner
	var outside := Vector2(WorldWrap.ROOM.x + 250.0, 0)
	var marcher = spawner._spawn_formed(outside, "walker")
	marcher.begin_march(Vector2.LEFT)
	var held = spawner._spawn_formed(Vector2(-220, 0), "walker")
	held.begin_hold(4.0)
	assert(not marcher.visible and not marcher.is_in_group("enemies"))
	current_scene.auto_clock = 60.0
	game.elapsed = 179.99
	await process_frame
	await process_frame
	var checkpoint = game.book.read_data(game.book.AUTO)
	assert(checkpoint.time >= 180.0 and checkpoint.field.next == 3)
	var patterns = checkpoint.field.enemies.filter(func(e): return e.get("pattern_unit", false))
	assert(patterns.size() >= 22) # 최소 진형 20명 + 위의 2명
	current_scene.hud._go_menu()
	await scene_changed
	current_scene._resume(true)
	await scene_changed
	current_scene.player.god_mode = true
	var restored = get_nodes_in_group("pattern_units").filter(func(e): return e.rank != "boss")
	assert(restored.size() == patterns.size())
	assert(restored.any(func(e): return e._hold_left > 3.0 and e.is_in_group("enemies")))
	assert(restored.any(func(e): return e._march_exit and e.position.x > WorldWrap.ROOM.x and not e.visible and not e.is_in_group("enemies") and not e.get_collision_layer_value(2)))
	print("OK formation and boss autosave boundary")


func check_minute_schedule():
	for mode in ["seed", "endless"]:
		game.set_series(mode)
		assert(game.final_time() == 1800 and game.next_boss_time(0) == 300)
		assert(game.mid_boss_count() == 5 and game.progression_rate() == 1.0)
	game.set_series("")
	current_scene._start_run()
	await scene_changed
	await process_frame
	await process_frame
	current_scene.hud._select_card(0)
	finish_upgrades()
	current_scene.player.god_mode = true
	assert(game.running and game.mid_boss_count() == 9 and game.progression_rate() == 3.0)
	assert(game.book.suspend(current_scene))
	var old = game.book.read_data(game.book.SLOT)
	old.rules_version = 2
	old.progression_rate = 1.0
	old.time = 900.0
	old.field.next = 3
	old.stats.timeline = [[0, 0, 1], [900, 5, 2]]
	for trial in ["", "rise_1"]:
		old.rules.trial = trial
		assert(game.book.write_data(game.book.SLOT, old))
		var migrated = game.book.read_data(game.book.SLOT)
		assert(migrated.time == 300 and migrated.field.next == 5)
		assert(migrated.stats.timeline.back()[0] == 300)
	# 한 마리도 처치하지 않고 각 분 경계 직전과 직후의 실제 보스 수를 확인한다.
	for minute in range(1, 10):
		game.elapsed = minute * 60.0 - 0.5
		finish_upgrades()
		await process_frame
		await process_frame
		assert(get_node_count_in_group("boss") == minute - 1)
		if minute == 3:
			await check_formation_autosave()
		else:
			game.elapsed = minute * 60.0
			finish_upgrades()
			await process_frame
			await process_frame
		var battle = current_scene.field.battle
		assert(battle.next_index == minute and not game.boss_phase)
		assert(get_node_count_in_group("boss") == minute and get_node_count_in_group("final_boss") == 0)
		if minute == 8:
			var extra = battle.concurrent.back()
			extra.boss.take_damage(10)
			var hp = extra.boss.hp
			assert(game.book.suspend(current_scene))
			await resume_manual()
			assert(game.elapsed >= 480 and game.elapsed < 481)
			battle = current_scene.field.battle
			assert(battle.next_index == 8 and battle.concurrent.size() == 7)
			assert(battle.concurrent.back().boss.hp == hp)
	var last = current_scene.field.battle.concurrent.back()
	last.boss.take_damage(1000000)
	await process_frame
	await process_frame
	assert(current_scene.hud.passive_select.visible and not game.cleared)
	current_scene.hud._select_card(0)
	assert(current_scene.field.battle.concurrent.size() == 7)
	game.elapsed = 599.99
	for i in 5:
		await process_frame
	assert(game.boss_phase and current_scene.field.battle.concurrent.is_empty())
	assert(get_node_count_in_group("boss") == 1 and get_node_count_in_group("final_boss") == 1)
	current_scene.field.battle.boss.take_damage(1000000)
	assert(game.cleared)
	current_scene.hud._go_menu()
	await scene_changed
	print("OK minute bosses, simultaneous bosses, 8-minute resume, final cleanup")


func check_old_ascension():
	assert(game.book.suspend(current_scene))
	var slot = game.book.read_data(game.book.SLOT)
	# 구버전은 전장 설정을 저장했어도 실제 심연에서는 항상 기본 타원을 사용했다.
	slot.rules_version = 1
	slot.rules.stage = "room"
	slot.rules.map_scale = 1.5
	slot.rules.indoor_structures = false
	slot.rules.perk = "rise_4"
	for rate in [1.0, 3.0]:
		if rate == 1.0:
			slot.erase("progression_rate")
		else:
			slot.progression_rate = rate
		slot.time = 90.0 / rate
		slot.field.next = 0
		slot.stats.timeline = [[0, 0, 1], [slot.time, 1, 1]]
		slot.stats.hits = [[87.0 / rate, "test", 4.0]]
		assert(game.book.write_data(game.book.SLOT, slot))
		await resume_manual()
		assert(loadout.trial == "rise_1" and WorldWrap.layout == "oval")
		assert(is_equal_approx(loadout.map_scale, 1.0) and loadout.indoor_structures)
		assert(loadout.perk == "")
		assert(game.elapsed >= 30.0 and game.elapsed < 31.0)
		assert(game.book.stats.timeline.back()[0] == 30)
		assert(game.book.stats.hits[0][0] == 29)
	# 새 포맷으로 저장 후 재개할 때 진행 시간을 다시 환산하면 안 된다.
	assert(game.book.suspend(current_scene))
	await resume_manual()
	assert(game.elapsed >= 30.0 and game.elapsed < 31.0)


func check_final_checkpoint(index: int):
	var battle = current_scene.field.battle
	assert(game.boss_phase and battle.index == index)
	battle.boss.take_damage(10)
	var remaining = battle.boss.hp
	assert(game.book.suspend(current_scene))
	await resume_manual()
	battle = current_scene.field.battle
	assert(loadout.trial == "rise_10" and loadout.bonus("rise_4"))
	assert(WorldWrap.layout == "grid" and WorldWrap.ROOM == WorldWrap.ROOM_BASE * 1.25)
	assert(get_node_count_in_group("world_props") == 0)
	assert(game.boss_phase and battle.index == index and battle.boss.hp == remaining)
	assert(get_node_count_in_group("boss") == 1)
	assert(battle.boss.is_in_group("final_boss") == (index == 5))


func test():
	loadout = root.get_node("Loadout")
	game = root.get_node("Game")
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		push_error("Use isolated APPDATA under .godot/ui-preview")
		quit(2)
		return
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	menu = current_scene
	loadout.completed.clear()
	loadout.perk = ""
	loadout.stage = "oval"
	game.book.history.clear()
	seed(731)
	await show_screen("title")
	for mode in ["normal","challenge","armory"]:
		menu._open_selection(mode)
		await show_screen(mode)
		menu._close_selection()
	menu._open_selection("armory")
	await process_frame
	await process_frame
	var card = menu._selection.find_child("shotgun", true, false)
	assert(card != null)

	await click(card)
	assert(menu._back.is_valid())
	await show_screen("tree")
	menu._rewards()
	await show_screen("rewards")
	menu._close_selection()
	menu._close_selection()
	menu._open_settings()
	await show_screen("settings")
	await click(menu.settings_modal.find_child("ControlsTab",true,false))
	await process_frame
	var picker = get_nodes_in_group("key_pickers")[0]
	assert(picker.is_visible_in_tree())
	await click(picker)
	var key = InputEventKey.new()
	key.physical_keycode = KEY_U
	key.keycode = KEY_U
	key.pressed = true
	root.push_input(key)
	await process_frame
	assert(loadout.key_name("move_up")=="U")
	loadout.bind_key("move_up", KEY_W)
	menu.settings_modal.hide()
	menu._practice("shotgun")
	await scene_changed
	var field = current_scene.field
	var player = current_scene.player
	assert(field.targets.size() == 4 and player.weapon_id=="shotgun")
	field.edit_arsenal()
	await show_screen("training")
	assert(current_scene.find_child("LabSelector",true,false))
	field.close()
	player._grant_offer_card("lab:shotgun:swing")
	assert(player.has_aug("lab:shotgun:swing"))
	player._deal_to(field.targets[1][0], 100.0, 1, false, 0.0)
	assert(game.book.stats.damage.shotgun>0)
	await show_screen("range")
	current_scene.hud._go_menu()
	await scene_changed
	current_scene._open_selection("normal")
	await process_frame
	var locked = await select_difficulty("rise_2")
	assert(locked.disabled and not loadout.can_enter("rise_2"))
	var base = await select_difficulty("DifficultyBase")
	assert(not base.disabled)
	base.pressed.emit()
	await scene_changed
	assert(loadout.trial == "" and game.final_time() == 600)
	assert(is_equal_approx(loadout.enemy_speed_mul, 1.0))
	assert(is_equal_approx(loadout.player_speed_mul, 1.0))
	assert(is_equal_approx(current_scene.player.move_speed, current_scene.player._base_move_speed))
	var hud = current_scene.hud
	field = current_scene.field
	player = current_scene.player
	await wait_for_deal(hud)
	await show_screen("offer")
	assert(hud._reroll_btn.is_visible_in_tree() and not hud._reroll_btn.disabled)
	hud._reroll_btn.pressed.emit()
	assert(player.offer_rerolled and hud._reroll_btn.disabled and not player.reroll_offer())
	assert(not game.book.suspend(current_scene))
	hud._select_card(0)
	if player.weapon_id != "pierce_pistol":
		player._grant_offer_card("weapon:pierce_pistol")
	finish_upgrades()
	assert(field.sites.size() == 3)
	player.position = field.sites[0].pos
	await process_frame
	await process_frame
	field.interact()
	await process_frame
	await process_frame
	assert(hud.passive_select.visible)
	hud._select_card(0)
	player.position = field.sites[2].pos
	await process_frame
	await process_frame
	field.interact()
	assert(field.guards == 3)
	field._process(1.0)
	assert(field.sites[2].used and field.sites[2].remaining == 180.0)
	for foe in get_nodes_in_group("solar_guard"):
		foe.take_damage(100000)
	await process_frame
	await process_frame
	assert(field.guards == 0 and player._active_offer_kind == "rare" and not hud._reroll_btn.visible)
	hud._select_card(0)
	player.position = field.sites[1].pos
	var initial = get_nodes_in_group("enemies")
	field._process(0.5)
	assert(get_node_count_in_group("enemies") == initial.size()+6)
	player.position = field.sites[1].pos + Vector2(150,0)
	field._process(5.0)
	assert(field.progress == 0.5)
	player.position = field.sites[1].pos
	field._process(0.5)
	assert(get_node_count_in_group("enemies") == initial.size()+6)
	for expected in [13,21,30]:
		field._process(3.0)
		assert(get_node_count_in_group("enemies") == initial.size()+expected)
	for foe in get_nodes_in_group("enemies"):
		if foe not in initial:
			assert(foe.position.distance_to(player.position) >= 165.0)
			foe.queue_free()
	assert(field.progress == 10.0)
	# 복원 시 주변 적과 전리품은 실제 체크포인트 테스트에서 별도로 확인한다.
	var partial = field.snapshot()
	partial.enemies = []
	partial.loot = []
	field.progress = 0.0
	field.restore(partial)
	assert(field.progress == 10.0)
	var before_finish = get_node_count_in_group("enemies")
	field._process(2.0)
	assert(get_node_count_in_group("enemies") == before_finish)
	assert(field.sites[1].used and field.progress == 0.0)
	await process_frame
	await process_frame
	assert(hud._chest_ui_visible())
	var legacy = field.snapshot()
	legacy.enemies = []
	legacy.loot = []
	legacy.erase("cooldowns")
	legacy.progress = 12.01
	field.restore(legacy)
	assert(field.progress == 0 and field.sites[1].remaining == 180)
	assert(field.sites[2].remaining == 180)
	assert(not player.can_reroll_offer())
	hud._hide_chest()
	hud._present_chest_cards(player.reveal_chest())
	assert(hud._chest_skip_btn.disabled and hud._reroll_btn.disabled)
	hud._on_chest_skip_pressed()
	assert(hud.passive_select.visible and player.choosing_passive)
	await wait_for_deal(hud)
	assert(hud._reroll_btn.visible and not hud._reroll_btn.disabled)
	hud._reroll_btn.pressed.emit()
	assert(hud._chest_skip_btn.visible and hud._reroll_btn.disabled)
	assert(player.reveal_chest() == hud._offer_ids and not player.reroll_offer())
	assert(hud._chest_skip_btn.disabled)
	await wait_for_deal(hud)
	hud._on_chest_discard_pressed()
	field.battle.next_index = game.MID_BOSS_COUNT
	game.elapsed = 216
	finish_upgrades()
	await show_screen("storm")
	field.battle.next_index = 0
	game.elapsed = 61
	await show_screen("mini")
	assert(field.battle.index == 0)
	field.battle.pattern("rush")
	await show_screen("dash")
	hud._toggle_pause_modal()
	await show_screen("pause")
	var e = current_scene.spawner._spawn_formed(player.position+Vector2(184, 53),"walker")
	e.hp = 14.5
	var left = field.sites[2].remaining
	assert(game.book.suspend(current_scene))
	var old_slot = game.book.read_data(game.book.SLOT)
	assert(not old_slot.player.has("gold") and not old_slot.stats.has("gold"))
	# 5개 시설과 화폐가 있던 구 저장을 그대로 불러온다.
	old_slot.player.gold = 25
	old_slot.stats.gold = 45
	old_slot.field.loot.append({"global_position":Vector2.ZERO,"kind":"gold","amount":3,"xp_tier":0})
	for i in 2:
		old_slot.field.sites.insert(2, [false, false, Vector2.ZERO])
		old_slot.field.cooldowns.insert(2, 0.0)
	assert(game.book.write_data(game.book.SLOT, old_slot))
	var updated = game.book.read_data(game.book.SLOT)
	assert(updated.field.sites.size() == 3 and updated.field.cooldowns[2] == left)
	assert(not updated.player.has("gold") and not updated.stats.has("gold"))
	assert(not updated.field.loot.any(func(item): return item.kind == "gold"))
	hud._go_menu()
	await scene_changed
	current_scene._resume()
	await scene_changed
	field = current_scene.field
	player = current_scene.player
	hud = current_scene.hud
	assert(game.elapsed >= 61 and field.battle.index == 0 and field.sites[2].used)
	assert(get_nodes_in_group("enemies").any(func(enemy): return is_equal_approx(enemy.hp, 14.5)))
	assert(is_equal_approx(field.sites[2].remaining, left))
	assert(field.sites[1].used and field.progress == 0.0)
	player.position = Vector2.ZERO
	field._process(181.0)
	for site in field.sites:
		assert(not site.used)
	print("OK repeatable sites, treasure waves, cooldown save")
	player.god_mode = true
	for i in 9:
		game.elapsed = (i+1)*60+1
		finish_upgrades()
		await process_frame
		await process_frame
		assert(field.battle.index == i % 5 and field.battle.next_index == i+1)
		assert(root.get_node("Sfx")._pending_bgm == ("rite_of_red_sand_1" if (i % 5) % 2 == 0 else "rite_of_red_sand_2"))
		for move in field.battle.MOVES[i % 5]:
			field.battle.pattern(move)
			await process_frame
		field.battle.boss.ward = false
		field.battle.boss.take_damage(100000)
		await show_screen("reward"+str(i))
		assert(root.get_node("Sfx")._pending_bgm == "arena")
		assert(not game.cleared and hud.passive_select.visible and hud._offer_ids.size() == 3)
		hud._select_card(0)
		await process_frame
	game.elapsed = 600
	await show_screen("final")
	assert(field.battle.index == 5 and player.blessings.size()>0)
	field.battle.boss.take_damage(10)
	var remaining = field.battle.boss.hp
	assert(game.book.suspend(current_scene))
	hud._go_menu()
	await scene_changed
	current_scene._resume()
	await scene_changed
	hud = current_scene.hud
	field = current_scene.field
	assert(game.boss_phase and field.battle.boss.hp == remaining)
	assert(root.get_node("Sfx")._pending_bgm == "apostle_of_the_sun")
	field.battle.boss.take_damage(100000)
	await show_screen("result")
	assert(game.cleared and not FileAccess.file_exists(game.book.SLOT))
	hud._inspect_record()
	await show_screen("details")
	hud._go_menu()
	await scene_changed
	menu = current_scene
	menu._history()
	await show_screen("history")
	menu._record(game.book.history[0])
	await show_screen("record")
	check_legacy_history(menu)
	assert(loadout.completed.is_empty() and loadout.can_enter("rise_1"))
	await check_minute_schedule()
	for id in loadout.ASCENSIONS+loadout.CHALLENGES:
		if id in loadout.ASCENSIONS:
			if id == "rise_2":
				loadout.stage = "grid"
				loadout.map_scale = 1.25
				loadout.indoor_structures = false
			if id == "rise_5":
				loadout.perk = "rise_4"
			current_scene._open_selection("normal")
			await process_frame
			var start = await select_difficulty(id)
			assert(not start.disabled and loadout.can_enter(id))
			start.pressed.emit()
		else:
			current_scene._start_run(id)
		await scene_changed
		player = current_scene.player
		hud = current_scene.hud
		assert(loadout.trial == id)
		assert(is_equal_approx(loadout.enemy_speed_mul, 1.2 if id == "fragile" else 1.0))
		assert(is_equal_approx(loadout.player_speed_mul, 1.0))
		assert(is_equal_approx(player.move_speed, player._base_move_speed))
		if id in loadout.ASCENSIONS:
			assert(game.final_time() == 600)
			assert(game.next_boss_time(0) == 60 and game.next_boss_time(8) == 540)
			if loadout.ascended(2):
				assert(WorldWrap.layout == "grid" and WorldWrap.ROOM == WorldWrap.ROOM_BASE * 1.25)
				assert(get_node_count_in_group("world_props") == 0)
				var expected_hp := 1.15 if loadout.ascended(5) else 1.0
				assert(is_equal_approx(player.max_hp, player._base_max_hp * expected_hp))
		else:
			assert(game.final_time() == 300 and game.next_boss_time(0) == 300)
			assert(WorldWrap.layout == "oval" and not loadout.bonus("rise_4"))
		await process_frame
		await process_frame
		if id=="fortune":
			assert(not player.choosing_passive and game.running)
		else:
			if loadout.ascended(6):
				assert(hud._offer_ids.size() <= 2)
			hud._select_card(0)
		finish_upgrades()
		if id=="last":
			assert(player._current_weapon().cost == 100.0)
			player._attack(Vector2.RIGHT)
			assert(player.lab.energy(player.weapon_id) == 0.0)
		if id=="solo":
			if not player.weapon_picked:
				player._grant_offer_card("weapon:pierce_pistol")
			assert(not player._can_gain_new_slot_item("weapon:shotgun"))
		if id=="silent":
			assert(not player._can_gain_new_slot_item("water_drone"))
		if id=="blood":
			var before = player.hp
			player._attack(Vector2.RIGHT)
			assert(player.hp < before)
		if id=="march":
			player.still_time = 1.1
			await physics_frame
			await physics_frame
			assert(player.hp < player.max_hp)
		if id=="rise_4":
			player.hp = 20
			player.heal(10)
			assert(player.hp == 30)
		if id == "rise_1":
			player.god_mode = true
			player.add_xp_scaled(4)
			assert(player.xp == 9)
			current_scene.field.battle.next_index = game.MID_BOSS_COUNT
			for second in [90, 180]:
				game.elapsed = second
				finish_upgrades()
				current_scene.spawner._pattern_timer = 0.03
				current_scene.spawner._process(0.031)
				assert(get_nodes_in_group("enemies").any(func(e): return e.rank == "elite"))
				current_scene.spawner.clear_all_enemies()
				await process_frame
			await check_old_ascension()
			hud = current_scene.hud
			player = current_scene.player
			player.god_mode = true
			for i in 9:
				game.elapsed = (i + 1) * 60 - 1
				finish_upgrades()
				await process_frame
				await process_frame
				assert(current_scene.field.battle.index == -1)
				game.elapsed = (i + 1) * 60
				finish_upgrades()
				await process_frame
				await process_frame
				assert(current_scene.field.battle.index == i % 5)
				current_scene.field.battle.boss.take_damage(100000)
				await process_frame
				assert(hud.passive_select.visible)
				hud._select_card(0)
				await process_frame
			assert(not player.blessings.is_empty())
		# 건너뛴 구간의 중간 보스가 최종전 직전에 뒤늦게 등장하지 않도록 한다.
		current_scene.field.battle.next_index = game.MID_BOSS_COUNT
		game.elapsed = game.final_time() - 1.0
		finish_upgrades()
		await process_frame
		await process_frame
		assert(not game.boss_phase)
		game.elapsed = game.final_time()
		await process_frame
		await process_frame
		assert(game.boss_phase)
		if id == "rise_10":
			await check_final_checkpoint(4)
			var battle = current_scene.field.battle
			battle.boss.take_damage(100000)
			assert(not game.cleared and id not in loadout.completed and game.unlock_notice.is_empty())
			assert(is_equal_approx(battle.transition, 2.5) and not game.book.suspend(current_scene))
			battle._process(2.4)
			assert(game.boss_phase and battle.index == -1)
			battle._process(0.11)
			await process_frame
			await check_final_checkpoint(5)
			hud = current_scene.hud
			current_scene.field.battle.boss.hp *= 0.1
			await process_frame
			await process_frame
			assert(current_scene.field.battle.phase == 3)
		current_scene.field.battle.boss.take_damage(100000)
		assert(loadout.completed.count(id) == 1)
		assert(game.unlock_notice.contains(loadout.reward_name(id)))
		var extra = loadout.extra_reward(id)
		assert(extra == "" or game.unlock_notice.contains(extra))
		assert(loadout.complete_trial().is_empty())
		if id in loadout.ASCENSIONS:
			assert(game.book.last.mode.contains(loadout.STAGE_NAMES[loadout.stage]))
			assert(game.book.last.mode.contains(loadout.TRIALS[id].title))
		if id == "rise_5":
			assert(loadout.reward_name("rise_4") in game.book.last.build)
		print("won ", id)
		hud._go_menu()
		await scene_changed
	current_scene._rewards()
	await show_screen("all-rewards")
	assert(loadout.weapon_progress()=="8/8")
	var unlocked = []
	for d in AugmentCatalog.LabCards.cards.values():
		if d.has("unlock"):
			assert(d.id not in AugmentCatalog.LabCards.pool(d.weapon,d.tier,"",func(_id): return false))
			assert(d.id in AugmentCatalog.LabCards.pool(d.weapon,d.tier,"",loadout.has_reward))
			unlocked.append(d.weapon)
	assert(unlocked == ["pierce_pistol"])
	current_scene._open_selection("normal")
	await process_frame
	var replay = await select_difficulty("rise_10")
	assert(not replay.disabled)
	await show_screen("rise10")
	current_scene._tree_page("shotgun")
	await show_screen("unlocked-tree")
	current_scene._start_run()
	await scene_changed
	await process_frame
	await process_frame
	current_scene.hud._select_card(0)
	finish_upgrades()
	assert(game.running)
	for d in AugmentCatalog.LabCards.cards.values():
		if d.has("unlock"):
			current_scene.player._equip_run_weapon(d.weapon)
			current_scene.player._grant_offer_card(d.id)
			assert(current_scene.player.has_aug(d.id))
			assert(current_scene.player._current_weapon().damage > 0)
	current_scene.player.take_damage(2000, true,"테스트")
	assert(game.book.history.size() == 20 and game.book.last.cause=="테스트" and not game.book.last.won)
	root.get_node("Sfx").stop_bgm()
	for voice in root.get_node("Sfx")._players:
		voice.stop()
	current_scene.queue_free()
	await create_timer(1.2).timeout
	print("ALL TESTS PASSED")
	quit()


func check_legacy_history(menu):
	var mode: String = game.mode_title("oval", "rise_1", "")
	var old = game.book.history[0].duplicate(true)
	assert(not old.has("gold"))
	old.gold = 32
	old.mode = mode.replace("심연 ", "승" + "천 ")
	old.stamp = 112233.0
	var legacy = {"history":[old], "favorites":[old], "records":{}, "best":{}, "format":"arena-1", "completed":[]}
	legacy.records[old.mode] = {"kills":44,"time":600,"clear_time":634,"rounds":0}
	legacy.records[mode] = {"kills":12,"time":650,"clear_time":650,"rounds":0}
	assert(game.book.write_data(game.book.HISTORY, legacy))
	var restored = game.book.read_data(game.book.HISTORY)
	assert(restored.history[0].mode == mode and not restored.favorites[0].has("gold"))
	assert(not restored.records.has(old.mode) and restored.records[mode].kills == 44)
	assert(restored.records[mode].time == 650 and restored.records[mode].clear_time == 634)
	# 이전 테스트가 남긴 최고 기록과 무관하게 두 방향의 병합을 검증한다.
	game.book.records[mode] = {"kills":12, "time":700, "clear_time":660, "rounds":0}
	game.book.favorites.clear()
	assert(menu.desk.import_progress(JSON.stringify(legacy)) == "가져오기 완료")
	assert(game.book.records[mode].kills == 44 and game.book.records[mode].clear_time == 634)
	assert(game.book.records[mode].time == 700)
	assert(game.book.favorites[0].mode == mode and not game.book.favorites[0].has("gold"))
	print("OK legacy scores and transfer")
