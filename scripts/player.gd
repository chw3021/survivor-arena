extends CharacterBody2D

const TURRET_SCENE := preload("res://scenes/turret.tscn")
const DRONE_SCENE := preload("res://scenes/combat_drone.tscn")

signal stats_changed
signal died
signal leveled_up(level: int)
signal passive_choice_offered(options: Array, title: String)
signal slot_awakened(result_id: String, display_name: String)

@export var move_speed: float = 220.0
@export var dash_speed: float = 520.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 1.0
@export var max_hp: float = 100.0

var hp: float = 100.0
var weapon_id: String = "pistol"
var weapon_rank: int = 1
var awakened_weapon_id: String = ""
var attack_cooldown_left: float = 0.0
var dash_left: float = 0.0
var dash_cd_left: float = 0.0
var active_cd_left: float = 0.0
var invincible_left: float = 0.0
var facing: Vector2 = Vector2.RIGHT
var alive: bool = true

var ammo_left: int = 12
var reload_left: float = 0.0
var reload_total: float = 0.0
var sniper_charge: float = 0.0
var laser_charge: float = 0.0
const SNIPER_CHARGE_TIME := 0.85
var attack_count: int = 0
var magazine_count: int = 0

var xp: int = 0
var level: int = 1
var xp_to_next: int = 5

var active_id: String = "ground_blast"
var passives: Dictionary = {} # support id -> rank
var augments: Dictionary = {} # augment id -> rank
var stats_ranks: Dictionary = {} # stat id -> rank
var awakened_augments: Dictionary = {} # awakened id -> rank
var choosing_passive: bool = false
var _pending_passive_picks: int = 0
var _pending_levels: Array[int] = [] # 어떤 레벨 보상인지 큐
var weapon_picked: bool = false
var _offer_options: Array[String] = []
var _offer_title: String = ""
var dash_dir: Vector2 = Vector2.RIGHT

var awaken_left: float = 0.0
var shield_left: float = 0.0
var attack_speed_mul: float = 1.0
var move_speed_mul: float = 1.0
var buff_as_left: float = 0.0
var buff_ms_left: float = 0.0
var next_shot_guaranteed_crit: bool = false
var focus_target_id: int = 0
var focus_stacks: int = 0
var precision_stacks: int = 0
var overheat_stacks: int = 0
var momentum_stacks: int = 0
var melt_stacks: Dictionary = {} # enemy id -> stacks
var resonance_marks: Dictionary = {} # enemy id -> last damage
var bullet_time_left: float = 0.0
var protocol_timer: float = 0.0
var auto_reload_idle: float = 0.0

# 패시브 타이머
var _bomb_support_cd: float = 0.0
var _auto_mine_cd: float = 0.0
var _sniper_support_cd: float = 0.0
var _turret_cd: float = 0.0
var _orbit_cd: float = 0.0
var _drone_cd: float = 0.0
var _tesla_cd: float = 0.0
var _overwatch_cd: float = 0.0
var _hell_furnace_cd: float = 0.0
var _bullet_hymn_cd: float = 0.0
var _mortar_cd: float = 0.0
var _drone_node: Node2D = null

@onready var body_visual: Polygon2D = $BodyVisual
@onready var hitbox: Area2D = $Hurtbox
@onready var attack_area: Area2D = $AttackArea
@onready var attack_shape: CollisionShape2D = $AttackArea/CollisionShape2D

var ammo_label: Label
var aim_overlay: Node2D
var weapon_visual: Sprite2D


func _ready() -> void:
	hp = max_hp
	weapon_id = "pistol"
	attack_area.monitoring = false
	attack_shape.disabled = true
	_setup_ammo_label()
	_setup_aim_overlay()
	_setup_weapon_visual()
	_reset_ammo()
	_update_visual()
	_refresh_ammo_label()
	stats_changed.emit()
	# 1레벨 보상: 무기 선택 (HUD 연결 후 Main에서 트리거)
	_pending_levels.append(1)
	_pending_passive_picks += 1


func _setup_aim_overlay() -> void:
	var script: Script = load("res://scripts/aim_overlay.gd")
	aim_overlay = Node2D.new()
	aim_overlay.set_script(script)
	aim_overlay.set("player", self)
	add_child(aim_overlay)


func _setup_weapon_visual() -> void:
	weapon_visual = Sprite2D.new()
	weapon_visual.centered = true
	weapon_visual.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	weapon_visual.scale = Vector2(2.2, 2.2)
	weapon_visual.z_index = 19
	add_child(weapon_visual)
	_refresh_weapon_visual()


func _setup_ammo_label() -> void:
	ammo_label = Label.new()
	ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ammo_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	ammo_label.position = Vector2(-48, -52)
	ammo_label.size = Vector2(96, 22)
	ammo_label.z_index = 20
	UiTheme.apply_font(ammo_label, 15, Color(0.95, 0.97, 1.0, 0.95))
	ammo_label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	ammo_label.add_theme_constant_override("outline_size", 4)
	add_child(ammo_label)


func _refresh_ammo_label() -> void:
	if ammo_label == null:
		return
	if reload_left > 0.0:
		# 장전은 머리 위 원형 타이머로 표시
		ammo_label.text = ""
		ammo_label.modulate = Color(1, 1, 1)
	else:
		var w := _current_weapon()
		ammo_label.text = "%d/%d" % [ammo_left, int(w["ammo"])]
		ammo_label.modulate = Color(1, 1, 1) if ammo_left > 2 else Color(1.0, 0.45, 0.4)


func _physics_process(delta: float) -> void:
	if alive and not choosing_passive and _pending_passive_picks > 0:
		_offer_passive_choice_if_needed()
	if not alive or choosing_passive or not Game.running:
		return

	_tick_timers(delta)
	_tick_passives(delta)
	_handle_movement(delta)
	_handle_actions(delta)
	move_and_slide()
	_update_weapon_visual()
	_resolve_enemy_touch(delta)
	_tick_shield_contact(delta)


func _tick_timers(delta: float) -> void:
	attack_cooldown_left = maxf(0.0, attack_cooldown_left - delta)
	dash_cd_left = maxf(0.0, dash_cd_left - delta)
	active_cd_left = maxf(0.0, active_cd_left - delta)
	invincible_left = maxf(0.0, invincible_left - delta)
	reload_left = maxf(0.0, reload_left - delta)
	awaken_left = maxf(0.0, awaken_left - delta)
	shield_left = maxf(0.0, shield_left - delta)

	buff_as_left = maxf(0.0, buff_as_left - delta)
	buff_ms_left = maxf(0.0, buff_ms_left - delta)
	if awaken_left <= 0.0 and buff_as_left <= 0.0:
		attack_speed_mul = 1.0
	if awaken_left <= 0.0 and buff_ms_left <= 0.0:
		move_speed_mul = 1.0

	if dash_left > 0.0:
		dash_left = maxf(0.0, dash_left - delta)
		if dash_left <= 0.0:
			_update_visual()

	if reload_left <= 0.0 and ammo_left <= 0:
		_reset_ammo()

	_refresh_ammo_label()
	stats_changed.emit()


func _handle_movement(_delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if dash_left > 0.0:
		velocity = dash_dir * dash_speed
		return

	var ms := move_speed_mul
	if has_aug("ar_light"):
		var mag := maxi(1, int(_base_weapon().get("ammo", 1)))
		ms *= 1.0 + (1.0 - float(ammo_left) / float(mag)) * 0.35
	velocity = input_dir * move_speed * ms


func _weapon_display_id() -> String:
	if awakened_weapon_id != "":
		match awakened_weapon_id:
			"aw_pierce_pistol":
				return "pierce_pistol"
			"aw_shotgun":
				return "shotgun"
			"aw_assault_rifle":
				return "assault_rifle"
			"aw_flamethrower":
				return "flamethrower"
			"aw_taser":
				return "taser"
			"aw_grenade_launcher":
				return "grenade_launcher"
			"aw_sniper":
				return "sniper"
			"aw_machine_gun":
				return "machine_gun"
			"aw_emp_launcher":
				return "emp_launcher"
	return weapon_id


func _held_weapon_texture_path() -> String:
	var icon_id := _weapon_display_id()
	var held_svg := "res://assets/icons/held/%s.svg" % icon_id
	if ResourceLoader.exists(held_svg):
		return held_svg
	var held_png := "res://assets/icons/held/%s.png" % icon_id
	if ResourceLoader.exists(held_png):
		return held_png
	var svg_fallback := "res://assets/icons/%s.svg" % icon_id
	if ResourceLoader.exists(svg_fallback):
		return svg_fallback
	var fallback := "res://assets/icons/%s.png" % icon_id
	return fallback if ResourceLoader.exists(fallback) else ""


func _refresh_weapon_visual() -> void:
	if weapon_visual == null:
		return
	var path := _held_weapon_texture_path()
	weapon_visual.texture = load(path) if path != "" else null
	# Keep handgun silhouette compact; long guns stay larger.
	match _weapon_display_id():
		"pistol", "pierce_pistol":
			weapon_visual.scale = Vector2(1.55, 1.55)
		"shotgun", "flamethrower", "grenade_launcher", "emp_launcher":
			weapon_visual.scale = Vector2(2.05, 2.05)
		_:
			weapon_visual.scale = Vector2(2.15, 2.15)


func _update_weapon_visual() -> void:
	if weapon_visual == null:
		return
	var dir := get_aim_dir()
	if dir == Vector2.ZERO:
		dir = facing
	weapon_visual.position = dir * 20.0 + Vector2(0, -2)
	weapon_visual.rotation = dir.angle()
	weapon_visual.flip_v = absf(dir.angle()) > PI * 0.5


func _deploy_turret(rank: int) -> void:
	var count := 2 if has_awakened("awaken_war_machines") else 1
	for i in range(count):
		var turret := TURRET_SCENE.instantiate()
		get_parent().add_child(turret)
		var side := 1.0 if i == 0 else -1.0
		var offset := facing * 54.0 + facing.orthogonal() * side * float(i) * 36.0
		turret.global_position = global_position + offset
		if turret.has_method("setup"):
			turret.setup(self, rank, DamageTypes.Type.PIERCE, has_awakened("awaken_war_machines"))
	Sfx.play("support_deploy", 1.0, -4.0, 80)
	Vfx.ring(global_position + facing * 40.0, Color(0.75, 0.35, 0.28), 28.0, 0.28)


func _ensure_combat_drone() -> void:
	var want := has_support("combat_drone") or has_awakened("awaken_war_machines")
	if not want:
		if _drone_node != null and is_instance_valid(_drone_node):
			_drone_node.queue_free()
		_drone_node = null
		return
	if _drone_node != null and is_instance_valid(_drone_node):
		if _drone_node.has_method("set_rank"):
			_drone_node.call("set_rank", support_rank("combat_drone"))
		return
	var drone := DRONE_SCENE.instantiate()
	get_parent().add_child(drone)
	drone.global_position = global_position + Vector2(28, -36)
	if drone.has_method("setup"):
		drone.setup(self, support_rank("combat_drone"), has_awakened("awaken_war_machines"))
	_drone_node = drone


func _handle_actions(delta: float) -> void:
	if Input.is_action_just_pressed("dash"):
		_try_dash()
	if Input.is_action_just_pressed("active_item"):
		_try_active()

	_tick_weapon_idle(delta)

	var aim := get_aim_dir()
	facing = aim
	var firing := Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if firing:
		auto_reload_idle = 0.0
		if reload_left > 0.0 or attack_cooldown_left > 0.0:
			return
		if _is_charge_weapon():
			var need := _charge_time()
			if has_aug("lz_repeater"):
				_attack(facing, false)
			else:
				laser_charge = minf(1.0, laser_charge + delta / need) if weapon_id == "taser" else laser_charge
				sniper_charge = minf(1.0, sniper_charge + delta / need) if weapon_id == "sniper" else sniper_charge
				var charged := (weapon_id == "sniper" and sniper_charge >= 1.0) or (weapon_id == "taser" and laser_charge >= 1.0)
				if charged:
					_attack(facing, true)
					sniper_charge = 0.0
					laser_charge = 0.0
		else:
			sniper_charge = 0.0
			laser_charge = 0.0
			_attack(facing, false)
	else:
		if weapon_id == "sniper" and sniper_charge > 0.0:
			sniper_charge = maxf(0.0, sniper_charge - delta * 1.6)
		elif weapon_id == "taser" and laser_charge > 0.0 and not has_aug("lz_repeater"):
			laser_charge = maxf(0.0, laser_charge - delta * 1.6)
		else:
			sniper_charge = 0.0
			laser_charge = 0.0


func _tick_weapon_idle(delta: float) -> void:
	if has_aug("sg_auto_reload") and reload_left <= 0.0 and ammo_left < int(_current_weapon()["ammo"]):
		auto_reload_idle += delta
		if auto_reload_idle >= 0.55:
			auto_reload_idle = 0.0
			ammo_left = mini(int(_current_weapon()["ammo"]), ammo_left + 1)
			_refresh_ammo_label()
	if has_aug("gl_belt") and reload_left <= 0.0 and ammo_left < int(_current_weapon()["ammo"]):
		if randf() < delta * 0.35:
			ammo_left = mini(int(_current_weapon()["ammo"]), ammo_left + 1)
			_refresh_ammo_label()
	if has_aug("ft_reserve") and weapon_id == "flamethrower" and reload_left <= 0.0:
		if randf() < delta * 0.5:
			ammo_left = mini(int(_current_weapon()["ammo"]), ammo_left + 1)
			_refresh_ammo_label()
	if has_aug("ar_momentum"):
		if velocity.length() > 40.0:
			momentum_stacks = mini(30, momentum_stacks + 1)
		else:
			momentum_stacks = maxi(0, momentum_stacks - 2)
	if has_aug("ft_protocol"):
		protocol_timer += delta
	# 전쟁 찬가: 이동 중 시간 왜곡 유지
	if has_awakened("awaken_war_psalm") and velocity.length() > 40.0:
		bullet_time_left = maxf(bullet_time_left, 0.4)
	if bullet_time_left > 0.0:
		bullet_time_left = maxf(0.0, bullet_time_left - delta)
		for body in get_tree().get_nodes_in_group("enemies"):
			if is_instance_valid(body) and body.has_method("apply_stun"):
				body.apply_stun(0.05)
	# 심연 화구: 주변 불의 성역
	if has_awakened("awaken_hell_furnace"):
		_hell_furnace_cd = maxf(0.0, _hell_furnace_cd - delta)
		if _hell_furnace_cd <= 0.0:
			_hell_furnace_cd = 0.55
			_explode_at(global_position, 72.0, 9.0 + float(level) * 0.6, DamageTypes.Type.EXPLOSION, 8.0, false)
			Vfx.ring(global_position, DamageTypes.TYPE_COLORS[DamageTypes.Type.EXPLOSION], 60.0, 0.12)
	# 탄막 성가: 사격 중 지속 탄막
	if has_awakened("awaken_bullet_hymn") and attack_cooldown_left > 0.0 and ammo_left > 0:
		_bullet_hymn_cd = maxf(0.0, _bullet_hymn_cd - delta)
		if _bullet_hymn_cd <= 0.0:
			_bullet_hymn_cd = 0.28
			var hymn_dir := get_aim_dir()
			_spawn_bullet(hymn_dir.rotated(randf_range(-0.22, 0.22)), _current_weapon(), -1.0, 0)


func _try_dash() -> void:
	if dash_cd_left > 0.0 or dash_left > 0.0:
		return
	var move_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if move_dir.length() > 0.05:
		dash_dir = move_dir.normalized()
	elif facing != Vector2.ZERO:
		dash_dir = facing.normalized()
	else:
		dash_dir = Vector2.RIGHT
	var cd := dash_cooldown
	if has_aug("pp_tactical_reload"):
		cd *= 0.75
	dash_left = dash_duration
	dash_cd_left = cd
	invincible_left = dash_duration
	Sfx.play("dash", randf_range(0.95, 1.08))
	Vfx.burst(global_position, Color(0.55, 0.95, 1.0), 8, 180.0, 0.25)
	_update_visual()
	if has_aug("pp_tactical_reload") or has_aug("ar_mac10"):
		_reset_ammo()
	if has_aug("pp_dodge_shot"):
		_spawn_bullet(dash_dir, _current_weapon())
	if has_aug("pp_style"):
		next_shot_guaranteed_crit = true
	if has_aug("ar_adrenaline") or has_aug("mg_anchor"):
		buff_as_left = 2.0
		buff_ms_left = 2.0
		attack_speed_mul = maxf(attack_speed_mul, 1.35)
		move_speed_mul = maxf(move_speed_mul, 1.25)
	if has_aug("ar_bullettime") and randf() < 0.35:
		bullet_time_left = 1.4
	if has_aug("ar_opening"):
		buff_as_left = maxf(buff_as_left, 2.0)
		buff_ms_left = maxf(buff_ms_left, 2.0)
		attack_speed_mul = maxf(attack_speed_mul, 1.3)
		move_speed_mul = maxf(move_speed_mul, 1.25)


func equip_active(id: String) -> void:
	active_id = id
	active_cd_left = 0.0
	stats_changed.emit()


func _try_active() -> void:
	if active_cd_left > 0.0:
		return
	var def := ActiveCatalog.get_by_id(active_id)
	active_cd_left = float(def["cooldown"])
	var scale := DamageTypes.stage_damage_scale(Game.elapsed)
	var dmg := float(def["base_damage"]) * scale
	var dtype: int = int(def["dmg_type"])
	match str(def["id"]):
		"mega_bomb":
			_active_mega_bomb(dmg, dtype)
		"mine_breach":
			_active_mine_breach(dmg, dtype)
		"ground_blast":
			_active_ground_blast(dmg, dtype)
		"mystery_gunman":
			_active_mystery_gunman(dmg, dtype)
		"heli_support":
			_active_heli_support(dmg, dtype)
		"precision_shot":
			_active_precision_shot(dmg, dtype)
		"magnet_storm":
			_active_magnet_storm(dmg, dtype)
		"shock_shield":
			shield_left = 4.0
			invincible_left = maxf(invincible_left, 0.35)
			Sfx.play("electric")
			Vfx.ring(global_position, DamageTypes.TYPE_COLORS[DamageTypes.Type.ELECTRIC], 48.0, 0.4)
		"combat_awaken":
			take_damage(max_hp * 0.08, true)
			awaken_left = 6.0
			attack_speed_mul = 1.45
			move_speed_mul = 1.35
			_flash(Color(1.0, 0.85, 0.35))
		"combat_heal":
			hp = minf(max_hp, hp + max_hp * 0.28)
			Vfx.burst(global_position, Color(0.4, 1.0, 0.55), 12, 100.0, 0.4)
			stats_changed.emit()
		_:
			pass


func _active_mega_bomb(dmg: float, dtype: int) -> void:
	var pos := global_position
	Vfx.telegraph_dot(pos, DamageTypes.TYPE_COLORS[dtype], 1.4)
	await get_tree().create_timer(1.4).timeout
	if not is_instance_valid(self):
		return
	_explode_at(pos, 110.0, dmg, dtype, 90.0, false)
	Sfx.play("explosion", 0.85, 2.0)


func _active_mine_breach(dmg: float, dtype: int) -> void:
	var pos := global_position + facing * 140.0
	Vfx.telegraph_dot(pos, DamageTypes.TYPE_COLORS[dtype], 0.35)
	await get_tree().create_timer(0.35).timeout
	_explode_at(pos, 85.0, dmg, dtype, 55.0, false)
	Sfx.play("explosion", 1.1)


func _active_ground_blast(dmg: float, dtype: int) -> void:
	_explode_at(global_position, 130.0, dmg, dtype, 110.0, false)
	Sfx.play("explosion", 1.0)
	Vfx.ring(global_position, DamageTypes.TYPE_COLORS[dtype], 130.0, 0.3)


func _active_mystery_gunman(dmg: float, dtype: int) -> void:
	Sfx.play("gunshot", 0.9)
	var enemies := _enemies_sorted_by_distance()
	var n := mini(8, enemies.size())
	for i in range(n):
		var e: Node2D = enemies[i]
		_deal_to(e, dmg, dtype, false, 20.0)
		Vfx.burst(e.global_position, DamageTypes.TYPE_COLORS[dtype], 4, 80.0, 0.2)
		Sfx.play("gunshot", randf_range(0.95, 1.15), -6.0)
		await get_tree().create_timer(0.08).timeout


func _active_heli_support(dmg: float, dtype: int) -> void:
	var start := global_position + Vector2(-220, -160)
	var end := global_position + Vector2(220, 160)
	var steps := 10
	for i in range(steps):
		var t := float(i) / float(steps - 1)
		var pos := start.lerp(end, t)
		Vfx.telegraph_dot(pos, DamageTypes.TYPE_COLORS[dtype], 0.12)
		_explode_at(pos, 55.0, dmg, dtype, 25.0, false)
		Sfx.play("gunshot", 0.8, -8.0)
		await get_tree().create_timer(0.12).timeout


func _active_precision_shot(dmg: float, dtype: int) -> void:
	var target := _strongest_enemy()
	if target == null:
		return
	Vfx.telegraph_dot(target.global_position, Color(1, 0.2, 0.2), 0.45)
	await get_tree().create_timer(0.45).timeout
	if is_instance_valid(target):
		_deal_to(target, dmg, dtype, false, 10.0)
		Vfx.burst(target.global_position, DamageTypes.TYPE_COLORS[dtype], 14, 160.0, 0.35)
		Sfx.play("gunshot", 0.7, 3.0)


func _active_magnet_storm(dmg: float, dtype: int) -> void:
	var center := global_position + facing * 90.0
	Vfx.ring(center, DamageTypes.TYPE_COLORS[dtype], 100.0, 0.5)
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		if e.global_position.distance_to(center) > 120.0:
			continue
		e.global_position = e.global_position.lerp(center, 0.45)
	await get_tree().create_timer(0.25).timeout
	_explode_at(center, 110.0, dmg, dtype, 40.0, false)
	Sfx.play("electric")


func has_awakened(id: String) -> bool:
	return awakened_augments.has(id)


func _awakened_keeps_part(id: String) -> bool:
	for recipe in AugmentCatalog.AUGMENT_AWAKENINGS:
		if not awakened_augments.has(str(recipe["result"])):
			continue
		if str(recipe["parts"][0]) == id or str(recipe["parts"][1]) == id:
			return true
	return false


func has_aug(id: String) -> bool:
	if augments.has(id):
		return true
	# awakened recipes keep both material effects while freeing a slot
	return _awakened_keeps_part(id)


func has_support(id: String) -> bool:
	if passives.has(id):
		return true
	return _awakened_keeps_part(id)


func support_rank(id: String) -> int:
	if passives.has(id):
		return int(passives[id])
	if _awakened_keeps_part(id):
		return AugmentCatalog.rank_cap(id)
	return 0


func owned_slot_ranks() -> Dictionary:
	var owned := {}
	for k in stats_ranks.keys():
		owned[str(k)] = int(stats_ranks[k])
	for k in passives.keys():
		owned[str(k)] = int(passives[k])
	for k in augments.keys():
		owned[str(k)] = int(augments[k])
	for k in awakened_augments.keys():
		owned[str(k)] = int(awakened_augments[k])
	return owned


func _stat_rank(id: String) -> int:
	return int(stats_ranks.get(id, 0))


func _slot_item_count() -> int:
	# stats live in a separate tray and do not consume the 6 slots
	return passives.size() + augments.size() + awakened_augments.size()


func _has_slot_item(id: String) -> bool:
	if str(AugmentCatalog.get_by_id(id).get("kind", "")) == "stat":
		return stats_ranks.has(id)
	return passives.has(id) or augments.has(id) or awakened_augments.has(id)


func _slot_rank(id: String) -> int:
	if stats_ranks.has(id):
		return int(stats_ranks[id])
	if passives.has(id):
		return int(passives[id])
	if augments.has(id):
		return int(augments[id])
	if awakened_augments.has(id):
		return int(awakened_augments[id])
	return 0


func _slot_is_full() -> bool:
	return _slot_item_count() >= AugmentCatalog.SLOT_LIMIT


func _all_slot_items() -> Array[String]:
	var out: Array[String] = []
	for id in stats_ranks.keys():
		out.append(str(id))
	for id in passives.keys():
		if not out.has(str(id)):
			out.append(str(id))
	for id in augments.keys():
		if not out.has(str(id)):
			out.append(str(id))
	for id in awakened_augments.keys():
		if not out.has(str(id)):
			out.append(str(id))
	return out


func _can_gain_new_slot_item(id: String) -> bool:
	var def := AugmentCatalog.get_by_id(id)
	var kind := str(def.get("kind", ""))
	# stats: unlimited tray (still rank-capped elsewhere)
	if kind == "stat":
		return true
	if not AugmentCatalog.is_slot_choice(id):
		return true
	if _has_slot_item(id):
		return true
	return not _slot_is_full()


func _stat_pct_table(rank: int) -> float:
	match clampi(rank, 0, 5):
		1:
			return 0.04
		2:
			return 0.08
		3:
			return 0.12
		4:
			return 0.20
		5:
			return 0.28
		_:
			return 0.0


func _is_charge_weapon() -> bool:
	if weapon_id == "sniper":
		return true
	if weapon_id == "taser" and not has_aug("lz_repeater"):
		return true
	return false


func _charge_time() -> float:
	var t := SNIPER_CHARGE_TIME
	if weapon_id == "taser":
		t = float(_base_weapon().get("charge_time", 0.7))
		if has_aug("lz_cool"):
			t *= 0.7
		if has_aug("lz_high"):
			t *= 1.45
		if has_aug("lz_repeater"):
			t *= 0.35
	elif weapon_id == "sniper":
		if has_aug("sn_steady"):
			t *= 0.75
		if has_aug("sn_semi"):
			t *= 0.55
		if has_aug("sn_antimater"):
			t *= 1.2
	return maxf(0.15, t)


func _attack(dir: Vector2, charged: bool = false) -> void:
	facing = dir
	var weapon: Dictionary = _current_weapon()
	if ammo_left <= 0:
		_start_reload(float(weapon["reload"]))
		return

	var ammo_cost := 1
	if has_aug("ft_efficient") and weapon_id == "flamethrower" and randf() < 0.35:
		ammo_cost = 0
	if has_aug("ft_super") and weapon_id == "flamethrower":
		ammo_cost = 2
	if bullet_time_left > 0.0 and has_aug("ar_bullettime"):
		ammo_cost = 0
		next_shot_guaranteed_crit = true
	ammo_left = maxi(0, ammo_left - ammo_cost)

	var cd := float(weapon["cooldown"]) / maxf(0.2, attack_speed_mul)
	if has_aug("ar_p90"):
		overheat_stacks = mini(20, overheat_stacks + 1)
		cd /= 1.0 + float(overheat_stacks) * 0.03
	if has_aug("mg_gatling"):
		overheat_stacks = mini(25, overheat_stacks + 1)
		cd /= 1.0 + float(overheat_stacks) * 0.04
		move_speed_mul = minf(move_speed_mul, 0.85)
	attack_cooldown_left = cd
	attack_count += 1
	_on_attack_fired(weapon)

	var damage := float(weapon["damage"])
	if charged:
		if has_aug("lz_high"):
			damage *= 2.2
		elif weapon_id == "taser":
			damage *= 1.55
	if has_aug("ar_lucky7") and magazine_count > 0 and magazine_count % 7 == 0:
		damage *= 7.0
	if has_aug("ft_protocol") and protocol_timer >= 8.0:
		damage *= 2.0
	var dtype: int = int(weapon["dmg_type"])
	var reach := float(weapon["range"])

	if has_aug("sg_recoil"):
		global_position -= dir * 28.0

	match str(weapon["kind"]):
		"cone":
			_cone_attack(dir, damage, reach, float(weapon["spread"]), dtype)
		"beam":
			_beam_attack(dir, damage, reach, dtype, float(weapon.get("stun", 0.0)), charged)
		"emp_orb":
			_emp_orb_attack(dir, damage, reach, float(weapon["speed"]), float(weapon.get("aoe", 70.0)), dtype)
		"grenade":
			_grenade_attack(dir, weapon, damage)
		_:
			var bursts := maxi(1, int(weapon.get("burst", 1)))
			for b in range(bursts):
				_projectile_attack(dir, weapon, damage)
				if b + 1 < bursts:
					await get_tree().create_timer(0.05).timeout

	if ammo_left <= 0 or (weapon_id == "sniper" and not has_aug("sn_semi")):
		if has_aug("ft_overload") and weapon_id == "flamethrower":
			_explode_at(global_position + dir * 40.0, 90.0, damage * 3.0, DamageTypes.Type.EXPLOSION, 50.0, false)
		if has_aug("mg_overheat") and weapon_id == "machine_gun":
			_explode_at(global_position + dir * 50.0, 70.0, damage * 4.0, DamageTypes.Type.EXPLOSION, 40.0, false)
		_start_reload(float(weapon["reload"]))


func get_aim_dir() -> Vector2:
	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length_squared() > 4.0:
		return to_mouse.normalized()
	return facing.normalized() if facing != Vector2.ZERO else Vector2.RIGHT


func _on_attack_fired(weapon: Dictionary) -> void:
	var shot_key := WeaponCatalog.shot_sfx(weapon)
	var pitch := randf_range(0.94, 1.08)
	var vol_db := -2.0
	var gap := 35
	match str(weapon.get("id", "")):
		"flamethrower":
			pitch = randf_range(0.9, 1.15)
			vol_db = -8.0
			gap = 55
		"machine_gun":
			pitch = randf_range(0.92, 1.1)
			vol_db = -6.0
			gap = 28
		"assault_rifle":
			vol_db = -4.0
			gap = 30
		"sniper":
			pitch = randf_range(0.9, 1.02)
			vol_db = 1.0
			gap = 80
		"shotgun":
			pitch = randf_range(0.88, 1.05)
			vol_db = 0.0
			gap = 60
		"taser", "emp_launcher", "grenade_launcher":
			pitch = randf_range(0.95, 1.12)
			vol_db = -3.0
			gap = 40
		"pierce_pistol":
			vol_db = -2.0
			gap = 32
	Sfx.play(shot_key, pitch, vol_db, gap)

	# 폭발탄약 / EMP충격파
	if has_support("explosive_rounds"):
		var er_rank := support_rank("explosive_rounds")
		var every := maxi(1, 8 - er_rank)
		if attack_count % every == 0:
			var boom_pos := global_position + facing * 70.0
			_explode_at(boom_pos, 55.0, 18.0 + 6.0 * float(er_rank), DamageTypes.Type.EXPLOSION, 30.0, false)
			Sfx.play("support_bomb", 1.15, -5.0, 50)
			if has_awakened("awaken_ordnance_grid"):
				_call_mortar(boom_pos + facing * 90.0, 48.0, 14.0 + 4.0 * float(er_rank), 0.7)
	if has_support("emp_shockwave"):
		var es_rank := support_rank("emp_shockwave")
		var every2 := maxi(1, 10 - es_rank)
		if attack_count % every2 == 0:
			_explode_at(global_position, 90.0, 22.0 + 7.0 * float(es_rank), DamageTypes.Type.ELECTRIC, 35.0, true)
			Sfx.play("electric", 0.9)
			if has_awakened("awaken_storm_lattice"):
				for i in range(4):
					var p := global_position + Vector2.RIGHT.rotated(TAU * 0.25 * float(i)) * 85.0
					_delayed_explode(p, 40.0, 10.0 + 3.0 * float(es_rank), DamageTypes.Type.ELECTRIC, 0.25)


func _projectile_attack(dir: Vector2, weapon: Dictionary, damage_override: float = -1.0) -> void:
	var pellets: int = int(weapon["pellets"])
	var spread: float = float(weapon["spread"])
	if has_aug("mg_storm"):
		pellets += 2
		spread = maxf(spread, 0.18)
	if has_awakened("awaken_bullet_hymn"):
		pellets += 3
		spread = maxf(spread, 0.22)
	for i in range(pellets):
		var angle := 0.0
		if pellets > 1:
			angle = lerpf(-spread, spread, float(i) / float(maxi(1, pellets - 1)))
		elif spread > 0.0:
			angle = randf_range(-spread, spread)
		var shot_dir := dir.rotated(angle)
		_spawn_bullet(shot_dir, weapon, damage_override, 0)


func _spawn_bullet(dir: Vector2, weapon: Dictionary, damage_override: float = -1.0, split_depth: int = 0) -> void:
	_spawn_bullet_at(global_position + dir * 24.0, dir, weapon, damage_override, split_depth)


func _spawn_bullet_at(origin: Vector2, dir: Vector2, weapon: Dictionary, damage_override: float = -1.0, split_depth: int = 0) -> void:
	var dtype: int = int(weapon["dmg_type"])
	var color: Color = DamageTypes.TYPE_COLORS[dtype]
	if split_depth <= 0:
		Vfx.muzzle_flash(origin, dir, color)

	var bolt := Area2D.new()
	bolt.collision_layer = 0
	bolt.collision_mask = 2
	bolt.monitoring = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0 if has_aug("sg_heavy") else 7.0
	shape.shape = circle
	bolt.add_child(shape)
	bolt.add_child(Vfx.projectile_visual(dtype, "bullet"))

	get_parent().add_child(bolt)
	bolt.global_position = origin
	bolt.rotation = dir.angle()
	var trail_w := 8.0
	match dtype:
		DamageTypes.Type.PIERCE:
			trail_w = 7.0
		DamageTypes.Type.EXPLOSION:
			trail_w = 12.0
		DamageTypes.Type.ELECTRIC:
			trail_w = 10.0
		_:
			trail_w = 8.0
	Vfx.attach_trail(bolt, color, trail_w, 12)

	var damage := damage_override if damage_override > 0.0 else float(weapon["damage"])
	if split_depth == 1:
		damage *= 0.55
	elif split_depth >= 2:
		damage *= 0.3
	var reach := float(weapon["range"])
	var speed := float(weapon["speed"])
	if has_aug("sg_heavy"):
		speed *= 0.75
	var pierce_left: int = int(weapon["pierce"])
	if has_aug("sn_pierce_all"):
		pierce_left = 99
	var ricochet_left: int = 0 if split_depth > 0 else (3 if has_aug("pp_ricochet") else 0)
	var traveled := 0.0
	var hit_ids: Dictionary = {}
	var streak_acc := 0.0
	var homing := has_aug("pp_golden") or has_aug("sn_ghost")
	var move_dir := dir
	var alive_bolt := true

	bolt.body_entered.connect(func(body: Node) -> void:
		if not alive_bolt or not is_instance_valid(bolt):
			return
		if not body.is_in_group("enemies"):
			return
		var id := body.get_instance_id()
		if hit_ids.has(id):
			return
		hit_ids[id] = true
		_deal_weapon_hit(body, damage, dtype, false, 28.0, weapon)
		Vfx.hit_spark((body as Node2D).global_position, color)
		var max_split := 2 if has_awakened("awaken_scatter_mass") else 1
		if has_aug("sg_split") and split_depth < max_split:
			var split_at := bolt.global_position
			var next_depth := split_depth + 1
			_spawn_bullet_at(split_at, move_dir.rotated(0.35), weapon, damage * 0.5, next_depth)
			_spawn_bullet_at(split_at, move_dir.rotated(-0.35), weapon, damage * 0.5, next_depth)
		# 도비탄: 같은 탄환을 다음 적으로 꺾는다 (플레이어에서 재발사 금지)
		if pierce_left <= 0:
			if ricochet_left > 0:
				var next := _nearest_enemy_excluding(body as Node2D, 260.0, hit_ids)
				if next != null:
					ricochet_left -= 1
					damage *= 0.72
					move_dir = (next.global_position - bolt.global_position).normalized()
					bolt.rotation = move_dir.angle()
					traveled = maxf(0.0, traveled - 90.0)
					return
			alive_bolt = false
			bolt.set_deferred("monitoring", false)
			bolt.call_deferred("queue_free")
		else:
			pierce_left -= 1
	)

	while alive_bolt and is_instance_valid(bolt) and traveled < reach:
		if homing:
			var target := _homing_target(bolt.global_position, 260.0)
			if target != null:
				move_dir = move_dir.lerp((target.global_position - bolt.global_position).normalized(), 0.12).normalized()
				bolt.rotation = move_dir.angle()
		var step: float = speed / float(Engine.physics_ticks_per_second)
		bolt.global_position += move_dir * step
		traveled += step
		streak_acc += step
		if streak_acc >= 22.0:
			streak_acc = 0.0
			Vfx.trail_streak(bolt.global_position, move_dir, color, 16.0)
		await get_tree().physics_frame

	if is_instance_valid(bolt):
		bolt.set_deferred("monitoring", false)
		bolt.call_deferred("queue_free")


func _cone_attack(dir: Vector2, damage: float, reach: float, spread: float, dtype: int) -> void:
	var color: Color = DamageTypes.TYPE_COLORS[dtype]
	if has_aug("ft_jet"):
		spread *= 0.35
		reach *= 1.45
		damage *= 1.35
	Vfx.muzzle_flash(global_position + dir * 20.0, dir, color)
	Vfx.burst(global_position + dir * 40.0, color, 12, 110.0, 0.22)
	Vfx.ring(global_position + dir * 50.0, color, 28.0, 0.12)
	if has_aug("ft_heart"):
		_explode_at(global_position, 55.0, damage * 0.7, dtype, 20.0, false)
	if has_aug("ft_armageddon"):
		_explode_at(global_position + dir * (reach * 0.6), 40.0, damage * 0.5, dtype, 10.0, false)
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		var to := e.global_position - global_position
		if to.length() > reach:
			continue
		if absf(dir.angle_to(to.normalized())) > spread:
			continue
		if has_aug("ft_vacuum"):
			e.global_position = e.global_position.lerp(global_position + dir * 40.0, 0.12)
		var knock := 18.0
		if has_aug("ft_blast"):
			knock = 42.0
		_deal_weapon_hit(e, damage, dtype, false, knock, _current_weapon())


func _beam_attack(dir: Vector2, damage: float, reach: float, dtype: int, stun: float, charged: bool = false) -> void:
	var color: Color = DamageTypes.TYPE_COLORS[dtype]
	var beam_spread := 0.35
	if has_aug("lz_focus"):
		beam_spread = 0.18
		damage *= 1.4
	Vfx.muzzle_flash(global_position + dir * 18.0, dir, color)
	Vfx.trail_streak(global_position + dir * (reach * 0.55), dir, color, reach * 0.9)
	for i in range(3):
		Vfx.trail_streak(
			global_position + dir * (reach * (0.25 + i * 0.22)) + dir.orthogonal() * randf_range(-6.0, 6.0),
			dir,
			color,
			reach * 0.2
		)
	Vfx.burst(global_position + dir * (reach * 0.5), color, 8, 70.0, 0.18)
	if charged and has_aug("lz_plasma"):
		_explode_at(global_position + dir * reach, 70.0, damage * 1.6, dtype, 35.0, false)
	if charged and has_aug("lz_trail"):
		for i in range(5):
			_explode_at(global_position + dir * (reach * (0.2 + i * 0.15)), 22.0, damage * 0.25, dtype, 5.0, false)
	# 흑광 철도: 충전선 전체 폭발
	if charged and has_awakened("awaken_black_rail"):
		for i in range(8):
			var t := float(i + 1) / 8.0
			_explode_at(global_position + dir * (reach * t), 32.0, damage * 0.4, dtype, 12.0, false)
	if has_aug("lz_afterimage"):
		_explode_at(global_position + dir * (reach * 0.5), 24.0, damage * 0.4, dtype, 5.0, false)
	if has_aug("lz_homing"):
		var n := _nearest_enemy(reach)
		if n != null:
			_deal_weapon_hit(n, damage * 0.55, dtype, false, 8.0, _current_weapon())
			Vfx.trail_streak(n.global_position, dir, color, 40.0)
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		var to := e.global_position - global_position
		if to.length() > reach:
			continue
		if absf(dir.angle_to(to.normalized())) > beam_spread:
			continue
		if charged and has_aug("lz_gravity"):
			e.global_position = e.global_position.lerp(global_position + dir * mini(to.length(), reach * 0.7), 0.2)
		var knock := 12.0
		if charged and has_aug("lz_push"):
			knock = 55.0
		var dealt := _deal_weapon_hit(e, damage, dtype, false, knock, _current_weapon())
		if has_aug("lz_mark"):
			var eid := e.get_instance_id()
			if resonance_marks.has(eid):
				_explode_at(e.global_position, 40.0, float(resonance_marks[eid]), dtype, 15.0, false)
			resonance_marks[eid] = dealt
		if has_aug("lz_split"):
			for other in get_tree().get_nodes_in_group("enemies"):
				if other == e or not is_instance_valid(other):
					continue
				if (other as Node2D).global_position.distance_to(e.global_position) < 70.0:
					_deal_to(other, damage * 0.35, dtype, false, 6.0)
		if e.has_method("apply_stun"):
			e.apply_stun(stun)


func _grenade_attack(dir: Vector2, weapon: Dictionary, damage: float) -> void:
	var dtype: int = int(weapon["dmg_type"])
	var aoe := float(weapon.get("aoe", 78.0))
	var speed := float(weapon["speed"])
	var reach := float(weapon["range"])
	var delay := 0.05
	if has_aug("gl_impact") or has_aug("gl_ap"):
		delay = 0.0
		speed *= 1.6 if has_aug("gl_impact") else 1.35
	if has_aug("gl_delay"):
		delay = 0.55
		damage *= 1.35
	if has_aug("gl_cluster_small"):
		aoe *= 0.7
	if has_aug("gl_ap"):
		aoe *= 0.55
		damage *= 1.45
	if has_aug("gl_thermobaric"):
		damage *= 1.25
	if has_aug("gl_spread"):
		_spawn_grenade(dir.rotated(0.25), weapon, damage * 0.55, aoe * 0.7, speed, reach * 0.85, delay)
		_spawn_grenade(dir.rotated(-0.25), weapon, damage * 0.55, aoe * 0.7, speed, reach * 0.85, delay)
	_spawn_grenade(dir, weapon, damage, aoe, speed, reach, delay)


func _spawn_grenade(dir: Vector2, weapon: Dictionary, damage: float, aoe: float, speed: float, reach: float, fuse: float) -> void:
	var dtype: int = int(weapon["dmg_type"])
	var orb := Area2D.new()
	orb.collision_layer = 0
	orb.collision_mask = 2
	orb.monitoring = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	shape.shape = circle
	orb.add_child(shape)
	orb.add_child(Vfx.projectile_visual(dtype, "orb"))
	get_parent().add_child(orb)
	orb.global_position = global_position + dir * 22.0
	Vfx.muzzle_flash(orb.global_position, dir, DamageTypes.TYPE_COLORS[dtype])
	Vfx.attach_trail(orb, DamageTypes.TYPE_COLORS[dtype], 12.0, 12)

	var traveled := 0.0
	var exploded := false
	var trail_pts: Array[Vector2] = []
	var trail_acc := 0.0
	var leave_path_fire := has_awakened("awaken_blast_liturgy")
	var do_explode := func() -> void:
		if exploded or not is_instance_valid(orb):
			return
		exploded = true
		var pos := orb.global_position
		orb.set_deferred("monitoring", false)
		orb.call_deferred("queue_free")
		if has_aug("gl_gravity"):
			for body in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(body):
					continue
				var e := body as Node2D
				if e.global_position.distance_to(pos) < aoe * 1.3:
					e.global_position = e.global_position.lerp(pos, 0.4)
		var knock := 40.0
		if has_aug("gl_thermobaric"):
			knock = 70.0
		_explode_at(pos, aoe, damage, dtype, knock, false)
		if has_aug("gl_napalm"):
			_explode_at(pos, aoe * 0.8, damage * 0.35, dtype, 10.0, false)
		# 성화 융단 의식: 폭격 경로에 화염
		if leave_path_fire:
			for i in range(trail_pts.size()):
				if i % 2 != 0:
					continue
				_delayed_explode(trail_pts[i], 24.0, damage * 0.22, DamageTypes.Type.EXPLOSION, 0.12 + float(i) * 0.03)
			_delayed_explode(pos, aoe * 0.7, damage * 0.3, DamageTypes.Type.EXPLOSION, 0.35)
		Sfx.play("explosion", 1.0, -2.0, 80)

	orb.body_entered.connect(func(body: Node) -> void:
		if body.is_in_group("enemies") and (has_aug("gl_impact") or has_aug("gl_ap") or fuse <= 0.05):
			do_explode.call()
	)

	while is_instance_valid(orb) and traveled < reach and not exploded:
		var step: float = speed / float(Engine.physics_ticks_per_second)
		orb.global_position += dir * step
		traveled += step
		if leave_path_fire:
			trail_acc += step
			if trail_acc >= 28.0:
				trail_acc = 0.0
				trail_pts.append(orb.global_position)
		await get_tree().physics_frame

	if not exploded:
		if fuse > 0.05:
			await get_tree().create_timer(fuse).timeout
		do_explode.call()


func _emp_orb_attack(dir: Vector2, damage: float, reach: float, speed: float, aoe: float, dtype: int) -> void:
	var orb := Area2D.new()
	orb.collision_layer = 0
	orb.collision_mask = 2
	orb.monitoring = true
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 10.0
	shape.shape = circle
	orb.add_child(shape)
	orb.add_child(Vfx.projectile_visual(dtype, "orb"))
	get_parent().add_child(orb)
	orb.global_position = global_position + dir * 22.0
	var orb_color: Color = DamageTypes.TYPE_COLORS[dtype]
	Vfx.muzzle_flash(orb.global_position, dir, orb_color)
	Vfx.attach_trail(orb, orb_color, 14.0, 14)

	var traveled := 0.0
	var exploded := false
	var do_explode := func() -> void:
		if exploded or not is_instance_valid(orb):
			return
		exploded = true
		var pos := orb.global_position
		orb.set_deferred("monitoring", false)
		orb.call_deferred("queue_free")
		_explode_at(pos, aoe, damage, dtype, 40.0, true)
		# 연쇄 EMP
		if has_aug("em_chain"):
			var chained := 0
			for body in get_tree().get_nodes_in_group("enemies"):
				if chained >= 3 or not is_instance_valid(body):
					continue
				var e := body as Node2D
				var dist := e.global_position.distance_to(pos)
				if dist < 1.0 or dist > aoe * 1.8:
					continue
				_explode_at(e.global_position, aoe * 0.55, damage * 0.55, dtype, 20.0, true)
				chained += 1
		# 이온 폭풍 장판
		if has_aug("em_storm"):
			_delayed_explode(pos, aoe * 0.9, damage * 0.45, dtype, 0.35)
		# 전도 방주: 전격 잔류지대
		if has_awakened("awaken_storm_ark"):
			for i in range(3):
				_delayed_explode(pos, aoe * 0.8, damage * 0.28, dtype, 0.45 + float(i) * 0.4)
		Sfx.play("electric", 0.9, -2.0, 80)

	orb.body_entered.connect(func(body: Node) -> void:
		if body.is_in_group("enemies"):
			do_explode.call()
	)

	while is_instance_valid(orb) and traveled < reach and not exploded:
		var step: float = speed / float(Engine.physics_ticks_per_second)
		orb.global_position += dir * step
		traveled += step
		await get_tree().physics_frame

	if not exploded:
		do_explode.call()


func _tick_passives(delta: float) -> void:
	_bomb_support_cd = maxf(0.0, _bomb_support_cd - delta)
	_auto_mine_cd = maxf(0.0, _auto_mine_cd - delta)
	_sniper_support_cd = maxf(0.0, _sniper_support_cd - delta)
	_turret_cd = maxf(0.0, _turret_cd - delta)
	_orbit_cd = maxf(0.0, _orbit_cd - delta)
	_drone_cd = maxf(0.0, _drone_cd - delta)
	_tesla_cd = maxf(0.0, _tesla_cd - delta)
	_mortar_cd = maxf(0.0, _mortar_cd - delta)
	_ensure_combat_drone()

	if has_support("bomb_support") and _bomb_support_cd <= 0.0:
		var rank: int = support_rank("bomb_support")
		var artillery := has_awakened("awaken_artillery_rite")
		_bomb_support_cd = maxf(1.6 if artillery else 2.2, (3.2 if artillery else 4.0) - 0.4 * float(rank))
		var pos := global_position + facing * 150.0
		_call_air_strike(pos, 60.0, 20.0 + 8.0 * float(rank), 0.75)
		if artillery:
			var pos_b := global_position + facing * 230.0
			_call_air_strike(pos_b, 55.0, 16.0 + 6.0 * float(rank), 0.9)
			for i in range(3):
				var mine_pos := pos + facing.orthogonal() * float(i - 1) * 42.0
				_plant_mine(mine_pos, 48.0, 14.0 + 5.0 * float(rank), 1.05)

	if has_support("auto_mine") and _auto_mine_cd <= 0.0:
		var rank2: int = support_rank("auto_mine")
		_auto_mine_cd = maxf(2.5, 5.0 - 0.45 * float(rank2))
		_plant_mine(global_position, 50.0, 18.0 + 7.0 * float(rank2), 1.0)

	if has_support("mortar_support") and _mortar_cd <= 0.0:
		var rank_m: int = support_rank("mortar_support")
		_mortar_cd = maxf(2.0, 3.8 - 0.3 * float(rank_m))
		var aim := global_position + facing * (180.0 + 20.0 * float(rank_m))
		_call_mortar(aim, 58.0, 22.0 + 7.0 * float(rank_m), 0.95)
		if has_awakened("awaken_ordnance_grid"):
			for i in range(3):
				var side := facing.orthogonal() * float(i - 1) * 50.0
				_call_mortar(aim + side + facing * float(i) * 20.0, 42.0, 14.0 + 4.0 * float(rank_m), 1.1 + float(i) * 0.08)

	if has_support("sniper_support") and _sniper_support_cd <= 0.0:
		var rank3: int = support_rank("sniper_support")
		_sniper_support_cd = maxf(2.0, 3.8 - 0.35 * float(rank3))
		var enemies := get_tree().get_nodes_in_group("enemies")
		if not enemies.is_empty():
			var e: Node2D = enemies[randi() % enemies.size()]
			Vfx.telegraph_strike(e.global_position, DamageTypes.TYPE_COLORS[DamageTypes.Type.PIERCE], 0.55, 18.0)
			Sfx.play("support_laser", 1.05, -6.0, 70)
			_delayed_snipe(e, 22.0 + 9.0 * float(rank3), 0.55)
			if has_awakened("awaken_sky_execution"):
				_fire_orbit_laser_at(e.global_position, rank3)

	if has_support("auto_turret") and _turret_cd <= 0.0:
		var rank_t := support_rank("auto_turret")
		_turret_cd = maxf(5.5, 10.0 - 0.8 * float(rank_t))
		_deploy_turret(rank_t)

	if has_support("orbit_laser") and _orbit_cd <= 0.0:
		var rank_o := support_rank("orbit_laser")
		_orbit_cd = maxf(3.0, 6.0 - 0.4 * float(rank_o))
		_fire_orbit_laser(rank_o)

	if has_support("tesla_coil") and _tesla_cd <= 0.0:
		var rank_te := support_rank("tesla_coil")
		var storm := has_awakened("awaken_storm_lattice")
		_tesla_cd = maxf(0.35 if storm else 0.45, (0.7 if storm else 0.9) - 0.07 * float(rank_te))
		_explode_at(global_position, 75.0 + 8.0 * float(rank_te), 7.0 + 3.0 * float(rank_te), DamageTypes.Type.ELECTRIC, 10.0, false)
		Vfx.ring(global_position, DamageTypes.TYPE_COLORS[DamageTypes.Type.ELECTRIC], 70.0, 0.15)
		Sfx.play("electric", 1.1, -8.0, 60)
		if storm:
			_explode_at(global_position, 100.0, 12.0 + 4.0 * float(rank_te), DamageTypes.Type.ELECTRIC, 20.0, true)
			for i in range(3):
				var lattice := global_position + Vector2.RIGHT.rotated(TAU * float(i) / 3.0 + Game.elapsed) * 70.0
				_delayed_explode(lattice, 36.0, 8.0 + 2.0 * float(rank_te), DamageTypes.Type.ELECTRIC, 0.2 + float(i) * 0.1)

	_overwatch_cd = maxf(0.0, _overwatch_cd - delta)
	if has_aug("sn_overwatch") and _overwatch_cd <= 0.0 and attack_cooldown_left > 0.2:
		_overwatch_cd = 2.8
		var t := _strongest_enemy()
		if t != null:
			_deal_to(t, 18.0 + float(level), DamageTypes.Type.PIERCE, false, 12.0)
			Vfx.burst(t.global_position, DamageTypes.TYPE_COLORS[DamageTypes.Type.PIERCE], 6, 70.0, 0.2)
			# 최후 감시: 자동 저격이 폭발탄
			if has_awakened("awaken_final_watch"):
				_explode_at(t.global_position, 52.0, 20.0 + float(level), DamageTypes.Type.EXPLOSION, 22.0, false)


func _fire_orbit_laser(rank: int) -> void:
	var origin := global_position + Vector2(0, -40)
	var dir := facing
	Sfx.play("support_laser", 0.85, -5.0, 70)
	for i in range(8 + rank):
		var pos := origin + dir * float(i) * 36.0
		_explode_at(pos, 28.0, 8.0 + 3.0 * float(rank), DamageTypes.Type.PIERCE, 5.0, false)
		Vfx.burst(pos, DamageTypes.TYPE_COLORS[DamageTypes.Type.PIERCE], 2, 20.0, 0.1)
		await get_tree().create_timer(0.05).timeout


func _fire_orbit_laser_at(target: Vector2, rank: int) -> void:
	var origin := target + Vector2(0, -220)
	var dir := (target - origin).normalized()
	Sfx.play("support_laser", 1.1, -3.0, 50)
	Vfx.sky_beam(origin, target, DamageTypes.TYPE_COLORS[DamageTypes.Type.PIERCE], 0.45)
	for i in range(6 + rank):
		var t := float(i) / float(maxi(1, 5 + rank))
		var pos := origin.lerp(target, t)
		_explode_at(pos, 26.0, 10.0 + 3.0 * float(rank), DamageTypes.Type.PIERCE, 6.0, false)
		await get_tree().create_timer(0.04).timeout
	_explode_at(target, 48.0, 18.0 + 5.0 * float(rank), DamageTypes.Type.PIERCE, 18.0, false)


func _call_air_strike(pos: Vector2, radius: float, dmg: float, delay: float) -> void:
	Vfx.telegraph_strike(pos, DamageTypes.TYPE_COLORS[DamageTypes.Type.EXPLOSION], delay, radius * 0.55)
	Sfx.play("support_bomb", 0.9, -8.0, 40)
	_delayed_support_explode(pos, radius, dmg, DamageTypes.Type.EXPLOSION, delay, "support_bomb")


func _plant_mine(pos: Vector2, radius: float, dmg: float, delay: float) -> void:
	Vfx.telegraph_strike(pos, Color(0.85, 0.45, 0.2), delay, radius * 0.4)
	Sfx.play("support_mine", 1.0, -7.0, 50)
	_delayed_support_explode(pos, radius, dmg, DamageTypes.Type.EXPLOSION, delay, "support_mine")


func _call_mortar(pos: Vector2, radius: float, dmg: float, delay: float) -> void:
	Vfx.telegraph_strike(pos, Color(0.9, 0.55, 0.25), delay, radius * 0.5)
	Sfx.play("support_mortar", 0.95, -6.0, 45)
	_delayed_support_explode(pos, radius, dmg, DamageTypes.Type.EXPLOSION, delay, "support_bomb")


func _delayed_support_explode(pos: Vector2, radius: float, dmg: float, dtype: int, delay: float, sfx_key: String) -> void:
	await get_tree().create_timer(delay).timeout
	_explode_at(pos, radius, dmg, dtype, 35.0, false)
	Vfx.explosion(pos, DamageTypes.TYPE_COLORS[dtype], radius * 1.1)
	Sfx.play(sfx_key, 1.05, -3.0, 30)


func _delayed_explode(pos: Vector2, radius: float, dmg: float, dtype: int, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	_explode_at(pos, radius, dmg, dtype, 35.0, false)
	Sfx.play("explosion", 1.05, -4.0)


func _delayed_snipe(enemy: Node2D, dmg: float, delay: float) -> void:
	await get_tree().create_timer(delay).timeout
	if is_instance_valid(enemy):
		_deal_to(enemy, dmg, DamageTypes.Type.PIERCE, false, 15.0)
		Sfx.play("shot_sniper", 1.1, -2.0, 40)
		Vfx.burst(enemy.global_position, DamageTypes.TYPE_COLORS[DamageTypes.Type.PIERCE], 8, 90.0, 0.22)
		Vfx.ring(enemy.global_position, DamageTypes.TYPE_COLORS[DamageTypes.Type.PIERCE], 22.0, 0.15)


func _explode_at(pos: Vector2, radius: float, dmg: float, dtype: int, knock: float, is_emp: bool) -> void:
	Vfx.explosion(pos, DamageTypes.TYPE_COLORS[dtype], radius)
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		if e.global_position.distance_to(pos) > radius:
			continue
		_deal_to(e, dmg, dtype, is_emp, knock)


func _deal_to(body: Node, amount: float, dtype: int, is_emp: bool, knock: float) -> void:
	_deal_weapon_hit(body, amount, dtype, is_emp, knock, {})


func _deal_weapon_hit(body: Node, amount: float, dtype: int, is_emp: bool, knock: float, weapon: Dictionary) -> float:
	if not body.has_method("take_damage"):
		return 0.0
	var dmg := amount
	var crit_chance := float(weapon.get("crit_chance", 0.05)) if not weapon.is_empty() else 0.05
	if has_aug("mg_tracer"):
		crit_chance += 0.02 * float(mini(10, focus_stacks))
	if has_aug("ar_mp5"):
		dmg *= 1.0 + 0.02 * float(precision_stacks)
	if has_aug("ar_momentum"):
		dmg *= 1.0 + 0.01 * float(momentum_stacks)
	if has_aug("pp_focus_fire"):
		var eid := body.get_instance_id()
		if eid == focus_target_id:
			focus_stacks = mini(8, focus_stacks + 1)
		else:
			focus_target_id = eid
			focus_stacks = 1
		dmg *= 1.0 + 0.08 * float(focus_stacks)
	if has_aug("ft_melt"):
		var mid := body.get_instance_id()
		melt_stacks[mid] = int(melt_stacks.get(mid, 0)) + 1
		dmg *= 1.0 + 0.12 * float(mini(8, int(melt_stacks[mid])))
	if has_aug("sg_riot") and global_position.distance_to((body as Node2D).global_position) < 110.0:
		dmg *= 1.35
	if has_aug("em_overcharge") and ammo_left <= 0 and weapon_id == "emp_launcher":
		dmg *= 3.0
	var is_crit := next_shot_guaranteed_crit or randf() < crit_chance
	if has_aug("pp_precise_load") and attack_count == 1:
		is_crit = true
	if bullet_time_left > 0.0 and has_aug("ar_bullettime"):
		is_crit = true
	next_shot_guaranteed_crit = false
	if is_crit:
		var crit_mul := 1.75 + 0.15 * float(_stat_rank("stat_crit_dmg"))
		dmg *= crit_mul
	if has_aug("sn_execute") and "hp" in body and "max_hp" in body:
		if float(body.hp) / maxf(1.0, float(body.max_hp)) <= 0.25:
			dmg *= 3.0
	if has_aug("sg_frag") and body.has_method("apply_vuln"):
		body.apply_vuln(3.0)
	elif has_aug("sg_frag") and "vuln_left" in body:
		body.vuln_left = 3.0

	var before_hp := float(body.hp) if "hp" in body else 0.0
	body.take_damage(dmg, global_position, dtype, is_emp, knock)
	Sfx.play("hit", randf_range(0.95, 1.1), -8.0)

	if has_aug("pp_dual") or has_aug("sg_explosive") or has_aug("pp_incendiary"):
		_explode_at((body as Node2D).global_position, 28.0, dmg * 0.35, DamageTypes.Type.EXPLOSION if has_aug("pp_incendiary") else dtype, 12.0, false)
	if has_aug("pp_last_round") and ammo_left <= 0 and (is_crit or has_awakened("awaken_deadeye_rite")):
		var last_pos := (body as Node2D).global_position
		var last_rad := 64.0 if has_awakened("awaken_deadeye_rite") else 48.0
		var last_mul := 1.55 if has_awakened("awaken_deadeye_rite") else 1.2
		_explode_at(last_pos, last_rad, dmg * last_mul, dtype, 25.0, false)
		# 사도 탄환 의식: 성유 잔폭
		if has_awakened("awaken_deadeye_rite"):
			_delayed_explode(last_pos, last_rad * 0.75, dmg * 0.55, DamageTypes.Type.EXPLOSION, 0.35)
	if has_aug("sg_dragon") and ammo_left <= 0:
		_explode_at((body as Node2D).global_position, 55.0, dmg * 1.4, DamageTypes.Type.EXPLOSION, 30.0, false)
	if has_aug("sn_shockwave"):
		_explode_at((body as Node2D).global_position, 45.0, dmg * 0.4, dtype, 20.0, false)
	if has_aug("mg_incendiary") or (has_aug("ar_p90") and overheat_stacks >= 15):
		_explode_at((body as Node2D).global_position, 20.0, dmg * 0.2, DamageTypes.Type.EXPLOSION, 5.0, false)
	if has_aug("ar_ak") and focus_stacks >= 3 and focus_target_id == body.get_instance_id():
		_explode_at((body as Node2D).global_position, 50.0, dmg * 1.5, DamageTypes.Type.EXPLOSION, 30.0, false)
		focus_stacks = 0
	if has_aug("sg_lifesteal"):
		hp = minf(max_hp, hp + dmg * 0.01)
	if has_aug("mg_suppress") and body.has_method("apply_stun"):
		body.apply_stun(0.15)

	var after_hp := float(body.hp) if is_instance_valid(body) and "hp" in body else 0.0
	var killed := is_instance_valid(body) == false or after_hp <= 0.0 or (before_hp > 0.0 and after_hp <= 0.0)
	if not is_instance_valid(body) or ("hp" in body and float(body.hp) <= 0.0):
		killed = true
	if killed:
		if has_aug("ar_mp5"):
			precision_stacks = mini(50, precision_stacks + 1)
		if has_aug("ft_chain") or has_aug("gl_chain"):
			var pos := (body as Node2D).global_position if is_instance_valid(body) else global_position + facing * 40.0
			_explode_at(pos, 55.0, dmg * 0.8, DamageTypes.Type.EXPLOSION, 25.0, false)
		if has_aug("mg_lead"):
			ammo_left = mini(int(_current_weapon()["ammo"]), ammo_left + 3)
		if has_aug("em_feedback"):
			reload_left = maxf(0.0, reload_left - 0.35)
	else:
		if has_aug("ar_mp5") and randf() < 0.08:
			precision_stacks = 0
	return dmg


func add_xp(amount: int = 1) -> void:
	xp += amount
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = 4 + level * 2
		leveled_up.emit(level)
		_pending_levels.append(level)
		_pending_passive_picks += 1
		hp = minf(max_hp, hp + 8.0)
		stats_changed.emit()
	call_deferred("_offer_passive_choice_if_needed")


func _roll_owned_slot_choices(count: int = 3) -> Array[String]:
	var pool: Array[String] = []
	for id in _all_slot_items():
		if _slot_rank(id) < AugmentCatalog.rank_cap(id):
			pool.append(id)
	if weapon_picked and weapon_rank < 5:
		pool.append("weapon_rank:%s" % weapon_id)
	pool.shuffle()
	var out: Array[String] = []
	for id in pool:
		if out.size() >= count:
			break
		out.append(id)
	return out


func _roll_general_choices(count: int = 3) -> Array[String]:
	var out: Array[String] = []
	if weapon_picked and weapon_rank < 5:
		out.append("weapon_rank:%s" % weapon_id)
	var pool := AugmentCatalog.roll_basic_and_support(passives, stats_ranks, 12)
	for id in pool:
		if out.size() >= count:
			break
		if not _can_gain_new_slot_item(id):
			continue
		if not out.has(id):
			out.append(id)
	if out.size() < count:
		for id in _roll_owned_slot_choices(count):
			if out.size() >= count:
				break
			if not out.has(id):
				out.append(id)
	return out


func _pad_with_heal(options: Array[String], count: int = 3) -> Array[String]:
	var out := options.duplicate()
	var heal_id := AugmentCatalog.heal_choice_id()
	if out.is_empty():
		out.append(heal_id)
	while out.size() < count:
		out.append(heal_id)
	return out


func _try_awaken_slot_items() -> bool:
	var owned := owned_slot_ranks()
	var recipe := AugmentCatalog.augment_awakening_for(owned)
	if recipe.is_empty():
		return false
	var a := str(recipe["parts"][0])
	var b := str(recipe["parts"][1])
	augments.erase(a)
	augments.erase(b)
	passives.erase(a)
	passives.erase(b)
	var result_id := str(recipe["result"])
	awakened_augments[result_id] = 1
	slot_awakened.emit(result_id, str(recipe.get("name", result_id)))
	return true


func _try_awaken_weapon() -> bool:
	var rule := AugmentCatalog.weapon_awakening_for(weapon_id)
	if rule.is_empty() or weapon_rank < 5:
		return false
	var req := str(rule.get("require", ""))
	if _slot_rank(req) < AugmentCatalog.rank_cap(req):
		return false
	if stats_ranks.has(req):
		stats_ranks.erase(req)
	elif passives.has(req):
		passives.erase(req)
	elif augments.has(req):
		augments.erase(req)
	elif awakened_augments.has(req):
		awakened_augments.erase(req)
	awakened_weapon_id = str(rule["result"])
	slot_awakened.emit(awakened_weapon_id, str(rule.get("name", awakened_weapon_id)))
	return true


func has_pending_offer() -> bool:
	return choosing_passive and not _offer_options.is_empty()


func peek_offer_options() -> Array[String]:
	return _offer_options.duplicate()


func peek_offer_title() -> String:
	return _offer_title


func _hard_fallback_options() -> Array[String]:
	var out: Array[String] = []
	if not weapon_picked:
		for wid in ["pierce_pistol", "shotgun", "assault_rifle", "flamethrower", "taser", "grenade_launcher", "sniper", "machine_gun", "emp_launcher"]:
			if out.size() >= 3:
				break
			out.append("weapon:%s" % wid)
		return out
	for id in ["stat_damage", "stat_aspeed", "stat_ammo", "stat_reload", "stat_range", "stat_crit_dmg"]:
		if out.size() >= 3:
			break
		if _slot_rank(id) < AugmentCatalog.rank_cap(id):
			out.append(id)
	if out.size() < 3:
		var support_pool := AugmentCatalog.roll_basic_and_support(passives, stats_ranks, 12)
		for id in support_pool:
			if out.size() >= 3:
				break
			if str(AugmentCatalog.get_by_id(id).get("kind", "")) != "support":
				continue
			if not _can_gain_new_slot_item(id):
				continue
			if not out.has(id):
				out.append(id)
	if out.size() < 3:
		for id in _roll_owned_slot_choices(3):
			if out.size() >= 3:
				break
			if not out.has(id):
				out.append(id)
	if out.size() < 3 and weapon_picked and weapon_rank < 5:
		var wr := "weapon_rank:%s" % weapon_id
		if not out.has(wr):
			out.append(wr)
	# 더 이상 찍을 게 없으면 체력 회복만
	return _pad_with_heal(out, 3)


func _offer_passive_choice_if_needed() -> void:
	if choosing_passive or _pending_passive_picks <= 0 or not alive:
		return
	var reward_level := 1
	if not _pending_levels.is_empty():
		reward_level = int(_pending_levels[0])
	var options: Array[String] = []
	var title := "특성 선택"
	if reward_level == 1 and not weapon_picked:
		options = AugmentCatalog.roll_weapon_picks(3)
		title = "무기 선택"
	elif reward_level % 5 == 0 and weapon_picked:
		var tier := AugmentCatalog.milestone_tier(reward_level)
		options = AugmentCatalog.roll_tier_augments(weapon_id, tier, augments, 12)
		options = options.filter(func(id: String) -> bool:
			return _can_gain_new_slot_item(id)
		)
		options = options.slice(0, mini(3, options.size()))
		# 티어 증강이 부족하면(이미 1종 선택 등) 능력치/지원으로만 보충. 다른 티어 증강 금지.
		if options.size() < 3:
			for id in _roll_general_choices(3):
				if options.size() >= 3:
					break
				if not options.has(id):
					options.append(id)
		title = AugmentCatalog.tier_label(tier) + " 성흔"
	else:
		options = _roll_general_choices(3)
		title = "능력 / 지원 성흔"
	if options.is_empty():
		options = _hard_fallback_options()
		title = "체력 회복" if options.size() > 0 and options[0] == AugmentCatalog.heal_choice_id() else title
	else:
		options = _pad_with_heal(options, 3)
		# 패딩이 전부 힐이면 타이틀 정리
		var only_heal := true
		for id in options:
			if id != AugmentCatalog.heal_choice_id():
				only_heal = false
				break
		if only_heal:
			title = "체력 회복"
	_offer_options = options.duplicate()
	_offer_title = title
	choosing_passive = true
	Game.running = false
	passive_choice_offered.emit(options, title)


func apply_passive(id: String) -> void:
	var def := AugmentCatalog.get_by_id(id)
	var kind := str(def.get("kind", "support"))
	match kind:
		"weapon":
			var wid := str(def.get("weapon_id", id.replace("weapon:", "")))
			_equip_run_weapon(wid)
			weapon_picked = true
		"weapon_rank":
			weapon_rank = mini(5, weapon_rank + 1)
		"stat":
			stats_ranks[id] = int(stats_ranks.get(id, 0)) + 1
		"heal":
			var amount := maxf(18.0, max_hp * 0.3)
			hp = minf(max_hp, hp + amount)
			Vfx.burst(global_position, Color(0.45, 0.95, 0.55), 14, 110.0, 0.35)
		"augment":
			augments[id] = int(augments.get(id, 0)) + 1
			_on_augment_gained(id)
		"awakened":
			awakened_augments[id] = mini(AugmentCatalog.rank_cap(id), int(awakened_augments.get(id, 0)) + 1)
		_:
			if passives.has(id):
				passives[id] = int(passives[id]) + 1
			else:
				passives[id] = 1
	_try_awaken_slot_items()
	_try_awaken_weapon()
	Sfx.play("pickup", 1.15)
	if kind != "heal":
		Vfx.burst(global_position, Color(1.0, 0.9, 0.4), 16, 120.0, 0.4)
	_pending_passive_picks = maxi(0, _pending_passive_picks - 1)
	if not _pending_levels.is_empty():
		_pending_levels.remove_at(0)
	choosing_passive = false
	_offer_options.clear()
	_offer_title = ""
	stats_changed.emit()
	if _pending_passive_picks > 0:
		call_deferred("_offer_passive_choice_if_needed")
	else:
		Game.running = true


func _equip_run_weapon(id: String) -> void:
	if WeaponCatalog.get_by_id(id).is_empty():
		return
	weapon_id = id
	weapon_rank = 1
	awakened_weapon_id = ""
	protocol_timer = 0.0
	overheat_stacks = 0
	precision_stacks = 0
	momentum_stacks = 0
	magazine_count = 0
	sniper_charge = 0.0
	laser_charge = 0.0
	_refresh_weapon_visual()
	_reset_ammo()


func _on_augment_gained(id: String) -> void:
	# 즉시 탄창/상태 반영이 필요한 골드폼
	match id:
		"pp_magnum", "sg_double", "sg_slug", "sg_auto", "sg_riot", "ar_ak", "ar_mp5", "ar_p90", "ar_mac10", "gl_cluster_small", "sn_semi", "sn_antimater", "mg_belt", "em_cell":
			_reset_ammo()
		_:
			pass


func _start_reload(duration: float) -> void:
	if reload_left > 0.0:
		return
	var mul := 1.0 - 0.08 * float(_stat_rank("stat_reload"))
	if has_aug("gl_fast") or has_aug("sn_quick") or has_aug("mg_cool"):
		mul *= 0.8
	if has_aug("ar_momentum"):
		mul *= 1.0 - 0.01 * float(momentum_stacks)
	reload_total = maxf(0.05, duration * mul)
	reload_left = reload_total
	ammo_left = 0
	sniper_charge = 0.0
	laser_charge = 0.0
	overheat_stacks = 0
	var w := _current_weapon()
	var reload_key := WeaponCatalog.reload_sfx(w)
	var pitch := randf_range(0.96, 1.05)
	if reload_key == "reload_heavy":
		pitch = randf_range(0.85, 0.95)
	elif reload_key == "reload_energy":
		pitch = randf_range(0.98, 1.08)
	Sfx.play(reload_key, pitch, 0.0, 120)
	_refresh_ammo_label()


func _reset_ammo() -> void:
	var weapon := _current_weapon()
	var ammo := int(weapon["ammo"])
	if has_aug("ar_roulette"):
		ammo = randi_range(maxi(4, ammo / 2), ammo + 8)
	ammo_left = ammo
	reload_left = 0.0
	reload_total = 0.0
	sniper_charge = 0.0
	laser_charge = 0.0
	magazine_count += 1
	if has_aug("pp_precise_load"):
		attack_count = 0
	_refresh_ammo_label()


func _base_weapon() -> Dictionary:
	if awakened_weapon_id != "":
		var awakened := WeaponCatalog.get_by_id(awakened_weapon_id)
		if not awakened.is_empty():
			return awakened
	var w := WeaponCatalog.get_by_id(weapon_id)
	if w.is_empty():
		return WeaponCatalog.get_by_id("pistol")
	return w


func _current_weapon_id() -> String:
	return weapon_id


func _current_weapon() -> Dictionary:
	var w := _base_weapon().duplicate(true)
	var weapon_level_mul := 1.0 + float(maxi(0, weapon_rank - 1)) * 0.16
	var dmg_mul := (1.0 + _stat_pct_table(_stat_rank("stat_damage"))) * weapon_level_mul
	var as_mul := 1.0 + _stat_pct_table(_stat_rank("stat_aspeed")) + float(maxi(0, weapon_rank - 1)) * 0.04
	var range_mul := 1.0 + 0.08 * float(_stat_rank("stat_range")) + float(maxi(0, weapon_rank - 1)) * 0.03
	var ammo_add := 2 * _stat_rank("stat_ammo") + maxi(0, weapon_rank - 1)

	if has_aug("pp_magnum"):
		dmg_mul *= 2.1
		ammo_add -= 6
	if has_aug("pp_revolver"):
		as_mul *= 1.45
	if has_aug("pp_dual"):
		pass
	if has_aug("sg_heavy"):
		dmg_mul *= 1.4
		w["pellets"] = maxi(2, int(w["pellets"]) - 2)
	if has_aug("sg_double"):
		w["pellets"] = 2
		dmg_mul *= 2.0
		w["ammo"] = 2
	if has_aug("sg_slug"):
		w["pellets"] = 1
		dmg_mul *= 2.4
		range_mul *= 1.35
		w["spread"] = 0.0
		w["pierce"] = maxi(int(w.get("pierce", 0)), 2)
	if has_aug("sg_auto"):
		as_mul *= 1.55
		ammo_add += 10
	if has_aug("sg_riot"):
		w["spread"] = 0.7
		range_mul *= 0.7
		dmg_mul *= 1.15
	if has_aug("sg_recoil"):
		dmg_mul *= 1.7
	if has_aug("ar_ak"):
		w["burst"] = 3
	if has_aug("ar_mac10"):
		as_mul *= 1.8
	if has_aug("ar_p90"):
		ammo_add += 20
	if has_aug("gl_fast"):
		as_mul *= 1.25
	if has_aug("gl_cluster_small"):
		ammo_add += 20
	if has_aug("gl_barrage"):
		as_mul *= 1.7
	if has_aug("sn_antimater"):
		dmg_mul *= 1.8
		w["reload"] = float(w["reload"]) * 1.35
	if has_aug("sn_semi"):
		w["ammo"] = 3
		dmg_mul *= 0.85
	if has_aug("sn_ap"):
		w["pierce"] = int(w.get("pierce", 0)) + 2
	if has_aug("mg_belt"):
		ammo_add += 20
	if has_aug("mg_ap"):
		w["pierce"] = int(w.get("pierce", 0)) + 2
		as_mul *= 0.9
	if has_aug("mg_brace") and velocity.length() < 20.0:
		dmg_mul *= 1.25
	if has_aug("em_fast"):
		as_mul *= 1.25
	if has_aug("em_wide"):
		w["aoe"] = float(w.get("aoe", 70.0)) * 1.35
	if has_aug("em_cell"):
		ammo_add += 3
	if has_aug("em_focus"):
		w["aoe"] = float(w.get("aoe", 70.0)) * 0.7
		dmg_mul *= 1.45
	if has_aug("ft_super"):
		dmg_mul *= 1.7

	w["damage"] = float(w["damage"]) * dmg_mul
	w["cooldown"] = float(w["cooldown"]) / as_mul
	w["range"] = float(w["range"]) * range_mul
	# 저격총(기본)은 장탄 1발 고정. 반자동/각성 저격만 예외.
	if weapon_id == "sniper" and awakened_weapon_id == "":
		if has_aug("sn_semi"):
			w["ammo"] = 3
		else:
			w["ammo"] = 1
	else:
		w["ammo"] = maxi(1, int(w["ammo"]) + ammo_add)
	if has_aug("pp_revolver") or has_aug("sg_auto") or has_aug("gl_barrage"):
		w["cooldown"] = float(w["cooldown"]) * 0.85
	return w


func _resolve_enemy_touch(delta: float) -> void:
	if invincible_left > 0.0 or shield_left > 0.0:
		return
	for body in hitbox.get_overlapping_bodies():
		if body.is_in_group("enemies"):
			take_damage(12.0 * delta * 8.0)
			break


func _tick_shield_contact(delta: float) -> void:
	if shield_left <= 0.0:
		return
	invincible_left = maxf(invincible_left, 0.05)
	for body in hitbox.get_overlapping_bodies():
		if body.is_in_group("enemies"):
			_deal_to(body, (8.0 + 4.0) * delta * 6.0, DamageTypes.Type.ELECTRIC, false, 8.0)


func take_damage(amount: float, from_self: bool = false) -> void:
	if not alive:
		return
	if not from_self and (invincible_left > 0.0 or shield_left > 0.0):
		return
	hp = maxf(0.0, hp - amount)
	if not from_self:
		Sfx.play("hurt", randf_range(0.9, 1.05))
		_flash(Color(1.0, 0.35, 0.35))
	stats_changed.emit()
	if hp <= 0.0:
		alive = false
		velocity = Vector2.ZERO
		died.emit()


func get_weapon_name() -> String:
	var w := _current_weapon()
	var tname: String = DamageTypes.TYPE_NAMES[int(w["dmg_type"])]
	var tag := " 각성" if awakened_weapon_id != "" else " Lv%d" % weapon_rank
	return "%s%s(%s)" % [str(w["name"]), tag, tname]


func get_active_name() -> String:
	return str(ActiveCatalog.get_by_id(active_id)["name"])


func get_dash_ready_ratio() -> float:
	if dash_cd_left <= 0.0:
		return 1.0
	return 1.0 - (dash_cd_left / dash_cooldown)


func get_active_ready_ratio() -> float:
	if active_cd_left <= 0.0:
		return 1.0
	var cd := float(ActiveCatalog.get_by_id(active_id)["cooldown"])
	return 1.0 - (active_cd_left / cd)


func get_ammo_text() -> String:
	if reload_left > 0.0:
		return "장전중"
	var w := _current_weapon()
	return "%d/%d" % [ammo_left, int(w["ammo"])]


func get_passive_summary() -> String:
	var parts: PackedStringArray = []
	parts.append("무기Lv%d" % weapon_rank)
	if awakened_weapon_id != "":
		parts.append("각성무기")
	for id in stats_ranks.keys():
		var def := AugmentCatalog.get_by_id(str(id))
		parts.append("%s%d" % [str(def.get("name", id)), int(stats_ranks[id])])
	for id in augments.keys():
		var def2 := AugmentCatalog.get_by_id(str(id))
		parts.append("%s%d" % [str(def2.get("name", id)), int(augments[id])])
	for id in awakened_augments.keys():
		var def_aw := AugmentCatalog.get_by_id(str(id))
		parts.append("%s%d" % [str(def_aw.get("name", id)), int(awakened_augments[id])])
	for id in passives.keys():
		var def_p := AugmentCatalog.get_by_id(str(id))
		parts.append("%s%d" % [str(def_p.get("name", id)), int(passives[id])])
	if parts.is_empty():
		return "없음"
	return ", ".join(parts)


func _homing_target(from: Vector2, max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_score := -1.0
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		var d := e.global_position.distance_to(from)
		if d > max_dist:
			continue
		var hp_ratio := 1.0
		if "hp" in e and "max_hp" in e:
			hp_ratio = float(e.hp) / maxf(1.0, float(e.max_hp))
		# 딸피 우선, 보스급(체력 높음)도 가산
		var score := (1.0 - hp_ratio) * 2.0 + float(e.max_hp) * 0.01 if "max_hp" in e else (1.0 - hp_ratio)
		if score > best_score:
			best_score = score
			best = e
	return best


func _nearest_enemy_excluding(exclude: Node2D, max_dist: float, hit_ids: Dictionary) -> Node2D:
	var best: Node2D = null
	var best_d := max_dist * max_dist
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body) or body == exclude:
			continue
		var e := body as Node2D
		if hit_ids.has(e.get_instance_id()):
			continue
		var d := e.global_position.distance_squared_to(exclude.global_position if exclude else global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _enemies_sorted_by_distance() -> Array:
	var arr: Array = []
	for body in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(body):
			arr.append(body)
	arr.sort_custom(func(a: Node2D, b: Node2D) -> bool:
		return a.global_position.distance_squared_to(global_position) < b.global_position.distance_squared_to(global_position)
	)
	return arr


func _nearest_enemy(max_dist: float) -> Node2D:
	var best: Node2D = null
	var best_d := max_dist * max_dist
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		var d := e.global_position.distance_squared_to(global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func _strongest_enemy() -> Node2D:
	var best: Node2D = null
	var best_hp := -1.0
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		if "hp" in body and float(body.hp) > best_hp:
			best_hp = float(body.hp)
			best = body as Node2D
	return best


func _update_visual() -> void:
	if shield_left > 0.0:
		body_visual.color = Color(0.45, 0.85, 1.0)
	elif invincible_left > 0.0 or dash_left > 0.0:
		body_visual.color = Color(0.55, 0.95, 1.0)
	elif awaken_left > 0.0:
		body_visual.color = Color(1.0, 0.75, 0.25)
	else:
		body_visual.color = Color(0.25, 0.72, 0.95)


func _flash(color: Color) -> void:
	body_visual.color = color
	await get_tree().create_timer(0.08).timeout
	if is_instance_valid(self):
		_update_visual()
