extends CanvasLayer

@onready var hp_bar: ProgressBar = $Root/TopRight/HpCol/HpBar
@onready var hp_label: Label = $Root/TopRight/HpCol/HpLabel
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
var _pause_layer: ColorRect
var _pause_panel: PanelContainer
var _pause_summary: Label
var _pause_grid: GridContainer
var _pause_help: Label
var _pause_open: bool = false
var _settings_layer: ColorRect
var _support_tray: HBoxContainer
var _pause_support_row: GridContainer
var _pause_weapon_row: HBoxContainer
var _pause_passive_row: HFlowContainer

var _top_xp: ProgressBar
var _top_lv: Label
var _top_timer: Label
var _top_kills: Label
var _top_gold: Label
var _reroll_btn: Button
var _passive_tray: HBoxContainer
var _weapon_tray: HBoxContainer

const GEM_DIR := "res://assets/ui/gems/"
var _gem_tex_cache: Dictionary = {}


func setup(p: Node) -> void:
	player = p
	if player.has_signal("stats_changed"):
		player.stats_changed.connect(_refresh_all)
	if player.has_signal("died"):
		player.died.connect(_on_player_died)
	if player.has_signal("passive_choice_offered"):
		player.passive_choice_offered.connect(_on_passive_choice_offered)
	Game.kills_changed.connect(_refresh_text)
	Game.time_changed.connect(_refresh_text)
	Game.wave_changed.connect(_refresh_text)
	_refresh_all()
	call_deferred("_recover_pending_offer")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	top_left.visible = false
	status_panel.visible = false
	overlay.visible = false
	passive_select.visible = false
	passive_select.z_index = 40
	passive_select.color = Color(0.05, 0.03, 0.06, 0.9)
	passive_title.text = "성흔 선택"
	UiTheme.apply_font(passive_title, 26, Color(0.94, 0.88, 0.8), "semibold")
	help_label.text = "WASD 이동 | 마우스 조준/공격 | Space 대시 | Esc 일시정지"
	UiTheme.apply_font(help_label, 14, Color(0.75, 0.8, 0.85), "medium")
	_build_top_hud()
	_build_admin_boss_btn()
	_ensure_card_buttons()
	_build_reroll_button()
	_build_pause_modal()
	_build_settings_modal()
	_style_hp_panel()


var _admin_btn_cache: Button = null
var _admin_btn_vis: bool = true


func _process(_delta: float) -> void:
	_recover_pending_offer()
	if _admin_btn_cache == null or not is_instance_valid(_admin_btn_cache):
		_admin_btn_cache = root.find_child("AdminBossBtn", true, false) as Button
	if _admin_btn_cache == null:
		return
	var want_vis := not overlay.visible and not passive_select.visible
	if want_vis != _admin_btn_vis or _admin_btn_cache.disabled != Game.boss_phase:
		_admin_btn_vis = want_vis
		_admin_btn_cache.visible = want_vis
		_admin_btn_cache.disabled = Game.boss_phase
		_admin_btn_cache.text = "BOSS 진행중" if Game.boss_phase else "ADMIN 보스"


func _build_admin_boss_btn() -> void:
	var btn := Button.new()
	btn.name = "AdminBossBtn"
	btn.text = "ADMIN 보스"
	btn.custom_minimum_size = Vector2(120, 32)
	btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	btn.offset_left = 12
	btn.offset_top = 64
	btn.offset_right = 132
	btn.offset_bottom = 96
	btn.z_index = 15
	UiTheme.style_button(btn, false)
	UiTheme.apply_font(btn, 13, Color(1.0, 0.75, 0.55), "semibold")
	btn.pressed.connect(_on_admin_boss_pressed)
	root.add_child(btn)


func _refresh_admin_boss_btn() -> void:
	if _admin_btn_cache == null or not is_instance_valid(_admin_btn_cache):
		_admin_btn_cache = root.find_child("AdminBossBtn", true, false) as Button
	if _admin_btn_cache == null:
		return
	_admin_btn_vis = not overlay.visible and not passive_select.visible
	_admin_btn_cache.visible = _admin_btn_vis
	_admin_btn_cache.disabled = Game.boss_phase
	_admin_btn_cache.text = "BOSS 진행중" if Game.boss_phase else "ADMIN 보스"


func _on_admin_boss_pressed() -> void:
	if Game.boss_phase:
		return
	if _pause_open:
		_toggle_pause_modal()
	Game.force_boss_phase()
	Sfx.play("explosion", 0.85, 0.0)
	_refresh_all()


func _pixel_panel(bg: Color, border: Color, bw: int = 3, radius: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	return sb


func _diamond_points(size: float) -> PackedVector2Array:
	var s := size * 0.5
	return PackedVector2Array([
		Vector2(s, 0), Vector2(size, s), Vector2(s, size), Vector2(0, s)
	])


func _build_top_hud() -> void:
	_top_xp = ProgressBar.new()
	_top_xp.name = "TopXpBar"
	_top_xp.show_percentage = false
	_top_xp.custom_minimum_size = Vector2(0, 22)
	_top_xp.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top_xp.offset_left = 0
	_top_xp.offset_right = 0
	_top_xp.offset_top = 0
	_top_xp.offset_bottom = 22
	_top_xp.max_value = 1
	_top_xp.value = 0
	var xp_fg := StyleBoxFlat.new()
	xp_fg.bg_color = Color(0.25, 0.55, 0.95)
	xp_fg.set_corner_radius_all(0)
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Color(0.08, 0.08, 0.1)
	xp_bg.set_corner_radius_all(0)
	_top_xp.add_theme_stylebox_override("fill", xp_fg)
	_top_xp.add_theme_stylebox_override("background", xp_bg)
	root.add_child(_top_xp)

	_top_lv = Label.new()
	_top_lv.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top_lv.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	_top_lv.offset_top = 0
	_top_lv.offset_bottom = 22
	UiTheme.apply_font(_top_lv, 14, Color(1, 1, 1), "semibold")
	_top_lv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_top_lv)

	_top_timer = Label.new()
	_top_timer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top_timer.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top_timer.anchor_left = 0.5
	_top_timer.anchor_right = 0.5
	_top_timer.offset_left = -80
	_top_timer.offset_right = 80
	_top_timer.offset_top = 28
	_top_timer.offset_bottom = 56
	UiTheme.apply_font(_top_timer, 22, Color(0.95, 0.95, 0.98), "semibold")
	root.add_child(_top_timer)

	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_END
	stats.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stats.anchor_left = 1.0
	stats.anchor_right = 1.0
	stats.offset_left = -200
	stats.offset_right = -12
	stats.offset_top = 28
	stats.offset_bottom = 56
	stats.add_theme_constant_override("separation", 14)
	root.add_child(stats)

	_top_kills = Label.new()
	UiTheme.apply_font(_top_kills, 16, Color(0.95, 0.85, 0.85), "semibold")
	stats.add_child(_top_kills)
	_top_gold = Label.new()
	UiTheme.apply_font(_top_gold, 16, Color(1.0, 0.86, 0.35), "semibold")
	stats.add_child(_top_gold)

	top_right.visible = true
	top_right.offset_top = 64
	top_right.offset_bottom = 150
	top_right.add_theme_stylebox_override("panel", _pixel_panel(Color(0.12, 0.1, 0.12, 0.92), Color(0.55, 0.22, 0.22)))


func _style_hp_panel() -> void:
	UiTheme.apply_font(hp_label, 14, Color(0.96, 0.97, 1), "medium")
	var ht: Label = top_right.find_child("HpTitle", true, false)
	if ht:
		UiTheme.apply_font(ht, 12, Color(0.8, 0.7, 0.7), "medium")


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


func _ensure_card_buttons() -> void:
	if not _card_roots.is_empty():
		return
	card_row.add_theme_constant_override("separation", 24)
	for i in range(3):
		var root_card := _make_augment_card(i)
		card_row.add_child(root_card)
		_card_roots.append(root_card)


func _build_reroll_button() -> void:
	_reroll_btn = Button.new()
	_reroll_btn.text = "리롤  10G"
	_reroll_btn.custom_minimum_size = Vector2(160, 44)
	_reroll_btn.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_reroll_btn.anchor_left = 0.5
	_reroll_btn.anchor_right = 0.5
	_reroll_btn.anchor_top = 1.0
	_reroll_btn.anchor_bottom = 1.0
	_reroll_btn.offset_left = -80
	_reroll_btn.offset_right = 80
	_reroll_btn.offset_top = -70
	_reroll_btn.offset_bottom = -26
	UiTheme.style_button(_reroll_btn, true)
	_reroll_btn.pressed.connect(_on_reroll_pressed)
	passive_select.add_child(_reroll_btn)


func _on_reroll_pressed() -> void:
	if player == null or not player.has_method("reroll_offer"):
		return
	if player.reroll_offer():
		Sfx.play("pickup", 1.2, -4.0)
		_refresh_reroll_btn()


func _refresh_reroll_btn() -> void:
	if _reroll_btn == null or player == null:
		return
	var cost: int = AugmentCatalog.REROLL_COST
	var can: bool = false
	if player.has_method("can_reroll_offer"):
		can = bool(player.call("can_reroll_offer"))
	_reroll_btn.disabled = not can
	_reroll_btn.text = "리롤  %dG" % cost if can else "리롤 불가"


func _gem_tex(name: String) -> Texture2D:
	if _gem_tex_cache.has(name):
		return _gem_tex_cache[name]
	var path := GEM_DIR + name + ".png"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	_gem_tex_cache[name] = tex
	return tex


func _make_gem_icon(size_px: float) -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "GemIcon"
	icon.custom_minimum_size = Vector2(size_px, size_px)
	icon.size = Vector2(size_px, size_px)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = _gem_tex("gem_slot_empty")
	return icon


func _set_gem_icon(icon: TextureRect, filled: bool, band: String, next_hint: bool = false) -> void:
	if icon == null:
		return
	if filled:
		var key := "gem_silver"
		match band:
			"gold":
				key = "gem_gold"
			"prism":
				key = "gem_prism"
			_:
				key = "gem_silver"
		icon.texture = _gem_tex(key)
		icon.modulate = Color(1, 1, 1, 1)
	elif next_hint:
		icon.texture = _gem_tex("gem_slot_empty")
		var c := AugmentCatalog.band_star_color(band)
		icon.modulate = Color(c.r, c.g, c.b, 0.55)
	else:
		icon.texture = _gem_tex("gem_slot_empty")
		icon.modulate = Color(1, 1, 1, 0.85)


func _make_gem_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "GemRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	for i in range(4):
		var hold := Control.new()
		hold.name = "Gem%d" % i
		hold.custom_minimum_size = Vector2(28, 28)
		var icon := _make_gem_icon(28.0)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		hold.add_child(icon)
		row.add_child(hold)
	return row


func _fill_gems(row: HBoxContainer, filled: int, band: String) -> void:
	for i in range(mini(4, row.get_child_count())):
		var hold: Control = row.get_child(i)
		var icon: TextureRect = hold.get_node_or_null("GemIcon")
		if icon == null:
			continue
		if i < filled:
			_set_gem_icon(icon, true, band)
		elif i == filled:
			_set_gem_icon(icon, false, band, true)
		else:
			_set_gem_icon(icon, false, band, false)


func _make_type_badge() -> Control:
	var hold := Control.new()
	hold.name = "TypeBadge"
	hold.custom_minimum_size = Vector2(28, 28)
	hold.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var rim := Polygon2D.new()
	rim.name = "Rim"
	rim.polygon = _diamond_points(26.0)
	rim.color = Color(0.08, 0.06, 0.07, 1.0)
	hold.add_child(rim)
	var poly := Polygon2D.new()
	poly.name = "Shape"
	poly.polygon = _diamond_points(22.0)
	poly.position = Vector2(2, 2)
	poly.color = Color(0.7, 0.7, 0.75)
	hold.add_child(poly)
	return hold


func _set_type_badge(card: Control, dtype: int) -> void:
	var badge: Control = card.find_child("TypeBadge", true, false)
	if badge == null:
		return
	var poly: Polygon2D = badge.get_node_or_null("Shape")
	if poly == null:
		return
	poly.color = DamageTypes.TYPE_COLORS.get(dtype, Color(0.75, 0.75, 0.8))


func _make_augment_card(index: int) -> Control:
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = Vector2(248, 340)
	wrap.add_theme_stylebox_override("panel", _pixel_panel(Color(0.12, 0.09, 0.1, 0.97), Color(0.55, 0.28, 0.26), 2, 12))
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_NONE
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(_on_card_pressed.bind(index))
	wrap.add_child(btn)

	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 14
	v.offset_right = -14
	v.offset_top = 14
	v.offset_bottom = -14
	wrap.add_child(v)

	var icon_col := VBoxContainer.new()
	icon_col.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_col.add_theme_constant_override("separation", 8)
	v.add_child(icon_col)

	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(84, 84)
	icon_frame.add_theme_stylebox_override("panel", _pixel_panel(Color(0.08, 0.06, 0.07, 0.95), Color(0.4, 0.22, 0.2), 2, 10))
	icon_col.add_child(icon_frame)
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(72, 72)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_frame.add_child(icon)
	icon_col.add_child(_make_gem_row())

	var title_l := Label.new()
	title_l.name = "TitleLabel"
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(title_l, 18, Color(0.96, 0.94, 0.9), "semibold")
	v.add_child(title_l)

	var meta := Label.new()
	meta.name = "MetaLabel"
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(meta, 13, Color(0.78, 0.55, 0.48), "medium")
	v.add_child(meta)

	var desc := Label.new()
	desc.name = "DescLabel"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiTheme.apply_font(desc, 13, Color(0.82, 0.78, 0.74), "medium")
	v.add_child(desc)

	var rank_l := Label.new()
	rank_l.name = "RankLabel"
	rank_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(rank_l, 13, Color(0.95, 0.8, 0.45), "semibold")
	v.add_child(rank_l)

	var badge_row := HBoxContainer.new()
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_row.add_child(_make_type_badge())
	v.add_child(badge_row)
	return wrap


func _free_children(node: Node) -> void:
	if node == null:
		return
	while node.get_child_count() > 0:
		var c: Node = node.get_child(0)
		node.remove_child(c)
		c.free()


func _refresh_text(_arg: Variant = null) -> void:
	if player == null or not is_instance_valid(player):
		return
	hp_bar.max_value = maxf(1.0, float(player.max_hp))
	hp_bar.value = player.hp
	hp_label.text = "%d / %d" % [int(player.hp), int(player.max_hp)]

	if _top_xp:
		_top_xp.max_value = maxf(1.0, float(player.xp_to_next))
		_top_xp.value = float(player.xp)
	if _top_lv:
		_top_lv.text = "Lv %d" % int(player.level)
	var t: int = int(Game.elapsed)
	if _top_timer:
		if Game.boss_phase:
			_top_timer.text = "BOSS"
		else:
			var left: int = maxi(0, int(Game.BOSS_TIME_SEC) - t)
			_top_timer.text = "%02d : %02d" % [left / 60, left % 60]
	if _top_kills:
		_top_kills.text = "처치 %d" % Game.kills
	if _top_gold:
		_top_gold.text = "G %d" % int(player.get("gold"))


func _refresh_all(_arg: Variant = null) -> void:
	_refresh_text()
	_refresh_stat_tray()
	_refresh_passive_weapon_tray()
	_refresh_reroll_btn()
	if _pause_open:
		_refresh_pause_modal()


func _ensure_stat_tray() -> void:
	if _support_tray != null:
		return
	_support_tray = HBoxContainer.new()
	_support_tray.alignment = BoxContainer.ALIGNMENT_CENTER
	_support_tray.add_theme_constant_override("separation", 8)
	_support_tray.anchor_left = 0.5
	_support_tray.anchor_right = 0.5
	_support_tray.anchor_top = 1.0
	_support_tray.anchor_bottom = 1.0
	_support_tray.offset_left = -280.0
	_support_tray.offset_right = 280.0
	_support_tray.offset_top = -120.0
	_support_tray.offset_bottom = -78.0
	_support_tray.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_support_tray)


func _ensure_bottom_trays() -> void:
	if _passive_tray != null:
		return
	_passive_tray = HBoxContainer.new()
	_passive_tray.alignment = BoxContainer.ALIGNMENT_BEGIN
	_passive_tray.add_theme_constant_override("separation", 6)
	_passive_tray.anchor_left = 0.0
	_passive_tray.anchor_right = 0.0
	_passive_tray.anchor_top = 1.0
	_passive_tray.anchor_bottom = 1.0
	_passive_tray.offset_left = 12
	_passive_tray.offset_right = 280
	_passive_tray.offset_top = -120
	_passive_tray.offset_bottom = -48
	root.add_child(_passive_tray)

	_weapon_tray = HBoxContainer.new()
	_weapon_tray.alignment = BoxContainer.ALIGNMENT_END
	_weapon_tray.add_theme_constant_override("separation", 6)
	_weapon_tray.anchor_left = 1.0
	_weapon_tray.anchor_right = 1.0
	_weapon_tray.anchor_top = 1.0
	_weapon_tray.anchor_bottom = 1.0
	_weapon_tray.offset_left = -280
	_weapon_tray.offset_right = -12
	_weapon_tray.offset_top = -120
	_weapon_tray.offset_bottom = -48
	root.add_child(_weapon_tray)


func _refresh_stat_tray() -> void:
	_ensure_stat_tray()
	_free_children(_support_tray)
	if player == null:
		return
	for id in player.stats_ranks.keys():
		var pct: int = 0
		if player.has_method("_stat_bonus"):
			pct = int(round(float(player._stat_bonus(str(id))) * 100.0))
		_support_tray.add_child(_make_tray_icon(str(id), "+%d%%" % pct, "silver"))


func _refresh_passive_weapon_tray() -> void:
	_ensure_bottom_trays()
	_free_children(_passive_tray)
	_free_children(_weapon_tray)
	if player == null:
		return
	var tiers: Dictionary = player.get("passive_tiers") if player.get("passive_tiers") != null else {}
	for id in player.passives.keys():
		var tier: String = str(tiers.get(id, "silver"))
		_passive_tray.add_child(_make_tray_icon(str(id), "", tier))
	_weapon_tray.add_child(_make_tray_icon("weapon:%s" % str(player.weapon_id), "", "weapon"))
	for id in player.augments.keys():
		var def: Dictionary = AugmentCatalog.get_by_id(str(id))
		_weapon_tray.add_child(_make_tray_icon(str(id), "", str(def.get("tier", "silver"))))


func _make_tray_icon(id: String, caption: String, tier: String) -> PanelContainer:
	var panel := PanelContainer.new()
	var border := Color(0.5, 0.5, 0.55)
	match tier:
		"silver":
			border = Color(0.7, 0.72, 0.78)
		"gold":
			border = Color(0.9, 0.65, 0.2)
		"prism":
			border = Color(0.7, 0.45, 0.9)
		"weapon":
			border = Color(0.85, 0.3, 0.3)
	panel.add_theme_stylebox_override("panel", _pixel_panel(Color(0.1, 0.08, 0.1, 0.95), border, 2))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(36, 36)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = AugmentCatalog.icon_texture(id)
	col.add_child(icon)
	if caption != "":
		var lab := Label.new()
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.text = caption
		UiTheme.apply_font(lab, 11, Color(1.0, 0.82, 0.35), "medium")
		col.add_child(lab)
	return panel


func _build_pause_modal() -> void:
	_pause_layer = ColorRect.new()
	_pause_layer.visible = false
	_pause_layer.z_index = 28
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.color = Color(0.04, 0.02, 0.03, 0.9)
	root.add_child(_pause_layer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.add_child(center)

	_pause_panel = PanelContainer.new()
	_pause_panel.custom_minimum_size = Vector2(940, 600)
	_pause_panel.add_theme_stylebox_override("panel", _pixel_panel(Color(0.12, 0.09, 0.1, 0.98), Color(0.55, 0.25, 0.25), 4))
	center.add_child(_pause_panel)

	var shell := VBoxContainer.new()
	shell.add_theme_constant_override("separation", 10)
	_pause_panel.add_child(shell)

	var title := Label.new()
	title.text = "전투 기록"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(title, 28, Color(0.94, 0.88, 0.8), "semibold")
	shell.add_child(title)

	_pause_summary = Label.new()
	_pause_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_pause_summary.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(_pause_summary, 15, UiTheme.C_MUTED, "medium")
	shell.add_child(_pause_summary)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 420)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shell.add_child(scroll)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.custom_minimum_size = Vector2(900, 0)
	outer.add_theme_constant_override("separation", 12)
	scroll.add_child(outer)

	var weapon_title := Label.new()
	weapon_title.text = "무기 젬묶음 (현재 등급 슬롯만 표시)"
	weapon_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(weapon_title, 15, Color(0.95, 0.78, 0.42), "semibold")
	outer.add_child(weapon_title)
	_pause_weapon_row = HBoxContainer.new()
	_pause_weapon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pause_weapon_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_weapon_row.add_theme_constant_override("separation", 10)
	outer.add_child(_pause_weapon_row)

	var pass_title := Label.new()
	pass_title.text = "지원 젬묶음 (장비별)"
	pass_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(pass_title, 15, Color(0.95, 0.78, 0.42), "semibold")
	outer.add_child(pass_title)
	_pause_passive_row = HFlowContainer.new()
	_pause_passive_row.alignment = FlowContainer.ALIGNMENT_CENTER
	_pause_passive_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_passive_row.add_theme_constant_override("h_separation", 10)
	_pause_passive_row.add_theme_constant_override("v_separation", 10)
	outer.add_child(_pause_passive_row)

	_pause_grid = GridContainer.new()
	_pause_grid.columns = 3
	_pause_grid.visible = false
	outer.add_child(_pause_grid)

	var stat_title := Label.new()
	stat_title.text = "보유 메타 특성"
	stat_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(stat_title, 15, Color(0.95, 0.78, 0.42), "semibold")
	outer.add_child(stat_title)
	_pause_support_row = GridContainer.new()
	_pause_support_row.columns = 3
	_pause_support_row.add_theme_constant_override("h_separation", 8)
	outer.add_child(_pause_support_row)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	shell.add_child(btn_row)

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
	_pause_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(_pause_help, 14, Color(0.8, 0.68, 0.62), "medium")
	shell.add_child(_pause_help)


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
	panel.add_theme_stylebox_override("panel", _pixel_panel(Color(0.12, 0.09, 0.1, 0.98), Color(0.55, 0.25, 0.25), 4))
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


func _refresh_pause_modal() -> void:
	if _pause_summary == null or player == null or not is_instance_valid(player):
		return
	var t: int = int(Game.elapsed)
	var band: String = "silver"
	if player.has_method("current_meta_band"):
		band = str(player.call("current_meta_band"))
	_pause_summary.text = "Lv %d  |  처치 %d  |  G %d  |  Wave %d  |  %02d:%02d\n슬롯 = 메타1 + 능력치3 (현재 등급 젬만)" % [
		int(player.level), Game.kills, int(player.get("gold")), Game.wave, t / 60, t % 60
	]
	if _pause_weapon_row != null:
		_free_children(_pause_weapon_row)
		var wfills: Array = [0, 0, 0]
		if player.has_method("weapon_band_fills"):
			wfills = player.call("weapon_band_fills") as Array
		_pause_weapon_row.add_child(_make_bundle_slot("무기", "weapon:%s" % str(player.weapon_id), band, wfills))
	if _pause_passive_row != null:
		_free_children(_pause_passive_row)
		for id in player.passives.keys():
			var sid := str(id)
			var sband := "silver"
			if player.has_method("_support_band_for"):
				sband = str(player.call("_support_band_for", sid))
			var sfills: Array = [0, 0, 0]
			if player.has_method("support_band_fills"):
				sfills = player.call("support_band_fills", sid) as Array
			_pause_passive_row.add_child(_make_bundle_slot("지원", sid, sband, sfills))
	if _pause_support_row != null:
		_free_children(_pause_support_row)
		# 보유 메타 특성 이름만 짧게 나열
		for id in player.augments.keys():
			var def: Dictionary = AugmentCatalog.get_by_id(str(id))
			_pause_support_row.add_child(_make_pause_slot("무기메타", str(id), "", str(def.get("tier", "silver"))))
		var paugs: Dictionary = player.get("passive_augments") if player.get("passive_augments") != null else {}
		for id in paugs.keys():
			var pdef: Dictionary = AugmentCatalog.get_by_id(str(id))
			var plabel := "지원능력치" if AugmentCatalog.is_percent_passive(pdef) else "지원메타"
			_pause_support_row.add_child(_make_pause_slot(plabel, str(id), "", str(pdef.get("tier", "silver"))))


func _make_band_gem_row(filled: int, band: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.add_theme_constant_override("separation", 6)
	for i in range(4):
		var hold := Control.new()
		hold.custom_minimum_size = Vector2(26, 26)
		var icon := _make_gem_icon(26.0)
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_set_gem_icon(icon, i < filled, band, false)
		hold.add_child(icon)
		row.add_child(hold)
	return row


func _make_bundle_slot(kind_text: String, id: String, current_band: String, fills: Array) -> PanelContainer:
	var border := Color(0.7, 0.72, 0.78)
	match current_band:
		"gold":
			border = Color(0.9, 0.65, 0.2)
		"prism":
			border = Color(0.7, 0.45, 0.9)
		"weapon":
			border = Color(0.85, 0.3, 0.3)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(196, 168)
	panel.add_theme_stylebox_override("panel", _pixel_panel(Color(0.11, 0.08, 0.09, 0.97), border, 2, 10))
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 7)
	panel.add_child(col)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(64, 64)
	icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = AugmentCatalog.icon_texture(id)
	col.add_child(icon)
	var def := AugmentCatalog.get_by_id(id)
	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.text = "%s\n%s" % [kind_text, str(def.get("name", id))]
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(title, 13, UiTheme.C_TEXT, "semibold")
	col.add_child(title)
	# 승급 후에는 현재 밴드(실버/골드/프리즘) 슬롯 4칸만 표시
	var band := current_band if current_band in AugmentCatalog.BANDS else "silver"
	var bi := AugmentCatalog.BANDS.find(band)
	var n := int(fills[bi]) if bi >= 0 and bi < fills.size() else 0
	var band_l := Label.new()
	band_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	band_l.text = AugmentCatalog.band_short(band)
	UiTheme.apply_font(band_l, 12, AugmentCatalog.band_star_color(band), "semibold")
	col.add_child(band_l)
	col.add_child(_make_band_gem_row(n, band))
	return panel


func _make_pause_slot(kind_text: String, id: String, caption: String, tier: String) -> PanelContainer:
	var border := Color(0.5, 0.5, 0.55)
	match tier:
		"silver":
			border = Color(0.7, 0.72, 0.78)
		"gold":
			border = Color(0.9, 0.65, 0.2)
		"prism":
			border = Color(0.7, 0.45, 0.9)
		"weapon":
			border = Color(0.85, 0.3, 0.3)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(200, 88)
	panel.add_theme_stylebox_override("panel", _pixel_panel(Color(0.12, 0.08, 0.08, 0.96), border, 3))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	panel.add_child(row)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(44, 44)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = AugmentCatalog.icon_texture(id)
	row.add_child(icon)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(col)
	var def := AugmentCatalog.get_by_id(id)
	var title := Label.new()
	title.text = "%s - %s" % [kind_text, str(def.get("name", id))]
	UiTheme.apply_font(title, 14, UiTheme.C_TEXT, "semibold")
	col.add_child(title)
	var desc := Label.new()
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.text = caption if caption != "" else str(def.get("desc", ""))
	UiTheme.apply_font(desc, 11, UiTheme.C_MUTED, "medium")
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
	passive_title.text = title if title != "" else "성흔 선택"
	for i in range(3):
		_fill_card(i, _offer_ids[i])
	_refresh_reroll_btn()
	passive_select.visible = true
	Sfx.play("pickup", 0.9, -4.0)


func _fill_card(index: int, id: String) -> void:
	var card := _card_roots[index]
	var def := AugmentCatalog.get_by_id(id)
	var dtype: int = int(def.get("dmg_type", DamageTypes.Type.NONE))
	var type_name: String = DamageTypes.TYPE_NAMES.get(dtype, "일반")
	var kind: String = str(def.get("kind", ""))
	var band: String = "silver"
	if player != null and player.has_method("current_meta_band"):
		band = str(player.call("current_meta_band"))
	var support_id := str(def.get("support", ""))
	if kind == "support":
		support_id = id
	var sband := band
	if support_id != "" and player != null and player.has_method("_support_band_for"):
		sband = str(player.call("_support_band_for", support_id))
	var tier: String = str(def.get("tier", ""))
	if kind == "support":
		tier = "silver"
	elif kind == "augment":
		tier = str(def.get("tier", band))
	elif kind == "passive_augment":
		tier = str(def.get("tier", sband))
	elif kind == "stat":
		tier = band
	elif kind == "pstat":
		tier = sband

	var border_col: Color = Color(0.55, 0.22, 0.22, 1.0)
	match tier:
		"silver":
			border_col = Color(0.7, 0.72, 0.78, 1.0)
		"gold":
			border_col = Color(0.9, 0.65, 0.2, 1.0)
		"prism":
			border_col = Color(0.7, 0.45, 0.9, 1.0)
		"weapon":
			border_col = Color(0.85, 0.3, 0.3, 1.0)
	card.add_theme_stylebox_override("panel", _pixel_panel(Color(0.12, 0.09, 0.1, 0.97), border_col, 2, 12))

	var icon: TextureRect = card.find_child("Icon", true, false)
	icon.texture = AugmentCatalog.icon_texture(id)
	_set_type_badge(card, dtype)

	var title_l: Label = card.find_child("TitleLabel", true, false)
	title_l.text = str(def.get("name", id))
	var meta_l: Label = card.find_child("MetaLabel", true, false)
	var slot_band := sband if kind in ["support", "passive_augment", "pstat"] else band
	var support_name := ""
	if support_id != "":
		support_name = str(AugmentCatalog.get_by_id(support_id).get("name", "지원"))
	if kind == "stat":
		meta_l.text = type_name + "  /  무기 능력치"
	elif kind == "augment":
		meta_l.text = type_name + "  /  무기 메타"
	elif kind == "passive_augment":
		if AugmentCatalog.is_percent_passive(def):
			meta_l.text = type_name + "  /  %s 능력치" % (support_name if support_name != "" else "지원")
		else:
			meta_l.text = type_name + "  /  %s 메타" % (support_name if support_name != "" else "지원")
	elif kind == "pstat":
		meta_l.text = type_name + "  /  %s 능력치" % (support_name if support_name != "" else "지원")
	else:
		meta_l.text = type_name + "  /  " + AugmentCatalog.slot_label(kind, slot_band if tier == "" else tier, support_name, def)
	var desc_l: Label = card.find_child("DescLabel", true, false)
	if kind == "stat":
		var pct_w := int(round(AugmentCatalog.stat_bonus_pct(band) * 100.0))
		desc_l.text = "%s +%d%%" % [str(def.get("desc", "")), pct_w]
	elif kind == "pstat":
		var pct_p := int(round(AugmentCatalog.stat_bonus_pct(sband) * 100.0))
		desc_l.text = "%s +%d%%" % [str(def.get("desc", "")), pct_p]
	else:
		desc_l.text = str(def.get("desc", ""))

	var gem_row: HBoxContainer = card.find_child("GemRow", true, false)
	var filled: int = 0
	var gem_band: String = band
	# Untyped Array via call(): safer on web than meta_filled_in_band int return.
	if kind == "support" or kind == "passive_augment" or kind == "pstat":
		gem_band = sband
		if support_id != "" and player != null and player.has_method("support_band_fills"):
			var sfills: Array = player.call("support_band_fills", support_id)
			var bi := AugmentCatalog.BANDS.find(sband)
			filled = int(sfills[bi]) if bi >= 0 and bi < sfills.size() else 0
		# 신규 지원 픽 = 메타 슬롯. 카드에 채움 미리보기.
		if kind == "support" and player != null and not bool(player.passives.has(id)):
			filled = maxi(filled, 1)
		elif kind == "passive_augment" and not AugmentCatalog.is_percent_passive(def) and filled < 1:
			filled = 1
	elif player != null and player.has_method("weapon_band_fills"):
		var wfills: Array = player.call("weapon_band_fills") as Array
		var wbi := AugmentCatalog.BANDS.find(band)
		filled = int(wfills[wbi]) if wbi >= 0 and wbi < wfills.size() else 0
		# 무기/무기메타 픽 = 메타 슬롯 미리보기
		if (kind == "weapon" or kind == "augment") and filled < 1:
			filled = 1
	elif player != null and player.has_method("meta_filled_in_band"):
		filled = int(player.call("meta_filled_in_band"))
	if gem_row:
		_fill_gems(gem_row, filled, gem_band)

	var rank_l: Label = card.find_child("RankLabel", true, false)
	if kind == "weapon":
		rank_l.text = "무기로 장착 (메타 슬롯)"
	elif kind == "heal":
		rank_l.text = "즉시 회복"
	elif kind == "stat":
		rank_l.text = "무기 능력치 +%d%%" % int(round(AugmentCatalog.stat_bonus_pct(band) * 100.0))
	elif kind == "pstat":
		var sname := str(AugmentCatalog.get_by_id(support_id).get("name", "지원"))
		rank_l.text = "%s 능력치 +%d%%" % [sname, int(round(AugmentCatalog.stat_bonus_pct(sband) * 100.0))]
	elif kind == "augment":
		rank_l.text = "무기 메타 특성"
	elif kind == "passive_augment":
		var pname := str(AugmentCatalog.get_by_id(support_id).get("name", "지원"))
		if AugmentCatalog.is_percent_passive(def):
			rank_l.text = "%s 능력치" % pname
		else:
			rank_l.text = "%s 메타 특성" % pname
	elif kind == "support":
		rank_l.text = "지원으로 장착 (메타 슬롯)"
	else:
		rank_l.text = "선택"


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
	_refresh_all()


func _on_player_died() -> void:
	Game.running = false
	passive_select.visible = false
	overlay.visible = true
	overlay_label.text = "의식이 끊겼습니다\n처치: %d  /  G %d\nR 재시작  /  M 성소" % [Game.kills, int(player.get("gold")) if player else 0]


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

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9:
		_on_admin_boss_pressed()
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
