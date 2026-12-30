extends CanvasLayer

## 모바일 웹 조작용. 터치가 있는 웹에서만 켜고, 데스크톱 마우스는 그대로 둔다.

var enabled: bool = false
var move_held: bool = false
var aim_held: bool = false
var move_vector: Vector2 = Vector2.ZERO
var aim_vector: Vector2 = Vector2.ZERO

var _player: Node
var _hud: Node
var _root: Control
var _move_stick: Control
var _fire_sticks: Array[Stick] = []
var _fire_indices := [-1, -1]
var _fire_origins := [Vector2.ZERO, Vector2.ZERO]
var _order: Array[int] = []
var _hint: Label
var _move_index: int = -1
var _move_origin: Vector2 = Vector2.ZERO

const STICK_RADIUS := 58.0
const KNOB_LIMIT := 42.0
const DEADZONE := 12.0


func _ready() -> void:
	add_to_group("touch_controls")
	layer = 20
	process_mode = Node.PROCESS_MODE_ALWAYS
	enabled = _should_enable()
	if not enabled:
		return
	_build()


func bind_game(player: Node, hud: Node) -> void:
	_player = player
	_hud = hud
	if not enabled or _hud == null:
		return
	var help: Label = _hud.get("help_label") as Label
	if help != null:
		help.text = "왼쪽 스틱 이동 | 오른쪽 1·2를 끌어 조준 및 발사 | 대시 | 일시정지"
		if Loadout.trial == "grounded":
			help.text = help.text.replace("대시", "대시 사용 불가")


func _should_enable() -> bool:
	if OS.has_feature("mobile"):
		return true
	if OS.has_feature("web") and _web_has_touch():
		return true
	return false


func _web_has_touch() -> bool:
	var detected: Variant = JavaScriptBridge.eval("(navigator.maxTouchPoints||0)>0", true)
	return bool(detected)


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_hint = Label.new()
	_hint.text = "가로로 돌리면 플레이하기 쉽습니다."
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_hint.offset_left = -220
	_hint.offset_right = 220
	_hint.offset_top = 72
	_hint.offset_bottom = 100
	_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_font(_hint, 14, Color(0.95, 0.9, 0.82), "medium")
	_root.add_child(_hint)

	var pause := Button.new()
	pause.text = "일시정지"
	pause.custom_minimum_size = Vector2(132, 52)
	pause.set_anchors_preset(Control.PRESET_TOP_LEFT)
	pause.offset_left = 16
	pause.offset_top = 16
	pause.offset_right = 148
	pause.offset_bottom = 68
	UiTheme.style_button(pause, false)
	UiTheme.apply_font(pause, 14, Color(0.96, 0.94, 0.9), "semibold")
	pause.pressed.connect(_on_pause)
	_root.add_child(pause)

	_move_stick = Stick.new()
	_move_stick.custom_minimum_size = Vector2(150, 150)
	_move_stick.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_move_stick.offset_left = 28
	_move_stick.offset_top = -188
	_move_stick.offset_right = 178
	_move_stick.offset_bottom = -38
	_move_stick.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_move_stick)

	for i in 2:
		var stick := Stick.new()
		stick.index = i + 1
		stick.name = "FireStick%d" % (i + 1)
		stick.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		stick.offset_left = -178
		stick.offset_top = -188
		stick.offset_right = -28
		stick.offset_bottom = -38
		stick.mouse_filter = Control.MOUSE_FILTER_STOP
		_fire_sticks.append(stick)
		_root.add_child(stick)

	var dash := Button.new()
	dash.text = "대시"
	dash.disabled = Loadout.trial == "grounded"
	dash.custom_minimum_size = Vector2(108, 52)
	dash.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	dash.offset_left = -290
	dash.offset_top = -118
	dash.offset_right = -182
	dash.offset_bottom = -66
	UiTheme.style_button(dash, true)
	UiTheme.apply_font(dash, 16, Color(1, 0.96, 0.9), "semibold")
	dash.pressed.connect(_on_dash)
	_root.add_child(dash)
	pause.position = Vector2(164,34) if Loadout.test_controls() else Vector2(10,110)
	for item in [[_move_stick,false],[_fire_sticks[0],true],[_fire_sticks[1],true],[dash,true]]:
		var control: Control = item[0]
		control.pivot_offset = Vector2(control.size.x if item[1] else 0,control.size.y)
		control.scale = Vector2.ONE * float(Loadout.options.touch)
		control.position.x += (-1 if item[1] else 1) * Loadout.options.inset
		control.position.y -= Loadout.options.inset
	# 두 조준판을 위아래로 배치해 크기와 안전 여백을 바꿔도 대시와 겹치지 않는다.
	_fire_sticks[1].position.y -= 154 * Loadout.options.touch
	dash.position.x -= maxf(0,150*(Loadout.options.touch-1))


func fire_slot() -> int:
	return -1 if _order.is_empty() else _order.back()


func _process(_delta: float) -> void:
	if not enabled or _root == null:
		return
	var blocked := get_tree().paused or _ui_blocking()
	if blocked:
		_release_move()
		_release_fire(0)
		_release_fire(1)
	_root.visible = not blocked
	if is_instance_valid(_player):
		_fire_sticks[1].modulate.a = 1.0 if _player.weapons_picked_count > 1 else 0.58
	if _hint != null:
		var vp := get_viewport().get_visible_rect().size
		_hint.visible = vp.y > vp.x + 40.0


func _ui_blocking() -> bool:
	if not Game.running:
		return true
	if _player != null and is_instance_valid(_player) and bool(_player.get("choosing_passive")):
		return true
	if _hud == null or not is_instance_valid(_hud):
		return false
	if bool(_hud.get("_pause_open")):
		return true
	var passive: CanvasItem = _hud.get("passive_select") as CanvasItem
	if passive != null and passive.visible:
		return true
	var overlay: CanvasItem = _hud.get("overlay") as CanvasItem
	if overlay != null and overlay.visible:
		return true
	if _hud.has_method("_chest_ui_visible") and bool(_hud.call("_chest_ui_visible")):
		return true
	return false


func _input(event: InputEvent) -> void:
	if not enabled or _root == null or not _root.visible or get_tree().paused or _ui_blocking():
		return
	if event is InputEventScreenTouch:
		_on_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_on_screen_drag(event as InputEventScreenDrag)


func _on_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed and not event.canceled:
		if _move_index < 0 and _move_stick.get_global_rect().has_point(event.position):
			_move_index = event.index
			_move_origin = event.position
			move_held = true
			move_vector = Vector2.ZERO
			(_move_stick as Stick).knob = Vector2.ZERO
			_move_stick.queue_redraw()
			get_viewport().set_input_as_handled()
			return
		for slot in 2:
			var stick := _fire_sticks[slot]
			if _fire_indices[slot] >= 0 or not stick.get_global_rect().has_point(event.position):
				continue
			_fire_indices[slot] = event.index
			_fire_origins[slot] = event.position
			_order.append(slot)
			_sync_aim()
			get_viewport().set_input_as_handled()
			return
		return
	if event.index == _move_index:
		_release_move()
		get_viewport().set_input_as_handled()
	elif event.index in _fire_indices:
		_release_fire(_fire_indices.find(event.index))
		get_viewport().set_input_as_handled()


func _on_screen_drag(event: InputEventScreenDrag) -> void:
	if event.index == _move_index:
		var delta := event.position - _move_origin
		(_move_stick as Stick).knob = delta.limit_length(KNOB_LIMIT)
		_move_stick.queue_redraw()
		move_vector = delta.normalized() if delta.length() >= DEADZONE else Vector2.ZERO
		get_viewport().set_input_as_handled()
	elif event.index in _fire_indices:
		var slot := _fire_indices.find(event.index)
		_fire_sticks[slot].knob = (event.position - _fire_origins[slot]).limit_length(KNOB_LIMIT)
		_sync_aim()
		get_viewport().set_input_as_handled()


func _sync_aim() -> void:
	var slot := fire_slot()
	aim_held = slot >= 0
	var knob := _fire_sticks[slot].knob if aim_held else Vector2.ZERO
	aim_vector = knob.normalized() if knob.length() >= DEADZONE else Vector2.ZERO
	for i in 2:
		_fire_sticks[i].active = slot == i
		_fire_sticks[i].queue_redraw()


func _release_move() -> void:
	_move_index = -1
	move_held = false
	move_vector = Vector2.ZERO
	if _move_stick is Stick:
		(_move_stick as Stick).knob = Vector2.ZERO
		_move_stick.queue_redraw()


func _release_fire(slot: int) -> void:
	if _fire_indices[slot] < 0:
		return
	_fire_indices[slot] = -1
	_fire_sticks[slot].knob = Vector2.ZERO
	_order.erase(slot)
	_sync_aim()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and enabled:
		_release_move()
		_release_fire(0)
		_release_fire(1)


func _on_dash() -> void:
	Sfx.ensure_web_unlocked()
	if _player != null and is_instance_valid(_player) and _player.has_method("_try_dash"):
		_player.call("_try_dash")


func _on_pause() -> void:
	Sfx.ensure_web_unlocked()
	if _hud != null and is_instance_valid(_hud) and _hud.has_method("_toggle_pause_modal"):
		_hud.call("_toggle_pause_modal")


class Stick extends Control:
	var knob: Vector2 = Vector2.ZERO
	var index := 0
	var active := false

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, 58.0, Color(0.05, 0.03, 0.04, 0.45))
		draw_arc(center, 58.0, 0.0, TAU, 28, Color("ffbd63") if active else Color("f2d1b8d9"), 5.0 if active else 3.0, true)
		draw_circle(center + knob, 22.0, Color(0.95, 0.9, 0.84, 0.92))
		if index:
			draw_string(UiTheme.semibold_font(), center + knob + Vector2(-21, 8), str(index), HORIZONTAL_ALIGNMENT_CENTER, 42, 24, Color("291a30"))
