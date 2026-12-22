extends Node

## 장비/난이도/설정 영속. 메뉴 ↔ 인게임 공유.

signal loadout_changed
signal settings_changed

const SAVE_PATH := "user://survivor_settings.cfg"

# 무기는 인게임에서 고름. 아래 필드는 구세이브 호환용.
var primary_id: String = "pistol"
var secondary_id: String = "pistol"
var difficulty: String = "normal" # easy | normal | hard
var stage: String = "oval"
var ui_theme_id: String = "cult"
# 시작 전 테스트. 세이브하지 않는다. 1.0 이 코드에 적힌 기본 속도/물량이다.
var spawn_mul: float = 0.85:
	get:
		if trial.is_empty():
			return spawn_mul
		return 0.85 * (1.3 if trial == "rise_3" else 1.0)
var enemy_speed_mul: float = 0.7:
	get:
		if trial.is_empty():
			return enemy_speed_mul
		return 0.7 * (1.2 if trial in ASCENSIONS or trial == "fragile" else 1.0)
var player_speed_mul: float = 0.75:
	get:
		if trial.is_empty():
			return player_speed_mul
		return 0.75
var hp_mul: float = 1.0:
	get:
		if trial.is_empty():
			return hp_mul
		return 0.5 if trial == "fragile" else (0.75 if ASCENSIONS.find(trial) >= 1 else 1.0)
var xp_mul: float = 0.75:
	get:
		if trial.is_empty():
			return xp_mul
		return 0.75
var map_scale: float = 1.0
var indoor_structures: bool = true

# 일반 모드에서 조정한 테스트 값은 도전에 영향을 주지 않는다.
const ASCENSIONS := ["rise_1", "rise_2", "rise_3"]
const CHALLENGES := ["grounded", "fragile"]
const TRIALS := {
	"rise_1": {"title": "승천 1", "rule": "적 이동 속도 +20%", "weapon": "machine_gun"},
	"rise_2": {"title": "승천 2", "rule": "최대 체력 -25%", "weapon": "sniper"},
	"rise_3": {"title": "승천 3", "rule": "적 물량 +30%", "weapon": "taser"},
	"grounded": {"title": "모래 족쇄", "rule": "대시 사용 불가", "weapon": "grenade_launcher"},
	"fragile": {"title": "유리 심장", "rule": "최대 체력 -50%  ·  적 이동 속도 +20%", "weapon": "emp_launcher"},
}
var trial := ""
var completed: Array[String] = []


func can_enter(id: String) -> bool:
	var index := ASCENSIONS.find(id)
	return TRIALS.has(id) and (index <= 0 or ASCENSIONS[index - 1] in completed)


func trial_rules(id: String) -> String:
	if id in CHALLENGES:
		return TRIALS[id].rule
	var rules := PackedStringArray()
	for i in range(ASCENSIONS.find(id) + 1):
		rules.append(TRIALS[ASCENSIONS[i]].rule)
	return "  ·  ".join(rules)


func reward_name(id: String) -> String:
	return WeaponCatalog.get_by_id(TRIALS[id].weapon)["name"]


func locked_weapons() -> Array[String]:
	var locked: Array[String] = []
	for id in TRIALS:
		if id not in completed:
			locked.append(TRIALS[id].weapon)
	return locked


func weapon_progress() -> String:
	var total := WeaponCatalog.pickable_ids().size()
	return "%d/%d" % [total - locked_weapons().size(), total]


func complete_trial() -> String:
	if not can_enter(trial) or trial in completed:
		return ""
	completed.append(trial)
	save_settings()
	return reward_name(trial)


const STAGE_ORDER := ["oval", "grid", "room", "ew", "ns", "open"]
const STAGE_NAMES := {
	"oval": "타원형 성소",
	"grid": "3x3 성소",
	"room": "1x1 좁은 방",
	"ew": "좌우 무한",
	"ns": "상하 무한",
	"open": "사방 무한",
}

const DIFFICULTY_MULT := {
	"easy": 0.75,
	"normal": 1.0,
	"hard": 1.45,
}

const DIFFICULTY_NAMES := {
	"easy": "쉬움",
	"normal": "보통",
	"hard": "어려움",
}


func _ready() -> void:
	load_settings()


func difficulty_mult() -> float:
	return float(DIFFICULTY_MULT.get(difficulty, 1.0))


func set_primary(id: String) -> void:
	if id in locked_weapons() or WeaponCatalog.get_by_id(id).is_empty():
		return
	if id == secondary_id:
		secondary_id = primary_id
	primary_id = id
	loadout_changed.emit()
	save_settings()


func set_secondary(id: String) -> void:
	if id in locked_weapons() or WeaponCatalog.get_by_id(id).is_empty():
		return
	if id == primary_id:
		primary_id = secondary_id
	secondary_id = id
	loadout_changed.emit()
	save_settings()


func set_difficulty(id: String) -> void:
	if not DIFFICULTY_MULT.has(id):
		return
	difficulty = id
	save_settings()


func set_stage(id: String) -> void:
	if not STAGE_NAMES.has(id):
		return
	stage = id
	save_settings()


func set_spawn_mul(value: float) -> void:
	spawn_mul = clampf(value, 0.3, 2.5)


func set_enemy_speed_mul(value: float) -> void:
	enemy_speed_mul = clampf(value, 0.35, 1.6)


func set_player_speed_mul(value: float) -> void:
	player_speed_mul = clampf(value, 0.4, 1.6)


func set_hp_mul(value: float) -> void:
	hp_mul = clampf(value, 0.5, 3.0)


func set_xp_mul(value: float) -> void:
	xp_mul = clampf(value, 0.25, 2.0)


func set_map_scale(value: float) -> void:
	map_scale = clampf(value, 0.7, 1.6)


func set_indoor_structures(on: bool) -> void:
	indoor_structures = on


func set_ui_theme(_id: String) -> void:
	ui_theme_id = "cult"
	save_settings()
	settings_changed.emit()


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("loadout", "primary", primary_id)
	cfg.set_value("loadout", "secondary", secondary_id)
	cfg.set_value("run", "difficulty", difficulty)
	cfg.set_value("run", "stage", stage)
	cfg.set_value("progress", "completed", completed)
	cfg.set_value("ui", "theme", ui_theme_id)
	cfg.set_value("audio", "master", Sfx.volume_master)
	cfg.set_value("audio", "bgm", Sfx.volume_bgm)
	cfg.set_value("audio", "sfx", Sfx.volume_sfx)
	cfg.save(SAVE_PATH)


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	primary_id = str(cfg.get_value("loadout", "primary", primary_id))
	secondary_id = str(cfg.get_value("loadout", "secondary", secondary_id))
	difficulty = str(cfg.get_value("run", "difficulty", difficulty))
	var loaded_stage := str(cfg.get_value("run", "stage", stage))
	completed.clear()
	for id in cfg.get_value("progress", "completed", []):
		if TRIALS.has(id) and id not in completed:
			completed.append(id)
	# 이전 기본값이었던 사방 무한은 최초 업데이트 때 타원형으로 전환한다.
	if loaded_stage == "open" and not cfg.has_section_key("progress", "completed"):
		stage = "oval"
	elif STAGE_NAMES.has(loaded_stage):
		stage = loaded_stage
	ui_theme_id = "cult"
	Sfx.volume_master = clampf(float(cfg.get_value("audio", "master", Sfx.volume_master)), 0.0, 1.0)
	Sfx.volume_bgm = clampf(float(cfg.get_value("audio", "bgm", Sfx.volume_bgm)), 0.0, 1.0)
	Sfx.volume_sfx = clampf(float(cfg.get_value("audio", "sfx", Sfx.volume_sfx)), 0.0, 1.0)
	Sfx.apply_volumes()
	settings_changed.emit()
