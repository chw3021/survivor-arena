extends CharacterBody2D

const SpriteBank = preload("res://scripts/sprite_bank.gd")

const XP_GEM_SCENE := preload("res://scenes/xp_gem.tscn")

@export var max_hp: float = 30.0
@export var move_speed: float = 95.0
@export var touch_damage: float = 10.0

var hp: float = 30.0
var target: Node2D
var rank: String = "normal" # normal | elite | boss
## walker=걸어오는 잡몹 / runner=돌진 / bomber=원거리 / puller=끌어당김 / bruiser=고체력
var archetype: String = "walker"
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

var _bomb_cd: float = 0.0
var _dash_left: float = 0.0
var _dash_cd: float = 0.8
var _pull_cd: float = 1.6
var _pull_windup: float = 0.0
var _bomb_interval: float = 3.6
var _bomb_delay: float = 0.9
var _bomb_radius: float = 52.0
var _bomb_damage: float = 16.0
var _hold_range: float = 300.0
var _approach_range: float = 360.0
var _fire_range: float = 400.0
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
			_apply_profile("boss", difficulty)
			cultist_title = "보스"
			archetype = "bruiser"
			add_to_group("boss")
		_:
			_apply_normal_archetype(difficulty)
	hp = max_hp
	_bomb_cd = randf_range(0.4, 1.2)
	if rank != "boss" and not has_meta("art"):
		SpriteBank.bind(self, "elite" if rank == "elite" else archetype)
	_apply_rank_visual()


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
		"bomber":
			_apply_profile("bomber", difficulty)
			_bomb_interval = maxf(2.4, 3.8 - difficulty * 0.08)
			_bomb_delay = 0.85
			_bomb_radius = 50.0 + difficulty * 2.0
			_bomb_damage = 14.0 + difficulty * 3.5
			_hold_range = 290.0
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
		"walker":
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
	if not Game.running or Game.screen_lock:
		velocity = Vector2.ZERO
		return
	if has_meta("art"):
		SpriteBank.move(self,velocity)
	stun_left = maxf(0.0, stun_left - delta)
	vuln_left = maxf(0.0, vuln_left - delta)
	slow_left = maxf(0.0, slow_left - delta)
	_tick_mark(delta)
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
	elif archetype == "bomber" and rank == "normal":
		_tick_bomber(delta)
	elif archetype == "puller" and rank == "normal":
		_tick_puller(delta)
	elif archetype == "runner" and rank == "normal":
		_tick_charger(delta)
	else:
		var dir := (target.global_position - global_position).normalized()
		var spd := _step_speed()
		velocity = dir * spd
		move_and_slide()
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


func _same_room_as_target() -> bool:
	return target != null and is_instance_valid(target)


func _tick_charger(delta: float) -> void:
	var to_player := target.global_position - global_position
	var dist := to_player.length()
	var spd := _step_speed()
	_dash_cd = maxf(0.0, _dash_cd - delta)
	if _dash_left > 0.0:
		_dash_left = maxf(0.0, _dash_left - delta)
		velocity = to_player.normalized() * spd * 2.5
	else:
		velocity = to_player.normalized() * spd
		if dist < 210.0 and dist > 48.0 and _dash_cd <= 0.0:
			SpriteBank.cue(self,"attack")
			_dash_left = 0.28
			_dash_cd = 2.6
	move_and_slide()


func _tick_puller(delta: float) -> void:
	var to_player := target.global_position - global_position
	var dist := to_player.length()
	var spd := _step_speed()
	if _pull_windup > 0.0:
		_pull_windup = maxf(0.0, _pull_windup - delta)
		velocity = Vector2.ZERO
		move_and_slide()
		if _pull_windup <= 0.0:
			_release_pull()
		return
	_pull_cd = maxf(0.0, _pull_cd - delta)
	if _pull_cd <= 0.0 and dist < 360.0 and dist > 36.0:
		SpriteBank.cue(self,"attack")
		_pull_cd = 4.4
		_pull_windup = 0.55
		Vfx.enemy_mark(global_position, 0.55, 96.0)
		velocity = Vector2.ZERO
		move_and_slide()
		return
	if dist > 24.0:
		velocity = to_player.normalized() * spd
	else:
		velocity = Vector2.ZERO
	move_and_slide()


func _release_pull() -> void:
	var radius := 108.0
	Vfx.enemy_blast(global_position, radius)
	Sfx.play("explosion", 0.8, -8.0, 30)
	if target == null or not is_instance_valid(target):
		return
	if target.global_position.distance_to(global_position) > radius:
		return
	if target.has_method("apply_pull"):
		target.apply_pull(global_position, 96.0)
	if target.has_method("take_damage"):
		target.take_damage(12.0, false, "끌어당기기")


func _tick_bomber(delta: float) -> void:
	# 플레이어가 다른 화면으로 나가면 그 자리를 조준하지 않는다.
	if not _same_room_as_target():
		velocity = Vector2.ZERO
		move_and_slide()
		return
	var to_player := target.global_position - global_position
	var dist := to_player.length()
	var spd := _step_speed()
	if dist > _approach_range:
		velocity = to_player.normalized() * spd
		move_and_slide()
	elif dist < _hold_range * 0.55:
		# 너무 가까우면 살짝 뒤로 물러나 사거리 유지
		velocity = -to_player.normalized() * (spd * 0.7)
		move_and_slide()
	else:
		velocity = Vector2.ZERO
		move_and_slide()
	# 화면 밖까지 조준하지 않는다. 사거리 밖에서 보낸 시간은 쿨다운에 안 넣는다.
	if dist > _fire_range:
		return
	_bomb_cd = maxf(0.0, _bomb_cd - delta)
	if _bomb_cd <= 0.0:
		SpriteBank.cue(self,"attack")
		_bomb_cd = _bomb_interval
		_fire_bombard()


func _fire_bombard() -> void:
	if target == null or not is_instance_valid(target) or not _same_room_as_target():
		return
	var aim := target.global_position + Vector2(randf_range(-18.0, 18.0), randf_range(-18.0, 18.0))
	Vfx.enemy_mark(aim, _bomb_delay, _bomb_radius * 0.55)
	Sfx.play("support_mortar", 0.85, -10.0, 55)
	_delayed_enemy_bomb(aim, _bomb_delay, _bomb_radius, _bomb_damage)


func _delayed_enemy_bomb(pos: Vector2, delay: float, radius: float, dmg: float) -> void:
	await get_tree().create_timer(delay).timeout
	if not is_instance_valid(self):
		return
	Vfx.enemy_blast(pos, radius)
	Sfx.play("explosion", 0.95, -6.0, 40)
	if target == null or not is_instance_valid(target):
		return
	if target.global_position.distance_to(pos) > radius:
		return
	if target.has_method("take_damage"):
		target.take_damage(dmg, false, "폭격")


func _clamp_boss_arena() -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method("clamp_to_boss_arena"):
		main.clamp_to_boss_arena(self, WorldWrap.box_pad())


func apply_stun(seconds: float) -> void:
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
		SpriteBank.cue(self,"death")
		Game.add_kill()
		Game.slain.emit(self)
		for i in (16 if rank=="boss" else 4):
			Vfx.pixel(global_position,Vector2.from_angle(i*2.4)*float(24+i*3),base_color,0.52 if rank=="boss" else 0.24,6)
		_drop_loot()
		Vfx.burst(global_position, base_color, 6, 80.0, 0.22)
		if rank == "boss" and is_in_group("final_boss") and Game.series != "endless":
			Game.notify_stage_clear()
		call_deferred("queue_free")


func _drop_loot() -> void:
	var parent := get_parent()
	if parent == null:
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
