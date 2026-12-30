extends SceneTree

func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(60.0,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("run")


func mouse(pos: Vector2, down: bool):
	var event := InputEventMouseButton.new()
	event.position = pos
	event.global_position = pos
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func hover_word(label: Label, term: String) -> Vector2:
	var event := InputEventMouseMotion.new()
	var pos := label.get_character_bounds(label.text.find(term)).get_center()
	event.position = root.get_final_transform() * label.get_global_transform_with_canvas() * pos
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	for i in 4: await process_frame
	var tips = root.get_node("EffectTips")
	assert(tips._panel.visible and tips._current == term)
	return event.position


func press_one():
	for down in [true,false]:
		var key := InputEventKey.new()
		key.keycode = KEY_1
		key.pressed = down
		Input.parse_input_event(key)
		Input.flush_buffered_events()


func run():
	root.get_node("Loadout").options.motion = true
	root.get_node("Loadout").practice = "pierce_pistol"
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	var p = current_scene.player
	var hud = current_scene.hud
	mouse(Vector2(500, 300), true)
	await physics_frame
	assert(p._wants_fire())
	p.add_xp(p.xp_to_next)
	for i in 4:
		await process_frame
	assert(hud.passive_select.visible and p.choosing_passive)
	var pos: Vector2 = root.get_final_transform() * hud._card_buttons[1].get_global_rect().get_center()
	assert(hud._card_roots[0].get_node("CardBack").visible and hud._card_buttons[0].disabled)
	assert(hud._reroll_btn.disabled)
	hud._on_reroll_pressed()
	assert(not p.offer_rerolled)
	press_one()
	assert(p.choosing_passive)
	for i in 15: await process_frame
	assert(not hud._card_roots[0].get_node("CardBack").visible)
	assert(hud._card_roots[2].get_node("CardBack").visible and hud._card_roots[2].scale.x<0.95)
	for i in 22: await process_frame
	# 사격을 누른 채 UI가 열려도 클릭을 놓은 다음 새로 눌러야 한다.
	assert(hud._deal_elapsed < 0 and hud._card_buttons[1].disabled)
	mouse(pos, true)
	mouse(pos, false)
	for i in 2: await process_frame
	assert(hud.passive_select.visible and p.choosing_passive and not hud._card_buttons[1].disabled)
	mouse(pos, true)
	mouse(pos, false)
	await process_frame
	assert(not hud.passive_select.visible and not p.choosing_passive)
	p.add_xp(p.xp_to_next)
	for i in 4: await process_frame
	assert(hud.passive_select.visible)
	mouse(pos, true)
	mouse(pos, false)
	assert(hud.passive_select.visible and p.choosing_passive)
	for i in 36: await process_frame
	assert(not hud._reroll_btn.disabled)
	hud._reroll_btn.pressed.emit()
	assert(p.offer_rerolled and hud._card_buttons[0].disabled)
	for i in 5: await process_frame
	mouse(pos, true)
	press_one()
	for i in 36: await process_frame
	mouse(pos, false)
	for i in 2: await process_frame
	assert(hud.passive_select.visible and p.choosing_passive)
	press_one()
	await process_frame
	assert(not hud.passive_select.visible and not p.choosing_passive)
	await check_pause_menu()
	await check_gem_summary()
	print("Card and pause input passed")
	quit(0)


func check_pause_menu():
	root.get_node("Loadout").practice = ""
	root.size = Vector2i(1280, 720)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 5:
		await process_frame
	var hud = current_scene.hud
	hud._select_card(0)
	for i in 4: await process_frame
	assert(not current_scene.player.choosing_passive and current_scene.player.weapon_picked)
	current_scene.player.blessings = {"sun_flare":1}
	# A later field control can intercept GUI input despite a lower drawing order.
	var field_control := Control.new()
	hud.root.add_child(field_control)
	field_control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var esc := InputEventKey.new()
	esc.pressed = true
	esc.keycode = KEY_ESCAPE
	Input.parse_input_event(esc)
	Input.flush_buffered_events()
	for i in 6:
		await process_frame
	assert(hud._pause_open)
	assert(root.get_visible_rect().encloses(hud._pause_panel.get_global_rect()))
	var button = hud._pause_layer.find_child("PauseMainMenu", true, false)
	var pos: Vector2 = root.get_final_transform() * button.get_global_rect().get_center()
	mouse(pos, true)
	mouse(pos, false)
	for i in 6:
		await process_frame
	assert(current_scene.scene_file_path == "res://scenes/main_menu.tscn")
	current_scene._open_synergies()
	var guide = current_scene.find_child("ElementGuide",true,false)
	for i in 4: await process_frame
	assert(root.get_visible_rect().encloses(guide.get_global_rect()))
	var captions := []
	for label in guide.find_children("*","Label",true,false):
		captions.append(label.text)
		if label.text == "분광":
			await hover_word(label,"분광")
			assert(root.get_node("EffectTips")._body.text.contains("세 갈래"))
	for pair in guide.PAIRS:
		assert(pair[2] in captions and pair[3] in captions)
		assert(guide.pair(pair[1],pair[0]) == pair)


func hover_gems(row: Control, count := 12) -> String:
	var tip = current_scene.hud._gem_balloon
	var first := ""
	assert(row.get_child_count() == count)
	for gem in row.get_children():
		var event := InputEventMouseMotion.new()
		event.position = root.get_final_transform() * gem.get_global_rect().get_center()
		event.global_position = event.position
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		for i in 4:
			await process_frame
		assert(tip.is_visible_in_tree())
		assert(tip.scale == Vector2.ONE)
		assert(root.get_visible_rect().encloses(tip.get_global_rect()))
		assert(not tip.get_global_rect().intersects(row.get_global_rect()))
		var text := PackedStringArray()
		var bottom := 0.0
		for label in tip.find_children("*", "Label", true, false):
			assert(tip.get_global_rect().encloses(label.get_global_rect()))
			bottom = maxf(bottom, label.get_global_rect().end.y)
			text.append(label.text)
		assert(tip.get_global_rect().end.y - bottom < 32)
		var summary := " ".join(text)
		if first.is_empty():
			first = summary
		assert(first == summary)
	return first


func check_gem_summary():
	var loadout = root.get_node("Loadout")
	var game = root.get_node("Game")
	loadout.options.large = true
	loadout.options.motion = false
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 5:
		await process_frame
	var hud = current_scene.hud
	var p = current_scene.player
	hud._on_passive_choice_offered(["weapon:pierce_pistol"])
	assert(not hud._card_roots[0].get_node("CardBack").visible)
	assert(hud._card_buttons[0].disabled)
	for i in 16: await process_frame
	assert(not hud._card_buttons[0].disabled)
	var word := await hover_word(hud._card_roots[0].find_child("DescLabel",true,false),"감전")
	mouse(word,true)
	mouse(word,false)
	await process_frame
	assert(p.weapon_id == "pierce_pistol" and not root.get_node("EffectTips")._panel.visible)
	for i in 3: await process_frame
	assert(not p.choosing_passive)
	p.add_xp(p.xp_to_next)
	for i in 4: await process_frame
	assert(p.choosing_passive and p._active_offer_kind=="level")
	var gems = hud._card_roots[0].find_child("GemRow",true,false)
	assert(gems.visible and gems.get_child_count() == 4)
	hud._select_card(0)
	for item in ["lab:pierce_pistol:bore","lab:pierce_pistol:oil","lab:pierce_pistol:fan","lab:pierce_pistol:power","oil_tank","tune_oil_tank","weapon:shotgun","lab:shotgun:swing"]:
		p._grant_offer_card(item)
	assert(p.augments.size()==3 and p.passive_augments.size()==1)
	assert(game.book.suspend(current_scene))
	assert(game.book.prepare())
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	hud = current_scene.hud
	hud._toggle_pause_modal()
	for i in 6:
		await process_frame
	var slot: Control = hud._pause_weapon_row.get_child(0)
	var center := root.get_final_transform() * slot.get_global_rect().get_center()
	mouse(center,true)
	mouse(center,false)
	for i in 6: await process_frame
	assert(hud._pause_tip_layer.visible)
	assert(hud._pause_help.text.contains("좌클릭") and hud._pause_help.text.contains("우클릭"))
	assert(not hud.root.has_node("JointStatus"))
	var seen := false
	for label in hud._pause_tip_list.find_children("*","Label",true,false):
		if label.text.contains("감전"):
			await hover_word(label,"감전")
			seen = true
	assert(seen)
	hud._hide_pause_tip()
	var summary := await hover_gems(hud._pause_weapon_row.get_child(0).find_child("GemRow", true, false))
	for part in ["철갑탄","유막탄","삼중 사격","화력"]:
		assert(summary.count(part)==1, summary)
	summary = await hover_gems(hud._pause_passive_row.get_child(0).find_child("GemRow",true,false),1)
	assert(summary.count("대형 유조")==1,summary)
	hud._toggle_pause_modal()
	assert(not hud._gem_balloon.visible)
	var restored = current_scene.player
	assert(restored.lab.growth.rank_of("pierce_pistol","power")==1)
	hud._fill_card(0,"lab:pierce_pistol:power")
	assert(hud._card_roots[0].find_child("MetaLabel",true,false).text.contains("2 / 3"))
	hud._fill_card(0,"lab:shotgun:power")
	assert(hud._card_roots[0].find_child("MetaLabel",true,false).text.contains("1 / 3"))
	print("Gem hover and save/restore passed")
