extends SceneTree
## Compare individual support traits at identical rank and damage. Run at 60 fixed FPS.

class Target extends Node2D:
	var hp := 100.0
	var max_hp := 100.0
	var ward := false
	var hits := 0
	var damage := 0.0
	var impulse := 0.0
	var slow := 0.0
	var marks := 0
	var first := -1
	var start: Vector2

	func take_damage(amount, _from, _type, _emp, knock, _source):
		var numbers = get_tree().root.get_node("DmgNumbers")
		damage += amount / (1.75 if numbers.pending_crit else 1.0)
		numbers.pending_crit = false
		impulse += knock
		hits += 1
		if first < 0:
			first = Engine.get_physics_frames()

	func apply_slow(seconds, mul):
		slow += seconds * (1.0 - mul)

	func show_mark(_kind, _seconds):
		marks += 1


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	call_deferred("run")


func measure(sid: String, traits: Array) -> Dictionary:
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var p = load("res://scenes/player.tscn").instantiate()
	scene.add_child(p)
	p.set_physics_process(false)
	p.position = Vector2(240, 200)
	p.facing = Vector2.RIGHT
	var bonus := 0.0
	for id in traits:
		p._grant_offer_card(id)
		var def := AugmentCatalog.get_by_id(id)
		assert(p.has_support_effect(sid, def.effect))
		bonus += AugmentCatalog.trait_damage(def.tier)
	p.passives[sid] = 1
	p._ensure_support_meta(sid).completed = 3
	# Equalise the generic trait boost so only the unique effect can change the result.
	p.support_stat_bonus[sid] = {"dmg": 1.65 / (1.0 + bonus) - 1.0, "area": 0.3}
	assert(is_equal_approx(p.support_power(sid), 1.45 * 1.65))
	var offsets := [Vector2(42, 12), Vector2(85, 0), Vector2(120, 0), Vector2(175, 0),
		Vector2(230, 0), Vector2(290, 0), Vector2(385, 0), Vector2(470, 0), Vector2(580, 0)]
	for i in 12:
		offsets.append(Vector2.from_angle(i * TAU / 12) * (95 + 19 * (i % 5)))
	var targets := []
	for offset in offsets:
		var e := Target.new()
		scene.add_child(e)
		e.add_to_group("enemies")
		e.position = p.position + offset
		e.start = e.position
		if targets.is_empty():
			e.hp = 25
		elif targets.size() == 2:
			e.hp = 10
		targets.append(e)
	seed(1801)
	if sid == "mortar_support" and traits.is_empty():
		var points = p._mortar_ring_points(3)
		assert(points.size() == 3 and points[0].is_equal_approx(targets[0].global_position))
		seed(1801)
	var start := Engine.get_physics_frames()
	p._tick_passives(0.0)
	if AugmentCatalog.support_uses_shot_interval(sid):
		for i in p.shot_interval_state(sid).every:
			p._on_attack_fired(p._current_weapon())
		p._try_consume_er_at(p.position + Vector2(85, 0))
	var frames := 204 if sid in ["combat_drone", "auto_turret", "tesla_coil"] else 110
	for i in frames:
		await physics_frame
	var result := {"hits":0, "damage":0.0, "knock":0.0, "slow":0.0, "marks":0, "pull":0.0,
		"targets":[], "first":[], "lifetime":0.0}
	for e in targets:
		result.hits += e.hits
		result.damage += e.damage
		result.knock += e.impulse
		result.slow += e.slow
		result.marks += e.marks
		result.pull += e.position.distance_to(e.start)
		result.targets.append(e.hits)
		result.first.append(e.first - start if e.first >= 0 else -1)
	for unit in scene.get_children():
		if "lifetime" in unit:
			result.lifetime += unit.lifetime
	for key in ["damage", "pull", "knock", "slow", "lifetime"]:
		result[key] = snappedf(result[key], 0.01)
	scene.queue_free()
	await process_frame
	await process_frame
	return result


func check_triggers():
	var p = load("res://scenes/player.tscn").instantiate()
	root.add_child(p)
	p.set_physics_process(false)
	for sid in AugmentCatalog.SHOT_INTERVAL_SUPPORTS:
		p.passives[sid] = 1
		p._ensure_support_meta(sid).completed = 3
		p.support_stat_bonus[sid] = {"cd": 0.3}
		assert(p.shot_interval_state(sid).every == 1)
		assert(p._shot_support_ready(sid))
		assert(not p._shot_support_ready(sid))
	p._tick_passives(0.61)
	assert(p._shot_support_ready("emp_shockwave"))
	assert(not p._shot_support_ready("explosive_rounds"))
	p._tick_passives(0.05)
	assert(p._shot_support_ready("explosive_rounds"))
	for id in ["es_nova", "es_blackout"]:
		p.passive_augments[id] = 1
		assert(is_equal_approx(p._emp_radius(1.0), 121.5))
		p.passive_augments.erase(id)
	p.passive_augments = {"es_nova":1, "es_blackout":1}
	assert(is_equal_approx(p._emp_radius(1.0), 153.0))
	p.free()


func run():
	var loadout = root.get_node("Loadout")
	loadout.options.low = true
	loadout.options.motion = false
	loadout.practice = "pierce_pistol"
	root.get_node("Sfx").volume_master = 0.0
	root.get_node("Game").reset()
	check_triggers()
	var failed := []
	var count := 0
	var results := {}
	for support in PassiveCatalog.PASSIVES:
		var sid: String = support.id
		var base := await measure(sid, [])
		assert(base.hits > 0)
		results[sid] = base
		for d in AugmentCatalog.CHOICES:
			if d.get("support") != sid or d.kind != "passive_augment":
				continue
			var observed := await measure(sid, [d.id])
			results[d.id] = observed
			var changed := []
			for key in base:
				if base[key] != observed[key]:
					changed.append(key)
			print(d.id, " ", changed)
			if changed.is_empty():
				failed.append(d.id)
			count += 1
	var both := await measure("auto_mine", ["am_chain", "am_cluster"])
	assert(both.hits == results.am_chain.hits + results.am_cluster.hits - results.auto_mine.hits)
	assert(results.ss_focus.first[2] < results.ss_focus.first[0])
	assert(results.ss_horizon.first[0] == -1 and results.ss_horizon.hits > 0)
	assert(results.ss_cool.slow > 0 and results.ss_mark.marks > 0)
	assert(results.cd_cool.marks > 0 and results.cd_cool.hits > results.combat_drone.hits)
	assert(results.at_bastion.lifetime > results.auto_turret.lifetime)
	assert(results.tc_reactor.lifetime > results.tesla_coil.lifetime)
	assert(results.am_seek.pull > 0 and results.am_barrage.slow > 0)
	var file := FileAccess.open("res://.godot/trait-results.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(results))
	file.close()
	print("Checked ", count, " support traits. No effect: ", failed)
	quit(0 if failed.is_empty() and count == 90 else 1)
