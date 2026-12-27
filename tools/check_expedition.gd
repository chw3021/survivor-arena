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


func check_old_ascension():
	assert(game.book.suspend(current_scene))
	var slot = game.book.read_data(game.book.SLOT)
	# 구버전은 전장 설정을 저장했어도 실제 승천에서는 항상 기본 타원을 사용했다.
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
		slot.stats.timeline = [[0, 0, 1], [slot.time, 1, 1]]
		slot.stats.hits = [[87.0 / rate, "test", 4.0]]
		assert(game.book.write_data(game.book.SLOT, slot))
		await resume_manual()
		assert(loadout.trial == "rise_1" and WorldWrap.layout == "oval")
		assert(is_equal_approx(loadout.map_scale, 1.0) and loadout.indoor_structures)
		assert(loadout.perk == "")
		assert(game.elapsed >= 90.0 and game.elapsed < 91.0)
		assert(game.book.stats.timeline.back()[0] == 90)
		assert(game.book.stats.hits[0][0] == 87)
	# 새 포맷으로 저장 후 재개할 때 진행 시간을 다시 환산하면 안 된다.
	assert(game.book.suspend(current_scene))
	await resume_manual()
	assert(game.elapsed >= 90.0 and game.elapsed < 91.0)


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
	field.training()
	field.pick_trait("sg_double")
	await show_screen("training")
	field.close()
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
	assert(loadout.trial == "" and game.final_time() == 1800)
	var hud = current_scene.hud
	field = current_scene.field
	player = current_scene.player
	await show_screen("offer")
	hud._select_card(0)
	if player.weapon_id != "pierce_pistol":
		player._grant_offer_card("pp_precise_load")
	player.add_gold(50)
	field.shop()
	var old = player.augments.keys()[0]
	var alternate = ""
	for d in AugmentCatalog.CHOICES:
		if not d.has("unlock") and d.get("weapon") == player.weapon_id and d.tier == "silver" and d.id != old:
			alternate = d.id
	assert(alternate!="")
	field.buy(alternate, old, 15)
	assert(player.gold == 35 and player.augments.has(alternate))
	player.add_gold(15)
	await show_screen("merchant")
	field.close()
	player.position = field.sites[3].pos
	await show_screen("event")
	field.interact()
	assert(field.sites[3].used)
	var oasis = field.sites[3]
	game.running = false
	field._process(100.0)
	assert(oasis.used and oasis.remaining == 90.0)
	game.running = true
	field._process(89.0)
	assert(oasis.used and oasis.remaining == 1.0 and not field.action.visible)
	field._process(1.0)
	assert(not oasis.used and field.nearby == 3)
	field.interact()
	assert(oasis.used and oasis.remaining == 90.0)
	player.position = field.sites[0].pos
	await process_frame
	await process_frame
	field.interact()
	await process_frame
	await process_frame
	assert(hud.passive_select.visible)
	hud._select_card(0)
	player.position = field.sites[4].pos
	await process_frame
	await process_frame
	field.interact()
	assert(field.guards == 3)
	field._process(1.0)
	assert(field.sites[4].used and field.sites[4].remaining == 180.0)
	for foe in get_nodes_in_group("solar_guard"):
		foe.take_damage(100000)
	await process_frame
	await process_frame
	assert(field.guards == 0 and player.gold >= 70)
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
	assert(field.sites[3].remaining == 90)
	hud._hide_chest()
	hud._on_chest_discard_pressed()
	game.elapsed = 216
	await show_screen("storm")
	game.elapsed = 301
	await show_screen("mini")
	assert(field.battle.index == 0)
	field.battle.pattern("rush")
	await show_screen("dash")
	hud._toggle_pause_modal()
	await show_screen("pause")
	var e = current_scene.spawner._spawn_formed(player.position+Vector2(184, 53),"walker")
	e.hp = 14.5
	var left = field.sites[3].remaining
	assert(game.book.suspend(current_scene))
	hud._go_menu()
	await scene_changed
	current_scene._resume()
	await scene_changed
	field = current_scene.field
	player = current_scene.player
	hud = current_scene.hud
	assert(game.elapsed >= 301 and player.gold >= 70 and field.battle.index == 0 and field.sites[3].used)
	assert(get_nodes_in_group("enemies").any(func(enemy): return is_equal_approx(enemy.hp, 14.5)))
	assert(is_equal_approx(field.sites[3].remaining, left))
	assert(field.sites[1].used and field.progress == 0.0)
	player.position = Vector2.ZERO
	field._process(181.0)
	for site in field.sites:
		assert(not site.used)
	print("OK repeatable sites, treasure waves, cooldown save")
	player.god_mode = true
	for i in 5:
		game.elapsed = (i+1)*300+1
		await process_frame
		await process_frame
		assert(field.battle.index == i)
		assert(root.get_node("Sfx")._pending_bgm == ("rite_of_red_sand_1" if i % 2 == 0 else "rite_of_red_sand_2"))
		for move in field.battle.MOVES[i]:
			field.battle.pattern(move)
			await process_frame
		field.battle.boss.ward = false
		field.battle.boss.take_damage(100000)
		await show_screen("reward"+str(i))
		assert(root.get_node("Sfx")._pending_bgm == "arena")
		assert(not game.cleared and hud.passive_select.visible and hud._offer_ids.size() == 3)
		hud._select_card(0)
		await process_frame
	game.elapsed = 1800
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
	assert(loadout.completed.is_empty() and loadout.can_enter("rise_1"))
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
		if id in loadout.ASCENSIONS:
			assert(game.final_time() == 1800)
			assert(game.next_boss_time(0) == 300 and game.next_boss_time(4) == 1500)
			assert(is_equal_approx(loadout.enemy_speed_mul, 0.7))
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
		if id=="last":
			assert(player._current_weapon().ammo == 1)
		if id=="solo":
			if not player.weapon_picked:
				player._grant_offer_card("pp_precise_load")
			assert(not player._can_gain_new_slot_item("weapon:shotgun"))
		if id=="silent":
			assert(not player._can_gain_new_slot_item("auto_turret"))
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
			assert(player.xp == 3)
			for second in [90, 180]:
				game.elapsed = second
				current_scene.spawner._pattern_timer = 0.03
				current_scene.spawner._process(0.031)
				assert(get_nodes_in_group("enemies").any(func(e): return e.rank == "elite"))
				current_scene.spawner.clear_all_enemies()
				await process_frame
			await check_old_ascension()
			hud = current_scene.hud
			player = current_scene.player
			player.god_mode = true
			for i in 5:
				game.elapsed = (i + 1) * 300 - 1
				await process_frame
				await process_frame
				assert(current_scene.field.battle.index == -1)
				game.elapsed = (i + 1) * 300
				await process_frame
				await process_frame
				assert(current_scene.field.battle.index == i)
				current_scene.field.battle.boss.take_damage(100000)
				await process_frame
				assert(hud.passive_select.visible)
				hud._select_card(0)
				await process_frame
			assert(not player.blessings.is_empty())
		# 건너뛴 구간의 중간 보스가 최종전 직전에 뒤늦게 등장하지 않도록 한다.
		current_scene.field.battle.next_index = game.MID_BOSS_COUNT
		game.elapsed = game.final_time() - 1.0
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
	assert(loadout.weapon_progress()=="9/9")
	var unlocked = []
	for d in AugmentCatalog.CHOICES:
		if d.has("unlock"):
			assert(d.id not in AugmentCatalog._filter_augments(d.weapon,"silver", {}))
			assert(d.id in AugmentCatalog._filter_augments(d.weapon,"silver", {}, loadout.completed))
			unlocked.append(d.weapon)
	assert(unlocked.size() == 9)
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
	for d in AugmentCatalog.CHOICES:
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
