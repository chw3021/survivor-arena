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
var _aim_stick: Control
var _swap_button: Button
var _hint: Label
var _move_index: int = -1
var _aim_index: int = -1
var _move_origin: Vector2 = Vector2.ZERO
var _aim_origin: Vector2 = Vector2.ZERO

const STICK_RADIUS := 58.0
const KNOB_LIMIT := 42.0
const DEADZONE := 12.0


func _ready() -> void:
	add_to_group("touch_controls")
	layer = 20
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
		help.text = "왼쪽 스틱 이동 | 오른쪽 스틱 조준/공격 | 대시 | 일시정지"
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

	_aim_stick = Stick.new()
	_aim_stick.custom_minimum_size = Vector2(150, 150)
	_aim_stick.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_aim_stick.offset_left = -178
	_aim_stick.offset_top = -188
	_aim_stick.offset_right = -28
	_aim_stick.offset_bottom = -38
	_aim_stick.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(_aim_stick)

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
	for item in [[_move_stick,false],[_aim_stick,true],[dash,true]]:
		var control: Control = item[0]
		control.pivot_offset = Vector2(control.size.x if item[1] else 0,control.size.y)
		control.scale = Vector2.ONE * float(Loadout.options.touch)
		control.position.x += (-1 if item[1] else 1) * Loadout.options.inset
		control.position.y -= Loadout.options.inset
	dash.position.x -= maxf(0,150*(Loadout.options.touch-1))
	for i in 2:
		var btn := Button.new()
		btn.text = ["역할 교체" if not Loadout.lab_config.is_empty() else "교체","재장전"][i]
		_root.add_child(btn)
		btn.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		btn.size = Vector2(108,52)
		btn.position = dash.position + Vector2(-116*i,-64-maxf(0,52*(Loadout.options.touch-1)))
		UiTheme.style_button(btn)
		UiTheme.apply_font(btn,16,UiTheme.C_TEXT,"semibold")
		btn.pressed.connect(_tap.bind(["weapon_next","reload"][i]))
		if i == 0:
			_swap_button = btn


func _tap(action: String) -> void:
	Input.action_press(action)
	await get_tree().physics_frame
	await get_tree().physics_frame
	Input.action_release(action)


func _process(_delta: float) -> void:
	if not enabled or _root == null:
		return
	var blocked := _ui_blocking()
	if blocked:
		_release_move()
		_release_aim()
	_root.visible = not blocked
	if _swap_button and is_instance_valid(_player):
		_swap_button.disabled = _player.weapons_picked_count < 2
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
	if not enabled or _root == null or not _root.visible:
		return
	if event is InputEventScreenTouch:
		_on_screen_touch(event as InputEventScreenTouch)
	elif event is InputEventScreenDrag:
		_on_screen_drag(event as InputEventScreenDrag)


func _on_screen_touch(event: InputEventScreenTouch) -> void:
	if event.pressed:
		if _move_stick.get_global_rect().has_point(event.position):
			_move_index = event.index
			_move_origin = event.position
			move_held = true
			move_vector = Vector2.ZERO
			(_move_stick as Stick).knob = Vector2.ZERO
			_move_stick.queue_redraw()
			get_viewport().set_input_as_handled()
		elif _aim_stick.get_global_rect().has_point(event.position):
			_aim_index = event.index
			_aim_origin = event.position
			aim_held = true
			aim_vector = Vector2.ZERO
			(_aim_stick as Stick).knob = Vector2.ZERO
			_aim_stick.queue_redraw()
			get_viewport().set_input_as_handled()
		return
	if event.index == _move_index:
		_release_move()
		get_viewport().set_input_as_handled()
	elif event.index == _aim_index:
		_release_aim()
		get_viewport().set_input_as_handled()


func _on_screen_drag(event: InputEventScreenDrag) -> void:
	if event.index == _move_index:
		_apply_drag(event.position - _move_origin, true)
		get_viewport().set_input_as_handled()
	elif event.index == _aim_index:
		_apply_drag(event.position - _aim_origin, false)
		get_viewport().set_input_as_handled()


func _apply_drag(delta: Vector2, is_move: bool) -> void:
	var stick: Stick = (_move_stick if is_move else _aim_stick) as Stick
	var knob := delta.limit_length(KNOB_LIMIT)
	stick.knob = knob
	stick.queue_redraw()
	if delta.length() < DEADZONE:
		if is_move:
			move_vector = Vector2.ZERO
		else:
			aim_vector = Vector2.ZERO
		return
	var dir := delta.normalized()
	if is_move:
		move_vector = dir
	else:
		aim_vector = dir


func _release_move() -> void:
	_move_index = -1
	move_held = false
	move_vector = Vector2.ZERO
	if _move_stick is Stick:
		(_move_stick as Stick).knob = Vector2.ZERO
		_move_stick.queue_redraw()


func _release_aim() -> void:
	_aim_index = -1
	aim_held = false
	aim_vector = Vector2.ZERO
	if _aim_stick is Stick:
		(_aim_stick as Stick).knob = Vector2.ZERO
		_aim_stick.queue_redraw()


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

	func _draw() -> void:
		var center := size * 0.5
		draw_circle(center, 58.0, Color(0.05, 0.03, 0.04, 0.45))
		draw_arc(center, 58.0, 0.0, TAU, 28, Color(0.95, 0.82, 0.72, 0.85), 3.0, true)
		draw_circle(center + knob, 22.0, Color(0.95, 0.9, 0.84, 0.92))
