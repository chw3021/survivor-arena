extends RefCounted

const HISTORY := "user://battles.dat"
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
var history: Array = []
var best := {}
var pending := {}
var old_rules := {}
var stats := {}
var last := {}
var active_slot := false


func _init() -> void:
	var book := read_data(HISTORY)
	history = book.get("history", [])
	best = book.get("best", {})
	reset()


func reset() -> void:
	stats = {"damage": {}, "max": 0.0, "received": 0.0, "healed": 0.0, "cause": "", "gold": 0}
	last = {}
	active_slot = false


func hit(source: String, amount: float) -> void:
	stats.damage[source] = stats.damage.get(source, 0.0) + amount
	stats.max = maxf(stats.max, amount)


func finish(p, won: bool) -> Dictionary:
	if not last.is_empty():
		return last
	var build := []
	if Loadout.trial == "" and Loadout.perk != "":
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
	last = stats.duplicate(true)
	last.merge({"build": build, "won": won, "mode": Loadout.STAGE_NAMES[Loadout.stage] if Loadout.trial.is_empty() else Loadout.TRIALS[Loadout.trial].title, "kills": Game.kills, "level": p.level, "time": int(Game.elapsed)})
	if Loadout.developer or not Loadout.practice.is_empty():
		return last
	for w in WeaponCatalog.pickable_ids():
		if stats.damage.get(w, 0) > best.get(w, 0):
			best[w] = stats.damage[w]
	history.push_front(last)
	if history.size() > 20:
		history.pop_back()
	if not write_data(HISTORY, {"history": history, "best": best}):
		last["save_failed"] = true
	if active_slot:
		DirAccess.remove_absolute(SLOT)
	return last


func read_data(path: String) -> Dictionary:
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
	return ok and DirAccess.rename_absolute(path + ".tmp", path) == OK


func fields(obj, keys) -> Dictionary:
	var bag := {}
	for k in keys:
		bag[k] = obj.get(k)
	return bag


func apply_fields(obj, bag: Dictionary) -> void:
	for k in bag:
		obj.set(k, bag[k])


func suspend(scene) -> bool:
	var p = scene.player
	if not p.alive or p.choosing_passive or Loadout.developer or not Loadout.practice.is_empty():
		return false
	p._save_active_weapon_bag()
	return write_data(SLOT, {"rules": fields(Loadout, RULES), "player": fields(p, PLAYER_FIELDS),
		"stats": stats, "time": Game.elapsed, "kills": Game.kills, "spawn": fields(scene.spawner, SPAWN),
		"field": scene.field.snapshot(), "final": Game.boss_phase, "center": scene._arena_center})


func prepare() -> bool:
	pending = read_data(SLOT)
	for key in ["rules","field","player","spawn","stats","time","kills","final","center"]:
		if not pending.has(key):
			pending = {}
			return false
	old_rules = fields(Loadout, RULES)
	apply_fields(Loadout, pending.rules)
	return true


func restore(scene) -> void:
	var p = scene.player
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
	active_slot = true
	pending = {}


func return_to_menu() -> void:
	if not old_rules.is_empty():
		apply_fields(Loadout, old_rules)
		old_rules = {}
		Loadout.save_settings()
