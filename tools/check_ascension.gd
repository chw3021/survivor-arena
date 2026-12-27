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
		assert(game.running and p.weapon_picked)
		p._tick_timers(2.1) # Let any opening attack speed bonus expire before the oasis.
		check_chest(level >= 2)
		check_storm(level >= 3)
		check_oasis(level >= 4)
		check_merchant(level >= 5)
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


func check_oasis(active: bool):
	var site = field.sites[3]
	p.position = site.pos
	p.hp = p.max_hp * 0.2
	field.nearby = 3
	field.interact()
	if active:
		assert(field.panel.visible and not game.running)
		field.close()
		assert(game.running and not site.used and site.remaining == 0)
		assert(is_equal_approx(p.hp, p.max_hp * 0.2) and p.buff_as_left == 0)
		field.nearby = 3
		field.interact()
		field.panel.find_child("OasisHeal", true, false).pressed.emit()
		assert(game.running and site.used and site.remaining == 90)
		assert(is_equal_approx(p.hp, p.max_hp * 0.6))
		assert(p.buff_as_left == 0 and p.attack_speed_mul == 1.0)
		# Use the renewed oasis to choose haste with health still missing.
		field._process(90.0)
		assert(not site.used and field.nearby == 3)
		field.interact()
		field.panel.find_child("OasisHaste", true, false).pressed.emit()
	assert(game.running and not field.panel.visible and site.used and site.remaining == 90)
	assert(is_equal_approx(p.hp, p.max_hp * 0.6))
	assert(p.buff_as_left == 20 and is_equal_approx(p.attack_speed_mul, 1.45))


func offer_at(price: int) -> Button:
	for btn in field.panel.find_children("*", "Button", true, false):
		if btn.text.ends_with("%d G" % price):
			return btn
	return null


func check_merchant(active: bool):
	var equipment := 30 if active else 25
	var swap := 20 if active else 15
	p.add_gold(equipment + swap - p.gold)
	field.shop()
	var old = p.augments.keys()[0]
	var replace = offer_at(swap)
	assert(replace != null and not replace.disabled)
	replace.pressed.emit()
	assert(p.gold == equipment and not p.augments.has(old) and p.augments.size() == 1)
	var buy = offer_at(equipment)
	assert(buy != null and not buy.disabled)
	buy.pressed.emit()
	assert(p.gold == 0 and p.weapons_picked_count == 2)
	assert(offer_at(swap).disabled)
	field.close()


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
