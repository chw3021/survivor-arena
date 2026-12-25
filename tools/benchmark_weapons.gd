extends SceneTree
## Run with isolated APPDATA/XDG_DATA_HOME and --fixed-fps 60.
## Optional arguments after -- are shard index, shard count, seconds and "moving".

func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	call_deferred("run")


func run():
	var args := OS.get_cmdline_user_args()
	var shard := int(args[0]) if args.size() > 0 else 0
	var shards := int(args[1]) if args.size() > 1 else 1
	var seconds := int(args[2]) if args.size() > 2 else 30
	var moving := args.size() > 3 and args[3] == "moving"
	var loadout = root.get_node("Loadout")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.low = true
	loadout.options.motion = false
	root.get_node("Sfx").volume_master = 0
	var prefix := "moving" if moving else "weapons"
	var file := FileAccess.open("res://.godot/%s-%d.csv" % [prefix, shard], FileAccess.WRITE)
	file.store_csv_line(["weapon","silver","gold","prism","targets","seconds","dps"])
	var index := 0
	for wid in WeaponCatalog.pickable_ids():
		var bands := []
		for band in AugmentCatalog.BANDS:
			var choices := AugmentCatalog._filter_augments(wid, band, {}, loadout.completed)
			choices.sort()
			bands.append(choices)
		for silver in bands[0]:
			for gold in bands[1]:
				for prism in bands[2]:
					index += 1
					if (index - 1) % shards != shard:
						continue
					for count in ([1] if moving else [1, 4]):
						var dps = await measure(wid, [silver, gold, prism], count, seconds, moving)
						file.store_csv_line([wid,silver,gold,prism,str(count),str(seconds),str(dps)])
						file.flush()
	file.close()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	print("Benchmarked shard ", shard, " of ", shards, " across ", index, " builds")
	quit(0)


func measure(wid: String, traits: Array, count: int, seconds: int, moving: bool) -> float:
	var loadout = root.get_node("Loadout")
	var game = root.get_node("Game")
	loadout.practice = wid
	seed(1701)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	var field = current_scene.field
	var p = current_scene.player
	current_scene.hud.process_mode = Node.PROCESS_MODE_DISABLED
	current_scene.set_process(false)
	field.set_process(false)
	for id in traits:
		assert(id in AugmentCatalog._filter_augments(wid, p.current_meta_band(), p.augments, loadout.completed))
		p._grant_offer_card(id)
		for stat in ["stat_damage","stat_aspeed","stat_reload"]:
			p._grant_offer_card(AugmentCatalog.wstat_id(wid, stat))
	assert(p.meta_completed_bands == 3 and p.augments.size() == 3 and p.passives.is_empty())
	assert(is_equal_approx(p._weapon_damage_scale(), 1.3 * 1.65))
	p._reset_ammo()
	var origin: Vector2 = p.position
	var aim: Vector2 = p.get_aim_dir()
	# Keep the cursor on the first target for cursor-fired grenades.
	var camera = current_scene.camera
	camera.position_smoothing_enabled = false
	camera.offset += p.global_position + aim * 85 - p.get_global_mouse_position()
	camera.force_update_scroll()
	var offsets := [Vector2(85,0),Vector2(126,0),Vector2(104,-32),Vector2(104,32)]
	for i in field.targets.size():
		var e = field.targets[i][0]
		if i >= count:
			e.remove_from_group("enemies")
			e.queue_free()
			continue
		e.armor = DamageTypes.Armor.NONE
		e.position = origin + offsets[i].rotated(aim.angle())
		field.targets[i][1] = e.position
	seed(1701)
	var fire := InputEventMouseButton.new()
	fire.button_index = MOUSE_BUTTON_LEFT
	fire.position = root.get_mouse_position()
	fire.pressed = true
	Input.parse_input_event(fire)
	for frame in seconds * 60:
		game.elapsed = frame / 60.0
		p.position = origin
		if moving:
			var distance := 155.0 - 110.0 * cos(TAU * frame / 480.0)
			field.targets[0][1] = origin + aim * distance
			camera.offset += field.targets[0][1] - p.get_global_mouse_position()
			camera.force_update_scroll()
		for i in count:
			var e = field.targets[i][0]
			e.position = field.targets[i][1]
			e.hp = e.max_hp * (1.0 - fmod(frame / float(seconds * 60) + i * 0.25, 1.0))
		await physics_frame
	fire.pressed = false
	Input.parse_input_event(fire)
	assert(p.get_aim_dir().dot(aim) > 0.999)
	if p.has_aug("gl_delay"):
		assert(p.get_global_mouse_position().distance_to(field.targets[0][1]) < 1.0)
	var total := 0.0
	for damage in game.book.stats.damage.values():
		total += damage
	return total / seconds
