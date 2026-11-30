extends CharacterBody2D

const XP_GEM_SCENE := preload("res://scenes/xp_gem.tscn")

@export var max_hp: float = 30.0
@export var move_speed: float = 95.0
@export var touch_damage: float = 10.0

var hp: float = 30.0
var target: Node2D
var armor: int = DamageTypes.Armor.NONE
var rank: String = "normal" # normal | elite | boss
var stun_left: float = 0.0
var vuln_left: float = 0.0
var _hit_vfx_cd: float = 0.0
var _flash_left: float = 0.0
var base_color: Color = Color(0.72, 0.22, 0.28)
var cultist_title: String = "광신도"

@onready var body_visual: Polygon2D = $BodyVisual


func _ready() -> void:
	hp = max_hp
	add_to_group("enemies")
	_apply_armor_visual()


func setup(player: Node2D, difficulty: float = 1.0, forced_armor: int = -1, enemy_rank: String = "normal") -> void:
	target = player
	rank = enemy_rank
	if rank == "normal":
		armor = DamageTypes.Armor.NONE
	elif forced_armor >= 0:
		armor = forced_armor
	else:
		armor = DamageTypes.random_armor()

	max_hp = 30.0 * difficulty
	match rank:
		"elite":
			max_hp *= 2.4
			move_speed = 88.0 + difficulty * 7.0
			touch_damage = 14.0
			cultist_title = "엘리트 " + str(DamageTypes.ARMOR_NAMES.get(armor, "신도"))
		"boss":
			max_hp *= 8.0
			move_speed = 70.0 + difficulty * 4.0
			touch_damage = 22.0
			cultist_title = "보스 " + str(DamageTypes.ARMOR_NAMES.get(armor, "신도"))
		_:
			match armor:
				DamageTypes.Armor.HEAVY:
					max_hp *= 1.35
					move_speed = 80.0 + difficulty * 6.0
					cultist_title = "중장 집행자"
				DamageTypes.Armor.SPECIAL:
					max_hp *= 0.95
					move_speed = 110.0 + difficulty * 9.0
					cultist_title = "이능 사제"
				_:
					move_speed = 95.0 + difficulty * 8.0
					cultist_title = "경무장 신도"
	hp = max_hp
	_apply_armor_visual()


func _apply_armor_visual() -> void:
	base_color = DamageTypes.ARMOR_COLORS[armor]
	if rank == "normal":
		base_color = Color(0.72, 0.22, 0.28)
	elif rank == "elite":
		base_color = base_color.lightened(0.15)
	elif rank == "boss":
		base_color = base_color.darkened(0.1)
	if body_visual:
		body_visual.color = base_color
		var scale_mul := 1.0
		if rank == "elite":
			scale_mul = 1.35
		elif rank == "boss":
			scale_mul = 2.1
		body_visual.polygon = PackedVector2Array([
			Vector2(0, -16) * scale_mul,
			Vector2(11, -5) * scale_mul,
			Vector2(9, 13) * scale_mul,
			Vector2(-9, 13) * scale_mul,
			Vector2(-11, -5) * scale_mul,
		])


func _physics_process(delta: float) -> void:
	_hit_vfx_cd = maxf(0.0, _hit_vfx_cd - delta)
	if _flash_left > 0.0:
		_flash_left = maxf(0.0, _flash_left - delta)
		if _flash_left <= 0.0 and body_visual and stun_left <= 0.0:
			body_visual.color = base_color
	if not Game.running:
		velocity = Vector2.ZERO
		return
	stun_left = maxf(0.0, stun_left - delta)
	vuln_left = maxf(0.0, vuln_left - delta)
	if stun_left > 0.0:
		velocity = Vector2.ZERO
		return
	if target == null or not is_instance_valid(target):
		velocity = Vector2.ZERO
		return
	var dir := (target.global_position - global_position).normalized()
	velocity = dir * move_speed
	move_and_slide()
	if Game.boss_phase:
		_clamp_boss_arena()


func _clamp_boss_arena() -> void:
	var main := get_tree().current_scene
	if main != null and main.has_method("clamp_to_boss_arena"):
		main.clamp_to_boss_arena(self, 40.0)


func apply_stun(seconds: float) -> void:
	stun_left = maxf(stun_left, seconds)
	if body_visual:
		body_visual.color = Color(0.7, 0.9, 1.0)


func apply_vuln(seconds: float) -> void:
	vuln_left = maxf(vuln_left, seconds)


func take_damage(
	amount: float,
	from_pos: Vector2 = Vector2.ZERO,
	dmg_type: int = DamageTypes.Type.NONE,
	is_emp: bool = false,
	knock_force: float = 40.0
) -> void:
	var mul := DamageTypes.multiplier(dmg_type, armor, is_emp)
	if vuln_left > 0.0:
		mul *= 1.25
	var dealt := amount * mul
	hp -= dealt
	var crit := DmgNumbers.pending_crit
	DmgNumbers.pending_crit = false
	DmgNumbers.spawn(global_position, dealt, DamageTypes.TYPE_COLORS.get(dmg_type, Color.WHITE), crit)
	if body_visual:
		body_visual.color = Color(1.0, 0.85, 0.85)
		# Web WASM: per-hit await coroutines blow the funcref table under fire rate.
		_flash_left = 0.05
	if from_pos != Vector2.ZERO and knock_force > 0.0:
		var knock := (global_position - from_pos).normalized() * knock_force
		global_position += knock
	if _hit_vfx_cd <= 0.0:
		_hit_vfx_cd = 0.07
		Vfx.burst(global_position, DamageTypes.TYPE_COLORS.get(dmg_type, Color.WHITE), 2, 45.0, 0.1)
	if hp <= 0.0:
		Game.add_kill()
		_drop_loot()
		Vfx.burst(global_position, base_color, 6, 80.0, 0.22)
		call_deferred("queue_free")


func _drop_loot() -> void:
	var parent := get_parent()
	if parent == null:
		return
	_spawn_pickup(parent, "xp", 1 if rank == "normal" else (3 if rank == "elite" else 8))
	# 골드
	var gold_amt := 0
	if rank == "boss":
		gold_amt = randi_range(8, 14)
	elif rank == "elite":
		gold_amt = randi_range(3, 5)
	elif randf() < 0.15:
		gold_amt = randi_range(1, 2)
	if gold_amt > 0:
		_spawn_pickup(parent, "gold", gold_amt)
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


func _spawn_pickup(parent: Node, kind: String, amount: int) -> void:
	# Death often happens inside projectile body_entered; defer Area2D enter-tree.
	var gem := XP_GEM_SCENE.instantiate() as Node2D
	var pos := global_position + Vector2(randf_range(-10, 10), randf_range(-10, 10))
	if gem.has_method("setup_loot"):
		gem.setup_loot(target, kind, amount)
	elif gem.has_method("setup"):
		gem.setup(target, amount)
	gem.position = pos
	parent.call_deferred("add_child", gem)