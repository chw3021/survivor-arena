extends Control

## 풀블리드 히어로 메인 메뉴. 사이비 성소 톤.
## 무기는 인게임 1레벨에서 선택.

const ICON_DIR := "res://assets/icons/"

var _detail_id: String = ""
var _stage_id: String = "open"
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
	if not UiTheme.theme_changed.is_connected(_on_theme_changed):
		UiTheme.theme_changed.connect(_on_theme_changed)
	if legacy_layout:
		legacy_layout.visible = false
	_rebuild_ui()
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
	Sfx.play_bgm(Sfx.lobby_bgm_for_theme(id), true)


func _rebuild_ui() -> void:
	_setup_background()
	_build_hero()
	_build_codex_overlay()
	if equip_page:
		equip_page.visible = false


func _setup_background() -> void:
	var path := UiTheme.bg_texture_path()
	if ResourceLoader.exists(path):
		bg.texture = load(path)
	else:
		bg.texture = null
		bg.modulate = Color(0.08, 0.1, 0.14)
	# darker cinematic veil for hero readability
	bg_dim.color = Color(0.04, 0.015, 0.02, 0.62)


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

	# Full-rect margins keep CTA/tip inside the safe area (no bottom clipping).
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_theme_constant_override("margin_left", 48)
	margin.add_theme_constant_override("margin_right", 48)
	margin.add_theme_constant_override("margin_top", 28)
	margin.add_theme_constant_override("margin_bottom", 36)
	_hero.add_child(margin)

	var root_v := VBoxContainer.new()
	root_v.mouse_filter = Control.MOUSE_FILTER_STOP
	root_v.add_theme_constant_override("separation", 18)
	margin.add_child(root_v)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root_v.add_child(top)

	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(top_spacer)

	var codex_btn := _make_btn("이단 도감", Vector2(140, 42))
	codex_btn.pressed.connect(_open_codex)
	top.add_child(codex_btn)
	var settings_btn := _make_btn("설정", Vector2(110, 42))
	settings_btn.pressed.connect(_open_settings)
	top.add_child(settings_btn)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_v.add_child(spacer)

	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	stack.custom_minimum_size = Vector2(520, 0)
	stack.add_theme_constant_override("separation", 14)
	root_v.add_child(stack)

	var title := Label.new()
	title.text = "SURVIVOR ARENA"
	UiTheme.apply_font(title, 40, Color(0.96, 0.9, 0.84), "semibold")
	stack.add_child(title)

	var slogan := Label.new()
	slogan.text = "성소를 깨고 고양이를 되찾아라"
	slogan.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(slogan, 18, Color(0.82, 0.68, 0.6), "medium")
	stack.add_child(slogan)

	var hint := Label.new()
	hint.text = "맵을 고르세요"
	UiTheme.apply_font(hint, 16, Color(0.82, 0.68, 0.6), "medium")
	stack.add_child(hint)

	var stage_box := VBoxContainer.new()
	stage_box.add_theme_constant_override("separation", 8)
	stack.add_child(stage_box)
	_stage_btns.clear()
	if Loadout.STAGE_NAMES.has(Loadout.stage):
		_stage_id = Loadout.stage
	var stage_ids := ["grid", "ew", "ns", "open"]
	for row_i in 2:
		var stage_row := HBoxContainer.new()
		stage_row.add_theme_constant_override("separation", 10)
		stage_box.add_child(stage_row)
		for col_i in 2:
			var id := str(stage_ids[row_i * 2 + col_i])
			var db := _make_btn(str(Loadout.STAGE_NAMES[id]), Vector2(200, 44))
			var captured := id
			db.pressed.connect(func() -> void: _set_stage(captured))
			stage_row.add_child(db)
			_stage_btns[captured] = db
	_set_stage(_stage_id)
	stack.add_child(_build_test_panel())

	var cta := _make_btn("의식 돌입", Vector2(240, 58))
	UiTheme.style_cta_button(cta)
	cta.pressed.connect(_start_run)
	stack.add_child(cta)


func _build_test_panel() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var head := Label.new()
	head.text = "테스트 조절"
	UiTheme.apply_font(head, 15, Color(0.9, 0.78, 0.68), "semibold")
	box.add_child(head)
	box.add_child(_test_slider("적 물량", 0.3, 2.5, 0.05, Loadout.spawn_mul, Loadout.set_spawn_mul))
	box.add_child(_test_slider("적 속도", 0.35, 1.6, 0.05, Loadout.enemy_speed_mul, Loadout.set_enemy_speed_mul))
	box.add_child(_test_slider("이동 속도", 0.4, 1.6, 0.05, Loadout.player_speed_mul, Loadout.set_player_speed_mul))
	box.add_child(_test_slider("체력", 0.5, 3.0, 0.05, Loadout.hp_mul, Loadout.set_hp_mul))
	box.add_child(_test_slider("맵 크기", 0.7, 1.6, 0.05, Loadout.map_scale, Loadout.set_map_scale))
	var structures := CheckBox.new()
	structures.text = "필드 구조물"
	structures.button_pressed = Loadout.indoor_structures
	UiTheme.apply_font(structures, 14, Color(0.9, 0.86, 0.8), "medium")
	structures.toggled.connect(Loadout.set_indoor_structures)
	box.add_child(structures)
	return box


func _test_slider(caption: String, min_v: float, max_v: float, step: float, value: float, apply: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name_l := Label.new()
	name_l.text = caption
	name_l.custom_minimum_size = Vector2(88, 0)
	UiTheme.apply_font(name_l, 14, Color(0.9, 0.86, 0.8), "medium")
	row.add_child(name_l)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = step
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(180, 22)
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
	_stage_id = id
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
	_codex_overlay.color = Color(0.04, 0.02, 0.03, 0.9)
	_codex_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	$Root.add_child(_codex_overlay)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_codex_overlay.add_child(center)
	var panel := _mount_skinned_panel(center, false, Vector2(860, 560))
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

	# reuse existing codex builder into a temp host then move children
	var host := Control.new()
	host.visible = false
	add_child(host)
	# build into scroll directly
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 14)
	scroll.add_child(v)
	v.add_child(_muted_label(
		"사이비 광신도는 세 가지 유형으로 등장합니다.\n맞는 속성 무기로 공격하면 피해 x1.75, 안 맞으면 x0.65입니다.\n일반 속성은 항상 x1.0입니다."
	))
	_fill_codex_body(v)
	host.queue_free()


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

	for id in ["grid", "ew", "ns", "open"]:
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


func _start_run() -> void:
	Loadout.set_difficulty("normal")
	Loadout.set_stage(_stage_id)
	WorldWrap.configure(_stage_id)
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
	v.add_child(_section_title("이단 유형 / 상성 (엘리트·보스만)", 20))
	var note := Label.new()
	note.text = "일반 몬스터는 속성이 없습니다. 엘리트와 보스만 아래 상성이 적용됩니다."
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(note, 14, UiTheme.C_MUTED, "medium")
	v.add_child(note)
	var entries := [
		{
			"armor": DamageTypes.Armor.LIGHT,
			"title": "경무장 신도",
			"weak": "폭발",
			"desc": "얇은 예복. 화염방사기/유탄 같은 폭발 무기에 취약합니다. 빠르지만 내구가 낮습니다.",
			"tip": "추천: 화염방사기, 유탄발사기",
		},
		{
			"armor": DamageTypes.Armor.HEAVY,
			"title": "중장 집행자",
			"weak": "관통",
			"desc": "두꺼운 의식용 갑주. 관통 탄환이 아니면 피해가 잘 안 들어갑니다. 체력이 높고 이동이 느립니다.",
			"tip": "추천: 관통 권총, 자동화기, 샷건, 저격총",
		},
		{
			"armor": DamageTypes.Armor.SPECIAL,
			"title": "이능 사제",
			"weak": "전격",
			"desc": "이능 방호막. 전격과 EMP에 약합니다. EMP 속성은 매칭 시 x2.0까지 올라갑니다.",
			"tip": "추천: 레이저 소총, EMP발사기",
		},
	]
	for e in entries:
		v.add_child(_codex_card(e))

	var rule := PanelContainer.new()
	UiTheme.apply_slot(rule, false)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 6)
	rule.add_child(rv)
	var rh := Label.new()
	rh.text = "속성 색상 가이드"
	UiTheme.apply_font(rh, 16, UiTheme.C_TEXT, "semibold")
	rv.add_child(rh)
	for dtype in [DamageTypes.Type.NONE, DamageTypes.Type.EXPLOSION, DamageTypes.Type.PIERCE, DamageTypes.Type.ELECTRIC]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var swatch := ColorRect.new()
		swatch.custom_minimum_size = Vector2(18, 18)
		swatch.color = DamageTypes.TYPE_COLORS[dtype]
		row.add_child(swatch)
		var lab := Label.new()
		lab.text = str(DamageTypes.TYPE_NAMES[dtype])
		UiTheme.apply_font(lab, 14, UiTheme.type_color(dtype), "medium")
		row.add_child(lab)
		rv.add_child(row)
	v.add_child(rule)


func _codex_card(e: Dictionary) -> PanelContainer:
	var armor: int = int(e["armor"])
	var color: Color = DamageTypes.ARMOR_COLORS[armor]
	var panel := PanelContainer.new()
	UiTheme.apply_slot(panel, false)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	panel.add_child(h)

	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(88, 88)
	var badge_style := StyleBoxFlat.new()
	badge_style.bg_color = Color(color.r, color.g, color.b, 0.22)
	badge_style.border_color = color
	badge_style.set_border_width_all(2)
	badge_style.set_corner_radius_all(4)
	badge.add_theme_stylebox_override("panel", badge_style)
	var badge_l := Label.new()
	badge_l.text = str(DamageTypes.ARMOR_NAMES[armor])
	badge_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.apply_font(badge_l, 14, color, "semibold")
	badge.add_child(badge_l)
	h.add_child(badge)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 4)
	h.add_child(col)
	var title := Label.new()
	title.text = str(e["title"])
	UiTheme.apply_font(title, 18, UiTheme.C_TEXT, "semibold")
	col.add_child(title)
	var weak := Label.new()
	weak.text = "약점 속성: %s" % str(e["weak"])
	UiTheme.apply_font(weak, 14, color, "medium")
	col.add_child(weak)
	var desc := Label.new()
	desc.text = str(e["desc"])
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(desc, 13, UiTheme.C_MUTED, "regular")
	col.add_child(desc)
	var tip := Label.new()
	tip.text = str(e["tip"])
	UiTheme.apply_font(tip, 13, UiTheme.readable_color(Color(0.7, 0.95, 0.85)), "medium")
	col.add_child(tip)
	return panel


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
	settings_modal.color = Color(UiTheme.C_DIM.r, UiTheme.C_DIM.g, UiTheme.C_DIM.b, 0.82)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	settings_modal.add_child(center)
	var panel := _mount_skinned_panel(center, false, Vector2(560, 500))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	v.add_child(_section_title("설정", 22))
	v.add_child(_muted_label("테마", 15))
	var theme_grid := GridContainer.new()
	theme_grid.columns = 2
	theme_grid.add_theme_constant_override("h_separation", 8)
	theme_grid.add_theme_constant_override("v_separation", 8)
	theme_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for tid in UiTheme.THEME_ORDER:
		var theme_key := str(tid)
		var tb := _make_btn(str(UiTheme.THEME_NAMES[theme_key]), Vector2(0, 44))
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var active: bool = theme_key == UiTheme.theme_id
		UiTheme.style_button(tb, active)
		tb.pressed.connect(func() -> void:
			Loadout.set_ui_theme(theme_key)
			UiTheme.apply_theme(theme_key, true)
		)
		theme_grid.add_child(tb)
	v.add_child(theme_grid)
	var cur := Label.new()
	cur.text = "현재: %s" % str(UiTheme.THEME_NAMES.get(UiTheme.theme_id, UiTheme.theme_id))
	UiTheme.apply_font(cur, 14, UiTheme.C_MUTED, "medium")
	v.add_child(cur)
	v.add_child(_muted_label("사운드", 15))
	v.add_child(_volume_row("마스터", "master", Sfx.volume_master))
	v.add_child(_volume_row("BGM", "bgm", Sfx.volume_bgm))
	v.add_child(_volume_row("효과음", "sfx", Sfx.volume_sfx))
	var close := _make_btn("닫기", Vector2(120, 44))
	close.pressed.connect(func() -> void:
		settings_modal.visible = false
		Loadout.save_settings()
	)
	v.add_child(close)


func _volume_row(label_text: String, key: String, value: float) -> HBoxContainer:
	var row := HBoxContainer.new()
	var lab := Label.new()
	lab.text = label_text
	lab.custom_minimum_size = Vector2(90, 0)
	UiTheme.apply_font(lab, 16, UiTheme.C_TEXT, "medium")
	row.add_child(lab)
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.01
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.value_changed.connect(func(v: float) -> void:
		match key:
			"master":
				Sfx.volume_master = v
			"bgm":
				Sfx.volume_bgm = v
			"sfx":
				Sfx.volume_sfx = v
		Sfx.apply_volumes()
		Sfx.ensure_web_unlocked()
	)
	slider.set_value_no_signal(value)
	row.add_child(slider)
	return row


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
	var panel := _mount_skinned_panel(center, false, Vector2(560, 440))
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
