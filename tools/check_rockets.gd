extends "res://tools/check_arsenal.gd"

const EMP := "emp_launcher"
var target
var outer
var origin: Vector2
var checked := {}


func test() -> void:
	loadout = root.get_node("Loadout")
	game = root.get_node("Game")
	loadout.set_admin(true)
	loadout.options.guide = false
	root.get_node("Vfx").quiet = true
	seed(269)
	await _basic()
	await _chain()
	await _delay()
	await _mine()
	await _focus()
	await _interception()
	await _single_round()
	assert(checked.size() == 12)
	await scene("main_menu")
	print("ROCKETS PASS 12 unique traits")
	quit()


func _arm(traits: Array, grenade := false) -> void:
	loadout.trial = ""
	loadout.practice = EMP
	loadout.lab_config = {"weapons":[EMP],"mode":"range","build":{EMP:traits}}
	if grenade:
		loadout.lab_config.weapons.append(GL)
		loadout.lab_config.build[GL] = ["lab:gl_delay"]
	await scene("main")
	p = current_scene.player
	target = current_scene.field.targets[2][0]
	outer = current_scene.field.targets[1][0]
	origin = target.global_position
	p.global_position = origin+Vector2.DOWN*56
	for id in traits:
		assert(p.has_aug(id),id)
		checked[id] = true
	assert(p.weapon_id == EMP)


func _place(i: int, at: Vector2) -> void:
	var entry: Array = current_scene.field.targets[i]
	entry[1] = at
	entry[0].global_position = at


func _shoot(dir := Vector2.UP) -> Dictionary:
	assert(p.ammo_left > 0)
	p._attack(dir)
	var r: Dictionary = p.lab.rockets.live.back()
	# 확률 치명타를 끄고 고유 치명타와 광역 중복 판정을 수치로 확인한다.
	r.w.crit_chance = 0.0
	return r


func _damage() -> float:
	return game.book.stats.damage.get(EMP,0.0)


func _basic() -> void:
	await _arm([])
	_place(1,origin+Vector2.RIGHT*55)
	var side: Dictionary = p.lab.hits.state(outer)
	side.fracture = p.lab.now+2.5
	_shoot()
	await frames(9)
	var s: Dictionary = p.lab.hits.state(target)
	assert(is_equal_approx(_damage(),64.0))
	assert(s.fracture>p.lab.now and side.fracture>p.lab.now and outer.stun_left>0)
	_shoot()
	await frames(9)
	assert(is_equal_approx(_damage(),160.0))
	assert(s.fracture==0 and side.fracture>p.lab.now)
	p.lab.stance(0.02,1.0,false)
	var moving = _shoot().w
	assert(moving.moving and moving.aoe==64 and is_equal_approx(moving.speed,504))
	assert(is_equal_approx(moving.damage,25.6) and moving.cooldown==0.72)
	await frames(10)
	assert(s.fracture>p.lab.now and target.stun_left==0)
	print("PASS EMP recoil-free splash, direct-only fracture, movement and solo magazine")


func _chain() -> void:
	await _arm(["lab:emp_chain","lab:emp_coil","lab:emp_storm"])
	var r := _shoot()
	assert(r.w.aoe==100)
	await frames(10)
	var s: Dictionary = p.lab.hits.state(target)
	assert(s.shock>p.lab.now and p.lab.rockets.pulses.size()==1)
	assert(is_equal_approx(_damage(),32*0.85*1.25))
	_place(1,origin+Vector2.RIGHT*65)
	_shoot()
	await frames(11)
	assert(p.lab.hits.state(outer).shock>p.lab.now)
	assert(is_equal_approx(_damage(),32*0.85*(1.25+2.4+1)))
	assert(p.lab.rockets.pulses.size()==2)
	s.shock = 0.0
	var before := _damage()
	await frames(59)
	assert(s.shock>p.lab.now and p.lab.rockets.pulses.is_empty())
	assert(is_equal_approx(_damage()-before,32*0.85*0.25*6))
	print("PASS EMP isolated chain, outer ring charge, latest storm only and exact pulse count")


func _delay() -> void:
	await _arm(["lab:emp_delay","lab:emp_battery","lab:emp_recover"])
	assert(p.weapon_bags[EMP].capacity==7 and p.ammo_left==7)
	p.lab.hits.state(target).fracture = p.lab.now+2.5
	var r := _shoot()
	await frames(10)
	assert(r.state=="attached" and r.w.aoe==96 and _damage()==0)
	game.running = false
	var now: float = p.lab.now
	await frames(30)
	assert(p.lab.now==now and r.state=="attached")
	game.running = true
	_place(2,origin+Vector2.UP*160)
	_place(1,origin+Vector2.UP*160+Vector2.RIGHT*52)
	await frames(2)
	assert(r.node.global_position==target.global_position)
	await frames(25)
	assert(r.state=="spent" and is_equal_approx(_damage(),80+32))
	assert(p.ammo_left==7 and p.attack_cooldown_left==0)
	_place(2,origin)
	_place(1,origin+Vector2.LEFT*240)
	r = _shoot()
	await frames(10)
	assert(r.state=="attached")
	target.hp = 0
	await frames(2)
	assert(r.state=="spent" and is_equal_approx(_damage(),80+32))
	print("PASS EMP delayed attachment follows target, pauses, detonates on death and returns ammo")


func _mine() -> void:
	await _arm(["lab:emp_mine","lab:emp_pulse","lab:emp_overcharge"])
	target.rank = "boss"
	_shoot()
	await frames(9)
	assert(p.lab.hits.state(target).weak>p.lab.now and p.lab.rockets.pulses.size()==1)
	assert(is_equal_approx(_damage(),32*0.7))
	await frames(45)
	assert(is_equal_approx(_damage(),32*1.25))
	var last: Dictionary
	for i in 4:
		last = _shoot(Vector2.DOWN)
	assert(last.w.overcharge and last.w.damage==64 and p.lab._spent[EMP]==0)
	await frames(45)
	assert(p.lab.rockets.live.size()==3 and last.state=="mine")
	_place(1,last.pos)
	await frames(2)
	assert(p.lab.rockets.live.is_empty() and is_equal_approx(_damage(),32*(1.25+4)))
	assert(p.lab.hits.state(outer).fracture==0 and outer.stun_left>0)
	await frames(43)
	_shoot(Vector2.LEFT)
	await frames(165)
	assert(p.lab.rockets.live.is_empty() and is_equal_approx(_damage(),32*(1.25+4)))
	print("PASS EMP direct mine, boss weakness, three-mine cap, contact, timeout and overcharge")


func _focus() -> void:
	await _arm(["lab:emp_focus","lab:emp_accel","lab:emp_blackout"])
	p.global_position = origin+Vector2.DOWN*168
	_place(1,origin+Vector2.UP*76)
	var s: Dictionary = p.lab.hits.state(target)
	s.fracture = p.lab.now+2.5
	s.weak = p.lab.now+2.0
	var r := _shoot(Vector2.UP.rotated(0.21))
	assert(r.w.direction.is_equal_approx(Vector2.UP) and r.w.aoe==64)
	await frames(18)
	assert(is_equal_approx(_damage(),32*(1.25*2*1.3+0.35)))
	assert(s.fracture==0 and s.weak==0)
	await frames(61)
	_shoot()
	await frames(77)
	_place(1,origin+Vector2.UP*69)
	_shoot()
	await frames(18)
	assert(outer.stun_left>0.6 and target.stun_left>0.6)
	assert(p.lab.hits.state(outer).fracture==0)
	print("PASS EMP aim assist, focused penetration and third direct blackout")


func _interception() -> void:
	await _arm([],true)
	p._try_switch_weapon()
	assert(p.weapon_id==GL)
	p._attack(Vector2.UP)
	var g = p.lab.grenades.live[0]
	g.end = origin+Vector2.DOWN*26
	await frames(20)
	p._try_switch_weapon()
	var r := _shoot()
	await frames(12)
	assert(g.state=="spent" and r.state=="spent" and _damage()==0)
	assert(game.book.stats.damage.get(GL,0)>0)
	print("PASS EMP direct fuse interception consumes the rocket without a second explosion")


func _single_round() -> void:
	await _arm(["lab:emp_battery","lab:emp_overcharge"])
	loadout.trial = "last"
	p.ammo_left = 1
	p.weapon_bags[EMP].capacity = 1
	for n in 3:
		if n==1:
			p.lab.hits.state(target).fracture = p.lab.now+2.5
		var r := _shoot()
		assert(r.w.ammo==1 and r.w.overcharge==(n==2))
		await frames(12)
		if n == 1:
			assert(p.reload_left<p.reload_total*0.65)
		if n == 2:
			assert(p.lab.rockets.pulses.size()==1)
			var before := _damage()
			await frames(20)
			assert(is_equal_approx(_damage()-before,32*5*2*0.6))
		await frames(88)
	loadout.trial = ""
	print("PASS EMP one-round battery, minimum expenditure and delayed overcharge echo")
