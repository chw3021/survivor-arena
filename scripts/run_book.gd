extends RefCounted

const HISTORY := "user://battles.dat"
const AUTO := "user://autosave.dat"
const SLOT := "user://expedition.dat"
const PLAYER_FIELDS := [
	"global_position", "blessings", "move_speed", "max_hp", "hp",
	"gold", "level", "xp", "xp_to_next", "_xp_fraction",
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
	records = book.get("records", {})
	favorites = book.get("favorites", [])
	history = book.get("history", [])
	best = book.get("best", {})
	reset()


func reset() -> void:
	auto_owned = false
	stats = {"timeline": [], "hits": [], "damage": {}, "max": 0.0, "received": 0.0, "healed": 0.0, "cause": "", "gold": 0}
	last = {}
	active_slot = false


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
	for w in p.equipped_weapon_ids():
		var traits := []
		for a in p.weapon_augments_for(w):
			traits.append(AugmentCatalog.get_by_id(a).name)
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
	sample(p,true)
	last = stats.duplicate(true)
	last.hits = recent_hits()
	last.merge({"build": build, "won": won, "mode": Game.mode_title(), "series": Game.series, "code": Game.code, "rounds": Game.round_no, "stamp": Time.get_unix_time_from_system(), "kills": Game.kills, "level": p.level, "time": int(Game.elapsed)})
	if Loadout.developer or not Loadout.practice.is_empty():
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
	return write_data(HISTORY, {"history":history,"best":best,"favorites":favorites,"records":records})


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
			if path != HISTORY:
				_migrate_ascension(data)
			return data
	return {}


func _migrate_ascension(data: Dictionary) -> void:
	if data.rules.trial not in Loadout.ASCENSIONS or data.get("progression_rate", 0.0) == 1.0:
		return
	# 분리 모드에서는 메뉴에 저장된 전장과 특성을 쓰지 않았다.
	data.rules.stage = "oval"
	data.rules.map_scale = 1.0
	data.rules.indoor_structures = true
	data.rules.perk = ""
	# 초기 30분 저장본에는 배율이 없다. 압축판의 경과 시간만 환산한다.
	if data.get("progression_rate", 0.0) == 3.0:
		data.time *= 3.0
		for key in ["timeline", "hits"]:
			for entry in data.stats.get(key, []):
				entry[0] *= 3.0
	data.progression_rate = 1.0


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
			for k in ["time","mode","level","kills","won","max","received","healed","gold","cause"]:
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


func valid_slot(data: Dictionary) -> bool:
	for key in ["rules","field","player","spawn","stats"]:
		if not data.get(key) is Dictionary:
			return false
	for key in ["time","kills","final","center"]:
		if not data.has(key):
			return false
	if not data.field.get("sites") is Array or data.field.sites.size() != 5:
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
	if data.field.next > 5 or not data.field.get("cooldowns",[]) is Array:
		return false
	for seconds in data.field.get("cooldowns",[]):
		if typeof(seconds) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(seconds) or seconds<0:
			return false
	for group in ["enemies","loot"]:
		if not data.field.get(group,[]) is Array:
			return false
		for obj in data.field.get(group,[]):
			if not obj is Dictionary or not obj.get("global_position") is Vector2:
				return false
			for key in (["rank","archetype","hp"] if group=="enemies" else ["kind","amount","xp_tier"]):
				if not obj.has(key):
					return false
	if data.field.has("boss"):
		if not data.field.boss is Dictionary or not data.field.boss.get("global_position") is Vector2 or data.field.get("index") not in range(6):
			return false
	for site in data.field.sites:
		if not site is Array or site.size() != 3 or not site[0] is bool or not site[1] is bool or not site[2] is Vector2:
			return false
	for section in [[data.rules,RULES],[data.player,PLAYER_FIELDS],[data.spawn,SPAWN]]:
		for key in section[0]:
			if not key in section[1]:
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
	if scene.field.battle.transition > 0 or not p.alive or p.choosing_passive or Loadout.developer or not Loadout.practice.is_empty():
		return false
	p._save_active_weapon_bag()
	var ok := write_data(AUTO if automatic else SLOT, {
		"series":Game.series, "code":Game.code,"round_no":Game.round_no,"next_final":Game.next_final,
		"rules": fields(Loadout, RULES), "player": fields(p, PLAYER_FIELDS),
		"progression_rate": 1.0,
		"stats": stats, "time": Game.elapsed, "kills": Game.kills, "spawn": fields(scene.spawner, SPAWN),
		"field": scene.field.snapshot(), "final": Game.boss_phase, "center": scene._arena_center})
	if ok and automatic:
		auto_owned = true
	elif ok and auto_owned:
		discard(AUTO)
		auto_owned = false
	return ok


func prepare(automatic := false) -> bool:
	resuming_auto = automatic
	pending = read_data(AUTO if automatic else SLOT)
	for key in ["rules","field","player","spawn","stats","time","kills","final","center"]:
		if not pending.has(key):
			pending = {}
			return false
	old_rules = fields(Loadout, RULES)
	Game.series = pending.get("series","")
	Game.code = pending.get("code","")
	apply_fields(Loadout, pending.rules)
	return true


func restore(scene) -> void:
	var p = scene.player
	Game.round_no = pending.get("round_no",0)
	Game.next_final = pending.get("next_final",1800.0)
	stats = pending.stats
	Game.elapsed = pending.time
	Game.kills = pending.kills
	Game.kills_changed.emit(Game.kills)
	Game.time_changed.emit(Game.elapsed)
	p._offer_kinds.clear()
	p._pending_levels.clear()
	p._pending_passive_picks = 0
	apply_fields(p, pending.player)
	p._load_weapon_bag(p.weapon_id)
	if Loadout.ascended(2) and pending.rules.hp_mul != Loadout.hp_mul:
		# 구버전의 체력 감소를 제거하고 저장 시점의 남은 체력 비율을 유지한다.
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
