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
