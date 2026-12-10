extends Node

## 장비/난이도/설정 영속. 메뉴 ↔ 인게임 공유.

signal loadout_changed
signal settings_changed

const SAVE_PATH := "user://survivor_settings.cfg"

# 무기는 인게임에서 고름. 아래 필드는 구세이브 호환용.
var primary_id: String = "pistol"
var secondary_id: String = "pistol"
var difficulty: String = "normal" # easy | normal | hard
var stage: String = "open" # grid | room | ew | ns | open
var ui_theme_id: String = "cult"
# 시작 전 테스트. 세이브하지 않는다. 1.0 이 코드에 적힌 기본 속도/물량이다.
var spawn_mul: float = 0.85
var enemy_speed_mul: float = 0.7
var player_speed_mul: float = 0.75
var hp_mul: float = 1.0
var xp_mul: float = 0.75
var map_scale: float = 1.0
var indoor_structures: bool = true

const STAGE_ORDER := ["grid", "room", "ew", "ns", "open"]
const STAGE_NAMES := {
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
	if WeaponCatalog.get_by_id(id).is_empty():
		return
	if id == secondary_id:
		secondary_id = primary_id
	primary_id = id
	loadout_changed.emit()
	save_settings()


func set_secondary(id: String) -> void:
	if WeaponCatalog.get_by_id(id).is_empty():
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
	if STAGE_NAMES.has(loaded_stage):
		stage = loaded_stage
	ui_theme_id = "cult"
	Sfx.volume_master = clampf(float(cfg.get_value("audio", "master", Sfx.volume_master)), 0.0, 1.0)
	Sfx.volume_bgm = clampf(float(cfg.get_value("audio", "bgm", Sfx.volume_bgm)), 0.0, 1.0)
	Sfx.volume_sfx = clampf(float(cfg.get_value("audio", "sfx", Sfx.volume_sfx)), 0.0, 1.0)
	Sfx.apply_volumes()
	settings_changed.emit()
