extends "res://tools/check_arsenal.gd"
## 불사 표적과 거리를 고정하고 이동 입력만 바꾼다. 탄창, 재장전, 투사체, 고유 효과를 실제 전투로 측정한다.
const SECONDS := 30
const DISTANCES := [50,100]


func time_limit() -> float:
	return SECONDS * DISTANCES.size() * 16 + 60.0


func test() -> void:
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	cards = load("res://scripts/arsenal/catalog.gd")
	loadout.set_admin(true)
	root.get_node("Vfx").quiet = true
	loadout.options.guide = false
	var report := []
	for wid in cards.WEAPONS:
		for distance in DISTANCES:
			var fixed := await _sample(wid,distance,false)
			var walk := await _sample(wid,distance,true)
			var rate: float = walk.dps / fixed.dps
			report.append({"weapon":wid,"distance":distance,"rest":fixed,"move":walk,"ratio":rate})
			print("DPS %s %dpx   %.1f (%d)  ->  %.1f (%d)  %d%%" % [wid,distance,fixed.dps,fixed.shots,walk.dps,walk.shots,roundi(100*rate)])
	await scene("main_menu")
	var file := FileAccess.open("res://.godot/arsenal-30s.json",FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"  "))
	file.close()
	quit()


func _sample(wid: String, distance: int, walking: bool) -> Dictionary:
	Input.action_release("move_right")
	loadout.practice = wid
	loadout.lab_config = {"weapons":[wid],"mode":"range","build":{}}
	await scene("main")
	p = current_scene.player
	var target = current_scene.field.targets[2][0]
	# 벽을 미는 상황처럼 실제 위치만 고정하고 자세 판정에는 동일한 방향 입력을 전달한다.
	p.move_speed = 0
	p.global_position = target.global_position+Vector2.DOWN*distance
	if walking:
		Input.action_press("move_right")
	await frames(10)
	assert(p.lab.moving==walking)
	seed(31337)
	var seconds := 0.0
	p.set_physics_process(false)
	var step := 1.0/Engine.physics_ticks_per_second
	var start: float = p.lab.now
	for i in SECONDS*Engine.physics_ticks_per_second:
		await physics_frame
		p.global_position = target.global_position+Vector2.DOWN*distance
		p._tick_timers(step)
		p.synergy.tick(step)
		p.lab.stance(step,1.0 if walking else 0.0,false)
		var count: int = p.attack_count
		p.lab.trigger(step,true,Vector2.UP)
		if wid==GL and p.attack_count != count and p.lab.grenades.uses_cursor():
			p.lab.grenades.live.back().end = target.global_position
	seconds = p.lab.now-start
	Input.action_release("move_right")
	var amount: float = game.book.stats.damage.get(wid,0.0)
	assert(amount > 0 and p.attack_count>0 and absf(seconds-SECONDS)<0.1)
	return {"seconds":seconds,"damage":amount,"shots":p.attack_count,"dps":amount/seconds}
