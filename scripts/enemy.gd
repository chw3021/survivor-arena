extends CharacterBody2D

const SpriteBank = preload("res://scripts/sprite_bank.gd")

const XP_GEM_SCENE := preload("res://scenes/xp_gem.tscn")
const EnemyAttack := preload("res://scripts/enemy_attack.gd")
const DASH_TIME := 0.28

@export var max_hp: float = 30.0
@export var move_speed: float = 95.0
@export var touch_damage: float = 10.0

var hp: float = 30.0
var target: Node2D
var rank: String = "normal" # normal | elite | boss
## 일반 몬스터는 archetype, 보스와 정예는 rank로 전투 방식을 결정한다.
var archetype: String = "walker"
var life_id := 0
var spawn_minute := 0
var elemental_frozen: float = 0.0
var elemental_slick: bool = false
var spawner: Node
var _retreat_left := 110.0
var _strafe := 1.0
var stun_left: float = 0.0
var vuln_left: float = 0.0
var slow_left: float = 0.0
var slow_mul: float = 1.0
var _mark_left: float = 0.0
var _mark_node: Node2D
var _link_mark: Sprite2D
var _hit_vfx_cd: float = 0.0
var _flash_left: float = 0.0
var base_color: Color = Color(0.72, 0.22, 0.28)
var cultist_title: String = "광신도"

var _attack: EnemyAttack
var _impact: Vector2
var _dash_velocity := Vector2.ZERO
var _fire_cd := 0.0
var _dash_left := 0.0
var _dash_cd := 0.8
var _pull_cd := 1.6
var _bomb_interval := 3.6
var _bomb_radius := 52.0
var _bomb_damage := 16.0
var _retreat_range := 120.0
var _approach_range := 260.0
var _fire_range := 330.0
var _hold_left: float = 0.0
var _march_exit: bool = false
var _march_dir: Vector2 = Vector2.ZERO
var _march_origin: Vector2 = Vector2.ZERO
var _march_gone: float = 0.0
var _march_weave: float = 0.0
var _march_freq: float = 0.0
var _march_phase: float = 0.0
var _march_speed: float = 2.6
var _spiral_r: float = 0.0
var _spiral_ang: float = 0.0
var _spiral_spin: float = 0.0

@onready var body_visual: Polygon2D = $BodyVisual


func _ready() -> void:
	hp = max_hp
	add_to_group("enemies")
	_apply_rank_visual()


func setup(
	player: Node2D,
	difficulty: float = 1.0,
	enemy_rank: String = "normal",
	enemy_archetype: String = ""
) -> void:
	life_id += 1
	elemental_frozen = 0.0
	elemental_slick = false
	target = player
	rank = enemy_rank
	archetype = enemy_archetype if enemy_archetype != "" else "walker"
	max_hp = 30.0 * difficulty
	match rank:
		"elite":
			_apply_profile("elite", difficulty)
			cultist_title = "엘리트 신도"
			archetype = "bruiser"
		"boss":
			spawn_minute = floori((Game.elapsed + 0.000001) / 60.0)
			_apply_profile("boss", difficulty)
			cultist_title = "보스"
			archetype = "bruiser"
			add_to_group("boss")
		_:
			_apply_normal_archetype(difficulty)
	hp = max_hp
	_fire_cd = randf_range(0.4, 1.2)
	_apply_rank_visual()
	if rank != "boss":
		SpriteBank.bind(self, "elite" if rank == "elite" else archetype)


## 일반 몹만. 엘리트/보스 체력은 setup의 배율을 그대로 쓴다.
func _apply_normal_archetype(difficulty: float) -> void:
	match archetype:
		"walker":
			_apply_profile("walker", difficulty)
			cultist_title = "순례 신도"
		"puller":
			_apply_profile("puller", difficulty)
			_pull_cd = randf_range(1.4, 2.4)
			cultist_title = "견인 사제"
		"bruiser":
			_apply_profile("bruiser", difficulty)
			cultist_title = "중장 신도"
		"shooter", "skirmisher", "sniper", "suppressor":
			_apply_profile("shooter", difficulty)
			cultist_title = EnemyAttack.GUNNERS[archetype]
			match archetype:
				"skirmisher":
					_strafe = -1.0 if randf() < 0.5 else 1.0
					_retreat_range = 170.0
				"sniper":
					_retreat_range = 200.0
					_approach_range = 410.0
					_fire_range = 510.0
				"suppressor":
					_fire_range = 380.0
		"straggler":
			max_hp = 18.0
			move_speed = 55.0
			touch_damage = 2.0
			cultist_title = "낙오 신도"
			add_to_group("rest_mob")
		"kamikaze":
			_apply_profile("kamikaze", difficulty)
			cultist_title = "자폭 신도"
		"bomber":
			_apply_profile("bomber", difficulty)
			_bomb_interval = maxf(2.4, 3.8 - difficulty * 0.08)
			_bomb_radius = 50.0 + difficulty * 2.0
			_bomb_damage = 14.0 + difficulty * 3.5
			_retreat_range = 159.5
			_approach_range = 350.0
			_fire_range = 400.0
			cultist_title = "폭격 사제"
		_:
			archetype = "runner"
			_apply_profile("runner", difficulty)
			cultist_title = "돌진 광신도"


func _apply_rank_visual() -> void:
	_clear_rank_art()
	if rank == "elite":
		_build_elite_look()
		return
	if rank == "boss":
		_build_boss_look()
		return
	var scale_mul := 1.0
	var radius := 11.0
	match archetype:
		"walker", "straggler":
			base_color = Color(0.62, 0.24, 0.28)
			scale_mul = 0.9
			radius = 10.0
		"puller":
			base_color = Color(0.42, 0.2, 0.62)
			scale_mul = 1.12
			radius = 13.0
		"bruiser":
			base_color = Color(0.42, 0.18, 0.22)
			scale_mul = 1.35
			radius = 14.0
		"shooter", "skirmisher", "sniper", "suppressor":
			base_color = Color("5199aa")
		"kamikaze":
			base_color = Color("fa6b37")
		"bomber":
			base_color = Color(0.55, 0.28, 0.55)
			scale_mul = 1.05
			radius = 12.0
		_:
			base_color = Color(0.85, 0.28, 0.22)
			scale_mul = 0.78
			radius = 9.0
	if body_visual:
		body_visual.color = base_color
		if archetype == "bomber":
			body_visual.polygon = PackedVector2Array([
				Vector2(-12, -10) * scale_mul,
				Vector2(12, -10) * scale_mul,
				Vector2(14, 10) * scale_mul,
				Vector2(-14, 10) * scale_mul,
			])
		else:
			body_visual.polygon = PackedVector2Array([
				Vector2(0, -16) * scale_mul,
				Vector2(11, -5) * scale_mul,
				Vector2(9, 13) * scale_mul,
				Vector2(-9, 13) * scale_mul,
				Vector2(-11, -5) * scale_mul,
			])
	_fit_hitbox(radius)
	set("y_sort_origin", 12)


func _build_elite_look() -> void:
	var plate := Color("845021")
	base_color = plate
	_add_rank_poly(PackedVector2Array([
		Vector2(-30, -4), Vector2(-22, -18), Vector2(22, -18), Vector2(30, -4),
		Vector2(24, 16), Vector2(-24, 16),
	]), plate.darkened(0.35), -1)
	if body_visual:
		body_visual.color = plate
		body_visual.polygon = PackedVector2Array([
			Vector2(0, -32),
			Vector2(16, -20),
			Vector2(20, 2),
			Vector2(12, 24),
			Vector2(-12, 24),
			Vector2(-20, 2),
			Vector2(-16, -20),
		])
	_add_rank_poly(PackedVector2Array([
		Vector2(-16, -18), Vector2(-26, -36), Vector2(-8, -20),
	]), Color(0.93, 0.74, 0.28), 1)
	_add_rank_poly(PackedVector2Array([
		Vector2(16, -18), Vector2(26, -36), Vector2(8, -20),
	]), Color(0.93, 0.74, 0.28), 1)
	_add_rank_poly(PackedVector2Array([
		Vector2(-8, -8), Vector2(8, -8), Vector2(8, -4), Vector2(-8, -4),
	]), Color(0.95, 0.9, 0.75), 2)
	_fit_hitbox(18.0)
	set("y_sort_origin", 24)


func _build_boss_look() -> void:
	base_color = Color(0.32, 0.04, 0.07)
	_add_rank_poly(PackedVector2Array([
		Vector2(-58, 8), Vector2(-40, -16), Vector2(-24, 6), Vector2(-34, 30),
	]), Color(0.42, 0.06, 0.1), -1)
	_add_rank_poly(PackedVector2Array([
		Vector2(58, 8), Vector2(40, -16), Vector2(24, 6), Vector2(34, 30),
	]), Color(0.42, 0.06, 0.1), -1)
	if body_visual:
		body_visual.color = base_color
		body_visual.polygon = PackedVector2Array([
			Vector2(0, -48),
			Vector2(26, -24),
			Vector2(34, 6),
			Vector2(22, 36),
			Vector2(-22, 36),
			Vector2(-34, 6),
			Vector2(-26, -24),
		])
	_add_rank_poly(PackedVector2Array([
		Vector2(-20, -22), Vector2(-28, -52), Vector2(-8, -28),
		Vector2(0, -58), Vector2(8, -28), Vector2(28, -52), Vector2(20, -22),
	]), Color(0.95, 0.78, 0.28), 1)
	var gem := Color("ffcb65")
	_add_rank_poly(PackedVector2Array([
		Vector2(0, -6), Vector2(8, 4), Vector2(0, 14), Vector2(-8, 4),
	]), gem, 2)
	_fit_hitbox(26.0)
	set("y_sort_origin", 36)


func _clear_rank_art() -> void:
	var drop: Array = []
	for child in get_children():
		if child.has_meta("rank_art"):
			drop.append(child)
	for child in drop:
		remove_child(child)
		child.free()


func _add_rank_poly(points: PackedVector2Array, color: Color, z: int) -> void:
	var poly := Polygon2D.new()
	poly.polygon = points
	poly.color = color
	poly.z_index = z
	poly.set_meta("rank_art", true)
	poly.visible = not has_meta("art")
	add_child(poly)


func _fit_hitbox(radius: float) -> void:
	var col := get_node_or_null("CollisionShape2D") as CollisionShape2D
	if col == null:
		return
	var circle := CircleShape2D.new()
	circle.radius = radius
	col.shape = circle


func begin_hold(seconds: float) -> void:
	_hold_left = maxf(_hold_left, seconds)
	_clear_march()
	_spiral_r = 0.0
	add_to_group("pattern_units")


func begin_march(dir: Vector2, weave: float = 0.0, freq: float = 0.0, phase: float = 0.0, speed_mul: float = 2.6) -> void:
	if dir.length_squared() < 0.0001:
		return
	_march_dir = dir.normalized()
	var side := Vector2(-_march_dir.y, _march_dir.x)
	_march_origin = global_position - side * sin(phase) * weave
	_march_gone = 0.0
	_march_weave = weave
	_march_freq = freq
	_march_phase = phase
	_march_speed = maxf(0.4, speed_mul)
	_march_exit = true
	if WorldWrap.layout == "oval":
		if (global_position / WorldWrap.ROOM).length_squared() > 1.0:
			hide()
			remove_from_group("enemies")
			set_collision_layer_value(2, false)
	_hold_left = 0.0
	_spiral_r = 0.0
	add_to_group("pattern_units")


func begin_spiral(spin: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var rel := global_position - target.global_position
	_spiral_r = maxf(48.0, rel.length())
	_spiral_ang = rel.angle()
	_spiral_spin = spin
	_clear_march()
	_hold_left = 0.0
	add_to_group("pattern_units")


func _clear_march() -> void:
	_march_exit = false
	_march_gone = 0.0
	_march_weave = 0.0


var dummy := false
var ward := false
var commanding := false

func _physics_process(delta: float) -> void:
	_hit_vfx_cd = maxf(0.0, _hit_vfx_cd - delta)
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		if _flash_left <= 0.0 and body_visual and stun_left <= 0.0:
			body_visual.color = base_color
	if not Game.running or Game.screen_lock or hp <= 0.0 or is_queued_for_deletion():
		velocity = Vector2.ZERO
		return
	if has_meta("art"):
		SpriteBank.move(self,velocity)
	stun_left = maxf(0.0, stun_left - delta)
	vuln_left = maxf(0.0, vuln_left - delta)
	slow_left = maxf(0.0, slow_left - delta)
	_tick_mark(delta)
	if elemental_frozen > 0.0 and rank != "boss":
		_cancel_attack()
		velocity = Vector2.ZERO
		return
	if is_preparing_shot() and _fire_suspended():
		_cancel_attack()
	if dummy or commanding or stun_left > 0.0:
		velocity = Vector2.ZERO
		return
	if target == null or not is_instance_valid(target):
		velocity = Vector2.ZERO
		return
	if _hold_left > 0.0:
		_hold_left = maxf(0.0, _hold_left - delta)
		velocity = Vector2.ZERO
		move_and_slide()
	elif _march_exit:
		_tick_march(delta)
	elif _spiral_r > 0.0:
		_tick_spiral(delta)
	elif _attack:
		_tick_attack(delta)
	elif is_ranged():
		_tick_ranged(delta)
	elif archetype == "kamikaze" and global_position.distance_to(target.global_position) <= 68.0:
		_prepare("explode", Vector2.ZERO, 0.9, 88.0, 18.0)
	elif archetype == "puller" and rank == "normal":
		_tick_puller(delta)
	elif archetype == "runner" and rank == "normal":
		_tick_charger(delta)
	else:
		var dir := (target.global_position - global_position).normalized()
		_move_on_ground(dir * _step_speed(), delta)
	if _march_exit:
		if WorldWrap.layout == "oval":
			var inside := (global_position / WorldWrap.ROOM).length_squared() <= 1.0
			if visible and not inside:
				queue_free()
				return
			if inside and not visible:
				show()
				add_to_group("enemies")
				set_collision_layer_value(2, true)
		if _march_should_vanish():
			queue_free()
			return
		if not WorldWrap.is_boxed() and (not WorldWrap.open_x() or not WorldWrap.open_y()):
			global_position = WorldWrap.clamp_closed(global_position, WorldWrap.room_of(global_position), WorldWrap.box_pad())
		return
	if Game.boss_phase:
		_clamp_boss_arena()
	elif WorldWrap.is_boxed():
		global_position = WorldWrap.clamp_box(global_position, WorldWrap.box_pad())
	elif not WorldWrap.open_x() or not WorldWrap.open_y():
		global_position = WorldWrap.clamp_closed(global_position, WorldWrap.room_of(global_position), WorldWrap.box_pad())


func _tick_march(delta: float) -> void:
	var spd := _step_speed() * _march_speed
	var step := spd * delta
	_march_gone += step
	var side := Vector2(-_march_dir.y, _march_dir.x)
	var lateral := sin(_march_phase + _march_gone * _march_freq) * _march_weave
	var want := _march_origin + _march_dir * _march_gone + side * lateral
	var to := want - global_position
	velocity = to.limit_length(spd * 1.35)
	move_and_slide()


func _tick_spiral(delta: float) -> void:
	_spiral_ang += _spiral_spin * delta
	_spiral_r = maxf(42.0, _spiral_r - 62.0 * delta)
	if _spiral_r <= 42.0:
		_spiral_r = 0.0
		var chase := target.global_position - global_position
		velocity = chase.normalized() * _step_speed() if chase.length_squared() > 1.0 else Vector2.ZERO
		move_and_slide()
		return
	var want := target.global_position + Vector2.from_angle(_spiral_ang) * _spiral_r
	var to := want - global_position
	velocity = to.limit_length(_step_speed() * 1.5)
	move_and_slide()


## 화면 앞으로 지나간 뒤에만 없앤다. 대열의 꼬리와 양 끝은 들어올 때까지 살려 둔다.
func _march_should_vanish() -> bool:
	if _march_gone < 180.0:
		return false
	# ponytail: 긴 뱀 대열도 통과할 거리. 못 지나가면 이 거리에서 제거.
	if _march_gone > 9000.0:
		return true
	if target == null or not is_instance_valid(target):
		return true
	var half := get_viewport().get_visible_rect().size * 0.5
	var ahead := (global_position - target.global_position).dot(_march_dir)
	var half_along := absf(_march_dir.x) * half.x + absf(_march_dir.y) * half.y
	return ahead > half_along + 160.0


func _step_speed() -> float:
	var slow := slow_mul if slow_left > 0.0 else 1.0
	return move_speed * Loadout.enemy_speed_mul * slow


func _move_on_ground(desired: Vector2, delta: float) -> void:
	# 빙판과 기름 위에서는 진행 방향을 바꾸거나 멈출 때 관성이 남는다.
	velocity = velocity.move_toward(desired, _step_speed() * 2.25 * delta) if elemental_slick else desired
	move_and_slide()


func _prepare(kind: String, route: Vector2, seconds: float, radius := 0.0, damage := 0.0) -> void:
	velocity = Vector2.ZERO
	_attack = EnemyAttack.new()
	_attack.prepare(kind, route, seconds, radius, damage)
	_attack.style = archetype
	add_child(_attack)
	if kind == "shell":
		_impact = global_position + route
	_pose()


func _pose() -> void:
	var dir := _attack.path.normalized()
	if dir == Vector2.ZERO:
		dir = global_position.direction_to(target.global_position)
	SpriteBank.pose(self, _attack.kind, dir, _attack.charge / _attack.windup, Loadout.options.motion)
	_attack.queue_redraw()


func _cancel_attack() -> void:
	if _attack:
		_attack.queue_free()
		_attack = null
		SpriteBank.pose(self, "", Vector2.ZERO, 0.0)
	_dash_left = 0.0


func _tick_attack(delta: float) -> void:
	velocity = Vector2.ZERO
	var a := _attack
	if a.kind == "shell":
		# 밀려나도 이미 표시한 착탄점은 바뀌지 않는다.
		a.path = _impact - global_position
	a.charge = minf(a.windup, a.charge + delta)
	if a.charge < a.windup:
		_pose()
		return
	_attack = null
	SpriteBank.pose(self, "", Vector2.ZERO, 0.0)
	SpriteBank.cue(self, "attack")
	match a.kind:
		"shot", "shell":
			a.reparent(get_parent())
			a.launch(target)
			if a.kind == "shell":
				Sfx.play("support_mortar", 0.85, -10.0, 55)
			else:
				Vfx.muzzle_flash(global_position, a.path.normalized(), Color("ff754f"))
			return
		"dash":
			_dash_velocity = a.path / DASH_TIME
			_dash_left = DASH_TIME
			_dash_cd = 2.6
		"pull":
			_pull_cd = 4.4
			Vfx.explosion(global_position, Color("ab83ff"), a.radius)
			Sfx.play("explosion", 0.8, -8.0, 30)
			if target.global_position.distance_to(global_position) <= a.radius:
				target.apply_pull(global_position, 96.0)
				target.take_damage(a.damage, false, "끌어당기기")
		"explode":
			# 스스로 폭발한 경우 플레이어의 처치 연계나 경험치 드롭을 발동하지 않는다.
			hp = 0.0
			Vfx.explosion(global_position, EnemyAttack.RED, a.radius)
			Sfx.play("explosion", 1.1, -7.0, 40)
			if target.global_position.distance_to(global_position) <= a.radius:
				target.take_damage(a.damage, false, cultist_title)
			queue_free()
	a.queue_free()


func _tick_charger(delta: float) -> void:
	var to_player := target.global_position - global_position
	var dist := to_player.length()
	var spd := _step_speed()
	_dash_cd = maxf(0.0, _dash_cd - delta)
	if _dash_left > 0.0:
		# 예고한 직선을 따라 움직인다. 둔화로 짧아질 수 있지만 예고한 길이를 넘지 않는다.
		velocity = _dash_velocity.limit_length(spd * 2.5) * minf(1.0, _dash_left / delta)
		_dash_left = maxf(0.0, _dash_left - delta)
	elif dist < 210.0 and dist > 48.0 and _dash_cd <= 0.0:
		_prepare("dash", to_player.normalized() * spd * 2.5 * DASH_TIME, 0.48, 16)
		return
	else:
		_move_on_ground(to_player.normalized() * spd, delta)
		return
	move_and_slide()


func _tick_puller(delta: float) -> void:
	var to_player := target.global_position - global_position
	var dist := to_player.length()
	_pull_cd = maxf(0.0, _pull_cd - delta)
	if _pull_cd <= 0.0 and dist < 360.0 and dist > 36.0:
		_prepare("pull", Vector2.ZERO, 0.55, 108.0, 12.0)
		return
	_move_on_ground(to_player.normalized() * _step_speed() if dist > 24.0 else Vector2.ZERO, delta)


func is_ranged() -> bool:
	return rank == "normal" and (archetype == "bomber" or archetype in EnemyAttack.GUNNERS)


func is_preparing_shot() -> bool:
	return _attack != null and _attack.kind in ["shot", "shell"]


func _fire_suspended() -> bool:
	return is_instance_valid(spawner) and spawner.fire_suspended()


func _tick_ranged(delta: float) -> void:
	var to_player := target.global_position - global_position
	var dist := to_player.length()
	var dir := to_player.normalized() if dist > 0 else Vector2.RIGHT
	var on_screen := get_viewport_rect().has_point(get_global_transform_with_canvas().origin)
	if on_screen and dist <= _fire_range and not _fire_suspended():
		_fire_cd = maxf(0.0, _fire_cd - delta)
		if _fire_cd <= 0.0:
			var kind := "shell" if archetype == "bomber" else "shot"
			if EnemyAttack.at_limit(get_tree(), kind):
				_fire_cd = randf_range(0.15, 0.35)
			elif archetype == "bomber":
				_prepare("shell", to_player, 0.55, _bomb_radius, _bomb_damage)
				_fire_cd = _bomb_interval
				return
			else:
				match archetype:
					"sniper":
						_prepare("shot", dir * 675.0, 1.35, 8.0, 20.0)
						_fire_cd = 4.4
					"suppressor":
						_prepare("shot", dir * 500.0, 0.95, 5.0, 6.0)
						_fire_cd = 4.0
					_:
						_prepare("shot", dir * 480.0, 0.65, EnemyAttack.SHOT_RADIUS, 8.0)
						_fire_cd = 2.8
				return
	var walk := Vector2.ZERO
	if not on_screen or dist > _approach_range:
		walk = dir * _step_speed()
		_retreat_left = 110.0
	elif archetype == "skirmisher":
		walk = dir.orthogonal() * _strafe * _step_speed() * 0.65
		if dist < _retreat_range and _retreat_left > 0.0:
			var retreat := minf(_retreat_left, _step_speed() * 0.7 * delta)
			walk -= dir * (retreat / delta)
			_retreat_left -= retreat
	elif dist < _retreat_range:
		walk = -dir * (_step_speed() * 0.7)
	_move_on_ground(walk, delta)


func _clamp_boss_arena() -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method("clamp_to_boss_arena"):
		main.clamp_to_boss_arena(self, WorldWrap.box_pad())


func apply_stun(seconds: float) -> void:
	if seconds > 0.0:
		_cancel_attack()
	stun_left = maxf(stun_left, seconds)
	if body_visual:
		body_visual.color = Color(0.7, 0.9, 1.0)


func apply_vuln(seconds: float) -> void:
	vuln_left = maxf(vuln_left, seconds)
	show_mark("vuln", seconds)


func apply_slow(seconds: float, mul: float) -> void:
	slow_left = maxf(slow_left, seconds)
	slow_mul = clampf(mul, 0.2, 1.0)


# 연계 표식은 적마다 한 개만 쓰고, 그림은 모든 적이 공유한다.
const LINK_ICONS := {
	"sentence": [
		Color("ff435c"), Color("fff2be"),
		["..11111..", ".1222221.", "122333221", "121121121", "122222221", ".1121211.", "..11111.."]
	],
	"assault_rifle": [
		Color("ff394e"), Color("ffd1bd"),
		["....1....", "...121...", "...121...", "..12221..", ".1322221.",
		"132222221", "132222221", ".1322221.", "..12221..", "...111..."]
	],
	"flamethrower": [
		Color("ff7626"), Color("fff488"),
		["...1.....", "...11....", "..1221.1.", ".11221121", "122222221",
		"122232221", "122333221", ".1233321.", "..12321..", "...111..."]
	],
	"emp_launcher": [
		Color("ffdd32"), Color("fffad0"),
		["...11111.", "..13321..", "..1321...", ".1321111.", "13322221.",
		".111321..", "...131...", "..131....", "..11.....", ".1......."]
	],
}
static var _link_textures := {}


func set_link_mark(wid: String) -> void:
	if wid not in LINK_ICONS:
		if _link_mark:
			_link_mark.hide()
		return
	if not _link_textures.has(wid):
		var icon: Array = LINK_ICONS[wid]
		var palette := [Color.TRANSPARENT, Color("221526"), icon[0], icon[1]]
		var rows: Array = icon[2]
		var image := Image.create_empty(rows[0].length(), rows.size(), false, Image.FORMAT_RGBA8)
		for y in rows.size():
			for x in rows[y].length():
				if rows[y][x] != ".":
					image.set_pixel(x, y, palette[int(rows[y][x])])
		_link_textures[wid] = ImageTexture.create_from_image(image)
	if not _link_mark:
		_link_mark = Sprite2D.new()
		_link_mark.name = "LinkMark"
		_link_mark.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_link_mark.scale = Vector2(2, 2)
		_link_mark.z_index = 12
		# 일반 적의 회전 표식 옆, 정예와 보스의 머리 장식 위에 배치한다.
		match rank:
			"boss": _link_mark.position = Vector2(0, -72)
			"elite": _link_mark.position = Vector2(0, -51)
			_: _link_mark.position = Vector2(20, -28)
		add_child(_link_mark)
	_link_mark.texture = _link_textures[wid]
	_link_mark.show()


func show_mark(kind: String, seconds: float) -> void:
	_mark_left = maxf(_mark_left, seconds)
	if _mark_node == null or not is_instance_valid(_mark_node):
		_mark_node = Node2D.new()
		_mark_node.name = "StatusMark"
		_mark_node.position = Vector2(0, -30)
		_mark_node.z_index = 6
		add_child(_mark_node)
		var shape := Polygon2D.new()
		shape.name = "Shape"
		_mark_node.add_child(shape)
	var poly := _mark_node.get_node("Shape") as Polygon2D
	match kind:
		"electric":
			poly.color = Color(0.45, 0.95, 1.0, 0.95)
			poly.polygon = PackedVector2Array([
				Vector2(-1.5, -8), Vector2(1.5, -8), Vector2(1.5, -1.5), Vector2(8, -1.5),
				Vector2(8, 1.5), Vector2(1.5, 1.5), Vector2(1.5, 8), Vector2(-1.5, 8),
				Vector2(-1.5, 1.5), Vector2(-8, 1.5), Vector2(-8, -1.5), Vector2(-1.5, -1.5),
			])
		"pierce":
			poly.color = Color(0.95, 0.95, 1.0, 0.95)
			poly.polygon = PackedVector2Array([
				Vector2(0, -9), Vector2(7, 6), Vector2(0, 2), Vector2(-7, 6),
			])
		_:
			poly.color = Color(1.0, 0.42, 0.12, 0.95)
			poly.polygon = PackedVector2Array([
				Vector2(0, -8), Vector2(7, 0), Vector2(0, 8), Vector2(-7, 0),
			])
	_mark_node.visible = true


func _tick_mark(delta: float) -> void:
	if _mark_left <= 0.0:
		if _mark_node != null and is_instance_valid(_mark_node):
			_mark_node.visible = false
		return
	_mark_left = maxf(0.0, _mark_left - delta)
	if _mark_node != null and is_instance_valid(_mark_node):
		_mark_node.visible = true
		_mark_node.rotation += delta * 1.6


func take_damage(
	amount: float,
	from_pos: Vector2 = Vector2.ZERO,
	dmg_type: int = DamageTypes.Type.NONE,
	_is_emp: bool = false,
	knock_force: float = 40.0,
	source: String = ""
) -> void:
	if hp <= 0.0 or ward or not Game.running:
		DmgNumbers.pending_crit = false
		return
	var dealt := amount * (1.25 if vuln_left > 0.0 else 1.0)
	if dummy:
		knock_force = 0.0
	else:
		dealt = minf(hp, dealt)
		hp -= dealt
	if rank == "boss" or is_in_group("shrine_guard"):
		knock_force = 0.0
	Game.book.hit(source if source != "" else str(target.weapon_id), dealt)
	var crit := DmgNumbers.pending_crit
	DmgNumbers.pending_crit = false
	if crit:
		Vfx.pixel(global_position,Vector2(0,-28),Color.GOLD,0.19,7)
	DmgNumbers.spawn(global_position, dealt, DamageTypes.TYPE_COLORS.get(dmg_type, Color.WHITE), crit)
	if body_visual and Loadout.options.flash:
		# Bright flash on hit (no await - WASM funcref safety under fire rate).
		body_visual.color = Color(1.35, 1.35, 1.35)
		_flash_left = 0.08
	if from_pos != Vector2.ZERO and knock_force > 0.0:
		var knock := (global_position - from_pos).normalized() * knock_force
		# 브루저는 덜 밀림, 러너는 더 밀림
		match archetype:
			"bruiser":
				knock *= 0.55
			"runner":
				knock *= 1.15
			"bomber":
				knock *= 0.35
		global_position += knock
		if WorldWrap.layout == "oval" and not Game.boss_phase:
			global_position = WorldWrap.clamp_box(global_position, WorldWrap.box_pad())
	if not dummy and hp > 0 and hp <= max_hp*0.2 and is_instance_valid(target) and target.get("synergy") != null and target.synergy.key() == "executioner":
		set_link_mark("sentence")
	if _hit_vfx_cd <= 0.0:
		_hit_vfx_cd = 0.07
		SpriteBank.cue(self,"hurt")
		Vfx.hit_spark(global_position, DamageTypes.TYPE_COLORS.get(dmg_type, Color.WHITE))
	if hp <= 0.0:
		_cancel_attack()
		SpriteBank.cue(self,"death")
		Game.add_kill()
		Game.slain.emit(self)
		for i in (16 if rank=="boss" else 4):
			Vfx.pixel(global_position,Vector2.from_angle(i*2.4)*float(24+i*3),base_color,0.52 if rank=="boss" else 0.24,6)
		if not is_in_group("practice_threat"):
			_drop_loot()
		Vfx.burst(global_position, base_color, 6, 80.0, 0.22)
		if rank == "boss" and is_in_group("final_boss") and Game.series != "endless":
			Game.notify_stage_clear()
		call_deferred("queue_free")


func _drop_loot() -> void:
	var parent := get_parent()
	if parent == null:
		return
	if archetype == "straggler":
		if randf() < 0.5:
			_spawn_pickup(parent, "xp", 1)
		return
	var lv := 1
	if target != null and is_instance_valid(target) and "level" in target:
		lv = int(target.level)
	var xp_tier := 0
	var xp_mul := 1
	if lv >= 15:
		xp_tier = 3
		xp_mul = 3
	elif lv >= 10:
		xp_tier = 2
		xp_mul = 2
	elif lv >= 5:
		xp_tier = 1
		xp_mul = 2
	var base_xp := 1 if rank == "normal" else (3 if rank == "elite" else 8)
	_spawn_pickup(parent, "xp", maxi(1, base_xp * xp_mul), xp_tier)
	if rank == "elite":
		_spawn_pickup(parent, "xp", randi_range(8, 16), 2)
	# 희귀 자석/하트 (보스 보정)
	var rare_mul := 1.0
	if rank == "elite":
		rare_mul = 2.0
	elif rank == "boss":
		rare_mul = 5.0
	if randf() < 0.01 * rare_mul:
		_spawn_pickup(parent, "magnet", 1)
	if randf() < 0.02 * rare_mul:
		_spawn_pickup(parent, "heart", 1)


func _spawn_pickup(parent: Node, kind: String, amount: int, tier: int = 0) -> void:
	# Death often happens inside projectile body_entered; defer Area2D enter-tree.
	var gem: Node2D = Game.take_gem(XP_GEM_SCENE)
	var pos := global_position + Vector2(randf_range(-10, 10), randf_range(-10, 10))
	if gem.has_method("setup_loot"):
		gem.setup_loot(target, kind, amount, tier)
	elif gem.has_method("setup"):
		gem.setup(target, amount)
	gem.position = pos
	parent.call_deferred("add_child", gem)

static var profiles: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/enemies.json"))


func _apply_profile(id: String, difficulty: float) -> void:
	var profile: Dictionary = profiles[id]
	max_hp *= profile.hp
	move_speed = profile.speed + difficulty * profile.speed_growth
	touch_damage = profile.contact
