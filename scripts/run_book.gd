extends RefCounted

const Catalog := preload("res://scripts/synergy_catalog.gd")
var synergies := {}
const HISTORY := "user://battles.dat"
const AUTO := "user://autosave.dat"
const SLOT := "user://expedition.dat"
const PLAYER_FIELDS := [
	"global_position", "blessings", "move_speed", "max_hp", "hp",
	"level", "xp", "xp_to_next", "_xp_fraction",
	"weapon_id", "active_weapon_slot", "weapons_picked_count", "weapon_slots", "weapon_bags",
	"weapon_picked", "passives", "passive_tiers", "passive_augments", "passive_meta",
	"support_stat_bonus", "shield_left", "buff_as_left", "buff_ms_left", "attack_speed_mul",
	"move_speed_mul", "dash_cd_left", "_bomb_support_cd", "_auto_mine_cd", "_sniper_support_cd",
	"_turret_cd", "_orbit_cd", "_drone_cd", "_tesla_cd", "_mortar_cd",
	"attack_count", "magazine_count",
]
const RULES := ["stage", "trial", "perk", "spawn_mul", "enemy_speed_mul", "player_speed_mul", "hp_mul", "xp_mul", "map_scale", "indoor_structures"]
const SPAWN := ["_wave", "_wave_timer", "_pattern_timer", "_spawn_timer", "_spawn_count"]
var recovered := {}
var records := {}
var favorites := []
var range_log := []
var auto_owned := false
var resuming_auto := false
var history: Array = []
var best := {}
var pending := {}
var old_rules := {}
var stats := {}
var last := {}
var active_slot := false


func _init() -> void:
	var book := read_data(HISTORY)
	Catalog.merge_records(synergies,book.get("synergies",{}))
	records = book.get("records", {})
	favorites = book.get("favorites", [])
	history = book.get("history", [])
	best = book.get("best", {})
	reset()


func reset() -> void:
	auto_owned = false
	stats = {"timeline": [], "hits": [], "damage": {}, "max": 0.0, "received": 0.0, "healed": 0.0, "cause": ""}
	last = {}
	active_slot = false


func discover(key: String, grade: int) -> void:
	if not Loadout.records_enabled() or key not in Catalog.data.combos:
		return
	var seen: Dictionary = stats.get_or_add("links",{})
	seen[key] = true
	var entry: Dictionary = synergies.get(key,{"grade":-1,"wins":0,"peak":0.0,"joint":false})
	if entry.grade < grade:
		entry.grade = grade
		synergies[key] = entry
		if not save_history():
			stats.save_failed = true


func synergy_hit(key: String, amount: float) -> void:
	if not Loadout.records_enabled() or not synergies.has(key):
		return
	synergies[key].peak = maxf(synergies[key].get("peak",0.0), amount)


func hit(source: String, amount: float) -> void:
	stats.damage[source] = stats.damage.get(source, 0.0) + amount
	stats.max = maxf(stats.max, amount)


func sample(p, final := false) -> void:
	var points: Array = stats.get_or_add("timeline",[])
	var t := int(Game.elapsed)
	if not points.is_empty():
		var previous := int(points.back()[0])
		if not final and t < previous+30:
			return
		if t == previous:
			points.pop_back()
	points.append([t,Game.kills,p.level])
	if points.size() > 240:
		points.pop_front()


func finish(p, won: bool) -> Dictionary:
	if not last.is_empty():
		return last
	var build := []
	if Loadout.bonus(Loadout.perk):
		build.append(Loadout.reward_name(Loadout.perk))
	for id in p.blessings:
		build.append("축복   /   %s × %d" % [AugmentCatalog.get_by_id(id).name, p.blessings[id]])
	for key in (p.lab.growth.common if p.lab else {}):
		var rank: int = p.lab.growth.common[key]
		if rank > 0:
			build.append("%s × %d" % [AugmentCatalog.LabCards.COMMON[key][0],rank])
	for w in p.equipped_weapon_ids():
		var traits := []
		for a in p.weapon_augments_for(w):
			traits.append(AugmentCatalog.get_by_id(a).name)
		if p.lab:
			for stat in p.lab.growth.ranks.get(w,{}):
				var n: int = p.lab.growth.rank_of(w,stat)
				if n > 0:
					traits.append("%s × %d" % [AugmentCatalog.LabCards.COMMON[stat][0],n])
		for a in p.weapon_stats_for(w).ranks:
			traits.append("%s +%d%s" % [AugmentCatalog.get_by_id(a).name, roundi(p.weapon_stat_total_pct(w, a)*100),"발" if a == "stat_ammo" else "%"])
		build.append(WeaponCatalog.get_by_id(w).name + "   /   " + " · ".join(traits))
	for id in p.passives:
		var traits := []
		for a in p.passive_augments:
			var d := AugmentCatalog.get_by_id(a)
			if d.get("support") == id:
				traits.append(d.name)
		for k in p.support_stat_bonus.get(id, {}):
			traits.append("%s +%d%%" % [{"dmg":"화력","cd":"주기","area":"범위"}.get(k, k), roundi(p.support_stat_total_pct(id, k)*100)])
		build.append(AugmentCatalog.get_by_id(id).name + "   /   " + " · ".join(traits))
	for pair in stats.get("links",{}):
		if pair in Catalog.data.combos:
			var combo: Dictionary = Catalog.data.combos[pair]
			build.append("%s   /   %s" % [combo.name,combo.skill])
			if won and pair in synergies and Loadout.records_enabled():
				synergies[pair].wins += 1
	sample(p,true)
	last = stats.duplicate(true)
	last.hits = recent_hits()
	last.merge({"build": build, "won": won, "mode": Game.mode_title(), "series": Game.series, "code": Game.code, "rounds": Game.round_no, "stamp": Time.get_unix_time_from_system(), "kills": Game.kills, "level": p.level, "time": int(Game.elapsed)})
	if not Loadout.records_enabled():
		return last
	for w in WeaponCatalog.pickable_ids():
		if stats.damage.get(w, 0) > best.get(w, 0):
			best[w] = stats.damage[w]
	history.push_front(last)
	if history.size() > 20:
		history.pop_back()
	var key: String = last.mode
	var score: Dictionary = records.get(key, {"kills":0,"time":0,"clear_time":0,"rounds":0})
	for k in ["kills","time","rounds"]:
		score[k] = maxi(score[k],last[k])
	if won and score.clear_time == 0:
		score.clear_time = last.time
	elif won:
		score.clear_time = mini(score.clear_time,last.time)
	records[key] = score
	if not save_history():
		last["save_failed"] = true
	if active_slot:
		discard(SLOT)
	if auto_owned:
		discard(AUTO)
	return last


func recent_hits() -> Array:
	var hits: Array = stats.get("hits",[])
	return hits.filter(func(h): return h[0] >= Game.elapsed - 10.0)


func hurt(cause: String, amount: float) -> void:
	stats.hits = recent_hits()
	stats.hits.append([Game.elapsed, cause, amount])


func save_history() -> bool:
	return write_data(HISTORY, {"history":history,"best":best,"favorites":favorites,"records":records,"synergies":synergies})


func discard(path: String) -> void:
	recovered.erase(path)
	for suffix in ["",".bak",".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)


func read_data(path: String) -> Dictionary:
	recovered.erase(path)
	for suffix in ["",".bak",".tmp"]:
		var data := read_one(path+suffix)
		if data.is_empty():
			continue
		if valid_history(data) if path == HISTORY else valid_slot(data):
			if suffix != "":
				recovered[path] = suffix
			if path == HISTORY:
				migrate_history(data)
			else:
				migrate_weapons(data)
				_migrate_field(data)
				_migrate_schedule(data)
			return data
	return {}


## 기기 내 전투 기록과 다른 기기에서 가져온 저장 코드에 같은 변환을 적용한다.
func migrate_history(data: Dictionary) -> void:
	const OLD_NAME := "승" + "천 "
	var scores_by_weapon: Dictionary = data.get("best",{})
	var old_best = scores_by_weapon.get("machine_gun")
	var rifle_best = scores_by_weapon.get("assault_rifle",0)
	if typeof(old_best) in [TYPE_INT,TYPE_FLOAT] and typeof(rifle_best) in [TYPE_INT,TYPE_FLOAT] and is_finite(old_best):
		scores_by_weapon.assault_rifle = maxf(old_best,rifle_best)
		scores_by_weapon.erase("machine_gun")
	for record in data.get("history", []) + data.get("favorites", []):
		record.erase("gold")
		record.mode = str(record.mode).replace(OLD_NAME, "심연 ")
	var scores: Dictionary = data.get("records", {})
	for old_key in scores.keys():
		var key := str(old_key).replace(OLD_NAME, "심연 ")
		if key == old_key or not scores[old_key] is Dictionary:
			continue
		var old: Dictionary = scores[old_key]
		scores.erase(old_key)
		if not scores.get(key) is Dictionary:
			scores[key] = old
			continue
		# 구 명칭과 새 명칭 기록이 공존하면 가장 빠른 승리와 나머지 최고치를 합친다.
		for stat in ["kills", "time", "rounds", "clear_time"]:
			var value = old.get(stat)
			var current = scores[key].get(stat, 0)
			if typeof(value) not in [TYPE_INT, TYPE_FLOAT] or typeof(current) not in [TYPE_INT, TYPE_FLOAT]:
				continue
			if value > 0 and (current <= 0 or (value < current if stat == "clear_time" else value > current)):
				scores[key][stat] = value


func migrate_weapons(data: Dictionary) -> void:
	var player: Dictionary = data.player
	var bags: Dictionary = player.weapon_bags
	var stats_in_run: Dictionary = data.stats
	# 예전 두 자동화기를 모두 장착한 경우에도 슬롯, 계열과 강화 단계를 보존한다.
	var both: bool = "machine_gun" in player.weapon_slots and "assault_rifle" in player.weapon_slots
	var replacement := "shotgun" if both else "assault_rifle"
	if "machine_gun" in player.weapon_slots:
		player.weapon_slots[player.weapon_slots.find("machine_gun")] = replacement
		if player.weapon_id == "machine_gun":
			player.weapon_id = replacement
		var bag: Dictionary = bags.get("machine_gun",{})
		if both:
			var shotgun := {"silver":"sg_frag","gold":"sg_auto","prism":"sg_split"}
			var converted := {}
			for old in bag.get("augments",{}):
				var card := AugmentCatalog.get_by_id(AugmentCatalog.LEGACY_TRAITS.get(old,old))
				if card.get("tier","") in shotgun:
					converted[shotgun[card.tier]] = true
			bag.augments = converted
		bags[replacement] = bag
	bags.erase("machine_gun")
	for bag in bags.values():
		var traits: Dictionary = bag.get("augments",{})
		for old in traits.keys():
			if old in AugmentCatalog.LEGACY_TRAITS:
				traits[AugmentCatalog.LEGACY_TRAITS[old]] = traits[old]
				traits.erase(old)
	var damage: Dictionary = stats_in_run.damage
	if damage.has("machine_gun"):
		damage[replacement] = damage.get(replacement,0.0) + damage.machine_gun
		damage.erase("machine_gun")
	if stats_in_run.get("links") is Dictionary:
		var links := {}
		for raw in stats_in_run.links:
			var id := Catalog.record_key(str(raw))
			if not id.is_empty():
				links[id] = true
		stats_in_run.links = links
	stats_in_run.erase("joints")


func _migrate_field(data: Dictionary) -> void:
	# 이전 다섯 시설 중 제단·상자·신전의 위치와 남은 대기 시간을 그대로 옮긴다.
	var field: Dictionary = data.field
	if field.sites.size() == 5:
		field.sites = [field.sites[0], field.sites[1], field.sites[4]]
		var timers: Array = field.get("cooldowns", [])
		field.cooldowns = timers.slice(0, 2)
		if timers.size() >= 5:
			field.cooldowns.append(timers[4])
	data.player.erase("gold")
	data.stats.erase("gold")
	field.loot = field.get("loot", []).filter(func(item): return item.kind != "gold")


func _migrate_schedule(data: Dictionary) -> void:
	if data.get("rules_version", 1) == 3 or data.get("series", "") != "" or data.rules.trial in Loadout.CHALLENGES:
		return
	var standalone: bool = data.rules.trial in Loadout.ASCENSIONS and data.get("progression_rate", 0.0) != 1.0
	if standalone:
		# 분리 모드에서는 메뉴에 저장된 전장과 특성을 쓰지 않았다.
		data.rules.stage = "oval"
		data.rules.map_scale = 1.0
		data.rules.indoor_structures = true
		data.rules.perk = ""
	# 구 심연 압축판은 이미 10분이었다. 30분 저장만 같은 진행률로 옮긴다.
	if not standalone or data.get("progression_rate") != 3.0:
		var ratio := Game.BOSS_TIME_SEC / Game.LONG_RUN_SEC
		data.time *= ratio
		for key in ["timeline", "hits"]:
			for entry in data.stats.get(key, []):
				entry[0] *= ratio
	data.field.next = mini(Game.MID_BOSS_COUNT, floori(data.time / Game.MID_BOSS_INTERVAL))


func valid_history(data: Dictionary) -> bool:
	if not data.get("best") is Dictionary or not data.get("records",{}) is Dictionary:
		return false
	for items in [data.get("history"),data.get("favorites",[])]:
		if not items is Array:
			return false
		for entry in items:
			if not entry is Dictionary or not entry.get("damage") is Dictionary or not entry.get("build") is Array:
				return false
			if not valid_timeline(entry.get("timeline",[])):
				return false
			for k in ["time","mode","level","kills","won","max","received","healed","cause"]:
				if not entry.has(k):
					return false
	return true


func valid_timeline(points) -> bool:
	if not points is Array or points.size() > 240:
		return false
	var t := -1.0
	for pt in points:
		if not pt is Array or pt.size() != 3:
			return false
		for v in pt:
			if typeof(v) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(v) or v < 0:
				return false
		if pt[0] <= t:
			return false
		t = pt[0]
	return true


func _valid_attack(record, flying: bool) -> bool:
	if not record is Dictionary or not record.get("path") is Vector2 or not record.path.is_finite():
		return false
	if record.get("kind") not in ["dash","shot","shell","pull","explode"]:
		return false
	if flying and (record.kind not in ["shot","shell"] or not record.get("global_position") is Vector2):
		return false
	for key in ["radius","damage","windup","charge","flight"]:
		var n = record.get(key)
		if typeof(n) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(n) or n < 0:
			return false
	return record.windup > 0 and record.charge <= record.windup and (record.kind != "shot" or record.path != Vector2.ZERO)


func valid_slot(data: Dictionary) -> bool:
	for key in ["rules","field","player","spawn","stats"]:
		if not data.get(key) is Dictionary:
			return false
	for key in ["time","kills","final","center"]:
		if not data.has(key):
			return false
	if not data.field.get("sites") is Array or data.field.sites.size() not in [3, 5]:
		return false
	if not data.final is bool or not valid_timeline(data.stats.get("timeline",[])):
		return false
	if not data.stats.get("hits", []) is Array:
		return false
	for hit in data.stats.get("hits", []):
		if not hit is Array or hit.size() != 3 or typeof(hit[0]) not in [TYPE_FLOAT, TYPE_INT]:
			return false
	for n in [data.time,data.kills,data.field.get("guards"),data.field.get("progress"),data.field.get("next")]:
		if typeof(n) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(n) or n<0:
			return false
	var normal: bool = data.get("series", "") == "" and data.rules.get("trial") not in Loadout.CHALLENGES
	var limit := Game.MID_BOSS_COUNT if normal else Game.LONG_RUN_MIDS
	if data.field.next > limit or not data.field.get("cooldowns",[]) is Array:
		return false
	for seconds in data.field.get("cooldowns",[]):
		if typeof(seconds) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(seconds) or seconds<0:
			return false
	if not data.field.get("flights",[]) is Array:
		return false
	for attack in data.field.get("flights",[]):
		if not _valid_attack(attack, true):
			return false
	for group in ["enemies","loot"]:
		if not data.field.get(group,[]) is Array:
			return false
		for obj in data.field.get(group,[]):
			if not obj is Dictionary or not obj.get("global_position") is Vector2:
				return false
			if obj.has("windup") and not _valid_attack(obj.windup, false):
				return false
			for key in (["rank","archetype","hp"] if group=="enemies" else ["kind","amount","xp_tier"]):
				if not obj.has(key):
					return false
	if data.field.has("boss"):
		if not data.field.boss is Dictionary or not data.field.boss.get("global_position") is Vector2 or data.field.get("index") not in range(6):
			return false
	var others = data.field.get("other_bosses", [])
	if not others is Array or others.size() >= limit or (not others.is_empty() and (data.final or not normal)):
		return false
	for other in others:
		if not other is Dictionary or other.get("index") not in range(5) or not other.get("global_position") is Vector2:
			return false
		if not other.get("step") is int or other.step < 0:
			return false
		for key in ["hp", "max_hp"]:
			if typeof(other.get(key)) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(other[key]) or other[key] <= 0:
				return false
	for site in data.field.sites:
		if not site is Array or site.size() != 3 or not site[0] is bool or not site[1] is bool or not site[2] is Vector2:
			return false
	for section in [[data.rules,RULES],[data.player,PLAYER_FIELDS],[data.spawn,SPAWN]]:
		for key in section[0]:
			if not key in section[1] and not (key == "gold" and section[1] == PLAYER_FIELDS):
				return false
		for key in section[1]:
			if not key in section[0]:
				return false
	if not data.rules.stage in Loadout.STAGE_NAMES or not data.rules.trial in Loadout.TRIALS.keys()+[""]:
		return false
	if data.get("series","") not in Game.SERIES.keys()+[""] or not data.get("round_no",0) is int:
		return false
	if data.get("series") == "rush" and not data.round_no in range(6):
		return false
	if not data.player.global_position is Vector2 or not data.player.weapon_slots is Array or data.player.weapon_slots.size()!=2:
		return false
	if not data.get("arsenal",{}) is Dictionary:
		return false
	if not data.player.weapon_bags is Dictionary or not data.player.active_weapon_slot in [0,1]:
		return false
	for bag in data.player.weapon_bags.values():
		if not bag is Dictionary or not bag.get("stat_ids",[]) is Array:
			return false
		for key in ["augments","stats_ranks","stat_bonus_pct"]:
			if not bag.get(key,{}) is Dictionary:
				return false
	return data.stats.get("damage") is Dictionary and data.player.weapon_id is String and data.player.weapon_bags is Dictionary and data.center is Vector2


func read_one(path: String) -> Dictionary:
	if FileAccess.file_exists(path):
		var file := FileAccess.open(path, FileAccess.READ)
		if file:
			var data = file.get_var(false)
			if data is Dictionary and data.get("version") == 1:
				return data
	return {}


func write_data(path: String, data: Dictionary) -> bool:
	data.version = 1
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if not file:
		return false
	file.store_var(data, false)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok or read_one(path+".tmp") != data:
		return false
	var previous := read_one(path)
	var healthy: bool = valid_history(previous) if path==HISTORY else valid_slot(previous)
	if healthy and DirAccess.copy_absolute(path,path+".bak") != OK:
		return false
	return DirAccess.rename_absolute(path + ".tmp", path) == OK


func fields(obj, keys) -> Dictionary:
	var bag := {}
	for k in keys:
		bag[k] = obj.get(k)
	return bag


func apply_fields(obj, bag: Dictionary) -> void:
	for k in bag:
		obj.set(k, bag[k])


func suspend(scene, automatic := false) -> bool:
	var p = scene.player
	if scene.field.battle.transition > 0 or not p.alive or p.choosing_passive or p._pending_passive_picks > 0 or not Loadout.records_enabled():
		return false
	p._save_active_weapon_bag()
	if stats.has("links"):
		save_history()
	var rules := fields(Loadout, RULES)
	# 고정 전장도 메뉴의 슬라이더 값 대신 전투에 사용한 배율을 저장한다.
	rules.map_scale = WorldWrap.map_scale
	var ok := write_data(AUTO if automatic else SLOT, {
		"series":Game.series, "code":Game.code,"round_no":Game.round_no,"next_final":Game.next_final,
		"rules_version": 3, "rules": rules, "player": fields(p, PLAYER_FIELDS),
		"arsenal": p.lab.growth.snapshot(),
		"stats": stats, "time": Game.elapsed, "kills": Game.kills, "spawn": fields(scene.spawner, SPAWN),
		"field": scene.field.snapshot(), "final": Game.boss_phase, "center": scene._arena_center})
	if ok and automatic:
		auto_owned = true
	elif ok and auto_owned:
		discard(AUTO)
		auto_owned = false
	return ok


func prepare(automatic := false) -> bool:
	if Loadout.admin or not Loadout.lab_config.is_empty():
		return false
	resuming_auto = automatic
	pending = read_data(AUTO if automatic else SLOT)
	for key in ["rules","field","player","spawn","stats","time","kills","final","center"]:
		if not pending.has(key):
			pending = {}
			return false
	old_rules = fields(Loadout, RULES)
	Game.series = pending.get("series","")
	Game.code = pending.get("code","")
	if pending.get("rules_version", 1) == 1:
		# 구버전 챌린지와 추가 전투의 맵은 항상 100%였다.
		if not Game.series.is_empty() or pending.rules.trial in Loadout.CHALLENGES:
			pending.rules.map_scale = 1.0
		if is_equal_approx(pending.rules.enemy_speed_mul, 0.7):
			pending.rules.enemy_speed_mul = 1.0
		if is_equal_approx(pending.rules.player_speed_mul, 0.75):
			pending.rules.player_speed_mul = 1.0
	apply_fields(Loadout, pending.rules)
	return true


func restore(scene) -> void:
	var p = scene.player
	Game.round_no = pending.get("round_no",0)
	Game.next_final = pending.get("next_final", Game.LONG_RUN_SEC)
	stats = pending.stats
	Game.elapsed = pending.time
	Game.kills = pending.kills
	Game.kills_changed.emit(Game.kills)
	Game.time_changed.emit(Game.elapsed)
	p._offer_kinds.clear()
	p._pending_levels.clear()
	p._pending_passive_picks = 0
	apply_fields(p, pending.player)
	# 이전 저장의 후보 제한만 버리고 누적 보너스와 현재 등급의 선택은 보존한다.
	for bag in p.weapon_bags.values():
		bag.erase("locked_stat_ids")
	for state in p.passive_meta.values():
		state.erase("locked_stats")
	# 무기별 탄창 번호를 기록하기 전의 저장에는 현재 무기의 번호만 남아 있다.
	var active_bag: Dictionary = p._ensure_weapon_bag(p.weapon_id)
	if not active_bag.has("magazine_count"):
		active_bag.magazine_count = p.magazine_count
	p.lab.growth.restore(pending.get("arsenal",{}))
	p._load_weapon_bag(p.weapon_id)
	if pending.get("rules_version", 1) == 1 or (Loadout.ascended(2) and pending.rules.hp_mul != Loadout.hp_mul):
		# 이전 기본 이동 속도와 심연 체력 감소를 갱신하되 체력 비율과 축복은 유지한다.
		p.apply_run_tuning()
	else:
		p._sync_hp_bar()
	p.invincible_left = 2.5
	p.stats_changed.emit()
	apply_fields(scene.spawner, pending.spawn)
	Game.set_wave(scene.spawner._wave)
	if pending.final:
		Game.boss_phase = true
		var pos = p.global_position
		p.global_position = pending.center
		Game.boss_phase_started.emit()
		p.global_position = pos
	scene.field.restore(pending.field)
	scene.camera.reset_smoothing()
	active_slot = not resuming_auto
	auto_owned = resuming_auto
	pending = {}


func return_to_menu() -> void:
	if not old_rules.is_empty():
		apply_fields(Loadout, old_rules)
		old_rules = {}
		Loadout.save_settings()
