extends SceneTree

## Field placement, single drop, regrowth and save round-trip. Run with isolated APPDATA.
var game
var loadout


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(35.0, true, false, true).timeout.connect(func(): quit(1))
	call_deferred("run")


func start(stage: String, scale: float):
	loadout.stage = stage
	loadout.map_scale = scale
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	await process_frame
	current_scene.hud._select_card(0)
	await process_frame
	assert(current_scene.player._active_offer_kind == "lab")
	current_scene.hud._select_card(0)
	assert(game.running)
	game.running = false


func run():
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	loadout.options.autosave = false
	loadout.options.guide = false
	loadout.options.low = true
	loadout.indoor_structures = true
	for scale in [0.0, 0.5, 1.6]:
		for stage in ["oval", "grid", "ew", "ns", "open", "room"]:
			await start(stage, scale)
			check_map(stage)
			if stage == "open" and scale == 0.5:
				await check_streaming()
	await check_save()
	loadout.indoor_structures = false
	await start("grid", 0.5)
	assert(get_node_count_in_group("world_props") == 0)
	game.book.discard(game.book.SLOT)
	print("Bushes OK")
	quit(0)


func check_map(stage: String):
	var bushes = get_nodes_in_group("world_props")
	assert(not bushes.is_empty(), stage)
	for bush in bushes:
		assert(bush.prop_kind == "bush" and not bush.indestructible)
		assert(bush.get_node("Sprite").texture.resource_path.ends_with("/bush.png"))
		var pos: Vector2 = bush.position
		if WorldWrap.is_boxed():
			assert(WorldWrap.clamp_box(pos, 75.0).is_equal_approx(pos))
		else:
			assert(WorldWrap.clamp_closed(pos, Vector2i.ZERO, 75.0).is_equal_approx(pos))
		for site in current_scene.field.sites:
			assert(pos.distance_to(site.pos) >= 48)
		for other in bushes:
			assert(other == bush or pos.distance_to(other.position) >= 110.0)
	for wall in get_nodes_in_group("lane_barriers"):
		assert(wall.indestructible and wall.prop_kind == "bush" and not wall.is_in_group("world_props"))


func check_streaming():
	var player = current_scene.player
	var bush = get_nodes_in_group("world_props")[0]
	var pos = bush.position
	bush.take_damage(5.0)
	player.position = WorldWrap.ROOM * 6
	current_scene._stream_around_player()
	await process_frame
	player.position = Vector2.ZERO
	current_scene._stream_around_player()
	await process_frame
	assert(get_nodes_in_group("world_props").any(func(b): return b.position == pos and b.hp == b.max_hp - 5.0))
	print("Bush room streaming OK")


func check_save():
	var bush = get_nodes_in_group("world_props")[0]
	var pos = bush.position
	bush.take_damage(999)
	bush.take_damage(999)
	await process_frame
	await process_frame
	assert(get_node_count_in_group("world_props") == 0)
	assert(get_node_count_in_group("xp_gems") == 1)
	var slots = current_scene._prop_field.snapshot().rooms[Vector2i.ZERO]
	var due = slots[0].due
	assert(due >= game.elapsed + 25 and due <= game.elapsed + 55)
	assert(game.book.suspend(current_scene))
	var data = game.book.read_data(game.book.SLOT)
	assert(data.field.loot[0].kind == "berry")
	data.field.loot[0].kind = "apple"
	assert(game.book.write_data(game.book.SLOT, data))
	assert(game.book.prepare())
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	game.running = false
	var props = current_scene._prop_field
	assert(props.snapshot().rooms[Vector2i.ZERO][0].due == due)
	assert(get_node_count_in_group("world_props") == 0)
	var berry = get_nodes_in_group("xp_gems")[0]
	assert(berry.kind == "berry" and berry._sprite.texture.resource_path.ends_with("/berry.png"))
	var player = current_scene.player
	player.hp = 1.0
	berry._collect()
	assert(is_equal_approx(player.hp, 1.0 + maxf(14.0, 0.12 * player.max_hp)))
	game.running = true
	game.elapsed = due - 0.1
	props._process(1.0)
	assert(get_node_count_in_group("world_props") == 0)
	game.running = false
	game.elapsed = due + 1.0
	props._process(1.0)
	assert(get_node_count_in_group("world_props") == 0)
	game.running = true
	props._process(1.0)
	assert(get_node_count_in_group("world_props") == 1)
	assert(get_nodes_in_group("world_props")[0].position.distance_to(pos) >= 56.0)
	print("Bush break, save, legacy berry, healing and regrowth OK")
