extends Node

signal kills_changed(value: int)
signal time_changed(seconds: float)
signal wave_changed(value: int)
signal boss_phase_started
signal stage_cleared
signal slain(enemy: Node2D)
signal notice(text: String)
var book = preload("res://scripts/run_book.gd").new()
const SERIES := {"endless":"무한 모드", "rush":"보스 러시", "daily":"일일 도전", "seed":"시드 전투"}
var series := ""
var code := ""
var round_no := 0
var next_final := BOSS_TIME_SEC
var storm := false
var shake_left := 0.0

const BOSS_TIME_SEC := 1800.0
const ASCENSION_TIME_SEC := 600.0
const MID_BOSS_COUNT := 5

var unlock_notice := ""
var previous_weapon_progress := ""
var kills: int = 0
var elapsed: float = 0.0
var wave: int = 1
var running: bool = true
var boss_phase: bool = false
var cleared: bool = false
var screen_lock: bool = false


func _process(delta: float) -> void:
	if not running or not Loadout.practice.is_empty():
		return
	elapsed += delta
	time_changed.emit(elapsed)
	var boss_time := final_time()
	if not boss_phase and elapsed >= boss_time:
		boss_phase = true
		boss_phase_started.emit()


func add_kill() -> void:
	kills += 1
	kills_changed.emit(kills)


func set_wave(value: int) -> void:
	wave = value
	wave_changed.emit(wave)


## 관리자용: 즉시 보스 페이즈 진입
func force_boss_phase() -> void:
	if not Loadout.developer or boss_phase or cleared or not Loadout.trial.is_empty():
		return
	elapsed = maxf(elapsed, BOSS_TIME_SEC)
	boss_phase = true
	boss_phase_started.emit()


func notify_stage_clear() -> void:
	if cleared:
		return
	cleared = true
	running = false
	if boss_phase and series.is_empty() and not Loadout.developer and Loadout.practice.is_empty():
		previous_weapon_progress = Loadout.weapon_progress()
		unlock_notice = Loadout.complete_trial()
	stage_cleared.emit()


func reset() -> void:
	book.reset()
	round_no = 0
	next_final = BOSS_TIME_SEC
	storm = false
	shake_left = 0.0
	unlock_notice = ""
	previous_weapon_progress = ""
	kills = 0
	elapsed = 0.0
	wave = 1
	running = true
	boss_phase = false
	cleared = false
	screen_lock = false
	kills_changed.emit(kills)
	time_changed.emit(elapsed)
	wave_changed.emit(wave)


# 전투 조작과 기록은 실제 시간, 적 성장과 웨이브만 압축된 시간으로 진행한다.
func progression_rate() -> float:
	return BOSS_TIME_SEC / ASCENSION_TIME_SEC if Loadout.trial in Loadout.ASCENSIONS else 1.0


func progression_time() -> float:
	return elapsed * progression_rate()


func next_boss_time(index: int) -> float:
	if index >= MID_BOSS_COUNT or Loadout.trial in Loadout.CHALLENGES or series == "rush":
		return final_time()
	return (index + 1) * BOSS_TIME_SEC / (MID_BOSS_COUNT + 1) / progression_rate()


func final_time() -> float:
	if series == "rush":
		return 2.0
	if series == "endless":
		return next_final
	return 300.0 if Loadout.trial in Loadout.CHALLENGES else BOSS_TIME_SEC / progression_rate()


func set_series(mode: String, value := "") -> void:
	series = mode
	code = value.strip_edges().left(32)
	Loadout.trial = ""
	if mode == "daily":
		code = Time.get_date_string_from_system(true)
		Loadout.trial = Loadout.CHALLENGES[code.hash() % Loadout.CHALLENGES.size()]


func mode_title() -> String:
	if series in SERIES:
		return SERIES[series]
	return Loadout.STAGE_NAMES[Loadout.stage] if Loadout.trial.is_empty() else Loadout.TRIALS[Loadout.trial].title


var gems: Array[Node2D] = []


func take_gem(scene: PackedScene) -> Node2D:
	if gems.is_empty():
		return scene.instantiate()
	var gem = gems.pop_back()
	gem._collecting = false
	gem._pulling = false
	gem._pull_speed = 0
	gem._pulse = 0
	gem.request_ready()
	return gem


func release_gem(gem) -> void:
	if not is_instance_valid(gem) or gem.is_queued_for_deletion():
		return
	if gems.size() >= 64:
		gem.queue_free()
	else:
		gem.get_parent().remove_child(gem)
		gem._player = null
		gems.append(gem)


func _exit_tree() -> void:
	for gem in gems:
		gem.free()
	gems.clear()
