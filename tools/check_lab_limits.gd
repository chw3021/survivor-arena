extends "res://tools/check_arsenal_effects.gd"
## 실제 발사 경로에서 적별 체력 감소량을 비교한다. 발사 간격과 무작위 치명타만 제외한다.
const SN := "sniper"
const LZ := "taser"
const HP := 100000.0
const STEP := 1.0 / 60.0


func test() -> void:
	loadout = root.get_node("Loadout")
	game = root.get_node("Game")
	cards = load("res://scripts/arsenal/catalog.gd")
	loadout.set_admin(true)
	loadout.options.guide = false
	root.get_node("Vfx").quiet = true
	await _delay_relay()
	await _execution()
	await _heat_limit()
	await _mark_limit()
	await _fragment_limit()
	await _edge_hits()
	await _trail_refresh()
	await _kill_procs()
	await _wave_traits()
	await scene("main_menu")
	print("LAB LIMITS PASS")
	quit()


func _shoot() -> float:
	var w: Dictionary = p._current_weapon()
	w.crit_chance = 0.0
	p.lab.shoot(w,Vector2.UP)
	assert(not w.forced_crit)
	return w.damage


func _expect(actual: float, expected: float, label: String) -> void:
	assert(is_equal_approx(actual,expected),"%s expected %.4f, got %.4f" % [label,expected,actual])


func _victim(offset := Vector2.ZERO):
	var enemy = current_scene.spawner._spawn_formed(target_pos+offset,"walker")
	enemy.add_to_group("practice_threat") # 사격장 드롭만 생략하고 실제 사망 신호를 사용한다.
	enemy.hp = 1.0
	return enemy


func _impact(relay := false) -> void:
	_shoot()
	if p.weapon_id == GL:
		var grenade: Dictionary = p.lab.grenades.live.back()
		grenade.end = target_pos
		grenade.chain = relay
	for i in 10:
		p._tick_timers(STEP)
	assert(p.lab.grenades.live.is_empty() and p.lab.rockets.live.is_empty())


func _kill_procs() -> void:
	await arm(FT,["lab:ft_chain"])
	_victim()
	var power := _shoot()
	p._tick_timers(STEP)
	assert(game.kills == 1 and p.lab.kill_procs == 0)
	# 두 번째 적은 분사 범위 밖이다. 연쇄 폭발로 죽더라도 또 다른 연쇄를 예약하지 않는다.
	p.lab.hits.ignite(_victim(),power,FT)
	p.lab.hits.ignite(_victim(Vector2.RIGHT*72),power,FT)
	var survivor = _victim(Vector2.LEFT*72)
	survivor.hp = HP
	_shoot()
	assert(game.kills == 2 and p.lab.kill_procs == 0)
	p._tick_timers(STEP)
	assert(game.kills == 3 and p.lab.kill_procs == 1)
	assert(survivor.slow_left > 0.0 and p.lab.hits.state(survivor).ticks == 4)
	_expect(survivor.slow_mul,0.75,"chain slows a nearby survivor")
	# 보스의 두 번째 열 폭발은 처치 없이도 연쇄 연소가 발동한다.
	target.rank = "boss"
	state().bursts = 1
	state().heat = 5
	_shoot()
	p._tick_timers(STEP)
	assert(state().bursts == 2 and p.lab.kill_procs == 1)

	await arm(GL,["lab:gl_chain"])
	_impact()
	assert(p.lab.grenades.echoes.is_empty() and p.lab.kill_procs == 0)
	target.rank = "boss"
	_impact()
	assert(p.lab.grenades.echoes.size() == 1 and p.lab.kill_procs == 0)
	target.rank = "elite"
	p._tick_timers(0.2)
	_victim(Vector2.LEFT*40)
	_victim(Vector2.RIGHT*40)
	_impact()
	assert(game.kills == 2 and p.lab.grenades.echoes.size() == 1 and p.lab.kill_procs == 1)
	p._tick_timers(0.2)
	_victim()
	_impact(true)
	assert(game.kills == 3 and p.lab.grenades.echoes.is_empty() and p.lab.kill_procs == 1)

	await arm("emp_launcher",["lab:emp_recover"])
	var ammo: int = p.ammo_left
	_impact()
	_impact() # 파쇄만 소모한 회수는 탄약만 보충한다.
	assert(p.ammo_left == ammo-1 and p.lab.kill_procs == 0)
	p._tick_timers(1.35)
	_victim(Vector2.LEFT*40)
	_victim(Vector2.RIGHT*40)
	_impact()
	assert(game.kills == 2 and p.ammo_left == ammo-1 and p.lab.kill_procs == 1)
	_victim(Vector2.RIGHT*40)
	_impact() # 재사용 대기 중에는 처치해도 회수하지 않는다.
	assert(game.kills == 3 and p.ammo_left == ammo-2 and p.lab.kill_procs == 1)
	p._tick_timers(1.35)
	p.ammo_left = 1
	_victim(Vector2.DOWN*12)
	_impact()
	assert(game.kills == 4 and p.lab.kill_procs == 2)
	assert(p.reload_left > 0 and p.reload_total-p.reload_left >= 0.5)
	print("PASS kill-only procs for flame chains, grenade relays and rocket recovery")


func _wave_traits() -> void:
	await arm(PP,["lab:pp_focus_fire"])
	var back = current_scene.field.targets[1][0]
	back.global_position = target_pos+Vector2.UP*48
	current_scene.field.targets[1][1] = back.global_position
	await fire(3,14)
	assert(state().seal > p.lab.now)
	assert(p.lab.hits.states.has(back))
	assert(p.lab.hits.state(back).seal == 0)
	await arm(FT,["lab:ft_melt"])
	target.rank = "normal"
	await fire(3,5)
	assert(state().melt > p.lab.now)
	await fire(1,5)
	assert(state().melt == 0 and state().fracture > p.lab.now)
	await arm("assault_rifle",[])
	target.rank = "normal"
	await fire(4,7)
	assert(state().weak > p.lab.now and target.slow_left > 0)
	_expect(target.slow_mul,0.65,"rifle focus slow")
	print("PASS pistol first contact, early melt and rifle slow")


func _delay_relay() -> void:
	await arm(GL,["lab:gl_delay"],SN,["lab:sn_ap"])
	p.global_position = target_pos + Vector2.DOWN*50
	var first
	for i in 2:
		p._attack(Vector2.UP)
		var g: Dictionary = p.lab.grenades.live.back()
		g.end = target_pos
		await frames(9)
		assert(g.state=="fuse" and p.lab.grenades.live.size()==1)
		if i == 0:
			first = g
	assert(first.state=="spent" and total(GL)>0)
	var damage := total(GL)
	p._try_switch_weapon()
	await fire(1,10)
	assert(p.lab.grenades.live.is_empty() and total(GL)>damage and total(SN)>0)
	print("PASS replacement fuse and point-blank sniper piercing through the fuse")


func _execution() -> void:
	await arm(SN,["lab:sn_rail","lab:sn_execute"])
	target.dummy = false
	target.max_hp = HP
	# 단일 대상 첫 명중만 비교해 두 번째 관통의 확정 치명타를 배제한다.
	for sample in [["normal",100,1.0,1.0],["normal",320,1.0,1.6],
			["normal",320,0.30,1.6*1.8],["boss",320,0.30,1.6*1.35]]:
		target.rank = sample[0]
		target.hp = HP*sample[2]
		p.global_position = target_pos + Vector2.DOWN*sample[1]
		p.ammo_left = 1
		p.reload_left = 0.0
		var before: float = target.hp
		var power := _shoot()
		_expect((before-target.hp)/power,sample[3],str(sample))
	print("PASS 320px first-hit crit and 30% HP execution against normal and boss targets")


func _row() -> Array:
	# 사격장 표적은 원래 체력이 고정된다. 한 프레임 안에서만 실체력으로 측정한다.
	var row := []
	for i in 4:
		var enemy = current_scene.field.targets[i][0]
		enemy.dummy = false
		enemy.max_hp = HP
		enemy.hp = HP
		enemy.global_position = p.global_position + Vector2.UP*(52+12*i)
		row.append(enemy)
	return row


func _heat_limit() -> void:
	await arm(FT,[])
	var row := _row()
	# 점화 3회와 열 누적 5회 후 다음 한 발로 네 적이 동시에 폭발한다.
	for i in 8:
		_shoot()
	var before := row.map(func(e): return e.hp)
	var power := _shoot()
	for i in row.size():
		assert(p.lab.hits.state(row[i]).bursts == 1)
		_expect((before[i]-row[i].hp)/power,1.0+2*1.0,"heat %d" % i)
	print("PASS simultaneous heat explosions capped at two per target")


func _mark_limit() -> void:
	await arm(LZ,["lab:lz_mark"])
	var row := _row()
	# 이동 광선은 두 번째 명중 후에 감전을 건다. 공명 폭발과 방전 피해를 분리한다.
	p.lab.stance(STEP,1.0,false)
	_shoot()
	var before := row.map(func(e): return e.hp)
	var power := _shoot()
	for i in row.size():
		assert(p.lab.hits.state(row[i]).resonate_at > p.lab.now)
		_expect((before[i]-row[i].hp)/power,1.0+2*0.40,"mark %d" % i)
	print("PASS simultaneous resonance explosions capped at two per target")


func _fragment_limit() -> void:
	await arm(SN,["lab:sn_rail","lab:sn_ap","lab:sn_pierce_all"])
	var row := _row()
	for enemy in row:
		p.lab.hits.state(enemy).fracture = p.lab.now+2
	var power := _shoot()
	for i in row.size():
		assert(p.lab.hits.state(row[i]).fracture == 0.0)
		# 본탄 파쇄 보정과 두 번째 적부터 붙는 관통 보정·치명타를 뺀다.
		var direct: float = 1.25*(1.0+0.15*i)*(1.6 if i > 0 else 1.0)
		_expect((HP-row[i].hp)/power-direct,mini(i,2)*0.60,"fragment %d" % i)
	print("PASS armor piercing fragments hit successive targets 0, 1, 2, 2 times")


func _edge_hits() -> void:
	for silver in ["lab:sn_rail","lab:sn_semi"]:
		await arm(SN,[silver,"lab:sn_ap","lab:sn_pierce_all"])
		target.dummy = false
		target.max_hp = HP
		var edge := 24 if silver == "lab:sn_rail" else 31
		for offset in [0,edge]:
			target.hp = HP
			p.global_position = target_pos + Vector2.DOWN*100 + Vector2.RIGHT*offset
			p.ammo_left = 1
			p.reload_left = 0.0
			var power := _shoot()
			await frames(10)
			_expect((HP-target.hp)/power,1.0 if offset == 0 else 0.55,silver)
	print("PASS center and extended edge damage on both rail and projectile shots")


func _trail_refresh() -> void:
	await arm(LZ,["lab:lz_trail"])
	target.dummy = false
	target.max_hp = HP
	target.hp = HP
	var power := _shoot()
	var damage := 0.0
	for frame in range(1,73):
		var before: float = target.hp
		p._tick_timers(STEP)
		damage += before-target.hp
		if frame == 45:
			# 첫 궤적이 남은 0.75초 시점에 같은 사선을 갱신한다. 직격과 방전은 집계에서 제외한다.
			_shoot()
		if frame < 72:
			assert(state().ticks == 0)
	_expect(damage/power,3*0.25,"refreshed trail")
	assert(state().ticks == 4 and state().source == LZ)
	print("PASS overlapping laser trails preserve three ticks and ignite at 1.2s")
