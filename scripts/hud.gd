extends CanvasLayer

@onready var hp_bar: ProgressBar = $Root/TopRight/HpCol/HpBar
@onready var hp_label: Label = $Root/TopRight/HpCol/HpLabel
@onready var xp_bar: ProgressBar = $Root/TopRight/HpCol/XpBar
@onready var xp_label: Label = $Root/TopRight/HpCol/XpLabel
@onready var active_icon: ColorRect = $Root/TopLeft/ActiveRow/ActiveIcon
@onready var active_name: Label = $Root/TopLeft/ActiveRow/ActiveInfo/ActiveName
@onready var active_cd: Label = $Root/TopLeft/ActiveRow/ActiveInfo/ActiveCd
@onready var status_label: Label = $Root/StatusPanel/StatusLabel
@onready var help_label: Label = $Root/HelpLabel
@onready var overlay: ColorRect = $Root/Overlay
@onready var overlay_label: Label = $Root/Overlay/OverlayLabel
@onready var passive_select: ColorRect = $Root/PassiveSelect
@onready var passive_title: Label = $Root/PassiveSelect/Title
@onready var card_row: HBoxContainer = $Root/PassiveSelect/CardRow
@onready var top_left: PanelContainer = $Root/TopLeft
@onready var top_right: PanelContainer = $Root/TopRight
@onready var status_panel: PanelContainer = $Root/StatusPanel
@onready var root: Control = $Root

var player: Node
var _offer_ids: Array[String] = []
var _card_roots: Array[Control] = []
var _ui_font: Font
var _active_icon_tex: TextureRect
var _pause_layer: ColorRect
var _pause_panel: PanelContainer
var _pause_summary: Label
var _pause_grid: GridContainer
var _pause_help: Label
var _pause_open: bool = false
var _settings_layer: ColorRect
var _awaken_toast: Label
var _awaken_toast_left: float = 0.0
var _support_tray: HBoxContainer
var _pause_support_row: GridContainer


func setup(p: Node) -> void:
	player = p
	if player.has_signal("stats_changed"):
		player.stats_changed.connect(_refresh)
	if player.has_signal("died"):
		player.died.connect(_on_player_died)
	if player.has_signal("passive_choice_offered"):
		player.passive_choice_offered.connect(_on_passive_choice_offered)
	if player.has_signal("slot_awakened"):
		player.slot_awakened.connect(_on_slot_awakened)
	Game.kills_changed.connect(_refresh)
	Game.time_changed.connect(_refresh)
	Game.wave_changed.connect(_refresh)
	_refresh()
	# setup 직후 누락된 오퍼 복구
	call_deferred("_recover_pending_offer")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_style_panels()
	_apply_ui_font()
	help_label.text = "WASD 이동 | 마우스 조준/공격 | Space 대시 | E 액티브 | 초록 젬=경험치 | Esc 일시정지"
	top_left.visible = true
	status_panel.visible = false
	overlay.visible = false
	passive_select.visible = false
	passive_select.z_index = 40
	passive_select.color = Color(0.05, 0.02, 0.03, 0.86)
	passive_title.text = "성흔 선택"
	UiTheme.apply_font(passive_title, 28, Color(0.94, 0.88, 0.8), "semibold")
	_ensure_card_buttons()
	_setup_active_icon()
	_build_pause_modal()
	_build_settings_modal()


func _process(delta: float) -> void:
	_recover_pending_offer()
	if _awaken_toast_left > 0.0:
		_awaken_toast_left = maxf(0.0, _awaken_toast_left - delta)
		if _awaken_toast != null:
			_awaken_toast.modulate.a = clampf(_awaken_toast_left / 0.6, 0.0, 1.0)
			if _awaken_toast_left <= 0.0:
				_awaken_toast.visible = false


func _recover_pending_offer() -> void:
	if player == null or not is_instance_valid(player):
		return
	if overlay.visible or passive_select.visible:
		return
	if bool(player.get("choosing_passive")) and player.has_method("has_pending_offer") and player.has_pending_offer():
		_on_passive_choice_offered(player.peek_offer_options(), player.peek_offer_title())
		return
	if int(player.get("_pending_passive_picks")) > 0 and not bool(player.get("choosing_passive")):
		if player.has_method("_offer_passive_choice_if_needed"):
			player.call("_offer_passive_choice_if_needed")


func _style_panels() -> void:
	for panel in [top_left, top_right, status_panel]:
		panel.add_theme_stylebox_override("panel", UiTheme.panel_style())


func _apply_ui_font() -> void:
	_ui_font = UiTheme.font()
	if _ui_font == null:
		return
	var labels: Array = [
		hp_label, xp_label, active_name, active_cd, status_label, help_label,
		overlay_label, passive_title,
		$Root/TopLeft/ActiveRow/ActiveInfo/ActiveTitle,
		$Root/TopRight/HpCol/HpTitle,
		$Root/TopRight/HpCol/XpTitle,
	]
	for node in labels:
		if node:
			node.add_theme_font_override("font", _ui_font)


func _ensure_card_buttons() -> void:
	if not _card_roots.is_empty():
		return
	card_row.add_theme_constant_override("separation", 28)
	card_row.offset_left = -420.0
	card_row.offset_right = 420.0
	card_row.offset_top = -170.0
	card_row.offset_bottom = 170.0
	for i in range(3):
		var root := _make_augment_card(i)
		card_row.add_child(root)
		_card_roots.append(root)


func _setup_active_icon() -> void:
	if _active_icon_tex != null:
		return
	_active_icon_tex = TextureRect.new()
	_active_icon_tex.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_active_icon_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_active_icon_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_active_icon_tex.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_active_icon_tex.mouse_filter = Control.MOUSE_FILTER_IGNORE
	active_icon.add_child(_active_icon_tex)


func _ensure_awaken_toast() -> void:
	if _awaken_toast != null:
		return
	_awaken_toast = Label.new()
	_awaken_toast.name = "AwakenToast"
	_awaken_toast.visible = false
	_awaken_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_awaken_toast.anchor_left = 0.5
	_awaken_toast.anchor_right = 0.5
	_awaken_toast.anchor_top = 0.18
	_awaken_toast.anchor_bottom = 0.18
	_awaken_toast.offset_left = -280.0
	_awaken_toast.offset_right = 280.0
	_awaken_toast.offset_top = -20.0
	_awaken_toast.offset_bottom = 40.0
	_awaken_toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_font(_awaken_toast, 22, Color(1.0, 0.82, 0.45), "semibold")
	root.add_child(_awaken_toast)


func _on_slot_awakened(_result_id: String, display_name: String) -> void:
	_ensure_awaken_toast()
	_awaken_toast.text = "각성 / %s" % display_name
	_awaken_toast.modulate.a = 1.0
	_awaken_toast.visible = true
	_awaken_toast_left = 2.6
	Sfx.play("pickup", 1.35, -2.0)
	if player != null and is_instance_valid(player):
		Vfx.burst(player.global_position, Color(1.0, 0.55, 0.3), 18, 140.0, 0.45)


func _make_augment_card(index: int) -> Control:
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = Vector2(250, 340)
	wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border := StyleBoxFlat.new()
	border.bg_color = Color(0.12, 0.08, 0.08, 0.98)
	border.border_color = Color(0.55, 0.22, 0.22, 1.0)
	border.set_border_width_all(3)
	border.set_corner_radius_all(2)
	border.content_margin_left = 10
	border.content_margin_right = 10
	border.content_margin_top = 10
	border.content_margin_bottom = 10
	wrap.add_theme_stylebox_override("panel", border)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	wrap.add_child(v)

	var key := Label.new()
	key.name = "KeyLabel"
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	key.text = "[ %d ]" % (index + 1)
	UiTheme.apply_font(key, 14, Color(0.75, 0.62, 0.55), "medium")
	v.add_child(key)

	var icon_frame := PanelContainer.new()
	icon_frame.name = "IconFrame"
	icon_frame.custom_minimum_size = Vector2(0, 132)
	var if_style := StyleBoxFlat.new()
	if_style.bg_color = Color(0.08, 0.05, 0.07, 1.0)
	if_style.border_color = Color(0.35, 0.16, 0.18, 1.0)
	if_style.set_border_width_all(2)
	if_style.set_corner_radius_all(2)
	icon_frame.add_theme_stylebox_override("panel", if_style)
	v.add_child(icon_frame)

	var icon_col := VBoxContainer.new()
	icon_col.name = "IconCol"
	icon_col.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_col.add_theme_constant_override("separation", 4)
	icon_frame.add_child(icon_col)

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(96, 96)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_col.add_child(icon)

	var stars := Label.new()
	stars.name = "StarLabel"
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(stars, 14, Color(1.0, 0.82, 0.35), "semibold")
	icon_col.add_child(stars)

	var title := Label.new()
	title.name = "TitleLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(title, 18, Color(0.96, 0.9, 0.82), "semibold")
	v.add_child(title)

	var meta := Label.new()
	meta.name = "MetaLabel"
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(meta, 13, Color(0.78, 0.55, 0.48), "medium")
	v.add_child(meta)

	var desc_panel := PanelContainer.new()
	desc_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var dp := StyleBoxFlat.new()
	dp.bg_color = Color(0.86, 0.78, 0.66, 0.96)
	dp.set_corner_radius_all(2)
	dp.content_margin_left = 8
	dp.content_margin_right = 8
	dp.content_margin_top = 8
	dp.content_margin_bottom = 8
	desc_panel.add_theme_stylebox_override("panel", dp)
	v.add_child(desc_panel)

	var desc := Label.new()
	desc.name = "DescLabel"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiTheme.apply_font(desc, 14, Color(0.18, 0.12, 0.1), "medium")
	desc_panel.add_child(desc)

	var combo := Label.new()
	combo.name = "ComboLabel"
	combo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	combo.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(combo, 13, Color(0.95, 0.78, 0.42), "medium")
	v.add_child(combo)

	var rank := Label.new()
	rank.name = "RankLabel"
	rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(rank, 13, Color(0.85, 0.7, 0.55), "medium")
	v.add_child(rank)

	var btn := Button.new()
	btn.name = "PickBtn"
	btn.text = "선택"
	btn.custom_minimum_size = Vector2(0, 36)
	UiTheme.style_button(btn, false)
	btn.pressed.connect(_on_card_pressed.bind(index))
	v.add_child(btn)

	return wrap


func _refresh(_arg: Variant = null) -> void:
	if player == null or not is_instance_valid(player):
		return
	if not ("max_hp" in player):
		return

	hp_bar.max_value = player.max_hp
	hp_bar.value = player.hp
	hp_label.text = "%d / %d" % [int(player.hp), int(player.max_hp)]

	xp_bar.max_value = maxf(1.0, float(player.xp_to_next))
	xp_bar.value = float(player.xp)
	xp_label.text = "Lv %d   %d / %d" % [int(player.level), int(player.xp), int(player.xp_to_next)]

	var def := ActiveCatalog.get_by_id(str(player.active_id))
	var dtype: int = int(def["dmg_type"])
	active_icon.color = DamageTypes.TYPE_COLORS.get(dtype, Color(0.8, 0.8, 0.85))
	if _active_icon_tex != null:
		var active_icon_path := ActiveCatalog.icon_path(str(player.active_id))
		_active_icon_tex.texture = load(active_icon_path) if active_icon_path != "" else null
	active_name.text = str(def["name"])
	var ready := float(player.get_active_ready_ratio())
	if ready >= 0.999:
		active_cd.text = "준비 완료  /  E"
		active_cd.modulate = Color(0.75, 1.0, 0.7)
	else:
		active_cd.text = "재사용 %.0f%%" % (ready * 100.0)
		active_cd.modulate = Color(1.0, 0.85, 0.55)

	var t := int(Game.elapsed)
	var mm := t / 60
	var ss := t % 60
	var diff_name: String = str(Loadout.DIFFICULTY_NAMES.get(Loadout.difficulty, Loadout.difficulty))
	status_label.text = "난이도  %s\n무기  %s\n대시  %.0f%%   /   Wave %d\n처치 %d   /   %02d:%02d\n성흔  %s" % [
		diff_name,
		player.get_weapon_name(),
		player.get_dash_ready_ratio() * 100.0,
		Game.wave,
		Game.kills,
		mm,
		ss,
		player.get_passive_summary(),
	]
	_refresh_stat_tray()
	_refresh_pause_modal()


func _build_pause_modal() -> void:
	_pause_layer = ColorRect.new()
	_pause_layer.visible = false
	_pause_layer.z_index = 28
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.color = Color(0.04, 0.02, 0.03, 0.88)
	root.add_child(_pause_layer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(center)

	_pause_panel = PanelContainer.new()
	_pause_panel.custom_minimum_size = Vector2(940, 560)
	_pause_panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	center.add_child(_pause_panel)

	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 14)
	_pause_panel.add_child(outer)

	var title := Label.new()
	title.text = "전투 기록"
	UiTheme.apply_font(title, 30, Color(0.94, 0.88, 0.8), "semibold")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(title)

	_pause_summary = Label.new()
	_pause_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(_pause_summary, 15, UiTheme.C_MUTED, "medium")
	outer.add_child(_pause_summary)

	_pause_grid = GridContainer.new()
	_pause_grid.columns = 3
	_pause_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_pause_grid.add_theme_constant_override("h_separation", 10)
	_pause_grid.add_theme_constant_override("v_separation", 10)
	outer.add_child(_pause_grid)

	var stat_title := Label.new()
	stat_title.text = "능력치 (슬롯 별도)"
	UiTheme.apply_font(stat_title, 16, Color(0.95, 0.78, 0.42), "semibold")
	outer.add_child(stat_title)

	_pause_support_row = GridContainer.new()
	_pause_support_row.columns = 3
	_pause_support_row.add_theme_constant_override("h_separation", 10)
	_pause_support_row.add_theme_constant_override("v_separation", 10)
	_pause_support_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(_pause_support_row)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	outer.add_child(btn_row)

	var resume_btn := Button.new()
	resume_btn.text = "계속하기"
	resume_btn.custom_minimum_size = Vector2(140, 42)
	UiTheme.style_button(resume_btn, true)
	resume_btn.pressed.connect(func() -> void:
		if _pause_open:
			_toggle_pause_modal()
	)
	btn_row.add_child(resume_btn)

	var settings_btn := Button.new()
	settings_btn.text = "설정"
	settings_btn.custom_minimum_size = Vector2(140, 42)
	UiTheme.style_button(settings_btn, false)
	settings_btn.pressed.connect(_open_settings_modal)
	btn_row.add_child(settings_btn)

	var menu_btn := Button.new()
	menu_btn.text = "메인 메뉴"
	menu_btn.custom_minimum_size = Vector2(140, 42)
	UiTheme.style_button(menu_btn, false)
	menu_btn.pressed.connect(_go_menu)
	btn_row.add_child(menu_btn)

	_pause_help = Label.new()
	_pause_help.text = "Esc - 복귀    1/2/3 - 성흔 선택"
	UiTheme.apply_font(_pause_help, 14, Color(0.8, 0.68, 0.62), "medium")
	_pause_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	outer.add_child(_pause_help)


func _build_settings_modal() -> void:
	_settings_layer = ColorRect.new()
	_settings_layer.visible = false
	_settings_layer.z_index = 35
	_settings_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_settings_layer.color = Color(0.04, 0.02, 0.03, 0.9)
	root.add_child(_settings_layer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_layer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(520, 360)
	panel.add_theme_stylebox_override("panel", UiTheme.panel_style())
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)

	var title := Label.new()
	title.text = "설정"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(title, 24, Color(0.94, 0.88, 0.8), "semibold")
	v.add_child(title)

	v.add_child(_pause_volume_row("마스터", "master", Sfx.volume_master))
	v.add_child(_pause_volume_row("BGM", "bgm", Sfx.volume_bgm))
	v.add_child(_pause_volume_row("효과음", "sfx", Sfx.volume_sfx))

	var close := Button.new()
	close.text = "닫기"
	close.custom_minimum_size = Vector2(120, 42)
	UiTheme.style_button(close, true)
	close.pressed.connect(func() -> void:
		_settings_layer.visible = false
		Loadout.save_settings()
	)
	v.add_child(close)


func _pause_volume_row(label_text: String, key: String, value: float) -> HBoxContainer:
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


func _open_settings_modal() -> void:
	if _settings_layer == null:
		_build_settings_modal()
	_settings_layer.visible = true
	Sfx.ensure_web_unlocked()


func _star_text(rank: int, cap: int = 5) -> String:
	var filled := clampi(rank, 0, cap)
	var empty := maxi(0, cap - filled)
	# ASCII-ish markers (NotoSansKR glyph-safe)
	return "★".repeat(filled) + "☆".repeat(empty)


func _ensure_stat_tray() -> void:
	if _support_tray != null:
		return
	_support_tray = HBoxContainer.new()
	_support_tray.name = "StatTray"
	_support_tray.alignment = BoxContainer.ALIGNMENT_CENTER
	_support_tray.add_theme_constant_override("separation", 8)
	_support_tray.anchor_left = 0.5
	_support_tray.anchor_right = 0.5
	_support_tray.anchor_top = 1.0
	_support_tray.anchor_bottom = 1.0
	_support_tray.offset_left = -420.0
	_support_tray.offset_right = 420.0
	_support_tray.offset_top = -92.0
	_support_tray.offset_bottom = -18.0
	_support_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_support_tray)


func _refresh_stat_tray() -> void:
	_ensure_stat_tray()
	for c in _support_tray.get_children():
		c.queue_free()
	if player == null or not is_instance_valid(player):
		return
	for id in player.stats_ranks.keys():
		_support_tray.add_child(_make_tray_icon(str(id), int(player.stats_ranks[id])))


func _make_tray_icon(id: String, rank: int) -> VBoxContainer:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(40, 40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var path := AugmentCatalog.icon_path(id)
	if path != "" and ResourceLoader.exists(path):
		icon.texture = load(path)
	col.add_child(icon)
	var stars := Label.new()
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars.text = _star_text(rank, AugmentCatalog.rank_cap(id))
	UiTheme.apply_font(stars, 11, Color(1.0, 0.82, 0.35), "medium")
	col.add_child(stars)
	return col


func _refresh_pause_modal() -> void:
	if _pause_summary == null or player == null or not is_instance_valid(player):
		return
	var t := int(Game.elapsed)
	_pause_summary.text = "Lv %d  |  처치 %d  |  Wave %d  |  시간 %02d:%02d\n현재 무기: %s" % [
		int(player.level), Game.kills, Game.wave, t / 60, t % 60, player.get_weapon_name()
	]
	for c in _pause_grid.get_children():
		c.queue_free()
	var pause_weapon_id := str(player.weapon_id)
	if str(player.awakened_weapon_id) != "":
		pause_weapon_id = str(player.awakened_weapon_id)
	_pause_grid.add_child(_make_pause_slot("무기", "weapon_rank:%s" % pause_weapon_id, int(player.weapon_rank)))
	for id in player.passives.keys():
		_pause_grid.add_child(_make_pause_slot("지원", str(id), int(player.passives[id])))
	for id in player.augments.keys():
		_pause_grid.add_child(_make_pause_slot("증강", str(id), int(player.augments[id])))
	for id in player.awakened_augments.keys():
		_pause_grid.add_child(_make_pause_slot("각성", str(id), int(player.awakened_augments[id])))
	if _pause_support_row != null:
		for c in _pause_support_row.get_children():
			c.queue_free()
		for id in player.stats_ranks.keys():
			_pause_support_row.add_child(_make_pause_slot("능력치", str(id), int(player.stats_ranks[id])))


func _make_pause_slot(kind_text: String, id: String, rank: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(280, 108)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.12, 0.08, 0.08, 0.96)
	sb.border_color = Color(0.42, 0.18, 0.18, 1.0)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(3)
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", sb)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)

	var icon_col := VBoxContainer.new()
	icon_col.add_theme_constant_override("separation", 2)
	row.add_child(icon_col)

	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(48, 48)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var path := AugmentCatalog.icon_path(id)
	if path != "" and ResourceLoader.exists(path):
		icon.texture = load(path)
	icon_col.add_child(icon)

	var stars := Label.new()
	stars.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stars.text = _star_text(rank, AugmentCatalog.rank_cap(id))
	UiTheme.apply_font(stars, 12, Color(1.0, 0.82, 0.35), "semibold")
	icon_col.add_child(stars)

	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)

	var def: Dictionary = AugmentCatalog.get_by_id(id)
	var title := Label.new()
	var title_name := id
	if def.has("name") and str(def["name"]) != "":
		title_name = str(def["name"])
	title.text = kind_text + " - " + title_name
	UiTheme.apply_font(title, 15, UiTheme.C_TEXT, "semibold")
	col.add_child(title)

	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var desc_text := ""
	if def.has("desc"):
		desc_text = str(def["desc"])
	desc.text = desc_text
	UiTheme.apply_font(desc, 12, UiTheme.C_MUTED, "medium")
	col.add_child(desc)
	return panel


func _toggle_pause_modal() -> void:
	if overlay.visible or passive_select.visible:
		return
	if _settings_layer != null and _settings_layer.visible:
		_settings_layer.visible = false
		Loadout.save_settings()
		return
	_pause_open = not _pause_open
	_pause_layer.visible = _pause_open
	Game.running = not _pause_open
	if _pause_open:
		_refresh_pause_modal()
	elif _settings_layer != null:
		_settings_layer.visible = false


func _on_passive_choice_offered(options: Array, title: String = "") -> void:
	_ensure_card_buttons()
	_offer_ids.clear()
	for opt in options:
		_offer_ids.append(str(opt))
	while _offer_ids.size() < 3:
		_offer_ids.append(_offer_ids[0] if not _offer_ids.is_empty() else "stat_damage")
	if title != "":
		passive_title.text = title
	else:
		passive_title.text = "성흔 선택"

	for i in range(3):
		_fill_card(i, _offer_ids[i])

	passive_select.visible = true
	Sfx.play("pickup", 0.9, -4.0)


func _fill_card(index: int, id: String) -> void:
	var root := _card_roots[index]
	var def := AugmentCatalog.get_by_id(id)
	var dtype: int = int(def.get("dmg_type", DamageTypes.Type.NONE))
	var type_name: String = DamageTypes.TYPE_NAMES.get(dtype, "일반")
	var tier := str(def.get("tier", ""))
	var tier_name := AugmentCatalog.tier_label(tier)
	var kind := str(def.get("kind", ""))

	var border_col := Color(0.55, 0.22, 0.22, 1.0)
	match tier:
		"silver":
			border_col = Color(0.62, 0.58, 0.55, 1.0)
		"gold":
			border_col = Color(0.78, 0.48, 0.22, 1.0)
		"prism":
			border_col = Color(0.58, 0.32, 0.62, 1.0)
		"weapon":
			border_col = Color(0.72, 0.2, 0.22, 1.0)
	var style: StyleBoxFlat = root.get_theme_stylebox("panel").duplicate()
	style.border_color = border_col
	root.add_theme_stylebox_override("panel", style)

	var icon: TextureRect = root.find_child("Icon", true, false)
	var path := AugmentCatalog.icon_path(id)
	if path != "" and ResourceLoader.exists(path):
		icon.texture = load(path)
	else:
		icon.texture = null

	var title_l: Label = root.find_child("TitleLabel", true, false)
	title_l.text = str(def.get("name", id))
	var meta_l: Label = root.find_child("MetaLabel", true, false)
	meta_l.text = type_name + "  /  " + tier_name
	var desc_l: Label = root.find_child("DescLabel", true, false)
	desc_l.text = str(def.get("desc", ""))

	var owned_rank := 0
	if player != null:
		if kind == "stat" and player.stats_ranks.has(id):
			owned_rank = int(player.stats_ranks[id])
		elif kind == "augment" and player.augments.has(id):
			owned_rank = int(player.augments[id])
		elif kind == "awakened" and player.awakened_augments.has(id):
			owned_rank = int(player.awakened_augments[id])
		elif player.passives.has(id):
			owned_rank = int(player.passives[id])
	var combo_l: Label = root.find_child("ComboLabel", true, false)
	var combo_txt := ""
	if player != null and player.has_method("owned_slot_ranks"):
		combo_txt = AugmentCatalog.combo_hint(id, player.owned_slot_ranks())
	combo_l.text = combo_txt
	combo_l.visible = combo_txt != ""
	var star_l: Label = root.find_child("StarLabel", true, false)
	var next_rank := owned_rank + 1 if kind != "weapon" else maxi(1, owned_rank)
	if kind == "weapon" or kind == "heal":
		star_l.text = ""
	else:
		star_l.text = _star_text(maxi(1, next_rank), AugmentCatalog.rank_cap(id))
	var rank_l: Label = root.find_child("RankLabel", true, false)
	if kind == "weapon":
		rank_l.text = "시작 무기로 장착"
	elif kind == "heal":
		rank_l.text = "즉시 회복"
	elif owned_rank <= 0:
		rank_l.text = "신규 각인"
	else:
		rank_l.text = "강화 Lv" + str(owned_rank) + " -> Lv" + str(owned_rank + 1)


func _on_card_pressed(index: int) -> void:
	Sfx.ensure_web_unlocked()
	_select_card(index)


func _select_card(index: int) -> void:
	if not passive_select.visible:
		return
	if index < 0 or index >= _offer_ids.size():
		return
	if player == null or not is_instance_valid(player):
		return
	if not player.has_method("apply_passive"):
		return
	Sfx.ensure_web_unlocked()
	var id := _offer_ids[index]
	passive_select.visible = false
	_offer_ids.clear()
	player.apply_passive(id)
	_refresh()


func _on_player_died() -> void:
	Game.running = false
	passive_select.visible = false
	overlay.visible = true
	overlay_label.text = "의식이 끊겼습니다\n처치: %d\nR 재시작  /  M 성소" % Game.kills


func _go_menu() -> void:
	get_tree().paused = false
	Game.reset()
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")


func _unhandled_input(event: InputEvent) -> void:
	if passive_select.visible and event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_KP_1:
				_select_card(0)
				get_viewport().set_input_as_handled()
			KEY_2, KEY_KP_2:
				_select_card(1)
				get_viewport().set_input_as_handled()
			KEY_3, KEY_KP_3:
				_select_card(2)
				get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		if overlay.visible:
			_go_menu()
		else:
			_toggle_pause_modal()
		get_viewport().set_input_as_handled()
		return

	if overlay.visible and event is InputEventKey and event.pressed:
		if event.keycode == KEY_R:
			get_tree().paused = false
			get_tree().reload_current_scene()
			Game.reset()
		elif event.keycode == KEY_M:
			_go_menu()
