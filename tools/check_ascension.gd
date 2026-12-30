extends SceneTree
## Check each cumulative rule at its threshold, before it, and in unrelated modes.

var game
var field
var battle
var p


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(90.0, true, false, true).timeout.connect(func(): quit(1))
	call_deferred("run")


func run():
	game = root.get_node("Game")
	var loadout = root.get_node("Loadout")
	loadout.options.autosave = false
	loadout.options.guide = false
	loadout.options.low = true
	loadout.stage = "oval"
	loadout.perk = ""
	loadout.completed.clear()
	seed(973)
	for id in ["", "fragile"] + loadout.ASCENSIONS:
		var level: int = loadout.ASCENSIONS.find(id) + 1
		loadout.trial = id
		change_scene_to_file("res://scenes/main.tscn")
		await scene_changed
		await process_frame
		await process_frame
		field = current_scene.field
		battle = field.battle
		p = current_scene.player
		assert(current_scene.hud._offer_ids.size() == (2 if level >= 6 else 3))
		current_scene.hud._select_card(0)
		await process_frame
		assert(p._active_offer_kind == "lab")
		assert(current_scene.hud._offer_ids.size() == (2 if level >= 6 else 3))
		current_scene.hud._select_card(0)
		assert(game.running and p.weapon_picked)
		check_chest(level >= 2)
		check_storm(level >= 3)
		check_recovery(level >= 4)
		check_altar(level >= 5)
		check_dash(level >= 8)
		check_embers(level >= 9)
		check_boss(level >= 7)
		print("Difficulty rules passed: ", id if id != "" else "base")
		if level > 0:
			loadout.completed.append(id)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	quit(0)


func count_hazards(kind: String) -> int:
	return battle.hazards.filter(func(h): return h.kind == kind).size()


func check_chest(active: bool):
	p.position = field.sites[1].pos
	for wave in 4:
		p.position.x += 5.0
		field._defend_chest(0.1 if wave == 0 else 2.9)
		if active:
			assert(battle.hazards.back().pos == p.global_position)
		# Staying inside should not produce another trap until the next wave.
		field._defend_chest(0.1)
		assert(count_hazards("봉인 함정") == (wave + 1 if active else 0))
	battle.hazards.clear()


func check_storm(active: bool):
	game.storm = true
	battle._tick_storm(0.1)
	assert(count_hazards("회오리") == (3 if active else 0))
	battle._tick_storm(4.8)
	assert(count_hazards("회오리") == (3 if active else 0))
	battle._tick_storm(0.2)
	assert(count_hazards("회오리") == (6 if active else 0))
	game.storm = false
	battle.hazards.clear()
	battle._tick_storm(6.0)
	assert(battle.hazards.is_empty())


func check_recovery(active: bool):
	p.hp = 10.0
	p.add_xp(p.xp_to_next)
	assert(p.hp == (16.0 if active else 18.0))
	assert(p.get_pause_combat_stats().recovery == p.hp - 10.0)
	p._offer_passive_choice_if_needed()
	current_scene.hud._select_card(0)
	if p.weapons_picked_count == 2:
		p._offer_passive_choice_if_needed()
		assert(p.choosing_passive and p._active_offer_kind == "lab" and p.lab.growth.grade == 0)
		current_scene.hud._select_card(0)
	assert(game.running)


func check_altar(active: bool):
	var cost: float = p.max_hp * (0.30 if active else 0.20)
	field.nearby = field.Site.ALTAR
	p.hp = cost
	field.interact()
	assert(not field.sites[0].used and p.hp == cost)
	p.hp = p.max_hp
	field.interact()
	assert(field.sites[0].used and is_equal_approx(p.hp, p.max_hp - cost))
	p._offer_passive_choice_if_needed()
	assert(not p.can_reroll_offer() and not current_scene.hud._reroll_btn.visible)
	current_scene.hud._select_card(0)
	assert(game.running)


func check_dash(active: bool):
	p._try_dash()
	assert(p.dash_left > 0 and battle.hazards.is_empty())
	p._tick_timers(p.dash_duration * 0.5)
	p.position.x += 25.0
	p._tick_timers(p.dash_duration)
	assert(p.dash_left == 0)
	if active:
		assert(battle.hazards.back().pos == p.global_position)
	p._tick_timers(0.1)
	assert(count_hazards("대시 낙인") == (1 if active else 0))
	battle.hazards.clear()


func check_embers(active: bool):
	# Several enemies dying together can trigger at most one ember every 0.4 s.
	var enemy = get_first_node_in_group("enemies")
	seed(284)
	for delta in [0.0, 0.39, 0.02]:
		battle._process(delta)
		for i in 160:
			battle._slain(enemy)
		var expected := 2 if delta == 0.02 else 1
		assert(count_hazards("잔불") == (expected if active else 0))
	battle.hazards.clear()


func check_boss(active: bool):
	battle.begin(1, p.global_position + Vector2(200, 0))
	battle.cooldown = 0.0
	battle.tick_boss(0.01)
	assert(is_equal_approx(battle.cooldown, 3.45 * (0.78 if active else 1.0)))
	assert(count_hazards("태양 낙인") == (1 if active else 0))
