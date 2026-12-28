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


func run():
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
	# Expire the time guard while still firing. Even a repeated down must be ignored.
	hud._card_mouse_unlock_at = 0
	await process_frame
	await process_frame
	mouse(pos, true)
	mouse(pos, false)
	await process_frame
	await process_frame
	assert(hud.passive_select.visible and p.choosing_passive)
	mouse(pos, true)
	mouse(pos, false)
	await process_frame
	assert(not hud.passive_select.visible and not p.choosing_passive)
	p.add_xp(p.xp_to_next)
	for i in 4:
		await process_frame
	assert(hud.passive_select.visible)
	mouse(pos, true)
	mouse(pos, false)
	assert(hud.passive_select.visible and p.choosing_passive)
	var key := InputEventKey.new()
	key.keycode = KEY_1
	key.pressed = true
	Input.parse_input_event(key)
	Input.flush_buffered_events()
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
	hud._select_card(0)
	p._grant_offer_card("pp_precise_load")
	for item in ["stat_damage", "stat_damage", "stat_reload"]:
		p._grant_offer_card(AugmentCatalog.wstat_id("pierce_pistol", item))
	# Empty gems after promotion still show the previous tier. Clicking one
	# selects the card and must never add the unchosen trait to the tooltip.
	hud._on_passive_choice_offered(["pp_dual"])
	hud._card_mouse_unlock_at = 0
	for i in 5:
		await process_frame
	var gems = hud._card_roots[0].find_child("GemRow", true, false)
	var summary := await hover_gems(gems)
	assert(summary.contains("정밀장전") and not summary.contains("쌍권총"), summary)
	assert(summary.count("피해량") == 1 and summary.contains("+10%"), summary)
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
	summary = await hover_gems(hud._pause_weapon_row.get_child(0).find_child("GemRow", true, false))
	assert(not summary.contains("정밀장전") and not summary.contains("파편탄"))
	for part in ["도비탄", "쌍권총", "본질보다는 스타일", "피해량 +25%", "공격 속도 +25%", "장탄수 +10발",
			"재장전 시간 -5%", "사거리·범위 +10%", "치명타 배율 ×1.75 → ×2.50"]:
		assert(summary.count(part) == 1, summary)
	summary = await hover_gems(hud._pause_passive_row.get_child(0).find_child("GemRow", true, false))
	for part in ["연쇄 기폭", "집속 지뢰", "전술핵 지뢰", "피해량 +15%", "쿨타임 -20%", "공격 범위 +10%"]:
		assert(summary.count(part) == 1, summary)
	hud._toggle_pause_modal()
	assert(not hud._gem_balloon.visible)
	print("Gem hover and save/restore passed")
