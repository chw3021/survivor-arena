extends RefCounted

## 메인 메뉴와 일시정지 화면에서 같은 설정을 사용한다.
static func build(layer: ColorRect) -> void:
	layer.color = UiTheme.C_DIM
	var panel := UiTheme.modal(layer, 548)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 18)
	panel.add_child(body)
	var title := Label.new()
	title.text = "소리 설정"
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
