extends Node

## SFX: Godot Sample + 웹 제스처 unlock
## BGM: 네이티브=Godot / 웹=HTML5 Audio(bgm/*.ogg)
## 로비=bgm_lobby_a/b 번갈아, 전투=arena_a/b 번갈아
## 참고: CompanyDefense docs/godot-web-audio.md

const BUS_MASTER := "Master"
const BUS_BGM := "BGM"
const BUS_SFX := "SFX"
const POOL := 12
# 전투음이 몰려도 레벨업, 보상음은 끝까지 재생한다.
const CUE_VOICES := 4
const CUES := ["level_up", "victory", "chest", "heal", "magnet"]
const XP_STEPS := [1.0, 1.12246, 1.25992, 1.33484]
const PLAYBACK_SAMPLE := 2
const SFX_DIR := "res://assets/sfx/"
const BGM_DIR := "res://assets/bgm/"
const BGM_LOBBY := "bgm_lobby"
const BGM_ARENA := "arena"
const BGM_ID := BGM_LOBBY # 기본/부팅용 (메뉴). 실제 파일은 로테이션
const BGM_LOBBY_ROTATION: PackedStringArray = ["bgm_lobby_a", "bgm_lobby_b"]
const BGM_ARENA_ROTATION: PackedStringArray = ["arena_a", "arena_b"]
const BGM_MIDBOSSES: PackedStringArray = ["rite_of_red_sand_1", "rite_of_red_sand_2"]
const BGM_FINAL := "apostle_of_the_sun"

const BLASTS := ["explosion", "support_bomb", "support_mine", "emp_blast", "element_blast"]
# [음량 dB, 같은 효과의 최소 간격 ms]. 폭발에는 공통 감쇄가 추가된다.
const ELEMENTAL := {
	"pistol": [-10, 43], "hammer": [-8, 105], "harpoon": [-10, 115],
	"frost": [-15, 65], "laser": [-17, 65], "crossbow": [-10, 62],
	"disc": [-10, 95], "bomb": [-9, 95],
	"prism": [-15, 380], "ignite": [-12, 240], "shatter": [-11, 135],
	"shock": [-14, 185], "blast": [-5, 120],
}
const SHOT_TRIM_DB := {
	"gunshot": 7, "shot_pistol": 7, "pistol_fire": 7, "shot_shotgun": 7, "shot_assault": 7,
	"shot_sniper": 7, "shot_mg": 7, "shot_flame": 8, "shot_taser": 8,
	"shot_emp": 7, "emp_shot": 8, "support_mortar": 7, "support_laser": 7, "electric": 7,
}

const SFX_IDS := [
	"reload_sniper", "reload_grenade", "reload_catch", "reload_pump",
	"gunshot", "reload", "dash", "hurt", "hit",
	"weapon_switch", "explosion", "electric", "pickup",
	"xp", "heal", "magnet", "chest", "level_up", "victory", "reload_ready",
	"shot_pistol", "pistol_fire", "shot_shotgun", "shot_assault", "shot_sniper",
	"shot_mg", "shot_flame", "shot_taser", "shot_emp", "emp_shot", "emp_blast",
	"reload_pistol", "reload_shotgun", "reload_rifle", "reload_heavy", "reload_energy", "reload_flame",
	"support_bomb", "support_mine", "support_mortar", "support_laser", "support_deploy",
	"charge_laser",
]

const CHANNELS := {
	"shots":["발사","element_pistol",-10], "reloads":["무기 교체","weapon_switch",-3],
	"blasts":["폭발","element_blast",-14], "impact":["피격 및 처치","hit",-5],
	"items":["획득 및 보상","xp",-4], "ui":["메뉴","ui_click",-14],
}
var mix := {"shots":1.0,"reloads":1.0,"blasts":1.0,"impact":1.0,"items":1.0,"ui":1.0}
var _outgoing: AudioStreamPlayer
var _fade: Tween
var _unfocused := false
var _paused := false
var _preview: AudioStreamPlayer
var volume_master: float = 1.0
var volume_bgm: float = 0.72
var volume_sfx: float = 0.9

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _reload: AudioStreamPlayer
var _weapon_swap: AudioStreamPlayer
var _last_blast := -99999
var _last_shot := -99999
var _xp_step := 0
var _cursor := 0
var _cue_cursor := 0
var _last_ms: Dictionary = {}
var _pitch_rng := RandomNumberGenerator.new()
var _web_unlocked: bool = false
var _bgm: AudioStreamPlayer
var _bgm_id: String = ""
var _pending_bgm: String = BGM_ID
var _want_bgm: bool = DisplayServer.get_name() != "headless"
var _unlock_tries: int = 0
var _rot_next: Dictionary = {BGM_LOBBY: 0, BGM_ARENA: 0}
var _rot_current: Dictionary = {BGM_LOBBY: 0, BGM_ARENA: 0}
var _web_bgm_ended_cb: Variant = null
var _bgm_advanced_ms: int = -10000
var _charge: AudioStreamPlayer


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_buses()
	_load_streams()
	var heartbeat := AudioStreamWAV.new()
	heartbeat.mix_rate = 22050
	heartbeat.format = AudioStreamWAV.FORMAT_16_BITS
	var pcm := PackedByteArray()
	pcm.resize(17640)
	for i in 8820:
		var t := i/22050.0
		var u := t if t < 0.16 else t-0.16
		pcm.encode_s16(i*2,roundi(sin(u*TAU*(82-65*u))*exp(-26*u)*26000*(1.0 if t < 0.16 else 0.56)))
	heartbeat.data = pcm
	if OS.has_feature("web"):
		AudioServer.register_stream_as_sample(heartbeat)
	_streams["heartbeat"] = heartbeat

	for i in POOL + CUE_VOICES + 3:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_SFX
		p.volume_db = 0.0
		if OS.has_feature("web"):
			p.playback_type = PLAYBACK_SAMPLE
		add_child(p)
		_players.append(p)

	# 장전은 전용 채널에서만 재생해 무기 전환과 장전 완료 시 이전 소리를 끊는다.
	_reload = _players.back()
	# 교체음은 연사 중에도 끝까지 들리고, 다시 바꾸면 이전 안착음과 겹치지 않는다.
	_weapon_swap = _players[POOL + CUE_VOICES]
	_charge = AudioStreamPlayer.new()
	_charge.bus = BUS_SFX
	_charge.stream = _streams.get("charge_laser")
	if OS.has_feature("web"):
		_charge.playback_type = PLAYBACK_SAMPLE
	add_child(_charge)

	if not OS.has_feature("web"):
		_bgm = AudioStreamPlayer.new()
		_bgm.bus = BUS_BGM
		_bgm.volume_db = 0.0
		_bgm.finished.connect(_on_bgm_track_finished)
		add_child(_bgm)
		_outgoing = AudioStreamPlayer.new()
		_outgoing.bus = BUS_BGM
		add_child(_outgoing)
	_streams["ui_click"] = _streams["reload_catch"]
	_preview = AudioStreamPlayer.new()
	_preview.bus = BUS_SFX
	if OS.has_feature("web"):
		_preview.playback_type = PLAYBACK_SAMPLE
	add_child(_preview)

	_alog("ready web=%s streams=%d" % [OS.has_feature("web"), _streams.size()])

	if OS.has_feature("web"):
		_install_web_bgm_ended()
		_publish_ctx_to_window()
		_html_bgm_preload()
		set_process(true)
		set_process_input(true)
		set_process_unhandled_input(true)
	else:
		# Loadout가 설정을 올린 뒤 볼륨 반영 + BGM 시작
		if DisplayServer.get_name() != "headless":
			call_deferred("_boot_native_bgm")


func lobby_bgm_for_theme(_theme_id: String) -> String:
	return BGM_LOBBY


func _boot_native_bgm() -> void:
	apply_volumes()
	if _want_bgm:
		var id := _pending_bgm
		if id == "" or id == BGM_ID:
			if Loadout != null:
				id = lobby_bgm_for_theme(str(Loadout.ui_theme_id))
		play_bgm(id if id != "" else BGM_ID, true)


func _process(_dt: float) -> void:
	if not OS.has_feature("web"):
		set_process(false)
		return
	_publish_ctx_to_window()
	if _web_unlocked:
		set_process(false)


func _input(event: InputEvent) -> void:
	_try_web_unlock(event)


func _unhandled_input(event: InputEvent) -> void:
	_try_web_unlock(event)


func ensure_web_unlocked() -> void:
	## 웹: 이미 unlock된 경우 컨텍스트만 resume + BGM 재확인.
	## 미unlock이면 제스처 대기 (로딩에서 가짜 unlock 금지).
	if not OS.has_feature("web"):
		_ensure_bgm_playing()
		return
	if _web_unlocked:
		_resume_web_audio_context()
		_ensure_bgm_playing()
		return


func play_charge(pitch_scale: float, volume_db: float) -> void:
	# 가져올 때 반복 구간을 지정한 음원을 공유하고 충전 진행도만 반영한다.
	if DisplayServer.get_name() == "headless" or _charge == null or not _charge.stream:
		return
	if volume_master <= 0.001 or volume_sfx <= 0.001 or mix.shots <= 0.001:
		stop_charge()
		return
	if OS.has_feature("web") and not _web_unlocked:
		return
	_charge.pitch_scale = clampf(pitch_scale, 0.7, 1.4)
	_charge.volume_db = volume_db + _trim("charge_laser")
	if not _charge.playing:
		_charge.play()


func stop_charge() -> void:
	if is_instance_valid(_charge) and _charge.playing:
		_charge.stop()


func start_reload(weapon: String, key: String, pitch: float, duration: float) -> void:
	match weapon.trim_prefix("aw_"):
		"sniper": key = "reload_sniper"
		"grenade_launcher": key = "reload_grenade"
	if _streams.has(key):
		var clip: AudioStream = _streams[key]
		pitch = maxf(pitch, clip.get_length() / maxf(duration, 0.1))
	play(key, pitch, -2.0, 0)


func finish_reload(weapon: String) -> void:
	var key := "reload_ready"
	match weapon.trim_prefix("aw_"):
		"shotgun": key = "reload_pump"
		"grenade_launcher", "flamethrower", "emp_launcher", "taser": key = "reload_catch"
	play(key, 1.0, -2.0, 0)


func play_switch(wid: String) -> void:
	var id := "switch_" + wid
	play(id if _streams.has(id) else "weapon_switch", 1.0, -3.0, 0)


func elemental(id: String) -> void:
	if not ELEMENTAL.has(id):
		return
	var profile: Array = ELEMENTAL[id]
	# 연속 광선은 음높이를 고정하고, 단발음의 변주는 전투 난수와 분리한다.
	var pitch := 1.0 if id == "laser" else _pitch_rng.randf_range(0.963, 1.037)
	play("element_" + id, pitch, profile[0], profile[1])


func play(key: String, pitch_scale: float = 1.0, volume_db: float = 0.0, gap_ms: int = 35) -> void:
	if DisplayServer.get_name() == "headless" or not _streams.has(key) or _players.is_empty():
		return
	if volume_master <= 0.001 or volume_sfx <= 0.001:
		return
	if OS.has_feature("web") and not _web_unlocked:
		return
	var now := Time.get_ticks_msec()
	var elapsed := now - int(_last_ms.get(key, -99999))
	if elapsed < gap_ms:
		return
	if key == "xp":
		if now - int(_last_ms.get("level_up", -99999)) < 420:
			return
		_xp_step = (_xp_step + 1) % XP_STEPS.size() if elapsed < 380 else 0
		pitch_scale = XP_STEPS[_xp_step]
	elif key in BLASTS:
		# 같은 순간 발생한 폭탄, 지뢰, 연쇄 폭발은 한 번만 들려준다.
		var separation := now - _last_blast
		if separation < 120:
			return
		volume_db = minf(volume_db - 9.0, -13.0)
		if separation < 400:
			volume_db -= 4.0
		_last_blast = now
	elif SHOT_TRIM_DB.has(key):
		volume_db -= float(SHOT_TRIM_DB[key])
		if now - _last_shot < 90:
			volume_db -= 3.0
		_last_shot = now
	elif key == "weapon_switch" or key.begins_with("switch_"):
		_reload.stop()
	_last_ms[key] = now
	_play_now(key, pitch_scale, volume_db)


func _bgm_files() -> PackedStringArray:
	return BGM_LOBBY_ROTATION + BGM_ARENA_ROTATION + BGM_MIDBOSSES + PackedStringArray([BGM_FINAL])


func _is_boss_track(id: String) -> bool:
	return id == BGM_FINAL or BGM_MIDBOSSES.has(id)


func play_bgm(id: String = BGM_ID, force: bool = false) -> void:
	var logical := _logical_bgm(id)
	if logical == BGM_LOBBY and _paused:
		set_paused(false)
	_pending_bgm = logical
	if DisplayServer.get_name() == "headless":
		return
	_want_bgm = true
	if OS.has_feature("web"):
		if not force and not _web_unlocked:
			_alog("play_bgm(%s) deferred" % logical)
			return
		if volume_master <= 0.001 or volume_bgm <= 0.001:
			_html_bgm_stop()
			return
	else:
		if _bgm == null or not _has_rotation_loaded(logical):
			_alog("play_bgm skip: bgm=%s logical=%s" % [_bgm != null, logical])
			return
		if volume_master <= 0.001 or volume_bgm <= 0.001:
			if _bgm.playing:
				_bgm.stop()
			return
	var same := _bgm_id != "" and _logical_bgm(_bgm_id) == logical
	if not force and same and _is_bgm_playing():
		if OS.has_feature("web"):
			_html_bgm_set_volume()
		return
	var file_id := _current_rotation_file(logical) if same else _take_rotation_file(logical)
	_start_bgm_file(file_id)


func stop_bgm() -> void:
	_want_bgm = false
	_bgm_id = ""
	_pending_bgm = ""
	if OS.has_feature("web"):
		_html_bgm_stop()
	elif _bgm:
		if _fade:
			_fade.kill()
		_bgm.stop()
		_outgoing.stop()


func set_paused(value: bool) -> void:
	_paused = value
	_sync_levels()


func _master_gain() -> float:
	return 0.0 if _unfocused and Loadout.options.mute_unfocused else volume_master


func _music_gain() -> float:
	return volume_bgm*(0.45 if _paused and Loadout.options.duck else 1.0)


func apply_volumes() -> void:
	_sync_levels()
	_ensure_bgm_playing()


func _sync_levels() -> void:
	_set_bus_linear(BUS_MASTER, _master_gain())
	_set_bus_linear(BUS_BGM, _music_gain())
	_set_bus_linear(BUS_SFX, volume_sfx)
	if OS.has_feature("web"):
		_html_bgm_set_volume()



func _ensure_bgm_playing() -> void:
	if not _want_bgm:
		return
	if volume_master <= 0.001 or volume_bgm <= 0.001:
		return
	var logical := _pending_bgm if _pending_bgm != "" else BGM_ID
	var same := _bgm_id != "" and _logical_bgm(_bgm_id) == _logical_bgm(logical)
	if OS.has_feature("web"):
		if not _web_unlocked:
			return
		if same and _html_bgm_is_playing(_bgm_id):
			_html_bgm_set_volume()
			return
		play_bgm(logical, true)
		return
	if _bgm == null:
		return
	if not same or not _bgm.playing:
		play_bgm(logical, true)


func _channel(id: String) -> String:
	if id in BLASTS:
		return "blasts"
	if id.begins_with("reload") or id == "weapon_switch" or id.begins_with("switch_"):
		return "reloads"
	if id == "ui_click":
		return "ui"
	if id in ["hurt","hit","heartbeat","dash"]:
		return "impact"
	if id in ["xp","magnet","level_up","chest","heal","victory","pickup"]:
		return "items"
	return "shots"


func _trim(id: String) -> float:
	return linear_to_db(maxf(0.00001, mix[_channel(id)]))


func preview(category: String) -> void:
	ensure_web_unlocked()
	var info: Array = CHANNELS[category]
	_play_now(info[1],1.0,info[2],true)


func click() -> void:
	play("ui_click",1.0,-14.0,80)


func _play_now(id: String, pitch: float, volume_db: float, demo := false) -> void:
	var p := _preview if demo else (_reload if id.begins_with("reload") else _next_voice(id))
	p.stream = _streams[id]
	p.pitch_scale = clampf(pitch, 0.7, 1.4)
	p.volume_db = volume_db + _trim(id)
	if AudioServer.get_bus_index(p.bus) < 0:
		p.bus = BUS_MASTER
	p.play()


func _next_voice(id: String) -> AudioStreamPlayer:
	if id.begins_with("joint_"):
		return _players[POOL + CUE_VOICES + 1]
	if id == "weapon_switch" or id.begins_with("switch_"):
		return _weapon_swap
	var cue := id in CUES
	var start := POOL if cue else 0
	var count := CUE_VOICES if cue else POOL
	var index := _cue_cursor if cue else _cursor
	# 빈 채널을 우선하고, 전부 사용 중일 때만 순환 교체한다.
	for i in count:
		if not _players[start + index].playing:
			break
		index = (index + 1) % count
	var p := _players[start + index]
	if cue:
		_cue_cursor = (index + 1) % count
	else:
		_cursor = (index + 1) % count
	return p


func _try_web_unlock(event: InputEvent) -> void:
	if not OS.has_feature("web") or _web_unlocked:
		return
	if not (event is InputEventMouseButton or event is InputEventScreenTouch \
			or event is InputEventKey or event is InputEventJoypadButton):
		return
	if event is InputEventMouseButton and not event.pressed:
		return
	if event is InputEventScreenTouch and not event.pressed:
		return
	if event is InputEventKey and not event.pressed:
		return
	if event is InputEventJoypadButton and not event.pressed:
		return
	_unlock_tries += 1
	_alog("gesture try=%d type=%s" % [_unlock_tries, event.get_class()])
	_finish_web_unlock()


func _finish_web_unlock() -> void:
	if _web_unlocked:
		return
	_publish_ctx_to_window()
	var ctx := _resume_web_audio_context()
	_alog("unlock ctx=%s" % ctx)
	var master_idx := AudioServer.get_bus_index(BUS_MASTER)
	if master_idx >= 0:
		AudioServer.set_bus_mute(master_idx, false)
	apply_volumes()
	_web_unlocked = true
	play_bgm(_pending_bgm if _pending_bgm != "" else BGM_ID, true)
	set_process_input(false)
	set_process_unhandled_input(false)
	_alog("fully unlocked")


func _load_streams() -> void:
	var ids := SFX_IDS.duplicate()
	for id in ELEMENTAL:
		ids.append("element_" + id)
	for wid in WeaponCatalog.pickable_ids():
		ids.append("switch_" + wid)
	for number in range(1,37):
		ids.append("joint_%02d" % number)
	for id in ids:
		var path: String = SFX_DIR + id + ".wav"
		if not ResourceLoader.exists(path):
			_alog("missing sfx: %s" % path)
			continue
		var stream: AudioStream = load(path)
		if stream == null:
			continue
		if OS.has_feature("web") and AudioServer.has_method("register_stream_as_sample"):
			AudioServer.register_stream_as_sample(stream)
		_streams[id] = stream

	if not OS.has_feature("web"):
		for bgm_id in _bgm_files():
			_load_native_bgm(bgm_id)

	_alog("loaded count=%d" % _streams.size())


func _load_native_bgm(bgm_id: String) -> void:
	var bgm_path := _find_bgm_path(bgm_id)
	if bgm_path == "":
		_alog("missing bgm: %s" % bgm_id)
		return
	var bgm_stream: AudioStream = load(bgm_path)
	if bgm_stream == null:
		_alog("missing bgm stream: %s" % bgm_path)
		return
	bgm_stream = bgm_stream.duplicate()
	if bgm_stream is AudioStreamOggVorbis:
		bgm_stream.loop = _is_boss_track(bgm_id)
	elif bgm_stream is AudioStreamWAV:
		(bgm_stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_DISABLED
	_streams[bgm_id] = bgm_stream
	_alog("loaded native bgm %s" % bgm_id)


func _find_bgm_path(bgm_id: String) -> String:
	var exts: PackedStringArray = [".ogg", ".wav"]
	for ext in exts:
		var path: String = BGM_DIR + bgm_id + ext
		if ResourceLoader.exists(path):
			return path
	return ""


func _logical_bgm(id: String) -> String:
	if id == BGM_LOBBY or BGM_LOBBY_ROTATION.has(id) or id.begins_with("bgm_lobby"):
		return BGM_LOBBY
	if id == BGM_ARENA or BGM_ARENA_ROTATION.has(id):
		return BGM_ARENA
	return id


func _rotation_of(logical: String) -> PackedStringArray:
	if logical == BGM_LOBBY:
		return BGM_LOBBY_ROTATION
	if logical == BGM_ARENA:
		return BGM_ARENA_ROTATION
	return PackedStringArray()


func _file_for_index(logical: String, idx: int) -> String:
	var rot := _rotation_of(logical)
	if rot.is_empty():
		return logical
	var n := rot.size()
	var i := idx % n
	if i < 0:
		i += n
	return rot[i]


func _take_rotation_file(logical: String) -> String:
	var rot := _rotation_of(logical)
	if rot.is_empty():
		return logical
	var idx := int(_rot_next.get(logical, 0))
	_rot_current[logical] = idx
	_rot_next[logical] = (idx + 1) % rot.size()
	return _file_for_index(logical, idx)


func _current_rotation_file(logical: String) -> String:
	return _file_for_index(logical, int(_rot_current.get(logical, 0)))


func _has_rotation_loaded(logical: String) -> bool:
	var rot := _rotation_of(logical)
	if rot.is_empty():
		return _streams.has(logical)
	for file_id in rot:
		if _streams.has(file_id):
			return true
	return false


func _is_bgm_playing() -> bool:
	if OS.has_feature("web"):
		return _html_bgm_is_playing(_bgm_id)
	return _bgm != null and _bgm.playing


func _start_bgm_file(file_id: String) -> void:
	_bgm_id = file_id
	if OS.has_feature("web"):
		_html_bgm_play(file_id, _is_boss_track(file_id))
		return
	if _bgm == null or not _streams.has(file_id):
		_alog("play_bgm skip: bgm=%s has=%s" % [_bgm != null, _streams.has(file_id)])
		return
	if _fade:
		_fade.kill()
	_outgoing.stop()
	var blending: bool = _bgm.playing and _bgm.stream != _streams[file_id]
	if blending:
		_bgm.finished.disconnect(_on_bgm_track_finished)
		var old := _bgm
		_bgm = _outgoing
		_outgoing = old
		_bgm.finished.connect(_on_bgm_track_finished)
	_bgm.stream = _streams[file_id]
	_bgm.volume_linear = 0.0 if blending else 1.0
	_bgm.play()
	if blending:
		_fade = create_tween().set_parallel()
		_fade.tween_property(_outgoing,"volume_linear",0.0,0.42)
		_fade.tween_property(_bgm,"volume_linear",1.0,0.42)
		_fade.chain().tween_callback(_outgoing.stop)
	_alog("native play_bgm(%s)" % file_id)


func _on_bgm_track_finished() -> void:
	if not _want_bgm:
		return
	if volume_master <= 0.001 or volume_bgm <= 0.001:
		return
	# 깨진 스트림이 finished를 즉시 다시 쏘면 곡 전환이 재귀에 빠진다.
	var now := Time.get_ticks_msec()
	if now - _bgm_advanced_ms < 500:
		_alog("bgm advance skipped")
		return
	_bgm_advanced_ms = now
	var logical := _logical_bgm(_pending_bgm if _pending_bgm != "" else _bgm_id)
	if _rotation_of(logical).is_empty():
		return
	_start_bgm_file(_take_rotation_file(logical))


func _on_web_bgm_ended(args: Array) -> void:
	if args.is_empty():
		return
	if str(args[0]) != _bgm_id:
		return
	_on_bgm_track_finished()


func _install_web_bgm_ended() -> void:
	if not OS.has_feature("web") or _web_bgm_ended_cb != null:
		return
	_web_bgm_ended_cb = JavaScriptBridge.create_callback(_on_web_bgm_ended)
	JavaScriptBridge.get_interface("window").__saOnBgmEnded = _web_bgm_ended_cb


func _ensure_buses() -> void:
	_ensure_bus(BUS_BGM)
	_ensure_bus(BUS_SFX)
	var limiter := AudioEffectHardLimiter.new()
	limiter.ceiling_db = -1.5
	AudioServer.add_bus_effect(AudioServer.get_bus_index(BUS_MASTER),limiter)


func _ensure_bus(name: String) -> void:
	if AudioServer.get_bus_index(name) >= 0:
		return
	var idx := AudioServer.bus_count
	AudioServer.bus_count = idx + 1
	AudioServer.set_bus_name(idx, name)
	AudioServer.set_bus_send(idx, BUS_MASTER)


func _set_bus_linear(bus: String, linear: float) -> void:
	var idx := AudioServer.get_bus_index(bus)
	if idx < 0:
		return
	var v := clampf(linear, 0.0, 1.0)
	AudioServer.set_bus_mute(idx, v <= 0.001)
	AudioServer.set_bus_volume_db(idx, linear_to_db(maxf(v, 0.0001)))


func _alog(msg: String) -> void:
	var line := "[Audio] %s" % msg
	print(line)
	if OS.has_feature("web"):
		JavaScriptBridge.eval("console.log(%s)" % JSON.stringify(line))


func _publish_ctx_to_window() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("""
		(function () {
			try {
				if (typeof GodotAudio !== 'undefined' && GodotAudio.ctx) {
					window.__godotAudioContext = GodotAudio.ctx;
					window.GodotAudio = GodotAudio;
				}
			} catch (e) {}
		})();
	""")


func _resume_web_audio_context() -> String:
	if not OS.has_feature("web"):
		return "n/a"
	var state: Variant = JavaScriptBridge.eval("""
		(function () {
			try {
				var ctx = (typeof GodotAudio !== 'undefined' && GodotAudio.ctx)
					|| window.__godotAudioContext || null;
				if (!ctx) return 'no-ctx';
				window.__godotAudioContext = ctx;
				if (ctx.state === 'suspended' && ctx.resume) ctx.resume();
				try {
					var buf = ctx.createBuffer(1, 1, 22050);
					var src = ctx.createBufferSource();
					src.buffer = buf;
					src.connect(ctx.destination);
					src.start(0);
				} catch (e2) {}
				return String(ctx.state);
			} catch (e) {
				return 'error:' + String(e);
			}
		})();
	""")
	return str(state)


func _html_bgm_preload() -> void:
	JavaScriptBridge.eval("""
		(function () {
			const tracks = window.__saBgm = {};
			window.__saBgmVol = 0;
			for (const id of %s) {
				const a = new Audio('bgm/'+id+'.ogg'+(window.arenaBuild ? '?v='+window.arenaBuild : ''));
				a.preload = id === 'bgm_lobby_a' ? 'auto' : 'metadata';
				a.gain = 0;
				a.addEventListener('ended', () => {
					if (id === window.__saCurrent && window.__saOnBgmEnded) window.__saOnBgmEnded(id);
				});
				tracks[id] = a;
			}
			window.__saSetVolume = v => {
				window.__saBgmVol = v;
				for (const a of Object.values(tracks)) a.volume = v * a.gain;
			};
			window.__saSwitch = (id, loop, volume) => {
				const old = tracks[window.__saCurrent], next = tracks[id];
				window.__saCurrent = id;
				clearInterval(window.__saFade);
				const fade = old && next && old !== next && !old.paused;
				for (const a of Object.values(tracks)) {
					if (a === next || (fade && a === old)) continue;
					a.pause();
					a.gain = 0;
					if (a.currentTime) a.currentTime = 0;
				}
				if (!next) return;
				next.loop = loop;
				next.gain = fade ? 0 : 1;
				window.__saSetVolume(volume);
				next.play().catch(err => console.warn('[Audio] '+id,err));
				if (!fade) return;
				const start = performance.now(), initial = old.gain;
				window.__saFade = setInterval(() => {
					const t = Math.min(1,(performance.now()-start)/420);
					old.gain = initial*(1-t);
					next.gain = t;
					window.__saSetVolume(window.__saBgmVol);
					if (t >= 1) {
						clearInterval(window.__saFade);
						old.pause();
						old.currentTime = 0;
					}
				},25);
			};
		})();
	""" % JSON.stringify(Array(_bgm_files())))


func _html_bgm_play(id: String, loop_track: bool) -> void:
	var vol := clampf(_music_gain() * _master_gain(),0,1)
	JavaScriptBridge.eval("window.__saSwitch(%s,%s,%s)" % [JSON.stringify(id), JSON.stringify(loop_track), JSON.stringify(vol)])


func _html_bgm_is_playing(id: String) -> bool:
	return bool(JavaScriptBridge.eval("!window.__saBgm?.[%s]?.paused" % JSON.stringify(id)))


func _html_bgm_stop() -> void:
	JavaScriptBridge.eval("window.__saSwitch?.(null,false,0)")


func _html_bgm_set_volume() -> void:
	var vol := clampf(_music_gain() * _master_gain(),0,1)
	JavaScriptBridge.eval("window.__saSetVolume?.(%s)" % JSON.stringify(vol))


func shutdown() -> void:
	stop_bgm()
	stop_charge()
	for player in _players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	if is_instance_valid(_preview):
		_preview.stop()
		_preview.stream = null
	if is_instance_valid(_bgm):
		_bgm.stream = null
		_outgoing.stream = null
	if is_instance_valid(_charge):
		_charge.stream = null


func _notification(what: int) -> void:
	if what in [NOTIFICATION_APPLICATION_FOCUS_IN,NOTIFICATION_APPLICATION_FOCUS_OUT] and is_node_ready():
		_unfocused = what == NOTIFICATION_APPLICATION_FOCUS_OUT
		_sync_levels()
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()
