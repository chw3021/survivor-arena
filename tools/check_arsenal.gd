extends SceneTree
## 무기 실험실과 관리자 해금은 일반 계정과 분리된 데이터 폴더에서 검증한다.
var game
var loadout
var p
var cards
const PP := "pierce_pistol"
const SG := "shotgun"
const FT := "flamethrower"
const GL := "grenade_launcher"


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		push_error("Use isolated APPDATA under .godot/ui-preview")
		quit(2)
		return
	create_timer(time_limit(),true,false,true).timeout.connect(_timeout)
	call_deferred("test")


func time_limit() -> float:
	return 160.0


func _timeout() -> void:
	push_error("Arsenal test timed out")
	quit(1)


func frames(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame


func scene(path: String) -> void:
	change_scene_to_file("res://scenes/" + path + ".tscn")
	await scene_changed
	await frames(4)


func test() -> void:
	loadout = root.get_node("Loadout")
	game = root.get_node("Game")
	cards = load("res://scripts/arsenal/catalog.gd")
	loadout.completed.clear()
	loadout.options.guide = false
	await scene("main_menu")
	var switch = current_scene.find_child("AdminMode",true,false)
	assert(switch != null and not switch.button_pressed)
	assert(not loadout.can_enter("rise_8") and not loadout.locked_weapons().is_empty())
	var before = loadout.perk
	switch.button_pressed = true
	assert(loadout.admin and not loadout.records_enabled())
	for id in loadout.TRIALS:
		assert(loadout.has_reward(id) and loadout.can_enter(id))
	assert(loadout.locked_weapons().is_empty() and loadout.completed.is_empty())
	loadout.perk = "rise_8"
	switch.button_pressed = false
	assert(not loadout.admin and loadout.perk == before and loadout.records_enabled())
	assert(not loadout.can_enter("rise_8") and cards.pool(SG,"gold","",loadout.has_reward).size() == 3)
	switch.button_pressed = true
	current_scene.find_child("WeaponLab",true,false).pressed.emit()
	await frames(3)
	var selector = current_scene.find_child("LabSelector",true,false)
	assert(selector and selector.visible)
	for wid in cards.WEAPONS:
		for band in cards.BANDS:
			var expected := 5 if wid == "assault_rifle" and band == "silver" else 4
			assert(cards.pool(wid,band,"",loadout.has_reward).size() == expected)
	assert(cards.stances(GL,[])[1].contains("첫 적"))
	assert(cards.stances(GL,["lab:gl_delay"])[1].contains("설치"))
	assert(cards.stances(GL,["lab:gl_impact"])[0].contains("즉시"))
	assert(cards.innate(GL,["lab:gl_gravity"]).contains("45%"))
	assert(cards.innate(SG,["lab:sg_slug","lab:sg_sun"]).contains("115px"))
	selector._select_mode(2)
	await frames(3)
	selector._start_run()
	await scene_changed
	await frames(4)
	p = current_scene.player
	assert(p.lab and p.god_mode and p.weapons_picked_count == 2)
	assert(p.weapon_id == SG and p.ammo_left == 2 and p.augments.size() == 3)
	print("PASS admin switch, unlocks, 97-card pool and default firing range")
	var menu = current_scene.find_child("PracticeAttacks",true,false)
	assert(menu != null)
	menu.pressed.emit()
	await frames(2)
	assert(not game.running)
	current_scene.field.panel.find_child("PracticeAll",true,false).pressed.emit()
	await frames(5)
	assert(get_node_count_in_group("practice_threat")==5 and game.running)
	for enemy in get_nodes_in_group("practice_threat"):
		assert(enemy._attack != null)
	await frames(40)
	assert(get_node_count_in_group("enemy_flights") == 2)
	menu.pressed.emit()
	await frames(2)
	current_scene.field.panel.find_child("PracticeClear",true,false).pressed.emit()
	await frames(4)
	assert(get_node_count_in_group("enemies")==4 and get_node_count_in_group("enemy_flights")==0)
	print("PASS admin attack drills, five windups and clear without removing dummies")
	var target = current_scene.field.targets[2][0]
	p.global_position = target.global_position + Vector2.DOWN*54
	p._attack(Vector2.UP)
	assert(p.ammo_left == 1)
	await frames(13)
	assert(game.book.stats.damage.get(SG,0)>0)
	Input.action_press("move_right")
	await frames(3)
	assert(p.lab.moving and p.weapon_id == FT and p.ammo_left == 40)
	p._attack(Vector2.UP)
	assert(p.ammo_left == 39)
	Input.action_release("move_right")
	await frames(3)
	assert(p.weapon_id == FT)
	await frames(7)
	assert(p.weapon_id == SG and p.ammo_left == 1)
	p._attack(Vector2.UP)
	assert(p.reload_left > 0)
	Input.action_press("weapon_next")
	await frames(2)
	Input.action_release("weapon_next")
	assert(p.weapon_id == FT and p.ammo_left == 39 and p.lab.rest_slot == 1)
	await frames(80)
	assert(p.weapon_bags[SG].ammo_left == 2)
	current_scene.field.edit_arsenal()
	await frames(2)
	var change = current_scene.field.panel.find_child("LabSelector",true,false)
	assert(change and change._mode == "range" and change._chosen[SG][0] == "lab:sg_double")
	change._weapons = [PP,GL]
	change._start_run()
	await scene_changed
	await frames(4)
	p = current_scene.player
	assert(p.weapon_id == PP and p.ammo_left == 6)
	p.global_position = current_scene.field.targets[2][0].global_position + Vector2.DOWN*65
	p._attack(Vector2.UP)
	await frames(20)
	assert(game.book.stats.damage.get(PP,0)>0)
	p._try_switch_weapon()
	p._attack(Vector2.UP)
	await frames(145)
	assert(p.lab.grenades.live.is_empty())
	print("PASS shooting, movement, Q, background reload and range rebuild")
	await scene("main_menu")
	assert(loadout.admin and loadout.lab_config.is_empty() and loadout.practice.is_empty())
	current_scene._open_lab()
	selector = current_scene.find_child("LabSelector",true,false)
	assert(selector._mode == "custom")
	selector._select_mode(0)
	selector._start_run()
	await scene_changed
	await frames(4)
	p = current_scene.player
	assert(p.choosing_passive and p.peek_offer_options().size() == 3)
	for i in 2:
		assert(p.lab.growth.grade == 0)
		assert(p.reroll_offer())
		current_scene.hud._select_card(0)
		await frames(5)
	assert(game.running and not p.choosing_passive)
	for t in [90,150,240,330]:
		game.elapsed = t
		await frames(3)
		assert(p.choosing_passive and not game.running)
		if t in [90,240]:
			assert(p.lab.growth.choosing_track)
			current_scene.hud._select_card(1)
			await frames(4)
		assert(p.choosing_passive and p.peek_offer_options()[0].begins_with("lab:"))
		current_scene.hud._select_card(0)
		await frames(4)
	for wid in [SG,FT]:
		assert(p.weapon_band_fills_for(wid) == [1,1,1])
	current_scene.hud._toggle_pause_modal()
	current_scene.hud._weapon_sheet()
	await frames(3)
	assert(current_scene.hud._record_layer.visible and not game.running)
	print("PASS silver/gold/prism progression, track priority, rerolls and weapon sheet")
	await scene("main_menu")
	await _save_protection()
	print("ARSENAL PASS")
	quit()


func _save_protection() -> void:
	current_scene._admin_switch.button_pressed = false
	await scene("main")
	p = current_scene.player
	current_scene.hud._select_card(0)
	await frames(5)
	assert(p.choosing_passive and p.lab.growth.grade == 0)
	current_scene.hud._select_card(0)
	await frames(4)
	var old_id = p.weapon_id
	assert(p.lab and not loadout.sandbox() and game.book.suspend(current_scene))
	assert(game.book.suspend(current_scene,true))
	var manual = FileAccess.get_file_as_bytes(game.book.SLOT)
	var auto = FileAccess.get_file_as_bytes(game.book.AUTO)
	var previous = game.book.history.duplicate(true)
	var synergies = game.book.synergies.duplicate(true)
	await scene("main_menu")
	current_scene._admin_switch.button_pressed = true
	assert(current_scene._continue_button.disabled and not game.book.prepare())
	var before = loadout.costume
	loadout.costume = "rise_9"
	loadout.save_settings()
	var cfg := ConfigFile.new()
	assert(cfg.load(loadout.SAVE_PATH)==OK and cfg.get_value("preferences","costume")==before)
	current_scene._start_run("rise_10")
	await scene_changed
	await frames(4)
	p = current_scene.player
	assert(p.lab and not loadout.sandbox() and loadout.trial=="rise_10")
	current_scene.hud._select_card(0)
	await frames(5)
	assert(not game.book.suspend(current_scene) and not game.book.suspend(current_scene,true))
	game.boss_phase = true
	game.notify_stage_clear()
	await frames(4)
	assert(loadout.completed.is_empty() and game.book.history==previous and game.book.synergies==synergies)
	assert(FileAccess.get_file_as_bytes(game.book.SLOT)==manual)
	assert(FileAccess.get_file_as_bytes(game.book.AUTO)==auto)
	await scene("main_menu")
	current_scene._admin_switch.button_pressed = false
	assert(loadout.costume==before and not current_scene._continue_button.disabled)
	assert(game.book.prepare())
	await scene("main")
	assert(current_scene.player.weapon_id==old_id and current_scene.player.lab and not loadout.sandbox())
	assert(loadout.trial=="" and game.running)
	await scene("main_menu")
	game.book.discard(game.book.SLOT)
	game.book.discard(game.book.AUTO)
	print("PASS normal manual and automatic saves, trial history and equipment across admin clear")
