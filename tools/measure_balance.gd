extends SceneTree
## Run via tools/measure_balance.py. Exercise the live range, including projectile
## flight, charged fire, reloads and delayed support damage at a fixed physics rate.

const OFFSETS := [Vector2(85, 0), Vector2(126, 0), Vector2(104, -32), Vector2(104, 32)]
const MAIN_STATS := ["stat_damage", "stat_aspeed", "stat_reload"]
const SUPPORT_TRIGGER := "pierce_pistol"
const RUN_SEED := 1701


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	call_deferred("run")


# The first available non-unlock trait in catalog order is a reproducible
# reference build. Use actual offer pools so mutexes and rank limits still apply.
func build_path(id: String, support: bool) -> Array[String]:
	var result: Array[String] = []
	var owned := {}
	for band in AugmentCatalog.BANDS:
		var valid := AugmentCatalog._filter_passive_augments_for(id, band, owned) if support else AugmentCatalog._filter_augments(id, band, owned)
		var options := AugmentCatalog.CHOICES.filter(func(card): return card.id in valid and not card.has("unlock"))
		assert(not options.is_empty(), "%s / %s has no reference trait" % [id, band])
		var trait_id: String = options[0].id
		result.append(trait_id)
		owned[trait_id] = 1
		if support:
			var keys := AugmentCatalog.support_stat_keys(id)
			# The drone has no cooldown card. Same-tier repeats are legal.
			for key in ["dmg", "cd" if "cd" in keys else "dmg", "area"]:
				assert(key in keys)
				result.append(AugmentCatalog.pstat_id(id, key))
		else:
			for stat in MAIN_STATS:
				assert(stat in AugmentCatalog.weapon_stat_pool(id))
				result.append(AugmentCatalog.wstat_id(id, stat))
	return result


func run() -> void:
	var args := OS.get_cmdline_user_args()
	var shard := int(args[0])
	var shards := int(args[1])
	var seconds := int(args[2])
	assert(Engine.physics_ticks_per_second == int(args[3]))
	var loadout = root.get_node("Loadout")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.low = true
	loadout.options.motion = false
	loadout.options.flash = false
	loadout.numbers = 0
	root.get_node("Sfx").volume_master = 0
	var jobs := [{"id": "pistol", "kind": "starter"}]
	for id in WeaponCatalog.pickable_ids():
		jobs.append({"id": id, "kind": "main"})
	for item in PassiveCatalog.PASSIVES:
		jobs.append({"id": item.id, "kind": "support"})

	for i in range(shard, jobs.size(), shards):
		var row: Dictionary = jobs[i]
		var id: String = row.id
		var support: bool = row.kind == "support"
		var item := PassiveCatalog.get_by_id(id) if support else WeaponCatalog.get_by_id(id)
		row.name = item.name
		row.icon = ("augments/" if support else "held/") + id + ".png"
		row.picks = []
		row.single = []
		row.multi = []
		var path: Array[String] = []
		if row.kind != "starter":
			path = build_path(id, support)
		for card in path:
			var title: String = AugmentCatalog.get_by_id(card).name
			row.picks.append(title.trim_prefix(item.name + (" " if support else " - ")))
		if row.kind != "starter":
			row.base = {"single":await measure(id,[],support,1,seconds),
				"multi":await measure(id,[],support,OFFSETS.size(),seconds)}
		for level in range(1, maxi(1, path.size()) + 1):
			var cards := path.slice(0, level)
			row.single.append(await measure(id, cards, support, 1, seconds))
			row.multi.append(await measure(id, cards, support, OFFSETS.size(), seconds))
		print(id, " ", row.single, " ", row.multi)
	var file := FileAccess.open("user://weapons.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(jobs))
	file.close()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	quit(0)


func measure(id: String, cards: Array, support: bool, count: int, seconds: int) -> float:
	var loadout = root.get_node("Loadout")
	var game = root.get_node("Game")
	loadout.practice = SUPPORT_TRIGGER if support else id
	seed(RUN_SEED)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	var p = current_scene.player
	var field = current_scene.field
	current_scene.hud.process_mode = Node.PROCESS_MODE_DISABLED
	current_scene.set_process(false)
	field.set_process(false)
	assert(p.weapon_id == loadout.practice)
	if support:
		p._grant_offer_card(id)
	for card in cards:
		p._grant_offer_card(card)
	var fills: Array = p.support_band_fills(id) if support else p.weapon_band_fills()
	assert(fills.reduce(func(total, n): return total + n, 0) == cards.size(), id + " failed to apply cards")
	# Card setup itself can reload. Start every sample on magazine one,
	# especially for the rifle's random capacity and seventh-magazine bonus.
	seed(RUN_SEED)
	p.magazine_count = 0
	p._reset_ammo()
	var origin: Vector2 = p.position
	var aim: Vector2 = p.get_aim_dir()
	var camera = current_scene.camera
	camera.position_smoothing_enabled = false
	camera.offset += p.global_position + aim * OFFSETS[0].x - p.get_global_mouse_position()
	camera.force_update_scroll()
	for i in field.targets.size():
		var e = field.targets[i][0]
		if i >= count:
			e.remove_from_group("enemies")
			e.queue_free()
			continue
		e.position = origin + OFFSETS[i].rotated(aim.angle())
		field.targets[i][1] = e.position
	seed(RUN_SEED)
	var fire := InputEventMouseButton.new()
	fire.button_index = MOUSE_BUTTON_LEFT
	fire.position = root.get_mouse_position()
	fire.pressed = true
	Input.parse_input_event(fire)
	var frames := seconds * Engine.physics_ticks_per_second
	for frame in frames:
		game.elapsed = float(frame) / Engine.physics_ticks_per_second
		p.position = origin
		for i in count:
			var e = field.targets[i][0]
			e.position = field.targets[i][1]
			# Exercise HP thresholds without killing the range dummies.
			e.hp = e.max_hp * (1.0 - fmod(float(frame) / frames + i * 0.25, 1.0))
		await physics_frame
	fire.pressed = false
	Input.parse_input_event(fire)
	assert(p.get_aim_dir().dot(aim) > 0.999)
	assert(p.get_global_mouse_position().distance_to(field.targets[0][1]) < 1.0)
	var damage: Dictionary = game.book.stats.damage
	if support:
		return snappedf(float(damage.get(id, 0.0)) / seconds, 0.1)
	var total := 0.0
	for amount in damage.values():
		total += amount
	return snappedf(total / seconds, 0.1)
