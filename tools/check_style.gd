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
		for i in (65 if id in ["loss","win"] else 40):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/style-"+id+".png")
	print("PASS ",id)


func choose():
	var stable := 0
	for i in 90:
		await process_frame
		if current_scene.hud.passive_select.visible:
			current_scene.hud._select_card(0)
			stable = 0
		elif game.running and not game.screen_lock and not current_scene.player._pending_passive_picks:
			stable += 1
			if stable >= 4:
				return
		else:
			stable = 0
	assert(false,"Weapon and upgrade choices did not finish")


func check_card(card, acquisition: bool):
	var badge = card.find_child("NewHighlight", true, false)
	assert(badge.is_visible_in_tree() == acquisition)
	assert(badge is Label and badge.text == "NEW" and badge.get_theme_constant("outline_size") == 0)
	var name_label = card.find_child("MetaLabel", true, false)
	assert(name_label.get_theme_constant("outline_size") == 0)
	assert(card.find_child("TitleLabel", true, false).get_theme_constant("outline_size") == 0)
	if acquisition:
		assert(badge.get_global_rect().end.y <= name_label.get_global_rect().position.y)
	assert(not card.find_child("RankLabel",true,false))
	assert(not card.find_child("TypeBadge",true,false))
	for label in card.find_children("*","Label",true,false):
		assert(not label.text.contains("재장전") and not label.text.contains("이동 사격"),label.text)
		if acquisition and card.find_child("Changes",true,false).is_ancestor_of(label):
			continue
		if label == name_label:
			continue
		for word in ["신규","보유","실버","골드","프리즘"]:
			assert(not label.text.contains(word),label.text)
		if card.find_child("Changes",true,false).is_ancestor_of(label):
			assert(not label.text.contains("피해"),label.text)


func press_swap():
	var p = current_scene.player
	var slot := 1 - int(p.active_weapon_slot)
	var event := InputEventMouseButton.new()
	event.position = Vector2(600,360)
	event.button_index = MOUSE_BUTTON_RIGHT if slot == 1 else MOUSE_BUTTON_LEFT
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await physics_frame
	await physics_frame
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await process_frame


func check_weapon_swap(hud, p):
	var swap = hud.weapon_swap
	var sound = root.get_node("Sfx")
	assert(sound._streams.weapon_switch.get_length() > 0.44)
	assert(sound._next_voice("weapon_switch") != sound._reload)
	var first = p.weapon_id
	assert(not swap.visible and p.equipped_weapon_ids().size() == 1)
	await press_swap()
	assert(not swap.visible and p.weapon_id == first)
	var second = "shotgun" if first != "shotgun" else "pierce_pistol"
	p._grant_offer_card("weapon:"+second)
	await choose()
	assert(p.weapon_id==first)
	await press_swap()
	for i in 65:
		await process_frame
	assert(not swap.visible and p.weapon_id == second)
	await press_swap()
	assert(swap.visible and p.weapon_id == first)
	assert(swap.incoming == AugmentCatalog.icon_texture("weapon:"+first))
	assert(swap.outgoing == AugmentCatalog.icon_texture("weapon:"+second))
	assert(swap.mouse_filter == Control.MOUSE_FILTER_IGNORE)
	assert(swap._orbit(0).x < 0 and swap._orbit(1).x > 0)
	assert(absf(swap._orbit(0.5).y) > 32)
	for i in 16:
		await process_frame
	assert(swap.modulate.a > 0.4 and swap.turn > 0.0 and swap.turn < 1.0)
	await press_swap()
	assert(swap.visible and p.weapon_id == second)
	assert(swap.incoming == AugmentCatalog.icon_texture("weapon:"+second))
	for i in 30:
		await process_frame
	assert(swap.turn == 1.0 and swap.visible)
	for i in 26:
		await process_frame
	assert(not swap.visible and not swap.is_processing())
	loadout.options.motion = false
	await press_swap()
	assert(swap.visible and swap.turn == 1.0 and p.weapon_id == first)
	hud._toggle_pause_modal()
	await process_frame
	await process_frame
	assert(not swap.visible)
	hud._toggle_pause_modal()
	loadout.options.motion = true
	print("PASS weapon swap")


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
		current_scene._open_synergies()
		await check_bounds(lang+"/elements")
		current_scene._open_training()
		await check_bounds(lang+"/training")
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
	current_scene._open_synergies()
	await screen("synergies")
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
	grid.get_node("taser").pressed.emit()
	assert(current_scene._pin=="shotgun" and current_scene._armory_id=="taser")
	await screen("pin")
	current_scene._open_selection("normal")
	current_scene._selection.find_child("rise_10",true,false).pressed.emit()
	await screen("summit")
	current_scene._tree_page("shotgun")
	await screen("tree")
	current_scene._start_run()
	await scene_changed
	await screen("offer")
	for card in current_scene.hud._card_roots:
		if card.visible:
			check_card(card,true)
	await choose()
	var p = current_scene.player
	p.buff_ms_left = 9
	p.shield_left = 4
	# Status icons refresh every 0.1 seconds.
	for i in 8:
		await process_frame
	await screen("hud")
	assert(current_scene.hud.strip.effects.size()>=2)
	assert(not current_scene.hud.help_label.visible)
	var hud = current_scene.hud
	assert(not hud.root.has_node("TopRight"))
	for label in [hud._top_timer,hud._top_kills]:
		assert(label.get_theme_stylebox("normal") is StyleBoxEmpty)
	await check_weapon_swap(hud, p)
	hud._on_passive_choice_offered(["lab:"+p.weapon_id+":power","oil_tank","sun_flare"])
	await screen("mixed")
	var cards = hud._card_roots
	check_card(cards[0],false)
	check_card(cards[1],true)
	check_card(cards[2],false)
	assert(not cards[0].find_child("Changes",true,false).visible)
	assert(cards[0].find_child("TitleLabel",true,false).text == "화력")
	assert(cards[2].find_child("DescLabel",true,false).text.find("12%") == -1)
	p.passives["oil_tank"] = 1
	hud._on_passive_choice_offered(["tune_oil_tank","lab:vitality","lab:"+p.weapon_id+":reload"])
	await screen("owned")
	for card in cards:
		check_card(card,false)
	assert(cards[0].find_child("TitleLabel",true,false).text == "대형 유조")
	assert(cards[1].find_child("MetaLabel",true,false).text.contains("생존"))
	assert(cards[2].find_child("DescLabel",true,false).text.contains("회복"))
	p.passives.erase("oil_tank")
	hud._on_passive_choice_offered(["lab:shotgun:coil","lab:shotgun:quake","lab:shotgun:swing"])
	await screen("tiers")
	check_card(cards[0],false)
	check_card(cards[1],false)
	assert(cards[0].find_child("Aura",true,false).kind == "gold")
	assert(cards[1].find_child("Aura",true,false).kind == "prism")
	hud._on_passive_choice_offered(["lab:"+p.weapon_id+":reach","lab:"+p.weapon_id+":speed","lab:"+p.weapon_id+":power"])
	await screen("stats")
	for card in cards:
		assert(card.find_child("MetaLabel",true,false).text.contains("1 / 4"))
		assert(not card.find_child("DescLabel",true,false).text.is_empty())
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
