extends CanvasLayer

@onready var help_label: Label = $Root/HelpLabel
@onready var overlay: ColorRect = $Root/Overlay
@onready var overlay_label: Label = $Root/Overlay/OverlayLabel
@onready var passive_select: ColorRect = $Root/PassiveSelect
@onready var passive_title: Label = $Root/PassiveSelect/Title
@onready var card_row: HBoxContainer = $Root/PassiveSelect/CardRow
@onready var root: Control = $Root

var player: Node
var _offer_ids: Array[String] = []
var _card_roots: Array[Control] = []
var _card_buttons: Array[Button] = []
var _deal_elapsed := -1.0
var _deal_length := 0.0
var _wait_for_release := false
var _pause_layer: ColorRect
var _pause_panel: PanelContainer
var _pause_stats: VBoxContainer
var _pause_combat_stats: VBoxContainer
var _pause_help: Label
var _pause_open: bool = false
var _settings_layer: ColorRect
var _pause_weapon_row: HBoxContainer
var _pause_passive_row: GridContainer
var _pause_tip_layer: ColorRect
var _pause_tip_title: Label
var _pause_tip_list: VBoxContainer
var _gem_balloon: PanelContainer
var _gem_balloon_list: VBoxContainer
var _gem_anchor: Control

var _top_xp: ProgressBar
var _top_lv: Label
var _top_timer: Label
var _top_kills: Label
var _reroll_btn: Button
var weapon_swap = preload("res://scripts/weapon_swap.gd").new()
var _chest_layer: ColorRect
var _chest_open_btn: Button
var _chest_discard_btn: Button
var _choice_body: VBoxContainer
var _chest_sprite: Sprite2D
var _ray_root: Node2D
var _chest_art: Node2D
var _chest_skip_btn: Button
var _chest_pick_mode: bool = false
var _chest_busy: bool = false
var _clear_pending: bool = false
var _banner: Control
var _result_title: Label
const Art = preload("res://scripts/sun_art.gd")
var strip = preload("res://scripts/combat_strip.gd").new()
var _shown_level := 0
const UI = preload("res://scripts/ledger_ui.gd")
var _result_details: VBoxContainer
var _record_layer: ColorRect
var _result_body: Label
var _result_retry: Button
var _result_menu: Button
var _boss_root: Control
var _boss_name: Label
var _boss_bar: ProgressBar
var _boss_hp: Label
var _lag_hp := 0.0
var _lag_target := 0
var _boss_node: Node
var _hurt_vig: ColorRect
var _hurt_mat: ShaderMaterial
var _hurt_alpha: float = 0.0
var _seen_hp: float = -1.0

const GEM_DIR := "res://assets/ui/gems/"
var _gem_tex_cache: Dictionary = {}


const SynergyCatalog := preload("res://scripts/synergy_catalog.gd")
var _link_label: Label
var _synergy_meter := ProgressBar.new()
var _link_refresh := 0.0


func setup(p: Node) -> void:
	player = p
	if player.get("lab"):
		var bar := preload("res://scripts/arsenal/bar.gd").new()
		root.add_child(bar)
		bar.setup(player)
		_link_label.offset_top = -83
		_link_label.offset_bottom = -54
	if player.has_signal("stats_changed"):
		player.stats_changed.connect(_refresh_all)
	player.weapon_switched.connect(_show_swap)
	if player.has_signal("died"):
		player.died.connect(_on_player_died)
	if player.has_signal("passive_choice_offered"):
		player.passive_choice_offered.connect(_on_passive_choice_offered)
	if player.has_signal("treasure_waiting") and not player.treasure_waiting.is_connected(_on_treasure_waiting):
		player.treasure_waiting.connect(_on_treasure_waiting)
	if not Game.stage_cleared.is_connected(_on_stage_cleared):
		Game.stage_cleared.connect(_on_stage_cleared)
	Game.kills_changed.connect(_refresh_text)
	Game.time_changed.connect(_refresh_text)
	Game.wave_changed.connect(_refresh_text)
	_refresh_all()
	call_deferred("_recover_pending_offer")


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	overlay.visible = false
	overlay_label.visible = false
	passive_select.visible = false
	passive_select.z_index = 40
	passive_select.color = UiTheme.C_DIM
	passive_title.text = "성흔 선택"
	UiTheme.apply_font(passive_title, 26, Color(0.94, 0.88, 0.8), "semibold")
	_sync_keys()
	UiTheme.apply_font(help_label, 14, Color(0.75, 0.8, 0.85), "medium")
	root.add_child(strip)
	_build_top_hud()
	root.add_child(weapon_swap)
	_build_hurt_vignette()
	_build_choice_layout()
	_build_chest_layer()
	_build_boss_bar()
	_link_label = UI.label(root,"",16,Art.GOLD)
	_link_label.name = "SynergyStatus"
	# 화면 하단의 시설 표식과 겹쳐도 발동 조건을 읽을 수 있도록 배경을 둔다.
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color("21172ce0")
	plate.set_corner_radius_all(4)
	plate.expand_margin_top = 3
	plate.expand_margin_bottom = 5
	_link_label.add_theme_stylebox_override("normal",plate)
	_link_label.add_theme_constant_override("outline_size",3)
	_link_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_link_label.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_link_label.offset_left = -172
	_link_label.offset_right = 172
	_link_label.offset_top = -58
	_link_label.offset_bottom = -29
	_link_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_link_label.add_child(_synergy_meter)
	_synergy_meter.name = "SynergyMeter"
	_synergy_meter.max_value = 1.0
	_synergy_meter.step = 0.001
	_synergy_meter.show_percentage = false
	_synergy_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_synergy_meter.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_synergy_meter.offset_left = -115
	_synergy_meter.offset_right = 115
	_synergy_meter.offset_top = -3
	_synergy_meter.offset_bottom = 2
	for style in ["background","fill"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("21172ce6") if style == "background" else Art.GOLD
		_synergy_meter.add_theme_stylebox_override(style,box)
	_link_label.hide()
	if Loadout.test_controls():
		_build_admin_boss_btn()
		if Loadout.developer:
			_build_tune_panel()
	elif Game.series != "" or Loadout.trial != "" or Loadout.epithet != "":
		var mode := Label.new()
		mode.text = Game.mode_title() if Game.series != "" or Loadout.trial != "" else ""
		if Loadout.epithet != "":
			mode.text += "  " + Loadout.reward_name(Loadout.epithet).get_slice(" · ",1)
		mode.position = Vector2(14, 36)
		UiTheme.apply_font(mode, 20, Color("ffdf96"), "semibold")
		mode.add_theme_constant_override("outline_size", 5)
		root.add_child(mode)
	_ensure_card_buttons()
	_build_reroll_button()
	_build_pause_modal()
	_build_result_modal()
	_build_settings_modal()


var _admin_bar: VBoxContainer = null
var _tune_root: PanelContainer = null
var tuning_visible := true
var _admin_btn_cache: Button = null
var _admin_level_btn: Button = null
var _admin_god_btn: Button = null
var _admin_btn_vis: bool = true


func _refresh_synergy() -> void:
	var synergy = player.synergy
	_link_label.visible = Game.running and not player.choosing_passive and synergy.equipped()
	weapon_swap.bottom_margin = 60.0 if _link_label.visible else 0.0
	if not _link_label.visible:
		return
	var key: String = synergy.key()
	var combo: Dictionary = SynergyCatalog.data.combos[key]
	var status: String = synergy.status_text()
	var caption := "%s   ·   %s" % [combo.name,combo.skill]
	_link_label.text = caption if status.is_empty() else caption+"    "+status
	_synergy_meter.visible = key not in ["executioner","bulldozer"]
	if _synergy_meter.visible:
		_synergy_meter.value = synergy.progress()


func _process(delta: float) -> void:
	_tick_hurt_vignette(delta)
	_recover_pending_offer()
	_link_refresh -= delta
	if _link_label != null and is_instance_valid(player) and _link_refresh <= 0:
		_link_refresh = 0.1
		_refresh_synergy()
	if _gem_balloon.visible:
		_place_gem_balloon()
	_advance_deal(delta)
	_sync_admin_bar()
	_sync_boss_bar(delta)


func _sync_admin_bar() -> void:
	if not Loadout.test_controls():
		return
	if _admin_bar == null or not is_instance_valid(_admin_bar):
		_admin_bar = root.find_child("AdminBar", true, false) as VBoxContainer
	if _admin_btn_cache == null or not is_instance_valid(_admin_btn_cache):
		_admin_btn_cache = root.find_child("AdminBossBtn", true, false) as Button
	if _admin_bar == null or _admin_btn_cache == null:
		return
	var want_vis := not overlay.visible and not passive_select.visible and not _chest_ui_visible() and Game.running
	var boss_busy := Game.boss_phase
	var god_on := player != null and is_instance_valid(player) and bool(player.get("god_mode"))
	if _tune_root != null:
		_tune_root.visible = want_vis and tuning_visible
	if want_vis != _admin_btn_vis or _admin_btn_cache.disabled != boss_busy:
		_admin_btn_vis = want_vis
		_admin_bar.visible = want_vis
		_admin_btn_cache.disabled = boss_busy
		_admin_btn_cache.text = "BOSS 진행중" if boss_busy else "ADMIN 보스"
	if _admin_god_btn != null and is_instance_valid(_admin_god_btn):
		var want_txt := "무적 ON" if god_on else "무적 OFF"
		if _admin_god_btn.text != want_txt:
			_admin_god_btn.text = want_txt
			UiTheme.style_button(_admin_god_btn, god_on)
			UiTheme.apply_font(_admin_god_btn, 13, Color(1.0, 0.75, 0.55), "semibold")


func _build_admin_boss_btn() -> void:
	_admin_bar = VBoxContainer.new()
	_admin_bar.name = "AdminBar"
	_admin_bar.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_admin_bar.offset_left = 14
	_admin_bar.offset_top = 32
	_admin_bar.offset_right = 142
	_admin_bar.offset_bottom = 150
	_admin_bar.z_index = 15
	_admin_bar.add_theme_constant_override("separation", 6)
	_admin_bar.modulate = Color(1, 1, 1, 0.78)
	root.add_child(_admin_bar)

	_admin_btn_cache = Button.new()
	_admin_btn_cache.name = "AdminBossBtn"
	_admin_btn_cache.text = "ADMIN 보스"
	_admin_btn_cache.custom_minimum_size = Vector2(120, 32)
	_admin_btn_cache.focus_mode = Control.FOCUS_NONE
	UiTheme.style_button(_admin_btn_cache, false)
	UiTheme.apply_font(_admin_btn_cache, 13, Color(1.0, 0.75, 0.55), "semibold")
	_admin_btn_cache.pressed.connect(_on_admin_boss_pressed)
	_admin_bar.add_child(_admin_btn_cache)

	_admin_level_btn = Button.new()
	_admin_level_btn.name = "AdminLevelBtn"
	_admin_level_btn.text = "레벨업"
	_admin_level_btn.custom_minimum_size = Vector2(120, 32)
	_admin_level_btn.focus_mode = Control.FOCUS_NONE
	UiTheme.style_button(_admin_level_btn, false)
	UiTheme.apply_font(_admin_level_btn, 13, Color(1.0, 0.75, 0.55), "semibold")
	_admin_level_btn.pressed.connect(_admin_force_level_up)
	_admin_bar.add_child(_admin_level_btn)

	_admin_god_btn = Button.new()
	_admin_god_btn.name = "AdminGodBtn"
	_admin_god_btn.text = "무적 OFF"
	_admin_god_btn.custom_minimum_size = Vector2(120, 32)
	_admin_god_btn.focus_mode = Control.FOCUS_NONE
	UiTheme.style_button(_admin_god_btn, false)
	UiTheme.apply_font(_admin_god_btn, 13, Color(1.0, 0.75, 0.55), "semibold")
	_admin_god_btn.pressed.connect(_toggle_god_mode)
	_admin_bar.add_child(_admin_god_btn)
	if Loadout.admin and Loadout.lab_config.get("mode","") == "growth":
		var next := UI.button(_admin_bar,"다음 증강",_next_lab_trait)
		next.name = "NextTrait"
		UiTheme.apply_font(next,14,UiTheme.C_ACCENT,"semibold")


func _next_lab_trait() -> void:
	if not Game.running or not player.lab or player.choosing_passive:
		return
	player.lab.growth.schedule(true)
	if player._pending_passive_picks > 0:
		player._offer_passive_choice_if_needed()
	else:
		Game.notice.emit("현재 무기의 증강이 모두 완성되었습니다.")


func _build_tune_panel() -> void:
	_tune_root = PanelContainer.new()
	_tune_root.name = "TunePanel"
	_tune_root.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_tune_root.offset_left = -311
	_tune_root.offset_right = -12
	_tune_root.offset_top = 158
	_tune_root.offset_bottom = 440
	_tune_root.z_index = 16
	_tune_root.add_theme_stylebox_override("panel", _pixel_panel(Color(0.08, 0.06, 0.08, 0.92), Color(0.55, 0.32, 0.3), 2, 8))
	root.add_child(_tune_root)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	pad.add_child(box)
	_tune_root.add_child(pad)
	var head := Label.new()
	head.text = "테스트 조절"
	UiTheme.apply_font(head, 14, Color(0.96, 0.9, 0.82), "semibold")
	box.add_child(head)
	box.add_child(_tune_slider("적 물량", 0.3, 2.5, Loadout.spawn_mul, Loadout.set_spawn_mul))
	box.add_child(_tune_slider("적 속도", 0.35, 1.6, Loadout.enemy_speed_mul, Loadout.set_enemy_speed_mul))
	box.add_child(_tune_slider("이동 속도", 0.4, 1.6, Loadout.player_speed_mul, _on_tune_player))
	box.add_child(_tune_slider("체력", 0.5, 3.0, Loadout.hp_mul, _on_tune_player_hp))
	box.add_child(_tune_slider("경험치", 0.25, 2.0, Loadout.xp_mul, Loadout.set_xp_mul))
	var pattern_head := Label.new()
	pattern_head.text = "패턴"
	UiTheme.apply_font(pattern_head, 14, Color(0.96, 0.9, 0.82), "semibold")
	box.add_child(pattern_head)
	var pattern_grid := GridContainer.new()
	pattern_grid.columns = 3
	pattern_grid.add_theme_constant_override("h_separation", 6)
	pattern_grid.add_theme_constant_override("v_separation", 6)
	box.add_child(pattern_grid)
	var pattern_btns: Array = [
		["ring", "포위"],
		["spiral", "나선"],
		["sweep", "횡단"],
		["pincer", "협공"],
		["fan", "부채"],
		["snake", "뱀"],
	]
	for pair in pattern_btns:
		var kind := str(pair[0])
		var caption := str(pair[1])
		var btn := Button.new()
		btn.text = caption
		btn.custom_minimum_size = Vector2(78, 32)
		btn.focus_mode = Control.FOCUS_NONE
		UiTheme.style_button(btn, false)
		UiTheme.apply_font(btn, 14, Color(0.98, 0.9, 0.55), "semibold")
		btn.pressed.connect(_spawn_pattern_now.bind(kind))
		pattern_grid.add_child(btn)


func _tune_slider(caption: String, min_v: float, max_v: float, value: float, apply: Callable) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var name_l := Label.new()
	name_l.text = caption
	name_l.custom_minimum_size = Vector2(72, 0)
	UiTheme.apply_font(name_l, 14, Color(0.9, 0.86, 0.8), "medium")
	row.add_child(name_l)
	var slider := HSlider.new()
	slider.min_value = min_v
	slider.max_value = max_v
	slider.step = 0.05
	slider.value = value
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(110, 22)
	row.add_child(slider)
	var num := Label.new()
	num.custom_minimum_size = Vector2(48, 0)
	num.text = "%d%%" % int(round(value * 100.0))
	UiTheme.apply_font(num, 14, Color(0.98, 0.9, 0.55), "semibold")
	row.add_child(num)
	slider.value_changed.connect(func(v: float) -> void:
		apply.call(v)
		num.text = "%d%%" % int(round(v * 100.0))
	)
	return row


func _spawn_pattern_now(kind: String) -> void:
	var host := get_parent()
	if host == null:
		return
	var spawner := host.get_node_or_null("EnemySpawner")
	if spawner != null and spawner.has_method("spawn_pattern_now"):
		spawner.call("spawn_pattern_now", kind)


func _on_tune_player(value: float) -> void:
	Loadout.set_player_speed_mul(value)
	if player != null and is_instance_valid(player) and player.has_method("apply_run_tuning"):
		player.call("apply_run_tuning")


func _on_tune_player_hp(value: float) -> void:
	Loadout.set_hp_mul(value)
	if player != null and is_instance_valid(player) and player.has_method("apply_run_tuning"):
		player.call("apply_run_tuning")


func _refresh_admin_boss_btn() -> void:
	_sync_admin_bar()


func _toggle_god_mode() -> void:
	if player == null or not is_instance_valid(player):
		return
	player.god_mode = not bool(player.god_mode)
	_sync_admin_bar()
	Sfx.play("pickup", 1.2 if player.god_mode else 0.85, -4.0)


func _on_admin_boss_pressed() -> void:
	if Game.boss_phase or (not Loadout.admin and not Loadout.trial.is_empty()):
		return
	if _pause_open:
		_toggle_pause_modal()
	Game.force_boss_phase()
	Sfx.play("explosion", 0.85, 0.0)
	_refresh_all()


func _pixel_panel(bg: Color, border: Color, _bw: int = 3, _radius: int = 8) -> StyleBoxTexture:
	return UiTheme.pixel_box(bg, border)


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
	xp_fg.bg_color = Color("ec812f")
	xp_fg.border_color = Color("ffda6c")
	xp_fg.border_width_top = 3
	xp_fg.set_corner_radius_all(0)
	var xp_bg := StyleBoxFlat.new()
	xp_bg.bg_color = Art.INK
	xp_bg.border_color = UiTheme.C_BORDER
	xp_bg.border_width_bottom = 2
	xp_bg.set_corner_radius_all(0)
	_top_xp.add_theme_stylebox_override("fill", xp_fg)
	_top_xp.add_theme_stylebox_override("background", xp_bg)
	root.add_child(_top_xp)
	_top_xp.draw.connect(func():
		for x in range(0,int(_top_xp.size.x),32):
			_top_xp.draw_rect(Rect2(x,2,2,17),Color("150f2755"))
		_top_xp.draw_rect(Rect2(0,17,_top_xp.size.x,3),Color("10091a50"))
	)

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
	_top_timer.offset_left = -90
	_top_timer.offset_right = 90
	_top_timer.offset_top = 26
	_top_timer.offset_bottom = 58
	UiTheme.apply_font(_top_timer, 20, Color(0.95, 0.95, 0.98), "semibold")
	root.add_child(_top_timer)

	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_END
	stats.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	stats.anchor_left = 1.0
	stats.anchor_right = 1.0
	stats.offset_left = -320
	stats.offset_right = -16
	stats.offset_top = 28
	stats.offset_bottom = 56
	stats.add_theme_constant_override("separation", 14)
	root.add_child(stats)

	_top_kills = Label.new()
	UiTheme.apply_font(_top_kills, 16, Color(0.95, 0.85, 0.85), "semibold")
	stats.add_child(_top_kills)
	for item in [_top_xp, _top_lv, _top_timer, stats]:
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.modulate.a = clampf(Loadout.options.hud_alpha, 0.45, 1)
	for label in [_top_timer, _top_kills]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_stylebox_override("normal", StyleBoxEmpty.new())
		label.add_theme_constant_override("outline_size", 0)
		label.add_theme_color_override("font_shadow_color", Art.INK)
		label.add_theme_constant_override("shadow_offset_x", 1)
		label.add_theme_constant_override("shadow_offset_y", 2)
	_top_timer.pivot_offset = Vector2(_top_timer.size.x * 0.5, 0)
	stats.pivot_offset = Vector2(stats.size.x, 0)
	_top_timer.scale = Vector2.ONE * strip.hud_size
	stats.scale = Vector2.ONE * strip.hud_size


func _chest_ui_visible() -> bool:
	return _chest_layer != null and is_instance_valid(_chest_layer) and _chest_layer.visible


func _build_choice_layout() -> void:
	var panel := UiTheme.modal(passive_select, 380)
	_choice_body = VBoxContainer.new()
	_choice_body.add_theme_constant_override("separation", 20)
	panel.add_child(_choice_body)
	passive_title.reparent(_choice_body, false)
	card_row.reparent(_choice_body, false)


func _build_chest_layer() -> void:
	_chest_layer = ColorRect.new()
	_chest_layer.visible = false
	_chest_layer.z_index = 45
	_chest_layer.color = UiTheme.C_DIM
	_chest_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(_chest_layer)
	var panel := UiTheme.modal(_chest_layer, 360)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 16)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(box)
	var title := Label.new()
	title.text = "보물 상자"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(title, 28, Color(1.0, 0.9, 0.62), "semibold")
	box.add_child(title)
	var art_host := Control.new()
	art_host.custom_minimum_size = Vector2(220, 168)
	art_host.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.add_child(art_host)
	_chest_art = Node2D.new()
	_chest_art.position = Vector2(110, 84)
	art_host.add_child(_chest_art)
	_ray_root = Node2D.new()
	_ray_root.z_index = 2
	_chest_art.add_child(_ray_root)
	_chest_sprite = Sprite2D.new()
	_chest_sprite.centered = true
	_chest_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chest_sprite.scale = Vector2(3.1, 3.1)
	_chest_sprite.z_index = 0
	_chest_art.add_child(_chest_sprite)
	_apply_chest_texture(false)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	box.add_child(btn_row)
	_chest_open_btn = Button.new()
	_chest_open_btn.text = "열기"
	_chest_open_btn.custom_minimum_size = Vector2(160, 48)
	UiTheme.style_cta_button(_chest_open_btn)
	_chest_open_btn.pressed.connect(_on_chest_open_pressed)
	btn_row.add_child(_chest_open_btn)
	_chest_discard_btn = Button.new()
	_chest_discard_btn.text = "버리기"
	_chest_discard_btn.visible = false
	_chest_discard_btn.custom_minimum_size = Vector2(160, 48)
	UiTheme.style_button(_chest_discard_btn, false)
	_chest_discard_btn.pressed.connect(_on_chest_discard_pressed)
	btn_row.add_child(_chest_discard_btn)
	_chest_skip_btn = Button.new()
	_chest_skip_btn.text = "버리기"
	_chest_skip_btn.visible = false
	_chest_skip_btn.custom_minimum_size = Vector2(160, 44)
	_chest_skip_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(_chest_skip_btn, false)
	_chest_skip_btn.pressed.connect(_on_chest_skip_pressed)
	_choice_body.add_child(_chest_skip_btn)


func _on_treasure_waiting() -> void:
	_reset_chest_visual()
	_chest_busy = false
	_chest_open_btn.visible = true
	_chest_open_btn.disabled = false
	_chest_open_btn.text = "열기"
	_chest_discard_btn.visible = false
	_chest_layer.visible = true


func _apply_chest_texture(opened: bool) -> void:
	if _chest_sprite == null:
		return
	var path := "res://assets/ui/chest_open.png" if opened else "res://assets/ui/chest_closed.png"
	if ResourceLoader.exists(path):
		_chest_sprite.texture = load(path)
		_chest_sprite.visible = true


func _reset_chest_visual() -> void:
	for child in _ray_root.get_children():
		child.queue_free()
	_apply_chest_texture(false)
	if _chest_sprite:
		_chest_sprite.modulate = Color.WHITE
		_chest_sprite.scale = Vector2(3.1, 3.1)


func _on_chest_open_pressed() -> void:
	if _chest_busy or player == null or not player.has_method("reveal_chest"):
		return
	_chest_busy = true
	_chest_open_btn.disabled = true
	_chest_open_btn.text = "여는 중"
	var ids: Array[String] = player.reveal_chest()
	_apply_chest_texture(true)
	_play_chest_rays(ids.size())
	if _chest_sprite:
		var pop := _chest_sprite.create_tween()
		pop.tween_property(_chest_sprite, "scale", Vector2(3.4, 3.4), 0.12)
		pop.tween_property(_chest_sprite, "scale", Vector2(3.1, 3.1), 0.16)
	await get_tree().create_timer(0.62).timeout
	if not is_instance_valid(self):
		return
	_hide_chest()
	_present_chest_cards(ids)


func _play_chest_rays(count: int) -> void:
	var n := clampi(count, 1, 3)
	var path := "res://assets/ui/chest_ray.png"
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	for i in n:
		var ang := 0.0
		if n > 1:
			ang = lerpf(-0.72, 0.72, float(i) / float(n - 1))
		if tex == null:
			continue
		var ray := Sprite2D.new()
		ray.texture = tex
		ray.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		ray.centered = true
		# 밝은 밑동이 회전 축이 되게 해서 상자 입구에서 뻗는다.
		ray.offset = Vector2(0, -float(tex.get_height()) * 0.5)
		ray.position = Vector2(0, -28)
		ray.rotation = ang
		ray.scale = Vector2(0.35, 0.12)
		ray.modulate = Color(1, 1, 1, 0)
		_ray_root.add_child(ray)
		var tw := ray.create_tween()
		tw.tween_property(ray, "scale", Vector2(2.1, 2.1), 0.34).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(ray, "modulate:a", 1.0, 0.12)


func _on_chest_skip_pressed() -> void:
	if _chest_skip_btn.disabled:
		return
	if not _chest_pick_mode:
		if player.get("lab") and player.lab.growth.can_defer():
			passive_select.hide()
			_chest_skip_btn.hide()
			_offer_ids.clear()
			player.lab.growth.defer_silver()
		return
	passive_select.visible = false
	if _chest_skip_btn:
		_chest_skip_btn.visible = false
	_chest_pick_mode = false
	for card in _card_roots:
		card.visible = true
	if player != null and player.has_method("discard_chest"):
		player.discard_chest()


func _on_chest_discard_pressed() -> void:
	_on_chest_skip_pressed()


func _hide_chest() -> void:
	if _chest_layer != null:
		_chest_layer.visible = false
	_chest_busy = false


func _build_boss_bar() -> void:
	_boss_root = Control.new()
	_boss_root.name = "BossBar"
	_boss_root.visible = false
	_boss_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_root.z_index = 12
	_boss_root.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_boss_root.offset_left = -320
	_boss_root.offset_right = 320
	_boss_root.offset_top = 58
	_boss_root.offset_bottom = 108
	root.add_child(_boss_root)

	_boss_name = Label.new()
	_boss_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_name.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_name.offset_top = 0
	_boss_name.offset_bottom = 22
	_boss_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_font(_boss_name, 16, Color(1.0, 0.82, 0.55), "semibold")
	_boss_root.add_child(_boss_name)

	_boss_bar = ProgressBar.new()
	_boss_bar.show_percentage = false
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_bar.offset_top = 24
	_boss_bar.offset_bottom = 46
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color(0.82, 0.16, 0.18)
	fill.set_content_margin_all(0)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.08, 0.05, 0.06, 0.92)
	bg.border_color = Color(0.72, 0.28, 0.26)
	bg.set_border_width_all(2)
	bg.set_content_margin_all(2)
	_boss_bar.add_theme_stylebox_override("fill", fill)
	_boss_bar.add_theme_stylebox_override("background", bg)
	_boss_root.add_child(_boss_bar)
	_boss_bar.draw.connect(_draw_boss_damage)

	_boss_hp = Label.new()
	_boss_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_boss_hp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_boss_hp.set_anchors_preset(Control.PRESET_TOP_WIDE)
	_boss_hp.offset_top = 24
	_boss_hp.offset_bottom = 46
	_boss_hp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_font(_boss_hp, 14, Color(1.0, 0.96, 0.94), "semibold")
	_boss_root.add_child(_boss_hp)


func _draw_boss_damage() -> void:
	var w := _boss_bar.size.x
	var now := _boss_bar.ratio * w
	var lag := _lag_hp / _boss_bar.max_value * w
	if lag > now:
		_boss_bar.draw_rect(Rect2(now, 3, lag-now, _boss_bar.size.y-6), Color("ffcc75"))
	for i in range(1,10):
		_boss_bar.draw_rect(Rect2(roundf(w*i/10),2,2,5),Color("391421cc"))


func _sync_boss_bar(delta := 0.0) -> void:
	if _boss_root == null:
		return
	var boss := _living_boss()
	var show := boss != null and not overlay.visible
	if _boss_root.visible != show:
		_boss_root.visible = show
	if not show:
		return
	var hp := maxf(0.0, float(boss.get("hp")))
	var max_hp := maxf(1.0, float(boss.get("max_hp")))
	_boss_bar.max_value = max_hp
	_boss_bar.value = hp
	var before := _lag_hp
	if _lag_target != boss.get_instance_id() or not Loadout.options.motion:
		_lag_target = boss.get_instance_id()
		_lag_hp = hp
	elif Game.running:
		_lag_hp = move_toward(maxf(hp,_lag_hp),hp,delta*max_hp*0.32)
	if before != _lag_hp:
		_boss_bar.queue_redraw()
	var title := str(boss.get("cultist_title"))
	if title == "":
		title = "보스"
	if _boss_name.text != title:
		_boss_name.text = title
	var hp_text := "%d / %d" % [ceili(hp), ceili(max_hp)]
	if _boss_hp.text != hp_text:
		_boss_hp.text = hp_text


func _living_boss() -> Node:
	if _boss_node != null and is_instance_valid(_boss_node) and float(_boss_node.get("hp")) > 0.0:
		return _boss_node
	_boss_node = null
	if not get_tree().has_group("boss"):
		return null
	for node in get_tree().get_nodes_in_group("boss"):
		if is_instance_valid(node) and float(node.get("hp")) > 0.0:
			_boss_node = node
			return node
	return null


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
	_reroll_btn.custom_minimum_size = Vector2(210, 44)
	_reroll_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(_reroll_btn, true)
	_reroll_btn.pressed.connect(_on_reroll_pressed)
	_choice_body.add_child(_reroll_btn)


func _on_reroll_pressed() -> void:
	if _reroll_btn.disabled or player == null or not player.has_method("reroll_offer"):
		return
	if player.reroll_offer():
		Sfx.play("pickup", 1.2, -4.0)
		_refresh_reroll_btn()


func _refresh_reroll_btn() -> void:
	if _reroll_btn == null or player == null:
		return
	var can: bool = player.can_reroll_offer()
	_reroll_btn.visible = player.choosing_passive and (can or player.offer_rerolled)
	_reroll_btn.disabled = _wait_for_release or not can
	_reroll_btn.text = "무료 다시 뽑기  ·  1회" if can else "다시 뽑기 사용 완료"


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


const CARD_WIDTH := 300
const CARD_PADDING := 15


func _make_augment_card(index: int) -> Control:
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = Vector2(CARD_WIDTH, 330)
	wrap.add_theme_stylebox_override("panel", _pixel_panel(Color(0.12, 0.09, 0.1, 0.97), Color(0.55, 0.28, 0.26), 2, 12))
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_ALL
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(_on_card_pressed.bind(index))
	btn.set_meta(&"card_button",true)
	_card_buttons.append(btn)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	wrap.add_child(v)

	var header := VBoxContainer.new()
	header.name = "CardHeader"
	header.add_theme_constant_override("separation", 4)
	v.add_child(header)
	var badge := Label.new()
	badge.name = "NewHighlight"
	badge.text = "NEW"
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_font(badge, 18, Art.GOLD, "semibold")
	badge.add_theme_constant_override("outline_size", 0)
	header.add_child(badge)
	var meta := Label.new()
	meta.name = "MetaLabel"
	meta.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	meta.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.apply_font(meta, 18, UiTheme.C_TEXT, "semibold")
	meta.add_theme_constant_override("outline_size", 0)
	header.add_child(meta)

	var icon_col := VBoxContainer.new()
	icon_col.alignment = BoxContainer.ALIGNMENT_CENTER
	icon_col.add_theme_constant_override("separation", 8)
	v.add_child(icon_col)

	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(116, 120)
	icon_frame.add_theme_stylebox_override("panel",StyleBoxEmpty.new())
	icon_col.add_child(icon_frame)
	var aura := Art.place(icon_frame,"silver")
	aura.name = "Aura"
	var icon := TextureRect.new()
	icon.name = "Icon"
	icon.custom_minimum_size = Vector2(98, 98)
	icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon_frame.add_child(icon)
	var gems := _make_gem_row()
	icon_col.add_child(gems)
	# The full-card button receives pointer events, even over its gems.
	btn.gui_input.connect(_card_gem_input.bind(btn, gems))

	var details := VBoxContainer.new()
	details.size_flags_vertical = Control.SIZE_EXPAND_FILL
	details.alignment = BoxContainer.ALIGNMENT_CENTER
	details.add_theme_constant_override("separation", 10)
	v.add_child(details)
	var title_l := Label.new()
	title_l.name = "TitleLabel"
	EffectTips.watch(title_l)
	title_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(title_l, 20, UiTheme.C_TEXT, "semibold")
	title_l.add_theme_constant_override("outline_size", 0)
	details.add_child(title_l)

	var desc := Label.new()
	desc.name = "DescLabel"
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.apply_font(desc, 17, UiTheme.C_TEXT)
	details.add_child(desc)
	var change := VBoxContainer.new()
	change.name = "Changes"
	change.add_theme_constant_override("separation",2)
	details.add_child(change)

	var back := Art.place(wrap,"card_back")
	back.name = "CardBack"
	back.hide()

	# Keep the whole card clickable, including the icon and labels.
	var hover := StyleBoxFlat.new()
	hover.bg_color = Color("ffc57612")
	hover.anti_aliasing = false
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", hover)
	wrap.add_child(btn)
	for event in [btn.mouse_entered,btn.mouse_exited,btn.focus_entered,btn.focus_exited]:
		event.connect(_lift_card.bind(wrap,btn),CONNECT_DEFERRED)
	return wrap


func _lift_card(card: Control,btn: Button) -> void:
	if btn.disabled or not card.is_visible_in_tree():
		return
	var raised := btn.has_focus() or btn.is_hovered()
	card.pivot_offset = Vector2(card.size.x/2,card.size.y)
	var old: Tween = card.get_meta("lift") if card.has_meta("lift") else null
	if old:
		old.kill()
	var lift := card.create_tween()
	card.set_meta("lift",lift)
	var target := 1.024 if raised and Loadout.options.motion else 1.0
	lift.tween_property(card,"scale",Vector2.ONE*target,0.11).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)


# 한글이 한두 글자만 다음 줄로 밀리면, 두 줄에 들어가는 어절 경계에서 나눈다.
func _wrap_card_text(label: Label, text: String, width := CARD_WIDTH - 2 * CARD_PADDING) -> String:
	# 발동 조건과 페널티를 나눠 쓴 카드는 각 줄 안에서만 자동 줄바꿈한다.
	if text.contains("\n"):
		var rows := PackedStringArray()
		for row in text.split("\n"):
			rows.append(_wrap_card_text(label, row, width))
		return "\n".join(rows)
	var font := label.get_theme_font("font")
	var size := label.get_theme_font_size("font_size")
	if font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x <= width:
		return text
	var best := text
	var shortest := float(width + 1)
	for i in text.length():
		if text[i] != " ":
			continue
		var left := text.left(i)
		var right := text.substr(i + 1)
		var longest := maxf(font.get_string_size(left, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x,
			font.get_string_size(right, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x)
		if longest < shortest:
			shortest = longest
			best = left + "\n" + right
	if best == text:
		# 세 줄 이상인 시너지 설명은 숫자와 어절을 보존해 나눈다.
		var lines := PackedStringArray()
		var line := ""
		for word in text.split(" "):
			var joined := word if line.is_empty() else line+" "+word
			if not line.is_empty() and font.get_string_size(joined,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x > width:
				lines.append(line)
				line = word
			else:
				line = joined
		lines.append(line)
		return "\n".join(lines)
	return best


func _card_changes(card: Control, values: String, color: Color) -> void:
	var box: VBoxContainer = card.find_child("Changes",true,false)
	_free_children(box)
	box.visible = not values.is_empty()
	if not box.visible:
		return
	_weapon_card_line(box,values,17,color)


# 뒷면에서 앞면으로 한 번 회전한다. 모든 카드가 열린 뒤에만 입력을 받는다.
const FLIP_TIME := 0.38
const FLIP_GAP := 0.06
const FLIP_LEAD := 0.06
const REDUCED_MOTION_GUARD := 0.20


func _start_deal() -> void:
	_deal_elapsed = 0.0
	_deal_length = FLIP_LEAD + FLIP_TIME + FLIP_GAP * (_offer_ids.size()-1) if Loadout.options.motion else REDUCED_MOTION_GUARD
	_wait_for_release = true
	_chest_skip_btn.disabled = true
	for i in _card_roots.size():
		var card := _card_roots[i]
		var lift: Tween = card.get_meta("lift") if card.has_meta("lift") else null
		if lift:
			lift.kill()
		_card_buttons[i].disabled = true
		card.scale = Vector2.ONE
		card.modulate = Color.WHITE
		card.get_node("CardBack").visible = Loadout.options.motion and card.visible
	_refresh_reroll_btn()


func _advance_deal(delta: float) -> void:
	if not passive_select.visible:
		return
	if _deal_elapsed >= 0.0:
		_deal_elapsed += delta
		if Loadout.options.motion:
			for i in _offer_ids.size():
				var card := _card_roots[i]
				var t := clampf((_deal_elapsed-FLIP_LEAD-i*FLIP_GAP)/FLIP_TIME,0.0,1.0)
				var width := absf(cos(PI*t))
				card.pivot_offset = card.size*0.5
				card.scale = Vector2(maxf(width,0.018),1.0+0.04*(1.0-width))
				card.get_node("CardBack").visible = t < 0.5
				var shade := 0.63+0.37*width
				card.modulate = Color(shade,shade,shade)
		if _deal_elapsed < _deal_length:
			return
		_deal_elapsed = -1.0
	# 회전 중 누른 클릭이나 직전에 쏘던 사격의 버튼 해제는 선택으로 처리하지 않는다.
	if _wait_for_release and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_action_pressed("ui_accept"):
		_wait_for_release = false
		_chest_skip_btn.disabled = false
		_refresh_reroll_btn()
		for i in _card_buttons.size():
			var button := _card_buttons[i]
			button.disabled = false
			if button.is_hovered() or button.has_focus():
				_lift_card(_card_roots[i],button)


func _release_glow(card: Control) -> void:
	if not Loadout.options.motion or Loadout.options.low or card.size.x<=0:
		return
	var glow := ColorRect.new()
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	glow.color = Color(Art.GOLD,0.28)
	glow.z_index = 39
	root.add_child(glow)
	glow.global_position = card.global_position
	glow.size = card.size
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://scripts/card_dissolve.gdshader")
	glow.material = mat
	var t := glow.create_tween()
	t.tween_method(func(a): mat.set_shader_parameter("fade",a),0.0,1.0,0.21)
	t.tween_callback(glow.queue_free)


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
	if _top_xp:
		_top_xp.max_value = maxf(1.0, float(player.xp_to_next))
		_top_xp.value = float(player.xp)
	if _top_lv:
		if _shown_level>0 and player.level>_shown_level and Loadout.options.motion:
			_top_xp.self_modulate = Color(2,1.75,1.3)
			_top_xp.create_tween().tween_property(_top_xp,"self_modulate",Color.WHITE,0.45)
		_shown_level = player.level
		_top_lv.text = "Lv %d" % int(player.level)
	var t: int = int(Game.elapsed)
	if _top_timer:
		if Game.boss_phase:
			_top_timer.text = "BOSS %02d:%02d" % [t / 60, t % 60]
		else:
			_top_timer.text = "%02d : %02d" % [t / 60, t % 60]
	if _top_kills:
		_top_kills.text = tr("처치")+" %d" % Game.kills


func _build_hurt_vignette() -> void:
	var shader := Shader.new()
	shader.code = "shader_type canvas_item;\nuniform float amount = 0.0;\nvoid fragment() {\n\tvec2 p = abs(UV - vec2(0.5)) * 2.0;\n\tfloat edge = max(p.x, p.y);\n\tfloat vig = smoothstep(0.62, 1.0, edge);\n\tCOLOR = vec4(0.75, 0.02, 0.03, vig * amount);\n}\n"
	_hurt_mat = ShaderMaterial.new()
	_hurt_mat.shader = shader
	_hurt_vig = ColorRect.new()
	_hurt_vig.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hurt_vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hurt_vig.z_index = -5
	_hurt_vig.visible = false
	_hurt_vig.material = _hurt_mat
	root.add_child(_hurt_vig)
	root.move_child(_hurt_vig, 0)


func _note_hurt_vignette() -> void:
	if player == null or not is_instance_valid(player):
		return
	var hp := float(player.get("hp"))
	if Loadout.options.flash and _seen_hp >= 0.0 and hp < _seen_hp - 0.01:
		_hurt_alpha = 0.42
		if _hurt_vig != null:
			_hurt_vig.visible = true
		if _hurt_mat != null:
			_hurt_mat.set_shader_parameter("amount", _hurt_alpha)
	_seen_hp = hp


func _tick_hurt_vignette(delta: float) -> void:
	if _hurt_alpha <= 0.0 or _hurt_mat == null:
		return
	_hurt_alpha = maxf(0.0, _hurt_alpha - delta * 1.15)
	_hurt_mat.set_shader_parameter("amount", _hurt_alpha)
	if _hurt_alpha <= 0.0 and _hurt_vig != null:
		_hurt_vig.visible = false


func _refresh_all(_arg: Variant = null) -> void:
	_note_hurt_vignette()
	_refresh_text()
	_refresh_reroll_btn()
	if _pause_open:
		_refresh_pause_modal()


func _build_pause_modal() -> void:
	_pause_layer = ColorRect.new()
	_pause_layer.visible = false
	_pause_layer.z_index = 28
	_pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_layer.color = UiTheme.C_DIM
	root.add_child(_pause_layer)
	_pause_panel = UiTheme.modal(_pause_layer, 672)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	_pause_panel.add_child(body)
	var heading := Label.new()
	heading.text = "일시정지"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(heading, 26, UiTheme.C_TEXT, "semibold")
	body.add_child(heading)

	# Main: left combat stats, right weapons/supports
	var main_row := HBoxContainer.new()
	main_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_row.add_theme_constant_override("separation", 12)
	body.add_child(main_row)

	var combat_panel := PanelContainer.new()
	combat_panel.custom_minimum_size = Vector2(240, 0)
	combat_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	UiTheme.apply_slot(combat_panel)
	main_row.add_child(combat_panel)
	var combat_col := VBoxContainer.new()
	combat_col.add_theme_constant_override("separation", 12)
	combat_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	combat_col.alignment = BoxContainer.ALIGNMENT_CENTER
	combat_panel.add_child(combat_col)
	_pause_stats = VBoxContainer.new()
	_pause_stats.add_theme_constant_override("separation", 7)
	combat_col.add_child(_pause_stats)
	_pause_combat_stats = VBoxContainer.new()
	_pause_combat_stats.add_theme_constant_override("separation", 7)
	_pause_combat_stats.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_pause_combat_stats.alignment = BoxContainer.ALIGNMENT_CENTER
	combat_col.add_child(_pause_combat_stats)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 10)
	main_row.add_child(right_col)

	_pause_weapon_row = HBoxContainer.new()
	_pause_weapon_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_pause_weapon_row.add_theme_constant_override("separation", 10)
	_pause_passive_row = GridContainer.new()
	_pause_passive_row.columns = 2
	_pause_passive_row.add_theme_constant_override("h_separation", 10)
	_pause_passive_row.add_theme_constant_override("v_separation", 10)
	for slots in [_pause_weapon_row, _pause_passive_row]:
		var label := Label.new()
		label.text = "장착 무기" if slots == _pause_weapon_row else "지원 장비"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		UiTheme.apply_font(label, 17, UiTheme.C_ACCENT, "semibold")
		right_col.add_child(label)
		slots.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		right_col.add_child(slots)

	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 10)
	body.add_child(btn_row)

	var resume_btn := Button.new()
	resume_btn.text = "계속하기"
	resume_btn.custom_minimum_size = Vector2(130, 42)
	UiTheme.style_cta_button(resume_btn)
	resume_btn.pressed.connect(func() -> void:
		if _pause_open:
			_toggle_pause_modal()
	)
	btn_row.add_child(resume_btn)

	UI.button(btn_row,"무기 상세",_weapon_sheet)
	var settings_btn := Button.new()
	settings_btn.text = "설정"
	settings_btn.custom_minimum_size = Vector2(120, 42)
	UiTheme.style_button(settings_btn, false)
	settings_btn.pressed.connect(_open_settings_modal)
	btn_row.add_child(settings_btn)
	if Loadout.records_enabled():
		UI.button(btn_row,"저장 후 나가기",_suspend)

	var menu_btn := Button.new()
	menu_btn.name = "PauseMainMenu"
	menu_btn.text = "메인 메뉴"
	menu_btn.custom_minimum_size = Vector2(130, 42)
	UiTheme.style_button(menu_btn, false)
	menu_btn.pressed.connect(_go_menu, CONNECT_DEFERRED)
	btn_row.add_child(menu_btn)

	_pause_help = Label.new()
	_pause_help.text = _pause_shortcuts()
	_pause_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(_pause_help, 13, Color(0.8, 0.68, 0.62), "medium")
	body.add_child(_pause_help)

	_build_pause_tip_layer()
	_build_gem_balloon()


func _build_gem_balloon() -> void:
	_gem_balloon = PanelContainer.new()
	_gem_balloon.visible = false
	_gem_balloon.z_index = 60
	_gem_balloon.mouse_filter = Control.MOUSE_FILTER_STOP
	_gem_balloon.custom_minimum_size.x = 370
	_gem_balloon.add_theme_stylebox_override(
		"panel",
		UiTheme.pixel_box(Color("1c1419"), Color("dc9657"), 16, 14)
	)
	root.add_child(_gem_balloon)
	_pause_layer.visibility_changed.connect(_hide_gem_balloon)
	passive_select.visibility_changed.connect(_hide_gem_balloon)
	_gem_balloon_list = VBoxContainer.new()
	_gem_balloon_list.add_theme_constant_override("separation", 6)
	_gem_balloon_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gem_balloon.add_child(_gem_balloon_list)


func _hide_gem_balloon() -> void:
	_gem_anchor = null
	if _gem_balloon != null:
		_gem_balloon.visible = false


func _card_gem_input(event: InputEvent, button: Button, gems: Control) -> void:
	if button.disabled or not event is InputEventMouseMotion:
		return
	if gems.is_visible_in_tree() and gems.get_global_rect().has_point(button.get_global_transform() * event.position):
		_show_gem_balloon(gems)


func _show_gem_balloon(gems: Control) -> void:
	if _gem_anchor == gems or not gems.has_meta("gem_owner"):
		return
	_gem_anchor = gems
	var owner: Dictionary = gems.get_meta("gem_owner")
	var rows := _gem_rows_for(owner)
	_free_children(_gem_balloon_list)
	var title := _weapon_meta_title_for(owner.id, "") if owner.kind == "weapon" else _support_meta_title(owner.id, "")
	var header := UI.row(_gem_balloon_list)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UI.label(header, title, 20).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.label(header, "획득한 증강", 16, Art.GOLD)
	if rows.is_empty():
		UI.label(_gem_balloon_list, "아직 획득한 증강이 없습니다.", 16, UiTheme.C_MUTED)
	var stats_started := false
	for item in rows:
		if item.has("tier"):
			var line := UI.row(_gem_balloon_list)
			line.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var gem := _make_gem_icon(20)
			gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_set_gem_icon(gem, true, item.tier)
			line.add_child(gem)
			UI.label(line, item.text, 17, AugmentCatalog.band_star_color(item.tier))
			# Give wrapping a real width on its first measurement, before the
			# container layout pass. Otherwise each glyph starts on its own line.
			var desc := UI.label(_gem_balloon_list, item.desc, 16, UiTheme.C_MUTED, true)
			desc.size.x = _gem_balloon.custom_minimum_size.x - 32.0
			desc.text = _wrap_card_text(desc, tr(item.desc), int(desc.size.x))
		else:
			if not stats_started:
				UI.label(_gem_balloon_list, "능력치 합계", 16, Art.GOLD)
				stats_started = true
			var stat := UI.row(_gem_balloon_list)
			stat.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UI.label(stat, item.label, 16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			UI.label(stat, item.value, 16, Art.GOOD)
	_gem_balloon.move_to_front()
	_gem_balloon.visible = true
	_place_gem_balloon()


func _place_gem_balloon() -> void:
	if not is_instance_valid(_gem_anchor) or not _gem_anchor.is_visible_in_tree():
		_hide_gem_balloon()
		return
	# Late font wrapping, card lift and window resizing all affect the final bounds.
	_gem_balloon.reset_size()
	var area := root.size - Vector2(16, 16)
	var rect := _gem_anchor.get_global_rect()
	rect.position -= root.global_position
	var fit := minf(1.0, minf(area.x / _gem_balloon.size.x, area.y / _gem_balloon.size.y))
	_gem_balloon.scale = Vector2.ONE * fit
	var extent := _gem_balloon.size * fit
	var x := rect.end.x + 18.0
	if x + extent.x > root.size.x - 8.0:
		x = rect.position.x - extent.x - 18.0
	var y := rect.get_center().y - extent.y * 0.5
	_gem_balloon.position = Vector2(x, y).round().clamp(Vector2(8, 8), root.size - extent - Vector2(8, 8))
	# 젬에서 설명으로 건너가는 동안 두 영역 사이의 간격도 유지한다.
	var bubble := _gem_balloon.get_global_rect()
	var anchor := _gem_anchor.get_global_rect()
	var pointer := root.get_global_mouse_position()
	var bridge := anchor.grow_individual(20,0,20,0)
	if not bridge.has_point(pointer) and not bubble.has_point(pointer):
		_hide_gem_balloon()


func _build_pause_tip_layer() -> void:
	_pause_tip_layer = ColorRect.new()
	_pause_tip_layer.visible = false
	_pause_tip_layer.z_index = 40
	_pause_tip_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pause_tip_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	_pause_tip_layer.color = Color(0.02, 0.01, 0.03, 0.72)
	_pause_tip_layer.gui_input.connect(func(ev: InputEvent) -> void:
		if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
			_hide_pause_tip()
	)
	_pause_layer.add_child(_pause_tip_layer)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pause_tip_layer.add_child(center)

	var tip := PanelContainer.new()
	tip.custom_minimum_size.x = 480
	tip.mouse_filter = Control.MOUSE_FILTER_STOP
	UiTheme.apply_panel(tip)
	center.add_child(tip)
	tip.add_to_group("modal_focus")
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	tip.add_child(col)

	_pause_tip_title = Label.new()
	_pause_tip_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_tip_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(_pause_tip_title, 20, Color(0.96, 0.88, 0.8), "semibold")
	col.add_child(_pause_tip_title)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0, 44)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)

	_pause_tip_list = VBoxContainer.new()
	_pause_tip_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pause_tip_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_pause_tip_list)
	_pause_tip_list.minimum_size_changed.connect(func() -> void:
		scroll.custom_minimum_size.y = clampf(_pause_tip_list.get_combined_minimum_size().y, 44, 368)
	)

	var close := Button.new()
	close.text = "닫기"
	close.custom_minimum_size = Vector2(120, 40)
	UiTheme.style_button(close, true)
	close.pressed.connect(_hide_pause_tip)
	col.add_child(close)


func _build_settings_modal() -> void:
	_settings_layer = ColorRect.new()
	_settings_layer.visible = false
	_settings_layer.z_index = 35
	_settings_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_settings_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(_settings_layer)
	_settings_layer.visibility_changed.connect(_sync_keys)
	preload("res://scripts/audio_settings.gd").build(_settings_layer)


func _pause_shortcuts() -> String:
	return "Esc  계속하기   %s  무기 전환   %s  상호작용   ·   보석에 마우스를 올려 증강 확인" % [
		Loadout.key_name("weapon_next"), Loadout.key_name("active_item")
	]


func _sync_keys() -> void:
	var move := ""
	for action in ["move_up","move_left","move_down","move_right"]:
		move += Loadout.key_name(action)
	var dash := "대시 사용 불가" if Loadout.trial == "grounded" else Loadout.key_name("dash")+" 대시"
	help_label.hide()
	help_label.text = "%s 이동  |  마우스 조준/공격  |  %s 재장전  |  %s  |  Esc 일시정지" % [move,Loadout.key_name("reload"),dash]
	if _pause_help != null:
		_pause_help.text = _pause_shortcuts()


func _open_settings_modal() -> void:
	if _settings_layer == null:
		_build_settings_modal()
	_settings_layer.visible = true
	Sfx.ensure_web_unlocked()


func _refresh_pause_modal() -> void:
	if _pause_stats == null or player == null or not is_instance_valid(player):
		return
	_hide_gem_balloon()
	var t: int = int(Game.elapsed)
	_pause_help.text = _pause_shortcuts()
	if player.synergy.equipped():
		var combo: Dictionary = SynergyCatalog.data.combos[player.synergy.key()]
		EffectTips.watch(_pause_help,player.synergy.grade())
		_pause_help.text = "%s 시너지    %s  ·  %s    /    무기 상세에서 효과 확인" % [SynergyCatalog.TIERS[player.synergy.grade()],combo.name,combo.skill]
	var band: String = "silver"
	if player.has_method("current_meta_band"):
		band = str(player.call("current_meta_band"))
	_free_children(_pause_stats)
	var info_title := Label.new()
	info_title.text = "정보"
	info_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(info_title, 18, Color(1.0, 0.82, 0.55), "semibold")
	_pause_stats.add_child(info_title)
	var info_rows: Array = [
		["레벨", "%d" % int(player.level)],
		["처치", "%d" % Game.kills],
		["웨이브", "%d" % Game.wave],
		["시간", "%02d:%02d" % [t / 60, t % 60]],
		["증강", "%d / 3" % player.augments.size()] if player.get("lab") else ["메타", AugmentCatalog.band_short(band)],
	]
	if not player.blessings.is_empty():
		var blessings := []
		for id in player.blessings:
			blessings.append("%s × %d" % [AugmentCatalog.get_by_id(id).name,player.blessings[id]])
		var view := UI.button(_pause_stats,"태양의 축복   ·   %d종" % blessings.size(),_show_blessings.bind(blessings))
		view.custom_minimum_size.y = 30
	for row in info_rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var k := Label.new()
		k.text = str(row[0])
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.apply_font(k, 15, Color(0.82, 0.72, 0.66), "medium")
		var v := Label.new()
		v.text = str(row[1])
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiTheme.apply_font(v, 15, UiTheme.C_TEXT, "semibold")
		line.add_child(k)
		line.add_child(v)
		_pause_stats.add_child(line)
	_refresh_pause_combat_stats()
	if _pause_weapon_row != null:
		_free_children(_pause_weapon_row)
		var active_slot := int(player.get("active_weapon_slot")) if player.get("active_weapon_slot") != null else 0
		for slot_i in range(2):
			var wid := ""
			if player.has_method("weapon_slot_id"):
				wid = str(player.call("weapon_slot_id", slot_i))
			elif slot_i == 0:
				wid = str(player.weapon_id)
			if wid == "":
				var empty := _empty_bundle_slot("빈 무기 칸")
				empty.modulate = Color(1, 1, 1, 0.78)
				_pause_weapon_row.add_child(empty)
				continue
			var wband := band
			if player.has_method("weapon_meta_band_for"):
				wband = str(player.call("weapon_meta_band_for", wid))
			var wfills: Array = [0, 0, 0]
			if player.has_method("weapon_band_fills_for"):
				wfills = player.call("weapon_band_fills_for", wid) as Array
			elif player.has_method("weapon_band_fills") and slot_i == active_slot:
				wfills = player.call("weapon_band_fills") as Array
			var wtitle := _weapon_meta_title_for(wid, wband)
			var slot := _make_bundle_slot(
				"weapon:%s" % _weapon_icon_id(wid),
				wband,
				wfills,
				wtitle,
				_show_weapon_detail.bind(wid),
				118.0,
				{"kind": "weapon", "id": wid}
			)
			if slot_i == active_slot:
				slot.modulate = Color(1.05, 1.02, 1.0, 1.0)
			else:
				slot.modulate = Color(0.85, 0.85, 0.88, 0.92)
			_pause_weapon_row.add_child(slot)
	if _pause_passive_row != null:
		_free_children(_pause_passive_row)
		var owned_supports: Array = []
		for id in player.passives.keys():
			owned_supports.append(str(id))
		for slot_i in range(AugmentCatalog.PASSIVE_SLOT_LIMIT):
			if slot_i < owned_supports.size():
				var sid := str(owned_supports[slot_i])
				var sband := "silver"
				if player.has_method("_support_band_for"):
					sband = str(player.call("_support_band_for", sid))
				var sfills: Array = [0, 0, 0]
				if player.has_method("support_band_fills"):
					sfills = player.call("support_band_fills", sid) as Array
				var stitle := _support_meta_title(sid, sband)
				_pause_passive_row.add_child(
					_make_bundle_slot(
						sid,
						sband,
						sfills,
						stitle,
						_show_support_detail.bind(sid),
						118.0,
						{"kind": "support", "id": sid}
					)
				)
			else:
				var empty2 := _empty_bundle_slot("빈 지원 칸 %d" % (slot_i + 1))
				empty2.modulate = Color(1, 1, 1, 0.78)
				_pause_passive_row.add_child(empty2)


func _refresh_pause_combat_stats() -> void:
	if _pause_combat_stats == null:
		return
	_free_children(_pause_combat_stats)
	var title := Label.new()
	title.text = "능력치"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(title, 18, Color(1.0, 0.82, 0.55), "semibold")
	_pause_combat_stats.add_child(title)
	var snap: Dictionary = {}
	if player != null and player.has_method("get_pause_combat_stats"):
		snap = player.call("get_pause_combat_stats") as Dictionary
	var rows: Array = [
		["최대체력", "%d" % int(snap.get("max_hp", 0))],
		["회복", "+%.1f/Lv" % float(snap.get("recovery", 0))],
		["이동속도", "%d" % int(round(float(snap.get("move_speed", 0.0))))],
		["피해량", "%+d%%" % int(round(float(snap.get("damage_pct", 0.0)) * 100.0))],
		["공격범위", "%+d%%" % int(round(float(snap.get("range_pct", 0.0)) * 100.0))],
		["쿨타임", "%.2fs" % float(snap.get("cooldown", 0.0))],
	]
	for row in rows:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		var k := Label.new()
		k.text = str(row[0])
		k.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.apply_font(k, 15, Color(0.82, 0.72, 0.66), "medium")
		var v := Label.new()
		v.text = str(row[1])
		v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		UiTheme.apply_font(v, 15, UiTheme.C_TEXT, "semibold")
		line.add_child(k)
		line.add_child(v)
		_pause_combat_stats.add_child(line)


func _weapon_meta_title(band: String) -> String:
	return _weapon_meta_title_for(str(player.weapon_id), band)


func _weapon_icon_id(wid: String) -> String:
	if wid == "assault_rifle" and player.weapon_augments_for(wid).has("mg_gatling"):
		return "machine_gun"
	return wid


func _show_swap(previous: String,current: String) -> void:
	if player.get("lab"):
		return
	weapon_swap.play(_weapon_icon_id(previous),_weapon_icon_id(current))


func _weapon_meta_title_for(wid: String, _band: String) -> String:
	if _weapon_icon_id(wid) == "machine_gun":
		return AugmentCatalog.get_by_id("mg_gatling").name
	var wdef: Dictionary = WeaponCatalog.get_by_id(wid)
	return str(wdef.get("name", wid))


func _support_meta_title(support_id: String, _band: String) -> String:
	var sdef: Dictionary = AugmentCatalog.get_by_id(support_id)
	return str(sdef.get("name", support_id))


func _admin_force_level_up() -> void:
	if player == null or not is_instance_valid(player):
		return
	if not player.has_method("add_xp"):
		return
	var need := maxi(1, int(player.xp_to_next) - int(player.xp))
	if _pause_open:
		_toggle_pause_modal()
	player.add_xp(need)


func _stat_label_for(stat_id: String, support_id: String = "") -> String:
	match stat_id:
		"stat_damage", "dmg":
			return "피해량"
		"stat_aspeed":
			return "공격 속도"
		"stat_ammo":
			return "장탄수"
		"stat_reload":
			return "재장전 시간"
		"stat_range":
			return "사거리·범위"
		"area":
			return "공격 범위"
		"stat_crit_dmg":
			return "치명타 배율"
		"cd":
			if AugmentCatalog.support_uses_shot_interval(support_id):
				return "발동 간격"
			if not AugmentCatalog.support_has_cooldown(support_id):
				return "사격 간격"
			return "쿨타임"
		_:
			return stat_id


func _interval_card(support_id: String, pick_pct: float) -> Dictionary:
	var before: Dictionary = player.shot_interval_state(support_id)
	var after: Dictionary = player.shot_interval_state(support_id, pick_pct)
	var title := "발동 간격 단축"
	var desc := "%d발마다 발동" % after.every
	if before.every == after.every:
		# 저연사 무기는 단축분을 모아야 실제 발사 횟수가 줄어드는 경우가 있다.
		if before.overflow == after.overflow:
			return {"title": title, "desc": "단축분 누적 (현재 %d발)" % after.every}
		title = "화력 증가"
		desc = "%d발마다 발동" % after.every
	if after.overflow > before.overflow:
		var step := AugmentCatalog.stat_bonus_pct("silver") * 100.0
		desc += ", 화력 +%d%%" % roundi((after.overflow-before.overflow)*step)
	return {"title": title, "desc": desc}


func _interval_owned_text(support_id: String, cd_bonus: float) -> String:
	var state: Dictionary = player.shot_interval_state(support_id)
	if state.overflow <= 0:
		return "%d발 · 기본 -%d발" % [state.every, AugmentCatalog.shot_interval_cut(cd_bonus)]
	var dmg := roundi(state.overflow * AugmentCatalog.stat_bonus_pct("silver") * 100.0)
	return "%d발 · 초과 피해 +%d%%" % [state.every, dmg]


func _stat_value(key: String, id: String, bonus: float) -> String:
	match key:
		"stat_ammo":
			return "+%d발" % roundi(bonus * 100)
		"stat_crit_dmg":
			return "×%.2f" % (1.75 + bonus * 5.0)
		"stat_reload":
			return "-%d%%" % roundi(bonus * 100)
		"cd":
			if AugmentCatalog.support_uses_shot_interval(id):
				return _interval_owned_text(id,bonus)
			var extra: float = player.support_cd_overflow(id)
			if extra > 0.00001:
				return "-%d%% · 초과 피해 +%s%%" % [roundi(AugmentCatalog.SUPPORT_CD_CAP*100),String.num(extra * 100,2).trim_suffix(".0")]
			return "-%d%%" % roundi(bonus * 100)
		_:
			return "+%d%%" % roundi(bonus * 100)


func _gem_rows_for(owner: Dictionary) -> Array:
	if not is_instance_valid(player) or owner.get("id", "") == "":
		return []
	var id := str(owner.id)
	var weapon: bool = owner.kind == "weapon"
	var traits: Array = player.weapon_meta_entries(id) if weapon else player.support_meta_entries(id)
	var rows := []
	for entry in traits:
		rows.append({
			"tier": entry.tier, "desc": entry.desc,
			"text": "%s  ·  %s" % [tr(AugmentCatalog.band_short(entry.tier)), tr(entry.name)],
		})
	# The current tier's gem slots reset on promotion. These totals retain all
	# earlier picks, including multiple rolls of the same stat in one tier.
	var bonuses: Dictionary = player.weapon_stats_for(id).bonus if weapon else player.support_stat_bonus.get(id, {})
	var keys := AugmentCatalog.WEAPON_STAT_IDS if weapon else AugmentCatalog.SUPPORT_STAT_KEYS
	for key in keys:
		var bonus := float(bonuses.get(key, 0.0))
		if bonus <= 0:
			continue
		var value := _stat_value(key,id,bonus)
		rows.append({"label": _stat_label_for(key, id), "value": value})
	return rows


func _make_band_gem_row(filled: int, band: String, owner: Dictionary = {}) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.name = "GemRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_theme_constant_override("separation", 6)
	if not owner.is_empty():
		row.set_meta("gem_owner", owner)
		row.mouse_entered.connect(_show_gem_balloon.bind(row))
	for i in range(1 if player.get("lab") else 4):
		var icon := _make_gem_icon(26.0)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_set_gem_icon(icon, i < filled, band, false)
		row.add_child(icon)
	return row


func _empty_bundle_slot(caption: String) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(142, 126)
	UiTheme.apply_slot(panel)
	var label := Label.new()
	label.text = caption
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	UiTheme.apply_font(label, 16, UiTheme.C_MUTED)
	panel.add_child(label)
	return panel


func _make_bundle_slot(
	id: String,
	current_band: String,
	fills: Array,
	display_title: String = "",
	on_click: Callable = Callable(),
	size_px: float = 168.0,
	gem_owner: Dictionary = {}
) -> PanelContainer:
	var border := Color(0.7, 0.72, 0.78)
	match current_band:
		"gold":
			border = Color(0.9, 0.65, 0.2)
		"prism":
			border = Color(0.7, 0.45, 0.9)
		"weapon":
			border = Color(0.85, 0.3, 0.3)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(size_px, size_px)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.add_theme_stylebox_override(
		"panel",
		_pixel_panel(Color(0.12, 0.09, 0.1, 0.92), border, 2, 12)
	)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_theme_constant_override("separation", 4 if size_px < 140.0 else 6)
	panel.add_child(col)
	var icon_box := size_px * 0.46
	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(icon_box, icon_box)
	icon_frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	icon_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_frame.add_theme_stylebox_override(
		"panel",
		_pixel_panel(Color(0.07, 0.05, 0.06, 0.95), Color(0.38, 0.22, 0.2), 2, 10)
	)
	col.add_child(icon_frame)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(icon_box - 10.0, icon_box - 10.0)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = AugmentCatalog.icon_texture(id) if not id.is_empty() else null
	icon_frame.add_child(icon)
	var title := Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if display_title != "":
		title.text = display_title
	else:
		title.text = str(AugmentCatalog.get_by_id(id).get("name", id))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	UiTheme.apply_font(title, 12 if size_px < 140.0 else 13, UiTheme.C_TEXT, "semibold")
	col.add_child(title)
	var band := current_band if current_band in AugmentCatalog.BANDS else "silver"
	var bi := AugmentCatalog.BANDS.find(band)
	var n := int(fills[bi]) if bi >= 0 and bi < fills.size() else 0
	var gems := _make_band_gem_row(n, band, gem_owner)
	if player.get("lab"):
		_set_gem_icon(gems.get_child(0),fills[0] > 0,"silver",false)
		for i in [1,2]:
			var gem := _make_gem_icon(26.0)
			_set_gem_icon(gem,fills[i]>0,AugmentCatalog.BANDS[i],false)
			gems.add_child(gem)
	col.add_child(gems)
	if on_click.is_valid():
		panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		panel.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				on_click.call()
		)
	return panel


func _hide_pause_tip() -> void:
	if _pause_tip_layer != null:
		_pause_tip_layer.visible = false


func _show_pause_tip(title_text: String, entries: Array) -> void:
	_hide_gem_balloon()
	if _pause_tip_layer == null or _pause_tip_title == null or _pause_tip_list == null:
		return
	_pause_tip_title.text = title_text
	_free_children(_pause_tip_list)
	if entries.is_empty():
		_add_tip_entry("선택한 성흔이 없습니다.", "", UiTheme.C_MUTED, false)
	else:
		for entry in entries:
			var e: Dictionary = entry
			_add_tip_entry(
				str(e.get("title", "")),
				str(e.get("icon", "")),
				AugmentCatalog.band_star_color(str(e.get("tier", "silver"))),
				true
			)
			var desc := str(e.get("desc", ""))
			if desc != "":
				_add_tip_entry(desc, "", UiTheme.C_MUTED, false, e.get("grade",-1))
	_pause_tip_layer.visible = true


func _add_tip_entry(text: String, icon_id: String, color: Color, bold: bool, grade := -1) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if icon_id != "":
		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(28, 28)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.texture = AugmentCatalog.icon_texture(icon_id)
		row.add_child(icon)
	var lab := Label.new()
	lab.text = text
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_font(lab, 15 if bold else 13, color, "semibold" if bold else "medium")
	if not bold:
		EffectTips.watch(lab,grade)
	row.add_child(lab)
	_pause_tip_list.add_child(row)


func _show_weapon_detail(wid: String) -> void:
	if player == null or wid == "":
		return
	var title := _weapon_meta_title_for(wid,"")
	var entries: Array = []
	var note := UI.weapon_summary(wid)
	var augs: Dictionary = {}
	if player.has_method("weapon_augments_for"):
		augs = player.call("weapon_augments_for", wid) as Dictionary
	var in_lab: bool = player.get("lab") and wid in player.lab.Cards.WEAPONS
	if in_lab:
		note = player.lab.Cards.innate(wid,augs.keys())
	if note != "":
		var grade: int = player.synergy.grade() if player.synergy.equipped() else 0
		entries.append({"title": "기본", "desc": note, "tier": "weapon", "icon": "weapon:%s" % _weapon_icon_id(wid), "grade": grade})
	var band := "silver"
	if player.has_method("weapon_meta_band_for"):
		band = str(player.call("weapon_meta_band_for", wid))
	entries.append({
		"title": "정지 / 이동" if player.get("lab") else "현재 티어 - %s" % AugmentCatalog.band_short(band),
		"desc": "  /  ".join(player.lab.Cards.stances(wid,augs.keys())) if in_lab else "이 슬롯의 메타 진행 상태입니다.",
		"tier": band,
		"icon": "weapon:%s" % _weapon_icon_id(wid),
	})
	var ordered := _sort_ids_by_band(augs.keys(), "augment")
	for aid in ordered:
		var def: Dictionary = AugmentCatalog.get_by_id(str(aid))
		entries.append({
			"title": "[%s] %s" % [AugmentCatalog.band_short(str(def.get("tier", "silver"))), str(def.get("name", aid))],
			"desc": str(def.get("desc", "")),
			"tier": str(def.get("tier", "silver")),
			"icon": str(aid),
		})
	var stats: Dictionary = {"ranks": {}, "bonus": {}}
	if player.has_method("weapon_stats_for"):
		stats = player.call("weapon_stats_for", wid) as Dictionary
	var ranks: Dictionary = stats.get("ranks", {})
	var bonus: Dictionary = stats.get("bonus", {})
	for sid in ranks.keys():
		var sdef: Dictionary = AugmentCatalog.get_by_id(str(sid))
		var value := _stat_value(sid,wid,float(bonus.get(sid,0.0)))
		entries.append({
			"title": "능력치 - %s %s" % [_stat_label_for(sid),value],
			"desc": str(sdef.get("desc", "")),
			"tier": "silver",
			"icon": str(sid),
		})
	_show_pause_tip(title, entries)


func _show_support_detail(sid: String) -> void:
	if player == null or sid == "":
		return
	var sdef: Dictionary = AugmentCatalog.get_by_id(sid)
	var title := str(sdef.get("name", sid))
	var entries: Array = []
	var base_desc := str(sdef.get("desc", ""))
	if base_desc != "":
		entries.append({"title": "기본", "desc": base_desc, "tier": "support", "icon": sid})
	var band := "silver"
	if player.has_method("_support_band_for"):
		band = str(player.call("_support_band_for", sid))
	entries.append({
		"title": "현재 티어 - %s" % AugmentCatalog.band_short(band),
		"desc": "지원 장비 메타 진행 상태입니다.",
		"tier": band,
		"icon": sid,
	})
	var paugs: Dictionary = player.get("passive_augments") if player.get("passive_augments") != null else {}
	var owned: Array = []
	for aid in paugs.keys():
		var def: Dictionary = AugmentCatalog.get_by_id(str(aid))
		if str(def.get("support", "")) != sid:
			continue
		owned.append(str(aid))
	owned = _sort_ids_by_band(owned, "passive_augment")
	for aid2 in owned:
		var pdef: Dictionary = AugmentCatalog.get_by_id(str(aid2))
		entries.append({
			"title": "[%s] %s" % [AugmentCatalog.band_short(str(pdef.get("tier", "silver"))), str(pdef.get("name", aid2))],
			"desc": str(pdef.get("desc", "")),
			"tier": str(pdef.get("tier", "silver")),
			"icon": str(aid2),
		})
	var bag: Dictionary = {}
	if player.get("support_stat_bonus") != null:
		bag = (player.get("support_stat_bonus") as Dictionary).get(sid, {})
	for key in ["dmg", "cd", "area"]:
		var v := float(bag.get(key, 0.0))
		if v <= 0.0:
			continue
		var label := "피해"
		var icon_key := "stat_damage"
		match key:
			"cd":
				label = _stat_label_for(key,sid)
				icon_key = "stat_aspeed"
			"area":
				label = "범위"
				icon_key = "stat_range"
		var value_text := _stat_value(key,sid,v)
		entries.append({
			"title": "능력치 - %s %s" % [label, value_text],
			"desc": "",
			"tier": band,
			"icon": icon_key,
		})
	_show_pause_tip(title, entries)


func _sort_ids_by_band(ids: Array, _kind: String) -> Array:
	var out: Array = []
	for b in AugmentCatalog.BANDS:
		for id in ids:
			var def: Dictionary = AugmentCatalog.get_by_id(str(id))
			if str(def.get("tier", "")) == str(b):
				out.append(str(id))
	for id2 in ids:
		if not out.has(str(id2)):
			out.append(str(id2))
	return out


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
	EffectTips.watch(desc)
	UiTheme.apply_font(desc, 11, UiTheme.C_MUTED, "medium")
	col.add_child(desc)
	return panel


func _show_blessings(lines: Array) -> void:
	_free_children(_record_layer)
	var body := UI.modal(_record_layer,"보유한 축복",610,_record_layer.hide)
	for i in lines.size():
		var h := UI.row(body)
		UI.label(h,lines[i],17,UiTheme.C_ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.label(h,AugmentCatalog.get_by_id(player.blessings.keys()[i]).desc,16)
	_record_layer.show()


func _suspend() -> void:
	if (FileAccess.file_exists(Game.book.SLOT) or FileAccess.file_exists(Game.book.SLOT+".bak")) and not Game.book.active_slot and not _pause_help.has_meta("confirm"):
		_pause_help.set_meta("confirm",true)
		_pause_help.text = "이전 저장을 덮어쓰려면 저장 후 나가기를 다시 누르세요."
		return
	if Game.book.suspend(get_parent()):
		_go_menu()
	else:
		_pause_help.text = "저장하지 못했습니다. 저장 공간을 확인하세요."


func _toggle_pause_modal() -> void:
	if _record_layer.visible:
		_record_layer.hide()
		return
	if overlay.visible or passive_select.visible or _chest_ui_visible():
		return
	if _pause_tip_layer != null and _pause_tip_layer.visible:
		_hide_pause_tip()
		return
	if _settings_layer != null and _settings_layer.visible:
		_settings_layer.visible = false
		Loadout.save_settings()
		return
	_pause_help.remove_meta("confirm")
	_pause_help.text = _pause_shortcuts()
	_pause_open = not _pause_open
	Sfx.set_paused(_pause_open)
	_pause_layer.visible = _pause_open
	Game.running = not _pause_open
	if _pause_open:
		# Godot checks GUI input in tree order, independently of the drawing z-index.
		# Keep the pause buttons above field controls added after HUD setup.
		_pause_layer.move_to_front()
		_settings_layer.move_to_front()
		_record_layer.move_to_front()
		_refresh_pause_modal()
	else:
		_hide_pause_tip()
		if _settings_layer != null:
			_settings_layer.visible = false


func _present_chest_cards(ids: Array[String]) -> void:
	_chest_pick_mode = true
	_on_passive_choice_offered(ids, "보물 상자")


func _on_passive_choice_offered(options: Array, title: String = "") -> void:
	_hide_gem_balloon()
	_ensure_card_buttons()
	var chest := _chest_pick_mode or title == "보물 상자"
	_offer_ids.clear()
	for opt in options:
		var sid := str(opt)
		if _offer_ids.has(sid):
			continue
		_offer_ids.append(sid)
	card_row.alignment = BoxContainer.ALIGNMENT_CENTER
	passive_title.text = title if title != "" else "성흔 선택"
	for i in range(3):
		var card := _card_roots[i]
		if i < _offer_ids.size():
			card.visible = true
			_fill_card(i, _offer_ids[i])
		else:
			card.visible = false
	_chest_pick_mode = chest
	_chest_skip_btn.text = "버리기" if chest else "10초 뒤에 선택"
	_chest_skip_btn.visible = chest or (player.get("lab") != null and player.lab.growth.can_defer())
	_start_deal()
	passive_select.visible = true


func _fill_card(index: int, id: String) -> void:
	var card := _card_roots[index]
	var def := AugmentCatalog.get_by_id(id)
	var kind := str(def.get("kind", ""))
	var wid := str(def.get("weapon", def.get("weapon_target", def.get("weapon_id", ""))))
	var support_id := id if kind == "support" else str(def.get("support", ""))
	var is_acquire := kind in ["weapon","support"]
	var tier := str(def.get("tier", ""))
	if kind in ["weapon", "support"]:
		tier = "silver"
	elif kind == "lab_track":
		tier = player.lab.Cards.BANDS[player.lab.growth.grade]
	if not wid.is_empty():
		if kind == "stat":
			tier = player.weapon_meta_band_for(wid)
	elif not support_id.is_empty():
		if kind == "pstat":
			tier = player._support_band_for(support_id)

	var material_key := "blessing" if kind=="blessing" else tier
	var hue: Color = {"silver":Color("becbdc"),"gold":Art.GOLD,"prism":Color("c39af5"),"blessing":Color("ffcc68")}.get(material_key,Art.GOLD)
	var aura = card.find_child("Aura",true,false)
	aura.kind = material_key
	aura.tint = hue
	aura.clock = 0
	aura.queue_redraw()
	var frame := _pixel_panel(Art.INK.lerp(hue,0.105),hue,2,5)
	frame.set_content_margin_all(CARD_PADDING)
	card.add_theme_stylebox_override("panel", frame)
	var icon: TextureRect = card.find_child("Icon", true, false)
	icon.texture = AugmentCatalog.icon_texture(id)

	var meta: Label = card.find_child("MetaLabel", true, false)
	var header := ""
	if kind == "weapon":
		header = "주무기"
	elif kind == "support":
		header = "지원 장비"
	elif not wid.is_empty():
		header = str(WeaponCatalog.get_by_id(wid).get("name", wid))
	elif not support_id.is_empty():
		header = str(AugmentCatalog.get_by_id(support_id).get("name", support_id))
	elif kind == "blessing" and player.blessings.get(id, 0) > 0:
		header = "× %d" % player.blessings[id]
	if player.get("lab"):
		if kind == "lab_stat":
			header = "공통 능력치  ·  %d / 10" % player.lab.growth.common[id.trim_prefix("lab:")]
		elif kind == "lab_track":
			header = AugmentCatalog.band_short(tier) + " 우선 강화"
		elif kind == "weapon":
			header = "정지 사격" if player.lab.moving else "이동 사격"
		elif kind in ["augment","passive_augment"]:
			header = header + "  ·  " + AugmentCatalog.band_short(tier)
	meta.text = header
	meta.get_parent().visible = not header.is_empty()
	card.find_child("NewHighlight", true, false).visible = is_acquire
	meta.add_theme_color_override("font_color", hue)

	var title: Label = card.find_child("TitleLabel", true, false)
	title.text = str(def.get("name", id))
	var desc: Label = card.find_child("DescLabel", true, false)
	EffectTips.watch(desc,0 if kind == "weapon" else -1)
	desc.text = AugmentCatalog.card_description(def)
	var values := ""
	var value_color := Art.GOOD
	if kind in ["stat", "pstat"]:
		var stat := str(def.get("stat_id", def.get("stat_key", id)))
		var bonus := AugmentCatalog.stat_bonus_pct(tier)
		desc.text = ""
		if stat in ["dmg", "stat_damage", "stat_crit_dmg"]:
			title.text = "치명타 위력 증가" if stat == "stat_crit_dmg" else "화력 증가"
		elif stat == "cd" and AugmentCatalog.support_uses_shot_interval(support_id):
			var interval := _interval_card(support_id, bonus)
			desc.text = interval.desc
			title.text = interval.title
		elif stat == "cd" and player.support_cd_overflow(support_id,bonus) > 0.00001:
			var overflow: float = player.support_cd_overflow(support_id,bonus)
			title.text = "쿨타임 한도 도달"
			desc.text = "쿨타임 -%d%% · 초과 피해 합계 +%s%%" % [roundi(AugmentCatalog.SUPPORT_CD_CAP*100),String.num(overflow*100,2).trim_suffix(".0")]
		else:
			title.text = _stat_label_for(stat,support_id)
			var unit := "발" if stat == "stat_ammo" else "%"
			var sign_text := "-" if stat in ["stat_reload","cd"] else "+"
			values = "%s%d%s" % [sign_text,roundi(bonus*100),unit]
	elif kind == "augment" and not player.get("lab"):
		var preview: Dictionary = player.preview_trait(wid, id)
		if not preview.is_empty():
			var unit := ""
			if preview.label in [tr("장탄"), tr("탄수")]:
				unit = "발"
			elif preview.label in [tr("발사 간격"), tr("재장전")]:
				unit = "초"
			values = "%s %s%s" % [preview.label,String.num(preview.value,2).trim_suffix(".0"),unit]
			value_color = Art.GOOD if preview.better else Art.BAD
	desc.visible = not desc.text.is_empty()
	if desc.visible:
		desc.text = _wrap_card_text(desc, tr(desc.text))
	_card_changes(card,values,value_color)
	if kind == "weapon":
		_weapon_acquisition(card,wid,desc)
	var gems: HBoxContainer = card.find_child("GemRow", true, false)
	var band_index := AugmentCatalog.BANDS.find(tier)
	gems.visible = not player.get("lab") and not is_acquire and band_index >= 0 and (not support_id.is_empty() or not wid.is_empty())
	if gems.visible:
		gems.set_meta("gem_owner", {"kind": "weapon", "id": wid} if support_id.is_empty() else {"kind": "support", "id": support_id})
		var fills: Array = player.support_band_fills(support_id) if not support_id.is_empty() else player.weapon_band_fills_for(wid)
		var filled := int(fills[band_index])
		if kind == "augment" or (kind == "passive_augment" and not AugmentCatalog.is_percent_passive(def)):
			filled = maxi(filled, 1)
		_fill_gems(gems, filled, tier)


func _weapon_acquisition(card: Control, wid: String, desc: Label) -> void:
	desc.visible = true
	desc.text = _wrap_card_text(desc,player.lab.Cards.INNATE[wid] if player.get("lab") else UI.weapon_summary(wid))
	if player.weapons_picked_count != 1:
		return
	var source: String = player.weapon_slot_id(0)
	var combo := SynergyCatalog.pair(source,wid)
	if combo.is_empty():
		return
	var box: VBoxContainer = card.find_child("Changes",true,false)
	box.show()
	box.add_child(HSeparator.new())
	var role := _weapon_card_line(box,"%s  ·  %s" % [combo.name,combo.skill],17,Art.GOOD)
	EffectTips.watch(role,0)
	var skill := SynergyCatalog.description(combo.key,0)
	if player.get("lab") and combo.key == "assassin":
		skill = "명중 후 2초 안에 다른 총으로 사격하면 연막을 펼칩니다. 재사용 8초."
	_weapon_card_line(box,skill,16,UiTheme.C_TEXT)


func _weapon_card_line(box: VBoxContainer, caption: String, size: int, color: Color) -> Label:
	# 최초 너비가 1px일 때의 자동 줄바꿈 높이가 남지 않도록 카드 폭으로 직접 줄을 나눈다.
	var line := UI.label(box,"",size,color)
	line.text = _wrap_card_text(line,caption)
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return line


func _on_card_pressed(index: int) -> void:
	if _deal_elapsed < 0.0:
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
	_release_glow(_card_roots[index])
	passive_select.visible = false
	if _chest_skip_btn:
		_chest_skip_btn.visible = false
	_chest_pick_mode = false
	_offer_ids.clear()
	for card in _card_roots:
		card.visible = true
	player.apply_passive(id)
	_refresh_all()


func _build_result_modal() -> void:
	overlay.color = UiTheme.C_DIM
	overlay.z_index = 70
	var panel := UiTheme.modal(overlay, 806)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 16)
	panel.add_child(body)
	_result_title = Label.new()
	_banner = Art.place(body,"win",112)
	_banner.clip_contents = true
	_banner.add_child(_result_title)
	_result_title.position = Vector2(28,25)
	_result_body = Label.new()
	_result_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_body.add_theme_constant_override("line_spacing", 8)
	body.add_child(_result_body)
	_result_details = UI.scroll(body,236)
	var btn_row := HBoxContainer.new()
	btn_row.alignment = BoxContainer.ALIGNMENT_CENTER
	btn_row.add_theme_constant_override("separation", 12)
	body.add_child(btn_row)
	_result_retry = Button.new()
	_result_retry.text = "다시 하기"
	_result_retry.custom_minimum_size = Vector2(168, 46)
	UiTheme.style_cta_button(_result_retry)
	_result_retry.pressed.connect(_retry_run)
	btn_row.add_child(_result_retry)
	UI.button(btn_row,"빌드 상세",_inspect_record)
	var picture := UI.button(btn_row,"화면 저장",func(): pass)
	picture.pressed.connect(UI.save_image.bind(picture))
	_record_layer = ColorRect.new()
	_record_layer.color = UiTheme.C_DIM
	root.add_child(_record_layer)
	_record_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_record_layer.z_index = 95
	_record_layer.hide()
	_result_menu = Button.new()
	_result_menu.text = "메인 메뉴"
	_result_menu.custom_minimum_size = Vector2(168, 46)
	UiTheme.style_button(_result_menu, false)
	_result_menu.pressed.connect(_on_result_menu)
	btn_row.add_child(_result_menu)


func _inspect_record() -> void:
	_free_children(_record_layer)
	var body := UI.modal(_record_layer,"전투 분석",824,_record_layer.hide)
	UI.details(UI.scroll(body,442),Game.book.last)
	_record_layer.show()


func _show_result(won: bool) -> void:
	_free_children(_result_details)
	var previous: Dictionary = Game.book.records.get(Game.mode_title(),{}).duplicate()
	var entry: Dictionary = Game.book.finish(player,won)
	var best: bool = false
	var score: Dictionary = Game.book.records.get(entry.mode,{})
	for key in ["time","kills","rounds"]:
		if score.get(key,0)>previous.get(key,0):
			best = true
	if won and score.get("clear_time",0)>0 and (previous.get("clear_time",0)==0 or score.clear_time < previous.clear_time):
		best = true
	_banner.set("kind","win" if won else "loss")
	_banner.set("clock",0.0)
	_banner.set("reward",won and not Game.unlock_notice.is_empty())
	_banner.queue_redraw()
	for child in _banner.get_children():
		if child!=_result_title:
			_banner.remove_child(child)
			child.queue_free()
	var tag := UI.label(_banner,tr(entry.mode)+"    /    "+tr("승리" if won else "패배"),16,Art.LIGHT)
	tag.position = Vector2(30,65)
	if best and not entry.get("save_failed",false):
		tag.text += "     ◆  "+tr("신기록")
	if not won:
		var sigil := TextureRect.new()
		sigil.texture = Art.cause_icon(entry.cause)
		sigil.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sigil.position = Vector2(642,22)
		sigil.size = Vector2(66,66)
		sigil.modulate = Art.LIGHT
		_banner.add_child(sigil)
	UI.details(_result_details,entry,false)
	_result_details.get_parent().scroll_vertical = 0
	passive_select.visible = false
	_hide_pause_tip()
	if _pause_open:
		_pause_open = false
		if _pause_layer != null:
			_pause_layer.visible = false
	var stats := ""
	if Game.book.last.get("save_failed",false):
		stats += "\n전투 기록 저장 실패"
	if won:
		UiTheme.style_button(_result_menu)
		_result_title.text = "스테이지 클리어"
		UiTheme.apply_font(_result_title, 28, Color(1.0, 0.86, 0.55), "semibold")
		_result_retry.visible = true
	else:
		UiTheme.style_button(_result_menu)
		_result_title.text = "의식이 끊겼습니다"
		UiTheme.apply_font(_result_title, 28, Color("ffc3a5"), "semibold")
		_result_retry.visible = true
	if won and not Game.unlock_notice.is_empty() and Loadout.trial not in Loadout.weapon_trials():
		stats += "\n해금  ·  " + Game.unlock_notice
	elif won and not Game.unlock_notice.is_empty():
		stats += "\n%s 해금  ·  해금 전 %s  /  해금 후 %s" % [
			Game.unlock_notice, Game.previous_weapon_progress, Loadout.weapon_progress()
		]
	_result_body.visible = not stats.is_empty()
	_result_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_body.text = stats.strip_edges()
	UiTheme.apply_font(_result_body,18,Art.GOLD if won else Art.BAD,"medium")
	overlay.visible = true
	var totals := UI.label(_result_details,"",20,Art.LIGHT)
	_result_details.move_child(totals,0)
	var count := func(f: float):
		var seconds := roundi(entry.time*f)
		totals.text = "%02d:%02d     /     Lv.%d     /     %s %d" % [seconds/60,seconds%60,entry.level,tr("처치"),roundi(entry.kills*f)]
	count.call(1.0)
	if Loadout.options.motion:
		totals.create_tween().tween_method(count,0.0,1.0,0.5).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		if won and not Game.unlock_notice.is_empty():
			UiTheme.appear(_result_body)
			_result_body.self_modulate = Color(1.5,1.65,2)
			_result_body.create_tween().tween_property(_result_body,"self_modulate",Color.WHITE,0.85)


func _on_result_menu() -> void:
	if _clear_pending:
		_finish_stage_clear()
	else:
		_go_menu()


func _retry_run() -> void:
	_clear_pending = false
	get_tree().paused = false
	Game.reset()
	get_tree().reload_current_scene()


func _on_player_died() -> void:
	if Game.cleared:
		return
	Game.running = false
	_show_result(false)


func _on_stage_cleared() -> void:
	_clear_pending = true
	Game.running = false
	_show_result(true)
	Sfx.play("victory", 1.0, -2.0)


func _finish_stage_clear() -> void:
	if not _clear_pending:
		return
	_clear_pending = false
	_go_menu()


func _go_menu() -> void:
	if not is_inside_tree():
		return
	var tree := get_tree()
	var err := tree.change_scene_to_file("res://scenes/main_menu.tscn")
	if err != OK:
		_pause_help.text = "메인 메뉴를 열지 못했습니다. 다시 시도하세요."
		push_error(error_string(err))
		return
	_clear_pending = false
	tree.paused = false
	Sfx.set_paused(false)
	Game.reset()


func _unhandled_input(event: InputEvent) -> void:
	var field = get_parent().field
	if _record_layer.visible or (field and field.panel.visible):
		if event.is_action_pressed("ui_cancel"):
			if _record_layer.visible:
				_record_layer.hide()
			else:
				field.close()
			get_viewport().set_input_as_handled()
		return
	if passive_select.visible and event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_1, KEY_KP_1:
				_on_card_pressed(0)
				get_viewport().set_input_as_handled()
			KEY_2, KEY_KP_2:
				_on_card_pressed(1)
				get_viewport().set_input_as_handled()
			KEY_3, KEY_KP_3:
				_on_card_pressed(2)
				get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9 and Loadout.developer and not _pause_open and not _chest_ui_visible() and not overlay.visible:
		_on_admin_boss_pressed()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("ui_cancel") or (event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START):
		if overlay.visible:
			if _clear_pending:
				_finish_stage_clear()
			else:
				_go_menu()
		else:
			_toggle_pause_modal()
		get_viewport().set_input_as_handled()
		return

	if overlay.visible and event is InputEventKey and event.pressed:
		if _clear_pending and event.keycode in [KEY_M, KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
			_finish_stage_clear()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_R and not _clear_pending:
			_retry_run()
		elif event.keycode == KEY_M:
			_on_result_menu()


func _weapon_sheet() -> void:
	_free_children(_record_layer)
	var content := UI.modal(_record_layer,_weapon_meta_title_for(player.weapon_id,""),680,_record_layer.hide)
	var body := UI.scroll(content,455)
	if player.get("lab"):
		var wid: String = player.weapon_id
		var selected: Array = player.augments.keys()
		var stance: Array = player.lab.Cards.stances(wid,selected)
		UI.label(body,player.lab.Cards.innate(wid,selected),17,UiTheme.C_TEXT,true,0)
		for i in 2:
			var gun: Dictionary = player.lab.profile(wid,player.augments,i == 1)
			var line := UI.row(body)
			var color := Art.GOLD if player.lab.moving == (i == 1) else UiTheme.C_MUTED
			UI.label(line,"%s  ·  %s" % [["정지","이동"][i],stance[i]],16,color).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var aim := "조준 %.2f초    " % gun.aim_time if gun.get("aim_time",0.0) > 0.0 else ""
			if wid == "emp_launcher":
				aim = "반경 %dpx    " % roundi(gun.aoe)
			UI.label(line,aim+"%.1f × %d   /   %.2f초" % [gun.damage,gun.pellets,gun.cooldown],16,color)
		UI.label(body,"발사 전 기본 피해 × 탄 수와 발사 간격입니다. 아래 표는 현재 자세의 수치입니다.",14,UiTheme.C_MUTED,true)
		for id in player.augments:
			var card: Dictionary = AugmentCatalog.get_by_id(id)
			UI.label(body,"%s   ·   %s" % [card.name,card.desc],16,AugmentCatalog.band_star_color(card.tier),true)
		body.add_child(HSeparator.new())
	else:
		UI.label(body,UI.weapon_summary(player.weapon_id),17,UiTheme.C_TEXT,true,0)
	if player.synergy.equipped():
		var grade: int = player.synergy.grade()
		var combo: Dictionary = SynergyCatalog.data.combos[player.synergy.key()]
		UI.label(body,"%s 시너지   ·   %s   /   %s" % [SynergyCatalog.TIERS[grade],combo.name,combo.skill],18,Art.GOLD,true,grade)
		var effect := SynergyCatalog.description(combo.key,grade)
		if player.get("lab") and combo.key == "assassin":
			effect = "명중 후 2초 안에 다른 총으로 사격하면 %d초간 연막 생성. 연막 안에서 주무기 치명타 확률 100%%. 재사용 8초." % SynergyCatalog.SMOKE_TIME[grade]
		UI.label(body,effect,16,UiTheme.C_TEXT,true,grade)
		UI.label(body,SynergyCatalog.HOW_TO,15,UiTheme.C_MUTED,true)
		body.add_child(HSeparator.new())
	var info: Dictionary = player.sheet()
	for key in info:
		var line := UI.row(body)
		UI.label(line,key,17).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var value := str(snappedf(info[key],0.001))+(" s" if key in ["재장전","발사 간격"] else "")
		if player.get("lab") and key == "관통" and player.has_aug("lab:sn_pierce_all"):
			value = "사거리 내 무제한"
		UI.label(line,value,17,UiTheme.C_ACCENT)
	_record_layer.show()


# 합동 공격 재활성화 시 _ready와 _process에서 아래 두 함수를 호출한다.
# var _joint_bar: HBoxContainer
# var _joint_caption: Label
# var _joint_icons: Array[TextureRect] = []
# var _joint_rule: StyleBoxFlat
#
#
# func _build_joint() -> void:
# 	_joint_bar = HBoxContainer.new()
# 	_joint_bar.name = "JointStatus"
# 	_joint_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
# 	root.add_child(_joint_bar)
# 	_joint_bar.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
# 	_joint_bar.offset_left = -175
# 	_joint_bar.offset_right = 175
# 	_joint_bar.offset_top = -92
# 	_joint_bar.offset_bottom = -62
# 	_joint_bar.alignment = BoxContainer.ALIGNMENT_CENTER
# 	_joint_bar.add_theme_constant_override("separation",0)
# 	for i in 2:
# 		var tile := PanelContainer.new()
# 		var box := StyleBoxFlat.new()
# 		box.set_border_width_all(2)
# 		box.bg_color = Color("191526ed")
# 		tile.add_theme_stylebox_override("panel",box)
# 		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
# 		_joint_bar.add_child(tile)
# 		var icon := TextureRect.new()
# 		icon.custom_minimum_size = Vector2(36,24)
# 		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
# 		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
# 		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
# 		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
# 		tile.add_child(icon)
# 		_joint_icons.append(icon)
# 		if i == 0:
# 			_joint_caption = UI.label(_joint_bar,"",15,Art.GOOD)
# 			_joint_caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
# 			_joint_caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
# 			_joint_caption.custom_minimum_size.x = 210
# 			_joint_caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
# 			_joint_caption.add_theme_constant_override("outline_size",4)
# 			_joint_rule = StyleBoxFlat.new()
# 			_joint_rule.bg_color = Color("191526d0")
# 			_joint_rule.border_width_bottom = 2
# 			_joint_caption.add_theme_stylebox_override("normal",_joint_rule)
# 	_joint_bar.hide()
#
#
# func _refresh_joint() -> void:
# 	_joint_bar.visible = Game.running and not player.choosing_passive and player.synergy.equipped() and Loadout.practice.is_empty()
# 	weapon_swap.bottom_margin = 92.0 if _joint_bar.visible else 0.0
# 	if not _joint_bar.visible:
# 		return
# 	var attack = player.synergy.joint
# 	var active: bool = attack.show_left>0
# 	var lit: Color = Art.GOLD if active or attack.ready() else Art.GOOD
# 	for i in 2:
# 		var id: String = player.weapon_slot_id(i)
# 		var icon := _joint_icons[i]
# 		var charged: bool = active or attack.charged.has(id)
# 		if icon.get_meta("wid","")!=id:
# 			icon.set_meta("wid",id)
# 			icon.texture = AugmentCatalog.icon_texture("weapon:"+id)
# 		icon.modulate = Color.WHITE if charged else Color("857b8c")
# 		var box: StyleBoxFlat = icon.get_parent().get_theme_stylebox("panel")
# 		box.border_color = lit if charged else UiTheme.C_BORDER
# 	_joint_rule.border_color = lit if active or attack.charged.size()==2 else UiTheme.C_BORDER
# 	_joint_caption.add_theme_color_override("font_color",lit)
# 	if active:
# 		_joint_caption.text = attack.banner
# 	elif attack.ready():
# 		_joint_caption.text = "다음 연계에 합동 공격"
# 	else:
# 		var timer := "   ·   %d초" % ceili(attack.cooldown) if attack.cooldown>0 else ""
# 		_joint_caption.text = "합동 공격   %d / 2%s" % [attack.charged.size(),timer]
