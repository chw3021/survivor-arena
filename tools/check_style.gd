extends SceneTree

var game
var loadout
var failures := 0


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		push_error("Use isolated APPDATA under .godot/ui-preview")
		quit(2)
		return
	create_timer(100.0,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("test")


func screen(id):
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		for i in (65 if id in ["loss","win"] else 19):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/style-"+id+".png")
	print("PASS ",id)


func choose():
	await process_frame
	await process_frame
	for i in 6:
		if current_scene.hud.passive_select.visible:
			current_scene.hud._select_card(0)
		await process_frame
		if game.running:
			return
	assert(game.running)


func check_bounds(id):
	for i in 8:
		await process_frame
	var panel = current_scene._selection.get_child(0).get_child(0)
	var rect = panel.get_global_rect()
	if not current_scene.get_viewport_rect().encloses(rect):
		failures += 1
		push_error("%s exceeds viewport: %s" % [id,rect])


func test():
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	loadout.completed.clear()
	loadout.options.guide = true
	loadout.options.language = "ko"
	TranslationServer.set_locale("ko")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	var desk = current_scene.desk
	loadout.options.large = true
	loadout.options.motion = false
	for lang in ["ko","en","ja"]:
		TranslationServer.set_locale(lang)
		for view in ["modes","settings","compare"]:
			desk.call(view)
			await check_bounds(lang+"/"+view)
		for mode in ["normal","armory","challenge"]:
			current_scene._open_selection(mode)
			if mode=="normal":
				await check_bounds(lang+"/base")
				for key in ["rise_1","rise_4","rise_8","rise_10"]:
					current_scene._selection.find_child(key,true,false).pressed.emit()
					await check_bounds(lang+"/"+key)
			await check_bounds(lang+"/"+mode)
	TranslationServer.set_locale("ko")
	loadout.options.large = false
	loadout.options.motion = true
	current_scene._reset_panel()
	current_scene._close_selection()
	await screen("title")
	desk.modes()
	await screen("modes")
	desk.settings()
	await screen("settings")
	for mode in ["normal","challenge","armory"]:
		current_scene._open_selection(mode)
		await screen(mode)
	var grid = current_scene._selection.find_child("shotgun",true,false).get_parent()
	grid.get_node("shotgun").pressed.emit()
	await screen("gun")
	current_scene._selection.find_child("PinWeapon",true,false).pressed.emit()
	grid.get_node("machine_gun").pressed.emit()
	assert(current_scene._pin=="shotgun" and current_scene._armory_id=="machine_gun")
	await screen("pin")
	current_scene._open_selection("normal")
	current_scene._selection.find_child("rise_10",true,false).pressed.emit()
	await screen("summit")
	current_scene._tree_page("shotgun")
	await screen("tree")
	current_scene._start_run()
	await scene_changed
	await screen("offer")
	await choose()
	var p = current_scene.player
	p.buff_ms_left = 9
	p.shield_left = 4
	# Status icons refresh every 0.1 seconds.
	for i in 8:
		await process_frame
	await screen("hud")
	assert(current_scene.hud.strip.capacity==p._current_weapon().ammo)
	assert(current_scene.hud.strip.effects.size()>=2)
	assert(not current_scene.hud.top_right.visible)
	assert(not current_scene.hud.help_label.visible)
	var hud = current_scene.hud
	hud._on_passive_choice_offered(["sg_slug","sg_recoil","sun_flare"])
	await screen("tiers")
	hud._on_passive_choice_offered(["wstat:"+p.weapon_id+":stat_ammo","sg_sun","sg_heavy"])
	await screen("stats")
	assert(hud._card_roots[0].find_child("Changes",true,false).get_child_count()==1)
	hud.passive_select.hide()
	p.take_damage(90000,true,"견인 사제")
	await screen("loss")
	assert(not game.book.last.won and game.book.last.cause=="견인 사제")
	current_scene.hud._go_menu()
	await scene_changed
	current_scene.desk.launch("daily")
	await scene_changed
	await choose()
	game.elapsed = 301
	await process_frame
	await process_frame
	current_scene.field.battle.boss.take_damage(1000000)
	await screen("win")
	assert(game.book.last.won and loadout.completed.is_empty())
	current_scene.hud._go_menu()
	await scene_changed
	await process_frame
	await process_frame
	quit(1 if failures else 0)
