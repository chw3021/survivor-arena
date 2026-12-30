extends VBoxContainer

## The web guide reads the same descriptions. Live game constants supply HP and schedules.
const UI := preload("res://scripts/ledger_ui.gd")
const Art := preload("res://scripts/sun_art.gd")
const Battle := preload("res://scripts/sun_battle.gd")
const Pace := preload("res://scripts/battle_pace.gd")
const Enemy := preload("res://scripts/enemy.gd")
const TABS := ["신도와 소환물", "보스 패턴", "진형과 사건", "심연 1~10", "전투 규칙"]
const HEIGHT := 423
var data: Dictionary = Art.monster_data
var tabs: HBoxContainer
var index_scroll: ScrollContainer
var index_list: VBoxContainer
var details: VBoxContainer
var scroll: ScrollContainer
var current_block := 0


func _ready() -> void:
	name = "MonsterGuide"
	add_theme_constant_override("separation", 13)
	tabs = UI.row(self)
	for i in TABS.size():
		var button := UI.button(tabs, TABS[i], _open_tab.bind(i))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var split := UI.row(self)
	split.add_theme_constant_override("separation", 19)
	index_scroll = ScrollContainer.new()
	index_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	index_scroll.custom_minimum_size = Vector2(215, HEIGHT)
	split.add_child(index_scroll)
	index_list = UI.column(index_scroll, 4)
	index_list.custom_minimum_size.x = 193
	index_list.size_flags_horizontal = Control.SIZE_FILL
	scroll = ScrollContainer.new()
	scroll.follow_focus = true
	scroll.custom_minimum_size.y = HEIGHT
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	split.add_child(scroll)
	details = UI.column(scroll, 12)
	_open_tab(0)


func _clear(parent: Control) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func _select(parent: Control, index: int) -> void:
	for i in parent.get_child_count():
		var button: Button = parent.get_child(i)
		var kind := "active" if i == index else "normal"
		button.add_theme_stylebox_override("normal", UiTheme.button_style(kind))
		button.add_theme_color_override("font_color", UiTheme.button_label_color(kind))


func _open_tab(index: int) -> void:
	_select(tabs, index)
	_clear(index_list)
	_clear(details)
	scroll.scroll_vertical = 0
	index_scroll.visible = index < 2
	index_scroll.scroll_vertical = 0
	match index:
		0, 1:
			var entries: Array = data.units if index == 0 else data.bosses
			for i in entries.size():
				var entry: Dictionary = entries[i]
				var button := UI.button(index_list, entry.name, _show_entry.bind(index, i))
				button.icon = Art.monster(entry.id if index == 0 else "boss_%d" % (i+1))
				button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				button.alignment = HORIZONTAL_ALIGNMENT_LEFT
				button.add_theme_constant_override("icon_max_width", 27)
				button.add_theme_constant_override("h_separation", 9)
			_show_entry(index, 0)
		2:
			for event in data.events:
				_card(event[0], event[1])
			for form in data.formations:
				_card(form[0] + "  ·  " + form[1], form[2])
		3:
			_paragraph("심연은 이전 단계의 규칙이 모두 이어져. 단계별로 새로 생기는 위험을 확인해.", UiTheme.C_ACCENT)
			for i in data.abyss.size():
				var rule: Array = data.abyss[i]
				_card("심연 %d  ·  %s" % [i + 1, rule[0]], rule[1])
		4:
			for rule in data.rules:
				_card(rule[0], rule[1])


func _paragraph(text: String, color := UiTheme.C_TEXT) -> void:
	UI.label(details, text, 17, color, true)


func _card(title: String, body: String) -> void:
	var panel := PanelContainer.new()
	UiTheme.apply_slot(panel)
	details.add_child(panel)
	var column := UI.column(panel, 6)
	UI.label(column, title, 18, UiTheme.C_ACCENT, true)
	UI.label(column, body, 17, UiTheme.C_TEXT, true)


func _show_entry(tab: int, index: int) -> void:
	_select(index_list, index)
	_clear(details)
	scroll.scroll_vertical = 0
	if tab == 1:
		_show_boss(index)
		return
	var unit: Dictionary = data.units[index]
	UI.label(details, unit.name + "   /   " + unit.role, 20, UiTheme.C_ACCENT, true)
	var row := UI.row(details)
	UI.label(row, "등장 시각", 16, UiTheme.C_MUTED)
	var slider := HSlider.new()
	slider.max_value = Pace.HEALTH.size() - 1
	slider.step = 1
	slider.value = current_block
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size.y = 34
	row.add_child(slider)
	var clock := UI.label(row, "", 18, UiTheme.C_ACCENT)
	clock.custom_minimum_size.x = 130
	var stats := UI.label(details, "", 17, UiTheme.C_TEXT, true)
	slider.value_changed.connect(_update_stats.bind(unit, clock, stats))
	_update_stats(current_block, unit, clock, stats)
	_card("행동", unit.attack)
	_card("대처", unit.tip)
	_paragraph("일반 전투 기준이야. 등장할 때 체력과 속도가 정해져.", UiTheme.C_MUTED)


func _time(seconds: int) -> String:
	return "%02d:%02d" % [seconds / 60, seconds % 60]


func _update_stats(value: float, unit: Dictionary, clock: Label, stats: Label) -> void:
	current_block = int(value)
	var t := current_block * Pace.SECONDS
	clock.text = _time(t) + " 기준"
	if unit.has("fixed"):
		stats.text = "체력 %d  ·  속도 %d  ·  접촉 피해 초당 %d" % [unit.fixed.hp, unit.fixed.speed, unit.fixed.contact]
		return
	var profile: Dictionary = Enemy.profiles[unit.get("profile", unit.id)]
	var hp: float = 30.0 * profile.hp * Pace.HEALTH[current_block] * unit.get("hpMul", 1.0)
	var progress: float = t * Game.LONG_RUN_SEC / Game.BOSS_TIME_SEC
	var d := (1.0 + progress / 160.0) * (0.55 if WorldWrap.pressure_at(progress) < 0.7 else 1.0)
	var speed: float = profile.speed + profile.speed_growth * d
	var movement := "고정 표적" if unit.id == "altar" else "속도 %.1f" % speed
	movement += "  ·  접촉 피해 없음" if unit.id in ["altar","kamikaze"] else "  ·  접촉 피해 초당 96"
	stats.text = "체력 %.2f  ·  %s" % [roundf(hp * 100.0 + 0.00000001) / 100.0, movement]
	if unit.id == "bomber":
		stats.text += "\n폭격 피해 %.2f  ·  반경 %.1f  ·  재사용 %.2f초" % [14.0 + 3.5 * d, 50 + 2 * d, maxf(2.4, 3.8 - 0.08 * d)]


func _show_boss(index: int) -> void:
	var boss: Dictionary = data.bosses[index]
	var schedule: Array[String] = []
	if index == Battle.NAMES.size() - 1:
		schedule.append("최종전  ·  체력 %d" % Pace.FINAL_HP)
	else:
		for i in Pace.MID_HP.size():
			if i % (Battle.NAMES.size() - 1) == index:
				schedule.append("%d분 체력 %d" % [i + 1, Pace.MID_HP[i]])
		if index == 4:
			schedule.append("심연 10 최종전 체력 %d" % Pace.GUARDIAN_HP)
	UI.label(details, Battle.NAMES[index] + "   /   " + "    ".join(schedule), 20, UiTheme.C_ACCENT, true)
	var order: Array[String] = []
	var unique: Array[String] = []
	for id in Battle.MOVES[index]:
		order.append(data.moves[id].name)
		if id not in unique:
			unique.append(id)
	_paragraph(" → ".join(order))
	_paragraph(boss.tip, UiTheme.C_ACCENT)
	if index == 5:
		for phase in data.phases:
			_card(phase[0], phase[1])
	unique.append("mark")
	for id in unique:
		var move: Dictionary = data.moves[id]
		_card(move.name + "  ·  " + move.power, move.text)
	for i in [7, 1]:
		_card(data.rules[i][0], data.rules[i][1])
