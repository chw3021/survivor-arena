extends RefCounted

const UI = preload("res://scripts/ledger_ui.gd")

class KeyPicker extends Button:
	var action: String
	var listening := false
	func refresh() -> void:
		text = Loadout.KEYS[action]+"   /   "+Loadout.key_name(action)
		listening = false

	func _pressed() -> void:
		get_tree().call_group("key_pickers","refresh")
		listening = true
		text = "키 입력  ·  Esc 취소"

	func _input(event: InputEvent) -> void:
		if not is_visible_in_tree() or not listening or not event is InputEventKey or not event.pressed or event.echo:
			return
		get_viewport().set_input_as_handled()
		var code: int = event.physical_keycode if event.physical_keycode else event.keycode
		if code == KEY_ESCAPE:
			refresh()
			return
		if code in [KEY_1,KEY_2,KEY_3,KEY_F9,KEY_ENTER,KEY_SHIFT,KEY_CTRL,KEY_ALT,KEY_META] or event.ctrl_pressed or event.alt_pressed:
			text = "예약 키 · 다시 입력"
			return
		for key in Loadout.KEYS:
			if key != action and InputMap.action_get_events(key)[0].physical_keycode == code:
				text = "중복 키 · 다시 입력"
				return
		Loadout.bind_key(action,code)
		refresh()


## 메인 메뉴와 일시정지 화면에서 같은 설정을 사용한다.
static func build(layer: ColorRect) -> void:
	layer.color = UiTheme.C_DIM
	var panel := UiTheme.modal(layer, 792)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	panel.add_child(body)
	var title := Label.new()
	title.text = "환경 설정"
	UiTheme.apply_font(title, 26, UiTheme.C_TEXT, "semibold")
	body.add_child(title)
	for key in ["master", "bgm", "sfx"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		body.add_child(row)
		var label := Label.new()
		label.text = {"master": "전체", "bgm": "배경 음악", "sfx": "효과음"}[key]
		label.custom_minimum_size.x = 88
		UiTheme.apply_font(label, 17, UiTheme.C_TEXT)
		row.add_child(label)
		var slider := HSlider.new()
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value = roundf(Sfx.get("volume_" + key) * 100.0)
		UiTheme.style_slider(slider)
		row.add_child(slider)
		var number := Label.new()
		number.custom_minimum_size.x = 52
		number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		number.text = "%d%%" % slider.value
		UiTheme.apply_font(number, 17, UiTheme.C_ACCENT)
		row.add_child(number)
		slider.value_changed.connect(func(value: float) -> void:
			number.text = "%d%%" % value
			Sfx.set("volume_" + key, value / 100.0)
			Sfx.apply_volumes()
			Sfx.ensure_web_unlocked()
		)
	var options := UI.row(body)
	var amounts := ["숨김","치명타만","전체"]
	var nums := Button.new()
	nums.text = "피해 숫자  ·  "+amounts[Loadout.numbers]
	UiTheme.style_button(nums)
	options.add_child(nums)
	nums.pressed.connect(func():
		Loadout.numbers = (Loadout.numbers+1)%3
		nums.text = "피해 숫자  ·  "+amounts[Loadout.numbers]
	)
	var shake := CheckBox.new()
	UiTheme.style_toggle(shake)
	shake.text = "화면 흔들림"
	shake.button_pressed = Loadout.shake
	shake.toggled.connect(func(on): Loadout.shake = on)
	UiTheme.apply_font(shake,16,UiTheme.C_TEXT)
	options.add_child(shake)
	UI.button(options,"기본 키 복원",func():
		InputMap.load_from_project_settings()
		Loadout.bindings.clear()
		layer.get_tree().call_group("key_pickers","refresh")
	)
	var grid := GridContainer.new()
	grid.columns = 4
	body.add_child(grid)
	for key in Loadout.KEYS:
		var picker := KeyPicker.new()
		picker.action = key
		picker.add_to_group("key_pickers")
		picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		picker.custom_minimum_size.y = 42
		picker.focus_mode = Control.FOCUS_NONE
		UiTheme.style_button(picker)
		UiTheme.apply_font(picker,14,UiTheme.C_TEXT)
		grid.add_child(picker)
		picker.refresh()
		layer.visibility_changed.connect(picker.refresh)
	var note := Label.new()
	note.text = "Neo둥근모  ·  원본 김중태 한글문화원\n변환 및 추가 디자인 Dalgona  ·  SIL Open Font License 1.1"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(note, 14, UiTheme.C_MUTED)
	body.add_child(note)
	var close := Button.new()
	close.text = "닫기"
	close.custom_minimum_size.y = 44
	UiTheme.style_cta_button(close)
	close.pressed.connect(func() -> void:
		layer.hide()
		Loadout.save_settings()
	)
	body.add_child(close)
