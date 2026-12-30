extends RefCounted
## 모든 모드에서 슬롯별 입력, 연사 간격, 탄약을 관리한다.
const Cards := preload("res://scripts/arsenal/catalog.gd")
const Profile := preload("res://scripts/arsenal/profile.gd")
const SpriteBank := preload("res://scripts/sprite_bank.gd")
var p
var growth
var combat
var supports
var now := 0.0
var moving := false
var move_input := Vector2.ZERO
var tag := ""
var tag_until := 0.0
var charges := {}
var waits := {}
var reload_locks := {}
var _rates := {}
var _down := [false,false]
var _priority := 0
var _hint := false
var charge := -1.0
var _spray := {}
var _spray_at := Vector2.ZERO


func _init(player) -> void:
	p = player
	growth = preload("res://scripts/arsenal/progression.gd").new(p)
	combat = preload("res://scripts/arsenal/weapons.gd").new(p)
	supports = preload("res://scripts/arsenal/supports.gd").new(p)
	p.dash_finished.connect(supports.after_dash)


func profile(wid: String, traits: Dictionary, _walking := false) -> Dictionary:
	return Profile.make(wid,traits,p)


func notify_hit(caption: String) -> void:
	tag = caption
	tag_until = now + 0.8


func energy(wid: String) -> float:
	return charges.get(wid,100.0)


func recovering(wid: String) -> bool:
	return energy(wid) < 100.0 and waits.get(wid,0.0) <= 0


func reloading(wid: String) -> bool:
	return reload_locks.has(wid) and energy(wid) < 100.0


func can_fire(w: Dictionary) -> bool:
	return not reloading(w.id) and energy(w.id)+0.00001 >= w.cost


func _interrupt() -> void:
	charge = -1.0
	if _spray.get("valve",false):
		combat.zone("water",_spray_at,46.0,"flamethrower")
	_spray = {}


func select_slot(slot: int, feedback := true) -> void:
	var next: String = p.weapon_slot_id(slot)
	if next == "" or next == p.weapon_id:
		return
	var old: String = p.weapon_id
	_interrupt()
	p._save_active_weapon_bag()
	p.weapon_bags[old].cooldown = p.attack_cooldown_left
	p.active_weapon_slot = slot
	p._load_weapon_bag(next)
	p.attack_cooldown_left = p.weapon_bags[next].get("cooldown",0.0)
	if feedback:
		p.weapon_switched.emit(old,next)
		Sfx.play_switch(next)
	p.stats_changed.emit()


func swap_slots() -> void:
	if p.weapons_picked_count == 2:
		p.weapon_slots.reverse()
		p.active_weapon_slot = 1-p.active_weapon_slot
		p.stats_changed.emit()


func tick(delta: float) -> void:
	now += delta
	for wid in p.equipped_weapon_ids():
		var bag: Dictionary = p.weapon_bags[wid]
		if wid != p.weapon_id:
			bag.cooldown = maxf(0.0,bag.get("cooldown",0.0)-delta)
		if energy(wid) >= 100.0:
			continue
		var delay: float = waits.get(wid,0.0)
		waits[wid] = maxf(0.0,delay-delta)
		if delta > delay:
			if not _rates.has(wid):
				_rates[wid] = profile(wid,p.weapon_augments_for(wid)).recovery
			charges[wid] = minf(100.0,energy(wid)+_rates[wid]*(delta-delay))
		if energy(wid) >= 100.0:
			reload_locks.erase(wid)
		bag.ammo_left = floori(energy(wid))
		if wid == p.weapon_id:
			p.ammo_left = bag.ammo_left
	combat.tick(delta)
	supports.tick(delta)


func button_slot(left: bool, right: bool) -> int:
	if left and not _down[0]:
		_priority = 0
	if right and not _down[1]:
		_priority = 1
	_down[0] = left
	_down[1] = right
	if left and right:
		return _priority
	return 0 if left else (1 if right else -1)


func actions(delta: float) -> void:
	if Input.is_action_just_pressed("dash"):
		p._try_dash()
	moving = move_input.length() > 0.12
	var slot := button_slot(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT),Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT))
	var touch = p._touch_controls()
	if touch != null:
		slot = touch.fire_slot()
	elif p.stick_aim() != Vector2.ZERO:
		slot = 0
		for pad in Input.get_connected_joypads():
			if Input.is_joy_button_pressed(pad,JOY_BUTTON_RIGHT_SHOULDER):
				slot = 1
	p.facing = p.get_aim_dir()
	fire_slot(slot,delta,p.facing)


func fire_slot(slot: int, delta: float, dir: Vector2) -> void:
	if slot == 1 and p.weapons_picked_count < 2:
		if not _hint:
			notify_hit("한 자루 도전 중입니다" if Loadout.trial == "solo" else "레벨업에서 두 번째 무기를 선택하세요")
			_hint = true
		slot = 0 if _down[0] else -1
	if slot >= 0:
		select_slot(slot)
	trigger(delta,slot >= 0,dir)


func trigger(delta: float, wants: bool, dir: Vector2) -> void:
	if p.dash_left > 0 or p.weapon_id not in Cards.WEAPONS or (not wants and charge < 0):
		_interrupt()
		return
	if p.attack_cooldown_left > 0.00001:
		return
	var w: Dictionary = p._current_weapon()
	if not can_fire(w):
		_interrupt()
		return
	if w.mods.has("charge"):
		if wants:
			charge = clampf(maxf(0.0,charge)+delta/0.7,0,1)
			return
		w.damage *= 1.0+1.6*charge
		charge = -1.0
	if Loadout.trial == "blood":
		p.take_damage(0.8,true,"피의 계약")
		if not p.alive:
			return
	shoot(w,dir.normalized())


func shoot(w: Dictionary, dir: Vector2) -> void:
	if not can_fire(w) or p.attack_cooldown_left > 0.00001:
		return
	charges[w.id] = maxf(0,energy(w.id)-w.cost)
	# 다음 발의 소모량보다 적게 남아도 연사 탄약은 소진된 것으로 본다.
	if not w.mods.has("charge") and charges[w.id]+0.00001 < w.cost:
		reload_locks[w.id] = true
	waits[w.id] = w.delay
	_rates[w.id] = w.recovery
	p.ammo_left = floori(charges[w.id])
	p.attack_cooldown_left = w.cooldown / maxf(0.2,p.attack_speed_mul)
	p.attack_count += 1
	p._trait_shots += 1
	p.facing = dir
	if w.mods.has("pulse") and p._trait_shots%3 == 0:
		w.damage *= 2.5
	if w.mods.has("tracer") and p._trait_shots%4 == 0:
		w.damage *= 2.0
	SpriteBank.cue(p,"attack")
	p._kick_weapon_recoil()
	Sfx.elemental(w.element_id)
	if w.element_id == "frost":
		_spray = w.mods
		_spray_at = p.global_position + dir*w.range
	combat.fire(w,dir)
	supports.on_shot(w,dir)
	p._refresh_ammo_label()
