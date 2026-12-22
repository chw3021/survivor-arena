extends Control

## 사막 메인 메뉴와 모드 선택.
## 무기는 인게임 1레벨에서 선택.

const ICON_DIR := "res://assets/icons/"

var _detail_id: String = ""
var _selection: ColorRect
var _menu_row: HBoxContainer
var _menu_title: Label
var _hero: Control
var _codex_overlay: ColorRect
var _stage_btns: Dictionary = {}

@onready var bg: TextureRect = $Root/Bg
@onready var bg_dim: ColorRect = $Root/BgDim
@onready var legacy_layout: Control = $Root/Layout
@onready var play_page: Control = $Root/Layout/MainPane/PlayPage
@onready var equip_page: Control = $Root/Layout/MainPane/EquipPage
@onready var codex_page: Control = $Root/Layout/MainPane/CodexPage
@onready var settings_modal: ColorRect = $Root/SettingsModal
@onready var detail_modal: ColorRect = $Root/DetailModal


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.running = false
	Loadout.trial = ""
	if not UiTheme.theme_changed.is_connected(_on_theme_changed):
		UiTheme.theme_changed.connect(_on_theme_changed)
	if legacy_layout:
		legacy_layout.visible = false
	_rebuild_ui()
	settings_modal.visibility_changed.connect(_sync_landing)
	settings_modal.visible = false
	detail_modal.visible = false
	Sfx.ensure_web_unlocked()
	Sfx.play_bgm(Sfx.lobby_bgm_for_theme(UiTheme.theme_id), false)


func _on_theme_changed(id: String) -> void:
	var settings_open := settings_modal.visible
	_rebuild_ui()
	if settings_open:
		_build_settings_modal()
		settings_modal.visible = true


func _rebuild_ui() -> void:
	_setup_background()
	_build_hero()
	_build_codex_overlay()
	if equip_page:
		equip_page.visible = false


func _setup_background() -> void:
	bg.texture = preload("res://assets/dawn.png")
	bg_dim.color = Color.TRANSPARENT


func _menu_button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = caption
	button.custom_minimum_size = Vector2(132, 52)
	UiTheme.apply_font(button, 24, Color("fff5dc"), "semibold")
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color.TRANSPARENT
		if state != "normal":
			style.border_width_bottom = 2
			style.border_color = Color("ffd389")
		button.add_theme_stylebox_override(state, style)
	button.add_theme_color_override("font_hover_color", Color("ffda90"))
	button.add_theme_color_override("font_focus_color", Color("ffda90"))
	button.pressed.connect(action)
	return button


func _build_hero() -> void:
	if _hero != null and is_instance_valid(_hero):
		_hero.queue_free()
	_hero = Control.new()
	_hero.name = "Hero"
	_hero.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hero.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero.clip_contents = true
	$Root.add_child(_hero)
	# keep modals above hero
	if settings_modal.get_parent() == $Root:
		$Root.move_child(settings_modal, -1)
	if detail_modal.get_parent() == $Root:
		$Root.move_child(detail_modal, -1)

	var shade := TextureRect.new()
	var texture := GradientTexture2D.new()
	texture.gradient = Gradient.new()
	texture.gradient.colors = PackedColorArray([Color("39130e00"), Color("260d0ae8")])
	texture.fill_from = Vector2.ZERO
	texture.fill_to = Vector2.DOWN
	shade.texture = texture
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.anchor_top = 0.73
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hero.add_child(shade)

	var title := Label.new()
	title.text = "SURVIVOR ARENA"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	title.anchor_top = 0.38
	title.anchor_bottom = 0.60
	var lettering := FontVariation.new()
	lettering.base_font = preload("res://fonts/BlackHanSans-Regular.ttf")
	lettering.spacing_glyph = 14
	title.add_theme_font_override("font", lettering)
	title.add_theme_font_size_override("font_size", 78)
	title.add_theme_color_override("font_color", Color("fffdf0"))
	title.add_theme_color_override("font_shadow_color", Color("9a390865"))
	title.add_theme_constant_override("shadow_outline_size", 6)
	title.add_theme_constant_override("shadow_offset_y", 4)
	_menu_title = title
	_hero.add_child(title)
	var emblem := Polygon2D.new()
	emblem.color = Color("fff5dc")
	emblem.polygon = PackedVector2Array([Vector2(-172, 0), Vector2(-8, -1), Vector2(0, -8), Vector2(8, -1), Vector2(172, 0), Vector2(8, 1), Vector2(0, 8), Vector2(-8, 1)])
	title.add_child(emblem)
	emblem.position = title.size * 0.5 + Vector2.DOWN * 52
	title.resized.connect(func() -> void: emblem.position = title.size * 0.5 + Vector2.DOWN * 52)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.anchor_top = 0.78
	_hero.add_child(center)
	_menu_row = HBoxContainer.new()
	_menu_row.add_theme_constant_override("separation", 24)
	center.add_child(_menu_row)
	_menu_row.add_child(_menu_button("일반 전투", _open_selection.bind("normal")))
	_menu_row.add_child(_menu_button("승천", _open_selection.bind("rise")))
	_menu_row.add_child(_menu_button("챌린지", _open_selection.bind("challenge")))
	_menu_row.add_child(_menu_button("무기고 " + Loadout.weapon_progress(), _open_selection.bind("armory")))
	_menu_row.add_child(_menu_button("이단 도감", _open_codex))
	_menu_row.add_child(_menu_button("설정", _open_settings))
	_selection = ColorRect.new()
	_selection.color = UiTheme.C_DIM
	_selection.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_selection.visible = false
	_hero.add_child(_selection)


func _sync_landing() -> void:
	if not is_inside_tree() or not is_instance_valid(_codex_overlay):
		return
	var show_menu := not (_selection.visible or _codex_overlay.visible or settings_modal.visible)
	_menu_row.visible = show_menu
	_menu_title.visible = show_menu


func _open_selection(mode: String) -> void:
	for child in _selection.get_children():
		child.queue_free()
	_selection.show()
	_sync_landing()
	var panel := UiTheme.modal(_selection, 984 if mode == "armory" else 776)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 20)
	panel.add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	var title := _section_title({"normal": "일반 전투", "rise": "승천", "challenge": "챌린지", "armory": "무기고"}[mode], 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	var back := _make_btn("돌아가기", Vector2(112, 40))
	back.pressed.connect(_close_selection)
	header.add_child(back)
	if mode == "armory":
		_build_armory(stack)
		return
	if mode == "normal":
		_build_normal_options(stack)
		return
	var rise := mode == "rise"
	var goal := "30분 후 보스를 처치해 다음 단계를 여세요. 페널티는 누적됩니다." if rise else "5분간 생존한 뒤 보스를 처치하세요."
	stack.add_child(_muted_label("타원형 성소  ·  " + goal, 17))
	for id in (Loadout.ASCENSIONS if rise else Loadout.CHALLENGES):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		var item := PanelContainer.new()
		UiTheme.apply_slot(item)
		stack.add_child(item)
		item.add_child(row)
		var icon := TextureRect.new()
		icon.texture = _icon_for(Loadout.TRIALS[id].weapon)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(78, 54)
		row.add_child(icon)
		var info := VBoxContainer.new()
		info.alignment = BoxContainer.ALIGNMENT_CENTER
		info.add_theme_constant_override("separation", 8)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var done: bool = id in Loadout.completed
		var reward := "해금 완료" if done else "클리어 보상"
		info.add_child(_section_title("%s    /    %s   %s" % [Loadout.TRIALS[id].title, reward, Loadout.reward_name(id)], 20))
		info.add_child(_muted_label(Loadout.trial_rules(id), 16))
		var available := Loadout.can_enter(id)
		var start := _make_btn(("재도전" if done else "도전") if available else "잠김", Vector2(120, 54))
		if available:
			UiTheme.style_cta_button(start)
		start.disabled = not available
		start.pressed.connect(_start_run.bind(id))
		row.add_child(start)


func _build_armory(stack: VBoxContainer) -> void:
	var summary := HBoxContainer.new()
	stack.add_child(summary)
	var count := _section_title("사용 가능  " + Loadout.weapon_progress(), 20)
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.add_theme_color_override("font_color", Color("ffd38a"))
	summary.add_child(count)
	summary.add_child(_section_title("낡은 권총은 시작 전용입니다. 첫 무기는 전투에서 선택하세요.", 16))

	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	stack.add_child(grid)
	# 해금 여부와 관계없이 기본 무기, 승천, 챌린지 순으로 자리를 유지한다.
	var base_weapons := WeaponCatalog.pickable_ids()
	var trials := Loadout.ASCENSIONS + Loadout.CHALLENGES
	for id in trials:
		base_weapons.erase(Loadout.TRIALS[id].weapon)
	for wid in base_weapons:
		grid.add_child(_armory_card(wid, "", false))
	for id in trials:
		var trial: Dictionary = Loadout.TRIALS[id]
		grid.add_child(_armory_card(trial.weapon, trial.title, id not in Loadout.completed))


func _armory_card(wid: String, trial: String, locked: bool) -> PanelContainer:
	var weapon := WeaponCatalog.get_by_id(wid)
	var card := PanelContainer.new()
	card.name = wid
	card.custom_minimum_size = Vector2(296, 114)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = Color("281b1b") if locked else Color("543022")
	style.border_color = Color("70534a") if locked else Color("ba7950")
	style.set_border_width_all(1)
	style.set_content_margin_all(14)
	card.add_theme_stylebox_override("panel", style)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	card.add_child(row)
	var icon := TextureRect.new()
	icon.texture = _icon_for(wid)
	icon.custom_minimum_size = Vector2(80, 76)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if locked:
		icon.modulate = Color("bdb0ad")
	row.add_child(icon)

	var info := VBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 6)
	row.add_child(info)
	var state := "기본 지급" if trial.is_empty() else "해금 완료"
	if locked:
		state = "잠김"
	var badge := _section_title(state, 15)
	badge.add_theme_color_override("font_color", Color("e8b29f") if locked else Color("ffd384"))
	info.add_child(badge)
	info.add_child(_section_title(weapon.name, 21))
	var detail := "%s 클리어" % trial if locked else "%s  ·  장탄 %d발" % [WeaponCatalog.type_label(weapon.dmg_type), weapon.ammo]
	var description := _section_title(detail, 15)
	description.add_theme_color_override("font_color", Color("e2c5b3"))
	info.add_child(description)
	return card


func _close_selection() -> void:
	_selection.hide()
	_sync_landing()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed("ui_cancel"):
		return
	if settings_modal.visible:
		settings_modal.hide()
		Loadout.save_settings()
	elif _codex_overlay.visible:
		_codex_overlay.hide()
	elif _selection.visible:
		_close_selection()
	else:
		return
	get_viewport().set_input_as_handled()


func _build_normal_options(stack: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	stack.add_child(grid)
	_stage_btns.clear()
	for id in Loadout.STAGE_ORDER:
		var button := _make_btn(Loadout.STAGE_NAMES[id], Vector2(214, 48))
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_set_stage.bind(id))
		grid.add_child(button)
		_stage_btns[id] = button
	_set_stage(Loadout.stage)
	stack.add_child(_build_test_panel())
	var cta := _make_btn("전투 시작", Vector2(240, 54))
	UiTheme.style_cta_button(cta)
	cta.pressed.connect(_start_run)
	stack.add_child(cta)


func _build_test_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var head := Label.new()
	head.text = "전장 설정"
	UiTheme.apply_font(head, 18, UiTheme.C_ACCENT, "semibold")
	box.add_child(head)
	box.add_child(_test_slider("맵 크기", 0.7, 1.6, 0.05, Loadout.map_scale, Loadout.set_map_scale))
	var structures := CheckBox.new()
	structures.text = "필드 구조물"
	structures.button_pressed = Loadout.indoor_structures
	UiTheme.apply_font(structures, 16, UiTheme.C_TEXT)
	structures.toggled.connect(Loadout.set_indoor_structures)
	box.add_child(structures)
	return box


func _test_slider(caption: String, min_v: float, max_v: float, step: float, value: float, apply: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_l := Label.new()
	name_l.text = caption
	name_l.custom_minimum_size = Vector2(88, 0)
	UiTheme.apply_font(name_l, 16, UiTheme.C_TEXT)
	row.add_child(name_l)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.style_slider(slider)
	row.add_child(slider)
	var num := Label.new()
	num.custom_minimum_size = Vector2(52, 0)
	num.text = "%d%%" % int(round(value * 100.0))
	UiTheme.apply_font(num, 14, Color(0.98, 0.9, 0.55), "semibold")
	row.add_child(num)
	slider.value_changed.connect(func(v: float) -> void:
		apply.call(v)
		num.text = "%d%%" % int(round(v * 100.0))
	)
	return row


func _set_stage(id: String) -> void:
	if not Loadout.STAGE_NAMES.has(id):
		return
	if Loadout.stage != id:
		Loadout.set_stage(id)
	for key in _stage_btns.keys():
		var b: Button = _stage_btns[key]
		UiTheme.style_button(b, str(key) == id)


func _open_codex() -> void:
	if _codex_overlay != null:
		_codex_overlay.visible = true
		Sfx.ensure_web_unlocked()


func _build_codex_overlay() -> void:
	if _codex_overlay != null and is_instance_valid(_codex_overlay):
		_codex_overlay.queue_free()
	_codex_overlay = ColorRect.new()
	_codex_overlay.visible = false
	_codex_overlay.z_index = 20
	_codex_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_codex_overlay.color = UiTheme.C_DIM
	$Root.add_child(_codex_overlay)
	_codex_overlay.visibility_changed.connect(_sync_landing)
	var panel := UiTheme.modal(_codex_overlay, 816)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	panel.add_child(outer)

	var head := HBoxContainer.new()
	outer.add_child(head)
	var title := Label.new()
	title.text = "이단 도감"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_font(title, 24, UiTheme.C_TEXT, "semibold")
	head.add_child(title)
	var close := _make_btn("닫기", Vector2(100, 40))
	close.pressed.connect(func() -> void: _codex_overlay.visible = false)
	head.add_child(close)

	outer.add_child(_muted_label("엘리트와 보스는 약점 속성에 1.75배, 다른 속성에 0.65배의 피해를 받습니다.\n일반 속성 공격과 일반 몬스터가 받는 피해는 항상 1배입니다.", 16))
	_fill_codex_body(outer)


## PanelContainer 위에 코너 장식을 올리려면 Control 셸이 필요하다.
func _mount_skinned_panel(parent: Control, full_rect: bool = true, min_size: Vector2 = Vector2.ZERO) -> PanelContainer:
	var shell := Control.new()
	if full_rect:
		shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	else:
		shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if min_size != Vector2.ZERO:
		shell.custom_minimum_size = min_size
	parent.add_child(shell)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if min_size != Vector2.ZERO:
		panel.custom_minimum_size = min_size
	UiTheme.apply_panel(panel)
	shell.add_child(panel)
	UiTheme.decorate_panel(shell)
	return panel


func _make_btn(text: String, min_size: Vector2 = Vector2(120, 42)) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	UiTheme.style_button(b, false)
	return b


func _section_title(text: String, size: int = 26) -> Label:
	var head := Label.new()
	head.text = text
	UiTheme.apply_font(head, size, UiTheme.C_TEXT, "semibold")
	return head


func _muted_label(text: String, size: int = 15) -> Label:
	var lab := Label.new()
	lab.text = text
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(lab, size, UiTheme.C_MUTED, "medium")
	return lab


func _build_play_page() -> void:
	for c in play_page.get_children():
		c.queue_free()
	var panel := _mount_skinned_panel(play_page, true)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)
	v.add_child(_section_title("성소 선택"))
	v.add_child(_muted_label("사이비 광신도들이 납치한 고양이를 구출하러 성소를 떠납니다.\n무기는 전투 시작 후 첫 성흔에서 고릅니다. 낡은 권총으로 시작합니다."))

	for id in Loadout.STAGE_ORDER:
		var card := PanelContainer.new()
		UiTheme.apply_slot(card, false)
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 14)
		card.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var name_l := Label.new()
		name_l.text = str(Loadout.STAGE_NAMES[id])
		UiTheme.apply_font(name_l, 20, UiTheme.C_TEXT, "medium")
		info.add_child(name_l)
		var go := _make_btn("돌입", Vector2(120, 44))
		UiTheme.style_cta_button(go)
		var captured: String = id
		go.pressed.connect(func() -> void:
			_set_stage(captured)
			_start_run()
		)
		row.add_child(go)
		v.add_child(card)

	var tip := Label.new()
	tip.name = "LoadoutTip"
	UiTheme.apply_font(tip, 15, UiTheme.readable_color(Color(0.85, 0.92, 0.55)), "medium")
	v.add_child(tip)
	_refresh_play_tip()


func _start_run(id: String = "") -> void:
	if not id.is_empty() and not Loadout.can_enter(id):
		return
	Loadout.trial = id
	Sfx.ensure_web_unlocked()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func _build_equip_page() -> void:
	for c in equip_page.get_children():
		c.queue_free()
	var root := VBoxContainer.new()
	root.name = "RootVBox"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 12)
	equip_page.add_child(root)

	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 12)
	slots.name = "Slots"
	root.add_child(slots)

	var list_shell := Control.new()
	list_shell.name = "ListShell"
	list_shell.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_shell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_child(list_shell)
	var list_panel := PanelContainer.new()
	list_panel.name = "ListPanel"
	list_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	UiTheme.apply_panel(list_panel)
	list_shell.add_child(list_panel)
	UiTheme.decorate_panel(list_shell)
	var outer := VBoxContainer.new()
	outer.name = "Outer"
	outer.add_theme_constant_override("separation", 10)
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list_panel.add_child(outer)
	outer.add_child(_section_title("보유 무기 인벤토리", 20))
	outer.add_child(_muted_label("칸을 클릭하면 상세 / 장착", 13))
	var scroll := ScrollContainer.new()
	scroll.name = "Scroll"
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var grid := GridContainer.new()
	grid.name = "WeaponGrid"
	grid.columns = 4
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	grid.add_theme_constant_override("h_separation", 12)
	grid.add_theme_constant_override("v_separation", 12)
	scroll.add_child(grid)


func _fill_codex_body(v: VBoxContainer) -> void:
	var entries := [
		[DamageTypes.Armor.LIGHT, DamageTypes.Type.EXPLOSION, "화염방사기, 유탄발사기", "얇은 예복을 입고 빠르게 접근합니다."],
		[DamageTypes.Armor.HEAVY, DamageTypes.Type.PIERCE, "관통 권총, 자동화기, 샷건, 저격총", "두꺼운 갑주를 입고 이동하며 체력이 높습니다."],
		[DamageTypes.Armor.SPECIAL, DamageTypes.Type.ELECTRIC, "레이저 소총, EMP발사기", "이능 방호막은 EMP 공격에 2배의 피해를 받습니다."],
	]
	for entry in entries:
		var panel := PanelContainer.new()
		UiTheme.apply_slot(panel)
		v.add_child(panel)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 18)
		panel.add_child(row)
		var badge := _section_title("%s 약점" % DamageTypes.TYPE_NAMES[entry[1]], 18)
		badge.custom_minimum_size.x = 126
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		badge.add_theme_color_override("font_color", DamageTypes.TYPE_COLORS[entry[1]].lightened(0.24))
		row.add_child(badge)
		var info := VBoxContainer.new()
		info.add_theme_constant_override("separation", 6)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		info.add_child(_section_title(DamageTypes.ARMOR_NAMES[entry[0]], 20))
		info.add_child(_muted_label(entry[3], 16))
		var tip := _section_title("추천 무기    " + str(entry[2]), 15)
		tip.add_theme_color_override("font_color", UiTheme.C_ACCENT)
		info.add_child(tip)


func _refresh_equip_page() -> void:
	var root := equip_page.get_node_or_null("RootVBox")
	if root == null:
		_build_equip_page()
		root = equip_page.get_node("RootVBox")
	var slots: HBoxContainer = root.get_node("Slots")
	while slots.get_child_count() > 0:
		var sc := slots.get_child(0)
		slots.remove_child(sc)
		sc.free()
	slots.add_child(_slot_card("주무기", Loadout.primary_id, "primary"))
	slots.add_child(_slot_card("보조무기", Loadout.secondary_id, "secondary"))

	var grid: GridContainer = root.get_node("ListShell/ListPanel/Outer/Scroll/WeaponGrid")
	while grid.get_child_count() > 0:
		var ch := grid.get_child(0)
		grid.remove_child(ch)
		ch.free()
	for w in WeaponCatalog.WEAPONS:
		grid.add_child(_inventory_cell(w))


func _icon_for(weapon_id: String) -> Texture2D:
	var candidates := [
		ICON_DIR + "held/" + weapon_id + ".png",
		ICON_DIR + weapon_id + ".png",
		ICON_DIR + weapon_id + ".svg",
	]
	for path in candidates:
		if ResourceLoader.exists(path):
			return load(path)
	return null


func _inventory_cell(w: Dictionary) -> PanelContainer:
	var id := str(w["id"])
	var selected := id == Loadout.primary_id or id == Loadout.secondary_id
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(120, 148)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_slot(panel, selected)
	panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_child(v)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(72, 72)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _icon_for(id)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(icon)

	var name_l := Label.new()
	name_l.text = str(w["name"])
	name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(name_l, 15, UiTheme.C_TEXT, "semibold")
	name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(name_l)

	var meta := Label.new()
	meta.text = WeaponCatalog.type_label(int(w["dmg_type"]))
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(meta, 14, UiTheme.type_color(int(w["dmg_type"])), "medium")
	meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(meta)

	if id == Loadout.primary_id:
		var badge := Label.new()
		badge.text = "주무기"
		badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_font(badge, 11, UiTheme.readable_color(UiTheme.C_ACCENT), "medium")
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(badge)
	elif id == Loadout.secondary_id:
		var badge2 := Label.new()
		badge2.text = "보조"
		badge2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_font(badge2, 11, UiTheme.readable_color(Color(0.95, 0.85, 0.55)), "medium")
		badge2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(badge2)

	panel.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			_open_detail(id)
	)
	return panel


func _slot_card(title: String, weapon_id: String, _slot_key: String) -> PanelContainer:
	var panel := PanelContainer.new()
	UiTheme.apply_panel(panel)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	panel.add_child(h)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(64, 64)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _icon_for(weapon_id)
	h.add_child(icon)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	var t := Label.new()
	t.text = title
	UiTheme.apply_font(t, 13, UiTheme.C_MUTED, "regular")
	v.add_child(t)
	var w := WeaponCatalog.get_by_id(weapon_id)
	var name_l := Label.new()
	name_l.text = str(w.get("name", "없음"))
	UiTheme.apply_font(name_l, 20, UiTheme.C_TEXT, "semibold")
	v.add_child(name_l)
	var meta := Label.new()
	meta.text = "%s / 피해 %.0f / 탄창 %d" % [
		WeaponCatalog.type_label(int(w.get("dmg_type", 0))),
		float(w.get("damage", 0.0)),
		int(w.get("ammo", 0)),
	]
	UiTheme.apply_font(meta, 13, UiTheme.readable_color(Color(0.55, 0.48, 0.28)), "regular")
	v.add_child(meta)
	var open := _make_btn("상세", Vector2(90, 36))
	open.pressed.connect(_open_detail.bind(weapon_id))
	h.add_child(open)
	return panel


func _refresh_play_tip() -> void:
	pass


func _build_settings_modal() -> void:
	for c in settings_modal.get_children():
		c.queue_free()
	preload("res://scripts/audio_settings.gd").build(settings_modal)


func _open_settings() -> void:
	Sfx.ensure_web_unlocked()
	_build_settings_modal()
	settings_modal.visible = true


func _open_detail(id: String) -> void:
	_detail_id = id
	var w := WeaponCatalog.get_by_id(id)
	if w.is_empty():
		return
	for c in detail_modal.get_children():
		c.queue_free()
	detail_modal.color = Color(UiTheme.C_DIM.r, UiTheme.C_DIM.g, UiTheme.C_DIM.b, 0.82)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	detail_modal.add_child(center)
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 560
	UiTheme.apply_panel(panel)
	center.add_child(panel)
	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	panel.add_child(body)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(120, 120)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture = _icon_for(id)
	body.add_child(icon)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 8)
	body.add_child(col)

	var title := Label.new()
	title.text = str(w["name"])
	UiTheme.apply_font(title, 26, UiTheme.C_TEXT, "semibold")
	col.add_child(title)

	var type_l := Label.new()
	type_l.text = "속성: %s" % WeaponCatalog.type_label(int(w["dmg_type"]))
	UiTheme.apply_font(type_l, 16, UiTheme.type_color(int(w["dmg_type"])), "medium")
	col.add_child(type_l)

	var lines := [
		"설명: %s" % str(w.get("note", "")),
		"피해: %.1f" % float(w["damage"]),
		"공격 간격: %.2fs" % float(w["cooldown"]),
		"사거리: %.0f" % float(w["range"]),
		"탄창: %d / 장전: %.2fs" % [int(w["ammo"]), float(w["reload"])],
		"종류: %s" % str(w["kind"]),
	]
	if int(w.get("pierce", 0)) > 0:
		lines.append("관통: %d" % int(w["pierce"]))
	if int(w.get("pellets", 1)) > 1:
		lines.append("펠릿: %d" % int(w["pellets"]))
	for line in lines:
		var lab := Label.new()
		lab.text = line
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		UiTheme.apply_font(lab, 14, UiTheme.C_MUTED, "regular")
		col.add_child(lab)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var pbtn := _make_btn("주무기로", Vector2(120, 44))
	pbtn.pressed.connect(func() -> void:
		Loadout.set_primary(id)
		detail_modal.visible = false
		_refresh_equip_page()
		_refresh_play_tip()
	)
	row.add_child(pbtn)
	var sbtn := _make_btn("보조무기로", Vector2(130, 44))
	sbtn.pressed.connect(func() -> void:
		Loadout.set_secondary(id)
		detail_modal.visible = false
		_refresh_equip_page()
		_refresh_play_tip()
	)
	row.add_child(sbtn)
	var close := _make_btn("닫기", Vector2(100, 44))
	close.pressed.connect(func() -> void: detail_modal.visible = false)
	row.add_child(close)
	col.add_child(row)
	detail_modal.visible = true
