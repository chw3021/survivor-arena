extends "res://tools/check_arsenal.gd"

var target
var target_pos: Vector2
var tested := {}


func time_limit() -> float:
	return 320.0


func test() -> void:
	loadout = root.get_node("Loadout")
	game = root.get_node("Game")
	cards = load("res://scripts/arsenal/catalog.gd")
	loadout.set_admin(true)
	loadout.options.guide = false
	root.get_node("Vfx").quiet = true
	seed(273)
	await _pistols()
	await _shotguns()
	await _fire()
	await _grenades()
	await _stances()
	await _pairs()
	await _rules()
	await _solo()
	assert(tested.size()==48)
	await scene("main_menu")
	print("ARSENAL EFFECTS PASS ",tested.size()," unique traits")
	quit()


func arm(wid: String, list: Array, second := "", other := []) -> void:
	loadout.trial = ""
	loadout.practice = wid
	loadout.lab_config = {"weapons":[wid],"mode":"range","build":{wid:list}}
	if second != "":
		loadout.lab_config.weapons.append(second)
		loadout.lab_config.build[second] = other
	await scene("main")
	p = current_scene.player
	target = current_scene.field.targets[2][0]
	target_pos = target.global_position
	p.global_position = target_pos + Vector2.DOWN*56
	for id in list + other:
		assert(p._has_weapon_aug(id),id)
		tested[id] = true
	assert(p.weapon_id == wid)
	assert(p.augments.size() == list.size())
	assert(p.lab.role_id(true) == (second if second != "" else wid))


func fire(count := 1, delay := 10) -> void:
	for i in count:
		assert(p.ammo_left > 0)
		p._attack(Vector2.UP)
		await frames(delay)


func total(id: String) -> float:
	return game.book.stats.damage.get(id,0.0)


func state() -> Dictionary:
	return p.lab.hits.state(target)


func _pistols() -> void:
	await arm(PP,["lab:pp_dual","lab:pp_incendiary","lab:pp_focus_fire"])
	assert(p.ammo_left==18)
	await fire(3)
	assert(state().ticks == 4 and state().seal > p.lab.now)
	await fire()
	assert(state().seal == 0.0)
	await arm(PP,["lab:pp_magnum","lab:pp_sun","lab:pp_last_round"])
	assert(p.ammo_left == 4 and p._current_weapon().pierce == 3)
	state().fracture = p.lab.now+1
	await fire(4,18)
	assert(state().fracture==0 and p.reload_left>0 and p.lab._last_round_used)
	await frames(95)
	assert(p.ammo_left==4 and p.lab.ready_crit())
	await arm(PP,["lab:pp_revolver","lab:pp_tactical_reload","lab:pp_dodge_shot"])
	await fire(3)
	p._try_manual_reload()
	await frames(13)
	assert(p.ammo_left==4 and p.reload_left>0)
	p.lab._after_dash(p.global_position)
	assert(p.ammo_left==6 and p.reload_left==0 and p.lab.ready_crit())
	var before := total(PP)
	await fire()
	assert(total(PP)-before>35 and p.lab._counter_at>p.lab.now)
	await arm(PP,["lab:pp_golden","lab:pp_ricochet","lab:pp_return"])
	await fire(4,16)
	assert(p.lab.hits._echoes.size()==4)
	before = total(PP)
	p._try_manual_reload()
	await frames(95)
	assert(p.lab.hits._echoes.is_empty() and total(PP)>before)
	print("PASS 12 pistol traits, charge, piercing, recall, dash and partial reload")


func _shotguns() -> void:
	await arm(SG,["lab:sg_double","lab:sg_explosive","lab:sg_dragon"])
	p.global_position = target_pos+Vector2.DOWN*170
	p.lab.hits.ignite(target,100,FT)
	await fire(1,26)
	assert(state().ticks==0 and total(SG)>60)
	p.global_position = target_pos+Vector2.DOWN*42
	await fire()
	assert(p.global_position.distance_to(target_pos)>50 and p.reload_left>0 and state().ticks>0)
	await arm(SG,["lab:sg_slug","lab:sg_sun","lab:sg_lifesteal"])
	var w = p._current_weapon()
	assert(w.pellets==1 and w.close_range==115 and w.bullet_radius>9)
	p.global_position = target_pos+Vector2.DOWN*102
	await fire(3,31)
	assert(p.lab.barrier>0 and p.lab.barrier_until>p.lab.now)
	p.god_mode = false
	p.shield_left = 0
	p.invincible_left = 0
	var hp = p.hp
	p.take_damage(2)
	assert(p.hp==hp and p.lab.barrier < p.max_hp*0.06)
	await arm(SG,["lab:sg_auto","lab:sg_auto_reload","lab:sg_recoil"])
	w = p._current_weapon()
	await fire(2,19)
	assert(p._current_weapon().spread > w.spread)
	await frames(79)
	assert(p.ammo_left==12)
	p.ammo_left = 1
	var from = p.global_position
	await fire()
	assert(from.distance_to(p.global_position)>60)
	await arm(SG,["lab:sg_riot","lab:sg_frag","lab:sg_split"])
	p.global_position = target_pos+Vector2.DOWN*42
	state().fracture = p.lab.now+2.5
	await fire()
	assert(state().weak>p.lab.now and state().fracture==0.0 and total(SG)>40)
	print("PASS 12 shotgun traits, volleys, barrier, recoil and reserve capacity")


func _fire() -> void:
	await arm(FT,["lab:ft_jet","lab:ft_vacuum","lab:ft_chain"])
	assert(p._current_weapon().range == 195)
	target.rank = "boss"
	await fire(3,5)
	assert(state().weak>p.lab.now and state().ticks>0)
	await fire(15,6)
	assert(state().bursts>=2)
	await arm(FT,["lab:ft_heart","lab:ft_blast","lab:ft_melt"])
	await fire(16,6)
	assert(state().fracture>p.lab.now and state().bursts>=2)
	await fire(1,5)
	assert(state().melt==0 and state().fracture>p.lab.now)
	await arm(FT,["lab:ft_super","lab:ft_sun","lab:ft_overload"])
	p.hp = p.max_hp * 0.45
	await fire()
	assert(state().ticks==4 and p.ammo_left==38)
	await fire(6,5)
	assert(p.lab.burst_speed_until>p.lab.now)
	await fire(13,5)
	assert(p.reload_left>0 and state().ticks==0 and p.lab._spent[FT]==0)
	await arm(FT,["lab:ft_embers","lab:ft_reserve","lab:ft_protocol"])
	await fire(6,5)
	assert(p.ammo_left==35 and p.lab.hits.zones.size()==1)
	await frames(87)
	assert(p.ammo_left==40 and p.lab.hits.zones.is_empty())
	print("PASS 12 flame traits, ignition, heat, melt, empty tank and refill")


func _grenades() -> void:
	await arm(GL,["lab:gl_impact","lab:gl_napalm","lab:gl_path"])
	await fire(1,8)
	assert(total(GL)>0 and p.lab.grenades.echoes.size()==3)
	await frames(31)
	assert(state().ticks>0 and p.lab.grenades.echoes.is_empty())
	await arm(GL,["lab:gl_delay","lab:gl_belt","lab:gl_spread"],PP)
	# 마우스 좌표와 무관하게 정면에 설치한 뒤 실제 권총 탄환으로 직접 기폭한다.
	p._attack(Vector2.UP)
	var g = p.lab.grenades.live[0]
	g.end = target_pos + Vector2.DOWN*32
	await frames(7)
	assert(g.state=="fuse" and p.ammo_left==5)
	game.running=false
	var time = p.lab.now
	await frames(20)
	assert(p.lab.now==time and g.state=="fuse")
	game.running=true
	p._try_switch_weapon()
	await fire(1,6)
	assert(g.state=="spent" and p.lab.grenades.live.is_empty())
	assert(total(GL)>0 and p.weapon_bags[GL].ammo_left==6)
	await frames(12)
	assert(p.lab.grenades.echoes.is_empty())
	await arm(GL,["lab:gl_cluster_small","lab:gl_thermobaric","lab:gl_barrage"])
	assert(p.ammo_left==14 and p._current_weapon().aoe==63)
	for i in 3:
		if i == 2:
			assert(p._current_weapon().aoe==84)
		p._attack(Vector2.UP)
		p.lab.grenades.live[0].end=target_pos
		await frames(11)
	assert(state().fracture>p.lab.now and p.lab.grenades.echoes.size()==3)
	await arm(GL,["lab:gl_gravity","lab:gl_sun","lab:gl_chain"])
	target.rank = "boss"
	p.lab.hits.ignite(target,20,FT)
	assert(p.ammo_left==5)
	p._attack(Vector2.UP)
	p.lab.grenades.live[0].end=target_pos
	await frames(12)
	assert(p.lab.grenades.live[0].state=="gravity")
	await frames(21)
	assert(state().ticks==0 and total(GL)>50 and p.lab.grenades.echoes.size()==1)
	print("PASS 12 grenade traits, fuse shot, pause, ammo belt, gravity, center and chain")


func _stances() -> void:
	await arm(PP,[],SG)
	p.lab.stance(0.01,0.24,false)
	assert(not p.lab.moving)
	p.lab.stance(0.01,0.25,false)
	assert(p.lab.moving and p.weapon_id==SG)
	p.lab.stance(0.4,0.16,false)
	assert(p.lab.moving)
	p.lab.stance(0.10,0.0,false)
	assert(p.lab.moving)
	p.lab.stance(0.03,0.0,false)
	assert(not p.lab.moving and p.weapon_id==PP)
	for i in 20:
		p.lab.now += 0.26
		p.lab.stance(0.01,0.0,true)
	assert(p.attack_count==0 and p.ammo_left==12 and p.synergy.activations==0)
	await frames(16)
	p.dash_left=0.15
	p.lab.stance(0.01,0.0,true)
	assert(p.lab.moving and p.weapon_id==SG and p.lab.rest_slot==0)
	await frames(11)
	assert(p.lab.rest_slot==1 and p.lab.moving)
	await frames(10)
	assert(p.weapon_id==SG and not p.lab.moving)
	await arm(FT,[])
	p.lab.stance(0.02,1.0,false)
	var w = p._current_weapon()
	assert(w.range==105 and w.cooldown==0.1)
	p._attack(Vector2.UP)
	await frames(9)
	assert(not p.lab.moving and p.ammo_left==39 and p._current_weapon().range==130)
	print("PASS input thresholds, dash queue, single magazine and 20 swaps without firing")


func _pairs() -> void:
	var n := 0
	for i in cards.WEAPONS.size():
		for j in range(i+1,cards.WEAPONS.size()):
			var first: String = cards.WEAPONS[i]
			var second: String = cards.WEAPONS[j]
			await arm(first,[],second,[])
			p.move_speed = 0.0
			for k in 4:
				if k == 1:
					Input.action_press("move_right")
				if k == 2:
					Input.action_press("weapon_next")
				if k == 3:
					Input.action_release("move_right")
				if k == 3:
					await frames(8)
					assert(p.lab.moving==false and p.attack_cooldown_left>0)
					await frames(7)
				else:
					await frames(15)
				Input.action_release("weapon_next")
				var expected := first if k in [0,2] else second
				assert(p.weapon_id==expected and p.lab.moving==(k in [1,2]))
				var before := total(expected)
				p.set_physics_process(false)
				for frame in 140:
					p._tick_timers(1.0/60)
					p.lab.trigger(1.0/60,true,Vector2.UP)
					if p.attack_count > k:
						break
					await physics_frame
				p.set_physics_process(true)
				assert(p.attack_count == k+1,expected)
				if expected==GL and not p.lab.moving:
					p.lab.grenades.live.back().end=target_pos
				await frames(42)
				assert(total(expected)>before and p.attack_count==k+1)
			n += 1
	assert(n==28)
	print("PASS 28 pairs, 112 firing checks across movement and Q")


func _rules() -> void:
	assert(not game.book.suspend(current_scene))
	var old = game.book.history.duplicate(true)
	var codex = game.book.synergies.duplicate(true)
	game.book.finish(p,true)
	assert(game.book.history==old and game.book.synergies==codex and loadout.completed.is_empty())
	for id in ["lab:pp_tactical_reload","lab:sg_auto_reload","lab:ft_super","lab:gl_belt"]:
		var card = cards.cards[id]
		assert(id not in cards.pool(card.weapon,card.tier,"last"))
	loadout.practice = ""
	loadout.trial = "last"
	loadout.lab_config = {"weapons":[PP],"mode":"custom","build":{PP:["lab:pp_revolver","lab:pp_sun","lab:pp_last_round"]}}
	await scene("main")
	p = current_scene.player
	assert(p._current_weapon().ammo==1 and p._current_weapon().reload>1.0)
	p._attack(Vector2.UP)
	assert(p.reload_left>1.0 and not p.lab._last_round_used)
	loadout.lab_config = {"weapons":[PP],"mode":"growth","build":{}}
	loadout.trial="rise_6"
	await scene("main")
	p=current_scene.player
	assert(p.choosing_passive and p.peek_offer_options().size()==2)
	current_scene.hud._select_card(0)
	await frames(3)
	p.lab.stance(0.03,1.0,false)
	p._grant_offer_card("weapon:shotgun")
	assert(p.weapon_id==PP and p.lab.role_id(false)==SG)
	await frames(4)
	assert(p.choosing_passive and p.lab.growth.target==SG)
	current_scene.hud._select_card(0)
	await frames(4)
	p._grant_offer_card("lab:power")
	assert(p.lab.growth.common.power==1)
	assert(not p._can_gain_new_slot_item("pp_dual"))
	p._grant_offer_card("explosive_rounds")
	for tier in cards.BANDS:
		var choices = p.lab.growth._support_choices()
		var found = false
		for id in choices:
			var info = load("res://scripts/augment_catalog.gd").get_by_id(id)
			if info.get("support","")=="explosive_rounds" and info.tier==tier:
				p._grant_offer_card(id)
				found = true
				break
		assert(found)
	assert(p.passive_augments.size()==3)
	for id in p._chest_offer_options(30):
		if cards.cards.has(id) and cards.cards[id].kind=="augment":
			assert(cards.cards[id].tier=="silver")
	current_scene.hud._next_lab_trait()
	assert(p.choosing_passive and p.lab.growth.grade==1 and game.elapsed<90)
	print("PASS save isolation, one-round, ascension, second weapon, supports, chest and admin skip")


func _solo() -> void:
	loadout.lab_config = {"weapons":[FT],"mode":"growth","build":{}}
	loadout.trial = "solo"
	await scene("main")
	p=current_scene.player
	var hud = current_scene.hud
	assert(p.choosing_passive and p.lab.growth.can_defer())
	await frames(65)
	hud._chest_skip_btn.pressed.emit()
	await frames(8)
	assert(game.running and not p.choosing_passive and p.augments.is_empty())
	game.elapsed=10.5
	await frames(3)
	assert(p.choosing_passive and not p.lab.growth.can_defer())
	hud._select_card(0)
	await frames(4)
	for t in [45,75,120,165]:
		game.elapsed=t
		await frames(4)
		assert(p.choosing_passive and p.weapons_picked_count==1)
		if t in [75,165]:
			assert(p._active_offer_kind=="solo_support")
		else:
			assert(p._active_offer_kind=="lab")
		hud._select_card(0)
		await frames(4)
	assert(p.weapon_band_fills()==[1,1,1])
	print("PASS delayed silver and solo 5-minute reward timeline")
