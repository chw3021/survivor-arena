extends "res://tools/check_arsenal.gd"
## 실제 일반 전투의 정해진 구간을 독립 실행한다. 사격장 표적, 자동 해금 보너스, 무적은 사용하지 않는다.
const FPS := 60
const STEP := 1.0 / FPS
const THINK := 10
var human: PackedScene
var monster: PackedScene
var spawn_script: Script
var controls
var threats: Array[Vector3] = []
var stay_until := 0
var dash_count := 0
var avoiding := false
var closest
var reach := 0.0


class Sticks extends Node:
	var enabled := true
	var aim_held := false
	var aim_vector := Vector2.RIGHT
	var move_held := true
	var move_vector := Vector2.ZERO


func time_limit() -> float:
	return 999999.0


func test() -> void:
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	cards = load("res://scripts/arsenal/catalog.gd")
	human = load("res://scenes/player.tscn")
	monster = load("res://scenes/enemy.tscn")
	spawn_script = load("res://scripts/enemy_spawner.gd")
	loadout.practice = ""
	loadout.trial = ""
	loadout.perk = ""
	loadout.stage = "oval"
	loadout.options.guide = false
	loadout.options.low = true
	loadout.options.flash = false
	loadout.options.motion = false
	loadout.options.autosave = false
	loadout.numbers = 0
	loadout.shake = false
	loadout.completed.assign(loadout.TRIALS.keys())
	root.size = Vector2i(1280,720)
	root.get_node("Vfx").quiet = true
	root.get_node("Sfx").volume_master = 0
	WorldWrap.configure("oval")
	WorldWrap.apply_map_scale(loadout.map_scale)
	game.set_process(false)
	assert(Engine.physics_ticks_per_second == FPS and loadout.is_normal_run())
	var args := OS.get_cmdline_user_args()
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	var file := FileAccess.open(args[1],FileAccess.WRITE)
	var start := Time.get_ticks_msec()
	var n := 0
	for job in list:
		var row := await fight(job)
		file.store_line(JSON.stringify(row))
		n += 1
		if n%5 == 0 or n == list.size():
			file.flush()
			print("RUN %d/%d %s %d ms" % [n,list.size(),job.weapon,Time.get_ticks_msec()-start])
	file.close()
	print("MAIN WAVES PASS ",n)
	quit()


func fight(job: Dictionary) -> Dictionary:
	var wid: String = job.weapon
	assert(loadout.lab_config.is_empty() and loadout.records_enabled())
	game.reset()
	seed(int(job.seed))
	var field := Node2D.new()
	root.add_child(field)
	current_scene = field
	controls = Sticks.new()
	field.add_child(controls)
	controls.add_to_group("touch_controls")
	p = human.instantiate()
	p.enable_arsenal()
	field.add_child(p)
	p.lab.growth.start()
	assert(p.lab.growth.timed and p._can_gain_new_slot_item("weapon:"+wid))
	# 본게임의 획득 경로로 장착한 뒤 측정 구간에는 카드와 레벨을 고정한다.
	p.apply_passive("weapon:"+wid)
	for id in job.cards:
		if not str(id).is_empty():
			p._grant_offer_card(id)
	if job.has("second"):
		p._grant_offer_card("weapon:"+str(job.second))
		for id in job.other:
			p._grant_offer_card(id)
		assert(p.weapon_augments_for(job.second).size() == 3 and p.synergy.grade() == 2)
	p.lab.growth.timed = false
	for gun in p.equipped_weapon_ids():
		var bag: Dictionary = p.weapon_bags[gun]
		bag.ammo_left = bag.capacity
	p.ammo_left = p._current_weapon().ammo
	p._save_active_weapon_bag()
	# 성장 카드나 레벨 회복을 추가하지 않고, 몬스터가 떨어뜨리는 하트는 그대로 둔다.
	p.xp_to_next = 1000000
	assert(not p.god_mode and p.alive and p.weapon_id == wid and p.weapons_picked_count == (2 if job.has("second") else 1))
	for id in job.cards:
		assert(id == "" or p.weapon_augments_for(wid).has(id))
	var spawner = spawn_script.new()
	spawner.enemy_scene = monster
	field.add_child(spawner)
	spawner.setup(p)
	spawner.set_process(false)
	game.elapsed = job.start
	spawner._wave = 1+floori(game.progression_time()/spawner.wave_duration)
	spawner._wave_timer = spawner.wave_duration-fmod(game.progression_time(),spawner.wave_duration)
	dash_count = 0
	stay_until = 0
	closest = null
	var frames_alive := 0
	var move := 0
	var rest_shots := 0
	var move_shots := 0
	var peak := 0
	var max_frames := int(job.seconds)*FPS
	var start_hp: float = p.hp
	await physics_frame
	for i in max_frames:
		assert(game.running and not p.choosing_passive and not game.boss_phase)
		# 출현 난수는 발사 횟수, 치명타, 드롭 난수와 분리해 매 프레임 같은 조건을 사용한다.
		seed(int(job.seed)*1000003+i)
		game._process(STEP)
		spawner._process(STEP)
		if i%THINK == 0:
			var enemies := get_nodes_in_group("enemies")
			peak = maxi(peak,enemies.size())
			plan(i,enemies)
		aim()
		var fired: int = p.attack_count
		await physics_frame
		frames_alive += 1
		if p.lab.moving:
			move += 1
			move_shots += p.attack_count-fired
		else:
			rest_shots += p.attack_count-fired
		if not p.alive:
			break
	var damage := 0.0
	for amount in game.book.stats.damage.values():
		damage += amount
	var result := {"alive":int(p.alive),"time":snappedf(frames_alive*STEP,0.01),"kills":game.kills,
		"taken":snappedf(game.book.stats.received,0.01),"damage":snappedf(damage,0.01),
		"dashes":dash_count,"move":snappedf(move*STEP,0.01),"procs":p.lab.kill_procs,
		"restShots":rest_shots,"moveShots":move_shots,"peak":peak,"hp":start_hp,
		"cause":"" if p.alive else game.book.stats.cause}
	if job.has("second"):
		result.job = p.synergy.key()
		result.activations = p.synergy.activations
	assert(not p.god_mode and p.level == 1 and (not p.alive or frames_alive == max_frames))
	game.running = false
	current_scene = null
	field.queue_free()
	await process_frame
	await physics_frame
	return result


func aim() -> void:
	if not is_instance_valid(closest) or closest.hp <= 0:
		controls.aim_held = false
		return
	var offset: Vector2 = closest.global_position-p.global_position
	controls.aim_held = offset.length_squared() <= (reach+12)*(reach+12)
	if controls.aim_held:
		var speed: float = p._current_weapon().get("speed",0.0)
		if speed > 0 and p.weapon_id not in [GL,"taser",FT] and not p.has_aug("lab:sn_rail"):
			offset += closest.velocity * minf(0.22, offset.length()/speed)
		controls.aim_vector = offset.normalized()


func hazard(offset: Vector2, radius: float) -> void:
	if offset.length_squared() > (radius+105.0)*(radius+105.0):
		return
	threats.append(Vector3(offset.x,offset.y,radius))
	if offset.length_squared() < radius*radius:
		avoiding = true


func plan(frame: int, enemies: Array) -> void:
	var pos: Vector2 = p.global_position
	var best := INF
	var distance := INF
	var nearby: Array[Vector2] = []
	threats.clear()
	avoiding = false
	closest = null
	reach = p._current_weapon().range
	for e in enemies:
		if e.hp <= 0 or e.ward or e.is_queued_for_deletion():
			continue
		var off: Vector2 = e.global_position-pos
		var d := off.length()
		distance = minf(distance,d)
		var score := d
		if d < reach and e.archetype in ["shooter","bomber","kamikaze"]:
			score *= 0.76
		if score < best:
			closest = e
			best = score
		if d < 155:
			nearby.append(off+e.velocity.limit_length(200.0)*0.20)
		var a = e._attack
		if not a:
			continue
		if a.kind == "shot" or a.kind == "dash":
			hazard(Geometry2D.get_closest_point_to_segment(Vector2.ZERO,off,off+a.path),28)
		else:
			hazard(off+a.path,a.radius+14)
	for a in get_nodes_in_group("enemy_flights"):
		var off: Vector2 = a.global_position-pos
		if a.kind == "shell":
			hazard(off+a.path,a.radius+12)
		else:
			var from: Vector2 = off+a._point(a.flight/a._flight_time())
			hazard(Geometry2D.get_closest_point_to_segment(Vector2.ZERO,from,off+a.path),22)
	# 회피 후 짧게 이동을 유지하고 안전할 때는 충전 사격이 가능하도록 정지한다.
	if avoiding or distance < 54:
		stay_until = frame+16
	var danger := distance < 34 or (avoiding and distance < 75)
	if frame >= stay_until and distance <= reach*0.92:
		controls.move_vector = Vector2.ZERO
		return
	var direction := pos.direction_to(Vector2.ZERO)
	if is_instance_valid(closest) and distance > reach*0.92 and frame >= stay_until:
		direction = pos.direction_to(closest.global_position)
	elif pos.length() < 220:
		direction = Vector2.from_angle(frame*STEP*0.95)
	var choice := direction
	var lowest := INF
	var dash: bool = danger and p.dash_cd_left <= 0.0 and p.dash_left <= 0.0
	for j in 12:
		var dir := Vector2.from_angle(j*TAU/12)
		var step := dir*(94.0 if dash else 50.0)
		var loss := 1.0-dir.dot(direction) + 0.55*(1.0-dir.dot(controls.move_vector))
		loss += (pos+step).distance_to(WorldWrap.clamp_box(pos+step,WorldWrap.box_pad()))*0.35
		for off in nearby:
			loss += 8.0/(1.0+step.distance_squared_to(off)/650.0)
		for area in threats:
			loss += 11.0*maxf(0,1.0-step.distance_to(Vector2(area.x,area.y))/area.z)
		if loss < lowest:
			lowest = loss
			choice = dir
	controls.move_vector = choice
	if dash:
		p.lab.move_input = choice
		p._try_dash()
		if p.dash_left > 0.0:
			dash_count += 1
