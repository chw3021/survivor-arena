extends SceneTree
## 실행 전 APPDATA는 .godot/ui-preview/ 아래에 둔다. -- --capture 지정 시 실제 화면도 저장한다.


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		push_error("Use isolated APPDATA under .godot/ui-preview")
		quit(2)
		return
	create_timer(45.0).timeout.connect(func(): quit(1))
	call_deferred("_check")


func _wait() -> void:
	for i in 5:
		await process_frame


func _show(id: String) -> void:
	await _wait()
	if "--capture" in OS.get_cmdline_user_args() and DisplayServer.get_name() != "headless":
		await create_timer(0.5).timeout
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/ui-preview/elemental-" + id + ".png")


func _press(control, slot: int, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 10 + slot
	event.position = control._fire_sticks[slot].get_global_rect().get_center()
	event.pressed = pressed
	control._input(event)


func _drag(control, slot: int, delta: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 10 + slot
	event.position = control._fire_sticks[slot].get_global_rect().get_center() + delta
	control._input(event)


func _check() -> void:
	var loadout = root.get_node("Loadout")
	var game = root.get_node("Game")
	loadout.options.guide = false
	loadout.options.autosave = false
	loadout.options.motion = false
	assert(not loadout.KEYS.has("weapon_next") and not loadout.KEYS.has("reload"))
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await _show("landing")
	var menu = current_scene
	assert(not menu.find_child("WeaponLab",true,false))
	menu._open_synergies()
	await _show("guide")
	assert(menu.find_child("ElementGuide",true,false))
	menu._close_selection()
	menu._open_selection("armory")
	await _show("armory")
	menu.desk.compare()
	await _show("compare")
	menu.desk.modes()
	menu.find_child("normal",true,false).pressed.emit()
	await _show("normal")
	menu.find_child("Training",true,false).pressed.emit()
	await _show("training")
	var select = menu.find_child("LabSelector",true,false)
	assert(select._weapons == ["flamethrower","taser"])
	for wid in select._chosen:
		for id in select._chosen[wid]:
			assert(loadout.trial == "" and id.begins_with("lab:"+wid+":"))
	select._select_mode(0)
	await _show("growth")
	select._select_mode(2)
	await _wait()
	print("PASS integrated menu")
	if "--menu-only" in OS.get_cmdline_user_args():
		root.get_node("Sfx").shutdown()
		quit()
		return
	select._start.pressed.emit()
	await scene_changed
	await _wait()
	assert(loadout.sandbox() and not loadout.records_enabled() and game.running)
	var hud = current_scene.hud
	var p = current_scene.player
	var sprite: AnimatedSprite2D = p.get_meta("art")
	assert(sprite and not p.body_visual.visible)
	var bank = load("res://scripts/sprite_bank.gd")
	for skin in ["rise_7","rise_9","blood",""]:
		loadout.costume = skin
		bank.bind(p,"player")
		assert(sprite.sprite_frames.get_frame_count("walk") == 6)
	loadout.options.motion = true
	p.velocity = Vector2.RIGHT*80
	bank.move(p,Vector2.LEFT)
	assert(sprite.flip_h and sprite.animation == "walk")
	var ghost = bank.afterimage(p)
	assert(ghost is Sprite2D and ghost.flip_h and ghost.texture != null)
	ghost.free()
	p.velocity = Vector2.ZERO
	bank.move(p,Vector2.RIGHT)
	assert(not sprite.flip_h and sprite.animation == "idle")
	var bar = hud.root.find_child("ArsenalBar",true,false)
	assert(p.weapon_slot_id(0) == "flamethrower" and p.weapon_slot_id(1) == "taser")
	p.lab.charges.flamethrower = 32.0
	p.lab.waits.flamethrower = 0
	bar._process(0.1)
	assert(bar._roles[0].gauge.value < 100 and bar._roles[0].ammo.text.begins_with("↑"))
	assert(bar._roles[1].gauge.value == 100)
	var touch = get_first_node_in_group("touch_controls")
	if not touch.enabled:
		touch.enabled = true
		touch._build()
		touch.bind_game(p,hud)
		bar._last = ""
	await _show("touch")
	assert(not touch._fire_sticks[0].get_global_rect().intersects(touch._fire_sticks[1].get_global_rect()))
	_press(touch,0,true)
	_drag(touch,0,Vector2.RIGHT*38.0)
	assert(touch.fire_slot()==0 and p.get_aim_dir()==Vector2.RIGHT)
	_press(touch,1,true)
	_drag(touch,1,Vector2.UP*38.0)
	assert(touch.fire_slot()==1 and p.get_aim_dir()==Vector2.UP)
	_press(touch,1,false)
	assert(touch.fire_slot()==0 and p.get_aim_dir()==Vector2.RIGHT)
	hud._toggle_pause_modal()
	await _show("pause")
	assert(touch.fire_slot()==-1 and not touch.aim_held)
	hud._swap_slots.pressed.emit()
	await _wait()
	assert(p.weapon_slot_id(0)=="taser" and p.weapon_slot_id(1)=="flamethrower")
	assert(p.weapon_slot_id(p.active_weapon_slot)==p.weapon_id)
	hud._weapon_sheet()
	await _show("sheet")
	hud._toggle_pause_modal()
	hud._toggle_pause_modal()
	await _wait()
	assert(game.running)
	print("PASS drag, dual press, pause, swap and recovery")
	loadout.options.motion = false
	loadout.lab_config.clear()
	loadout.practice = ""
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await _show("cards")
	hud = current_scene.hud
	p = current_scene.player
	assert(not loadout.sandbox() and p.choosing_passive)
	p.apply_passive(p.peek_offer_options()[0])
	await _wait()
	assert(not p.choosing_passive)
	p.add_xp(p.xp_to_next)
	await _show("silver")
	assert(p.choosing_passive and p._active_offer_kind == "level")
	var options = p.peek_offer_options()
	assert(options.size() == 3 and AugmentCatalog.get_by_id(options[0]).kind == "augment")
	hud._select_card(2 if options[1].begins_with("weapon:") else 1)
	assert(not p.choosing_passive and p.weapon_band_fills() == [0,0,0])
	await _wait()
	p.add_xp(p.xp_to_next)
	await _show("level")
	assert(p.choosing_passive and AugmentCatalog.get_by_id(p.peek_offer_options()[0]).kind == "augment")
	print("PASS standard battle, first weapon, silver and level-up")
	current_scene.queue_free()
	root.get_node("Sfx").shutdown()
	await _wait()
	quit()
