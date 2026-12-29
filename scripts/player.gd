extends CharacterBody2D

const SpriteBank = preload("res://scripts/sprite_bank.gd")

const TURRET_SCENE := preload("res://scenes/turret.tscn")
const DRONE_SCENE := preload("res://scenes/combat_drone.tscn")
const TESLA_SCRIPT := preload("res://scripts/tesla_coil.gd")

signal stats_changed
signal weapon_switched(previous: String, current: String)
signal died
signal leveled_up(level: int)
signal passive_choice_offered(options: Array, title: String)
signal treasure_waiting
signal dash_finished(at: Vector2)
@export var move_speed: float = 220.0
@export var dash_speed: float = 520.0
@export var dash_duration: float = 0.18
@export var dash_cooldown: float = 1.0
@export var max_hp: float = 100.0

var blessings := {}
var still_time := 0.0
var hp: float = 100.0
var weapon_id: String = "pistol"
const WEAPON_SLOT_COUNT := 2
var lab  # 모든 전투의 무기 세션. 실험실 여부는 Loadout.sandbox()로 판별한다.
var synergy := preload("res://scripts/synergy.gd").new(self)
var weapon_slots: Array[String] = ["pistol", ""]
var active_weapon_slot: int = 0
var weapons_picked_count: int = 0
# 슬롯별 저장: ammo/meta/augments/stats (활성 무기는 아래 flat 필드와 동기화)
var weapon_bags: Dictionary = {}
var attack_cooldown_left: float = 0.0
var _rifle_burst_turn := -1
var _drill_hits := {}
var _style_charges := 0
var _trait_shots := 0
var dash_left: float = 0.0
var dash_cd_left: float = 0.0
var invincible_left: float = 0.0
var god_mode: bool = false
var facing: Vector2 = Vector2.RIGHT
var alive: bool = true
var offer_rerolled: bool = false

var ammo_left: int = 12
var reload_left: float = 0.0
var reload_total: float = 0.0
var sniper_charge: float = 0.0
var laser_charge: float = 0.0
var repeater_shots := 0
const HEAT_BURST_SHOTS := 12
var heat_shots := 0
const SNIPER_CHARGE_TIME := 0.85
var attack_count: int = 0
var magazine_count: int = 0
var magazine_shots := 0

var xp: int = 0
var level: int = 1
var xp_to_next: int = 14
var _xp_fraction: float = 0.0

var passives: Dictionary = {} # support id -> 1 (oneshot)
var passive_tiers: Dictionary = {} # support id -> silver|gold|prism
var passive_augments: Dictionary = {} # passive meta trait id -> 1
var augments: Dictionary = {} # augment id -> 1 (oneshot)
var stats_ranks: Dictionary = {} # weapon stat id -> pick count (display)
var stat_bonus_pct: Dictionary = {} # weapon stat id -> cumulative bonus
var choosing_passive: bool = false
var _pending_passive_picks: int = 0
var _offer_kinds: Array[String] = []
var _active_offer_kind: String = "level"
var _chest_ids: Array[String] = []
var _chest_revealed: bool = false
var _pending_levels: Array[int] = [] # 어떤 레벨 보상인지 큐
var weapon_picked: bool = false
var _offer_options: Array[String] = []
var _offer_title: String = ""
var dash_dir: Vector2 = Vector2.RIGHT

# 무기 메타 밴드: 밴드당 특성1 + 능력치3
var meta_completed_bands: int = 0
var meta_band_trait_taken: bool = false
var meta_band_stat_ids: Array[String] = []
# 패시브: 장비별 { completed, trait_taken, stat_picks:Array }
var passive_meta: Dictionary = {}
# 장비별 누적 능력치 { dmg/cd/area -> float }
var support_stat_bonus: Dictionary = {}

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
var auto_reload_idle: float = 0.0
var _fuel_idle: float = 0.0
var _er_armed: bool = false
var _support_cd_max: Dictionary = {}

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
var _grip := Vector2.ZERO
var _weapon_recoil: float = 0.0
var _hp_bg: Polygon2D
var _hp_fg: Polygon2D
var _base_move_speed: float = 220.0
var _base_max_hp: float = 100.0


func enable_arsenal() -> void:
	if not lab:
		lab = preload("res://scripts/arsenal/run.gd").new(self)


func _ready() -> void:
	add_to_group("player")
	_base_move_speed = move_speed
	_base_max_hp = max_hp
	apply_run_tuning()
	_setup_hp_bar()
	weapon_id = "pistol"
	weapon_slots = ["pistol", ""]
	active_weapon_slot = 0
	weapons_picked_count = 0
	weapon_bags.clear()
	_ensure_weapon_bag("pistol")
	attack_area.monitoring = false
	attack_shape.disabled = true
	_setup_ammo_label()
	_setup_aim_overlay()
	_setup_weapon_visual()
	SpriteBank.bind(self,"player")
	_reset_ammo()
	_save_active_weapon_bag()
	_update_visual()
	_refresh_ammo_label()
	stats_changed.emit()
	# 1레벨 보상: 무기/지원/능력치 혼합 (HUD 연결 후 트리거)
	_pending_levels.append(1)
	_offer_kinds.append("level")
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
	weapon_visual.scale = Vector2(0.68, 0.68)
	weapon_visual.z_index = 19
	add_child(weapon_visual)
	_refresh_weapon_visual()


func apply_run_tuning() -> void:
	move_speed = _base_move_speed * Loadout.player_speed_mul * (1.1 if Loadout.bonus("rise_6") else 1.0) * (1.0 + 0.08 * blessings.get("sun_quick",0))
	var ratio := 1.0
	if max_hp > 0.0:
		ratio = clampf(hp / max_hp, 0.0, 1.0)
	max_hp = _base_max_hp * Loadout.hp_mul * (1.15 if Loadout.bonus("rise_4") else 1.0) + 15.0 * blessings.get("sun_heart",0)
	if lab:
		max_hp += 8.0*lab.growth.common.vitality
	hp = max_hp * ratio
	_sync_hp_bar()


func _setup_hp_bar() -> void:
	_hp_bg = Polygon2D.new()
	_hp_bg.z_index = 6
	_hp_bg.color = Color(0.05, 0.04, 0.04, 0.92)
	_hp_bg.position = Vector2(0, 30)
	add_child(_hp_bg)
	_hp_fg = Polygon2D.new()
	_hp_fg.z_index = 7
	_hp_fg.color = Color(0.35, 0.82, 0.38, 1)
	_hp_fg.position = Vector2(0, 30)
	add_child(_hp_fg)
	_sync_hp_bar()


func _sync_hp_bar() -> void:
	if _hp_bg == null or _hp_fg == null:
		return
	var w := 34.0
	var h := 4.0
	_hp_bg.polygon = PackedVector2Array([
		Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h),
	])
	var ratio := clampf(hp / maxf(1.0, max_hp), 0.0, 1.0)
	var fw := w * 2.0 * ratio
	_hp_fg.polygon = PackedVector2Array([
		Vector2(-w, -h), Vector2(-w + fw, -h), Vector2(-w + fw, h), Vector2(-w, h),
	])
	if ratio > 0.5:
		_hp_fg.color = Color(0.35, 0.82, 0.38, 1)
	elif ratio > 0.25:
		_hp_fg.color = Color(0.92, 0.72, 0.22, 1)
	else:
		_hp_fg.color = Color(0.9, 0.25, 0.22, 1)


func apply_pull(origin: Vector2, distance: float) -> void:
	var away := global_position - origin
	var len := away.length()
	if len < 8.0:
		return
	var step := minf(distance, len - 8.0)
	global_position -= away / len * step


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
	if synergy.raging():
		ammo_label.text = "∞"
		ammo_label.modulate = Color("ff7969")
		return
	if reload_left > 0.0:
		# 장전은 머리 위 원형 타이머로 표시
		ammo_label.text = ""
		ammo_label.modulate = Color(1, 1, 1)
	else:
		var w := _current_weapon()
		ammo_label.text = "%d/%d" % [ammo_left, int(w["ammo"])]
		ammo_label.modulate = Color(1, 1, 1) if ammo_left > 2 else Color(1.0, 0.45, 0.4)
		if has_aug("mg_overheat") and heat_shots >= HEAT_BURST_SHOTS - 3:
			ammo_label.modulate = Color("ff9c46")


func _physics_process(delta: float) -> void:
	_sync_hp_bar()
	if lab and Game.running and not Game.screen_lock:
		lab.growth.schedule()
	if alive and not choosing_passive and _pending_passive_picks > 0:
		_offer_passive_choice_if_needed()
	if not alive or choosing_passive or not Game.running or Game.screen_lock:
		velocity = Vector2.ZERO
		Sfx.stop_charge()
		return

	_tick_timers(delta)
	synergy.tick(delta)
	_tick_passives(delta)
	_handle_movement(delta)
	_handle_actions(delta)
	if velocity.length_squared() > 1 and Engine.get_physics_frames() % (3 if dash_left>0 else 13) == 0:
		Vfx.pixel(position+Vector2(0,12),-velocity.normalized()*15,Color("ecd5ab"),0.22,5)
		if dash_left > 0 and Loadout.options.motion and not Loadout.options.low:
			var ghost := Polygon2D.new()
			ghost.polygon = body_visual.polygon
			ghost.color = Color(0.5,0.95,1.0,0.55*Loadout.options.opacity)
			ghost.position = position
			get_parent().add_child(ghost)
			var fade := ghost.create_tween()
			fade.tween_property(ghost,"modulate:a",0.0,0.18)
			fade.tween_callback(ghost.queue_free)
	move_and_slide()
	if dash_left > 0:
		synergy.dash_step(false)
	if Loadout.trial == "march":
		var stopped := get_position_delta().length_squared() < 0.0001
		if lab:
			stopped = lab.move_input.length() <= 0.12 and dash_left <= 0
		still_time = still_time + delta if stopped else 0.0
		if still_time > 1.0:
			take_damage(6.0 * delta, true, "끝없는 행진")
	if WorldWrap.layout == "oval" and not Game.boss_phase:
		global_position = WorldWrap.clamp_box(global_position, WorldWrap.box_pad())
	_update_weapon_visual()
	_resolve_enemy_touch(delta)
	_tick_shield_contact(delta)


func _tick_timers(delta: float) -> void:
	attack_cooldown_left = maxf(0.0, attack_cooldown_left - delta)
	dash_cd_left = maxf(0.0, dash_cd_left - delta)
	invincible_left = maxf(0.0, invincible_left - delta)
	_weapon_recoil = move_toward(_weapon_recoil, 0.0, delta * 24.0)
	if lab:
		lab.tick(delta)
	else:
		_advance_reload(delta)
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
			synergy.dash_step(true)
			dash_finished.emit(global_position)
			_update_visual()

	_refresh_ammo_label()
	# ponytail: do not emit stats_changed every physics tick — HUD rebuilds trays on that signal.


func _handle_movement(_delta: float) -> void:
	var input_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var touch := _touch_controls()
	if touch != null and bool(touch.get("move_held")):
		input_dir = touch.get("move_vector")
	if lab:
		lab.move_input = input_dir
	if dash_left > 0.0:
		velocity = dash_dir * dash_speed
		return

	var ms := move_speed_mul
	if lab and has_aug("lab:mg_gatling") and attack_cooldown_left > 0.0 and reload_left <= 0.0:
		ms *= 0.88
	if lab and lab.now < lab.burst_speed_until:
		ms *= 1.12
	if has_aug("mg_gatling") and attack_cooldown_left > 0.0 and reload_left <= 0.0:
		ms *= 0.85
	velocity = input_dir * move_speed * ms


func _weapon_display_id() -> String:
	return "machine_gun" if has_aug("mg_gatling") or has_aug("lab:mg_gatling") else weapon_id


func _held_weapon_texture_path() -> String:
	var icon_id := _weapon_display_id()
	var held_png := "res://assets/icons/held/%s.png" % icon_id
	if ResourceLoader.exists(held_png):
		return held_png
	var held_svg := "res://assets/icons/held/%s.svg" % icon_id
	if ResourceLoader.exists(held_svg):
		return held_svg
	var fallback := "res://assets/icons/%s.png" % icon_id
	if ResourceLoader.exists(fallback):
		return fallback
	var svg_fallback := "res://assets/icons/%s.svg" % icon_id
	return svg_fallback if ResourceLoader.exists(svg_fallback) else ""


func _sprite_fit_scale(tex: Texture2D, target_long_px: float) -> Vector2:
	if tex == null:
		return Vector2.ONE
	var sz := tex.get_size()
	var long_axis := maxf(sz.x, sz.y)
	var s := target_long_px / maxf(1.0, long_axis)
	return Vector2(s, s)


func _refresh_weapon_visual() -> void:
	if weapon_visual == null:
		return
	var path := _held_weapon_texture_path()
	weapon_visual.texture = load(path) if path != "" else null
	# 128px held PNG 기준. 인게임 가독용으로 한 단계 키움.
	var target := 80.0
	match _weapon_display_id():
		"pistol", "pierce_pistol", "taser":
			target = 68.0
		"shotgun", "sniper", "assault_rifle", "machine_gun":
			target = 88.0
		"flamethrower", "grenade_launcher", "emp_launcher":
			target = 92.0
		_:
			target = 80.0
	weapon_visual.scale = _sprite_fit_scale(weapon_visual.texture, target)
	_grip = SpriteBank.held(weapon_visual, _weapon_display_id())


func _update_weapon_visual() -> void:
	if weapon_visual == null:
		return
	var dir := get_aim_dir()
	if dir == Vector2.ZERO:
		dir = facing
	# Kick weapon back along aim (1~2px), then settle.
	weapon_visual.position = dir * (20.0 - _weapon_recoil) + Vector2(0, -2)
	weapon_visual.rotation = dir.angle()
	if reload_left > 0 and reload_total > 0 and Loadout.options.motion:
		var tilt := 0.85 if weapon_id in ["shotgun","sniper"] else 0.45
		var lift := sin(PI*reload_left/reload_total)
		weapon_visual.rotation += tilt*lift*signf(dir.x)
		weapon_visual.position.y += lift*6
	weapon_visual.flip_v = absf(dir.angle()) > PI * 0.5
	weapon_visual.position += Vector2(_grip.x*signf(dir.x),_grip.y)
	SpriteBank.move(self,dir)


func _kick_weapon_recoil() -> void:
	var kick := 2.0
	match weapon_id:
		"sniper", "grenade_launcher", "emp_launcher":
			kick = 6.0
		"shotgun":
			kick = 5.0
		"taser":
			kick = lerpf(2.0, 5.0, clampf(laser_charge, 0.0, 1.0))
		_:
			kick = 2.0
	_weapon_recoil = kick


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


func _deploy_tesla(coil_rank: int) -> void:
	var coil := Node2D.new()
	coil.set_script(TESLA_SCRIPT)
	if coil.has_method("setup"):
		coil.call("setup", self, coil_rank)
	get_parent().add_child(coil)
	coil.global_position = _aim_point(96.0)
	if coil.has_method("placed"):
		coil.call("placed")


func _aim_dir() -> Vector2:
	if facing.length_squared() < 0.0001:
		return Vector2.RIGHT
	return facing.normalized()


func _aim_point(distance: float) -> Vector2:
	var dir := _aim_dir()
	return global_position + dir * distance


func _slow_in_radius(pos: Vector2, radius: float, seconds: float, mul: float) -> void:
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		if e.global_position.distance_squared_to(pos) > radius*radius:
			continue
		if e.has_method("apply_slow"):
			e.apply_slow(seconds, mul)


func _enemy_along_aim(max_angle: float, max_dist: float, mode: String = "aim") -> Node2D:
	var dir := _aim_dir()
	var best: Node2D = null
	var best_score := 999999.0
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		var to := e.global_position - global_position
		var dist := to.length()
		if dist < 20.0 or dist > max_dist:
			continue
		var ang := absf(dir.angle_to(to))
		if ang > max_angle:
			continue
		var score := ang * 420.0 + dist
		if mode == "far":
			score = ang * 180.0 - dist
		elif mode == "lowhp":
			var ratio := 1.0
			if "hp" in e and "max_hp" in e:
				ratio = float(e.hp) / maxf(1.0, float(e.max_hp))
			score = ratio * 500.0 + ang * 40.0
		if score < best_score:
			best_score = score
			best = e
	return best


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
	if lab:
		lab.actions(delta)
		_sync_laser_charge_sfx()
		return
	if Input.is_action_just_pressed("dash"):
		_try_dash()
	if Input.is_action_just_pressed("weapon_next"):
		_try_switch_weapon()
	if Input.is_action_just_pressed("reload"):
		_try_manual_reload()

	_tick_weapon_idle(delta)

	var aim := get_aim_dir()
	facing = aim
	var firing := _wants_fire()
	if firing:
		auto_reload_idle = 0.0
		if reload_left > 0.0 or attack_cooldown_left > 0.0:
			_sync_laser_charge_sfx()
			return
		if _is_charge_weapon():
			var need := _charge_time()
			laser_charge = minf(1.0, laser_charge + delta / need) if weapon_id == "taser" else laser_charge
			sniper_charge = minf(1.0, sniper_charge + delta / need) if weapon_id == "sniper" else sniper_charge
			if weapon_id == "sniper" and has_aug("sn_spotter") and sniper_charge > 0.12:
				var spotted := _nearest_enemy(520.0)
				if spotted != null and spotted.has_method("show_mark"):
					spotted.show_mark("pierce", 0.4)
					if spotted.has_method("apply_slow"):
						spotted.apply_slow(0.25, 0.55)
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
	_sync_laser_charge_sfx()


func _sync_laser_charge_sfx() -> void:
	if weapon_id != "taser" or has_aug("lz_repeater") or laser_charge <= 0.02:
		Sfx.stop_charge()
		return
	var u := clampf(laser_charge, 0.0, 1.0)
	Sfx.play_charge(lerpf(0.77, 1.36, u), lerpf(-19.0, -10.0, u))


func _tick_weapon_idle(delta: float) -> void:
	if has_aug("sg_auto_reload") and reload_left <= 0.0 and ammo_left < int(_current_weapon()["ammo"]):
		auto_reload_idle += delta
		if auto_reload_idle >= 0.16:
			auto_reload_idle = 0.0
			ammo_left = mini(int(_current_weapon()["ammo"]), ammo_left + 1)
			_refresh_ammo_label()
	if has_aug("gl_belt") and reload_left <= 0.0 and ammo_left < int(_current_weapon()["ammo"]):
		if randf() < delta * 0.35:
			ammo_left = mini(int(_current_weapon()["ammo"]), ammo_left + 1)
			_refresh_ammo_label()
	if has_aug("ft_reserve") and weapon_id == "flamethrower" and reload_left <= 0.0 and not _wants_fire():
		_fuel_idle += delta
		if _fuel_idle >= 0.08:
			_fuel_idle = 0.0
			ammo_left = mini(int(_current_weapon()["ammo"]), ammo_left + 1)
			_refresh_ammo_label()
	if has_aug("ar_momentum"):
		if velocity.length() > 40.0:
			momentum_stacks = mini(30, momentum_stacks + 1)
		else:
			momentum_stacks = maxi(0, momentum_stacks - 2)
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
	if Loadout.trial == "grounded":
		return
	if dash_cd_left > 0.0 or dash_left > 0.0:
		return
	var move_dir := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if lab:
		move_dir = lab.move_input
	if move_dir.length() > 0.05:
		dash_dir = move_dir.normalized()
	elif facing != Vector2.ZERO:
		dash_dir = facing.normalized()
	else:
		dash_dir = Vector2.RIGHT
	var cd := dash_cooldown
	if has_aug("pp_tactical_reload"):
		cd *= 0.75
	synergy.dash_start()
	dash_left = dash_duration
	dash_cd_left = cd
	invincible_left = dash_duration
	Sfx.play("dash", randf_range(0.95, 1.08))
	Vfx.burst(global_position, Color(0.55, 0.95, 1.0), 8, 180.0, 0.25)
	_update_visual()
	if has_aug("pp_tactical_reload") or has_aug("ar_mac10"):
		_reset_ammo()
	if has_aug("pp_dodge_shot"):
		for angle in [-0.18, 0.0, 0.18]:
			_spawn_bullet(dash_dir.rotated(angle), _current_weapon())
	if has_aug("pp_style"):
		_style_charges = 3
		next_shot_guaranteed_crit = true
	if has_aug("ar_adrenaline"):
		buff_as_left = 2.0
		buff_ms_left = 2.0
		attack_speed_mul = maxf(attack_speed_mul, 1.35)
		move_speed_mul = maxf(move_speed_mul, 1.25)
	if has_aug("ar_bullettime") and randf() < 0.35:
		bullet_time_left = 1.4
		if reload_left > 0.0:
			_reset_ammo()


func apply_magnet() -> void:
	for node in get_tree().get_nodes_in_group("xp_gems"):
		if not is_instance_valid(node):
			continue
		if str(node.get("kind")) == "magnet":
			continue
		if node.has_method("begin_pull"):
			node.begin_pull(self)
	Vfx.ring(global_position, Color(0.55, 0.85, 1.0), 90.0, 0.35)
	Sfx.play("magnet", 1.0, -4.0, 220)


func heal(amount: float) -> void:
	if hp >= max_hp or not alive:
		return
	var before := hp
	hp = minf(max_hp, hp + amount)
	Game.book.stats.healed += hp - before


func apply_heart_heal() -> void:
	heal(max_hp * 0.2)
	Vfx.burst(global_position, Color(1.0, 0.35, 0.45), 12, 100.0, 0.35)
	Sfx.play("heal", 1.0, -4.0, 160)
	stats_changed.emit()


func apply_berry_heal() -> void:
	var amount := maxf(14.0, max_hp * 0.12)
	heal(amount)
	Vfx.burst(global_position, Color(0.9, 0.22, 0.2), 8, 70.0, 0.25)
	Sfx.play("heal", 1.12, -5.0, 160)
	stats_changed.emit()


func open_treasure() -> void:
	if not alive:
		return
	_offer_kinds.append("chest")
	_pending_passive_picks += 1
	Vfx.burst(global_position, Color(1.0, 0.82, 0.28), 10, 90.0, 0.28)
	Sfx.play("chest", 1.0, -3.0, 300)
	call_deferred("_offer_passive_choice_if_needed")


func has_awakened(_id: String) -> bool:
	return false


func has_aug(id: String) -> bool:
	return augments.has(id)


func _empty_weapon_bag() -> Dictionary:
	return {
		"ammo_left": -1,
		"reload_left": 0.0,
		"reload_total": 0.0,
		"sniper_charge": 0.0,
		"laser_charge": 0.0,
		"auto_reload_idle": 0.0,
		"meta_completed": 0,
		"trait_taken": false,
		"stat_ids": [],
		"augments": {},
		"stats_ranks": {},
		"stat_bonus_pct": {},
	}


func _ensure_weapon_bag(wid: String) -> Dictionary:
	if wid == "":
		return _empty_weapon_bag()
	if not weapon_bags.has(wid):
		weapon_bags[wid] = _empty_weapon_bag()
	return weapon_bags[wid]


func _save_active_weapon_bag() -> void:
	if weapon_id == "":
		return
	var b := _ensure_weapon_bag(weapon_id)
	b["ammo_left"] = ammo_left
	b["capacity"] = int(_current_weapon().ammo)
	b.magazine_count = magazine_count
	b.magazine_shots = magazine_shots
	b.trait_shots = _trait_shots
	b.style_charges = _style_charges
	b.precision_stacks = precision_stacks
	b["reload_left"] = reload_left
	b["reload_total"] = reload_total
	b["sniper_charge"] = sniper_charge
	b["laser_charge"] = laser_charge
	b["repeater_shots"] = repeater_shots
	b["heat_shots"] = heat_shots
	b["auto_reload_idle"] = auto_reload_idle
	b["meta_completed"] = meta_completed_bands
	b["trait_taken"] = meta_band_trait_taken
	b["stat_ids"] = meta_band_stat_ids.duplicate()
	b["augments"] = augments.duplicate()
	b["stats_ranks"] = stats_ranks.duplicate()
	b["stat_bonus_pct"] = stat_bonus_pct.duplicate()
	weapon_bags[weapon_id] = b


func _load_weapon_bag(wid: String) -> void:
	if wid != weapon_id:
		_drill_hits.clear()
		bullet_time_left = 0.0
		buff_as_left = 0.0
		buff_ms_left = 0.0
		attack_speed_mul = 1.0
		move_speed_mul = 1.0
	var b := _ensure_weapon_bag(wid)
	weapon_id = wid
	meta_completed_bands = int(b.get("meta_completed", 0))
	meta_band_trait_taken = bool(b.get("trait_taken", false))
	var ids: Array = b.get("stat_ids", [])
	meta_band_stat_ids.clear()
	for sid in ids:
		meta_band_stat_ids.append(str(sid))
	focus_stacks = 0
	focus_target_id = 0
	augments = (b.get("augments", {}) as Dictionary).duplicate()
	stats_ranks = (b.get("stats_ranks", {}) as Dictionary).duplicate()
	stat_bonus_pct = (b.get("stat_bonus_pct", {}) as Dictionary).duplicate()
	reload_left = float(b.get("reload_left", 0.0))
	reload_total = float(b.get("reload_total", 0.0))
	sniper_charge = float(b.get("sniper_charge", 0.0))
	laser_charge = float(b.get("laser_charge", 0.0))
	repeater_shots = int(b.get("repeater_shots", 0))
	heat_shots = int(b.get("heat_shots", 0))
	auto_reload_idle = float(b.get("auto_reload_idle", 0.0))
	magazine_count = int(b.get("magazine_count",0 if int(b.ammo_left)<0 else 1))
	magazine_shots = int(b.get("magazine_shots",0))
	_trait_shots = int(b.get("trait_shots",0))
	_style_charges = int(b.get("style_charges",0))
	next_shot_guaranteed_crit = _style_charges > 0
	precision_stacks = int(b.get("precision_stacks",0))
	var saved_ammo := int(b.get("ammo_left", -1))
	_refresh_weapon_visual()
	if saved_ammo < 0:
		_reset_ammo()
	else:
		var cap := int(_current_weapon().ammo)
		ammo_left = mini(saved_ammo,cap)
		_refresh_ammo_label()


func equipped_weapon_ids() -> Array:
	var out: Array = []
	for i in range(WEAPON_SLOT_COUNT):
		var wid := str(weapon_slots[i]) if i < weapon_slots.size() else ""
		if wid != "":
			out.append(wid)
	return out


func weapon_slot_id(slot: int) -> String:
	if slot < 0 or slot >= weapon_slots.size():
		return ""
	return str(weapon_slots[slot])


func _try_switch_weapon() -> void:
	if choosing_passive or not alive:
		return
	if lab:
		lab.stance(0.0, lab.move_input.length(), true)
		return
	var other := 1 - active_weapon_slot
	var other_id := weapon_slot_id(other)
	if other_id == "" or other_id == weapon_id:
		return
	var previous := weapon_id
	if previous=="flamethrower":
		melt_stacks.clear()
	# 연사를 끊으면 임시 점사 잠금이나 개틀링 가속이 다음 무기로 이어지지 않는다.
	if previous=="assault_rifle" and has_aug("ar_ak") and _rifle_burst_turn==synergy.turn:
		attack_cooldown_left = minf(attack_cooldown_left,0.16)
	overheat_stacks = 0
	_save_active_weapon_bag()
	active_weapon_slot = other
	_load_weapon_bag(other_id)
	synergy.switched(previous)
	_apply_opening_buff()
	attack_cooldown_left = maxf(attack_cooldown_left, 0.08)
	if weapon_visual:
		weapon_visual.modulate.a = 0.15
		create_tween().tween_property(weapon_visual, "modulate:a", 1.0, 0.18)
	weapon_switched.emit(previous, weapon_id)
	Sfx.play_switch(weapon_id)
	stats_changed.emit()


func weapon_meta_band_for(wid: String) -> String:
	if wid == "" or wid == weapon_id:
		return current_meta_band()
	var b: Dictionary = weapon_bags.get(wid, {})
	return AugmentCatalog.meta_band(int(b.get("meta_completed", 0)))


func weapon_band_fills_for(wid: String) -> Array:
	if lab:
		return lab.growth.tiers(weapon_augments_for(wid))
	if wid == "" or wid == weapon_id:
		return weapon_band_fills()
	var b: Dictionary = weapon_bags.get(wid, {})
	var ids: Array = b.get("stat_ids", [])
	var fills: Array = AugmentCatalog.band_fills(
		int(b.get("meta_completed", 0)),
		bool(b.get("trait_taken", false)),
		ids.size()
	)
	return fills


func weapon_augments_for(wid: String) -> Dictionary:
	if wid == "" or wid == weapon_id:
		return augments.duplicate()
	var b: Dictionary = weapon_bags.get(wid, {})
	return (b.get("augments", {}) as Dictionary).duplicate()


func weapon_stats_for(wid: String) -> Dictionary:
	if wid == "" or wid == weapon_id:
		return {
			"ranks": stats_ranks.duplicate(),
			"bonus": stat_bonus_pct.duplicate(),
		}
	var b: Dictionary = weapon_bags.get(wid, {})
	return {
		"ranks": (b.get("stats_ranks", {}) as Dictionary).duplicate(),
		"bonus": (b.get("stat_bonus_pct", {}) as Dictionary).duplicate(),
	}


func has_support(id: String) -> bool:
	return passives.has(id)


func has_passive_aug(id: String) -> bool:
	return passive_augments.has(id)


func has_support_effect(support_id: String, effect: String) -> bool:
	for tid in passive_augments.keys():
		var def := AugmentCatalog.get_by_id(str(tid))
		if str(def.get("support", "")) != support_id:
			continue
		if str(def.get("effect", "")) == effect:
			return true
	return false


func _support_trait_bonus(support_id: String, key: String) -> float:
	var total := 0.0
	for tid in passive_augments.keys():
		var def := AugmentCatalog.get_by_id(str(tid))
		if str(def.get("support", "")) != support_id:
			continue
		total += float(def.get(key, 0.0))
		if not lab and key == "bonus_dmg":
			total += AugmentCatalog.trait_damage(def.tier)
	return total


func _support_stat_bonus(support_id: String, key: String) -> float:
	var bag: Dictionary = support_stat_bonus.get(support_id, {})
	return float(bag.get(key, 0.0))


func _ensure_support_meta(support_id: String) -> Dictionary:
	if not passive_meta.has(support_id):
		passive_meta[support_id] = {
			"completed": 0,
			"trait_taken": false,
			"stat_picks": [],
		}
	return passive_meta[support_id]


func _support_band_for(id: String) -> String:
	var st := _ensure_support_meta(id)
	return AugmentCatalog.meta_band(maxi(0, int(st.get("completed", 0)) - (1 if lab else 0)))


func support_rank(id: String) -> int:
	if not passives.has(id):
		return 0
	match _support_band_for(id):
		"gold":
			return 2
		"prism":
			return 3
		_:
			return 1


func support_power(id: String) -> float:
	if not passives.has(id):
		return 0.0
	# 기본 피해는 각 장비의 rank 공식에서 한 번만 올린다.
	var mul := 1.0 + _support_stat_bonus(id, "dmg")
	mul *= 1.0 + _support_trait_bonus(id, "bonus_dmg")
	return mul * 1.45 * (1.0 + support_cd_overflow(id))


func _support_interval_scale(id: String, extra_cd := 0.0) -> float:
	var stat := _support_stat_bonus(id, "cd") + extra_cd
	return (1.0 - stat) * (1.0 - _support_trait_bonus(id, "bonus_cd"))


func support_cd_overflow(id: String, extra_cd := 0.0) -> float:
	if AugmentCatalog.support_uses_shot_interval(id):
		return 0.0
	return maxf(0.0, 1.0 - AugmentCatalog.SUPPORT_CD_CAP - _support_interval_scale(id, extra_cd))


func shot_interval_state(support_id: String, extra_cd: float = 0.0) -> Dictionary:
	var base := 10
	if support_id == "explosive_rounds":
		base = 8
	elif support_id != "emp_shockwave":
		return {"every": 1, "overflow": 0}
	var rank := support_rank(support_id)
	# 카드 미리보기에서는 마지막 능력치 선택으로 인한 등급 상승도 포함한다.
	if extra_cd > 0.0:
		var meta: Dictionary = passive_meta.get(support_id, {})
		if meta.get("trait_taken", false) and meta.stat_picks.size() + 1 == AugmentCatalog.META_STAT_SLOTS:
			rank = mini(rank + 1, AugmentCatalog.BANDS.size())
	base -= rank
	var trait_scale := clampf(1.0 - _support_trait_bonus(support_id, "bonus_cd"), 0.35, 1.0)
	var cd := _support_stat_bonus(support_id, "cd") + extra_cd
	var raw := ceili(float(base) * trait_scale) - AugmentCatalog.shot_interval_cut(cd)
	# 단발·저연사 무기 보정. HUD와 실제 발동에 같은 사격 수를 쓰며 최소 시간은 유지한다.
	var charge := 1
	if weapon_id == "sniper":
		charge = 4
	elif weapon_id in ["shotgun", "emp_launcher", "grenade_launcher"]:
		charge = 2
	# 1발 미만은 발동을 더 당기지 않고, 남은 발수만큼 피해로 넘긴다.
	return {"every": maxi(1, ceili(float(raw) / charge)), "overflow": maxi(0, 1 - raw)}


# 사격 수와 최소 발동 간격을 별도로 관리한다. 쿨 중 쌓은 사격은 1회까지 보관한다.
func _shot_support_ready(id: String) -> bool:
	var state := _ensure_support_meta(id)
	var every := int(shot_interval_state(id).every)
	state.shots = mini(every, int(state.get("shots", 0)) + 1)
	if state.shots < every or state.get("trigger_cd", 0.0) > 0.0:
		return false
	state.shots = 0
	state.trigger_cd = AugmentCatalog.SHOT_MIN_SECONDS[id]
	return true


func _shot_interval_overflow_mul(support_id: String) -> float:
	var over := int(shot_interval_state(support_id).get("overflow", 0))
	return 1.0 + float(over) * AugmentCatalog.stat_bonus_pct("silver")


func support_cd_scale(support_id: String = "") -> float:
	var raw := 1.0 if support_id == "" else _support_interval_scale(support_id)
	var scale := clampf(raw, 1.0 - AugmentCatalog.SUPPORT_CD_CAP, 1.5)
	# 설치 주기와 공격 주기에 각각 절반씩 반영해 쿨 감소가 제곱되는 걸 방지한다.
	return sqrt(scale) if support_id in ["auto_turret", "tesla_coil"] else scale


func support_area_scale(support_id: String = "") -> float:
	var scale := 1.0
	if support_id != "":
		scale *= 1.0 + _support_stat_bonus(support_id, "area")
		scale *= 1.0 + _support_trait_bonus(support_id, "bonus_area")
	return maxf(1.0, scale)


func owned_slot_ranks() -> Dictionary:
	var owned := {}
	for k in stats_ranks.keys():
		owned[str(k)] = int(stats_ranks[k])
	for k in passives.keys():
		owned[str(k)] = int(passives[k])
	for k in passive_augments.keys():
		owned[str(k)] = int(passive_augments[k])
	for k in augments.keys():
		owned[str(k)] = int(augments[k])
	return owned


func current_meta_band() -> String:
	return AugmentCatalog.meta_band(meta_completed_bands)


func meta_filled_in_band() -> int:
	var n := meta_band_stat_ids.size()
	if meta_band_trait_taken:
		n += 1
	return n


func weapon_band_fills() -> Array:
	if lab:
		return lab.growth.tiers(augments)
	# Untyped Array: safer across Node.call() on web than Array[int].
	var fills: Array = AugmentCatalog.band_fills(meta_completed_bands, meta_band_trait_taken, meta_band_stat_ids.size())
	return fills


func support_band_fills(support_id: String) -> Array:
	var st := _ensure_support_meta(support_id)
	if lab:
		return [int(st.completed >= 1),int(st.completed >= 2),int(st.completed >= 3)]
	var picks: Array = st.get("stat_picks", [])
	var fills: Array = AugmentCatalog.band_fills(int(st.get("completed", 0)), bool(st.get("trait_taken", false)), picks.size())
	return fills


func meta_star_count() -> int:
	return AugmentCatalog.band_star_count(meta_filled_in_band())


func _stat_bonus(id: String) -> float:
	return float(stat_bonus_pct.get(id, 0.0))


func _stat_rank(id: String) -> int:
	return int(stats_ranks.get(id, 0))


func _passive_slot_full() -> bool:
	return passives.size() >= AugmentCatalog.PASSIVE_SLOT_LIMIT


func _has_slot_item(id: String) -> bool:
	var kind := str(AugmentCatalog.get_by_id(id).get("kind", ""))
	if kind == "stat" or kind == "pstat":
		return false
	return passives.has(id) or augments.has(id) or passive_augments.has(id)


func _slot_rank(id: String) -> int:
	if stats_ranks.has(id):
		return int(stats_ranks[id])
	if passives.has(id):
		return int(passives[id])
	if augments.has(id):
		return int(augments[id])
	if passive_augments.has(id):
		return int(passive_augments[id])
	return 0


func _can_gain_new_slot_item(id: String) -> bool:
	if id.begins_with("lab:") or (lab and id.begins_with("weapon:")):
		return lab != null and lab.growth.allowed(id)
	var def := AugmentCatalog.get_by_id(id)
	var kind := str(def.get("kind", ""))
	if lab and kind in ["augment", "stat", "pstat"]:
		return false
	if def.has("unlock") and not Loadout.has_reward(def.unlock):
		return false
	if Loadout.trial == "silent" and kind in ["support", "passive_augment", "pstat"]:
		return false
	if Loadout.trial == "solo" and weapons_picked_count >= 1:
		if kind == "weapon" or (kind == "augment" and not _owns_weapon(def.weapon)):
			return false
	if Loadout.trial == "last" and def.get("stat_id", id) == "stat_ammo":
		return false
	if kind == "heal" or kind == "pstat" or kind == "stat":
		return true
	if kind == "weapon":
		if weapons_picked_count >= WEAPON_SLOT_COUNT:
			return false
		var wid := str(def.get("weapon_id", id.replace("weapon:", "")))
		return wid in WeaponCatalog.pickable_ids() and wid not in Loadout.locked_weapons() and not _owns_weapon(wid)
	if kind == "support":
		return not passives.has(id) and not _passive_slot_full()
	if kind == "augment":
		return _owns_weapon(def.weapon) and not _has_weapon_aug(id)
	if kind == "passive_augment":
		return passives.has(def.support) and not passive_augments.has(id)
	return true


func _owns_weapon(wid: String) -> bool:
	for owned in equipped_weapon_ids():
		if str(owned) == wid:
			return true
	return false


func _has_weapon_aug(aug_id: String) -> bool:
	if augments.has(aug_id):
		return true
	for bag_v in weapon_bags.values():
		var bag: Dictionary = bag_v
		var augs: Dictionary = bag.get("augments", {})
		if augs.has(aug_id):
			return true
	return false


func _advance_meta_band_if_ready() -> void:
	if weapon_id == "":
		return
	_save_active_weapon_bag()
	var bag := _ensure_weapon_bag(weapon_id)
	_advance_weapon_bag_if_ready(bag)
	weapon_bags[weapon_id] = bag
	_load_weapon_bag(weapon_id)


func _apply_weapon_stat_pick(wid: String, stat_id: String) -> void:
	if not _owns_weapon(wid) or stat_id not in AugmentCatalog.weapon_stat_pool(wid):
		return
	_save_active_weapon_bag()
	var bag := _ensure_weapon_bag(wid)
	var ids: Array = bag.get("stat_ids", [])
	if not bag.get("trait_taken", false) or ids.size() >= AugmentCatalog.META_STAT_SLOTS:
		return
	var band := AugmentCatalog.meta_band(int(bag.get("meta_completed", 0)))
	var bonus := AugmentCatalog.stat_bonus_pct(band)
	var ranks: Dictionary = (bag.get("stats_ranks", {}) as Dictionary).duplicate()
	var bonuses: Dictionary = (bag.get("stat_bonus_pct", {}) as Dictionary).duplicate()
	bonuses[stat_id] = float(bonuses.get(stat_id, 0.0)) + bonus
	ranks[stat_id] = int(ranks.get(stat_id, 0)) + 1
	bag["stats_ranks"] = ranks
	bag["stat_bonus_pct"] = bonuses
	ids.append(stat_id)
	bag["stat_ids"] = ids
	_advance_weapon_bag_if_ready(bag)
	weapon_bags[wid] = bag
	if wid == weapon_id:
		_load_weapon_bag(wid)


func _advance_weapon_bag_if_ready(bag: Dictionary) -> void:
	var completed := int(bag.get("meta_completed", 0))
	if completed >= AugmentCatalog.BANDS.size():
		return
	if not bool(bag.get("trait_taken", false)):
		return
	var ids: Array = bag.get("stat_ids", [])
	if ids.size() < AugmentCatalog.META_STAT_SLOTS:
		return
	bag["meta_completed"] = completed + 1
	if int(bag["meta_completed"]) >= AugmentCatalog.BANDS.size():
		return
	bag["trait_taken"] = false
	bag["stat_ids"] = []


func _arm_support_cd(support_id: String, seconds: float) -> void:
	_support_cd_max[support_id] = maxf(0.05, seconds)
	match support_id:
		"bomb_support":
			_bomb_support_cd = seconds
		"auto_mine":
			_auto_mine_cd = seconds
		"sniper_support":
			_sniper_support_cd = seconds
		"auto_turret":
			_turret_cd = seconds
		"orbit_laser":
			_orbit_cd = seconds
		"combat_drone":
			_drone_cd = seconds
		"tesla_coil":
			_tesla_cd = seconds
		"mortar_support":
			_mortar_cd = seconds
		_:
			pass


func support_cd_left(support_id: String) -> float:
	match support_id:
		"bomb_support":
			return _bomb_support_cd
		"auto_mine":
			return _auto_mine_cd
		"sniper_support":
			return _sniper_support_cd
		"auto_turret":
			return _turret_cd
		"orbit_laser":
			return _orbit_cd
		"combat_drone":
			return _drone_cd
		"tesla_coil":
			return _tesla_cd
		"mortar_support":
			return _mortar_cd
		"explosive_rounds", "emp_shockwave":
			return passive_meta.get(support_id, {}).get("trigger_cd", 0.0)
		_:
			return 0.0


func support_cd_ratio(support_id: String) -> float:
	var left := support_cd_left(support_id)
	var mx := float(AugmentCatalog.SHOT_MIN_SECONDS.get(support_id, _support_cd_max.get(support_id, 0.0)))
	if mx <= 0.05:
		return 0.0
	return clampf(left / mx, 0.0, 1.0)


func _advance_support_band_if_ready(support_id: String) -> void:
	var st := _ensure_support_meta(support_id)
	var completed := int(st.get("completed", 0))
	if completed >= AugmentCatalog.BANDS.size():
		return
	if not bool(st.get("trait_taken", false)):
		return
	var picks: Array = st.get("stat_picks", [])
	if not lab and picks.size() < AugmentCatalog.META_STAT_SLOTS:
		return
	st["completed"] = completed + 1
	st["trait_taken"] = false
	st["stat_picks"] = []
	passive_meta[support_id] = st
	passive_tiers[support_id] = _support_band_for(support_id)


func _is_charge_weapon() -> bool:
	if weapon_id == "sniper":
		return true
	if weapon_id == "taser" and not has_aug("lz_repeater"):
		return true
	return false


func _repeater_ready() -> bool:
	var interval := 3 if has_aug("lz_cool") or has_aug("lz_sun") else 4
	return repeater_shots + 1 >= interval


func _charge_time() -> float:
	var t := SNIPER_CHARGE_TIME
	if weapon_id == "taser":
		t = float(_base_weapon().get("charge_time", 0.7))
		if has_aug("lz_cool"):
			t *= 0.7
		if has_aug("lz_high"):
			t *= 1.45
	elif weapon_id == "sniper":
		if has_aug("sn_steady"):
			t *= 0.75
		if has_aug("sn_semi"):
			t *= 0.42
		if has_aug("sn_antimater"):
			t *= 1.12
	# 연사력 상승 = 충전/조준 좁힘 속도 상승 (저격·레이저 공통)
	var aspd := 1.0 + _stat_bonus("stat_aspeed")
	if has_aug("lz_sun"):
		t *= 0.75
	t /= maxf(0.25, aspd)
	t /= synergy.attack_rate()
	return maxf(0.15, t)


func _screen_reach(_dir: Vector2, reach: float) -> float:
	return reach


## 조준선과 실제 타격이 같이 보는 사거리/폭/폭발반경.
## 능력치 stat_range 와 범위가 바뀌는 특성은 여기서 한 번만 반영한다.
func _attack_shape(weapon: Dictionary) -> Dictionary:
	var reach := float(weapon.get("range", 200.0))
	var spread := float(weapon.get("spread", 0.0))
	var pellets := int(weapon.get("pellets", 1))
	var aoe := float(weapon.get("aoe", 0.0))
	var kind := str(weapon.get("kind", "projectile"))
	var self_aoe := 0.0
	var forks: Array = []
	var wid := str(weapon.get("id", weapon_id))
	if has_aug("ft_jet") and kind == "cone":
		spread *= 0.35
		reach *= 1.45
	if has_aug("ft_heart") and kind == "cone":
		self_aoe = 55.0
	if lab and has_aug("lab:ft_heart"):
		self_aoe = 80.0
	if lab and has_aug("lab:ft_protocol") and (_trait_shots+1)%6 == 0:
		reach *= 1.65
	if has_aug("mg_storm"):
		pellets += 2
		spread = maxf(spread, 0.18)
	if has_awakened("awaken_bullet_hymn"):
		pellets += 3
		spread = maxf(spread, 0.22)
	if wid == "taser":
		spread = lerpf(0.05, 0.45, clampf(laser_charge, 0.0, 1.0))
		if has_aug("lz_repeater") and _repeater_ready():
			spread = 0.45
		if has_aug("lz_focus"):
			spread *= 0.55
	elif wid == "sniper":
		spread = lerpf(0.38, 0.05, clampf(sniper_charge, 0.0, 1.0))
	if kind == "grenade":
		if has_aug("gl_cluster_small"):
			aoe *= 0.7
		if has_aug("gl_ap"):
			aoe *= 0.8
		if has_aug("gl_spread"):
			forks = [0.25, -0.25]
	if kind == "emp_orb" and has_aug("em_orb_slow"):
		aoe *= 1.45
	return {
		"reach": reach,
		"spread": spread,
		"pellets": pellets,
		"aoe": aoe,
		"kind": kind,
		"self_aoe": self_aoe,
		"forks": forks,
	}


func _on_current_screen(_pos: Vector2) -> bool:
	return true


func _attack(dir: Vector2, charged: bool = false) -> void:
	facing = dir
	var weapon: Dictionary = _current_weapon()
	if ammo_left <= 0:
		_start_reload(float(weapon["reload"]))
		return

	if Loadout.trial == "blood":
		take_damage(0.8, true, "피의 계약")
		if not alive:
			return
	if lab and weapon_id in lab.Cards.WEAPONS:
		lab.shoot(weapon,dir)
		return
	var shot := synergy.begin(weapon,dir)
	var burst_n := maxi(1, int(weapon.get("burst", 1)))
	var rifle_burst := weapon_id == "assault_rifle" and burst_n > 1
	var ammo_cost := 1
	if has_aug("ft_super") and weapon_id == "flamethrower":
		ammo_cost = 2
	if has_aug("ft_efficient") and weapon_id == "flamethrower" and randf() < 0.35:
		ammo_cost = 0
	if bullet_time_left > 0.0 and has_aug("ar_bullettime"):
		ammo_cost = 0
	if Loadout.trial == "last":
		ammo_cost = 1
	if not rifle_burst and not synergy.raging():
		ammo_left = maxi(0, ammo_left - ammo_cost)
		if ammo_left <= 0 and has_aug("pp_last_round"):
			weapon["last_round"] = true

	var rate := synergy.attack_rate()
	var cd := float(weapon["cooldown"]) / maxf(0.2, attack_speed_mul) / rate
	if has_aug("ar_p90"):
		overheat_stacks = mini(20, overheat_stacks + 1)
		cd /= 1.0 + float(overheat_stacks) * 0.03
	if has_aug("mg_gatling"):
		overheat_stacks = mini(25, overheat_stacks + 1)
		cd /= 1.0 + float(overheat_stacks) * 0.036
	# 자동화기 점사는 루프 끝에서 쿨을 건다. 두 발 사이와 다음 점사 앞에 텀이 남는다.
	if not rifle_burst:
		attack_cooldown_left = cd
		attack_count += 1
		_on_attack_fired(weapon)
		_kick_weapon_recoil()

	var damage := float(weapon["damage"])
	var shape := _attack_shape(weapon)
	if has_aug("lz_repeater"):
		if _repeater_ready():
			repeater_shots = 0
			charged = true
			Vfx.ring(global_position + dir * 18.0, Color(0.4, 0.95, 1.0), 32.0, 0.18)
		else:
			repeater_shots += 1
	if has_aug("sn_sun") and ammo_left == int(weapon.ammo) - 1:
		damage *= 1.35
	if charged:
		if has_aug("lz_high"):
			damage *= 2.2
		elif weapon_id == "taser":
			damage *= 1.55
	var dtype: int = int(weapon["fx_style"])
	var reach := _screen_reach(dir, float(shape["reach"]))
	var spread := float(shape["spread"])
	var aoe := float(shape["aoe"])

	if has_aug("sg_recoil"):
		global_position -= dir * 28.0

	match str(weapon["kind"]):
		"cone":
			_cone_attack(dir, damage, reach, spread, dtype, shot)
		"beam":
			_beam_attack(dir, damage, reach, dtype, float(weapon.get("stun", 0.0)), charged, spread, shot)
			synergy.finish_shot(shot)
		"emp_orb":
			var emp_speed := float(weapon["speed"])
			var emp_dmg := damage
			if has_aug("em_overcharge") and ammo_left == 0:
				emp_dmg *= 3.0
			if has_aug("em_orb_slow"):
				emp_speed *= 0.55
				emp_dmg *= 1.35
			_emp_orb_attack(dir, emp_dmg, reach, emp_speed, aoe, dtype, shot)
		"grenade":
			_grenade_attack(dir, weapon, damage, aoe, reach)
		_:
			if rifle_burst:
				var gap := cd * 0.65
				var fired := 0
				# await 중에 다음 점사가 겹치지 않게 먼저 막아 둔다.
				_rifle_burst_turn = synergy.turn
				attack_cooldown_left = gap * float(burst_n) + 0.25
				for b in range(burst_n):
					if weapon_id != weapon.id or shot.get("turn",synergy.turn) != synergy.turn:
						return
					if ammo_left <= 0 or reload_left > 0.0 or not alive or not Game.running:
						break
					if b > 0:
						weapon = _current_weapon()
						shot = synergy.begin(weapon,dir)
					if Loadout.trial == "blood" and b > 0:
						take_damage(0.8, true, "피의 계약")
						if not alive:
							break
					if ammo_cost > 0 and not synergy.raging():
						ammo_left = maxi(0, ammo_left - 1)
					attack_count += 1
					_on_attack_fired(weapon)
					_kick_weapon_recoil()
					_projectile_attack(dir, weapon, damage)
					fired += 1
					if b + 1 < burst_n and ammo_left > 0:
						await get_tree().create_timer(gap, false).timeout
				# 점사 한 묶음이 끝난 뒤에 다음 묶음까지 쉰다.
				if fired > 0 and reload_left <= 0.0:
					attack_cooldown_left = cd * 1.4
			else:
				var bursts := burst_n
				for b in range(bursts):
					_projectile_attack(dir, weapon, damage)
					if b + 1 < bursts:
						await get_tree().create_timer(0.05).timeout

	if ammo_left <= 0 or (weapon_id == "sniper" and not has_aug("sn_semi")):
		if has_aug("ft_overload") and weapon_id == "flamethrower":
			_explode_at(global_position + dir * 40.0, 110.0, damage * 8.0, DamageTypes.Type.EXPLOSION, 50.0, false, weapon_id)
		_start_reload(float(weapon["reload"]))


func _release_heat(dir: Vector2, damage: float, reach: float, final_round: bool) -> void:
	var fire := Color("ff762d")
	var dtype := DamageTypes.Type.EXPLOSION
	if final_round:
		Vfx.ring(global_position, fire, reach, 0.36)
		_explode_at(global_position, reach, damage * 6.4, dtype, 55.0, false, "assault_rifle")
		Sfx.play("explosion", 0.88, -4.0, 95)
		return
	var spread := 0.48
	Vfx.flame_cone(global_position, dir, fire, reach, spread)
	Sfx.play("shot_flame", 0.9, -5.0, 90)
	var hit := {"id":"assault_rifle", "no_proc":true}
	for enemy in get_tree().get_nodes_in_group("enemies"):
		var offset: Vector2 = enemy.global_position - global_position
		if offset.length_squared() <= reach * reach and absf(dir.angle_to(offset)) <= spread:
			_deal_weapon_hit(enemy, damage * 3.2, dtype, false, 18.0, hit)
	_damage_props_in_wedge(dir, reach, spread, damage * 3.2, dtype)


func _touch_controls() -> Node:
	var nodes := get_tree().get_nodes_in_group("touch_controls")
	if nodes.is_empty():
		return null
	var touch := nodes[0] as Node
	if touch == null or not bool(touch.get("enabled")):
		return null
	return touch


func stick_aim() -> Vector2:
	for pad in Input.get_connected_joypads():
		var aim := Vector2(Input.get_joy_axis(pad,JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad,JOY_AXIS_RIGHT_Y))
		if aim.length() > 0.32:
			return aim.normalized()
	return Vector2.ZERO


func _wants_fire() -> bool:
	if stick_aim() != Vector2.ZERO:
		return true
	var touch := _touch_controls()
	if touch != null:
		return bool(touch.get("aim_held"))
	return Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)


func get_aim_dir() -> Vector2:
	var stick := stick_aim()
	if stick != Vector2.ZERO:
		return stick
	var touch := _touch_controls()
	if touch != null:
		if bool(touch.get("aim_held")):
			var aim: Vector2 = touch.get("aim_vector")
			if aim.length_squared() > 0.0001:
				return aim.normalized()
		return facing.normalized() if facing != Vector2.ZERO else Vector2.RIGHT
	var to_mouse := get_global_mouse_position() - global_position
	if to_mouse.length_squared() > 4.0:
		return to_mouse.normalized()
	return facing.normalized() if facing != Vector2.ZERO else Vector2.RIGHT


func _on_attack_fired(weapon: Dictionary) -> void:
	magazine_shots += 1
	_trait_shots += 1
	# 명중 전에 무기를 바꾸거나 재장전해도 발사 시점의 탄환 효과를 유지한다.
	weapon.traits = augments.duplicate()
	weapon.crit_bonus = _stat_bonus("stat_crit_dmg")
	weapon.forced_crit = (next_shot_guaranteed_crit
		or (has_aug("pp_precise_load") and magazine_shots == 1)
		or (has_aug("mg_tracer") and _trait_shots % 4 == 0)
		or (has_aug("ar_bullettime") and bullet_time_left > 0.0))
	_style_charges = maxi(0, _style_charges - 1)
	next_shot_guaranteed_crit = _style_charges > 0
	weapon.dragon = has_aug("sg_dragon") and ammo_left <= 0
	weapon.overheated = has_aug("ar_p90") and overheat_stacks >= 15
	if has_aug("mg_overheat"):
		heat_shots += 1
		if ammo_left <= 0 or heat_shots >= HEAT_BURST_SHOTS:
			heat_shots = 0
			_release_heat(facing, weapon.damage, weapon.range, ammo_left <= 0)
	SpriteBank.cue(self,"attack")
	if weapon.kind == "projectile":
		var aim := get_aim_dir()
		var shell := Color("ff6946") if _weapon_display_id()=="shotgun" else Color("ffd36b")
		Vfx.pixel(global_position+aim*14,Vector2(-aim.x*25,-27),shell,0.32,5,48)
		var muzzle := global_position+aim*42
		var fan := 3 if _weapon_display_id()=="shotgun" else 1
		for n in fan:
			Vfx.pixel(muzzle,aim.rotated((n-(fan-1)*0.5)*0.46)*18,Color("fff7a8"),0.1,4)
	var shot_key := WeaponCatalog.shot_sfx(weapon)
	var pitch := randf_range(0.94, 1.08)
	var vol_db := -2.0
	var gap := 35
	match _weapon_display_id():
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
			pitch = randf_range(0.93, 1.02)
			vol_db = -1.0
			gap = 80
		"shotgun":
			pitch = randf_range(0.88, 1.05)
			vol_db = 0.0
			gap = 60
		"taser", "aw_taser":
			pitch = randf_range(0.97, 1.04)
			vol_db = -2.0
			gap = 50
		"emp_launcher", "aw_emp_launcher":
			pitch = randf_range(0.95, 1.01)
			vol_db = -1.0
			gap = 50
		"grenade_launcher":
			pitch = randf_range(0.95, 1.12)
			vol_db = -3.0
			gap = 40
		"pierce_pistol":
			vol_db = -2.0
			gap = 32
	Sfx.play(shot_key, pitch, vol_db, gap)

	# 폭발탄약: N회마다 장전, 실제 폭발은 총알 첫 피격 위치에서
	if has_support("explosive_rounds") and _shot_support_ready("explosive_rounds"):
		_er_armed = true
	if has_support("emp_shockwave") and _shot_support_ready("emp_shockwave"):
		var es_rank := support_rank("emp_shockwave")
		var pow_es := support_power("emp_shockwave")
		var area_es := support_area_scale("emp_shockwave")
		var emp_r := _emp_radius(area_es)
		var emp_dmg := (44.0 + 2.0 * float(es_rank)) * pow_es * _shot_interval_overflow_mul("emp_shockwave")
		var emp_knock := 55.0 if has_support_effect("emp_shockwave", "emp_stun") else 35.0
		# 프리즘은 파동 안에 적이 하나뿐이면 남은 전하를 그 대상에게 집중한다.
		var isolated := _isolated_emp_target(emp_r) if es_rank == 3 else null
		_explode_at(global_position, emp_r, emp_dmg, DamageTypes.Type.ELECTRIC, emp_knock, true, "emp_shockwave")
		if is_instance_valid(isolated) and isolated.hp > 0:
			Vfx.lightning(global_position, isolated.global_position, Color("a3f6ff"), 0.18)
			_deal_weapon_hit(isolated, emp_dmg * 1.6, DamageTypes.Type.ELECTRIC, false, 0.0, {"id": "emp_shockwave", "no_proc": true})
		Vfx.ring(global_position, DamageTypes.TYPE_COLORS[DamageTypes.Type.ELECTRIC], emp_r, 0.22)
		Sfx.play("electric", 0.95, -3.0, 40)
		var hops := 0
		if has_support_effect("emp_shockwave", "emp_chain"):
			hops += 1
		if has_support_effect("emp_shockwave", "emp_amp"):
			hops += 2
		var hit := _nearest_enemy(emp_r)
		var shocked := {}
		for _hop in range(hops):
			if hit == null:
				break
			shocked[hit.get_instance_id()] = true
			var nxt := _nearest_enemy_excluding(hit, 160.0, shocked)
			if nxt == null:
				break
			_deal_to(nxt, emp_dmg * 0.6, DamageTypes.Type.ELECTRIC, false, emp_knock * 0.7, "emp_shockwave")
			Vfx.lightning(hit.global_position, nxt.global_position, DamageTypes.TYPE_COLORS[DamageTypes.Type.ELECTRIC])
			hit = nxt
		if has_support_effect("emp_shockwave", "emp_bind"):
			_slow_in_radius(global_position, emp_r, 1.3, 0.5)
		if has_support_effect("emp_shockwave", "emp_nova"):
			Vfx.ring(global_position, Color(0.75, 0.9, 1.0, 0.8), emp_r * 1.28, 0.32)
			_delayed_support_explode(global_position, emp_r * 1.15, emp_dmg * 0.55, DamageTypes.Type.ELECTRIC, 0.22, "electric", 0, "emp_shockwave")
		if has_support_effect("emp_shockwave", "emp_pulse"):
			_delayed_support_explode(global_position, emp_r * 0.55, emp_dmg * 0.45, DamageTypes.Type.ELECTRIC, 0.38, "electric", 0, "emp_shockwave")
		if has_support_effect("emp_shockwave", "emp_core"):
			for body_n in get_tree().get_nodes_in_group("enemies"):
				if not is_instance_valid(body_n):
					continue
				var victim := body_n as Node2D
				if victim.global_position.distance_to(global_position) > emp_r:
					continue
				if "hp" in victim and "max_hp" in victim and float(victim.hp) / maxf(1.0, float(victim.max_hp)) <= 0.4:
					_deal_to(victim, emp_dmg * 0.5, DamageTypes.Type.ELECTRIC, false, 6.0, "emp_shockwave")
		if has_support_effect("emp_shockwave", "emp_after"):
			_delayed_support_explode(global_position, emp_r * 0.7, emp_dmg * 0.5, DamageTypes.Type.ELECTRIC, 0.4, "emp_after", 0, "emp_shockwave")
		if has_support_effect("emp_shockwave", "emp_blackout"):
			Vfx.ring(global_position, Color(0.2, 0.28, 0.55, 0.85), emp_r * 1.05, 0.48)
		if has_awakened("awaken_storm_lattice"):
			for i in range(4):
				var p := global_position + Vector2.RIGHT.rotated(TAU * 0.25 * float(i)) * 85.0
				_delayed_explode(p, 40.0 * area_es, (10.0 + 3.0 * float(es_rank)) * pow_es, DamageTypes.Type.ELECTRIC, 0.25, "emp_shockwave")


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
		var pellet_damage := damage_override
		var packet := weapon
		if has_aug("mg_storm") and (i == 0 or i == pellets - 1):
			pellet_damage = (damage_override if damage_override >= 0 else float(weapon.damage)) * 0.35
			# 보조탄 빗나감으로 MP5 정밀 제압 중첩을 지우지 않는다.
			packet = weapon.duplicate()
			packet.side_bullet = true
		_spawn_bullet(shot_dir, packet, pellet_damage, 0)


func _spawn_bullet(dir: Vector2, weapon: Dictionary, damage_override: float = -1.0, split_depth: int = 0) -> void:
	_spawn_bullet_at(global_position + dir * 24.0, dir, weapon, damage_override, split_depth)


func _spawn_bullet_at(origin: Vector2, dir: Vector2, weapon: Dictionary, damage_override: float = -1.0, split_depth: int = 0) -> void:
	var dtype: int = int(weapon["fx_style"])
	var tint := _bullet_tint()
	var color: Color = DamageTypes.TYPE_COLORS[dtype]
	if bool(tint["styled"]):
		color = tint["color"]
	if split_depth <= 0:
		Vfx.muzzle_flash(origin, dir, color)

	var bolt: Area2D = _bolts.pop_back() if not _bolts.is_empty() else Area2D.new()
	var serial := int(bolt.get_meta("serial",0))+1
	bolt.set_meta("serial",serial)
	bolt.set_meta("retired",false)
	bolt.collision_layer = 0
	bolt.collision_mask = 2 | 16 # enemy + world props
	bolt.monitoring = true
	bolt.monitorable = false
	var shape := bolt.get_node_or_null("BulletShape") as CollisionShape2D
	if shape == null:
		shape = CollisionShape2D.new()
		shape.name = "BulletShape"
		shape.shape = CircleShape2D.new()
		bolt.add_child(shape)
	shape.shape.radius = float(weapon.get("bullet_radius",9.0 if has_aug("sg_heavy") else 7.0))
	shape.disabled = false
	var vis := Vfx.projectile_visual(dtype, "bullet")
	if bool(tint["styled"]):
		vis.modulate = color
		vis.modulate.a *= Vfx.FX_ALPHA
		var sc := float(tint["scale"])
		vis.scale = Vector2(sc, sc)
	bolt.add_child(vis)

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
	Vfx.attach_trail(bolt, color, trail_w, 8)

	var damage := damage_override if damage_override > 0.0 else float(weapon["damage"])
	if split_depth == 1:
		damage *= 0.55
	elif split_depth >= 2:
		damage *= 0.3
	var reach := _screen_reach(dir, float(weapon["range"]))
	if weapon.get("lab", false):
		reach = maxf(1.0,reach-origin.distance_to(weapon.origin))
	var speed := float(weapon["speed"])
	if has_aug("sg_heavy"):
		speed *= 0.75
	var pierce_left: int = int(weapon["pierce"])
	if has_aug("sn_pierce_all"):
		pierce_left = get_tree().get_node_count_in_group("enemies") + get_tree().get_node_count_in_group("world_props")
	var ricochet_left: int = 0 if split_depth > 0 else (3 if has_aug("pp_ricochet") else 0)
	var streak_acc := 0.0
	var traits: Dictionary = weapon.get("traits", augments)
	var golden := traits.has("pp_golden")
	var ghost := traits.has("sn_ghost")
	# Meta state + named hit handler: body_entered lambdas blow WASM on web (same class as grenade).
	bolt.set_meta("alive", true)
	bolt.set_meta("damage", damage)
	bolt.set_meta("dtype", dtype)
	bolt.set_meta("pierce_left", pierce_left)
	bolt.set_meta("link_extended", false)
	bolt.set_meta("ricochet_left", ricochet_left)
	bolt.set_meta("split_depth", split_depth)
	bolt.set_meta("traveled", 0.0)
	bolt.set_meta("move_dir", dir)
	bolt.set_meta("hit_ids", {})
	bolt.set_meta("mp5_miss", has_aug("ar_mp5") and not weapon.get("side_bullet", false))
	bolt.set_meta("weapon", weapon)
	if split_depth == 0 and weapon.has("link_shot"):
		weapon.link_shot.pending += 1
	bolt.set_meta("home_id", 0)
	bolt.body_entered.connect(_on_bolt_body_entered.bind(bolt))

	while is_instance_valid(bolt) and bolt.get_meta("serial")==serial and bool(bolt.get_meta("alive")):
		if lab and (not Game.running or Game.screen_lock):
			await get_tree().physics_frame
			if not is_inside_tree():
				return
			continue
		var traveled := float(bolt.get_meta("traveled"))
		# ponytail: 잠금 후 사거리 무시. 12000은 적이 사라지지 않을 때의 상한.
		var limit := 12000.0 if golden and int(bolt.get_meta("home_id")) != 0 else reach
		if traveled >= limit:
			break
		var move_dir: Vector2 = bolt.get_meta("move_dir")
		if golden:
			var locked := _golden_lock(bolt)
			if locked != null:
				var aim := locked.global_position - bolt.global_position
				if aim.length_squared() > 4.0:
					move_dir = aim.normalized()
					bolt.set_meta("move_dir", move_dir)
					bolt.rotation = move_dir.angle()
			elif int(bolt.get_meta("home_id")) != 0:
				break
		elif ghost:
			var target := _homing_target(bolt.global_position, 420.0, bolt.get_meta("hit_ids"))
			if target != null:
				move_dir = move_dir.lerp((target.global_position - bolt.global_position).normalized(), 0.28).normalized()
				bolt.set_meta("move_dir", move_dir)
				bolt.rotation = move_dir.angle()
		var step: float = speed / float(Engine.physics_ticks_per_second)
		var from := bolt.global_position
		bolt.global_position += move_dir * step
		if weapon.get("lab",false):
			if weapon.has("record"):
				weapon.record.end = bolt.global_position
			if lab.grenades.intercept(from,bolt.global_position,weapon):
				# 신관을 맞혀도 관통 여유가 있는 탄은 뒤쪽 적까지 계속 날아간다.
				var remaining := int(bolt.get_meta("pierce_left"))
				if remaining <= 0:
					break
				bolt.set_meta("pierce_left",remaining-1)
		_sweep_props(bolt)
		if not bool(bolt.get_meta("alive", false)):
			break
		bolt.set_meta("traveled", float(bolt.get_meta("traveled")) + step)
		streak_acc += step
		if streak_acc >= 40.0:
			streak_acc = 0.0
			Vfx.trail_streak(bolt.global_position, move_dir, color, 12.0)
		await get_tree().physics_frame
		if not is_inside_tree():
			return

	if is_instance_valid(bolt) and bolt.get_meta("serial")==serial:
		_retire_area(bolt)


func _prop_anchor(prop: Node) -> Vector2:
	if prop.has_method("hit_anchor"):
		return prop.hit_anchor()
	return (prop as Node2D).global_position


func _prop_blocks(pos: Vector2, extra: float) -> bool:
	# Area2D를 좌표로 밀면 StaticBody body_entered가 안 나온다. 탄환 스윕과 같이 거리로 판정한다.
	for prop in get_tree().get_nodes_in_group("world_props"):
		if not is_instance_valid(prop):
			continue
		var center := _prop_anchor(prop)
		var radius := 18.0
		var shape_node := prop.get_node_or_null("BaseCollision") as CollisionShape2D
		if shape_node != null:
			center = shape_node.global_position
			if shape_node.shape is CircleShape2D:
				radius = (shape_node.shape as CircleShape2D).radius
		if pos.distance_to(center) <= radius + extra:
			return true
	return false


func _sweep_props(bolt: Area2D) -> void:
	if not is_instance_valid(bolt) or not bool(bolt.get_meta("alive", false)):
		return
	for prop in get_tree().get_nodes_in_group("world_props"):
		if not is_instance_valid(prop):
			continue
		if bolt.global_position.distance_squared_to(_prop_anchor(prop)) > 900.0:
			continue
		_on_bolt_body_entered(prop, bolt)
		if not bool(bolt.get_meta("alive", false)):
			return


func _on_bolt_body_entered(body: Node, bolt: Area2D) -> void:
	if not is_instance_valid(bolt) or not bool(bolt.get_meta("alive", false)):
		return
	if not is_instance_valid(body):
		return
	var is_enemy := body.is_in_group("enemies")
	var is_prop := body.is_in_group("world_props")
	if not is_enemy and not is_prop:
		if body is StaticBody2D:
			bolt.set_meta("alive", false)
			_retire_area(bolt)
		return
	var hit_ids: Dictionary = bolt.get_meta("hit_ids")
	var id := body.get_instance_id()
	if hit_ids.has(id):
		return
	hit_ids[id] = true
	if bolt.get_meta("home_id") == id:
		# 관통 후 이미 맞힌 적을 다시 추적하며 제자리에서 도는 문제를 방지한다.
		bolt.set_meta("home_id", 0)
	var damage := float(bolt.get_meta("damage"))
	var dtype := int(bolt.get_meta("dtype"))
	var weapon: Dictionary = bolt.get_meta("weapon")
	if is_enemy and body.hp > 0 and not body.ward:
		bolt.set_meta("mp5_miss", false)
	if is_enemy and weapon.get("lab",false):
		lab.hits.bullet(body,bolt,weapon)
	else:
		_deal_weapon_hit(body, damage, dtype, false, 28.0 if is_enemy else 0.0, weapon, bolt)
	if is_prop:
		# Props block non-pierce shots; no split/ricochet branching.
		var pierce_left_prop := int(bolt.get_meta("pierce_left"))
		if pierce_left_prop <= 0:
			bolt.set_meta("alive", false)
			_retire_area(bolt)
		else:
			bolt.set_meta("pierce_left", pierce_left_prop - 1)
		return
	_try_consume_er_at(bolt.global_position)
	var split_depth := int(bolt.get_meta("split_depth"))
	var max_split := 2 if has_awakened("awaken_scatter_mass") else 1
	var move_dir: Vector2 = bolt.get_meta("move_dir")
	if weapon.get("traits", augments).has("sg_split") and split_depth < max_split:
		# Do not spawn new Area2D while body_entered is flushing physics queries.
		var split_at := bolt.global_position
		var next_depth := split_depth + 1
		call_deferred("_spawn_bullet_at", split_at, move_dir.rotated(0.35), weapon, damage * 0.5, next_depth)
		call_deferred("_spawn_bullet_at", split_at, move_dir.rotated(-0.35), weapon, damage * 0.5, next_depth)
	var pierce_left := int(bolt.get_meta("pierce_left"))
	if pierce_left <= 0:
		var ricochet_left := int(bolt.get_meta("ricochet_left"))
		if ricochet_left > 0:
			var next := _nearest_enemy_excluding(body as Node2D, 260.0, hit_ids)
			if next != null:
				Vfx.burst(bolt.global_position, Color(1.0, 0.9, 0.45), 5, 80.0, 0.1)
				bolt.set_meta("ricochet_left", ricochet_left - 1)
				bolt.set_meta("damage", damage * 0.72)
				var ndir := (next.global_position - bolt.global_position).normalized()
				bolt.set_meta("move_dir", ndir)
				bolt.rotation = ndir.angle()
				bolt.set_meta("traveled", maxf(0.0, float(bolt.get_meta("traveled")) - 90.0))
				return
		bolt.set_meta("alive", false)
		_retire_area(bolt)
	else:
		bolt.set_meta("pierce_left", pierce_left - 1)


func _retire_area(area: Area2D) -> void:
	if not is_instance_valid(area):
		return
	area.set_deferred("monitoring", false)
	area.set_deferred("monitorable", false)
	for c in area.get_children():
		if c is CollisionShape2D:
			(c as CollisionShape2D).set_deferred("disabled", true)
	if not area.has_meta("serial"):
		area.call_deferred("queue_free")
	elif not area.get_meta("retired"):
		if area.get_meta("split_depth",0) == 0:
			var fired: Dictionary = area.get_meta("weapon",{})
			if lab and fired.get("lab",false):
				lab.bolt_finished(fired)
			synergy.finish_shot(fired.get("link_shot",{}))
		if area.get_meta("mp5_miss", false):
			if weapon_id == "assault_rifle":
				precision_stacks = 0
			elif weapon_bags.has("assault_rifle"):
				weapon_bags.assault_rifle.precision_stacks = 0
		area.set_meta("retired",true)
		area.set_meta("alive",false)
		call_deferred("_park_bolt",area)


var _bolts: Array[Area2D] = []


func _park_bolt(area: Area2D) -> void:
	if not is_instance_valid(area):
		return
	if _bolts.size() >= 64 or not is_inside_tree():
		area.queue_free()
		return
	for link in area.body_entered.get_connections():
		area.body_entered.disconnect(link.callable)
	area.get_parent().remove_child(area)
	for child in area.get_children():
		if child.name != "BulletShape":
			child.free()
	_bolts.append(area)


func _exit_tree() -> void:
	Sfx.stop_charge()
	for bolt in _bolts:
		bolt.free()
	_bolts.clear()


func _bullet_tint() -> Dictionary:
	var color := Color(1, 1, 1, 1)
	var scale := 1.0
	var styled := false
	if has_aug("pp_incendiary"):
		color = Color(1.0, 0.28, 0.16)
		styled = true
	if has_aug("pp_golden"):
		color = Color(1.0, 0.84, 0.28)
		styled = true
	if has_aug("mg_tracer") and _trait_shots % 4 == 0:
		color = Color(1.0, 0.42, 0.1)
		styled = true
	if has_aug("sn_ghost"):
		color = Color(0.72, 0.86, 1.0, 0.9)
		styled = true
	if has_aug("pp_last_round") and ammo_left <= 0:
		color = Color(1.0, 0.93, 0.4)
		scale = 1.7
		styled = true
	if has_aug("sg_dragon") and ammo_left <= 0:
		color = Color(1.0, 0.32, 0.08)
		scale = 1.45
		styled = true
	if has_aug("em_overcharge") and weapon_id == "emp_launcher" and ammo_left <= 0:
		color = Color(0.55, 0.9, 1.0)
		scale = 1.75
		styled = true
	return {"color": color, "scale": scale, "styled": styled}


func _cone_attack(dir: Vector2, damage: float, reach: float, spread: float, dtype: int, shot := {}) -> void:
	var color: Color = DamageTypes.TYPE_COLORS[dtype]
	if has_aug("ft_protocol") and _trait_shots > 0 and _trait_shots % 6 == 0:
		color = Color("53c8ff")
		reach *= 1.65
		damage *= 4.5
		Vfx.ring(global_position + dir * 18.0, color, 48.0, 0.18)
	if has_aug("ft_jet"):
		damage *= 1.42
	# Pixel flame jet. Muzzle flash reads as a gun shot, so the jet starts at the nozzle.
	Vfx.flame_cone(global_position + dir * 18.0, dir, color, reach, spread)
	if has_aug("ft_heart"):
		Vfx.fire_patch(global_position, 58.0, color, 0.45)
		_explode_at(global_position, 55.0, damage * 0.7, dtype, 20.0, false)
	if has_aug("ft_armageddon") and _trait_shots % 4 == 1:
		_burn_zone(global_position + dir * (reach * 0.6), 78.0, damage * 0.7, dtype, weapon_id)
	var weapon := _current_weapon()
	if not shot.is_empty():
		weapon.link_shot = shot
	var er_pos := Vector2.ZERO
	var er_hit := false
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		if not _on_current_screen(e.global_position):
			continue
		var to := e.global_position - global_position
		var dist := to.length()
		if dist > reach or dist < 0.001:
			continue
		if absf(dir.angle_to(to / dist)) > spread:
			continue
		if has_aug("ft_vacuum"):
			e.global_position = e.global_position.lerp(global_position + dir * 40.0, 0.12)
		var knock := 18.0
		if has_aug("ft_blast"):
			knock = 42.0
		if not er_hit:
			er_hit = true
			er_pos = e.global_position
		_deal_weapon_hit(e, damage, dtype, false, knock, weapon)
	_damage_props_in_wedge(dir, reach, spread, damage, dtype)
	if er_hit:
		_try_consume_er_at(er_pos)


# 레이저와 같은 경로를 다시 검사한다. 한 틱마다 같은 적은 한 번만 맞는다.
func _laser_echo(origin: Vector2, dir: Vector2, reach: float, damage: float, dtype: int, pulses: int) -> void:
	var color := Color("ff9746") if pulses > 1 else Color("99e7ff")
	if pulses > 1:
		Vfx.sky_beam(origin, origin + dir * reach, color, 0.95)
	for tick in pulses:
		await get_tree().create_timer(0.3 if pulses > 1 else 0.16, false).timeout
		if not is_inside_tree() or not Game.running:
			return
		Vfx.sky_beam(origin, origin + dir * reach, color, 0.1)
		for enemy in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(enemy):
				continue
			var to: Vector2 = enemy.global_position - origin
			if to.dot(dir) >= 0 and to.dot(dir) <= reach and absf(to.cross(dir)) <= 32.0:
				_deal_weapon_hit(enemy, damage, dtype, false, 4.0, {"id":"taser", "no_proc":true})


func _beam_attack(dir: Vector2, damage: float, reach: float, dtype: int, stun: float, charged: bool = false, beam_spread: float = 0.08, shot := {}) -> void:
	var color: Color = DamageTypes.TYPE_COLORS[dtype]
	if has_aug("lz_focus"):
		damage *= 1.4
	Vfx.muzzle_flash(global_position + dir * 18.0, dir, color)
	Vfx.sky_beam(global_position + dir * 10.0, global_position + dir * reach, color, 0.12)
	# One beam sprite + light burst: continuous beam must stay funcref-light on web.
	Vfx.burst(global_position + dir * (reach * 0.5), color, 2, 45.0, 0.1)
	if charged and has_aug("lz_plasma"):
		_explode_at(global_position + dir * reach, 70.0, damage * 1.6, dtype, 35.0, false)
	if charged and has_aug("lz_trail"):
		_laser_echo(global_position, dir, reach, damage * 0.2, dtype, 3)
	# 흑광 철도: 충전선 전체 폭발
	if charged and has_awakened("awaken_black_rail"):
		for i in range(8):
			var t := float(i + 1) / 8.0
			_explode_at(global_position + dir * (reach * t), 32.0, damage * 0.4, dtype, 12.0, false)
	if has_aug("lz_afterimage"):
		_laser_echo(global_position, dir, reach, damage * 0.45, dtype, 1)
	if has_aug("lz_homing"):
		var n := _nearest_enemy(reach)
		if n != null:
			_deal_weapon_hit(n, damage * 0.55, dtype, false, 8.0, _current_weapon())
			Vfx.trail_streak(n.global_position, dir, color, 40.0)
	# A single beam can hit each enemy with one burst and one split ray.
	var resonance_hits := {}
	var split_hits := {}
	var weapon := _current_weapon()
	if not shot.is_empty():
		weapon.link_shot = shot
	var er_pos := Vector2.ZERO
	var er_hit := false
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		if not _on_current_screen(e.global_position):
			continue
		var to := e.global_position - global_position
		var dist := to.length()
		if dist > reach or dist < 0.001:
			continue
		if absf(dir.angle_to(to / dist)) > beam_spread:
			continue
		if charged and has_aug("lz_gravity"):
			e.global_position = e.global_position.lerp(global_position + dir * mini(dist, reach * 0.7), 0.2)
		var knock := 12.0
		if charged and has_aug("lz_push"):
			knock = 55.0
		if not er_hit:
			er_hit = true
			er_pos = e.global_position
		var dealt := _deal_weapon_hit(e, damage, dtype, false, knock, weapon)
		if has_aug("lz_mark"):
			var eid := e.get_instance_id()
			if resonance_marks.has(eid):
				_explode_at(e.global_position, 40.0, float(resonance_marks[eid]), dtype, 15.0, false, "taser", {"hit_once":resonance_hits})
			resonance_marks[eid] = dealt
			if e.has_method("show_mark"):
				e.show_mark("electric", 2.5)
		if has_aug("lz_split"):
			for other in get_tree().get_nodes_in_group("enemies"):
				if other == e or not is_instance_valid(other) or split_hits.has(other):
					continue
				if (other as Node2D).global_position.distance_to(e.global_position) < 70.0:
					split_hits[other] = true
					_deal_to(other, damage * 0.35, dtype, false, 6.0, "taser")
		if e.has_method("apply_stun"):
			e.apply_stun(stun)
	_damage_props_in_wedge(dir, reach, beam_spread, damage, dtype)
	if er_hit:
		_try_consume_er_at(er_pos)


func _grenade_attack(dir: Vector2, weapon: Dictionary, damage: float, aoe: float, reach: float) -> void:
	var dtype: int = int(weapon["fx_style"])
	var speed := float(weapon["speed"])
	var delay := 0.05
	if has_aug("gl_impact") or has_aug("gl_ap"):
		delay = 0.0
		speed *= 1.6 if has_aug("gl_impact") else 1.35
	if has_aug("gl_delay"):
		delay = 0.0 if has_aug("gl_ap") else 0.55
		damage *= 1.35
	if has_aug("gl_ap"):
		damage *= 1.45
	if has_aug("gl_thermobaric"):
		damage *= 1.25
	var to_cursor := grenade_uses_cursor()
	if has_aug("gl_spread"):
		_spawn_grenade(dir.rotated(0.25), weapon, damage * 0.55, aoe * 0.7, speed, reach * 0.85, delay, _grenade_dest(dir, reach * 0.85, 0.25), to_cursor)
		_spawn_grenade(dir.rotated(-0.25), weapon, damage * 0.55, aoe * 0.7, speed, reach * 0.85, delay, _grenade_dest(dir, reach * 0.85, -0.25), to_cursor)
	_spawn_grenade(dir, weapon, damage, aoe, speed, reach, delay, _grenade_dest(dir, reach, 0.0, to_cursor), to_cursor)


func grenade_uses_cursor() -> bool:
	if lab:
		return weapon_id == "grenade_launcher" and lab.grenades.uses_cursor()
	return weapon_id == "grenade_launcher" and has_aug("gl_delay") and not has_aug("gl_ap")


func grenade_preview_local() -> Array:
	var weapon := _current_weapon()
	if lab:
		return [lab.grenades.destination(get_aim_dir(), weapon.range) - global_position]
	var shape := _attack_shape(weapon)
	var reach := float(shape.get("reach", 200.0))
	var dir := get_aim_dir()
	var out: Array = []
	out.append(_grenade_dest(dir, reach, 0.0) - global_position)
	for ang in shape.get("forks", []):
		out.append(_grenade_dest(dir, reach * 0.85, float(ang)) - global_position)
	return out


func _grenade_dest(dir: Vector2, reach: float, angle_off: float, precise := false) -> Vector2:
	if precise or grenade_uses_cursor():
		if stick_aim() != Vector2.ZERO or _touch_controls() != null:
			return _clamp_point_to_room(global_position + dir.rotated(angle_off)*reach,40.0)
		var aim := get_global_mouse_position() - global_position
		if aim.length_squared() < 36.0:
			aim = dir * 72.0
		if absf(angle_off) > 0.001:
			aim = aim.rotated(angle_off)
		return _clamp_point_to_room(global_position + aim, 40.0)
	return global_position + dir.rotated(angle_off) * reach


func _clamp_point_to_room(pos: Vector2, margin: float) -> Vector2:
	if Game.boss_phase:
		return pos
	if WorldWrap.is_boxed():
		return WorldWrap.clamp_box(pos, maxf(margin, WorldWrap.box_pad()))
	if not WorldWrap.open_x() or not WorldWrap.open_y():
		return WorldWrap.clamp_closed(pos, WorldWrap.room_of(global_position), maxf(margin, WorldWrap.box_pad()))
	return pos


func _spawn_grenade(dir: Vector2, weapon: Dictionary, damage: float, aoe: float, speed: float, reach: float, fuse: float, impact: Vector2 = Vector2.ZERO, to_point: bool = false) -> void:
	var dtype: int = int(weapon["fx_style"])
	var orb := Area2D.new()
	orb.collision_layer = 0
	orb.collision_mask = 2 | 16
	orb.monitoring = true
	orb.monitorable = false
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 9.0
	shape.shape = circle
	orb.add_child(shape)
	orb.set_meta("link_shot",weapon.get("link_shot",{}))
	orb.set_meta("traits", augments.duplicate())
	if weapon.has("link_shot"):
		weapon.link_shot.pending += 1
	var grenade_vis := Vfx.projectile_visual(dtype, "grenade")
	if has_aug("gl_napalm"):
		grenade_vis.modulate = Color(1.0, 0.32, 0.08, Vfx.FX_ALPHA)
	orb.add_child(grenade_vis)
	get_parent().add_child(orb)
	orb.global_position = global_position + dir * 22.0
	Vfx.muzzle_flash(orb.global_position, dir, DamageTypes.TYPE_COLORS[dtype])
	Vfx.attach_trail(orb, DamageTypes.TYPE_COLORS[dtype], 12.0, 12)

	var traveled := 0.0
	# Untyped: typed Array[Vector2] captured by lambda/.call blows WASM signatures on web.
	var trail_pts: Array = []
	var trail_acc := 0.0
	var leave_path_fire := has_awakened("awaken_blast_liturgy")
	var impact_detonate := not to_point and (has_aug("gl_impact") or has_aug("gl_ap") or fuse <= 0.05)
	orb.set_meta("exploded", false)
	# Named method + bind: avoid nested lambda do_explode.call() (web signature mismatch).
	orb.body_entered.connect(_on_grenade_body_entered.bind(orb, damage, aoe, dtype, trail_pts, leave_path_fire, impact_detonate))
	var travel_dir := dir
	var travel_limit := reach
	if to_point:
		var delta_p := impact - orb.global_position
		travel_limit = delta_p.length()
		if travel_limit > 1.0:
			travel_dir = delta_p / travel_limit
		else:
			travel_limit = 0.0

	while is_instance_valid(orb) and traveled < travel_limit and not bool(orb.get_meta("exploded")):
		var step: float = speed / float(Engine.physics_ticks_per_second)
		if to_point and orb.global_position.distance_to(impact) <= step:
			orb.global_position = impact
			traveled = travel_limit
			break
		orb.global_position += travel_dir * step
		traveled += step
		if _prop_blocks(orb.global_position, 9.0):
			_detonate_grenade(orb, damage, aoe, dtype, trail_pts, leave_path_fire)
			break
		if leave_path_fire:
			trail_acc += step
			if trail_acc >= 28.0:
				trail_acc = 0.0
				trail_pts.append(orb.global_position)
		await get_tree().physics_frame
		if not is_inside_tree():
			return

	if is_instance_valid(orb) and not bool(orb.get_meta("exploded")):
		if to_point:
			orb.global_position = impact
		if fuse > 0.05:
			await get_tree().create_timer(fuse).timeout
		_detonate_grenade(orb, damage, aoe, dtype, trail_pts, leave_path_fire)


func _on_grenade_body_entered(
	body: Node,
	orb: Area2D,
	damage: float,
	aoe: float,
	dtype: int,
	trail_pts: Array,
	leave_path_fire: bool,
	impact_detonate: bool
) -> void:
	if not impact_detonate or not is_instance_valid(body):
		return
	if not body.is_in_group("enemies") and not body.is_in_group("world_props"):
		return
	_detonate_grenade(orb, damage, aoe, dtype, trail_pts, leave_path_fire)


func _detonate_grenade(
	orb: Area2D,
	damage: float,
	aoe: float,
	dtype: int,
	trail_pts: Array,
	leave_path_fire: bool
) -> void:
	if not is_instance_valid(orb) or bool(orb.get_meta("exploded", false)):
		return
	orb.set_meta("exploded", true)
	var pos := orb.global_position
	var traits: Dictionary = orb.get_meta("traits", augments)
	_retire_area(orb)
	if traits.has("gl_gravity"):
		for body in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(body):
				continue
			var e := body as Node2D
			if e.global_position.distance_to(pos) < aoe * 1.3:
				e.global_position = e.global_position.lerp(pos, 0.4)
	var knock := 40.0
	if traits.has("gl_thermobaric"):
		knock = 70.0
	var blast := {"grenade_chain": traits.has("gl_chain")}
	var shot: Dictionary = orb.get_meta("link_shot",{})
	blast.link_shot = shot
	_explode_at(pos, aoe, damage, dtype, knock, false, "grenade_launcher", blast)
	synergy.finish_shot(shot)
	blast.erase("link_shot")
	_try_consume_er_at(pos)
	if traits.has("gl_napalm"):
		_burn_zone(pos, aoe * 0.8, damage * 0.22, dtype, "grenade_launcher")
	if leave_path_fire:
		for i in range(trail_pts.size()):
			if i % 2 != 0:
				continue
			_delayed_explode(trail_pts[i], 24.0, damage * 0.22, DamageTypes.Type.EXPLOSION, 0.12 + float(i) * 0.03, "grenade_launcher")
		_delayed_explode(pos, aoe * 0.7, damage * 0.3, DamageTypes.Type.EXPLOSION, 0.35, "grenade_launcher")
	Sfx.play("explosion", randf_range(0.94, 1.06), -4.0, 95)


func _emp_orb_attack(dir: Vector2, damage: float, reach: float, speed: float, aoe: float, dtype: int, shot := {}) -> void:
	var orb := Area2D.new()
	orb.collision_layer = 0
	orb.collision_mask = 2 | 16
	orb.monitoring = true
	orb.monitorable = false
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
	var delayed := has_aug("em_orb_slow")
	orb.set_meta("link_shot",shot)
	orb.set_meta("traits", augments.duplicate())
	orb.set_meta("exploded", false)
	orb.set_meta("landed", false)
	orb.body_entered.connect(_on_emp_orb_body_entered.bind(orb, damage, aoe, dtype, delayed))

	while is_instance_valid(orb) and traveled < reach and not orb.get_meta("landed") and not orb.get_meta("exploded"):
		var step: float = speed / float(Engine.physics_ticks_per_second)
		orb.global_position += dir * step
		traveled += step
		if _prop_blocks(orb.global_position, 10.0):
			break
		await get_tree().physics_frame
		if not is_inside_tree():
			return

	if is_instance_valid(orb) and not bool(orb.get_meta("exploded")):
		if delayed:
			Vfx.ring(orb.global_position, orb_color, aoe, 0.45)
			await get_tree().create_timer(0.45, false).timeout
		if is_instance_valid(orb) and not bool(orb.get_meta("exploded")):
			_detonate_emp_orb(orb, damage, aoe, dtype)


func _on_emp_orb_body_entered(body: Node, orb: Area2D, damage: float, aoe: float, dtype: int, delayed: bool) -> void:
	if not is_instance_valid(body):
		return
	if not body.is_in_group("enemies") and not body.is_in_group("world_props"):
		return
	if delayed:
		orb.set_meta("landed", true)
		orb.set_deferred("monitoring", false)
	else:
		_detonate_emp_orb(orb, damage, aoe, dtype)


func _detonate_emp_orb(orb: Area2D, damage: float, aoe: float, dtype: int) -> void:
	if not is_instance_valid(orb) or bool(orb.get_meta("exploded", false)):
		return
	orb.set_meta("exploded", true)
	var pos := orb.global_position
	var traits: Dictionary = orb.get_meta("traits", augments)
	_retire_area(orb)
	var shot: Dictionary = orb.get_meta("link_shot",{})
	_explode_at(pos, aoe, damage, dtype, 40.0, true, "emp_launcher", {"link_shot":shot})
	synergy.finish_shot(shot)
	_try_consume_er_at(pos)
	if traits.has("em_stun") or traits.has("em_blackout"):
		var stun_r := aoe * (1.35 if traits.has("em_blackout") else 1.0)
		var stun_t := 1.15 if traits.has("em_blackout") else 0.7
		if traits.has("em_blackout") and traits.has("em_stun"):
			stun_t += 0.7
		for body in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(body) or not body.has_method("apply_stun"):
				continue
			var stunned := body as Node2D
			if stunned.global_position.distance_to(pos) > stun_r:
				continue
			stunned.apply_stun(stun_t)
		if traits.has("em_blackout"):
			Vfx.ring(pos, Color(0.15, 0.2, 0.45, 0.9), stun_r, 0.35)
	if traits.has("em_mine"):
		Vfx.mine_marker(pos, 0.75, aoe * 0.35)
		_delayed_explode(pos, aoe * 0.65, damage * 0.55, dtype, 0.75, "emp_launcher")
	if traits.has("em_chain"):
		var chained := 0
		for body in get_tree().get_nodes_in_group("enemies"):
			if chained >= 3 or not is_instance_valid(body):
				continue
			var e := body as Node2D
			var dist := e.global_position.distance_to(pos)
			if dist < 1.0 or dist > aoe * 1.8:
				continue
			_explode_at(e.global_position, aoe * 0.55, damage * 0.55, dtype, 20.0, true, "emp_launcher")
			chained += 1
	if traits.has("em_storm"):
		for i in 3:
			_delayed_explode(pos, aoe * 0.9, damage * 0.26, dtype, 0.3 * (i + 1), "emp_launcher")
	if has_awakened("awaken_storm_ark"):
		for i in range(3):
			_delayed_explode(pos, aoe * 0.8, damage * 0.28, dtype, 0.45 + float(i) * 0.4, "emp_launcher")
	Sfx.play("emp_blast", 0.97, -4.0, 80)


func _tick_passives(delta: float) -> void:
	for id in AugmentCatalog.SHOT_INTERVAL_SUPPORTS:
		if passive_meta.has(id):
			var state: Dictionary = passive_meta[id]
			state.trigger_cd = maxf(0.0, float(state.get("trigger_cd", 0.0)) - delta)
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
		var pow_m := support_power("bomb_support") * 1.6
		var area_bs := support_area_scale("bomb_support")
		if has_support_effect("bomb_support", "bomb_doom"):
			area_bs *= 1.45
			pow_m *= 1.24
		var artillery := has_awakened("awaken_artillery_rite")
		# 가까운 곳, 넓은 한 방, 느린 쿨. 표식 뜨자마자 거의 바로 터진다.
		_arm_support_cd("bomb_support", ((4.4 if artillery else 5.0) - 0.35 * float(rank)) * 0.8 * support_cd_scale("bomb_support"))
		var pos := global_position + facing * 100.0
		var pinpoint := has_support_effect("bomb_support", "bomb_pin")
		var home := has_support_effect("bomb_support", "bomb_home")
		var target := _enemy_along_aim(0.35, 320.0) if pinpoint else null
		if target == null and home:
			target = _nearest_enemy(280.0)
		if target != null:
			pos = target.global_position
			if pinpoint:
				Vfx.sniper_scope(pos, Color.GOLD, 0.32, 36.0 * area_bs)
				_call_air_strike(pos, 36.0 * area_bs, (11.0 + 3.0 * rank) * pow_m, 0.5)
		var bomb_dmg := (35.0 + 10.0 * float(rank)) * pow_m
		_call_air_strike(pos, 96.0 * area_bs, bomb_dmg, 0.32)
		if has_support_effect("bomb_support", "bomb_shrapnel"):
			for i in range(4):
				var shard := pos + Vector2.RIGHT.rotated(TAU * float(i) / 4.0) * 52.0
				_delayed_support_explode(shard, 26.0 * area_bs, bomb_dmg * 0.28, DamageTypes.Type.EXPLOSION, 0.22, "explosion", 0, "bomb_support")
		if has_support_effect("bomb_support", "bomb_ring"):
			for i in range(5):
				var ring_at := pos + Vector2.RIGHT.rotated(TAU * float(i) / 5.0) * 70.0
				_delayed_support_explode(ring_at, 30.0 * area_bs, bomb_dmg * 0.32, DamageTypes.Type.EXPLOSION, 0.45, "explosion", 0, "bomb_support")
		if has_support_effect("bomb_support", "bomb_dual"):
			_call_air_strike(pos + facing.orthogonal() * 55.0, 48.0 * area_bs, (14.0 + 5.0 * float(rank)) * pow_m, 0.95)
		if has_support_effect("bomb_support", "bomb_carpet"):
			for i in range(3):
				_call_air_strike(pos + facing.orthogonal() * float(i - 1) * 40.0, 34.0 * area_bs, (10.0 + 3.0 * float(rank)) * pow_m, 1.05 + float(i) * 0.08)
		if has_support_effect("bomb_support", "bomb_napalm"):
			_delayed_support_explode(pos, 42.0 * area_bs, (12.0 + 4.0 * float(rank)) * pow_m, DamageTypes.Type.EXPLOSION, 1.35, "support_bomb", 0, "bomb_support")
		if artillery:
			var pos_b := global_position + facing * 230.0
			_call_air_strike(pos_b, 55.0 * area_bs, (16.0 + 6.0 * float(rank)) * pow_m, 0.9)
			for i in range(3):
				var mine_pos := pos + facing.orthogonal() * float(i - 1) * 42.0
				_plant_mine(mine_pos, 48.0 * area_bs, (14.0 + 5.0 * float(rank)) * pow_m, 1.05, "bomb_support")

	if has_support("auto_mine") and _auto_mine_cd <= 0.0:
		var rank2: int = support_rank("auto_mine")
		var pow2 := support_power("auto_mine") * 1.5
		var area_am := support_area_scale("auto_mine")
		if has_support_effect("auto_mine", "mine_nuke"):
			area_am *= 1.55
			pow2 *= 1.3
		_arm_support_cd("auto_mine", (3.6 - 0.3 * float(rank2)) * support_cd_scale("auto_mine"))
		_plant_mine(global_position, (110.0 + 3.0 * (rank2 - 1)) * area_am, (30.0 + 6.0 * float(rank2)) * pow2, 0.7, "auto_mine")
		if has_support_effect("auto_mine", "mine_trapnet"):
			for side in [-1, 1]:
				var trap_pos := global_position + facing.rotated(0.4 * side) * 100.0
				_plant_mine(trap_pos, 58.0 * area_am, (9.0 + 3.0 * float(rank2)) * pow2, 1.05, "auto_mine")
		if has_support_effect("auto_mine", "mine_twin"):
			_plant_mine(global_position + facing * 70.0, 40.0 * area_am, (12.0 + 4.0 * float(rank2)) * pow2, 1.15, "auto_mine")

	if has_support("mortar_support") and _mortar_cd <= 0.0:
		var rank_m: int = support_rank("mortar_support")
		var pow_m2 := support_power("mortar_support")
		var area_ms := support_area_scale("mortar_support")
		if has_support_effect("mortar_support", "mortar_siege"):
			area_ms *= 1.25
			pow_m2 *= 1.15
		_arm_support_cd("mortar_support", maxf(1.25, 2.35 - 0.16 * float(rank_m)) * support_cd_scale("mortar_support"))
		var shell_n := _mortar_shell_count()
		var points := _mortar_ring_points(shell_n)
		var shell_dmg := (13.5 + 4.5 * float(rank_m)) * pow_m2
		for i in points.size():
			var at: Vector2 = points[i]
			var delay_m := 0.48 + float(i) * 0.07
			var shell_r := (38.0 + 6.0 * rank_m) * area_ms
			if has_support_effect("mortar_support", "mortar_quake"):
				shell_r *= 1.28
			_call_mortar(at, shell_r, shell_dmg, delay_m, "mortar_support")
			if has_support_effect("mortar_support", "mortar_air"):
				_delayed_support_explode(at + Vector2(0, -40), 32.0 * area_ms, (10.0 + 3.0 * float(rank_m)) * pow_m2, DamageTypes.Type.EXPLOSION, delay_m * 0.55, "explosion", 0, "mortar_support")
			if has_support_effect("mortar_support", "mortar_cluster"):
				for k in 3:
					var frag := at + Vector2.RIGHT.rotated(float(k) * TAU / 3.0) * 28.0
					_delayed_support_explode(frag, 24.0 * area_ms, (8.0 + 2.0 * float(rank_m)) * pow_m2, DamageTypes.Type.EXPLOSION, delay_m + 0.35, "support_bomb", 0, "mortar_support")
		if has_support_effect("mortar_support", "mortar_line"):
			var foe := _nearest_enemy(380.0)
			if foe != null:
				for i in 2:
					_call_mortar(foe.global_position, 48.0 * area_ms, shell_dmg * 0.8, 1.1 + i * 0.16, "mortar_support")
		if has_awakened("awaken_ordnance_grid"):
			for i in 3:
				var extra := _clamp_point_to_room(global_position + Vector2.RIGHT.rotated(TAU * float(i) / 3.0) * 78.0, 48.0)
				_call_mortar(extra, 36.0 * area_ms, (12.0 + 4.0 * float(rank_m)) * pow_m2, 1.05 + float(i) * 0.08, "mortar_support")

	if has_support("sniper_support") and _sniper_support_cd <= 0.0:
		var rank3: int = support_rank("sniper_support")
		var pow3 := support_power("sniper_support")
		var area_ss := support_area_scale("sniper_support")
		var aim_mode := "near"
		if has_support_effect("sniper_support", "ss_focus"):
			aim_mode = "lowhp"
		if has_support_effect("sniper_support", "ss_far"):
			aim_mode = "far_lowhp" if aim_mode == "lowhp" else "far"
		var targets := _pick_snipe_targets(_sniper_mark_count(), aim_mode)
		if not targets.is_empty():
			_arm_support_cd("sniper_support", (3.1 - 0.3 * float(rank3)) * support_cd_scale("sniper_support"))
			var shot_col := Color(0.82, 0.9, 1.0)
			var splash_r := 22.0 + 160.0 * maxf(0.0, area_ss - 1.0)
			Sfx.play("support_laser", 1.05, -6.0, 70)
			var snipe_dmg := (32.0 + 10.0 * float(rank3)) * pow3
			var shot_i := 0
			for marked in targets:
				var e := marked as Node2D
				var delay_ss := 0.42 + float(shot_i) * 0.1
				Vfx.sniper_scope(e.global_position, shot_col, delay_ss, splash_r)
				if has_support_effect("sniper_support", "ss_trace"):
					Vfx.sky_beam(e.global_position + Vector2(0, -220.0), e.global_position, shot_col, delay_ss)
					_slow_in_radius(e.global_position, splash_r, 1.0, 0.5)
				var hit_damage := snipe_dmg * (1.0 if shot_i == 0 else 0.55)
				_delayed_snipe(e, hit_damage, delay_ss, area_ss)
				if has_support_effect("sniper_support", "ss_double"):
					_delayed_snipe(e, hit_damage * 0.7, delay_ss + 0.28, area_ss)
				if has_support_effect("sniper_support", "ss_ghost"):
					_delayed_snipe(e, hit_damage * 0.55, delay_ss + 0.4, area_ss)
				if shot_i == 0 and has_awakened("awaken_sky_execution"):
					_fire_orbit_laser_at(e.global_position, rank3)
				shot_i += 1

	if has_support("auto_turret") and _turret_cd <= 0.0:
		var rank_t := support_rank("auto_turret")
		_arm_support_cd("auto_turret", maxf(5.5, 10.0 - 0.8 * float(rank_t)) * support_cd_scale("auto_turret"))
		_deploy_turret(rank_t)

	if has_support("orbit_laser") and _orbit_cd <= 0.0:
		var rank_o := support_rank("orbit_laser")
		_arm_support_cd("orbit_laser", (4.4 - 0.35 * float(rank_o)) * support_cd_scale("orbit_laser"))
		_fire_orbit_laser(rank_o)

	if has_support("tesla_coil") and _tesla_cd <= 0.0:
		var rank_te := support_rank("tesla_coil")
		_arm_support_cd("tesla_coil", maxf(3.4, 6.2 - 0.4 * float(rank_te)) * support_cd_scale("tesla_coil"))
		_deploy_tesla(rank_te)

	_overwatch_cd = maxf(0.0, _overwatch_cd - delta)
	# 저격 쿨(0.15초)보다 큰 공격 쿨을 요구하면 장전 중에는 한 발도 안 나간다.
	if has_aug("sn_overwatch") and _overwatch_cd <= 0.0 and (reload_left > 0.0 or not _wants_fire()):
		var t := _strongest_enemy()
		if t != null:
			_overwatch_cd = 1.45
			var shot := float(_current_weapon().get("damage", 40.0)) * 0.9
			var shot_col: Color = DamageTypes.TYPE_COLORS[DamageTypes.Type.PIERCE]
			Vfx.sky_beam(global_position, t.global_position, shot_col, 0.12)
			_deal_to(t, shot, DamageTypes.Type.PIERCE, false, 18.0, "sniper")
			Sfx.play("shot_sniper", 0.85, -4.0, 70)
			# 최후 감시: 자동 저격이 폭발탄
			if has_awakened("awaken_final_watch"):
				_explode_at(t.global_position, 72.0, shot * 0.65, DamageTypes.Type.EXPLOSION, 28.0, false)


func _fire_orbit_laser(rank: int) -> void:
	var origin := global_position
	var dir := facing
	var pow_ol := support_power("orbit_laser")
	var area_ol := support_area_scale("orbit_laser")
	var step := 36.0 * area_ol
	var lance := has_support_effect("orbit_laser", "orbit_lance")
	var segments := 8 + rank + (3 if lance else 0)
	var end_pos := origin + dir * float(segments - 1) * step
	var col := DamageTypes.TYPE_COLORS[DamageTypes.Type.PIERCE]
	if has_support_effect("orbit_laser", "orbit_sun"):
		col = Color(1.0, 0.86, 0.32)
	elif has_support_effect("orbit_laser", "orbit_burn"):
		col = Color(1.0, 0.38, 0.12)
	Sfx.play("support_laser", 0.85, -5.0, 70)
	Vfx.sky_beam(origin, end_pos, col, 0.4)
	var seg_dmg := (37.0 + 11.0 * float(rank)) * pow_ol * (1.2 if lance else 1.0)
	var seg_r := 32.0 * area_ol
	if has_support_effect("orbit_laser", "orbit_back"):
		Vfx.sky_beam(origin, origin - dir * step * 4.0, col, 0.28)
		_laser_line(origin, -dir, 4, step, seg_r, seg_dmg, 5.0)
	if has_support_effect("orbit_laser", "orbit_halo"):
		var side := dir.orthogonal()
		for center in [origin, origin + dir * step * 3.0]:
			Vfx.sky_beam(center - side * step * 3.0, center + side * step * 3.0, col, 0.24)
			_laser_line(center - side * step * 3.0, side, 7, step, seg_r, seg_dmg * 0.65, 4.0)
	if has_support_effect("orbit_laser", "orbit_sweep"):
		var sweep := dir.rotated(0.55)
		Vfx.sky_beam(origin, origin + sweep * step * float(5 + rank), col, 0.28)
		_laser_line(origin, sweep, 5 + rank, step, seg_r, seg_dmg, 5.0)
	if has_support_effect("orbit_laser", "orbit_split"):
		var split_dir := dir.rotated(0.4)
		Vfx.sky_beam(origin, origin + split_dir * step * float(5 + rank), col, 0.28)
		_laser_line(origin, split_dir, 5 + rank, step, seg_r, seg_dmg, 5.0)
	var burn := has_support_effect("orbit_laser", "orbit_burn")
	var sun := has_support_effect("orbit_laser", "orbit_sun")
	var pulse := has_support_effect("orbit_laser", "orbit_pulse")
	for i in segments:
		var pos := origin + dir * float(i) * step
		_laser_aoe_at(pos, seg_r, seg_dmg, 5.0)
		if burn and i % 2 == 0:
			Vfx.fire_patch(pos, seg_r, Color.ORANGE_RED, 0.65)
			_delayed_explode(pos, seg_r, seg_dmg * 0.45, DamageTypes.Type.EXPLOSION, 0.35, "orbit_laser")
		if sun and i % 2 == 1:
			Vfx.fire_patch(pos, seg_r * 1.25, col, 0.55)
			_delayed_explode(pos, seg_r * 1.25, seg_dmg * 0.55, DamageTypes.Type.EXPLOSION, 0.2, "orbit_laser")
		if pulse and i % 3 == 1:
			Vfx.ring(pos, col, seg_r * 1.65, 0.32)
			_delayed_explode(pos, seg_r * 1.65, seg_dmg * 0.6, DamageTypes.Type.PIERCE, 0.3, "orbit_laser")
		await get_tree().create_timer(0.05).timeout
	if has_support_effect("orbit_laser", "orbit_sun"):
		Vfx.ring(end_pos, col, 56.0 * area_ol, 0.35)
		Vfx.fire_patch(end_pos, 48.0 * area_ol, col, 0.7)
		_explode_at(end_pos, 56.0 * area_ol, (16.0 + 5.0 * float(rank)) * pow_ol, DamageTypes.Type.PIERCE, 18.0, false, "orbit_laser")
	if has_support_effect("orbit_laser", "orbit_burn"):
		Vfx.fire_patch(end_pos, 46.0 * area_ol, col, 1.05)
		_explode_at(end_pos, 46.0 * area_ol, (12.0 + 4.0 * float(rank)) * pow_ol, DamageTypes.Type.EXPLOSION, 12.0, false, "orbit_laser")
	if lance:
		_laser_aoe_at(end_pos, 20.0 * area_ol, (14.0 + 4.0 * float(rank)) * pow_ol, 16.0)
		Vfx.burst(end_pos, col, 8, 80.0, 0.16)
	if pulse:
		Vfx.ring(end_pos, col, 48.0 * area_ol, 0.28)
		_delayed_explode(end_pos, 36.0 * area_ol, (10.0 + 3.0 * float(rank)) * pow_ol, DamageTypes.Type.PIERCE, 0.12, "orbit_laser")


func _fire_orbit_laser_at(target: Vector2, rank: int) -> void:
	var origin := target + Vector2(0, -220)
	var pow_ol := support_power("orbit_laser")
	var area_ol := support_area_scale("orbit_laser")
	var col := DamageTypes.TYPE_COLORS[DamageTypes.Type.PIERCE]
	Sfx.play("support_laser", 1.1, -3.0, 50)
	Vfx.sky_beam(origin, target, col, 0.45)
	for i in range(6 + rank):
		var t := float(i) / float(maxi(1, 5 + rank))
		var pos := origin.lerp(target, t)
		_laser_aoe_at(pos, 26.0 * area_ol, (10.0 + 3.0 * float(rank)) * pow_ol, 6.0)
		await get_tree().create_timer(0.04).timeout
	_laser_aoe_at(target, 48.0 * area_ol, (18.0 + 5.0 * float(rank)) * pow_ol, 18.0)


func _laser_line(origin: Vector2, dir: Vector2, steps: int, step: float, radius: float, dmg: float, knock: float) -> void:
	var aim := dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	for i in steps:
		_laser_aoe_at(origin + aim * float(i) * step, radius, dmg, knock)


func _laser_aoe_at(pos: Vector2, radius: float, dmg: float, knock: float) -> void:
	var col := DamageTypes.TYPE_COLORS[DamageTypes.Type.PIERCE]
	if has_support_effect("orbit_laser", "orbit_sun"):
		col = Color(1.0, 0.86, 0.32)
	elif has_support_effect("orbit_laser", "orbit_burn"):
		col = Color(1.0, 0.38, 0.12)
	Vfx.laser_blast(pos, col, radius)
	if has_support_effect("orbit_laser", "orbit_linger"):
		Vfx.fire_patch(pos, radius * 0.65, col, 0.4)
		_delayed_explode(pos, radius * 0.65, dmg * 0.35, DamageTypes.Type.PIERCE, 0.18, "orbit_laser")
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		if e.global_position.distance_squared_to(pos) > radius*radius:
			continue
		_deal_weapon_hit(e, dmg, DamageTypes.Type.PIERCE, false, knock, {"no_proc": true, "id": "orbit_laser"})


func _isolated_emp_target(radius: float) -> Node2D:
	var target: Node2D
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy.hp <= 0 or enemy.ward or global_position.distance_squared_to(enemy.global_position) > radius * radius:
			continue
		if target != null:
			return null
		target = enemy
	return target


func _emp_radius(area: float) -> float:
	var bonus := 0.0
	if has_support_effect("emp_shockwave", "emp_blackout"):
		bonus += 0.35
	if has_support_effect("emp_shockwave", "emp_nova"):
		bonus += 0.35
	return 116.0 * area * (1.0 + bonus)


func _try_consume_er_at(pos: Vector2) -> void:
	if not _er_armed:
		return
	_er_armed = false
	if not has_support("explosive_rounds"):
		return
	var er_rank := support_rank("explosive_rounds")
	var pow_er := support_power("explosive_rounds")
	var area_er := support_area_scale("explosive_rounds")
	if has_support_effect("explosive_rounds", "er_big"):
		area_er *= 1.5
	var knock := 55.0 if has_support_effect("explosive_rounds", "er_knock") else 30.0
	var radius := 62.0 * area_er
	var dmg := (24.0 + 7.0 * float(er_rank)) * pow_er * _shot_interval_overflow_mul("explosive_rounds")
	_explode_at(pos, radius, dmg, DamageTypes.Type.EXPLOSION, knock, false, "explosive_rounds")
	if has_support_effect("explosive_rounds", "er_big"):
		Vfx.fire_patch(pos, radius, Color(1.0, 0.45, 0.12), 0.7)
		Vfx.ring(pos, Color(1, 0.35, 0.08, 0.8), radius * 1.2, 0.28)
	Sfx.play("support_bomb", 1.15, -5.0, 50)
	if has_support_effect("explosive_rounds", "er_double"):
		_delayed_explode(pos, radius * 0.75, dmg * 0.55, DamageTypes.Type.EXPLOSION, 0.14, "explosive_rounds")
	if has_support_effect("explosive_rounds", "er_trail"):
		Vfx.fire_patch(pos, radius * 0.75, Color(1.0, 0.4, 0.1), 0.95)
		_delayed_explode(pos, radius * 0.55, dmg * 0.35, DamageTypes.Type.EXPLOSION, 0.32, "explosive_rounds")
	if has_support_effect("explosive_rounds", "er_heat"):
		_burn_zone(pos, radius * 0.7, dmg * 0.24, DamageTypes.Type.EXPLOSION, "explosive_rounds")
	if has_support_effect("explosive_rounds", "er_spread"):
		_delayed_explode(pos + facing * 52.0, radius * 0.55, dmg * 0.45, DamageTypes.Type.EXPLOSION, 0.16, "explosive_rounds")
	if has_support_effect("explosive_rounds", "er_storm"):
		for i in range(3):
			var flame_at := pos + Vector2.RIGHT.rotated(TAU * float(i) / 3.0) * 40.0
			Vfx.fire_patch(flame_at, 30.0, Color(1.0, 0.34, 0.08), 0.9)
			_delayed_explode(flame_at, 28.0, dmg * 0.4, DamageTypes.Type.EXPLOSION, 0.18 + float(i) * 0.06, "explosive_rounds")
	if has_support_effect("explosive_rounds", "er_core"):
		_explode_at(pos, radius * 0.65, dmg * 0.4, DamageTypes.Type.ELECTRIC, 8.0, false, "explosive_rounds")
		Vfx.ring(pos, DamageTypes.TYPE_COLORS[DamageTypes.Type.ELECTRIC], radius * 0.8, 0.2)
	if has_support_effect("explosive_rounds", "er_bounce"):
		var bounce_to: Node2D = null
		var best_d := 170.0 * 170.0
		for body in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(body):
				continue
			var e := body as Node2D
			var d := e.global_position.distance_squared_to(pos)
			if d < 36.0 or d > best_d:
				continue
			best_d = d
			bounce_to = e
		if bounce_to != null:
			_delayed_explode(bounce_to.global_position, radius * 0.7, dmg * 0.6, DamageTypes.Type.EXPLOSION, 0.12, "explosive_rounds")
	if has_awakened("awaken_ordnance_grid"):
		_call_mortar(pos + facing * 40.0, 48.0 * area_er, (14.0 + 4.0 * float(er_rank)) * pow_er, 0.7, "explosive_rounds")


func _call_air_strike(pos: Vector2, radius: float, dmg: float, delay: float) -> void:
	Vfx.air_strike_mark(pos, delay, radius * 0.72)
	Sfx.play("support_bomb", 0.9, -8.0, 40)
	_delayed_support_explode(pos, radius, dmg, DamageTypes.Type.EXPLOSION, delay, "support_bomb", 0, "bomb_support")


func _plant_mine(pos: Vector2, radius: float, dmg: float, delay: float, source: String = "") -> void:
	var at := pos
	if has_support_effect("auto_mine", "mine_hop"):
		var hop := _nearest_enemy(170.0)
		if hop != null:
			var hop_to := hop.global_position - at
			if hop_to.length() > 96.0:
				hop_to = hop_to.normalized() * 96.0
			at += hop_to
	if has_support_effect("auto_mine", "mine_smoke"):
		_slow_in_radius(at, radius, 1.25, 0.55)
	Vfx.mine_marker(at, delay, radius * 0.4)
	Sfx.play("support_deploy", 1.05, -8.0, 50)
	_delayed_support_explode(at, radius, dmg, DamageTypes.Type.EXPLOSION, delay, "support_mine", 0, source)


func _support_fill_count(support_id: String) -> int:
	var st := _ensure_support_meta(support_id)
	var stats: Array = st.get("stat_picks", [])
	var taken := 0
	if bool(st.get("trait_taken", false)):
		taken = 1
	return int(st.get("completed", 0)) * (1 + AugmentCatalog.META_STAT_SLOTS) + taken + stats.size()


func _mortar_shell_count() -> int:
	return AugmentCatalog.mortar_shell_count(maxi(1, _support_fill_count("mortar_support")))


func _mortar_ring_points(count: int) -> Array:
	var n := clampi(count, 3, 8)
	var near_r := 128.0
	var far_r := 210.0
	if has_support_effect("mortar_support", "mortar_salvo"):
		n += 2
		far_r *= 1.15
	if has_support_effect("mortar_support", "mortar_line"):
		far_r *= 1.35
	var spin := randf() * TAU
	var enemies := get_tree().get_nodes_in_group("enemies")
	var reach := 84.0 + 14.0 * (support_rank("mortar_support") - 1)
	# 발수가 적은 초반에도 첫 포탄은 근처 적을 겨냥한다. 나머지는 원형 산포를 유지한다.
	var first := _nearest_enemy(far_r)
	var points: Array = []
	for i in n:
		if i == 0 and first != null:
			points.append(_clamp_point_to_room(first.global_position, 52.0))
			continue
		var dist := near_r if i % 2 == 0 else far_r
		var pos := global_position + Vector2.RIGHT.rotated(spin + TAU * float(i) / float(n)) * dist
		# 원형 산포는 유지하고 탄착점 가까이에 있는 적에게만 조준을 보정한다.
		var best := reach * reach
		var aim := pos
		for enemy in enemies:
			var distance := pos.distance_squared_to(enemy.global_position)
			if distance < best:
				best = distance
				aim = enemy.global_position
		points.append(_clamp_point_to_room(pos.move_toward(aim, reach - 30.0), 52.0))
	if has_support_effect("mortar_support", "mortar_apex"):
		var foe := _nearest_enemy(340.0)
		if foe != null and (Game.boss_phase or _on_current_screen(foe.global_position)):
			points.append(_clamp_point_to_room(foe.global_position, 36.0))
	return points


func _apply_opening_buff() -> void:
	if not has_aug("ar_opening"):
		return
	buff_as_left = maxf(buff_as_left, 2.0)
	buff_ms_left = maxf(buff_ms_left, 2.0)
	attack_speed_mul = maxf(attack_speed_mul, 1.3)
	move_speed_mul = maxf(move_speed_mul, 1.25)


func _call_mortar(pos: Vector2, radius: float, dmg: float, delay: float, source: String = "") -> void:
	Vfx.launch_mortar_shell(global_position + Vector2(0, -20), pos, delay)
	Vfx.telegraph_strike(pos, Color(0.95, 0.62, 0.22), delay, radius * 0.7)
	_delayed_support_explode(pos, radius, dmg, DamageTypes.Type.EXPLOSION, delay, "support_mortar", 0, source)


func _support_flavor_fx(pos: Vector2, radius: float, source: String, sfx_key: String) -> void:
	var fire := Color(1.0, 0.38, 0.1)
	var elec := DamageTypes.TYPE_COLORS[DamageTypes.Type.ELECTRIC]
	if source == "bomb_support" and sfx_key == "support_bomb" and has_support_effect("bomb_support", "bomb_napalm"):
		Vfx.fire_patch(pos, radius * 0.9, fire, 1.15)
	if source == "bomb_support" and sfx_key == "support_bomb" and has_support_effect("bomb_support", "bomb_doom"):
		Vfx.ring(pos, Color(1, 0.18, 0.08, 0.9), radius * 1.4, 0.4)
		Vfx.fire_patch(pos, radius, Color(1, 0.45, 0.12), 0.75)
	if sfx_key == "support_mine" and has_support_effect("auto_mine", "mine_nuke"):
		Vfx.fire_patch(pos, radius, Color(1, 0.62, 0.16), 1.3)
		Vfx.ring(pos, Color(1, 0.78, 0.28, 0.85), radius * 1.25, 0.4)
	if sfx_key == "support_mine" and has_support_effect("auto_mine", "mine_pull"):
		Vfx.ring(pos, Color(1, 0.7, 0.25, 0.75), radius * 1.35, 0.28)
	if source == "mortar_support" and sfx_key == "support_mortar" and has_support_effect("mortar_support", "mortar_quake"):
		Vfx.ring(pos, Color(0.9, 0.52, 0.16, 0.9), radius * 1.75, 0.36)
	if source == "tesla_coil" and sfx_key == "electric" and has_support_effect("tesla_coil", "tesla_field"):
		Vfx.fire_patch(pos, radius * 0.85, elec, 0.55)
	if sfx_key == "emp_after":
		Vfx.ring(pos, elec, radius * 1.35, 0.32)


func _delayed_support_explode(pos: Vector2, radius: float, dmg: float, dtype: int, delay: float, sfx_key: String, depth: int = 0, source: String = "") -> void:
	await get_tree().create_timer(delay, false).timeout
	var knock := 35.0
	if sfx_key == "support_mine" and has_support_effect("auto_mine", "mine_pull"):
		knock = 8.0
		for body in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(body):
				continue
			var e := body as Node2D
			if e.global_position.distance_to(pos) <= radius * 1.4:
				e.global_position = e.global_position.lerp(pos, 0.35)
	if source == "bomb_support" and sfx_key == "support_bomb" and has_support_effect("bomb_support", "bomb_shock"):
		knock = 95.0
	if source == "mortar_support" and sfx_key == "support_mortar" and has_support_effect("mortar_support", "mortar_heavy"):
		knock = 85.0
		dmg *= 1.25
	elif source == "mortar_support" and sfx_key == "support_mortar" and has_support_effect("mortar_support", "mortar_quake"):
		knock = 70.0
	_explode_at(pos, radius, dmg, dtype, knock, dtype == DamageTypes.Type.ELECTRIC, source)
	Vfx.explosion(pos, DamageTypes.TYPE_COLORS[dtype], radius * 1.25)
	_support_flavor_fx(pos, radius, source, sfx_key)
	var played := sfx_key
	if played == "emp_after" or played == "support_mortar":
		played = "electric" if played == "emp_after" else "support_mortar"
	var shot_db := -3.0
	var shot_gap := 30
	if played == "support_mortar":
		shot_db = -12.0
		shot_gap = 40
	Sfx.play(played, 0.96 if played == "support_mortar" else 1.05, shot_db, shot_gap)
	if depth == 0 and sfx_key == "support_mine":
		if has_support_effect("auto_mine", "mine_chain"):
			_delayed_support_explode(pos + Vector2(28, -10), radius * 0.65, dmg * 0.55, dtype, 0.18, "explosion", 1, source)
		if has_support_effect("auto_mine", "mine_cluster"):
			for i in range(3):
				var p2 := pos + Vector2.RIGHT.rotated(TAU * float(i) / 3.0) * (radius * 0.45)
				_delayed_support_explode(p2, radius * 0.4, dmg * 0.35, dtype, 0.12 + float(i) * 0.05, "explosion", 1, source)
	if depth == 0 and sfx_key == "support_mine" and has_support_effect("auto_mine", "mine_flash"):
		_slow_in_radius(pos, radius, 1.5, 0.45)
		Vfx.ring(pos, Color.GOLD, radius * 1.3, 0.35)
		_delayed_support_explode(pos, radius * 1.3, dmg * 0.35, dtype, 0.24, "explosion", 1, source)
	if source == "mortar_support" and sfx_key == "support_mortar" and has_support_effect("mortar_support", "mortar_smoke"):
		_slow_in_radius(pos, radius * 1.15, 1.4, 0.5)


# 교체 후에도 원래 무기의 화염 피해를 1초 동안 3회 적용한다.
func _burn_zone(pos: Vector2, radius: float, damage: float, dtype: int, source: String) -> void:
	Vfx.fire_patch(pos, radius, Color("ff8339"), 1.0)
	for tick in 3:
		if tick:
			await get_tree().create_timer(0.45, false).timeout
		if not is_inside_tree() or not Game.running:
			return
		_explode_at(pos, radius, damage, dtype, 2.0, false, source)


func _delayed_explode(pos: Vector2, radius: float, dmg: float, dtype: int, delay: float, source: String = "") -> void:
	await get_tree().create_timer(delay, false).timeout
	_explode_at(pos, radius, dmg, dtype, 35.0, false, source)
	if source == "emp_launcher":
		Sfx.play("emp_blast", 1.05, -7.0, 110)
	else:
		Sfx.play("electric" if dtype == DamageTypes.Type.ELECTRIC else "explosion", 1.05, -7.0, 110)


func _sniper_mark_count() -> int:
	var n := 1
	for tid in passive_augments.keys():
		var def := AugmentCatalog.get_by_id(str(tid))
		if str(def.get("support", "")) == "sniper_support":
			n += 1
	# ponytail: 저격 메타 1장당 대상 +1. 상한 6, 더 늘리려면 이 숫자만 올린다.
	return mini(6, n)


func _point_on_screen(world_pos: Vector2) -> bool:
	var rect := get_viewport().get_visible_rect().grow(24.0)
	return rect.has_point(get_viewport().get_canvas_transform() * world_pos)


func _pick_snipe_targets(count: int, mode: String) -> Array:
	var picked: Array = []
	for _n in maxi(1, count):
		var best: Node2D = null
		var best_score := 999999.0
		for body in get_tree().get_nodes_in_group("enemies"):
			if not is_instance_valid(body) or picked.has(body):
				continue
			var e := body as Node2D
			if not _point_on_screen(e.global_position):
				continue
			var dist := global_position.distance_to(e.global_position)
			var score := dist
			if mode == "far":
				score = -dist
			elif mode in ["lowhp", "far_lowhp"]:
				var ratio := 1.0
				if "hp" in e and "max_hp" in e:
					ratio = float(e.hp) / maxf(1.0, float(e.max_hp))
				score = ratio * 800.0 + dist * (-1.0 if mode == "far_lowhp" else 0.02)
			if score < best_score:
				best_score = score
				best = e
		if best == null:
			break
		picked.append(best)
	return picked


func _delayed_snipe(enemy: Node2D, dmg: float, delay: float, area_scale: float = 1.0) -> void:
	await get_tree().create_timer(delay, false).timeout
	if is_instance_valid(enemy):
		var shot_col := Color(0.82, 0.9, 1.0)
		var shot_dir := enemy.global_position - global_position
		if shot_dir.length_squared() < 0.0001:
			shot_dir = Vector2.DOWN
		shot_dir = shot_dir.normalized()
		var aim_from := enemy.global_position + Vector2(0, -220.0)
		Vfx.sky_beam(aim_from, enemy.global_position, shot_col, 0.12)
		Vfx.scope_shatter(enemy.global_position, shot_col)
		Vfx.burst(enemy.global_position, Color(1, 1, 1, 0.95).lerp(shot_col, 0.35), 8, 70.0, 0.16)
		if has_support_effect("sniper_support", "ss_mark"):
			dmg *= 1.35
			if enemy.has_method("show_mark"):
				enemy.show_mark("pierce", 4.0)
		if has_support_effect("sniper_support", "ss_rail"):
			dmg *= 1.35
			Vfx.sky_beam(enemy.global_position - shot_dir * 80.0, enemy.global_position + shot_dir * 240.0, shot_col, 0.22)
			for rail_body in get_tree().get_nodes_in_group("enemies"):
				if rail_body == enemy or not is_instance_valid(rail_body):
					continue
				var rail_e := rail_body as Node2D
				var rail_rel := rail_e.global_position - enemy.global_position
				var rail_along := rail_rel.dot(shot_dir)
				if rail_along < -70.0 or rail_along > 240.0:
					continue
				if (rail_rel - shot_dir * rail_along).length() > 22.0:
					continue
				_deal_weapon_hit(rail_e, dmg * 0.45, DamageTypes.Type.PIERCE, false, 10.0, {"no_proc": true, "no_curve": true, "id": "sniper_support"})
		if has_support_effect("sniper_support", "ss_execute") and "hp" in enemy and "max_hp" in enemy:
			if float(enemy.hp) / maxf(1.0, float(enemy.max_hp)) <= 0.35:
				dmg *= 1.5
				Vfx.burst(enemy.global_position, Color(1.0, 0.22, 0.16), 12, 100.0, 0.22)
		_deal_to(enemy, dmg, DamageTypes.Type.PIERCE, false, 15.0, "sniper_support")
		var splash_r := 22.0 + 160.0 * maxf(0.0, area_scale - 1.0)
		if area_scale > 1.001:
			for body in get_tree().get_nodes_in_group("enemies"):
				if body == enemy or not is_instance_valid(body):
					continue
				var near := body as Node2D
				if near.global_position.distance_to(enemy.global_position) > splash_r:
					continue
				_deal_to(near, dmg * 0.45, DamageTypes.Type.PIERCE, false, 8.0, "sniper_support")
		if has_support_effect("sniper_support", "ss_pierce"):
			var pdir := shot_dir
			var span := 140.0 * area_scale
			Vfx.sky_beam(enemy.global_position - pdir * 16.0, enemy.global_position + pdir * span, shot_col, 0.16)
			for body in get_tree().get_nodes_in_group("enemies"):
				if body == enemy or not is_instance_valid(body):
					continue
				var pe := body as Node2D
				var rel := pe.global_position - enemy.global_position
				var along := rel.dot(pdir)
				if along < 12.0 or along > span:
					continue
				if absf(rel.angle_to(pdir)) > 0.4:
					continue
				_deal_to(pe, dmg * 0.55, DamageTypes.Type.PIERCE, false, 10.0, "sniper_support")
		Sfx.play("shot_sniper", 1.1, -2.0, 40)
		Vfx.burst(enemy.global_position, shot_col, 8, 90.0, 0.22)
		Vfx.ring(enemy.global_position, shot_col, splash_r, 0.15)


func _ghost_echo(body: Node, amount: float, dtype: int) -> void:
	# 이미 계산된 피해의 잔상이다. 처형/궤도/레일을 다시 타면 두 번 곱해진다.
	if not is_instance_valid(body) or not body.is_in_group("enemies") or not body.has_method("take_damage"):
		return
	if "hp" in body and float(body.hp) <= 0.0:
		return
	Vfx.burst((body as Node2D).global_position, Color(0.72, 0.86, 1.0), 5, 48.0, 0.12)
	DmgNumbers.pending_crit = false
	body.take_damage(amount, global_position, dtype, false, 0.0, "sniper")


func _sniper_rail(hit: Node2D, dmg: float, dtype: int) -> void:
	if hit == null or not is_instance_valid(hit):
		return
	var dest := hit.global_position
	var col: Color = DamageTypes.TYPE_COLORS[dtype]
	Vfx.sky_beam(global_position, dest, col, 0.16)
	var dir := dest - global_position
	var span := dir.length()
	if span < 8.0:
		return
	dir /= span
	for body in get_tree().get_nodes_in_group("enemies"):
		if body == hit or not is_instance_valid(body):
			continue
		var e := body as Node2D
		var rel := e.global_position - global_position
		var along := rel.dot(dir)
		if along < 16.0 or along > span + 36.0:
			continue
		if (rel - dir * along).length() > 28.0:
			continue
		_deal_weapon_hit(e, dmg, dtype, false, 14.0, {"no_proc": true, "no_curve": true})


func _explode_at(pos: Vector2, radius: float, dmg: float, dtype: int, knock: float, is_emp: bool, source: String = "", options: Dictionary = {}) -> void:
	Vfx.explosion(pos, DamageTypes.TYPE_COLORS[dtype], radius)
	var hit_once = options.get("hit_once")
	var hit := {"no_proc": true, "id": source, "grenade_chain": options.get("grenade_chain", false)}
	if options.has("link_shot"):
		hit.link_shot = options.link_shot
		if options.link_shot.has("crit_bonus"):
			hit.crit_bonus = options.link_shot.crit_bonus
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body):
			continue
		var e := body as Node2D
		if e.global_position.distance_squared_to(pos) > radius*radius:
			continue
		if hit_once != null:
			if hit_once.has(e):
				continue
			hit_once[e] = true
		_deal_weapon_hit(e, dmg, dtype, is_emp, knock, hit)
	for prop in get_tree().get_nodes_in_group("world_props"):
		if not is_instance_valid(prop):
			continue
		var p := prop as Node2D
		if _prop_anchor(p).distance_to(pos) > radius + 16.0:
			continue
		_deal_weapon_hit(p, dmg, dtype, is_emp, 0.0, {"no_proc": true})


func _deal_to(body: Node, amount: float, dtype: int, is_emp: bool, knock: float, source: String = "") -> void:
	_deal_weapon_hit(body, amount, dtype, is_emp, knock, {"id": source})


func _damage_props_in_wedge(dir: Vector2, reach: float, spread: float, damage: float, dtype: int) -> void:
	for body in get_tree().get_nodes_in_group("world_props"):
		if not is_instance_valid(body):
			continue
		var p := body as Node2D
		var to := _prop_anchor(p) - global_position
		var dist := to.length()
		if dist > reach or dist < 0.001:
			continue
		if absf(dir.angle_to(to / dist)) > spread:
			continue
		_deal_weapon_hit(p, damage, dtype, false, 0.0, {"no_proc": true})


func _deal_weapon_hit(body: Node, amount: float, dtype: int, is_emp: bool, knock: float, weapon: Dictionary, bolt: Area2D = null) -> float:
	if not body.has_method("take_damage") or not Game.running or (body.is_in_group("enemies") and (body.ward or body.hp <= 0)):
		return 0.0
	# get() 이 없으면 null 이다. bool(null) 은 런타임 에러라 적 피해도 같이 죽는다.
	if body.get("indestructible") == true:
		return 0.0
	var no_proc := bool(weapon.get("no_proc", false))
	var dmg := amount
	var crit_chance := float(weapon.get("crit_chance", 0.05)) if not weapon.is_empty() else 0.05
	# 지원 공격은 주무기 특성을 상속하지 않는다. 교체 전 탄환에는 발사 당시의 특성을 쓴다.
	var source_id := str(weapon.get("id", weapon_id))
	var primary_hit := source_id == weapon_id
	var traits: Dictionary = weapon.get("traits", augments if primary_hit else {})
	if traits.has("ar_ak") and not no_proc and body.is_in_group("enemies"):
		# 관통탄이 다음 적을 통과해도 앞 대상에 누적된 3점사 횟수를 지우지 않는다.
		var ak_id := body.get_instance_id()
		_drill_hits[ak_id] = int(_drill_hits.get(ak_id, 0)) + 1
	if has_aug("ar_mp5") and primary_hit and not no_proc:
		dmg *= 1.0 + 0.02 * float(precision_stacks)
	if primary_hit and not no_proc and has_aug("ar_momentum"):
		dmg *= 1.0 + 0.01 * float(momentum_stacks)
	if has_aug("pp_focus_fire") and not no_proc and primary_hit:
		var eid := body.get_instance_id()
		if eid == focus_target_id:
			focus_stacks = mini(8, focus_stacks + 1)
		else:
			focus_target_id = eid
			focus_stacks = 1
		dmg *= 1.0 + 0.08 * float(focus_stacks)
	if has_aug("ft_melt") and primary_hit and not no_proc:
		var mid := body.get_instance_id()
		melt_stacks[mid] = mini(8, int(melt_stacks.get(mid, 0)) + 1)
		dmg *= 1.0 + 0.08 * float(melt_stacks[mid])
	if traits.has("sg_riot") and not no_proc and global_position.distance_to((body as Node2D).global_position) < 110.0:
		dmg *= 1.25
	if traits.has("sn_pierce_all") and not no_proc and body.is_in_group("enemies") and not bool(weapon.get("no_curve", false)):
		var curve := AugmentCatalog.sniper_pierce_curve(global_position.distance_to((body as Node2D).global_position))
		dmg *= curve.x
		crit_chance += curve.y
	var shot: Dictionary = weapon.get("link_shot",{})
	var direct: bool = not shot.is_empty() and body.is_in_group("enemies") and (bolt == null or bolt.get_meta("split_depth",0)==0)
	if direct:
		synergy.landed(shot)
		dmg *= shot.rate
		if shot.crit:
			crit_chance = 1.0
	var is_crit := bool(weapon.get("forced_crit",false)) or bool(weapon.get("last_round",false)) or randf() < crit_chance
	if is_crit:
		dmg *= 1.75 + float(weapon.get("crit_bonus", _stat_bonus("stat_crit_dmg") if primary_hit else 0.0)) * 5.0
	var link_damage := dmg
	var drill: bool = not no_proc and traits.has("ar_ak") and _drill_hits.get(body.get_instance_id(), 0) >= 3
	if drill:
		# 세 번째 명중은 직격과 폭발을 나눠, 관통한 적이 모여도 광역 피해가 폭증하지 않게 한다.
		dmg += link_damage * 0.75
		_drill_hits.erase(body.get_instance_id())
	if traits.has("sn_execute") and not no_proc and "hp" in body and "max_hp" in body:
		if float(body.hp) / maxf(1.0, float(body.max_hp)) <= 0.40:
			dmg *= 4.0
	if not no_proc and traits.has("sg_frag") and body.has_method("apply_vuln"):
		body.apply_vuln(3.0)
	elif not no_proc and traits.has("sg_frag") and "vuln_left" in body:
		body.vuln_left = 3.0

	var before_hp := float(body.hp) if "hp" in body else 0.0
	DmgNumbers.pending_crit = is_crit
	if body.is_in_group("enemies"):
		var impact: Vector2 = body.global_position
		body.take_damage(dmg, global_position, dtype, is_emp, knock, str(weapon.get("id", weapon_id)))
		if direct and is_instance_valid(body):
			synergy.resolve(shot,body,before_hp,impact)
	elif body.is_in_group("world_props"):
		body.take_damage(dmg, global_position, dtype, is_emp, knock)
	Sfx.play("hit", randf_range(0.95, 1.1), -8.0)

	if not no_proc:
		if traits.has("pp_dual") or traits.has("sg_explosive"):
			_explode_at((body as Node2D).global_position, 28.0, dmg * 0.35, dtype, 12.0, false, source_id)
		if traits.has("pp_incendiary"):
			_explode_at((body as Node2D).global_position, 36.0, dmg * 0.35, DamageTypes.Type.EXPLOSION, 12.0, false, source_id)
		if bool(weapon.get("last_round", false)) and (is_crit or has_awakened("awaken_deadeye_rite")):
			var last_pos := (body as Node2D).global_position
			var last_rad := 64.0 if has_awakened("awaken_deadeye_rite") else 48.0
			var last_mul := 1.55 if has_awakened("awaken_deadeye_rite") else 1.2
			_explode_at(last_pos, last_rad, dmg * last_mul, dtype, 25.0, false, source_id)
			if has_awakened("awaken_deadeye_rite"):
				_delayed_explode(last_pos, last_rad * 0.75, dmg * 0.55, DamageTypes.Type.EXPLOSION, 0.35)
		if weapon.get("dragon", false):
			_explode_at((body as Node2D).global_position, 55.0, dmg * 1.4, DamageTypes.Type.EXPLOSION, 30.0, false, source_id)
		if traits.has("sn_shockwave"):
			_explode_at((body as Node2D).global_position, 110.0, dmg * 0.4, dtype, 62.0, false, source_id)
		if traits.has("sn_rail"):
			_sniper_rail(body as Node2D, dmg * 0.75, dtype)
		if traits.has("sn_ghost") and body.is_in_group("enemies"):
			call_deferred("_ghost_echo", body, dmg * 0.6, dtype)
		if weapon.get("overheated", false):
			_explode_at((body as Node2D).global_position, 20.0, dmg * 0.2, DamageTypes.Type.EXPLOSION, 5.0, false, source_id)
		if drill:
			_explode_at((body as Node2D).global_position, 50.0, link_damage * 0.2, DamageTypes.Type.EXPLOSION, 30.0, false, source_id)
	if not no_proc and traits.has("sg_lifesteal") and body.is_in_group("enemies") and not body.ward:
		heal(minf(before_hp,dmg) * 0.01)

	var after_hp := float(body.hp) if is_instance_valid(body) and "hp" in body else 0.0
	var killed := before_hp > 0.0 and after_hp <= 0.0
	if killed and is_instance_valid(body) and body.is_in_group("enemies"):
		_drill_hits.erase(body.get_instance_id())
		melt_stacks.erase(body.get_instance_id())
		if not no_proc and traits.has("ar_mp5"):
			if primary_hit:
				precision_stacks = mini(50, precision_stacks + 1)
			elif weapon_bags.has(source_id):
				var gun: Dictionary = weapon_bags[source_id]
				gun.precision_stacks = mini(50, int(gun.get("precision_stacks",0)) + 1)
		if (not no_proc and traits.has("ft_chain")) or weapon.get("grenade_chain", false):
			var pos := (body as Node2D).global_position
			# Only the original blast can trigger a chain. Secondary kills stop here.
			_explode_at(pos, 55.0, dmg * 0.8, DamageTypes.Type.EXPLOSION, 25.0, false, str(weapon.get("id", weapon_id)))
		if source_id == "emp_launcher" and _has_weapon_aug("em_feedback"):
			if not primary_hit:
				var bag := _ensure_weapon_bag(source_id)
				if bag.reload_left > 0.0:
					bag.reload_left = maxf(0, bag.reload_left - 0.5)
					if bag.reload_left <= 0.0:
						bag.ammo_left = -1
				elif bag.ammo_left >= 0:
					bag.ammo_left = mini(int(bag.get("capacity", 5)), bag.ammo_left + 1)
				return dmg
			if reload_left > 0.0:
				_advance_reload(0.5)
			else:
				ammo_left = mini(int(_current_weapon().ammo), ammo_left + 1)
	return dmg


func add_xp(amount: int = 1) -> void:
	_absorb_xp(float(amount))


func add_xp_scaled(amount: int) -> void:
	_absorb_xp(float(maxi(0, amount)) * Loadout.xp_mul * Game.progression_rate())


func _level_heal() -> float:
	return 6.0 if Loadout.ascended(4) else 8.0


func _absorb_xp(gain: float) -> void:
	gain += _xp_fraction
	var whole := int(floor(gain))
	_xp_fraction = gain - float(whole)
	if whole <= 0:
		return
	xp += whole
	if xp >= xp_to_next:
		Sfx.play("level_up", 1.0, -2.5, 420)
	while xp >= xp_to_next:
		xp -= xp_to_next
		level += 1
		xp_to_next = WorldWrap.xp_required(level, Loadout.is_normal_run())
		leveled_up.emit(level)
		_pending_levels.append(level)
		_offer_kinds.append("level")
		_pending_passive_picks += 1
		heal(_level_heal())
		stats_changed.emit()
	call_deferred("_offer_passive_choice_if_needed")


func _pad_with_heal(options: Array[String], count: int = 3) -> Array[String]:
	var out := options.duplicate()
	var heal_id := AugmentCatalog.heal_choice_id()
	if out.is_empty():
		out.append(heal_id)
	while out.size() < count:
		out.append(heal_id)
	return out


func has_pending_offer() -> bool:
	return choosing_passive and not _offer_options.is_empty()


func peek_offer_options() -> Array[String]:
	return _offer_options.duplicate()


func peek_offer_title() -> String:
	return _offer_title


func _mixed_offer_ctx() -> Dictionary:
	_save_active_weapon_bag()
	var owned_ids: Array = []
	var tracks: Array = []
	if weapons_picked_count > 0:
		for wid in equipped_weapon_ids():
			var w := str(wid)
			if w == "" or w == "pistol":
				continue
			owned_ids.append(w)
			var bag := _ensure_weapon_bag(w)
			var ids: Array = bag.get("stat_ids", [])
			tracks.append({
				"id": w,
				"band": AugmentCatalog.meta_band(int(bag.get("meta_completed", 0))),
				"trait_taken": bool(bag.get("trait_taken", false)),
				"band_stat_ids": ids.duplicate(),
				"augments": (bag.get("augments", {}) as Dictionary).duplicate(),
			})
	return {
		"weapon_picked": weapon_picked,
		"weapons_picked_count": 2 if Loadout.trial == "solo" and weapon_picked else weapons_picked_count,
		"owned_weapon_ids": owned_ids,
		"locked_weapons": Loadout.locked_weapons(),
		"completed": Loadout.TRIALS.keys() if Loadout.admin else Loadout.completed,
		"weapon_tracks": tracks,
		"exclude_ammo": Loadout.trial == "last",
		"weapon_id": weapon_id,
		"band": current_meta_band(),
		"trait_taken": meta_band_trait_taken,
		"band_stat_ids": meta_band_stat_ids.duplicate(),
		"augments": augments,
		"passives": passives,
		"passive_augments": passive_augments,
		"passive_meta": passive_meta.duplicate(true),
		"passive_slot_full": _passive_slot_full() or Loadout.trial == "silent",
	}


func _hard_fallback_options() -> Array[String]:
	var out: Array[String] = []
	if weapons_picked_count < (1 if Loadout.trial == "solo" else WEAPON_SLOT_COUNT):
		var acquire := AugmentCatalog.weapon_acquisitions(equipped_weapon_ids(), Loadout.locked_weapons())
		for aid in acquire:
			if out.size() >= 3:
				break
			out.append(str(aid))
		if weapons_picked_count == 0:
			return _pad_with_heal(out, 3)
	var stats := _filter_gainable_options(AugmentCatalog.stat_offer_pool(_mixed_offer_ctx()))
	stats.shuffle()
	for card in stats:
		if out.size() >= 3:
			break
		out.append(card)
	if out.size() < 3 and not _passive_slot_full():
		var support_cards := AugmentCatalog.support_acquisitions(passives)
		for sid_card in support_cards:
			if out.size() >= 3:
				break
			var cid := str(sid_card)
			if not _can_gain_new_slot_item(cid):
				continue
			if not out.has(cid):
				out.append(cid)
	return _pad_with_heal(out, 3)


func _chest_offer_options(count := 0) -> Array[String]:
	var want := count if count > 0 else randi_range(1, 3)
	if lab:
		return lab.growth.ordinary(want, true, _chest_ids)
	var out := AugmentCatalog.roll_chest_offer(_mixed_offer_ctx(), want, _can_gain_new_slot_item)
	if out.is_empty():
		out.append(AugmentCatalog.heal_choice_id())
	return out


func reveal_chest() -> Array[String]:
	if _chest_revealed:
		return _chest_ids.duplicate()
	_chest_revealed = true
	_chest_ids = _chest_offer_options()
	return _chest_ids.duplicate()


func take_chest_card(id: String) -> void:
	_chest_ids.clear()
	_grant_offer_card(id)
	_close_offer()


func discard_chest() -> void:
	_chest_ids.clear()
	_close_offer()


func rare_reward() -> void:
	_offer_kinds.append("rare")
	_pending_passive_picks += 1


func weapon_upgrade_count(wid: String) -> int:
	var total := 0
	for n in weapon_band_fills_for(wid):
		total += n
	return total


func _level_choices() -> Array[String]:
	var count := 2 if Loadout.ascended(6) else 3
	if lab:
		return lab.growth.ordinary(count, false, _offer_options if offer_rerolled else [])
	var choices := _filter_gainable_options(AugmentCatalog.roll_mixed_offer(_mixed_offer_ctx(), 3))
	if choices.size() < count:
		for id in _filter_gainable_options(_hard_fallback_options()):
			if id not in choices:
				choices.append(id)
	choices.resize(mini(count, choices.size()))
	return _pad_with_heal(choices, count)


func _offer_passive_choice_if_needed() -> void:
	if Game.cleared or choosing_passive or _pending_passive_picks <= 0 or not alive:
		return
	offer_rerolled = false
	_active_offer_kind = "level"
	if not _offer_kinds.is_empty():
		_active_offer_kind = str(_offer_kinds[0])
	var options: Array[String] = []
	var title := ""
	if _active_offer_kind == "chest":
		_chest_revealed = false
		_chest_ids.clear()
		choosing_passive = true
		Game.running = false
		treasure_waiting.emit()
		return
	elif _active_offer_kind == "rare":
		options.assign(AugmentCatalog.BLESSINGS.keys())
		options.shuffle()
		options.resize(3)
		title = "태양의 축복  ·  특성 선택"
	elif _active_offer_kind == "lab":
		options = lab.growth.timed_offer()
		title = lab.growth.title()
	elif _active_offer_kind == "solo_support":
		options = lab.growth.solo_offer()
		title = "외로운 총잡이  ·  지원 보상"
	elif _active_offer_kind == "reserve":
		options = lab.growth.reserve()
		title = "두 번째 무기  ·  회복을 고르면 현재 무기를 유지합니다"
	else:
		options = _level_choices()
		title = _offer_title_for(options)
	if Loadout.trial == "fortune" and _active_offer_kind != "rare":
		var chosen: String = options.pick_random()
		Game.notice.emit("운명의 선택  ·  " + str(AugmentCatalog.get_by_id(chosen).name))
		apply_passive(chosen)
		return
	_offer_options = options.duplicate()
	_offer_title = title
	choosing_passive = true
	Game.running = false
	passive_choice_offered.emit(options, title)


func _offer_title_for(options: Array) -> String:
	if weapons_picked_count == 0:
		return "주무기 선택"
	if weapons_picked_count < WEAPON_SLOT_COUNT and Loadout.trial != "solo":
		var only_weapons := true
		for oid0 in options:
			var id0 := str(oid0)
			if id0 == AugmentCatalog.heal_choice_id():
				continue
			var d0 := AugmentCatalog.get_by_id(id0)
			var k0 := str(d0.get("kind", ""))
			if k0 == "weapon":
				continue
			only_weapons = false
			break
		if only_weapons:
			return "보조무기 선택"
	var only_heal := true
	var has_weapon_track := false
	var has_support_track := false
	for oid in options:
		var id := str(oid)
		if id == AugmentCatalog.heal_choice_id():
			continue
		only_heal = false
		var kind := str(AugmentCatalog.get_by_id(id).get("kind", ""))
		match kind:
			"augment", "stat", "weapon":
				has_weapon_track = true
			"passive_augment", "pstat", "support":
				has_support_track = true
	if only_heal:
		return "체력 회복"
	if has_weapon_track and not has_support_track:
		return "무기 강화"
	if has_support_track and not has_weapon_track:
		return "지원 장비 강화"
	return "성흔 선택"


## Typed Array.filter lambdas are a known web WASM signature trap; keep this untyped.
func _filter_gainable_options(raw: Array) -> Array[String]:
	var out: Array[String] = []
	for oid in raw:
		var id := str(oid)
		if _can_gain_new_slot_item(id):
			out.append(id)
	return out


func can_reroll_offer() -> bool:
	if not alive or Game.cleared or not choosing_passive or offer_rerolled or _pending_passive_picks <= 0:
		return false
	if _active_offer_kind == "lab":
		return not lab.growth.choosing_track and lab.growth.alternatives().size() > _offer_options.size()
	if _active_offer_kind != "level" and not (_active_offer_kind == "chest" and _chest_revealed):
		return false
	# 축복, 개봉 전 상자, 회복만 남은 선택에는 다시 뽑기를 제공하지 않는다.
	var options := _chest_ids if _active_offer_kind == "chest" else _offer_options
	for id in options:
		if id != AugmentCatalog.heal_choice_id():
			return true
	return false


func reroll_offer() -> bool:
	if not can_reroll_offer():
		return false
	offer_rerolled = true
	var options: Array[String] = []
	if _active_offer_kind == "chest":
		# 상자를 열 때 정해진 카드 수는 다시 뽑아도 유지한다.
		options = _chest_offer_options(_chest_ids.size())
		_chest_ids = options.duplicate()
		_chest_revealed = true
		_offer_title = "보물 상자"
	elif _active_offer_kind == "lab":
		options = lab.growth.timed_offer(_offer_options)
	else:
		options = _level_choices()
		_offer_title = _offer_title_for(options)
	_offer_options = options.duplicate()
	stats_changed.emit()
	passive_choice_offered.emit(options, _offer_title)
	return true


const REFILL_TRAITS := [
	"pp_magnum", "sg_double", "sg_slug", "sg_auto", "sg_riot",
	"ar_ak", "ar_mp5", "ar_p90", "ar_mac10", "gl_cluster_small",
	"sn_semi", "sn_antimater", "mg_gatling", "mg_sun", "pp_sun", "gl_sun", "em_cell",
]
const INTERVAL_TRAITS := ["ft_armageddon", "ft_protocol", "mg_tracer"]


func _apply_weapon_augment_pick(id: String, def: Dictionary) -> void:
	var wid := str(def.get("weapon", ""))
	if not _owns_weapon(wid):
		return
	if wid == weapon_id:
		augments[id] = 1
		_on_augment_gained(id)
		if not meta_band_trait_taken:
			meta_band_trait_taken = true
			_advance_meta_band_if_ready()
		_save_active_weapon_bag()
		return
	var bag := _ensure_weapon_bag(wid)
	var augs: Dictionary = bag.get("augments", {})
	augs[id] = 1
	bag["augments"] = augs
	if id in REFILL_TRAITS:
		# 다음에 꺼낼 때 새 탄창으로 시작한다. 현재 무기의 장전 상태는 건드리지 않는다.
		bag.ammo_left = -1
	if id in INTERVAL_TRAITS:
		bag.trait_shots = 0
	if not bool(bag.get("trait_taken", false)):
		bag["trait_taken"] = true
	_advance_weapon_bag_if_ready(bag)
	weapon_bags[wid] = bag


func _apply_support_augment_pick(id: String, def: Dictionary) -> void:
	var psid := str(def.get("support", ""))
	if not passives.has(psid):
		return
	passive_augments[id] = 1
	var pst := _ensure_support_meta(psid)
	if not bool(pst.get("trait_taken", false)):
		pst["trait_taken"] = true
		passive_meta[psid] = pst
		_advance_support_band_if_ready(psid)


func apply_passive(id: String) -> void:
	_grant_offer_card(id)
	_close_offer()


func _grant_offer_card(id: String) -> void:
	if not _can_gain_new_slot_item(id):
		return
	var def := AugmentCatalog.get_by_id(id)
	var kind := str(def.get("kind", "support"))
	if id.begins_with("lab:"):
		lab.growth.grant(id)
		kind = "lab"
	match kind:
		"blessing":
			blessings[id] = int(blessings.get(id,0)) + 1
			if id == "sun_heart":
				max_hp += 15.0
				heal(15.0)
			elif id == "sun_quick":
				apply_run_tuning()
		"weapon":
			var wid := str(def.get("weapon_id", id.replace("weapon:", "")))
			if lab and weapons_picked_count == 1:
				lab.growth.add_second(wid)
			else:
				_equip_run_weapon(wid)
			weapon_picked = weapons_picked_count >= 1
			_save_active_weapon_bag()
		"stat":
			var target_wid := str(def.get("weapon_target", ""))
			var base_stat := str(def.get("stat_id", id))
			if target_wid == "":
				target_wid = weapon_id
			_apply_weapon_stat_pick(target_wid, base_stat)
		"pstat":
			var sid := str(def.get("support", ""))
			var key := str(def.get("stat_key", "dmg"))
			if passives.has(sid) and key in AugmentCatalog.support_stat_keys(sid):
				var st := _ensure_support_meta(sid)
				var picks: Array = st.get("stat_picks", [])
				if st.get("trait_taken", false) and picks.size() < AugmentCatalog.META_STAT_SLOTS:
					var pband := AugmentCatalog.meta_band(int(st.get("completed", 0)))
					var pbonus := AugmentCatalog.stat_bonus_pct(pband)
					var bag: Dictionary = support_stat_bonus.get(sid, {})
					bag[key] = float(bag.get(key, 0.0)) + pbonus
					support_stat_bonus[sid] = bag
					picks.append(key)
					st["stat_picks"] = picks
					passive_meta[sid] = st
					_advance_support_band_if_ready(sid)
		"heal":
			var amount := maxf(18.0, max_hp * 0.3)
			heal(amount)
			Vfx.burst(global_position, Color(0.45, 0.95, 0.55), 14, 110.0, 0.35)
		"augment":
			_apply_weapon_augment_pick(id, def)
		"passive_augment":
			_apply_support_augment_pick(id, def)
		"support":
			passives[id] = 1
			passive_tiers[id] = "silver"
			_ensure_support_meta(id)
		_:
			pass
	Sfx.play("heal" if kind == "heal" else "pickup", 1.0, -4.0)
	if kind != "heal":
		Vfx.burst(global_position, Color(1.0, 0.9, 0.4), 16, 120.0, 0.4)


func _close_offer() -> void:
	var was_chest := _active_offer_kind == "chest"
	if not _offer_kinds.is_empty():
		_offer_kinds.remove_at(0)
	_pending_passive_picks = maxi(0, _pending_passive_picks - 1)
	if not was_chest and _active_offer_kind == "level" and not _pending_levels.is_empty():
		_pending_levels.remove_at(0)
	choosing_passive = false
	_chest_revealed = false
	_chest_ids.clear()
	_offer_options.clear()
	_offer_title = ""
	stats_changed.emit()
	if _pending_passive_picks > 0:
		call_deferred("_offer_passive_choice_if_needed")
	else:
		Game.running = true


func _equip_run_weapon(id: String, preview := false) -> void:
	if WeaponCatalog.get_by_id(id).is_empty():
		return
	if lab and id not in lab.Cards.WEAPONS:
		return
	var range_trial := Loadout.sandbox()
	if id in Loadout.locked_weapons() and not range_trial and not (preview and Loadout.developer):
		return
	_save_active_weapon_bag()
	var target_slot := 0
	if weapons_picked_count == 0:
		target_slot = 0
	elif weapons_picked_count == 1 and str(weapon_slots[1]) == "":
		target_slot = 1
	else:
		target_slot = active_weapon_slot
	weapon_slots[target_slot] = id
	active_weapon_slot = target_slot
	weapons_picked_count = mini(WEAPON_SLOT_COUNT, weapons_picked_count + 1)
	weapon_picked = weapons_picked_count >= 1
	# 새 무기는 전용 백으로 시작
	weapon_bags[id] = _empty_weapon_bag()
	overheat_stacks = 0
	precision_stacks = 0
	momentum_stacks = 0
	# 새 가방은 불러올 때 첫 탄창을 채운다.
	_load_weapon_bag(id)
	synergy.switched("")
	_apply_opening_buff()
	_save_active_weapon_bag()


func _on_augment_gained(id: String) -> void:
	if id in REFILL_TRAITS:
		_reset_ammo()
		_refresh_weapon_visual()
	if id in INTERVAL_TRAITS:
		_trait_shots = 0
	if id == "ar_opening":
		_apply_opening_buff()


func _try_manual_reload() -> void:
	if reload_left > 0.0:
		return
	var weapon := _current_weapon()
	var cap := int(weapon.get("ammo", 0))
	if cap <= 0 or ammo_left >= cap:
		return
	_start_reload(float(weapon["reload"]))


func _advance_reload(seconds: float) -> void:
	if reload_left <= 0.0:
		return
	reload_left = maxf(0.0, reload_left - seconds)
	if reload_left == 0.0:
		_reset_ammo()
		Sfx.finish_reload(weapon_id)


func _start_reload(duration: float) -> void:
	if synergy.raging() or reload_left > 0.0:
		return
	# 기본 재장전을 늘려, 사격 공백 동안 지원 무기가 잡몹을 정리하게 한다.
	reload_total = _reload_duration(duration)
	reload_left = reload_total
	if lab:
		lab.begin_reload()
	else:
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
	SpriteBank.cue(self,"reload")
	Sfx.start_reload(weapon_id, reload_key, pitch, reload_total)
	_refresh_ammo_label()


func _reload_duration(duration: float) -> float:
	if lab:
		return lab.reload_duration(duration)
	var mul := (1.0 - _stat_bonus("stat_reload")) * 1.4
	if has_aug("mg_cool"):
		mul *= 0.75
	if has_aug("gl_fast") or has_aug("sn_quick"):
		mul *= 0.8
	if has_aug("ar_momentum"):
		mul *= 1.0 - 0.01 * float(momentum_stacks)
	mul *= pow(0.9, int(blessings.get("sun_reload",0)))
	return maxf(0.05, duration * mul * (0.9 if Loadout.bonus("rise_8") else 1.0))


# 장비 정보를 읽는 동안 현재 탄창이나 충전 상태를 바꾸지 않는다.
func joint_dps(wid: String) -> float:
	var sample = get_script().new()
	sample.weapon_id = wid
	sample.augments = weapon_augments_for(wid)
	sample.stat_bonus_pct = weapon_stats_for(wid).bonus
	for key in ["hp","max_hp","velocity","attack_speed_mul","momentum_stacks","blessings"]:
		sample.set(key,get(key))
	var w: Dictionary = sample._current_weapon()
	var interval: float = w.cooldown/maxf(0.2,attack_speed_mul)
	if sample._is_charge_weapon():
		interval += sample._charge_time()
	if wid == "assault_rifle" and w.get("burst",1)>1:
		interval = (interval*0.65*(w.burst-1)+interval*1.4)/w.burst
	var pellets: int = sample._attack_shape(w).pellets
	var capacity: int = maxi(1,int(w.ammo)/(2 if wid=="flamethrower" and sample.has_aug("ft_super") else 1))
	# 탄막 폭풍의 양쪽 추가탄은 각각 본탄의 35%다.
	var per_shot: float = w.damage*(pellets-1.30 if sample.has_aug("mg_storm") else pellets)
	if wid=="taser" and sample._is_charge_weapon():
		per_shot *= 2.2 if sample.has_aug("lz_high") else 1.55
	var cycle: float = interval*capacity+sample._reload_duration(w.reload)
	sample.free()
	return per_shot*capacity/maxf(cycle,0.01)


func sheet() -> Dictionary:
	var w := _current_weapon()
	var shape := _attack_shape(w)
	return {"피해":w.damage,"장탄":w.ammo,"탄수":shape.pellets,"관통":w.pierce,
		"사거리":shape.reach,"확산":shape.spread,"폭발 범위":shape.aoe,
		"발사 간격":w.cooldown/maxf(0.2,attack_speed_mul),"재장전":_reload_duration(w.reload)}


func preview_trait(wid: String, trait_id: String) -> Dictionary:
	# 화면에 표시할 값은 트리에 연결하지 않은 플레이어 복제본에서 계산한다.
	var sample = get_script().new()
	sample.weapon_id = wid
	sample.augments = weapon_augments_for(wid)
	sample.stat_bonus_pct = weapon_stats_for(wid).bonus
	for key in ["hp","max_hp","velocity","attack_speed_mul","momentum_stacks","blessings"]:
		sample.set(key,get(key))
	var before: Dictionary = sample.sheet()
	sample.augments[trait_id] = 1
	var after: Dictionary = sample.sheet()
	sample.free()
	for key in before:
		if key != "피해" and not is_equal_approx(before[key],after[key]):
			var lower: bool = key in ["발사 간격","재장전","확산"]
			return {"label":tr(key),"value":snappedf(after[key],0.01),"better":(after[key]<before[key])==lower}
	return {}


func magazine_size(cap: int, _traits: Dictionary) -> int:
	return cap


func _reset_ammo() -> void:
	var weapon := _current_weapon()
	ammo_left = magazine_size(int(weapon.ammo),augments)
	reload_left = 0.0
	reload_total = 0.0
	sniper_charge = 0.0
	laser_charge = 0.0
	magazine_count += 1
	magazine_shots = 0
	_refresh_ammo_label()


func _base_weapon() -> Dictionary:
	var w := WeaponCatalog.get_by_id(weapon_id)
	if w.is_empty():
		return WeaponCatalog.get_by_id("pistol")
	return w


func _current_weapon_id() -> String:
	return weapon_id


func _weapon_damage_scale() -> float:
	if lab:
		return 1.0 + 0.08 * lab.growth.common.power + 0.12 * int(blessings.get("sun_flare",0))
	var trait_bonus := 0.0
	for id in augments:
		var def := AugmentCatalog.get_by_id(id)
		if def.get("weapon") == weapon_id:
			trait_bonus += AugmentCatalog.trait_damage(def.tier)
	var base := 1.0 + _stat_bonus("stat_damage") + 0.12 * int(blessings.get("sun_flare",0))
	return base * (1.0 + trait_bonus)


func _current_weapon() -> Dictionary:
	if lab and weapon_id in lab.Cards.WEAPONS:
		return lab.profile(weapon_id,augments,lab.moving)
	var w := _base_weapon().duplicate(true)
	var dmg_mul := _weapon_damage_scale()
	var as_mul := 1.0 + _stat_bonus("stat_aspeed")
	var range_mul := 1.0 + _stat_bonus("stat_range") + 0.12 * int(blessings.get("sun_scope",0))
	var ammo_add := int(round(_stat_bonus("stat_ammo") * 100.0))

	if has_aug("pp_sun"):
		w.pierce = int(w.get("pierce", 0)) + 2
		ammo_add -= 2
	if has_aug("sg_sun"):
		w.spread *= 0.6
		dmg_mul *= 1.15
	if has_aug("ft_sun") and hp <= max_hp * 0.5:
		dmg_mul *= 1.45
	if has_aug("ar_sun") and velocity.length() > 0.01:
		as_mul *= 1.25
	if has_aug("mg_sun"):
		ammo_add += 35
		w.reload *= 1.1
	if has_aug("lz_sun") and not has_aug("lz_repeater"):
		dmg_mul *= 0.9
	if has_aug("gl_sun"):
		w.aoe *= 1.3
		ammo_add -= 1
	if has_aug("em_sun"):
		w.speed *= 1.45
		dmg_mul *= 1.1
	if has_aug("pp_golden"):
		dmg_mul *= 1.2
	if has_aug("pp_magnum"):
		dmg_mul *= 2.1
		ammo_add -= 6
	if has_aug("pp_revolver"):
		as_mul *= 1.45
	if has_aug("sg_heavy"):
		dmg_mul *= 1.85
		w["pellets"] = maxi(2, int(w["pellets"]) - 2)
	if has_aug("sg_double"):
		w.reload *= 0.6
		w["pellets"] = 2
		w.spread *= 0.18
		dmg_mul *= 3.6
		w["ammo"] = 2
	if has_aug("sg_slug"):
		w["pellets"] = 1
		dmg_mul *= 4.3
		range_mul *= 1.35
		w["spread"] = 0.0
		w["pierce"] = maxi(int(w.get("pierce", 0)), 2)
	if has_aug("sg_auto"):
		as_mul *= 1.55
		ammo_add += 10
	if has_aug("sg_riot"):
		w["pellets"] += 4
		w.spread *= 1.65
		range_mul *= 0.7
		dmg_mul *= 1.05
	if has_aug("sg_recoil"):
		dmg_mul *= 1.7
	if has_aug("ar_ak"):
		w["burst"] = 3
	if has_aug("ar_mac10"):
		as_mul *= 1.45
		w.reload *= 0.85
	if has_aug("ar_mp5"):
		dmg_mul *= 1.15
	if has_aug("ar_p90"):
		ammo_add += 20
	if has_aug("gl_fast"):
		as_mul *= 1.25
	if has_aug("gl_cluster_small"):
		ammo_add += 20
		as_mul *= 1.35
	if has_aug("gl_barrage"):
		as_mul *= 1.7
	if has_aug("sn_antimater"):
		dmg_mul *= 2.2
		w["reload"] = float(w["reload"]) * 1.22
	if has_aug("sn_rail"):
		dmg_mul *= 1.35
	if has_aug("sn_ap"):
		w["pierce"] = int(w.get("pierce", 0)) + 2
	if has_aug("mg_gatling"):
		ammo_add += 36
		w.sfx_shot = "shot_mg"
		w.sfx_reload = "reload_heavy"
		w.spread *= 1.5
		w.reload *= 1.25
	if has_aug("mg_brace") and velocity.length() < 20.0:
		dmg_mul *= 1.25
		w.spread *= 0.5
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
	if w.has("aoe"):
		w["aoe"] = float(w["aoe"]) * range_mul
	# 저격총(기본)은 장탄 1발 고정. 반자동만 예외.
	if weapon_id == "sniper":
		if has_aug("sn_semi"):
			w["ammo"] = 4
		else:
			w["ammo"] = 1
	else:
		w["ammo"] = maxi(1, int(w["ammo"]) + ammo_add)
	if has_aug("pp_revolver") or has_aug("sg_auto") or has_aug("gl_barrage"):
		w["cooldown"] = float(w["cooldown"]) * 0.85
	if Loadout.trial == "last":
		w.ammo = 1
		w.burst = 1
		w.damage *= 5.0
	if Loadout.bonus("last"):
		w.damage *= 1.1
	return w


func _resolve_enemy_touch(delta: float) -> void:
	if invincible_left > 0.0 or shield_left > 0.0:
		return
	for body in hitbox.get_overlapping_bodies():
		if body.is_in_group("enemies") and body.archetype != "kamikaze":
			if not body.dummy and not body.commanding and body.hp > 0:
				take_damage(12.0 * delta * 8.0, false, body.cultist_title if body.cultist_title != "" else "적과 충돌")
			break


func _tick_shield_contact(delta: float) -> void:
	if shield_left <= 0.0:
		return
	invincible_left = maxf(invincible_left, 0.05)
	for body in hitbox.get_overlapping_bodies():
		if body.is_in_group("enemies"):
			_deal_to(body, (8.0 + 4.0) * delta * 6.0, DamageTypes.Type.ELECTRIC, false, 8.0)


func take_damage(amount: float, from_self: bool = false, cause: String = "적의 공격") -> void:
	if not alive:
		return
	# 일시정지(Game.running)와 증강/상자 선택 중에는 예약된 폭발도 맞지 않는다.
	if choosing_passive or not Game.running:
		return
	if not from_self and (god_mode or invincible_left > 0.0 or shield_left > 0.0):
		return
	if lab and not from_self and lab.barrier > 0.0:
		var absorbed := minf(amount,lab.barrier)
		amount -= absorbed
		lab.barrier -= absorbed
		Vfx.ring(global_position, Color("60eeef"), 28)
		if amount <= 0.0:
			return
	Game.book.hurt(cause,minf(amount,hp))
	Game.book.stats.received += minf(amount, hp)
	Game.book.stats.cause = cause
	hp = maxf(0.0, hp - amount)
	if not from_self:
		SpriteBank.cue(self,"hurt")
		Game.shake_left = 0.11
		Sfx.play("hurt", randf_range(0.9, 1.05))
		_flash(Color(1.0, 0.35, 0.35))
	stats_changed.emit()
	if hp <= 0.0:
		alive = false
		SpriteBank.cue(self,"death")
		velocity = Vector2.ZERO
		died.emit()


func get_pause_combat_stats() -> Dictionary:
	var w := _current_weapon()
	var cd := float(w.get("cooldown", 0.35)) / maxf(0.2, attack_speed_mul) / synergy.attack_rate()
	return {
		"max_hp": max_hp,
		"recovery": _level_heal(),
		"move_speed": move_speed * move_speed_mul,
		"damage_pct": _weapon_damage_scale() * (1.1 if Loadout.bonus("last") else 1.0) - 1.0,
		"range_pct": _stat_bonus("stat_range")+0.12*int(blessings.get("sun_scope",0))+(0.06*lab.growth.common.reach if lab else 0.0),
		"cooldown": cd,
	}


func weapon_meta_entries(wid: String) -> Array:
	var out: Array = []
	var augs: Dictionary = weapon_augments_for(wid) if has_method("weapon_augments_for") else {}
	if augs.is_empty() and wid == weapon_id:
		augs = augments
	for aid in augs.keys():
		var def: Dictionary = AugmentCatalog.get_by_id(str(aid))
		if str(def.get("kind", "")) != "augment":
			continue
		out.append({
			"id": str(aid),
			"name": str(def.get("name", aid)),
			"tier": str(def.get("tier", "silver")),
			"desc": str(def.get("desc", "")),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return AugmentCatalog.BANDS.find(str(a.get("tier", ""))) < AugmentCatalog.BANDS.find(str(b.get("tier", "")))
	)
	return out


func support_meta_entries(support_id: String) -> Array:
	var out: Array = []
	for aid in passive_augments.keys():
		var def: Dictionary = AugmentCatalog.get_by_id(str(aid))
		if str(def.get("kind", "")) != "passive_augment":
			continue
		if AugmentCatalog.is_percent_passive(def):
			continue
		if str(def.get("support", "")) != support_id:
			continue
		out.append({
			"id": str(aid),
			"name": str(def.get("name", aid)),
			"tier": str(def.get("tier", "silver")),
			"desc": str(def.get("desc", "")),
		})
	out.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return AugmentCatalog.BANDS.find(str(a.get("tier", ""))) < AugmentCatalog.BANDS.find(str(b.get("tier", "")))
	)
	return out


func weapon_stat_total_pct(wid: String, stat_id: String) -> float:
	var bag := _ensure_weapon_bag(wid)
	var bonuses: Dictionary = bag.get("stat_bonus_pct", {})
	return float(bonuses.get(stat_id, 0.0))


func support_stat_total_pct(support_id: String, key: String) -> float:
	return _support_stat_bonus(support_id, key)


func get_weapon_name() -> String:
	return str(_current_weapon()["name"])


func get_dash_ready_ratio() -> float:
	if dash_cd_left <= 0.0:
		return 1.0
	return 1.0 - (dash_cd_left / dash_cooldown)


func get_ammo_text() -> String:
	if synergy.raging():
		return "∞"
	if reload_left > 0.0:
		return "장전중"
	var w := _current_weapon()
	return "%d/%d" % [ammo_left, int(w["ammo"])]


func get_passive_summary() -> String:
	var parts: PackedStringArray = []
	parts.append(AugmentCatalog.band_label(current_meta_band()))
	for id in stats_ranks.keys():
		var def := AugmentCatalog.get_by_id(str(id))
		var pct := int(round(_stat_bonus(str(id)) * 100.0))
		parts.append("%s+%d%%" % [str(def.get("name", id)), pct])
	for id in augments.keys():
		var def2 := AugmentCatalog.get_by_id(str(id))
		parts.append(str(def2.get("name", id)))
	for id in passives.keys():
		var def_p := AugmentCatalog.get_by_id(str(id))
		parts.append("%s%d" % [str(def_p.get("name", id)), int(passives[id])])
	if parts.is_empty():
		return "없음"
	return ", ".join(parts)


func _golden_lock(bolt: Area2D) -> Node2D:
	var locked_id := int(bolt.get_meta("home_id"))
	if locked_id != 0:
		return _enemy_by_id(locked_id)
	var picked := _homing_target(bolt.global_position, 100000.0, bolt.get_meta("hit_ids"))
	if picked != null:
		bolt.set_meta("home_id", picked.get_instance_id())
	return picked


func _enemy_by_id(id: int) -> Node2D:
	if id == 0:
		return null
	var target := instance_from_id(id) as Node2D
	if is_instance_valid(target) and target.is_inside_tree() and target.is_in_group("enemies") and target.hp > 0:
		return target
	return null


func _homing_target(from: Vector2, max_dist: float, hit_ids := {}) -> Node2D:
	var best: Node2D = null
	var best_score := -1.0
	for body in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(body) or body.hp <= 0 or body.ward or hit_ids.has(body.get_instance_id()):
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
	var distances := {}
	var origin := global_position
	for body in get_tree().get_nodes_in_group("enemies"):
		if is_instance_valid(body):
			arr.append(body)
			distances[body] = body.global_position.distance_squared_to(origin)
	arr.sort_custom(func(a,b): return distances[a] < distances[b])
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
		body_visual.color = {"rise_7": Color("adfff8"), "rise_9": Color("f2b765"), "blood": Color("fe5566")}.get(Loadout.costume, Color(0.25, 0.72, 0.95))


func _flash(color: Color) -> void:
	body_visual.color = color
	await get_tree().create_timer(0.08).timeout
	if is_instance_valid(self):
		_update_visual()

func _draw() -> void:
	if synergy.active_left > 0.0:
		synergy.draw_aura()
