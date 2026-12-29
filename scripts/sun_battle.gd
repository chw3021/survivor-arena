extends Node2D

const SpriteBank = preload("res://scripts/sprite_bank.gd")
const Pace := preload("res://scripts/battle_pace.gd")

const NAMES := ["광신도 지휘관", "모래술사", "처형자", "대사제", "타락한 수호자", "태양의 사도"]
const WIND_LEAD := 0.68
const MOVES := [
	["rush", "summon", "rush"],
	["wind", "wall"],
	["rush", "rush", "fan"],
	["altar", "fan", "wind"],
	["nova", "slam"],
	["rush", "fan", "summon", "wind", "wall", "nova", "slam"]
]
var transition := 0.0
var boss
var p
var spawner
var index := -1
# 일정의 순번과 실제 보스 종류는 별개다. 마지막 종류는 최종전 전용이다.
var next_index := 0
var concurrent: Array[Node] = []
var scheduler: Node
var phase := 0
var step := 0
var cooldown := 0.0
var storm_cooldown := 0.0
var ember_cooldown := 0.0
var hazards := []
var altar
var ward_time := 0.0
var rushing := 0.0
var dash_hit := false
var start := Vector2.ZERO
var finish := Vector2.ZERO
var _cast_left := 0.0
var _cast_seconds := 0.0
var _cast_dir := Vector2.ZERO


func _ready() -> void:
	p = get_parent().p
	spawner = get_parent().spawner
	Game.slain.connect(_slain)
	if scheduler == null:
		p.dash_finished.connect(_dash_mark)
	z_index = 6


func _dash_mark(at: Vector2) -> void:
	if Loadout.ascended(8) and transition <= 0.0:
		warn(at, 66, 1.2, 12, "대시 낙인")


func _final_guardian() -> bool:
	return Game.boss_phase and Game.series.is_empty() and index == 4 and Loadout.ascended(10)


func begin_mid(kind: int, pos: Vector2) -> Node:
	var encounter = self
	# 이전 보스가 살아 있으면 각자의 공격, 보호막, 장판을 독립적으로 유지한다.
	if index >= 0:
		encounter = get_script().new()
		encounter.scheduler = self
		concurrent.append(encounter)
		get_parent().add_child(encounter)
	encounter.begin(kind, pos)
	return encounter


func _check_schedule() -> void:
	if next_index >= Game.mid_boss_count() or Game.elapsed < Game.next_boss_time(next_index):
		return
	if Loadout.is_normal_run():
		# 개발자 도구 등으로 건너뛴 분의 보스를 한꺼번에 생성하지 않는다.
		next_index = clampi(floori(Game.elapsed / Game.MID_BOSS_INTERVAL) - 1, next_index, Game.MID_BOSS_COUNT - 1)
	elif index >= 0:
		return
	var offset := Vector2(300, -170)
	if index >= 0 or not concurrent.is_empty():
		offset = offset.rotated(next_index * 2.4)
	begin_mid(next_index % (NAMES.size() - 1), spawner._clamp_pattern_pos(p.global_position + offset))
	next_index += 1


func begin(i: int, pos: Vector2) -> void:
	if Game.boss_phase:
		for encounter in concurrent:
			encounter.queue_free()
		concurrent.clear()
	hazards.clear()
	rushing = 0.0
	_cast_left = 0.0
	altar = null
	index = i
	boss = spawner.spawn_boss_at(pos)
	boss.cultist_title = NAMES[i]
	SpriteBank.bind(boss, "boss_%d" % (i+1))
	if Loadout.is_normal_run():
		boss.max_hp = Pace.boss_hp(Game.elapsed, Game.boss_phase, i == 5)
	else:
		boss.max_hp = ceilf(boss.max_hp * (2.5 if i == 5 else 1.6))
	boss.hp = boss.max_hp
	if i == 5:
		boss.add_to_group("final_boss")
	step = 0
	phase = 0
	cooldown = 1.8
	boss.begin_hold(1.2)
	get_parent().boss_banner(("최종전" if i == 5 or _final_guardian() else "중간 보스") + "   /   " + NAMES[i])
	Vfx.ring(pos, Color("ffcd75"), 155, 1.1)
	# 전투 순서에 따라 결정하므로 이어하기와 곡 반복은 순서에 영향을 주지 않는다.
	var track: String = Sfx.BGM_FINAL if i == 5 else Sfx.BGM_MIDBOSSES[i % Sfx.BGM_MIDBOSSES.size()]
	Sfx.play_bgm(track)


func _slain(enemy) -> void:
	if scheduler == null and ember_cooldown <= 0 and Loadout.ascended(9) and randf() < 0.12:
		ember_cooldown = 0.4
		warn(enemy.global_position, 62, 1.05, 10, "잔불")
	if enemy != boss:
		return
	if Loadout.options.motion:
		Vfx.ring(enemy.position,Color.GOLD,210,0.85)
		Vfx.ring(enemy.position,Color("ffe4ae"),128,0.48)
		# 사망 잔상만 느리게 재생해 전투 시간과 투사체 이동은 그대로 유지한다.
		if not Loadout.options.low:
			for k in 24:
				Vfx.pixel(enemy.position,Vector2.from_angle(k*TAU/24)*(90+35*(k%3)),Color("ffcd75"),0.65,4,90)
			var ghost := Sprite2D.new()
			ghost.texture = SpriteBank.Art.monster("boss_%d" % (index+1))
			ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			ghost.self_modulate = Color("ffdc9c99")
			ghost.position = enemy.position
			add_child(ghost)
			var slow := ghost.create_tween().set_parallel()
			slow.set_speed_scale(0.35)
			slow.tween_property(ghost,"modulate:a",0.0,0.30)
			slow.tween_property(ghost,"scale",Vector2(1.9,1.9),0.30)
			slow.chain().tween_callback(ghost.queue_free)
	hazards.clear()
	queue_redraw()
	rushing = 0.0
	if is_instance_valid(altar):
		altar.queue_free()
	if Game.series in ["rush", "endless"]:
		Game.round_no += 1
	if Game.boss_phase and (Game.series == "endless" or (Game.series == "rush" and index < 5)):
		transition = 2.5
		if Game.series == "endless":
			Game.next_final = Game.elapsed + 300.0
	if _final_guardian():
		transition = 2.5
		get_parent().boss_banner(NAMES[index] + " 격파   /   " + NAMES[5] + " 출현 임박")
	elif index != 5:
		p.rare_reward()
		get_parent().boss_banner(NAMES[index] + " 격파")
	index = -1
	boss = null
	var main = scheduler if scheduler != null else self
	if scheduler != null:
		scheduler.concurrent.erase(self)
		queue_free()
	if main.index < 0 and main.concurrent.is_empty() and not Game.boss_phase:
		Sfx.play_bgm(Sfx.BGM_ARENA)
	elif Game.series == "rush" and transition > 0:
		Sfx.play_bgm(Sfx.BGM_ARENA)


func warn(pos: Vector2, r: float, delay: float, damage: float, kind: String, motion := Vector2.ZERO, duration := 0.18) -> void:
	hazards.append({"pos":pos,"r":r,"t":delay,"delay":delay,"damage":damage,"kind":kind,"v":motion,"life":duration,"hit":0.0})


func pattern(move: String) -> void:
	SpriteBank.cue(boss,"attack")
	var at: Vector2 = boss.global_position
	var target: Vector2 = p.global_position
	var dir := at.direction_to(target)
	if dir == Vector2.ZERO:
		dir = Vector2.RIGHT
	match move:
		"rush":
			start = at
			finish = at + dir * clampf(at.distance_to(target) + 120, 230, 700)
			if Game.boss_phase:
				finish = WorldWrap.clamp_ellipse(finish, get_parent().get_parent()._arena_center, Vector2(545, 325))
			elif WorldWrap.is_boxed():
				finish = WorldWrap.clamp_box(finish, 55)
			boss.commanding = true
			rushing = 1.22
			dash_hit = false
			cooldown = 1.65
		"fan", "nova":
			_windup(dir, 0.9)
			var n := 9 if move == "fan" else 18
			for i in n:
				var angle := (i - 4) * 0.18 if n == 9 else i * TAU/n
				var ray := dir.rotated(angle)
				warn(at + ray*48, 15, 0.9, 12, "태양 탄막", ray * 225, 3.2)
		"summon":
			for i in 5:
				var pos: Vector2 = at + Vector2.from_angle(i*TAU/5)*145
				if not Game.boss_phase:
					pos = spawner._clamp_pattern_pos(pos)
				var minion = spawner._spawn_formed(pos, "walker")
				minion.begin_hold(0.95)
				Vfx.ring(pos, Color.GOLD, 38, 0.9)
		"altar":
			altar = spawner._spawn_formed(spawner._clamp_pattern_pos(at + dir.orthogonal()*185), "bruiser", "elite")
			altar.commanding = true
			altar.add_to_group("shrine_guard")
			SpriteBank.bind(altar,"altar")
			boss.ward = true
			ward_time = 10.0
			Game.notice.emit("대사제의 보호막  ·  연결된 제단을 파괴하세요")
		"wind":
			_windup(dir, 1.0)
			for i in 3:
				var ray := dir.rotated((i-1)*0.55)
				warn(at + ray*80, 54, 1.0, 9, "회오리", ray * 104, 4.6)
		"wall":
			for i in range(-4, 5):
				if i != 1:
					warn(target + dir.orthogonal()*i*66, 36, 1.35, 10, "모래 장벽", Vector2.ZERO, 3.8)
		"slam":
			warn(target, 145, 1.25, 22, "내려찍기")
			warn(target, 205, 2.05, 16, "내려찍기")
	if Loadout.ascended(7) or phase >= 2:
		warn(target, 76, 1.1, 12, "태양 낙인")


func _windup(dir: Vector2, seconds: float) -> void:
	# 최종 각성의 추가 탄막은 주 패턴(특히 돌진)의 준비 동작을 덮어쓰지 않는다.
	if rushing > 0 or _cast_left > 0:
		return
	boss.commanding = true
	_cast_dir = dir
	_cast_left = seconds
	_cast_seconds = seconds


func _tick_storm(delta: float) -> void:
	if not Game.storm or not Loadout.ascended(3):
		storm_cooldown = 0.0
		return
	storm_cooldown -= delta
	if storm_cooldown > 0:
		return
	storm_cooldown += 5.0
	# 경고선 끝이 모두 예고 시점의 플레이어 위치에 닿도록 한다.
	var target: Vector2 = p.global_position
	for i in 3:
		var velocity := Vector2.from_angle(Game.elapsed + i * TAU / 3) * 250.0
		warn(target - velocity * WIND_LEAD, 44, 1.0, 9, "회오리", velocity, WIND_LEAD * 2.0)


func _process(delta: float) -> void:
	if not Game.running or Game.screen_lock or not Loadout.practice.is_empty() or is_queued_for_deletion():
		return
	ember_cooldown = maxf(0.0, ember_cooldown - delta)
	if transition > 0:
		transition -= delta
		if transition <= 0:
			var world = get_parent().get_parent()
			if Game.series == "endless":
				Game.boss_phase = false
				world._boss_started = false
				world._set_oval_edge(Vector2.ZERO, WorldWrap.ROOM)
				p.position = WorldWrap.clamp_box(p.position, WorldWrap.box_pad())
				get_parent().queue_redraw()
				Sfx.play_bgm(Sfx.BGM_ARENA)
				Game.notice.emit("무한 모드  ·  다음 태양의 사도까지 5분")
			else:
				begin(Game.round_no if Game.series == "rush" else 5, world._arena_center + Vector2(0,-235))
		return
	if scheduler == null and not Game.boss_phase:
		_check_schedule()
	if index >= 0 and is_instance_valid(boss):
		tick_boss(delta)
	if scheduler == null:
		_tick_storm(delta)
	if hazards.is_empty() and index < 0:
		return
	for h in hazards.duplicate():
		h.t -= delta
		if h.t > 0:
			continue
		if h.t <= -h.life:
			hazards.erase(h)
			continue
		if h.t > -delta and h.kind == "내려찍기":
			Game.shake_left = 0.22
			Sfx.play("explosion")
		h.pos += h.v*delta
		h.hit -= delta
		if h.hit <= 0 and p.global_position.distance_to(h.pos) <= h.r+7:
			p.take_damage(h.damage, false, h.kind)
			h.hit = 0.75
	queue_redraw()


func tick_boss(delta: float) -> void:
	if boss.ward:
		ward_time -= delta
		if not is_instance_valid(altar) or altar.hp <= 0 or ward_time <= 0:
			boss.ward = false
			if is_instance_valid(altar):
				altar.queue_free()
	if index == 5:
		var ratio: float = boss.hp / boss.max_hp
		var next := 3 if Loadout.ascended(10) and ratio < 0.18 else (2 if ratio < 0.35 else (1 if ratio < 0.72 else 0))
		if next > phase:
			phase = next
			cooldown = minf(cooldown, 0.5)
			boss.cultist_title = NAMES[index] + "  ·  " + ["여명","정오","일식","최종 각성"][phase]
			get_parent().boss_banner(boss.cultist_title)
			Vfx.ring(boss.position, Color.GOLD, 245, 0.8)
			boss.move_speed = 70.0 + spawner._difficulty() * 4.0 + phase * 14
	if rushing > 0:
		rushing = maxf(0, rushing-delta)
		if rushing > 0.32:
			SpriteBank.pose(boss, "dash", start.direction_to(finish), (1.22-rushing)/0.9, Loadout.options.motion)
		else:
			SpriteBank.pose(boss, "", Vector2.ZERO, 0.0)
			boss.global_position = finish.lerp(start, rushing/0.32)
			if not dash_hit and boss.global_position.distance_to(p.global_position) < 42:
				dash_hit = true
				p.take_damage(17, false, "보스 돌진")
				p.invincible_left = maxf(0.35, p.invincible_left)
		if rushing <= 0:
			boss.commanding = false
		return
	if _cast_left > 0:
		_cast_left = maxf(0, _cast_left-delta)
		if _cast_left > 0:
			SpriteBank.pose(boss, "fan", _cast_dir, 1.0-_cast_left/_cast_seconds, Loadout.options.motion)
		else:
			boss.commanding = false
			SpriteBank.pose(boss, "", Vector2.ZERO, 0.0)
			SpriteBank.cue(boss, "attack")
	cooldown -= delta
	if cooldown <= 0 and _cast_left <= 0:
		cooldown = (3.45 - phase * 0.56) * (0.78 if Loadout.ascended(7) else 1.0)
		var count: int = MOVES[index].size()
		if index == 5:
			count = mini(count, 3+phase*2)
		pattern(MOVES[index][step % count])
		if phase == 3:
			pattern("nova")
		step += 1


func _draw() -> void:
	if index >= 0 and is_instance_valid(boss):
		var at: Vector2 = boss.global_position
		draw_arc(at, 40, 0, TAU, 40, Color("ffc85a"), 2)
		for i in index+1:
			var a := Vector2.from_angle(i*TAU/(index+1)+Game.elapsed)
			draw_line(at+a*41, at+a*53, Color("ffe5a8"), 4)
		if boss.ward and is_instance_valid(altar):
			draw_line(at, altar.position, Color.AQUA, 3)
			draw_circle(at, 50, Color("70fff754"))
			draw_arc(altar.position, 36, 0, TAU, 32, Color.AQUA, 3)
		if rushing > 0:
			draw_line(start, finish, Color("ff502756"), 84)
			draw_line(start, finish, Color("ffde87"), 3)
			var dir := start.direction_to(finish)
			for side in [-1, 1]:
				draw_line(finish, finish-dir.rotated(side*0.52)*25, Color.GOLD, 4)
	for h in hazards:
		var active: bool = h.t <= 0
		draw_circle(h.pos, h.r, Color("ff5923ce") if active else Color("d6241849"))
		draw_arc(h.pos, h.r, 0, TAU, 36, Color("33191ec9"), 5)
		if Loadout.options.contrast:
			for dir in [Vector2.LEFT,Vector2.RIGHT,Vector2.UP,Vector2.DOWN]:
				draw_line(h.pos+dir*h.r,h.pos+dir*(h.r-9),Color.WHITE,3)
		draw_arc(h.pos, h.r, 0, TAU, 36, Color("fff3a4") if active else Color("ff785b"), 2)
		if not active:
			draw_arc(h.pos, h.r, -PI/2, TAU*(1.0-h.t/h.delay)-PI/2, 32, Color("fff1ac"), 3)
			if h.v != Vector2.ZERO:
				var line: Vector2 = h.v*h.life if h.kind == "태양 탄막" else h.v*WIND_LEAD
				draw_line(h.pos, h.pos + line, Color("35182082"), 4)
				draw_line(h.pos, h.pos + line, Color("ffb484bd"), 2)
				var tip: Vector2 = h.pos + line * clampf(1.0-h.t/h.delay, 0.1, 1.0)
				for side in [-1, 1]:
					draw_line(tip, tip - line.normalized().rotated(0.5*side)*10, Color("fff0ac"), 3)
		elif h.kind == "회오리":
			draw_arc(h.pos, h.r*0.62, h.t*6, h.t*6+4.5, 24, Color.WHITE, 3)
