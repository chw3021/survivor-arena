extends RefCounted

const Cards := preload("res://scripts/arsenal/catalog.gd")
const Profile := preload("res://scripts/arsenal/profile.gd")
const PISTOL := "pierce_pistol"
const SHOTGUN := "shotgun"
const FLAME := "flamethrower"
const GRENADE := "grenade_launcher"
var p
var growth
var hits
var grenades
var rifle
var sniper
var laser
var rockets
var _aims := {}
var _aiming := ""
var now := 0.0
var moving := false
var rest_slot := 0
var move_input := Vector2.ZERO
var _still := 0.0
var _walk_time := 0.0
var _swap_at := 0.0
var _queued_swap := false
var _dash_at := -10.0
var _counter_until := -1.0
var _counter_at := 0.0
var _tactical_at := 0.0
var _shoot_walk := 0.0
var _free_reload_at := {}
var _empty_start := {}
var _spent := {}
var _loaded_crit := false
var _last_round_used := false
var last_shot := {}
var last_hit := {}
var _before_switch := ""
var shotgun_streak := 0
# 처치로 발생한 실제 연쇄 공격과 탄두 회수만 집계한다.
var kill_procs := 0
var barrier := 0.0
var barrier_until := 0.0
var tag := ""
var tag_until := 0.0
var burst_speed_until := 0.0


func _init(player) -> void:
	p = player
	growth = preload("res://scripts/arsenal/progression.gd").new(p)
	hits = preload("res://scripts/arsenal/impacts.gd").new(p)
	grenades = preload("res://scripts/arsenal/grenades.gd").new(p)
	rifle = preload("res://scripts/arsenal/rifle.gd").new(p)
	sniper = preload("res://scripts/arsenal/sniper.gd").new(p)
	laser = preload("res://scripts/arsenal/laser.gd").new(p)
	rockets = preload("res://scripts/arsenal/rockets.gd").new(p)
	p.dash_finished.connect(_after_dash)


func profile(wid: String, traits: Dictionary, walking: bool) -> Dictionary:
	return Profile.make(wid,traits,walking,p,growth.common)


func role_id(walking: bool) -> String:
	var index := 1-rest_slot if walking and p.weapons_picked_count > 1 else rest_slot
	return p.weapon_slot_id(index)


func activate(feedback: bool) -> void:
	var next := role_id(moving)
	if next == p.weapon_id or next == "":
		return
	var old: String = p.weapon_id
	_interrupt()
	p._save_active_weapon_bag()
	p.weapon_bags[old].cooldown = p.attack_cooldown_left
	p.active_weapon_slot = 0 if next == p.weapon_slot_id(0) else 1
	p._load_weapon_bag(next)
	p.attack_cooldown_left = maxf(0.08, p.weapon_bags[next].get("cooldown",0.0))
	_before_switch = old
	p.synergy.switched("")
	if feedback:
		p.weapon_switched.emit(old,next)
		Sfx.play_switch(next)
	p.stats_changed.emit()


func _after_dash(_pos: Vector2) -> void:
	_dash_at = now
	rifle.after_dash()
	_counter_until = now + 1.0
	_tactical()


func _tactical() -> void:
	if now >= _tactical_at and p._has_weapon_aug("lab:pp_tactical_reload") and replenish(PISTOL,2):
		_tactical_at = now + 2.0


func stance(delta: float, strength: float, swap: bool) -> void:
	var was_moving := moving
	var dash: bool = p.dash_left > 0.0
	if dash or strength >= 0.25:
		moving = true
		_still = 0.0
	elif strength <= 0.12:
		_still += delta
		if _still >= 0.12:
			moving = false
	else:
		_still = 0.0
	if moving and not dash:
		_walk_time += delta
	elif not moving or dash:
		if was_moving and not dash and _walk_time >= 1.0:
			_counter_until = now + 1.0
		_walk_time = 0.0
	if was_moving != moving:
		_interrupt()
	sniper.movement(delta,moving,dash)
	rifle.movement(delta,moving,dash)
	if swap and p.weapons_picked_count == 2:
		if dash:
			_queued_swap = true
		elif now >= _swap_at:
			_queued_swap = true
	var flip := _queued_swap and not dash and now >= _swap_at
	if flip:
		rest_slot = 1-rest_slot
		_swap_at = now + 0.25
		_queued_swap = false
	# 같은 프레임의 방향 입력과 역할 교체를 합친 후에 한 번만 장비를 바꾼다.
	activate(flip)
	if flip:
		notify_hit("역할 교체")


func tick(delta: float) -> void:
	now += delta
	if now >= barrier_until:
		barrier = 0.0
	for wid in p.equipped_weapon_ids():
		if wid != p.weapon_id:
			var bag: Dictionary = p.weapon_bags[wid]
			bag.cooldown = maxf(0.0, bag.get("cooldown",0.0)-delta)
		_reload_tick(wid,delta)
		_idle_refill(wid)
	rifle.tick(delta)
	sniper.tick()
	laser.tick()
	rockets.tick(delta)
	grenades.tick(delta)
	hits.tick(delta)


func actions(delta: float) -> void:
	if Input.is_action_just_pressed("dash"):
		p._try_dash()
	stance(delta,move_input.length(),Input.is_action_just_pressed("weapon_next"))
	if Input.is_action_just_pressed("reload"):
		p._try_manual_reload()
	p.facing = p.get_aim_dir()
	trigger(delta,p._wants_fire(),p.facing)


func _interrupt() -> void:
	rifle.cancel_burst()
	if _aiming != "":
		var saved: Dictionary = _aims[_aiming]
		saved.expires = now + 0.45
		saved.ratio = minf(saved.ratio,0.70)
		_aiming = ""
	p.sniper_charge = 0.0
	p.laser_charge = 0.0


func _charge(delta: float, dir: Vector2) -> bool:
	var wid: String = p.weapon_id
	var w: Dictionary = p._current_weapon()
	if w.get("aim_time",0.0) <= 0:
		return true
	if _aiming != wid:
		var prev: Dictionary = _aims.get(wid,{})
		var ratio: float = prev.get("ratio",0.0) if now < prev.get("expires",-1.0) else 0.0
		_aims[wid] = {"ratio":ratio,"elapsed":0.0,"time":w.aim_time,"accelerated":false}
		_aiming = wid
	var aim: Dictionary = _aims[wid]
	aim.elapsed += delta
	aim.ratio += delta / maxf(aim.time,0.01)
	if wid == "sniper":
		sniper.aim(w,aim,dir,delta)
		p.sniper_charge = aim.ratio
	else:
		p.laser_charge = aim.ratio
	if aim.ratio < 0.99999:
		return false
	_aims.erase(wid)
	_aiming = ""
	p.sniper_charge = 0
	p.laser_charge = 0
	return true


func trigger(delta: float, wants: bool, dir: Vector2) -> void:
	if p.dash_left > 0:
		_interrupt()
		return
	if not wants and _aiming != "":
		_interrupt()
	if rifle.burst_left > 0 and p.weapon_id == "assault_rifle":
		wants = true
		dir = rifle.burst_dir
	if wants and moving and p.weapon_id == PISTOL:
		_shoot_walk += delta
		if _shoot_walk >= 1.0:
			_tactical()
			_shoot_walk = 0
	else:
		_shoot_walk = 0
	if wants and p.attack_cooldown_left <= 0.0:
		if p.reload_left > 0 and p.ammo_left > 0 and p.has_aug("lab:pp_revolver"):
			p.reload_left = 0
			p.reload_total = 0
		if p.reload_left <= 0.0:
			if p.weapon_id in ["sniper","taser"] and not _charge(delta,dir):
				return
			p._attack(dir)


func bolt_finished(w: Dictionary) -> void:
	if w.id == "assault_rifle":
		rifle.finished(w)
	elif w.id == "sniper":
		sniper.finished(w)


func _idle_refill(wid: String) -> void:
	if wid != SHOTGUN and wid != FLAME:
		return
	var at: float = _free_reload_at.get(wid,INF)
	if now < at:
		return
	if not p._has_weapon_aug("lab:sg_auto_reload" if wid == SHOTGUN else "lab:ft_reserve"):
		_free_reload_at.erase(wid)
		return
	var step := 0.45 if wid == SHOTGUN else 1.0/6.0
	if not replenish(wid,1):
		_free_reload_at.erase(wid)
	else:
		_free_reload_at[wid] = at + step


func replenish(wid: String, count: int) -> bool:
	if not p._owns_weapon(wid) or Loadout.trial == "last":
		return false
	var current: bool = wid == p.weapon_id
	var gun = p if current else p.weapon_bags[wid]
	var capacity: int = p.weapon_bags[wid].get("capacity",0)
	if gun.ammo_left >= capacity:
		return false
	if gun.reload_left > 0:
		if wid != GRENADE and wid != PISTOL:
			return false
		gun.reload_left = 0.0
		gun.reload_total = 0.0
	gun.ammo_left = mini(capacity,gun.ammo_left+count)
	return true


func reload_duration(seconds: float) -> float:
	var scale := pow(0.92, int(growth.common.reload)) * pow(0.9,int(p.blessings.get("sun_reload",0)))
	return maxf(0.05, seconds * scale * (0.9 if Loadout.bonus("rise_8") else 1.0))


func begin_reload() -> void:
	_empty_start[p.weapon_id] = p.ammo_left <= 0
	_interrupt()
	_aims.erase(p.weapon_id)
	if p.weapon_id == "sniper":
		sniper.reload(_empty_start[p.weapon_id])
	if not p.has_aug("lab:pp_revolver") or Loadout.trial == "last":
		p.ammo_left = 0


func _reload_tick(wid: String, seconds: float) -> void:
	var gun = p if wid == p.weapon_id else p.weapon_bags[wid]
	if gun.reload_left <= 0.0:
		return
	gun.reload_left = maxf(0.0, gun.reload_left - seconds)
	if gun.reload_left > 0.00001:
		return
	var capacity: int = p.weapon_bags[wid].capacity
	if gun.augments.has("lab:pp_revolver") and gun.ammo_left+1 < capacity:
		gun.ammo_left += 1
		gun.reload_left = gun.reload_total
		return
	gun.ammo_left = capacity
	gun.reload_left = 0.0
	gun.reload_total = 0.0
	gun.magazine_count += 1
	gun.magazine_shots = 0
	if wid == PISTOL:
		if _empty_start.get(wid,false) and Loadout.trial != "last":
			_loaded_crit = true
		if gun.augments.has("lab:pp_return"):
			hits.recall()
	Sfx.finish_reload(wid)


func notify_hit(caption: String) -> void:
	tag = caption
	tag_until = now + 0.8


func ready_crit() -> bool:
	return _loaded_crit or now - _dash_at <= 1.0 or (Loadout.trial == "last" and (p._trait_shots + 1)%3 == 0)


func shoot(w: Dictionary, dir: Vector2) -> void:
	var wid: String = w.id
	var traits: Dictionary = p.augments
	var n: int = p._trait_shots + 1
	var cost := 2 if traits.has("lab:ft_super") and p.ammo_left >= 2 else 1
	w.heat = cost
	if (traits.has("lab:ft_reserve") and n%6 == 0) or p.synergy.raging() or (wid == "assault_rifle" and now < rifle.free_until):
		cost = 0
	p.ammo_left -= cost
	_spent[wid] = int(_spent.get(wid,0)) + cost
	var last: bool = p.ammo_left == 0
	if Loadout.trial == "last":
		last = last and _spent[wid] >= 3
	w.final = last
	w.origin = p.global_position
	w.direction = dir
	w.moving = moving
	w.seq = n
	w.lab = true
	w.spent = _spent[wid]
	w.cost = cost
	if wid == "assault_rifle":
		rifle.prepare(w)
	if wid == SHOTGUN:
		shotgun_streak = shotgun_streak + 1 if now-last_shot.get(wid,-2.0) <= 0.55 else 1
		if last and traits.has("lab:sg_recoil"):
			w.damage *= 1.7
		if traits.has("lab:sg_auto_reload"):
			_free_reload_at[wid] = now + 0.65 + 0.45
	elif wid == FLAME and traits.has("lab:ft_reserve"):
		_free_reload_at[wid] = now + 0.45 + 1.0/6.0
	last_shot[wid] = now
	p.attack_cooldown_left = float(w.cooldown) / maxf(0.2,p.attack_speed_mul) / p.synergy.attack_rate()
	p.attack_count += 1
	if _before_switch != "" and now - last_hit.get(_before_switch, -10.0) <= 2.0:
		p.synergy.on_cross_fire()
	_before_switch = ""
	p.synergy.begin(w,dir)
	p._on_attack_fired(w)
	p._kick_weapon_recoil()
	match wid:
		"assault_rifle":
			rifle.fire(w)
		"sniper":
			sniper.fire(w)
		"taser":
			laser.fire(w)
		"emp_launcher":
			rockets.fire(w)
		PISTOL:
			w.precise = _loaded_crit or now - _dash_at <= 1.0 or (Loadout.trial == "last" and n%3 == 0)
			_loaded_crit = false
			_dash_at = -10.0
			if traits.has("lab:pp_last_round") and last and (_spent[wid] >= 4 or (not _last_round_used and Loadout.trial != "last")):
				w.last_round = true
				_last_round_used = true
				_spent[wid] = 0
			if traits.has("lab:pp_incendiary"):
				w.ignite = (n if Loadout.trial == "last" else p.magazine_shots)%3 == 0
			if traits.has("lab:pp_dodge_shot") and now <= _counter_until and now >= _counter_at:
				_counter_at = now + 2.0
				_counter_until = -1.0
				for angle in [-0.23,0.0,0.23]:
					hits.fragment(w,w.origin,dir.rotated(angle),w.damage*0.55)
			hits.pistol_fire(w)
		SHOTGUN:
			p._projectile_attack(dir,w,w.damage)
			if last:
				hits.shotgun_finish(w)
				_spent[wid] = 0
		FLAME:
			hits.spray(w)
			if last and w.spent >= 16:
				_spent[wid] = 0
		GRENADE:
			grenades.fire(w)
	if p.ammo_left <= 0:
		p._start_reload(w.reload)
	p._refresh_ammo_label()
