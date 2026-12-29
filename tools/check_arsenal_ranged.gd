extends "res://tools/check_arsenal_effects.gd"
## 직격과 추가 효과를 분리해 명중 누적, 충전 보존, 방전 중복, 마지막 한 발을 검증한다.
const AR := "assault_rifle"
const SN := "sniper"
const LZ := "taser"


func test() -> void:
	loadout = root.get_node("Loadout")
	game = root.get_node("Game")
	cards = load("res://scripts/arsenal/catalog.gd")
	loadout.set_admin(true)
	loadout.options.guide = false
	root.get_node("Vfx").quiet = true
	seed(271)
	await _rifles()
	await _snipers()
	await _lasers()
	for wid in [AR,SN,LZ]:
		for band in cards.BANDS:
			for id in cards.pool(wid,band,""):
				assert(tested.has(id),id)
	if tested.size()!=37:
		push_error("Expected 37 cards. Exercised %d" % tested.size())
		quit(1)
		return
	await _combos()
	await scene("main_menu")
	print("RANGED PASS 37 unique traits and delayed grenade combo")
	quit()


func _rifles() -> void:
	await arm(AR,["lab:ar_ak","lab:ar_opening","lab:mg_storm"],PP)
	p._attack(Vector2.UP)
	assert(p.lab.rifle.burst_left == 2 and p.ammo_left == 23)
	await frames(18)
	assert(p.ammo_left == 21 and p.attack_count == 3 and total(AR) > 38)
	assert(state().weak == 0 and state().focus_hits.size() == 2)
	p._attack(Vector2.UP)
	p.lab.stance(0.1,1.0,false)
	assert(p.lab.rifle.burst_left == 0 and p.weapon_bags[AR].ammo_left == 20)
	await frames(22)
	assert(p.attack_count == 4 and p.ammo_left == 20)
	await arm(AR,["lab:ar_mp5","lab:mg_brace","lab:mg_tracer"])
	await frames(24)
	await fire(5,7)
	assert(p.lab.rifle._steps == 1 and p.ammo_left == 25 and p.lab.rifle._braced_at > 0)
	await fire(2,7)
	state().weak = p.lab.now+1.5
	await fire(1,7)
	assert(p.lab.rifle._tracers.size() == 1)
	var prior := total(AR)
	p._attack(Vector2.DOWN)
	await frames(99)
	assert(p.lab.rifle._steps == 0 and total(AR) > prior)
	await arm(AR,["lab:ar_p90","lab:ar_sun","lab:mg_overheat"])
	p.move_speed = 0
	Input.action_press("move_right")
	await frames(5)
	await fire(6,5)
	assert(p.lab.rifle._mobile > 0 and p._current_weapon().cooldown == 0.12)
	await fire(18,5)
	assert(p.attack_cooldown_left>0.35 and p.lab.rifle._heat == 0)
	assert(state().ticks > 0)
	Input.action_release("move_right")
	await arm(AR,["lab:ar_mac10","lab:mg_sun","lab:ar_bullettime"],PP)
	assert(p.ammo_left == 36)
	await fire(8)
	p.lab._after_dash(p.global_position)
	state().weak = p.lab.now+1
	await fire()
	assert(p.ammo_left == 33 and p.lab.rifle.free_until > p.lab.now)
	await fire()
	assert(p.ammo_left == 33)
	p.lab.stance(0.02,0,true)
	await frames(43)
	assert(p.weapon_bags[AR].ammo_left == 35)
	await arm(AR,["lab:mg_gatling"])
	await fire(17,5)
	assert(p.ammo_left == 43 and p._current_weapon().cooldown < 0.083)
	await frames(35)
	assert(p._current_weapon().cooldown == 0.12)
	assert(cards.pool(AR,"gold","",func(_id): return false).size() == 2)
	assert("lab:ar_ak" not in cards.pool(AR,"silver","last"))
	assert("lab:mg_sun" not in cards.pool(AR,"gold","solo"))
	print("PASS 13 rifle cards, AK burst cancel, cooling, focus, belt and tracer")


func _step(n: int, walk := false, held := true) -> void:
	for i in n:
		p._tick_timers(1.0/60)
		p.lab.stance(1.0/60,1.0 if walk else 0.0,false)
		p.lab.trigger(1.0/60,held,Vector2.UP)


func _snipers() -> void:
	await arm(SN,["lab:sn_antimater","lab:sn_ap","lab:sn_pierce_all"])
	p.set_physics_process(false)
	state().fracture = p.lab.now+1.0
	_step(9)
	assert(p.sniper_charge>0.55 and p.attack_count==0)
	_step(15)
	assert(p.attack_count==1 and p.reload_left > 0)
	await frames(8)
	assert(state().fracture == 0 and total(SN) > 150)
	await arm(SN,["lab:sn_semi","lab:sn_sun","lab:sn_overwatch"])
	assert(p.ammo_left == 4 and p._current_weapon().first_light)
	state().weak = p.lab.now+1
	await fire(1,7)
	assert(p.lab.sniper._faster_reload)
	p._try_manual_reload()
	assert(p.reload_total < 0.90 and not p.lab.sniper._watch.is_empty())
	await frames(56)
	assert(p.lab.sniper._watch.is_empty() and not p._current_weapon().first_light)
	await arm(SN,["lab:sn_rail","lab:sn_spotter","lab:sn_execute"])
	p.set_physics_process(false)
	_step(10)
	assert(state().weak > p.lab.now)
	_step(19)
	assert(p.attack_count==1 and state().weak == 0 and total(SN)>130)
	await arm(SN,["lab:sn_ghost","lab:sn_steady","lab:sn_shockwave"])
	p.set_physics_process(false)
	_step(30,true,false)
	_step(8,false,false)
	assert(p._current_weapon().aim_time < 0.34)
	_step(16)
	assert(p.sniper_charge>0.70)
	_step(1,false,false)
	assert(p.sniper_charge==0 and p.attack_count==0)
	_step(1)
	assert(p.sniper_charge>0.70 and p.sniper_charge<0.80)
	_step(30,false,false)
	_step(1)
	assert(p.sniper_charge<0.06)
	_step(21)
	await frames(41)
	assert(total(SN) > 90)
	print("PASS 12 sniper cards, charge retention, armor, rail, overwatch and first shot")


func _lasers() -> void:
	await arm(LZ,["lab:lz_repeater","lab:lz_sun","lab:lz_afterimage"])
	await fire(2,2)
	assert(state().shock > p.lab.now and p.lab.laser._lines.is_empty())
	await fire(1,3)
	assert(state().shock == 0 and p.lab.laser._lines.size()==1)
	var before := total(LZ)
	await frames(25)
	assert(total(LZ)>before and state().shock==0)
	await arm(LZ,["lab:lz_focus","lab:lz_mark","lab:lz_plasma"])
	p._attack(Vector2.UP)
	assert(state().shock>p.lab.now+3.4 and state().fracture > p.lab.now)
	assert(is_equal_approx(p._current_weapon().range,338.0),str(p._current_weapon().range))
	p._attack(Vector2.UP)
	assert(state().shock==0 and state().resonate_at > p.lab.now)
	await arm(LZ,["lab:lz_high","lab:lz_homing","lab:lz_trail"])
	p.set_physics_process(false)
	_step(31,true)
	assert(p.attack_count==2 and p.lab.laser._boost)
	_step(24,false,false)
	assert(is_equal_approx(p._current_weapon().aim_time,0.55))
	_step(40)
	assert(p.attack_count==3 and not p.lab.laser._boost)
	_step(75,false,false)
	assert(state().ticks > 0)
	await arm(LZ,["lab:lz_push","lab:lz_gravity","lab:lz_split"],PP)
	p._attack(Vector2.UP)
	assert(state().shock>0 and state().push_at>0 and p.lab.laser._pull_at>0)
	p.lab.stance(0.0,0,true)
	await fire()
	assert(state().shock==0 and p.lab.laser._split_at>0)
	print("PASS 12 laser cards, repeater, plasma, trail, charge and cross-weapon discharge")


func _combos() -> void:
	await arm(GL,["lab:gl_delay"],LZ)
	p._attack(Vector2.UP)
	p.lab.grenades.live.back().end = target_pos
	await frames(16)
	p.lab.stance(0.02,0,true)
	p._attack(Vector2.UP)
	assert(p.lab.grenades.live.is_empty() or p.lab.grenades.live[0].state=="spent")
	await arm(LZ,[])
	var hits = p.lab.hits
	for i in 4:
		var e = current_scene.field.targets[i][0]
		e.global_position = p.global_position + Vector2.UP*(45+38*i)
		hits.shock(e,{"id":LZ,"traits":{}})
	p._attack(Vector2.UP)
	var left := 0
	for i in 4:
		var e = current_scene.field.targets[i][0]
		if hits.state(e).shock > p.lab.now:
			left += 1
	assert(left==2)
	print("PASS manual laser fuse and two charged origins per shot")
