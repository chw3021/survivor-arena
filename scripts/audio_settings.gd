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
	var nav := UI.row(body)
	var pages: Array[Control] = []
	var tabs: Array[Button] = []
	var select := func(n: int):
		if layer.is_inside_tree():
			layer.get_tree().call_group("key_pickers","refresh")
		for i in pages.size():
			pages[i].visible = i == n
			UiTheme.style_button(tabs[i],i==n)
	for title in ["음량","효과음별 조절","조작 및 접근성"]:
		tabs.append(UI.button(nav,title,select.bind(tabs.size())))
		tabs.back().name = ["VolumeTab","MixerTab","ControlsTab"][tabs.size()-1]
		var page := UI.column(body,8)
		page.custom_minimum_size.y = 310
		pages.append(page)
	var sliders := {}
	var defaults := {"master":1.0,"bgm":0.72,"sfx":0.9}
	for key in defaults.keys()+Sfx.CHANNELS.keys():
		var group := Sfx.CHANNELS.has(key)
		var row := UI.row(pages[1 if group else 0])
		var caption: String = Sfx.CHANNELS[key][0] if group else {"master":"전체","bgm":"배경 음악","sfx":"효과음"}[key]
		UI.label(row,caption).custom_minimum_size.x = 122
		var slider := HSlider.new()
		sliders[key] = slider
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.value = roundf(100*(Sfx.mix[key] if group else Sfx.get("volume_"+key)))
		UiTheme.style_slider(slider)
		row.add_child(slider)
		var number := UI.label(row,"%d%%" % slider.value,16,UiTheme.C_ACCENT)
		number.custom_minimum_size.x = 48
		slider.value_changed.connect(func(value: float):
			number.text = "%d%%" % value
			if group:
				Sfx.mix[key] = value/100
			else:
				Sfx.set("volume_"+key,value/100)
			Sfx.apply_volumes()
		)
		if group:
			var demo := UI.button(row,"듣기",Sfx.preview.bind(key))
			demo.pressed.disconnect(Sfx.click)
	UI.label(pages[1],"각 항목은 전체 효과음 음량에 비례합니다.",15,UiTheme.C_MUTED)
	for key in ["duck","mute_unfocused"]:
		var toggle := CheckButton.new()
		toggle.text = "일시정지 중 음악 줄이기" if key=="duck" else "다른 창 사용 중 음소거"
		toggle.button_pressed = Loadout.options[key]
		UiTheme.style_toggle(toggle)
		UiTheme.apply_font(toggle,16)
		toggle.toggled.connect(func(on):
			Loadout.options[key] = on
			Sfx.apply_volumes())
		pages[0].add_child(toggle)
	UI.button(pages[0],"모든 음량 기본값 복원",func():
		for key in sliders:
			sliders[key].value = 100*defaults.get(key,1.0))
	select.call(0)
	var controls := pages[2]
	var options := UI.row(controls)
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
		for key in Loadout.KEYS:
			Loadout.add_pad(key)
		Loadout.bindings.clear()
		if layer.is_inside_tree():
			layer.get_tree().call_group("key_pickers","refresh")
	)
	var grid := GridContainer.new()
	grid.columns = 4
	controls.add_child(grid)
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
	UI.label(controls,"좌클릭  무기 1     /     우클릭  무기 2     /     일시정지 화면에서 슬롯 순서 변경",15,UiTheme.C_ACCENT,true)
	for key in ["shake_power","number_scale"]:
		var row := UI.row(controls)
		UI.label(row,"흔들림 강도" if key=="shake_power" else "피해 숫자 크기").custom_minimum_size.x = 150
		var scale := HSlider.new()
		UiTheme.style_slider(scale)
		scale.min_value = 0 if key=="shake_power" else 1
		scale.max_value = 1 if key=="shake_power" else 1.8
		scale.step = 0.1
		scale.value = Loadout.options[key]
		scale.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(scale)
		var number := UI.label(row,"%d%%" % roundi(scale.value*100))
		number.custom_minimum_size.x = 52
		scale.value_changed.connect(func(v):
			Loadout.options[key] = v
			number.text = "%d%%" % roundi(v*100))
	var note := Label.new()
	note.text = "Neo둥근모  ·  원본 김중태 한글문화원\n변환 및 추가 디자인 Dalgona  ·  SIL Open Font License 1.1"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(note, 14, UiTheme.C_MUTED)
	controls.add_child(note)
	var close := Button.new()
	close.text = "닫기"
	close.custom_minimum_size.y = 44
	UiTheme.style_cta_button(close)
	close.pressed.connect(func() -> void:
		layer.hide()
		Loadout.save_settings()
	)
	body.add_child(close)
