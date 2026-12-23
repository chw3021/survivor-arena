extends Node

signal kills_changed(value: int)
signal time_changed(seconds: float)
signal wave_changed(value: int)
signal boss_phase_started
signal stage_cleared
signal slain(enemy: Node2D)
signal notice(text: String)
var book = preload("res://scripts/run_book.gd").new()
var storm := false
var shake_left := 0.0

const BOSS_TIME_SEC := 1800.0 # 30분 후 보스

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
	var boss_time := 300.0 if Loadout.trial in Loadout.CHALLENGES else BOSS_TIME_SEC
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
	if boss_phase:
		previous_weapon_progress = Loadout.weapon_progress()
		unlock_notice = Loadout.complete_trial()
	stage_cleared.emit()


func reset() -> void:
	book.reset()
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
