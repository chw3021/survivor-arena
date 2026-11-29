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

var player: Node
var _offer_ids: Array[String] = []
var _card_roots: Array[Control] = []
var _ui_font: Font


func setup(p: Node) -> void:
	player = p
	if player.has_signal("stats_changed"):
		player.stats_changed.connect(_refresh)
	if player.has_signal("died"):
		player.died.connect(_on_player_died)
	if player.has_signal("passive_choice_offered"):
		player.passive_choice_offered.connect(_on_passive_choice_offered)
	Game.kills_changed.connect(_refresh)
	Game.time_changed.connect(_refresh)
	Game.wave_changed.connect(_refresh)
	_refresh()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_style_panels()
	_apply_ui_font()
	help_label.text = "WASD 이동 | 마우스 조준/공격 | Space 대시 | E 액티브 | 초록 젬=경험치 | Esc 메뉴"
	overlay.visible = false
	passive_select.visible = false
	passive_select.color = Color(0.05, 0.02, 0.03, 0.86)
	passive_title.text = "성흔 선택"
	UiTheme.apply_font(passive_title, 28, Color(0.94, 0.88, 0.8), "semibold")
	_ensure_card_buttons()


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


func _make_augment_card(index: int) -> Control:
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = Vector2(250, 320)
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
	icon_frame.custom_minimum_size = Vector2(0, 118)
	var if_style := StyleBoxFlat.new()
	if_style.bg_color = Color(0.08, 0.05, 0.07, 1.0)
	if_style.border_color = Color(0.35, 0.16, 0.18, 1.0)
	if_style.set_border_width_all(2)
	if_style.set_corner_radius_all(2)
	icon_frame.add_theme_stylebox_override("panel", if_style)
	v.add_child(icon_frame)

	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(96, 96)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon_frame.add_child(icon)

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
	meta_l.text = "%s  /  %s" % [type_name, tier_name]
	var desc_l: Label = root.find_child("DescLabel", true, false)
	desc_l.text = str(def.get("desc", ""))

	var owned_rank := 0
	if player != null:
		if kind == "stat" and player.stats_ranks.has(id):
			owned_rank = int(player.stats_ranks[id])
		elif kind == "augment" and player.augments.has(id):
			owned_rank = int(player.augments[id])
		elif player.passives.has(id):
			owned_rank = int(player.passives[id])
	var rank_l: Label = root.find_child("RankLabel", true, false)
	if kind == "weapon":
		rank_l.text = "시작 무기로 장착"
	elif owned_rank <= 0:
		rank_l.text = "신규 각인"
	else:
		rank_l.text = "강화 Lv%d → Lv%d" % [owned_rank, owned_rank + 1]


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
		_go_menu()
		get_viewport().set_input_as_handled()
		return

	if overlay.visible and event is InputEventKey and event.pressed:
		if event.keycode == KEY_R:
			get_tree().paused = false
			get_tree().reload_current_scene()
			Game.reset()
		elif event.keycode == KEY_M:
			_go_menu()
