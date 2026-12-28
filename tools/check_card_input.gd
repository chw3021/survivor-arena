extends SceneTree

func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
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
	var guide = current_scene.find_child("SynergyGuide",true,false)
	assert(guide.buttons.size() == 9)
	var seen := {}
	for choice in guide.buttons:
		choice.pressed.emit()
		for i in 4: await process_frame
		var key: String = choice.get_meta("key")
		seen[key] = true
		var combo: Dictionary = guide.Catalog.data.combos[key]
		assert(root.get_visible_rect().encloses(guide.get_global_rect()))
		var found := false
		for label in guide.detail.find_children("*","Label",true,false):
			assert(not label.text.contains("합동 공격"))
			if label.text.contains(combo.name) and label.text.contains(combo.skill):
				await hover_word(label,combo.skill)
				assert(root.get_node("EffectTips")._foot.text.contains("실버"))
				found = true
		assert(found)
	assert(seen.size() == 6)


func hover_gems(row: Control) -> String:
	var tip = current_scene.hud._gem_balloon
	var first := ""
	assert(row.get_child_count() == 4)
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
	var word := await hover_word(hud._card_roots[0].find_child("DescLabel",true,false),"냉정 계열")
	mouse(word,true)
	mouse(word,false)
	await process_frame
	assert(not hud.passive_select.visible and not root.get_node("EffectTips")._panel.visible)
	assert(p.weapon_id == "pierce_pistol")
	p._grant_offer_card("pp_precise_load")
	for item in ["stat_damage", "stat_damage", "stat_reload"]:
		p._grant_offer_card(AugmentCatalog.wstat_id("pierce_pistol", item))
	# Empty gems after promotion still show the previous tier. Clicking one
	# selects the card and must never add the unchosen trait to the tooltip.
	hud._on_passive_choice_offered(["pp_dual"])
	for i in 16: await process_frame
	var gems = hud._card_roots[0].find_child("GemRow", true, false)
	var summary := await hover_gems(gems)
	assert(summary.contains("정밀장전") and not summary.contains("쌍권총"), summary)
	assert(summary.count("피해량") == 1 and summary.contains("+10%"), summary)
	var checked := false
	for label in hud._gem_balloon.find_children("*","Label",true,false):
		if label.text.contains("치명타"):
			await hover_word(label,"치명타")
			checked = true
	assert(checked and hud._gem_balloon.visible)
	var pos = root.get_final_transform() * gems.get_child(3).get_global_rect().get_center()
	mouse(pos, true)
	mouse(pos, false)
	assert(not hud._gem_balloon.visible and not hud.passive_select.visible)
	for item in ["stat_aspeed", "stat_ammo", "stat_range", "pp_style",
			"stat_crit_dmg", "stat_damage", "stat_aspeed"]:
		p._grant_offer_card(AugmentCatalog.wstat_id("pierce_pistol", item) if item.begins_with("stat_") else item)
	current_scene.field.replace_trait("pp_ricochet", "pp_precise_load")
	p._grant_offer_card("auto_mine")
	for item in ["am_chain", "dmg", "dmg", "dmg", "am_cluster", "area", "cd", "cd", "am_nuke"]:
		p._grant_offer_card(AugmentCatalog.pstat_id("auto_mine", item) if item in ["dmg", "cd", "area"] else item)
	p._grant_offer_card("weapon:shotgun")
	p._grant_offer_card("sg_frag")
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
	assert(hud._pause_help.text.contains("처형인") and hud._pause_help.text.contains("사형 선고"))
	assert(not hud.root.has_node("JointStatus"))
	var seen := false
	for label in hud._pause_tip_list.find_children("*","Label",true,false):
		if label.text.contains("냉정"):
			await hover_word(label,"냉정 계열")
			seen = true
	assert(seen)
	hud._hide_pause_tip()
	summary = await hover_gems(hud._pause_weapon_row.get_child(0).find_child("GemRow", true, false))
	assert(not summary.contains("정밀장전") and not summary.contains("파편탄"))
	for part in ["도비탄", "쌍권총", AugmentCatalog.get_by_id("pp_style").name, "피해량 +25%", "공격 속도 +25%", "장탄수 +10발",
			"재장전 시간 -5%", "사거리·범위 +10%", "치명타 배율 ×2.50"]:
		assert(summary.count(part) == 1, summary)
	summary = await hover_gems(hud._pause_passive_row.get_child(0).find_child("GemRow", true, false))
	for part in ["연쇄 기폭", "집속 지뢰", "전술핵 지뢰", "피해량 +15%", "쿨타임 -20%", "공격 범위 +10%"]:
		assert(summary.count(part) == 1, summary)
	hud._toggle_pause_modal()
	assert(not hud._gem_balloon.visible)
	var restored = current_scene.player
	restored.support_stat_bonus.auto_mine.cd = 0.60
	hud._fill_card(0,"pstat:auto_mine:cd")
	var preview: Label = hud._card_roots[0].find_child("DescLabel",true,false)
	assert(preview.text.contains("-65%") and preview.text.contains("10%"),preview.text)
	restored.support_stat_bonus.auto_mine.cd = 0.75
	var capped := str(hud._stat_value("cd","auto_mine",0.75))
	assert(capped.contains("-65%") and capped.contains("10%"),capped)
	print("Gem hover and save/restore passed")
