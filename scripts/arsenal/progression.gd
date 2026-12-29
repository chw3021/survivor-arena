extends RefCounted
## 전투 시각에 따라 등급 기회를 한 번씩 열고, 일반 레벨 보상과 같은 대기열을 쓴다.
const Cards := preload("res://scripts/arsenal/catalog.gd")
const AT := [90.0, 150.0, 240.0, 330.0]
var p
var common := {"power":0,"speed":0,"reload":0,"reach":0,"vitality":0}
var target := ""
var grade := 0
var choosing_track := false
var reserve_offered := false
var _last_upgrade := -100.0
var _deferred_until := {}
var _solo_bonuses := 0
var _track_choices: Array[String] = []


func _init(player) -> void:
	p = player


func start() -> void:
	p._pending_passive_picks = 0
	p._pending_levels.clear()
	p._offer_kinds.clear()
	for wid in Loadout.lab_config.weapons:
		p._equip_run_weapon(wid)
		for id in Loadout.lab_config.build.get(wid, []):
			if not str(id).is_empty():
				install(id)
		# 자유 조합과 사격장은 골드의 탄창 변경까지 반영한 상태로 시작한다.
		if Loadout.lab_config.mode != "growth":
			p.ammo_left = p._current_weapon().ammo
			p._save_active_weapon_bag()
	p.lab.activate(false)
	schedule()
	p.stats_changed.emit()


func add_second(wid: String) -> void:
	p.weapon_bags[p.weapon_id].cooldown = p.attack_cooldown_left
	p._equip_run_weapon(wid)
	p.attack_cooldown_left = 0.0
	# 이미 사용 중인 자세는 첫 번째 총을 계속 사용한다.
	p.lab.rest_slot = 1 if p.lab.moving else 0
	p.lab.activate(false)


func allowed(id: String) -> bool:
	if id.begins_with("weapon:"):
		var wid := id.trim_prefix("weapon:")
		return (Loadout.lab_config.mode == "growth" and wid in Cards.WEAPONS and
			p.weapons_picked_count < 2 and not p._owns_weapon(wid) and Loadout.trial != "solo")
	if not Cards.cards.has(id):
		return false
	var d: Dictionary = Cards.cards[id]
	match d.kind:
		"lab_track":
			return choosing_track and id in _track_choices
		"lab_stat":
			return common[id.trim_prefix("lab:")] < 10
		"augment":
			return p._owns_weapon(d.weapon) and id in Cards.pool(d.weapon, d.tier, Loadout.trial, Loadout.has_reward)
	return false


func install(id: String) -> void:
	if not allowed(id):
		return
	var card: Dictionary = Cards.cards[id]
	var wid: String = card.weapon
	p._save_active_weapon_bag()
	var bag: Dictionary = p.weapon_bags[wid]
	var traits: Dictionary = bag.augments
	for old in traits.keys():
		if Cards.cards[old].tier == card.tier:
			traits.erase(old)
	traits[id] = 1
	if wid == p.weapon_id:
		p.lab._interrupt()
	var fills := tiers(traits)
	bag.meta_completed = 2 if fills[2] else (1 if fills[1] else 0)
	bag.trait_taken = true
	var cap: int = p.lab.profile(wid,traits,false).ammo
	# 실버 선택 시에만 새 탄창을 지급한다.
	bag.capacity = cap
	if card.tier == "silver":
		bag.ammo_left = cap
		bag.reload_left = 0.0
		bag.reload_total = 0.0
		bag.magazine_shots = 0
	else:
		bag.ammo_left = mini(cap, bag.ammo_left)
	if wid == p.weapon_id:
		p._load_weapon_bag(wid)
	p.stats_changed.emit()


func tiers(traits: Dictionary) -> Array:
	var out := [0,0,0]
	for id in traits:
		var card: Dictionary = Cards.cards[id]
		out[Cards.BANDS.find(card.tier)] = 1
	return out


func _queue() -> void:
	p._offer_kinds.append("lab")
	p._pending_passive_picks += 1


func schedule(force := false) -> void:
	if Loadout.lab_config.mode != "growth" or p.choosing_passive or p._pending_passive_picks > 0 or not p.alive or Game.cleared:
		return
	var guns: Array = p.equipped_weapon_ids()
	if guns.is_empty() or guns[0] not in Cards.WEAPONS:
		return
	var now := Game.elapsed * (2.0 if Loadout.trial in Loadout.CHALLENGES else 1.0)
	if Loadout.trial == "solo" and _solo_bonuses < 2 and now >= AT[2*_solo_bonuses+1] and Game.elapsed-_last_upgrade >= 10.0:
		_solo_bonuses += 1
		_last_upgrade = Game.elapsed
		p._offer_kinds.append("solo_support")
		p._pending_passive_picks += 1
		return
	for k in 3:
		var eligible: Array[String] = []
		var waiting := false
		for wid in guns:
			if not force and k == 0 and _deferred_until.get(wid,0.0) > Game.elapsed:
				waiting = true
				continue
			if not tiers(p.weapon_augments_for(wid))[k]:
				eligible.append(wid)
		if eligible.is_empty():
			if waiting:
				return
			continue
		if k > 0:
			var i := (k-1) * 2 + guns.size() - eligible.size()
			if not force and (now < AT[i] or Game.elapsed - _last_upgrade < 10.0):
				break
		grade = k
		target = eligible[0]
		choosing_track = k > 0 and eligible.size() > 1
		_track_choices.clear()
		if choosing_track:
			for wid in eligible:
				_track_choices.append("lab:choose_" + wid)
		_queue()
		return
	if not reserve_offered and now >= 60 and guns.size() == 1 and Loadout.trial != "solo":
		reserve_offered = true
		p._offer_kinds.append("reserve")
		p._pending_passive_picks += 1


func can_defer() -> bool:
	return p._active_offer_kind == "lab" and grade == 0 and not _deferred_until.has(target)


func defer_silver() -> void:
	if can_defer() and p.choosing_passive:
		_deferred_until[target] = Game.elapsed + 10.0
		p._close_offer()


func solo_offer() -> Array[String]:
	var out := _draw(_support_choices(),2)
	out.append(AugmentCatalog.heal_choice_id())
	return out


func title() -> String:
	var band := AugmentCatalog.band_short(Cards.BANDS[grade])
	if choosing_track:
		return "%s  ·  먼저 강화할 무기" % band
	return "%s  ·  %s %s" % [WeaponCatalog.get_by_id(target).name,band,["발사 방식","연계 기능","최종 개조"][grade]]


func _draw(pool: Array[String], count: int, previous: Array = []) -> Array[String]:
	var fresh: Array[String] = []
	var seen: Array[String] = []
	for id in pool:
		if id in previous:
			seen.append(id)
		else:
			fresh.append(id)
	fresh.shuffle()
	seen.shuffle()
	fresh.append_array(seen)
	fresh.resize(mini(count, fresh.size()))
	return fresh


func alternatives() -> Array[String]:
	return Cards.pool(target, Cards.BANDS[grade], Loadout.trial, Loadout.has_reward)


func timed_offer(previous: Array = []) -> Array[String]:
	if choosing_track:
		return _track_choices.duplicate()
	return _draw(alternatives(), 2 if Loadout.ascended(6) else 3, previous)


func _weapons() -> Array[String]:
	var out: Array[String] = []
	for wid in Cards.WEAPONS:
		if allowed("weapon:" + wid):
			out.append("weapon:" + wid)
	return out


func _support_choices(upgrades_only := false) -> Array[String]:
	var out: Array[String] = []
	if Loadout.trial == "silent":
		return out
	if not upgrades_only and not p._passive_slot_full():
		out.append_array(AugmentCatalog.support_acquisitions(p.passives))
	for id in p.passives:
		var completed: int = p._ensure_support_meta(id).completed
		if completed < 3:
			out.append_array(AugmentCatalog._filter_passive_augments_for(id,Cards.BANDS[completed],p.passive_augments))
	return out


func ordinary(count: int, chest := false, previous: Array = []) -> Array[String]:
	var pool := _support_choices(chest)
	var out: Array[String] = []
	if chest:
		# 상자에서는 이미 고른 등급의 특성만 바꿀 수 있다.
		for wid in p.equipped_weapon_ids():
			var owned: Dictionary = p.weapon_augments_for(wid)
			for id in owned:
				for other in Cards.pool(wid, Cards.cards[id].tier, Loadout.trial, Loadout.has_reward):
					if other not in owned:
						pool.append(other)
	elif not _weapons().is_empty():
		out.append_array(_draw(_weapons(),1,previous))
	if chest and pool.is_empty():
		pool = _support_choices()
	if not chest or pool.is_empty():
		var stats: Array[String] = []
		for key in Cards.COMMON:
			if allowed("lab:" + key):
				stats.append("lab:" + key)
		if out.size() < count and stats.size() > 0:
			var selected := _draw(stats,1,previous)[0]
			out.append(selected)
			stats.erase(selected)
		pool.append_array(stats)
	out.append_array(_draw(pool,count-out.size(),previous))
	if out.is_empty():
		out.append(AugmentCatalog.heal_choice_id())
	return out


func reserve() -> Array[String]:
	var out := _draw(_weapons(), 1 if Loadout.ascended(6) else 2)
	out.append(AugmentCatalog.heal_choice_id())
	return out


func grant(id: String) -> void:
	var d: Dictionary = Cards.cards[id]
	match d.kind:
		"lab_track":
			target = d.weapon
			choosing_track = false
			_queue()
		"lab_stat":
			var key := id.trim_prefix("lab:")
			common[key] += 1
			if key == "vitality":
				p.max_hp += 8
				p.heal(8)
		"augment":
			install(id)
			if p._active_offer_kind == "lab":
				_last_upgrade = Game.elapsed
