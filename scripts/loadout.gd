extends Node

## 장비/난이도/설정 영속. 메뉴 ↔ 인게임 공유.

signal loadout_changed
signal settings_changed

const SAVE_PATH := "user://survivor_settings.cfg"

# 무기는 인게임에서 고름. 아래 필드는 구세이브 호환용.
var primary_id: String = "pistol"
var secondary_id: String = "pistol"
var stage: String = "oval"
var ui_theme_id: String = "cult"
# 시작 전 테스트. 세이브하지 않는다. 1.0 이 코드에 적힌 기본 속도/물량이다.
var spawn_mul: float = 0.85:
	get:
		if trial.is_empty() and Game.series.is_empty():
			return spawn_mul
		return 0.85
var enemy_speed_mul: float = 1.0:
	get:
		if trial.is_empty() and Game.series.is_empty():
			return enemy_speed_mul
		return 1.2 if trial == "fragile" else 1.0
var player_speed_mul: float = 1.0:
	get:
		if trial.is_empty() and Game.series.is_empty():
			return player_speed_mul
		return 1.0
var hp_mul: float = 1.0:
	get:
		if trial.is_empty() and Game.series.is_empty():
			return hp_mul
		return 0.5 if trial == "fragile" else 1.0
var xp_mul: float = 0.75:
	get:
		if trial.is_empty() and Game.series.is_empty():
			return xp_mul
		return 0.75
var map_scale: float = WorldWrap.DEFAULT_MAP_SCALE
var indoor_structures: bool = true

# 개발자 도구에서 조정한 테스트 값은 심연 단계와 챌린지에 영향을 주지 않는다.
const ASCENSIONS := ["rise_1", "rise_2", "rise_3", "rise_4", "rise_5", "rise_6", "rise_7", "rise_8", "rise_9", "rise_10"]
const CHALLENGES := ["grounded", "fragile", "last", "solo", "silent", "blood", "march", "fortune"]
const TRIALS := {
	"rise_1": {"title": "심연 1", "rule": "90초마다 특수 웨이브에 엘리트 1마리가 합류합니다.", "reward": "자동화기 특성 · 예광탄", "effect": "4발마다 확정 치명타"},
	"rise_2": {"title": "심연 2", "rule": "보물상자 방어 중 매 웨이브마다 발밑에 함정이 생깁니다.", "weapon": "sniper"},
	"rise_3": {"title": "심연 3", "rule": "모래폭풍 중 5초마다 회오리 3개가 내 위치를 가로지릅니다.", "weapon": "taser"},
	"grounded": {"title": "모래 족쇄", "rule": "대시 사용 불가", "weapon": "grenade_launcher"},
	"fragile": {"title": "유리 심장", "rule": "최대 체력 -50%  ·  적 이동 속도 +20%", "weapon": "emp_launcher"},
	"rise_4": {"title": "심연 4", "rule": "레벨업 시 체력을 8 대신 6 회복합니다.", "reward": "시작 특성 · 생명력", "effect": "최대 체력 +15%"},
	"rise_5": {"title": "심연 5", "rule": "저주받은 제단에 최대 체력의 30%를 바칩니다.", "reward": "칭호 · 추적자", "effect": ""},
	"rise_6": {"title": "심연 6", "rule": "레벨업 선택지가 1개 줄어듭니다.", "reward": "시작 특성 · 쾌속", "effect": "이동 속도 +10%"},
	"rise_7": {"title": "심연 7", "rule": "보스의 공격 간격이 짧아지고 발밑에 태양 낙인이 생깁니다.", "reward": "외형 · 서리불", "effect": ""},
	"rise_8": {"title": "심연 8", "rule": "대시가 끝난 자리에 낙인이 생겨 1.2초 뒤 폭발합니다.", "reward": "무기 특성 · 속전속결", "effect": "재장전 시간 -10%"},
	"rise_9": {"title": "심연 9", "rule": "적 처치 시 12% 확률로 잔불이 남아 뒤늦게 폭발합니다.", "reward": "외형 · 잿빛 태양", "effect": ""},
	"rise_10": {"title": "심연 10", "rule": "최종전은 타락한 수호자와 태양의 사도(최종 각성) 연전입니다.", "reward": "칭호 · 태양을 삼킨 자", "effect": ""},
	"last": {"title": "마지막 한 발", "rule": "탄창 1발 고정, 무기 피해 5배", "reward": "무기 특성 · 정밀 사격", "effect": "무기 피해 +10%"},
	"solo": {"title": "외로운 총잡이", "rule": "주무기 한 자루만 사용 가능", "reward": "칭호 · 독행자", "effect": ""},
	"silent": {"title": "침묵의 성소", "rule": "지원 장비와 액티브 스킬 금지", "reward": "시작 특성 · 후원", "effect": "시작 경험치 +7"},
	"blood": {"title": "피의 계약", "rule": "발사 시 체력 0.8 소모, 처치 시 2 회복", "reward": "외형 · 진홍", "effect": ""},
	"march": {"title": "끝없는 행진", "rule": "멈춘 지 1초 후부터 초당 체력 6 감소", "reward": "시작 특성 · 선봉", "effect": "시작 보호막 20초"},
	"fortune": {"title": "도박사의 운명", "rule": "레벨업 보상 자동 무작위 획득", "reward": "칭호 · 행운의 주인", "effect": ""},
}
var trial := ""
var completed: Array[String] = []


var practice := ""
var developer := false
# 관리자 해금과 실험실 구성은 현재 세션에만 적용한다.
var admin := false
var lab_config := {}
var _saved_gear := {}
var perk := ""
var costume := ""
var epithet := ""
var options := {"number_scale":1.0, "shake_power":1.0, "mute_unfocused":false, "duck":true, "cursor":true, "low":false, "flash":true, "contrast":false, "large":false, "opacity":1.0,
	"hud_scale":1.0, "hud_alpha":1.0, "touch":1.0, "inset":0, "language":"ko", "goal":"", "guide":true, "autosave":true, "motion":true}
var numbers := 2
var shake := true
var bindings := {}
const KEYS := {"move_up": "위", "move_left": "왼쪽", "move_down": "아래", "move_right": "오른쪽", "dash": "대시", "weapon_next": "무기 교체", "reload": "재장전", "active_item": "상호작용"}


func is_normal_run() -> bool:
	return Game.series.is_empty() and practice.is_empty() and (trial.is_empty() or trial in ASCENSIONS)


func ascended(n: int) -> bool:
	return ASCENSIONS.find(trial) >= n - 1


func set_admin(enabled: bool) -> void:
	if enabled == admin:
		return
	admin = enabled
	if enabled:
		_saved_gear = {"perk":perk, "costume":costume, "epithet":epithet, "stage":stage}
	else:
		for key in _saved_gear:
			set(key, _saved_gear[key])
		_saved_gear.clear()
	loadout_changed.emit()


func has_reward(id: String) -> bool:
	return id in completed or (admin and id in TRIALS)


func test_controls() -> bool:
	return (admin or developer) and practice.is_empty()


func sandbox() -> bool:
	return not practice.is_empty() or not lab_config.is_empty()


func records_enabled() -> bool:
	return not admin and not developer and not sandbox()


func bonus(id: String) -> bool:
	return is_normal_run() and perk == id and has_reward(id)


func weapon_trials() -> Array:
	var ids := []
	for id in TRIALS:
		if TRIALS[id].has("weapon"):
			ids.append(id)
	return ids


func key_name(action: String) -> String:
	return OS.get_keycode_string(InputMap.action_get_events(action)[0].physical_keycode)


func bind_key(action: String, code: int) -> void:
	var key := InputEventKey.new()
	key.physical_keycode = code
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, key)
	bindings[action] = code
	add_pad(action)


func can_enter(id: String) -> bool:
	var index := ASCENSIONS.find(id)
	return TRIALS.has(id) and (index <= 0 or has_reward(ASCENSIONS[index - 1]))


func extra_reward(id: String) -> String:
	if id == "rise_1": # 예광탄은 이 단계의 기본 보상이다.
		return ""
	for d in AugmentCatalog.LabCards.cards.values():
		if d.get("unlock") == id:
			return WeaponCatalog.get_by_id(d.weapon).name + " 특성 · " + d.name
	return ""


func reward_name(id: String) -> String:
	if id == "synergy_master":
		return "칭호 · 연계의 달인"
	if TRIALS[id].has("reward"):
		return TRIALS[id].reward
	return WeaponCatalog.get_by_id(TRIALS[id].weapon)["name"]


func locked_weapons() -> Array[String]:
	var locked: Array[String] = []
	for id in weapon_trials():
		if not has_reward(id):
			locked.append(TRIALS[id].weapon)
	return locked


func weapon_progress() -> String:
	var total := WeaponCatalog.pickable_ids().size()
	return "%d/%d" % [total - locked_weapons().size(), total]


func complete_trial() -> String:
	if not records_enabled() or not can_enter(trial) or trial in completed:
		return ""
	completed.append(trial)
	save_settings()
	var extra := extra_reward(trial)
	return reward_name(trial) + ("\n" + extra if extra != "" else "")


const STAGE_ORDER := ["oval", "grid", "room", "ew", "ns", "open"]
const STAGE_NAMES := {
	"oval": "타원형 성소",
	"grid": "3x3 성소",
	"room": "1x1 좁은 방",
	"ew": "좌우 무한",
	"ns": "상하 무한",
	"open": "사방 무한",
}

const PAD := {"dash":JOY_BUTTON_LEFT_SHOULDER, "weapon_next":JOY_BUTTON_RIGHT_SHOULDER,
	"reload":JOY_BUTTON_X, "active_item":JOY_BUTTON_Y}


func add_pad(action: String) -> void:
	if action in PAD:
		var press := InputEventJoypadButton.new()
		press.button_index = PAD[action]
		InputMap.action_add_event(action,press)
	elif action.begins_with("move_"):
		var motion := InputEventJoypadMotion.new()
		motion.axis = JOY_AXIS_LEFT_X if action in ["move_left","move_right"] else JOY_AXIS_LEFT_Y
		motion.axis_value = -1 if action in ["move_left","move_up"] else 1
		InputMap.action_add_event(action,motion)


func _ready() -> void:
	for key in KEYS:
		add_pad(key)
	load_settings()
	var messages: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/messages.json"))
	for i in 2:
		var catalog := Translation.new()
		catalog.locale = ["en","ja"][i]
		for msg in messages:
			catalog.add_message(msg,messages[msg][i])
		TranslationServer.add_translation(catalog)
	TranslationServer.set_locale(options.language)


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
	map_scale = clampf(value, 0.0, WorldWrap.MAX_MAP_SCALE)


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
	# 이어하기 중 임시로 적용한 전장과 장착 특성은 메뉴 설정을 덮어쓰지 않는다.
	cfg.set_value("run", "stage", _saved_gear.get("stage", Game.book.old_rules.get("stage", stage)))
	cfg.set_value("progress", "completed", completed)
	cfg.set_value("ui", "theme", ui_theme_id)
	cfg.set_value("audio", "master", Sfx.volume_master)
	cfg.set_value("audio", "bgm", Sfx.volume_bgm)
	cfg.set_value("audio", "sfx", Sfx.volume_sfx)
	for channel in Sfx.mix:
		cfg.set_value("mix",channel,Sfx.mix[channel])
	cfg.set_value("preferences", "perk", _saved_gear.get("perk", Game.book.old_rules.get("perk", perk)))
	for key in ["costume", "epithet", "numbers", "shake", "bindings"]:
		cfg.set_value("preferences", key, _saved_gear.get(key, get(key)))
	cfg.set_value("ui","options",options)
	if cfg.save(SAVE_PATH+".tmp") != OK:
		Game.notice.emit("설정 저장 실패")
		return
	var old := ConfigFile.new()
	if old.load(SAVE_PATH) == OK and old.has_section("loadout"):
		if DirAccess.copy_absolute(SAVE_PATH,SAVE_PATH+".bak") != OK:
			Game.notice.emit("설정 백업 실패")
			return
	if DirAccess.rename_absolute(SAVE_PATH+".tmp",SAVE_PATH) != OK:
		Game.notice.emit("설정 저장 실패")


func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK or not cfg.has_section("loadout"):
		cfg = ConfigFile.new()
		if cfg.load(SAVE_PATH+".bak") != OK:
			return
	var prefs = cfg.get_value("ui","options",{})
	if prefs is Dictionary:
		for key in options:
			if key in prefs and typeof(prefs[key]) == typeof(options[key]):
				options[key] = prefs[key]
	for key in ["perk", "costume", "epithet", "numbers", "shake"]:
		set(key, cfg.get_value("preferences", key, get(key)))
	var saved_keys: Dictionary = cfg.get_value("preferences", "bindings", {})
	for key in saved_keys:
		if KEYS.has(key):
			bind_key(key, saved_keys[key])
	primary_id = str(cfg.get_value("loadout", "primary", primary_id))
	secondary_id = str(cfg.get_value("loadout", "secondary", secondary_id))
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
	for channel in Sfx.mix:
		Sfx.mix[channel] = clampf(float(cfg.get_value("mix",channel,1.0)),0,1)
	Sfx.apply_volumes()
	settings_changed.emit()


func _front_modal() -> Control:
	var top: Control
	var height := -10000
	for panel in get_tree().get_nodes_in_group("modal_focus"):
		if not panel.is_visible_in_tree() or panel.is_queued_for_deletion():
			continue
		var z := 0
		var parent: Node = panel
		while parent:
			if parent is CanvasItem:
				z += parent.z_index
			parent = parent.get_parent()
		if z >= height:
			height = z
			top = panel
	return top


func _input(event: InputEvent) -> void:
	if Game.running or not (event is InputEventJoypadButton or event is InputEventKey) or not event.is_pressed():
		return
	if not (event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_focus_prev") or event.is_action_pressed("ui_focus_next") or event.is_action_pressed("ui_down") or event.is_action_pressed("ui_up") or event.is_action_pressed("ui_right") or event.is_action_pressed("ui_left")):
		return
	var view := get_viewport()
	var owner := view.gui_get_focus_owner()
	var modal := _front_modal()
	if modal:
		var back := event.is_action_pressed("ui_focus_prev")
		if not owner or not modal.is_ancestor_of(owner) or back or event.is_action_pressed("ui_focus_next"):
			var items := modal.find_children("*","Control",true,false).filter(func(c):
				return c.is_visible_in_tree() and c.focus_mode == Control.FOCUS_ALL and not (c is BaseButton and c.disabled))
			if items.size()>0:
				var idx: int = items.find(owner)
				var step := -1 if back else 1
				if idx<0:
					idx = 0 if back else -1
				items[posmod(idx+step,items.size())].grab_focus()
				view.set_input_as_handled()
		return
	if owner or not get_tree().current_scene:
		return
	var first: Button
	var z := -10000
	for node in get_tree().current_scene.find_children("*","Button",true,false):
		if node.disabled or not node.is_visible_in_tree() or node.focus_mode != Control.FOCUS_ALL:
			continue
		var parent = node
		var height := 0
		while parent:
			if parent is CanvasItem:
				height += parent.z_index
			parent = parent.get_parent()
		if height > z:
			first = node
			z = height
	if first:
		first.grab_focus()
		view.set_input_as_handled()
