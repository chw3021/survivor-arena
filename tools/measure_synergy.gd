extends SceneTree
## tools/measure_synergy.py로 실행한다. 실시간 무기 코드와 충돌은 그대로 쓰고, 표적 체력과 조준만 고정한다.
const STEP := 1.0 / 60.0
const OFFSETS := [Vector2(92,0),Vector2(135,0),Vector2(108,32),Vector2(108,-32),Vector2(158,24)]
const PREP := {"flamethrower":3, "assault_rifle":6, "machine_gun":15}
var player_scene: PackedScene
var game
var loadout


class Target extends CharacterBody2D:
	var hp := 1000.0
	var max_hp := 1000.0
	var rank := "boss"
	var dummy := true
	var ward := false
	var vuln_left := 0.0
	var total := 0.0
	func take_damage(amount, _from, _dtype, _emp, _force, _source):
		total += amount * (1.25 if vuln_left > 0.0 else 1.0)
		get_tree().root.get_node("DmgNumbers").pending_crit = false
	func apply_slow(_seconds, _mul):
		pass
	func apply_stun(_seconds):
		pass
	func apply_vuln(seconds):
		vuln_left = seconds


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	call_deferred("run")


func equip(p, wid: String, count: int):
	p._equip_run_weapon(wid)
	for i in count:
		var band: String = AugmentCatalog.BANDS[i/4]
		if i%4==0:
			var pool := AugmentCatalog._filter_augments(wid,band,p.augments)
			for card in AugmentCatalog.CHOICES:
				if card.id in pool and not card.has("unlock"):
					p._grant_offer_card(card.id)
					break
		else:
			p._grant_offer_card(AugmentCatalog.wstat_id(wid,["stat_damage","stat_aspeed","stat_reload"][i%4-1]))
	assert(p.weapon_band_fills().reduce(func(n,v): return n+v,0)==count,wid)
	p._reset_ammo()
	p._save_active_weapon_bag()


# 같은 카드 수에서 성장을 비교할 때는 매번 같은 합법적인 강화 경로를 사용한다.
# 무작위 3장의 편차를 제외하기 위해 추첨 직전 전체 후보에서 고른다.
func upgrade(p, wid: String):
	var before: int = p.weapon_upgrade_count(wid)
	var pool: Array = p._growth_pool(wid)
	var id := ""
	if before%4==0:
		for card in AugmentCatalog.CHOICES:
			if card.id in pool and not card.has("unlock"):
				id = card.id
				break
	else:
		id = AugmentCatalog.wstat_id(wid,["stat_damage","stat_aspeed","stat_reload"][before%4-1])
	assert(id in pool and p._can_gain_new_slot_item(id),str([wid,before,pool,id]))
	p._grant_offer_card(id)
	assert(p.weapon_upgrade_count(wid)==before+1,wid)


func sample(p,targets: Array,a: String,b: String,spent: int,free: int):
	var damage := 0.0
	for t in targets:
		damage += t.total
	var left: int = p.weapon_upgrade_count(a)
	var right: int = p.weapon_upgrade_count(b) if b!="" else 0
	assert(left+right+(1 if b=="" else 2)==spent+free,str([a,b,spent,free,left,right]))
	return [spent,snappedf(damage,0.01),free,left,right,p.synergy.link_xp]


func run():
	var args := OS.get_cmdline_user_args()
	player_scene = load("res://scenes/player.tscn")
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.practice = "pierce_pistol"
	loadout.options.low = true
	loadout.options.motion = false
	loadout.options.flash = false
	loadout.numbers = 0
	root.get_node("Sfx").volume_master = 0
	assert(Engine.physics_ticks_per_second == 60)
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.position = Vector2(492,300)
	event.pressed = true
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	var tasks: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var file := FileAccess.open(args[1],FileAccess.WRITE)
	for job in tasks:
		var row: Dictionary = await measure(job.a,job.b,job.mode,int(job.picks),int(job.targets),int(job.seconds),int(job.seed),int(job.get("hp_cycles",1)))
		job.merge(row)
		file.store_line(JSON.stringify(job))
		file.flush()
	file.close()
	quit()


func measure(a: String,b: String,mode: String,picks: int,count: int,seconds: int,trial: int,hp_cycles: int) -> Dictionary:
	game.reset()
	var progression := mode in ["growth","plain","solo","joint"]
	loadout.practice = "" if mode in ["growth","joint"] else "pierce_pistol"
	seed(trial)
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var p = player_scene.instantiate()
	scene.add_child(p)
	p.synergy.joint.enabled = mode=="joint"
	p.set_physics_process(false)
	p.get_node("Camera2D").enabled = false
	var origin: Vector2 = p.get_global_mouse_position()-OFFSETS[0]
	p.position = origin
	if b != "":
		equip(p,b,9 if mode=="priority" else picks)
	equip(p,a,picks)
	p._pending_levels.clear()
	p._offer_kinds.clear()
	p._pending_passive_picks = 0
	var free := 0
	var timeline := []
	var spent := 2
	var interval := seconds*60/12
	if progression and b=="":
		upgrade(p,a)
	if mode=="off":
		p.synergy = load("res://tools/synergy_off.gd").new(p)
	var targets := []
	for i in count:
		var t := Target.new()
		var c := CollisionShape2D.new()
		c.shape = CircleShape2D.new()
		c.shape.radius = 15
		t.collision_layer = 2
		t.collision_mask = 0
		t.add_child(c)
		scene.add_child(t)
		t.add_to_group("enemies")
		t.position = p.position + OFFSETS[i]
		t.rank = "boss" if count==1 else "normal"
		targets.append(t)
	await physics_frame
	assert(p._wants_fire() and p.get_aim_dir().dot(Vector2.RIGHT)>0.999,str(p.get_aim_dir()))
	seed(trial)
	var start := 0
	var ready := -1
	var n := 0
	var prev := 0
	var forward := 0
	var reverse := 0
	var swaps := 0
	var frames := seconds*60
	for frame in frames:
		if progression:
			while p._pending_passive_picks > 0:
				assert(p._offer_kinds[0]=="synergy")
				p._active_offer_kind = "synergy"
				upgrade(p,p.growth_target())
				free += 1
				p._close_offer()
			if frame>0 and frame%interval==0:
				timeline.append(sample(p,targets,a,b,spent,free))
				var focus := a if b=="" or p.weapon_upgrade_count(a)<p.weapon_upgrade_count(b) else b
				upgrade(p,focus)
				spent += 1
		game.elapsed = frame*STEP
		# 프리즘 샷건 반동으로 사거리 밖까지 밀려나지 않도록 사격 위치를 고정한다.
		p.position = origin
		for i in count:
			var t = targets[i]
			t.vuln_left -= STEP
			t.hp = t.max_hp * (1.0 - fmod(float(frame*hp_cycles)/frames + i*0.2,1.0))
		n += maxi(0,p.attack_count-prev)
		prev = p.attack_count
		if b != "":
			var preparing: bool = p.weapon_id==a
			# 저격총은 발사 즉시 장전이 시작된다. 명중 전에 교체하면 연계가 취소된다.
			var wait_for_hit: bool = preparing or b=="sniper"
			if wait_for_hit and ready<0 and n>=int(PREP.get(p.weapon_id,1)):
				ready = frame+12
			# 선행은 필요 발수 이후 0.2초, 후속은 최소 한 번 발사하고 2초 또는 빈 탄창까지.
			var change: bool = (ready>=0 and frame>=ready) if wait_for_hit else n>0 and (frame-start>=120 or (p.reload_left>0 and frame-start>25))
			if change:
				if p.synergy.rewarded:
					if preparing: reverse += 1
					else: forward += 1
				p._try_switch_weapon()
				swaps += 1
				if mode=="forward" and p.weapon_id==a:
					p.synergy.last_source = ""
				start = frame
				ready = -1
				n = 0
				prev = p.attack_count
		p._tick_timers(STEP)
		p.synergy.tick(STEP)
		p._handle_actions(STEP)
		await physics_frame
	if p.synergy.rewarded:
		if p.weapon_id==b: forward += 1
		else: reverse += 1
	var damage := 0.0
	for t in targets: damage += t.total
	assert(damage>0.0,a)
	var result := {"dps":snappedf(damage/seconds,0.01),"forward":forward,"reverse":reverse,"swaps":swaps}
	if mode=="joint":
		result.joints = p.synergy.joint.fired
		result.joint_damage = snappedf(p.synergy.joint.damage,0.01)
	if progression:
		timeline.append(sample(p,targets,a,b,spent,free))
		result.timeline = timeline
	scene.queue_free()
	await process_frame
	return result
