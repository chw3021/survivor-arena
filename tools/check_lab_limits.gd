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
