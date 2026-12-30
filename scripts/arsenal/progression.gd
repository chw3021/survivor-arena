extends RefCounted
## 정규전과 연습에서 같은 카드·장비·강화 규칙을 공유한다.
const Cards := preload("res://scripts/arsenal/catalog.gd")
var p
var common := {"vitality":0}
var ranks := {}
var milestones := {}
var target := ""
var grade := 0
var choosing_track := false
var reserve_offered := false
var timed := false


func _init(player) -> void:
	p = player


func start() -> void:
	timed = not Loadout.sandbox() or Loadout.lab_config.get("mode") == "growth"
	if not Loadout.sandbox():
		# 첫 레벨의 해금 무기 선택 또는 이어하기에서 장비가 결정된다.
		return
	p._pending_passive_picks = 0
	p._pending_levels.clear()
	p._offer_kinds.clear()
	if Loadout.lab_config.is_empty():
		p._equip_run_weapon(Loadout.practice)
		return
	for wid in Loadout.lab_config.weapons:
		p._equip_run_weapon(wid)
		for id in Loadout.lab_config.build.get(wid, []):
			if not str(id).is_empty():
				install(id)
	p.lab.select_slot(0,false)
	schedule()
	p.stats_changed.emit()


func rank_of(wid: String, key: String) -> int:
	if key == "vitality":
		return common.vitality
	return ranks.get(wid,{}).get(key,0)


func count_for(wid: String) -> int:
	var total := 0
	for n in ranks.get(wid,{}).values():
		total += n
	return total


func fills_for(wid: String) -> Array:
	var result := tiers(p.weapon_augments_for(wid))
	var count := count_for(wid)
	for k in 3:
		if result[k]:
			result[k] += clampi(count-3*k,0,3)
	return result


func can_upgrade(wid: String) -> bool:
	var count := count_for(wid)
	if not p._owns_weapon(wid) or count >= 9:
		return false
	return not timed or fills_for(wid)[floori(count/3.0)] > 0


func snapshot() -> Dictionary:
	return {"version":2,"common":common.duplicate(),"ranks":ranks.duplicate(true),"milestones":milestones.duplicate(true),
		"reserve":reserve_offered,"cooldown":p.attack_cooldown_left,"energy":p.lab.charges.duplicate(),
		"delay":p.lab.waits.duplicate(),"support":p.lab.supports.cooldowns.duplicate()}


func restore(saved: Dictionary) -> void:
	var old: Dictionary = saved.common if saved.get("common") is Dictionary else {}
	common.vitality = clampi(int(old.get("vitality",0)),0,10)
	reserve_offered = saved.get("reserve") == true
	p.attack_cooldown_left = clampf(float(saved.get("cooldown",0)),0,10)
	var legacy: bool = saved.get("version",0) != 2
	if not legacy:
		milestones = saved.get("milestones",{})
		p.lab.supports.cooldowns = saved.get("support",{})
	else:
		p.lab.supports.migrate()
	for wid in p.equipped_weapon_ids():
		if wid not in Cards.WEAPONS:
			continue
		var bag: Dictionary = p.weapon_bags[wid]
		ranks[wid] = {}
		var values: Dictionary = old if legacy else saved.get("ranks",{}).get(wid,{})
		for key in ["power","speed","reach","reload"]:
			ranks[wid][key] = clampi(int(values.get(key,0)),0,9-count_for(wid))
		if legacy:
			var replacements := {}
			for id in bag.augments:
				var k: int = Cards.OLD_GRADE.get(id,Cards.BANDS.find(AugmentCatalog.get_by_id(id).get("tier","")))
				if k >= 0:
					replacements[_pool(wid,Cards.BANDS[k])[0]] = 1
					ranks[wid].power += maxi(0,3*k-count_for(wid))
			bag.augments = replacements
			bag.stats_ranks = {}
			bag.stat_bonus_pct = {}
		bag.capacity = 100
		bag.reload_left = 0.0
		bag.reload_total = 0.0
		p.lab.charges[wid] = clampf(float(saved.get("energy",{}).get(wid,100)),0,100)
		p.lab.waits[wid] = clampf(float(saved.get("delay",{}).get(wid,0)),0,1)
		bag.ammo_left = floori(p.lab.charges[wid])


func add_second(wid: String) -> void:
	p.weapon_bags[p.weapon_id].cooldown = p.attack_cooldown_left
	p._equip_run_weapon(wid)
	p.attack_cooldown_left = 0.0
	p.lab.select_slot(0,false)


func allowed(id: String) -> bool:
	if id.begins_with("weapon:"):
		var wid := id.trim_prefix("weapon:")
		return ((not Loadout.sandbox() or timed) and wid in Cards.WEAPONS and
			(Loadout.sandbox() or wid not in Loadout.locked_weapons()) and
			p.weapons_picked_count < 2 and not p._owns_weapon(wid) and
			(p.weapons_picked_count == 0 or Loadout.trial != "solo"))
	if not Cards.cards.has(id):
		return false
	var d: Dictionary = Cards.cards[id]
	match d.kind:
		"lab_track":
			return false
		"lab_stat":
			return common.vitality < 10 if d.weapon == "" else can_upgrade(d.weapon)
		"augment":
			return p._owns_weapon(d.weapon) and id in _pool(d.weapon, d.tier)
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
	if wid == p.weapon_id:
		p._load_weapon_bag(wid)
	p.lab._rates.erase(wid)
	p.stats_changed.emit()


func tiers(traits: Dictionary) -> Array:
	var out := [0,0,0]
	for id in traits:
		if not Cards.cards.has(id):
			continue
		var card: Dictionary = Cards.cards[id]
		out[Cards.BANDS.find(card.tier)] = 1
	return out


func schedule(_force := false) -> void:
	if not timed or p.choosing_passive or not p.alive or Game.cleared or "lab" in p._offer_kinds:
		return
	var guns: Array = p.equipped_weapon_ids()
	if guns.is_empty() or guns[0] not in Cards.WEAPONS:
		return
	for minute in [3,6,9]:
		if Game.elapsed >= minute*60 and not milestones.has(minute):
			milestones[minute] = {"supports":p.passives.size()}
			for wid in guns:
				milestones[minute][wid] = count_for(wid)
	for k in 3:
		for wid in guns:
			if count_for(wid) >= k*3 and not tiers(p.weapon_augments_for(wid))[k]:
				grade = k
				target = wid
				p._offer_kinds.push_front("lab")
				p._pending_passive_picks += 1
				return
	if not reserve_offered and Game.elapsed >= 55 and guns.size() == 1 and Loadout.trial != "solo":
		reserve_offered = true
		p._offer_kinds.push_front("reserve")
		p._pending_passive_picks += 1


func can_defer() -> bool:
	return false


func defer_silver() -> void:
	pass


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


func _pool(wid: String, band: String) -> Array[String]:
	return Cards.pool(wid, band, Loadout.trial, Callable() if Loadout.sandbox() else Loadout.has_reward)


func alternatives() -> Array[String]:
	return _pool(target, Cards.BANDS[grade])


func timed_offer(previous: Array = []) -> Array[String]:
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
		if Loadout.trial == "grounded":
			out.erase("spore_pack")
	for id in p.passives:
		if not p.passive_augments.has("tune_"+id):
			out.append("tune_"+id)
	return out


func _band(id: String) -> String:
	var card: Dictionary = Cards.cards.get(id,{})
	if card.get("kind") == "lab_stat" and card.weapon != "":
		return Cards.BANDS[mini(2,floori(count_for(card.weapon)/3.0))]
	return card.get("tier","silver")


func _weighted(pool: Array[String], count: int, previous: Array, out: Array[String]) -> void:
	# 재추첨은 새 카드부터 뽑고 같은 무기의 후속 후보는 절반씩 감산한다.
	var shown := {}
	for id in out:
		var owner: String = Cards.cards.get(id,{}).get("weapon","")
		if owner != "":
			shown[owner] = 1
	for repeated in [false,true]:
		var weights := {}
		for id in pool:
			if (id in previous) != repeated:
				continue
			var owner: String = Cards.cards.get(id,{}).get("weapon","")
			weights[id] = AugmentCatalog.OFFER_WEIGHT[_band(id)] * pow(0.5,shown.get(owner,0))
		while out.size() < count and not weights.is_empty():
			var pick := AugmentCatalog._draw_equipment(weights)
			out.append(pick)
			weights.erase(pick)
			var owner: String = Cards.cards.get(pick,{}).get("weapon","")
			if owner != "":
				shown[owner] = shown.get(owner,0)+1
				for id in weights:
					if Cards.cards.get(id,{}).get("weapon","") == owner:
						weights[id] *= 0.5


func ordinary(count: int, chest := false, previous: Array = []) -> Array[String]:
	if p.weapons_picked_count == 0:
		return _draw(_weapons(),count,previous)
	var pool := _support_choices(chest)
	var out: Array[String] = []
	if chest and timed:
		for wid in p.equipped_weapon_ids():
			var owned: Dictionary = p.weapon_augments_for(wid)
			for id in owned:
				for other in _pool(wid,Cards.cards[id].tier):
					if other not in owned:
						pool.append(other)
	elif not _weapons().is_empty():
		out.append_array(_draw(_weapons(),1,previous))
	if not chest or pool.is_empty():
		var stats: Array[String] = []
		for wid in p.equipped_weapon_ids():
			for key in ["power","speed","reach","reload"]:
				var id := "lab:%s:%s" % [wid,key]
				if allowed(id):
					stats.append(id)
		if stats.any(func(id): return _band(id) == "silver"):
			_weighted(stats,out.size()+1,previous,out)
			stats.erase(out.back())
		if allowed("lab:vitality"):
			pool.append("lab:vitality")
		pool.append_array(stats)
	_weighted(pool,count,previous,out)
	if out.is_empty():
		out.append(AugmentCatalog.heal_choice_id())
	return out


func reserve() -> Array[String]:
	var out := _draw(_weapons(), 1 if Loadout.ascended(6) else 2)
	out.append(AugmentCatalog.heal_choice_id())
	return out


func grant(id: String) -> void:
	var d: Dictionary = Cards.cards[id]
	if not allowed(id):
		return
	if d.kind == "augment":
		install(id)
	elif d.stat_key == "vitality":
		common.vitality += 1
		p.max_hp += 8
		p.heal(8)
	else:
		if not ranks.has(d.weapon):
			ranks[d.weapon] = {}
		ranks[d.weapon][d.stat_key] = rank_of(d.weapon,d.stat_key)+1
		p.lab._rates.erase(d.weapon)
