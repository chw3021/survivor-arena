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
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	print("Card input passed")
	quit(0)
