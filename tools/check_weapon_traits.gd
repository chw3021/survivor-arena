extends SceneTree
## Run like check_dps.gd with isolated storage and --fixed-fps 60.
## Measure each trait against its weapon without the common damage bonus.

class Target extends CharacterBody2D:
	var ward := false
	var hp := 30000.0
	var max_hp := 100000.0
	var vuln_left := 0.0
	var hits := 0
	var damage := 0.0
	var force := 0.0
	var stun := 0.0
	var slow := 0.0
	var marks := 0
	var first := -1
	var start: Vector2

	func take_damage(amount, _from, _dtype, _emp, impulse, _source):
		hits += 1
		damage += amount
		hp -= amount
		force += impulse
		if first < 0:
			first = Engine.get_physics_frames()
		get_tree().root.get_node("DmgNumbers").pending_crit = false

	func show_mark(_kind, _time):
		marks += 1

	func apply_slow(seconds, mul):
		slow += seconds * (1.0 - mul)

	func apply_stun(seconds):
		stun += seconds


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(1600,true,false,true).timeout.connect(func():quit(1))
	call_deferred("run")


func measure(wid: String, ids: Array, sustained := false) -> Dictionary:
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var p = load("res://scenes/player.tscn").instantiate()
	scene.add_child(p)
	p.set_physics_process(false)
	p.get_node("Camera2D").enabled = false
	p._equip_run_weapon(wid)
	p.position = Vector2(-85, 0)
	p.facing = Vector2.RIGHT
	var bonus := 0.0
	for id in ids:
		p._grant_offer_card(id)
		assert(p.has_aug(id))
		bonus += AugmentCatalog.trait_damage(AugmentCatalog.get_by_id(id).tier)
	p.stat_bonus_pct.stat_damage = 1.0 / (1.0 + bonus) - 1.0
	assert(is_equal_approx(p._weapon_damage_scale(), 1.0))
	p.hp = p.max_hp * 0.4
	p.velocity = Vector2.RIGHT * 100
	var targets := []
	for offset in [Vector2(50,0),Vector2(82,0),Vector2(114,0),Vector2(146,0),Vector2(178,0),
			Vector2(215,0),Vector2(259,0),Vector2(305,0),Vector2(405,0),Vector2(495,0),
			Vector2(85,32),Vector2(105,-30),Vector2(180,25),Vector2(242,-60)]:
		var e := Target.new()
		var collider := CollisionShape2D.new()
		collider.shape = CircleShape2D.new()
		collider.shape.radius = 10
		e.collision_layer = 2
		e.collision_mask = 0
		e.add_child(collider)
		scene.add_child(e)
		e.add_to_group("enemies")
		e.position = p.position + offset
		# At point-blank range both grenade speeds hit on the same physics tick.
		if wid == "grenade_launcher":
			e.position.x += 50.0
		e.start = e.position
		targets.append(e)
	await physics_frame
	seed(1711)
	p._reset_ammo()
	var result := {"sheet":p.sheet(), "charge":p._charge_time() if p._is_charge_weapon() else 0.0,
		"initial":p.ammo_left, "opening":p.attack_speed_mul}
	p.ammo_left = 1
	Input.action_press("move_right")
	p._handle_movement(0.016)
	Input.action_release("move_right")
	result.speed = p.velocity.length()
	for frame in 500:
		p._tick_weapon_idle(1.0/60.0)
	result.idle = p.ammo_left
	result.momentum = p.momentum_stacks
	p.velocity = Vector2.ZERO
	result.stationary = snappedf(p._current_weapon().damage, 0.001)
	seed(1801)
	p._reset_ammo()
	p.magazine_count = 7
	var start := Engine.get_physics_frames()
	# Charge through the normal input path for spotter and repeater.
	var fire := InputEventMouseButton.new()
	fire.button_index = MOUSE_BUTTON_LEFT
	fire.pressed = true
	Input.parse_input_event(fire)
	Input.flush_buffered_events()
	for frame in (1800 if sustained else 180):
		if frame == 100 and not sustained:
			p.ammo_left = 1
			p.reload_left = 0
			p.attack_cooldown_left = 0
		p._tick_timers(1.0/60.0)
		p._handle_actions(1.0/60.0)
		if p.has_aug("lz_repeater"):
			var interval := 3 if p.has_aug("lz_cool") or p.has_aug("lz_sun") else 4
			assert(p.repeater_shots == p.attack_count % interval)
		p._tick_passives(1.0/60.0)
		await physics_frame
	fire.pressed = false
	Input.parse_input_event(fire)
	Input.flush_buffered_events()
	result.shots = p.attack_count
	result.heal = p.hp
	result.heat = p.overheat_stacks
	result.focus = p.focus_stacks
	p.ammo_left = 1
	p.reload_left = 0
	p.facing = Vector2.RIGHT
	seed(72)
	p._try_dash()
	result.dash = [p.dash_cd_left,p.ammo_left,p.buff_as_left,p.attack_speed_mul,p.move_speed_mul,p.next_shot_guaranteed_crit]
	for attempt in 16:
		if not p.has_aug("ar_bullettime") or p.bullet_time_left > 0.0:
			break
		p.dash_left = 0
		p.dash_cd_left = 0
		p._try_dash()
	result.bullet_time = p.bullet_time_left
	for frame in 100:
		await physics_frame
	result.hits = []
	result.first = []
	result.damage = 0.0
	result.control = 0.0
	for e in targets:
		result.hits.append(e.hits)
		result.first.append(e.first - start if e.hits else -1)
		result.damage += e.damage
		result.control += e.slow + e.stun + e.marks + e.force + e.vuln_left + e.position.distance_to(e.start)
	result.damage = snappedf(result.damage, 0.001)
	result.control = snappedf(result.control, 0.001)
	# Lethal shot with a nearby witness. Launcher kills go through their actual AoE.
	p.position = Vector2(-85, 0)
	p.ammo_left = 1
	p.reload_left = 1.0
	var victim = targets[0]
	var witness = targets[1]
	victim.position = victim.start
	witness.position = witness.start
	victim.hp = 1.0
	var before = witness.hits
	if wid in ["grenade_launcher","emp_launcher"]:
		var orb := Area2D.new()
		scene.add_child(orb)
		orb.position = victim.position
		if wid == "grenade_launcher":
			p._detonate_grenade(orb, 10.0, 70.0, p._current_weapon().fx_style, [], false)
		else:
			p._detonate_emp_orb(orb, 10.0, 70.0, p._current_weapon().fx_style)
	else:
		p._deal_weapon_hit(victim, 10.0, p._current_weapon().fx_style, false, 0.0, p._current_weapon())
	assert(victim.hp <= 0)
	result.kill = [witness.hits - before, p.ammo_left, p.reload_left, p.precision_stacks]
	for frame in 55:
		await physics_frame
	if p.has_aug("ar_mp5"):
		await check_precision(p, victim)
	if p.has_aug("gl_chain"):
		check_chain(p, targets)
	if p.has_aug("ft_melt") or p.has_aug("sn_execute"):
		check_primary_bonus(p, victim)
	if p.has_aug("lz_mark"):
		check_beam_stacking(p, targets)
	if p.has_aug("mg_overheat"):
		check_heat(p, targets)
	if wid == "pierce_pistol" and (ids.is_empty() or p.has_aug("pp_precise_load") or p.has_aug("pp_style")):
		# 대시 직후, 재장전한 후 첫 탄을 포함한 4발의 실제 보장 여부를 확인한다.
		p._reset_ammo()
		var forced := []
		for shot in 4:
			var bullet: Dictionary = p._current_weapon()
			p._on_attack_fired(bullet)
			forced.append(bullet.forced_crit)
		result.forced = forced
	if p.has_aug("mg_gatling"):
		assert(p._weapon_display_id() == "machine_gun" and p._current_weapon().sfx_shot == "shot_mg")
	if p.has_aug("mg_tracer"):
		for shot in 8:
			if shot == 1:
				p._reset_ammo()
			var bullet: Dictionary = p._current_weapon()
			p._on_attack_fired(bullet)
			assert(bullet.forced_crit == (p._trait_shots % 4 == 0))
	if wid=="flamethrower":
		# 위 시간제 검사는 100프레임에 연료를 강제로 한 발로 바꾸므로 절약 효과는 별도로 확인한다.
		seed(7117)
		var start_count: int = p.attack_count
		for tank in 8:
			p._reset_ammo()
			var capacity: int = p.ammo_left
			for i in capacity*4:
				if p.ammo_left<=0: break
				p._attack(Vector2.LEFT)
			assert(p.ammo_left==0)
		result.tank_shots = p.attack_count-start_count
	scene.queue_free()
	await process_frame
	await process_frame
	return result


func check_heat(p, targets):
	p._reset_ammo()
	p.heat_shots = 0
	var front = targets[0]
	var rear = targets[1]
	front.position = p.position + Vector2(200, 70)
	rear.position = p.position - Vector2(200, 70)
	for e in [front, rear]:
		e.hp = e.max_hp
		e.hits = 0
	for i in 11:
		p._attack(Vector2.RIGHT)
	assert(front.hits == 0 and rear.hits == 0)
	p._attack(Vector2.RIGHT)
	assert(front.hits == 1 and rear.hits == 0 and p.heat_shots == 0)
	# Last shot takes precedence even when it is also the twelfth shot.
	p.heat_shots = 11
	p.ammo_left = 1
	p._attack(Vector2.RIGHT)
	assert(front.hits == 2 and rear.hits == 1 and p.heat_shots == 0)


func check_precision(p, victim):
	assert(p.precision_stacks == 1)
	victim.hp = victim.max_hp
	var hits = victim.hits
	p._spawn_bullet(Vector2.RIGHT, p._current_weapon())
	for i in 40:
		await physics_frame
	assert(victim.hits > hits and p.precision_stacks == 1)
	# A miss must reset the stack when the projectile expires, even after pool reuse.
	p._spawn_bullet(Vector2.LEFT, p._current_weapon())
	for i in 40:
		await physics_frame
	assert(p.precision_stacks == 0)


func check_chain(p, targets):
	# The first kill hits the second enemy. A recursive blast would reach the third.
	for i in targets.size():
		var e = targets[i]
		e.position = Vector2(i * 50, 0)
		e.hp = 1.0
	var orb := Area2D.new()
	current_scene.add_child(orb)
	p._detonate_grenade(orb, 10.0, 30.0, DamageTypes.Type.EXPLOSION, [], false)
	assert(targets[0].hp <= 0.0 and targets[1].hp <= 0.0 and targets[2].hp == 1.0)


func check_primary_bonus(p, victim):
	# Neither an automated hit nor a damage tick should prime or inherit a weapon bonus.
	p.next_shot_guaranteed_crit = false
	p.melt_stacks.clear()
	victim.hp = victim.max_hp * 0.3
	var support := {"id":"combat_drone", "crit_chance":0.0}
	var primary := {"id":p.weapon_id, "crit_chance":0.0}
	assert(is_equal_approx(p._deal_weapon_hit(victim, 10.0, 0, false, 0.0, support), 10.0))
	for i in 9:
		var damage = p._deal_weapon_hit(victim, 10.0, 0, false, 0.0, primary)
		var expected := 40.0 if p.has_aug("sn_execute") else 10.0 + 0.8 * mini(8, i+1)
		assert(is_equal_approx(damage, expected))
	assert(is_equal_approx(p._deal_weapon_hit(victim, 10.0, 0, false, 0.0, support), 10.0))


func check_beam_stacking(p, targets):
	p._grant_offer_card("lz_split")
	p.resonance_marks.clear()
	for i in targets.size():
		var e = targets[i]
		e.position = p.position + Vector2(80 + i * 10 if i < 4 else 500, 0)
		e.hp = e.max_hp
		e.hits = 0
	# Four overlapping enemies. Shot one applies the mark and shot two detonates it.
	for expected in [2, 5]:
		p._beam_attack(Vector2.RIGHT, 10, 260, DamageTypes.Type.ELECTRIC, 0.35, true, 0.45)
		for i in 4:
			assert(targets[i].hits == expected)


func check_switch_effects():
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var p = load("res://scenes/player.tscn").instantiate()
	scene.add_child(p)
	p.set_physics_process(false)
	p._equip_run_weapon("assault_rifle")
	p._equip_run_weapon("pierce_pistol")
	p._grant_offer_card("mg_gatling")
	p._grant_offer_card("pp_precise_load")
	p._grant_offer_card("pp_incendiary")
	assert(p.ammo_left == 12)
	var packet: Dictionary = p._current_weapon()
	p._on_attack_fired(packet)
	p._try_switch_weapon()
	assert(p.ammo_left == 60 and p._weapon_display_id() == "machine_gun")
	var e := Target.new()
	scene.add_child(e)
	e.add_to_group("enemies")
	var hit: float = p._deal_weapon_hit(e, 10.0, 0, false, 0.0, packet)
	assert(is_equal_approx(hit,17.5) and e.hits == 2)
	p._try_switch_weapon()
	e.hits = 0
	var support := {"id":"combat_drone", "crit_chance":0.0}
	assert(is_equal_approx(p._deal_weapon_hit(e, 10.0, 0, false, 0.0, support),10.0))
	assert(e.hits == 1)
	scene.free()


func run():
	var loadout = root.get_node("Loadout")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.low = true
	loadout.options.motion = false
	root.get_node("Sfx").volume_master = 0.0
	root.get_node("Game").reset()
	check_switch_effects()
	var results := {}
	var missing := []
	var file := FileAccess.open("res://.godot/weapon-audit.jsonl", FileAccess.WRITE)
	for wid in WeaponCatalog.pickable_ids():
		loadout.practice = wid
		var cases := [[]]
		for def in AugmentCatalog.CHOICES:
			if def.kind == "augment" and def.weapon == wid:
				cases.append([def.id])
		for pair in [["pp_dual","pp_incendiary"],["ft_super","ft_efficient"],["lz_repeater","lz_plasma"],["lz_repeater","lz_trail"],
				["lz_repeater","lz_gravity"],["lz_repeater","lz_cool"],["lz_repeater","lz_sun"],
				["em_blackout","em_stun"]]:
			if AugmentCatalog.get_by_id(pair[0]).weapon == wid:
				cases.append(pair)
		for ids in cases:
			var key := wid if ids.is_empty() else "+".join(ids)
			var row := await measure(wid, ids)
			assert(not ids.is_empty() or row.damage > 0.0, wid)
			results[key] = row
			var base = results[ids[0] if ids.size() == 2 else wid]
			var changed := []
			for field in row:
				if not base.has(field) or row[field] != base[field]:
					changed.append(field)
			file.store_line(JSON.stringify({"id":key, "observed":row, "changed":changed}))
			file.flush()
			if changed.is_empty() and not ids.is_empty():
				missing.append(key)
	file.close()
	assert(results.gl_chain.kill[0] == results.grenade_launcher.kill[0] + 1)
	assert(results.gl_impact.first[0] > 0 and results.gl_impact.first[0] < results.grenade_launcher.first[0])
	assert(results["pp_dual+pp_incendiary"].damage > results.pp_dual.damage)
	assert(results.ft_super.tank_shots==8*ceili(results.ft_super.initial/2.0))
	for base in ["flamethrower","ft_super"]:
		var upgrade := "ft_efficient" if base=="flamethrower" else "ft_super+ft_efficient"
		var saved: float = 1.0-float(results[base].tank_shots)/results[upgrade].tank_shots
		assert(saved>0.20 and saved<0.50,upgrade)
	assert(results["em_blackout+em_stun"].control > results.em_blackout.control)
	assert(results["lz_repeater+lz_gravity"].control > results.lz_repeater.control)
	for id in ["lz_plasma", "lz_trail", "lz_cool", "lz_sun"]:
		assert(results["lz_repeater+" + id].damage > results.lz_repeater.damage, id)
	assert(results.ar_adrenaline.dash[2] == 2.0 and results.ar_adrenaline.dash[3] > 1.0)
	assert(results.mg_gatling.initial == 60 and results.mg_gatling.shots > results.assault_rifle.shots)
	assert(results.ft_protocol.damage > results.flamethrower.damage)
	assert(results.pp_precise_load.forced == [true,false,false,false])
	assert(results.pp_style.forced == [true,true,true,false])
	assert(results.pierce_pistol.forced == [false,false,false,false])
	assert(results.pp_golden.hits[1] == results.pp_golden.shots)
	assert(results.sg_double.damage > results.shotgun.damage)
	assert(results.lz_afterimage.hits[0] > results.taser.hits[0])
	assert(results.lz_trail.hits[0] > results.taser.hits[0])
	assert(results.em_feedback.kill[2] < results.emp_launcher.kill[2])
	assert(results.em_orb_slow.hits[0] > 0 and results.em_orb_slow.first[0] > 25)
	assert(results.sg_double.hits[0] == results.sg_double.shots * 2)
	# 고밀도 소형탄은 강제 장전 없이 여러 탄창을 소진한 후에도 비교한다.
	var regular := await measure("grenade_launcher", [], true)
	var compact := await measure("grenade_launcher", ["gl_cluster_small"], true)
	print("30s launcher shots and damage: ",regular.shots," / ",regular.damage," -> ",compact.shots," / ",compact.damage)
	assert(compact.shots > regular.shots)
	print("Weapon audit finished: ", results.size(), " cases. No difference: ", missing)
	quit(0 if missing.is_empty() and results.size() == 123 else 1)
