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

const BLASTS := ["explosion", "support_bomb", "support_mine", "emp_blast"]
const SHOT_TRIM_DB := {
	"gunshot": 7, "shot_pistol": 7, "shot_shotgun": 7, "shot_assault": 7,
	"shot_sniper": 7, "shot_mg": 7, "shot_flame": 8, "shot_taser": 12,
	"shot_emp": 7, "emp_shot": 8, "support_mortar": 7, "support_laser": 7, "electric": 7,
}

const SFX_IDS := [
	"reload_sniper", "reload_grenade", "reload_catch", "reload_pump",
	"gunshot", "reload", "dash", "hurt", "hit",
	"weapon_switch", "explosion", "electric", "pickup",
	"xp", "gold", "heal", "magnet", "chest", "level_up", "victory", "reload_ready",
	"shot_pistol", "shot_shotgun", "shot_assault", "shot_sniper",
	"shot_mg", "shot_flame", "shot_taser", "shot_emp", "emp_shot", "emp_blast",
	"reload_pistol", "reload_shotgun", "reload_rifle", "reload_heavy", "reload_energy", "reload_flame",
	"support_bomb", "support_mine", "support_mortar", "support_laser", "support_deploy",
	"charge_laser",
]

var volume_master: float = 1.0
var volume_bgm: float = 0.72
var volume_sfx: float = 0.9

var _streams: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _reload: AudioStreamPlayer
var _last_blast := -99999
var _last_shot := -99999
var _xp_step := 0
var _cursor := 0
var _cue_cursor := 0
var _last_ms: Dictionary = {}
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
var _charge_key: String = ""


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

	for i in POOL + CUE_VOICES + 1:
		var p := AudioStreamPlayer.new()
		p.bus = BUS_SFX
		p.volume_db = 0.0
		if OS.has_feature("web"):
			p.playback_type = PLAYBACK_SAMPLE
		add_child(p)
		_players.append(p)

	# 장전은 전용 채널에서만 재생해 무기 전환과 장전 완료 시 이전 소리를 끊는다.
	_reload = _players.back()
	_charge = AudioStreamPlayer.new()
	_charge.bus = BUS_SFX
	_charge.volume_db = 0.0
	if OS.has_feature("web"):
		_charge.playback_type = PLAYBACK_SAMPLE
	add_child(_charge)

	if not OS.has_feature("web"):
		_bgm = AudioStreamPlayer.new()
		_bgm.bus = BUS_BGM
		_bgm.volume_db = 0.0
		_bgm.finished.connect(_on_bgm_track_finished)
		add_child(_bgm)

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


func play_charge(key: String, pitch_scale: float, volume_db: float) -> void:
	## 같은 키를 루프로 유지하고 피치/음량만 갱신한다. 레이저 소총 충전용.
	if DisplayServer.get_name()=="headless" or _charge == null or not _streams.has(key):
		return
	if volume_master <= 0.001 or volume_sfx <= 0.001:
		stop_charge()
		return
	if OS.has_feature("web") and not _web_unlocked:
		return
	if _charge_key != key or not _charge.playing:
		var stream: AudioStream = _streams[key]
		if stream is AudioStreamWAV:
			stream = (stream as AudioStreamWAV).duplicate()
			(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
			if OS.has_feature("web") and AudioServer.has_method("register_stream_as_sample"):
				AudioServer.register_stream_as_sample(stream)
		_charge.stream = stream
		_charge_key = key
		_charge.play()
	_charge.pitch_scale = clampf(pitch_scale, 0.7, 1.4)
	_charge.volume_db = volume_db


func stop_charge() -> void:
	_charge_key = ""
	if _charge != null and _charge.playing:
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
	elif key == "weapon_switch":
		_reload.stop()
	_last_ms[key] = now
	_play_now(key, pitch_scale, volume_db)


func _bgm_files() -> PackedStringArray:
	return BGM_LOBBY_ROTATION + BGM_ARENA_ROTATION + BGM_MIDBOSSES + PackedStringArray([BGM_FINAL])


func _is_boss_track(id: String) -> bool:
	return id == BGM_FINAL or BGM_MIDBOSSES.has(id)


func play_bgm(id: String = BGM_ID, force: bool = false) -> void:
	var logical := _logical_bgm(id)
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
		_bgm.stop()


func apply_volumes() -> void:
	_set_bus_linear(BUS_MASTER, volume_master)
	_set_bus_linear(BUS_BGM, volume_bgm)
	_set_bus_linear(BUS_SFX, volume_sfx)
	if OS.has_feature("web"):
		_html_bgm_set_volume()
	# 볼륨을 0→복구하거나 설정 로드 후 BGM이 꺼져 있으면 재시작
	_ensure_bgm_playing()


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


func _play_now(id: String, pitch: float, volume_db: float) -> void:
	var p := _reload if id.begins_with("reload") else _next_voice(id)
	p.stream = _streams[id]
	p.pitch_scale = clampf(pitch, 0.7, 1.4)
	p.volume_db = volume_db
	if AudioServer.get_bus_index(p.bus) < 0:
		p.bus = BUS_MASTER
	p.play()


func _next_voice(id: String) -> AudioStreamPlayer:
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
	if _streams.has("weapon_switch"):
		_play_now("weapon_switch", 1.0, -6.0)
	_web_unlocked = true
	play_bgm(_pending_bgm if _pending_bgm != "" else BGM_ID, true)
	set_process_input(false)
	set_process_unhandled_input(false)
	_alog("fully unlocked")


func _load_streams() -> void:
	for id in SFX_IDS:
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
	_bgm.stream = _streams[file_id]
	_bgm.play()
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
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("""
		(function () {
			window.__saBgm = window.__saBgm || {};
			window.__saBgmVol = window.__saBgmVol || 0.72;
			window.__saBgmFadeOut = 2.5;
			window.__saBgmFadeIn = 1.0;
			window.__saBindBgm = window.__saBindBgm || function (a, id) {
				if (a.__saBound) return;
				a.__saBound = true;
				a.__saId = id;
				a.__saLoop = true;
				a.__saFading = false;
				a.__saFadeIn = null;
				a.addEventListener('timeupdate', function () {
					if (!a.__saLoop || !a.duration || a.paused || a.__saFading) return;
					var left = a.duration - a.currentTime;
					if (left <= window.__saBgmFadeOut && left > 0.05) {
						a.__saFading = true;
					}
					if (a.__saFading) {
						var t = Math.max(0, a.duration - a.currentTime);
						a.volume = Math.max(0, window.__saBgmVol * (t / window.__saBgmFadeOut));
					}
				});
				a.addEventListener('ended', function () {
					if (a.__saAlt) {
						if (window.__saOnBgmEnded) window.__saOnBgmEnded(a.__saId);
						return;
					}
					if (!a.__saLoop) return;
					a.__saFading = false;
					if (a.__saFadeIn) { clearInterval(a.__saFadeIn); a.__saFadeIn = null; }
					try { a.currentTime = 0; } catch (e) {}
					a.volume = 0;
					var p = a.play();
					var startFade = function () {
						var t0 = performance.now();
						a.__saFadeIn = setInterval(function () {
							var u = Math.min(1, (performance.now() - t0) / (window.__saBgmFadeIn * 1000));
							a.volume = window.__saBgmVol * u;
							if (u >= 1) {
								clearInterval(a.__saFadeIn);
								a.__saFadeIn = null;
								a.volume = window.__saBgmVol;
							}
						}, 40);
					};
					if (p && p.then) p.then(startFade).catch(function (e) {
						console.warn('[Audio/html] loop restart fail', id, String(e));
					});
					else startFade();
				});
			};
			%s.forEach(function (id) {
				if (!window.__saBgm[id]) {
					var a = new Audio('bgm/' + id + '.ogg' + (window.arenaBuild ? '?v=' + window.arenaBuild : ''));
					a.preload = id === 'bgm_lobby_a' ? 'auto' : 'metadata';
					a.loop = false;
					window.__saBindBgm(a, id);
					window.__saBgm[id] = a;
				}
			});
			console.log('[Audio/html] preload lobby, arena and bosses');
		})();
	""" % JSON.stringify(Array(_bgm_files())))


func _html_bgm_play(id: String, loop_track: bool) -> void:
	if not OS.has_feature("web"):
		return
	var vol := clampf(volume_bgm * volume_master, 0.0, 1.0)
	var js := """
		(function () {
			try {
				window.__saBgm = window.__saBgm || {};
				window.__saBgmVol = %s;
				var id = %s;
				Object.keys(window.__saBgm).forEach(function (k) {
					var el = window.__saBgm[k];
					if (!el || k === id) return;
					el.pause();
					if (el.__saFadeIn) { clearInterval(el.__saFadeIn); el.__saFadeIn = null; }
					el.__saFading = false;
					try { el.currentTime = 0; } catch (e) {}
				});
				var a = window.__saBgm[id];
				if (!a) {
					a = new Audio('bgm/' + id + '.ogg' + (window.arenaBuild ? '?v=' + window.arenaBuild : ''));
					a.preload = 'auto';
					a.loop = false;
					window.__saBgm[id] = a;
				}
				if (window.__saBindBgm) window.__saBindBgm(a, id);
				a.loop = %s;
				a.__saAlt = !a.loop;
				a.__saLoop = false;
				a.__saFading = false;
				if (a.__saFadeIn) { clearInterval(a.__saFadeIn); a.__saFadeIn = null; }
				a.volume = window.__saBgmVol;
				var p = a.play();
				if (p && p.then) {
					p.then(function () {
						console.log('[Audio/html] playing', id, 'vol=' + a.volume);
					}).catch(function (e) {
						console.warn('[Audio/html] play fail', id, String(e));
					});
				}
			} catch (e) {
				console.warn('[Audio/html] play error', e);
			}
		})();
	""" % [JSON.stringify(vol), JSON.stringify(id), JSON.stringify(loop_track)]
	JavaScriptBridge.eval(js)
	_alog("html5 play_bgm(%s) vol=%.2f" % [id, vol])


func _html_bgm_is_playing(id: String) -> bool:
	if not OS.has_feature("web"):
		return false
	var r: Variant = JavaScriptBridge.eval("""
		(function () {
			var a = (window.__saBgm || {})[%s];
			return !!(a && !a.paused && a.currentTime > 0);
		})();
	""" % JSON.stringify(id))
	return bool(r)


func _html_bgm_stop() -> void:
	if not OS.has_feature("web"):
		return
	JavaScriptBridge.eval("""
		(function () {
			var m = window.__saBgm || {};
			Object.keys(m).forEach(function (k) {
				if (!m[k]) return;
				m[k].pause();
				if (m[k].__saFadeIn) { clearInterval(m[k].__saFadeIn); m[k].__saFadeIn = null; }
				m[k].__saFading = false;
				try { m[k].currentTime = 0; } catch (e) {}
			});
		})();
	""")


func _html_bgm_set_volume() -> void:
	if not OS.has_feature("web"):
		return
	var vol := clampf(volume_bgm * volume_master, 0.0, 1.0)
	JavaScriptBridge.eval("""
		(function () {
			var vol = %s;
			window.__saBgmVol = vol;
			var m = window.__saBgm || {};
			Object.keys(m).forEach(function (k) {
				var a = m[k];
				if (!a || a.__saFading || a.__saFadeIn) return;
				a.volume = Math.max(0, Math.min(1, vol));
			});
		})();
	""" % JSON.stringify(vol))


func shutdown() -> void:
	stop_bgm()
	stop_charge()
	for player in _players:
		if is_instance_valid(player):
			player.stop()
			player.stream = null
	if is_instance_valid(_bgm):
		_bgm.stream = null
	if is_instance_valid(_charge):
		_charge.stream = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		shutdown()
