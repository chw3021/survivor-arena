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
var _card_buttons: Array[Button] = []
var _card_mouse_unlock_at := -1
const CARD_MOUSE_GUARD_MS := 200
var _pause_layer: ColorRect
var _pause_panel: PanelContainer
var _pause_stats: VBoxContainer
var _pause_combat_stats: VBoxContainer
var _pause_help: Label
var _pause_open: bool = false
var _settings_layer: ColorRect
var _support_tray: HBoxContainer
var _pause_weapon_row: HBoxContainer
var _pause_passive_row: GridContainer
var _pause_tip_layer: ColorRect
var _pause_tip_title: Label
var _pause_tip_list: VBoxContainer
var _gem_balloon: PanelContainer
var _gem_balloon_list: VBoxContainer

var _top_xp: ProgressBar
var _top_lv: Label
var _top_timer: Label
var _top_kills: Label
var _top_gold: Label
var _reroll_btn: Button
var _passive_tray: HBoxContainer
var _weapon_tray: HBoxContainer
var _minimap: Panel
var _minimap_cells: Array = []
var _minimap_dot: ColorRect
var _minimap_marks: Control
var _mark_pool: Array[ColorRect] = []
var _mark_used: int = 0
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


func setup(p: Node) -> void:
	player = p
	if player.has_signal("stats_changed"):
		player.stats_changed.connect(_refresh_all)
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
	top_left.visible = false
	status_panel.visible = false
	overlay.visible = false
	overlay_label.visible = false
	passive_select.visible = false
	passive_select.z_index = 40
	passive_select.color = UiTheme.C_DIM
	passive_title.text = "성흔 선택"
	UiTheme.apply_font(passive_title, 26, Color(0.94, 0.88, 0.8), "semibold")
	_sync_keys()
	UiTheme.apply_font(help_label, 14, Color(0.75, 0.8, 0.85), "medium")
	_build_top_hud()
	root.add_child(strip)
	_layout_trays.call_deferred()
	_build_hurt_vignette()
	_build_minimap()
	_build_choice_layout()
	_build_chest_layer()
	_build_boss_bar()
	if Loadout.developer:
		_build_admin_boss_btn()
		_build_tune_panel()
	elif Game.series != "" or Loadout.trial != "" or Loadout.epithet != "":
		var mode := Label.new()
		mode.text = Game.mode_title() if Game.series != "" or Loadout.trial != "" else ""
		if Loadout.epithet != "":
			mode.text += "  " + Loadout.reward_name(Loadout.epithet).get_slice(" · ",1)
		mode.position = Vector2(94, 43)
		UiTheme.apply_font(mode, 20, Color("ffdf96"), "semibold")
		mode.add_theme_constant_override("outline_size", 5)
		root.add_child(mode)
	_ensure_card_buttons()
	_build_reroll_button()
	_build_pause_modal()
	_build_result_modal()
	_build_settings_modal()
	_style_hp_panel()


var _admin_bar: VBoxContainer = null
var _tune_root: PanelContainer = null
var tuning_visible := true
var _admin_btn_cache: Button = null
var _admin_level_btn: Button = null
var _admin_god_btn: Button = null
var _admin_btn_vis: bool = true


func _process(delta: float) -> void:
	_tick_hurt_vignette(delta)
	_recover_pending_offer()
	if _card_mouse_unlock_at >= 0 and Time.get_ticks_msec() >= _card_mouse_unlock_at:
		if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			for button in _card_buttons:
				button.button_mask = MOUSE_BUTTON_MASK_LEFT
			_card_mouse_unlock_at = -1
	_sync_admin_bar()
	_sync_boss_bar(delta)
	if Engine.get_process_frames() % (6 if Loadout.options.low else 2) == 0:
		_sync_minimap()


func _sync_admin_bar() -> void:
	if not Loadout.developer:
		return
	if _admin_bar == null or not is_instance_valid(_admin_bar):
		_admin_bar = root.find_child("AdminBar", true, false) as VBoxContainer
	if _admin_btn_cache == null or not is_instance_valid(_admin_btn_cache):
		_admin_btn_cache = root.find_child("AdminBossBtn", true, false) as Button
	if _admin_bar == null or _admin_btn_cache == null:
		return
	var want_vis := not overlay.visible and not passive_select.visible and not _chest_ui_visible()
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
	# 미니맵은 x 14-82, y 32-100. 버튼은 그 오른쪽에 둔다.
	_admin_bar.offset_left = 90
	_admin_bar.offset_top = 32
	_admin_bar.offset_right = 218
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
	if Game.boss_phase or not Loadout.trial.is_empty():
		return
	if _pause_open:
		_toggle_pause_modal()
	Game.force_boss_phase()
	Sfx.play("explosion", 0.85, 0.0)
	_refresh_all()


func _pixel_panel(bg: Color, border: Color, _bw: int = 3, _radius: int = 8) -> StyleBoxTexture:
	return UiTheme.pixel_box(bg, border)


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
	top_right.hide()
	for item in [_top_xp,_top_lv,_top_timer,stats]:
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.modulate.a = clampf(Loadout.options.hud_alpha,0.45,1)
	_top_timer.add_theme_stylebox_override("normal", _pixel_panel(Color("171226dc"),UiTheme.C_BORDER,1,3))
	_top_timer.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_top_timer.offset_top = 22
	_top_timer.offset_bottom = 56
	_top_timer.add_theme_font_size_override("font_size",20)
	_top_timer.get_theme_stylebox("normal").set_content_margin_all(2)
	for label in [_top_kills,_top_gold]:
		var frame := _pixel_panel(Color("171226df"),UiTheme.C_BORDER,1,3)
		frame.content_margin_top = 3
		frame.content_margin_bottom = 3
		label.add_theme_stylebox_override("normal",frame)
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_right.offset_top = 64
	top_right.offset_bottom = 150
	top_right.add_theme_stylebox_override("panel", _pixel_panel(Color(0.12, 0.1, 0.12, 0.92), Color(0.55, 0.22, 0.22)))


func _build_minimap() -> void:
	var cell := 16
	var gap := 3
	var pad := 7
	var span := pad * 2 + cell * 3 + gap * 2
	_minimap = Panel.new()
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_minimap.offset_left = 14
	_minimap.offset_top = 32
	_minimap.offset_right = 14 + span
	_minimap.offset_bottom = 32 + span
	_minimap.custom_minimum_size = Vector2(span, span)
	_minimap.add_theme_stylebox_override(
		"panel",
		_pixel_panel(Color("171226ee"), UiTheme.C_BORDER, 2, 12)
	)
	root.add_child(_minimap)
	_minimap.modulate.a = strip.modulate.a
	_minimap_cells.clear()
	_minimap.draw.connect(func():
		for y in 3:
			_minimap.draw_rect(Rect2(32-y*2,6+y*2,4+y*4,2),Art.GOLD)
		for x in [6,58]:
			_minimap.draw_rect(Rect2(x,32,4,4),Art.GOLD)
		_minimap.draw_rect(Rect2(32,58,4,4),Art.GOLD)
		if WorldWrap.layout == "oval":
			for y in range(-8,8):
				var w := roundi(14.5*sqrt(1-pow((y+0.5)/8,2)))*2
				_minimap.draw_rect(Rect2(34-w,34+2*y,w*2,2),Color("ad6042"))
				if absi(y) < 7:
					_minimap.draw_rect(Rect2(36-w,34+2*y,w*2-4,2),Color("693646"))
	)
	for y in 3:
		for x in 3:
			var room := ColorRect.new()
			room.mouse_filter = Control.MOUSE_FILTER_IGNORE
			room.visible = WorldWrap.layout != "oval"
			room.position = Vector2(pad + x * (cell + gap), pad + y * (cell + gap))
			room.size = Vector2(cell, cell)
			room.color = Color(0.3, 0.2, 0.2, 0.95)
			_minimap.add_child(room)
			_minimap_cells.append(room)
	_minimap_dot = ColorRect.new()
	_minimap_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_dot.size = Vector2(4, 4)
	_minimap_dot.color = Color(1.0, 0.9, 0.42, 1)
	_minimap_dot.z_index = 2
	_minimap_marks = Control.new()
	_minimap_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_minimap_marks.z_index = 1
	_minimap.add_child(_minimap_marks)
	_minimap.add_child(_minimap_dot)


func _sync_minimap() -> void:
	if _minimap == null:
		return
	var show := player != null and is_instance_valid(player) and not Game.boss_phase and not overlay.visible and not passive_select.visible and not _chest_ui_visible()
	_minimap.visible = show
	if not show:
		return
	var here := WorldWrap.room_of(player.global_position)
	var boxed := WorldWrap.is_boxed()
	var origin_cell := Vector2i.ZERO if boxed else here + Vector2i(-1, -1)
	var span := WorldWrap.box_span()
	for y in 3:
		for x in 3:
			var cell := origin_cell + Vector2i(x, y)
			var outside_box := boxed and (cell.x < 0 or cell.y < 0 or cell.x >= span.x or cell.y >= span.y)
			var blocked := outside_box or (not boxed and ((cell.x != here.x and not WorldWrap.open_x()) or (cell.y != here.y and not WorldWrap.open_y())))
			var room := _minimap_cells[y * 3 + x] as ColorRect
			if blocked:
				room.color = Color(0.12, 0.08, 0.08, 0.55)
			elif cell == here:
				room.color = Color(0.86, 0.38, 0.3, 1)
			else:
				room.color = Color(0.3, 0.2, 0.2, 0.95)
	var player_spot := _minimap_spot((player as Node2D).global_position, origin_cell)
	if player_spot.x >= 0.0:
		_minimap_dot.position = player_spot - _minimap_dot.size * 0.5
	_sync_minimap_marks(origin_cell)


func _minimap_spot(world: Vector2, origin_cell: Vector2i) -> Vector2:
	if WorldWrap.layout == "oval":
		return Vector2(34, 34) + world / WorldWrap.ROOM * Vector2(29, 16)
	var rc := WorldWrap.room_of(world)
	var rel := rc - origin_cell
	if rel.x < 0 or rel.y < 0 or rel.x > 2 or rel.y > 2:
		return Vector2(-1, -1)
	var room_origin := WorldWrap.room_center(rc) - WorldWrap.ROOM * 0.5
	var local := world - room_origin
	var fx := clampf(local.x / WorldWrap.ROOM.x, 0.0, 1.0)
	var fy := clampf(local.y / WorldWrap.ROOM.y, 0.0, 1.0)
	var box := _minimap_cells[rel.y * 3 + rel.x] as ColorRect
	return box.position + Vector2(fx, fy) * box.size


func _sync_minimap_marks(origin_cell: Vector2i) -> void:
	_mark_used = 0
	var field = get_parent().field
	if field:
		for i in field.sites.size():
			var site = field.sites[i]
			if site.known and not site.used:
				var dot := _minimap_spot(site.pos, origin_cell)
				if dot.x >= 0:
					_place_mark(dot, Color(field.HUES[i]), 6)
	for node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(node):
			continue
		var rank := str(node.get("rank"))
		if rank != "elite" and rank != "boss":
			continue
		var spot := _minimap_spot((node as Node2D).global_position, origin_cell)
		if spot.x < 0.0:
			continue
		var col := Color(0.82, 0.38, 1.0) if rank == "elite" else Color(1.0, 0.22, 0.18)
		_place_mark(spot, col, 7.0 if rank == "boss" else 5.0)
	for node in get_tree().get_nodes_in_group("world_props"):
		if not is_instance_valid(node) or str(node.get("prop_kind")) != "vendor":
			continue
		var spot_v := _minimap_spot((node as Node2D).global_position, origin_cell)
		if spot_v.x < 0.0:
			continue
		_place_mark(spot_v, Color(1.0, 0.82, 0.28), 5.0)
	for node in get_tree().get_nodes_in_group("xp_gems"):
		if not is_instance_valid(node) or str(node.get("kind")) != "chest":
			continue
		var spot_c := _minimap_spot((node as Node2D).global_position, origin_cell)
		if spot_c.x < 0.0:
			continue
		_place_mark(spot_c, Color(1.0, 0.9, 0.45), 4.0)
	for i in range(_mark_used, _mark_pool.size()):
		_mark_pool[i].visible = false


func _place_mark(spot: Vector2, color: Color, size: float) -> void:
	var mark: ColorRect
	if _mark_used < _mark_pool.size():
		mark = _mark_pool[_mark_used]
	else:
		mark = ColorRect.new()
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_minimap_marks.add_child(mark)
		_mark_pool.append(mark)
	_mark_used += 1
	mark.visible = true
	mark.color = color
	mark.size = Vector2(size, size)
	mark.position = spot - mark.size * 0.5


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
	_reroll_btn.custom_minimum_size = Vector2(210, 44)
	_reroll_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	UiTheme.style_button(_reroll_btn, true)
	_reroll_btn.pressed.connect(_on_reroll_pressed)
	_choice_body.add_child(_reroll_btn)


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
	_reroll_btn.text = "다시 뽑기   %dG" % cost
	if not can:
		_reroll_btn.text = "다시 뽑기 사용 완료" if player.offer_rerolled else "골드 부족   %d / %dG" % [player.gold, cost]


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
	wrap.custom_minimum_size = Vector2(300, 370)
	wrap.add_theme_stylebox_override("panel", _pixel_panel(Color(0.12, 0.09, 0.1, 0.97), Color(0.55, 0.28, 0.26), 2, 12))
	var btn := Button.new()
	btn.flat = true
	btn.focus_mode = Control.FOCUS_ALL
	btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.pressed.connect(_on_card_pressed.bind(index))
	_card_buttons.append(btn)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 8)
	wrap.add_child(v)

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
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	desc.custom_minimum_size.y = 38
	UiTheme.apply_font(desc, 16, UiTheme.C_TEXT)
	v.add_child(desc)
	var change := VBoxContainer.new()
	change.name = "Changes"
	change.add_theme_constant_override("separation",2)
	v.add_child(change)

	var rank_l := Label.new()
	rank_l.name = "RankLabel"
	rank_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(rank_l, 13, Color(0.95, 0.8, 0.45), "semibold")
	var badge_row := HBoxContainer.new()
	badge_row.alignment = BoxContainer.ALIGNMENT_CENTER
	badge_row.add_theme_constant_override("separation", 8)
	badge_row.add_child(_make_type_badge())
	badge_row.add_child(rank_l)
	v.add_child(badge_row)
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
	if not card.is_visible_in_tree():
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


func _card_changes(card: Control,description: Label,values: String) -> void:
	var box: VBoxContainer = card.find_child("Changes",true,false)
	_free_children(box)
	box.visible = not values.is_empty()
	if not box.visible:
		return
	for line in values.split("   "):
		var parts := line.split(" → ")
		if parts.size()!=2:
			continue
		var key := parts[0].rsplit(" ",true,1)[0]
		var lower := key in [tr("발사 간격"),tr("재장전"),tr("확산")]
		var before := parts[0].rsplit(" ",true,1)[-1].to_float()
		var after := parts[1].to_float()
		var color := Art.GOOD if (after<before)==lower else Art.BAD
		var h := UI.row(box)
		h.alignment = BoxContainer.ALIGNMENT_CENTER
		UI.label(h,parts[0],15,UiTheme.C_MUTED)
		UI.label(h,"→ "+parts[1],16,color)
	description.text = tr(description.text.get_slice("\n",0))


func _deal(card: Control,index: int) -> void:
	var old: Tween = card.get_meta("deal") if card.has_meta("deal") else null
	if old:
		old.kill()
	card.scale = Vector2.ONE
	card.modulate = Color.WHITE
	if not Loadout.options.motion:
		return
	card.modulate.a = 0.25
	var tween := card.create_tween()
	card.set_meta("deal",tween)
	tween.tween_property(card,"modulate:a",1.0,0.16).set_delay(index*0.045)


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
	hp_bar.max_value = maxf(1.0, float(player.max_hp))
	hp_bar.value = player.hp
	hp_label.text = "%d / %d" % [int(player.hp), int(player.max_hp)]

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
	if _top_gold:
		_top_gold.text = "G %d" % int(player.get("gold"))
	_update_support_cd_overlays()


func _update_support_cd_overlays() -> void:
	if _passive_tray == null or player == null or not is_instance_valid(player):
		return
	if not player.has_method("support_cd_ratio"):
		return
	for child in _passive_tray.get_children():
		var ov: Control = child.find_child("CdOverlay", true, false)
		if ov == null:
			continue
		var sid := str(ov.get_meta("support_id", ""))
		if sid == "":
			continue
		ov.set("ratio", float(player.call("support_cd_ratio", sid)))
		ov.queue_redraw()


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
	if is_instance_valid(player):
		strip.attach(player)
	_note_hurt_vignette()
	_refresh_text()
	_hide_stat_tray()
	_refresh_passive_weapon_tray()
	_refresh_reroll_btn()
	if _pause_open:
		_refresh_pause_modal()


func _hide_stat_tray() -> void:
	# Combat stats live in the pause modal now; keep center-bottom clear.
	if _support_tray != null and is_instance_valid(_support_tray):
		_support_tray.visible = false
		_free_children(_support_tray)


func _ensure_stat_tray() -> void:
	if _support_tray != null:
		return
	_support_tray = HBoxContainer.new()
	_support_tray.visible = false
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
	_passive_tray.modulate = Color(1, 1, 1, 0.78)
	root.add_child(_passive_tray)

	_weapon_tray = HBoxContainer.new()
	_weapon_tray.alignment = BoxContainer.ALIGNMENT_END
	_weapon_tray.add_theme_constant_override("separation", 6)
	_weapon_tray.anchor_left = 1.0
	_weapon_tray.anchor_right = 1.0
	_weapon_tray.anchor_top = 1.0
	_weapon_tray.anchor_bottom = 1.0
	_weapon_tray.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_weapon_tray.offset_left = -280
	_weapon_tray.offset_right = -12
	_weapon_tray.offset_top = -120
	_weapon_tray.offset_bottom = -48
	_weapon_tray.modulate = Color(1, 1, 1, 0.78)
	root.add_child(_weapon_tray)


func _layout_trays() -> void:
	# A save can be resumed and exited before this deferred layout runs.
	if not is_inside_tree() or not is_instance_valid(player) or not player.is_inside_tree():
		return
	var touch := get_tree().get_first_node_in_group("touch_controls")
	strip.mobile = touch != null and touch.enabled
	strip.queue_redraw()
	var lift := 0.0
	if strip.mobile:
		lift = 202.0 + Loadout.options.inset + maxf(0,150*(Loadout.options.touch-1))
	for tray in [_weapon_tray,_passive_tray]:
		tray.modulate.a = strip.modulate.a
		tray.offset_bottom = -12-38*strip.hud_size-lift
		tray.offset_top = tray.offset_bottom - 74
		tray.grow_vertical = Control.GROW_DIRECTION_BEGIN
		tray.scale = Vector2.ONE*strip.hud_size
		var pivot := func():
			tray.pivot_offset = Vector2(tray.size.x if tray==_weapon_tray else 0,tray.size.y)
		tray.resized.connect(pivot)
		pivot.call()
	_top_timer.pivot_offset = Vector2(80,0)
	_top_timer.scale = Vector2.ONE*strip.hud_size
	var stats := _top_kills.get_parent() as Control
	stats.pivot_offset = Vector2(stats.size.x,0)
	stats.scale = Vector2.ONE*strip.hud_size


func _refresh_stat_tray() -> void:
	_hide_stat_tray()


func _refresh_passive_weapon_tray() -> void:
	_ensure_bottom_trays()
	_free_children(_passive_tray)
	_free_children(_weapon_tray)
	if player == null:
		return
	var tiers: Dictionary = player.get("passive_tiers") if player.get("passive_tiers") != null else {}
	var owned_supports: Array = []
	for id in player.passives.keys():
		owned_supports.append(str(id))
	for slot_i in range(AugmentCatalog.PASSIVE_SLOT_LIMIT):
		if slot_i < owned_supports.size():
			var sid := str(owned_supports[slot_i])
			var tier: String = str(tiers.get(sid, "silver"))
			var cd := 0.0
			if player.has_method("support_cd_ratio"):
				cd = float(player.call("support_cd_ratio", sid))
			_passive_tray.add_child(_make_tray_icon(sid, "", tier, cd, sid))
		else:
			_passive_tray.add_child(_make_tray_icon("", "", "empty"))
	var active_slot := int(player.get("active_weapon_slot")) if player.get("active_weapon_slot") != null else 0
	for slot_i in range(2):
		var wid := ""
		if player.has_method("weapon_slot_id"):
			wid = str(player.call("weapon_slot_id", slot_i))
		elif slot_i == 0:
			wid = str(player.weapon_id)
		var is_active := slot_i == active_slot and wid != ""
		if wid == "":
			_weapon_tray.add_child(_make_tray_icon("", "", "empty"))
			continue
		var weapon_name := str(WeaponCatalog.get_by_id(wid).get("name", wid))
		var caption := weapon_name if is_active else Loadout.key_name("weapon_next")+"  " + weapon_name
		_weapon_tray.add_child(_make_tray_icon("weapon:%s" % wid, caption, "weapon_active" if is_active else "weapon"))
		var augs: Dictionary = {}
		if player.has_method("weapon_augments_for"):
			augs = player.call("weapon_augments_for", wid) as Dictionary
		elif is_active:
			augs = player.augments
		for id in augs.keys():
			var def: Dictionary = AugmentCatalog.get_by_id(str(id))
			_weapon_tray.add_child(_make_tray_icon(str(id), "", str(def.get("tier", "silver"))))


func _make_tray_icon(
	id: String,
	caption: String,
	tier: String,
	cd_ratio: float = 0.0,
	support_id: String = ""
) -> PanelContainer:
	var panel := PanelContainer.new()
	var border := Color(0.5, 0.5, 0.55)
	var bg := Color(0.1, 0.08, 0.1, 0.95)
	match tier:
		"silver":
			border = Color(0.7, 0.72, 0.78)
		"gold":
			border = Color(0.9, 0.65, 0.2)
		"prism":
			border = Color(0.7, 0.45, 0.9)
		"weapon":
			border = Color(0.55, 0.28, 0.28)
		"weapon_active":
			border = Art.GOLD
			bg = Color(0.18, 0.1, 0.1, 0.96)
		"empty":
			border = Color(0.35, 0.32, 0.34)
			bg = Color(0.07, 0.06, 0.07, 0.75)
	var is_weapon := tier in ["weapon_active","weapon"]
	panel.add_theme_stylebox_override("panel", UiTheme.pixel_box(bg, border, 7 if is_weapon else 10))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	var icon_wrap := Control.new()
	icon_wrap.custom_minimum_size = Vector2(56 if is_weapon else 36, 36)
	icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(icon_wrap)
	var icon := TextureRect.new()
	icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.texture = AugmentCatalog.icon_texture(id) if not id.is_empty() else null
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if tier == "empty":
		icon_wrap.draw.connect(func():
			var p := (icon_wrap.size/2).round()
			icon_wrap.draw_rect(Rect2(p-Vector2(6,2),Vector2(12,4)),Color("69567677"))
			icon_wrap.draw_rect(Rect2(p-Vector2(2,6),Vector2(4,12)),Color("69567677"))
		)
	icon_wrap.add_child(icon)
	if tier in ["silver","gold","prism"] and support_id.is_empty():
		var gem := Control.new()
		gem.custom_minimum_size.y = 16
		gem.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(gem)
		gem.draw.connect(func():
			var p := (gem.size/2).round()
			gem.draw_rect(Rect2(p-Vector2(6,3),Vector2(12,6)),border)
			gem.draw_rect(Rect2(p-Vector2(3,6),Vector2(6,12)),border)
			gem.draw_rect(Rect2(p-Vector2(2,2),Vector2(4,4)),Art.LIGHT)
		)
	if tier=="weapon_active":
		var reload = preload("res://scripts/cd_overlay.gd").new()
		reload.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		reload.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_wrap.add_child(reload)
		strip.reload_cover = reload
	if support_id != "":
		var cd: Control = preload("res://scripts/cd_overlay.gd").new()
		cd.name = "CdOverlay"
		cd.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cd.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cd.set("ratio", cd_ratio)
		cd.set_meta("support_id", support_id)
		icon_wrap.add_child(cd)
	if caption != "":
		var lab := Label.new()
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.text = caption
		var text_color := Color("ffdc83") if tier == "weapon_active" else Color("e0cfc7")
		UiTheme.apply_font(lab, 15, text_color, "medium")
		col.add_child(lab)
	return panel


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
	if Loadout.practice.is_empty() and not Loadout.developer:
		UI.button(btn_row,"저장 후 나가기",_suspend)

	var menu_btn := Button.new()
	menu_btn.name = "PauseMainMenu"
	menu_btn.text = "메인 메뉴"
	menu_btn.custom_minimum_size = Vector2(130, 42)
	UiTheme.style_button(menu_btn, false)
	menu_btn.pressed.connect(_go_menu, CONNECT_DEFERRED)
	btn_row.add_child(menu_btn)

	_pause_help = Label.new()
	_pause_help.text = "Esc  계속하기     Q  무기 전환     보석에 마우스를 올리면 상세 정보가 표시됩니다."
	_pause_help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	UiTheme.apply_font(_pause_help, 13, Color(0.8, 0.68, 0.62), "medium")
	body.add_child(_pause_help)

	_build_pause_tip_layer()
	_build_gem_balloon()


func _build_gem_balloon() -> void:
	_gem_balloon = PanelContainer.new()
	_gem_balloon.visible = false
	_gem_balloon.z_index = 50
	_gem_balloon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gem_balloon.custom_minimum_size = Vector2(220, 40)
	_gem_balloon.add_theme_stylebox_override(
		"panel",
		_pixel_panel(Color(0.08, 0.06, 0.08, 0.96), Color(0.85, 0.55, 0.4), 2, 10)
	)
	_pause_layer.add_child(_gem_balloon)
	var pad := MarginContainer.new()
	pad.add_theme_constant_override("margin_left", 10)
	pad.add_theme_constant_override("margin_right", 10)
	pad.add_theme_constant_override("margin_top", 8)
	pad.add_theme_constant_override("margin_bottom", 8)
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gem_balloon.add_child(pad)
	_gem_balloon_list = VBoxContainer.new()
	_gem_balloon_list.add_theme_constant_override("separation", 6)
	_gem_balloon_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.add_child(_gem_balloon_list)


func _hide_gem_balloon() -> void:
	if _gem_balloon != null:
		_gem_balloon.visible = false


func _show_gem_balloon_at(screen_pos: Vector2, rows: Array) -> void:
	if _gem_balloon == null or _gem_balloon_list == null:
		return
	_free_children(_gem_balloon_list)
	if rows.is_empty():
		var empty := Label.new()
		empty.text = "아직 비어 있습니다."
		UiTheme.apply_font(empty, 13, UiTheme.C_MUTED, "medium")
		_gem_balloon_list.add_child(empty)
	else:
		for row_v in rows:
			var row_data: Dictionary = row_v
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			row.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var icon_id := str(row_data.get("icon", ""))
			if icon_id != "":
				var icon := TextureRect.new()
				icon.custom_minimum_size = Vector2(22, 22)
				icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
				icon.texture = AugmentCatalog.icon_texture(icon_id)
				icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
				row.add_child(icon)
			var lab := Label.new()
			lab.text = str(row_data.get("text", ""))
			lab.mouse_filter = Control.MOUSE_FILTER_IGNORE
			UiTheme.apply_font(lab, 13, UiTheme.C_TEXT, "medium")
			row.add_child(lab)
			_gem_balloon_list.add_child(row)
	_gem_balloon.visible = true
	_gem_balloon.reset_size()
	var tip_size := _gem_balloon.get_combined_minimum_size()
	var local := _pause_layer.get_global_transform_with_canvas().affine_inverse() * screen_pos
	var x := clampf(local.x + 14.0, 8.0, maxf(8.0, _pause_layer.size.x - tip_size.x - 8.0))
	var y := clampf(local.y - tip_size.y - 10.0, 8.0, maxf(8.0, _pause_layer.size.y - tip_size.y - 8.0))
	_gem_balloon.position = Vector2(x, y)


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


func _sync_keys() -> void:
	var move := ""
	for action in ["move_up","move_left","move_down","move_right"]:
		move += Loadout.key_name(action)
	var dash := "대시 사용 불가" if Loadout.trial == "grounded" else Loadout.key_name("dash")+" 대시"
	help_label.hide()
	help_label.text = "%s 이동  |  마우스 조준/공격  |  %s 재장전  |  %s  |  Esc 일시정지" % [move,Loadout.key_name("reload"),dash]
	if _pause_help != null:
		_pause_help.text = "Esc  계속하기     %s  무기 전환     %s  상호작용" % [Loadout.key_name("weapon_next"),Loadout.key_name("active_item")]


func _open_settings_modal() -> void:
	if _settings_layer == null:
		_build_settings_modal()
	_settings_layer.visible = true
	Sfx.ensure_web_unlocked()


func _refresh_pause_modal() -> void:
	if _pause_stats == null or player == null or not is_instance_valid(player):
		return
	var t: int = int(Game.elapsed)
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
		["골드", "%d" % int(player.get("gold"))],
		["웨이브", "%d" % Game.wave],
		["시간", "%02d:%02d" % [t / 60, t % 60]],
		["메타", AugmentCatalog.band_short(band)],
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
				"weapon:%s" % wid,
				wband,
				wfills,
				wtitle,
				Callable(),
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
						Callable(),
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


func _weapon_meta_title_for(wid: String, _band: String) -> String:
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
			return "공격속도"
		"stat_ammo":
			return "장탄수"
		"stat_reload":
			return "장전속도"
		"stat_range", "area":
			return "공격범위"
		"stat_crit_dmg":
			return "치명 피해"
		"cd":
			if AugmentCatalog.support_uses_shot_interval(support_id):
				return "발동 간격"
			if not AugmentCatalog.support_has_cooldown(support_id):
				return "연사"
			return "쿨타임"
		_:
			return stat_id


func _interval_pick_text(support_id: String, pick_pct: float) -> String:
	var cut := AugmentCatalog.shot_interval_cut(pick_pct)
	var room := cut
	if player != null and player.has_method("shot_interval_state"):
		var st: Dictionary = player.call("shot_interval_state", support_id)
		room = maxi(0, int(st.get("every", 1)) - 1)
	var to_n := mini(cut, room)
	var over := cut - to_n
	var dmg := int(round(float(over) * AugmentCatalog.stat_bonus_pct("silver") * 100.0))
	if over <= 0:
		return "-%d발" % cut
	if to_n <= 0:
		return "피해 +%d%%" % dmg
	return "-%d발 / 피해 +%d%%" % [to_n, dmg]


func _interval_owned_text(support_id: String, cd_bonus: float) -> String:
	var cut := AugmentCatalog.shot_interval_cut(cd_bonus)
	var every := 1
	var over := 0
	if player != null and player.has_method("shot_interval_state"):
		var st: Dictionary = player.call("shot_interval_state", support_id)
		every = int(st.get("every", 1))
		over = int(st.get("overflow", 0))
	if over <= 0:
		return "발동 간격 -%d발" % cut
	var dmg := int(round(float(over) * AugmentCatalog.stat_bonus_pct("silver") * 100.0))
	return "발동 간격 %d발 / 초과 피해 +%d%%" % [every, dmg]


func _gem_rows_for(owner: Dictionary, gem_index: int) -> Array:
	if player == null or not is_instance_valid(player):
		return []
	var kind := str(owner.get("kind", ""))
	var oid := str(owner.get("id", ""))
	if oid == "":
		return []
	if gem_index <= 0:
		var metas: Array = []
		if kind == "weapon" and player.has_method("weapon_meta_entries"):
			metas = player.call("weapon_meta_entries", oid) as Array
		elif kind == "support" and player.has_method("support_meta_entries"):
			metas = player.call("support_meta_entries", oid) as Array
		var rows: Array = []
		for m_v in metas:
			var m: Dictionary = m_v
			rows.append({
				"icon": str(m.get("id", "")),
				"text": "[%s] %s" % [AugmentCatalog.band_short(str(m.get("tier", "silver"))), str(m.get("name", ""))],
			})
		return rows
	var locked: Array = []
	if kind == "weapon" and player.has_method("weapon_locked_stat_ids"):
		locked = player.call("weapon_locked_stat_ids", oid) as Array
	elif kind == "support" and player.has_method("support_locked_stat_keys"):
		locked = player.call("support_locked_stat_keys", oid) as Array
	var si := gem_index - 1
	if si < 0 or si >= locked.size():
		return []
	var sid := str(locked[si])
	var pct := 0.0
	if kind == "weapon" and player.has_method("weapon_stat_total_pct"):
		pct = float(player.call("weapon_stat_total_pct", oid, sid))
	elif kind == "support" and player.has_method("support_stat_total_pct"):
		pct = float(player.call("support_stat_total_pct", oid, sid))
	var icon_key := sid if kind == "weapon" else ("pstat:%s:%s" % [oid, sid])
	var stat_text := "%s %+d%%" % [_stat_label_for(sid, oid if kind == "support" else ""), int(round(pct * 100.0))]
	if kind == "support" and sid == "cd" and AugmentCatalog.support_uses_shot_interval(oid):
		stat_text = _interval_owned_text(oid, pct)
	return [{
		"icon": icon_key,
		"text": stat_text,
	}]


func _make_band_gem_row(filled: int, band: String, owner: Dictionary = {}) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	row.mouse_filter = Control.MOUSE_FILTER_STOP
	row.add_theme_constant_override("separation", 6)
	for i in range(4):
		var hold := Control.new()
		hold.custom_minimum_size = Vector2(26, 26)
		hold.mouse_filter = Control.MOUSE_FILTER_STOP
		var icon := _make_gem_icon(26.0)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_set_gem_icon(icon, i < filled, band, false)
		hold.add_child(icon)
		if not owner.is_empty():
			var gi := i
			hold.mouse_entered.connect(func() -> void:
				_show_gem_balloon_at(hold.get_global_rect().position, _gem_rows_for(owner, gi))
			)
			hold.mouse_exited.connect(func() -> void:
				_hide_gem_balloon()
			)
		row.add_child(hold)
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
	col.add_child(gems)
	if on_click.is_valid():
		panel.gui_input.connect(func(ev: InputEvent) -> void:
			if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
				on_click.call()
		)
	return panel


func _hide_pause_tip() -> void:
	if _pause_tip_layer != null:
		_pause_tip_layer.visible = false


func _show_pause_tip(title_text: String, entries: Array) -> void:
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
				_add_tip_entry(desc, "", UiTheme.C_MUTED, false)
	_pause_tip_layer.visible = true


func _add_tip_entry(text: String, icon_id: String, color: Color, bold: bool) -> void:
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
	row.add_child(lab)
	_pause_tip_list.add_child(row)


func _show_weapon_detail(wid: String) -> void:
	if player == null or wid == "":
		return
	var wdef: Dictionary = WeaponCatalog.get_by_id(wid)
	var title := str(wdef.get("name", wid))
	var entries: Array = []
	var note := str(wdef.get("note", ""))
	if note != "":
		entries.append({"title": "기본", "desc": note, "tier": "weapon", "icon": "weapon:%s" % wid})
	var band := "silver"
	if player.has_method("weapon_meta_band_for"):
		band = str(player.call("weapon_meta_band_for", wid))
	entries.append({
		"title": "현재 티어 - %s" % AugmentCatalog.band_short(band),
		"desc": "이 슬롯의 메타 진행 상태입니다.",
		"tier": band,
		"icon": "weapon:%s" % wid,
	})
	var augs: Dictionary = {}
	if player.has_method("weapon_augments_for"):
		augs = player.call("weapon_augments_for", wid) as Dictionary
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
		var pct := int(round(float(bonus.get(sid, 0.0)) * 100.0))
		entries.append({
			"title": "능력치 - %s +%d%%" % [str(sdef.get("name", sid)), pct],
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
				label = "발동 간격" if AugmentCatalog.support_uses_shot_interval(sid) else "쿨다운 감소"
				icon_key = "stat_aspeed"
			"area":
				label = "범위"
				icon_key = "stat_range"
		var value_text := "+%d%%" % int(round(v * 100.0))
		if key == "cd" and AugmentCatalog.support_uses_shot_interval(sid):
			value_text = _interval_owned_text(sid, v).trim_prefix("발동 간격 ")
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
	_pause_help.text = "Esc  계속하기     %s  무기 전환     %s  상호작용" % [Loadout.key_name("weapon_next"),Loadout.key_name("active_item")]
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
	_ensure_card_buttons()
	# Ignore the whole firing click, including a release over a newly dealt card.
	# Leave keyboard and controller activation available during the deal.
	_card_mouse_unlock_at = Time.get_ticks_msec() + CARD_MOUSE_GUARD_MS
	for button in _card_buttons:
		button.button_mask = 0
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
			_deal(card,i)
		else:
			card.visible = false
	if chest:
		_reroll_btn.visible = false
		if _chest_skip_btn:
			_chest_skip_btn.visible = true
	else:
		_refresh_reroll_btn()
		_reroll_btn.visible = player._active_offer_kind != "rare"
		if _chest_skip_btn:
			_chest_skip_btn.visible = false
		_chest_pick_mode = false
	passive_select.visible = true


func _fill_card(index: int, id: String) -> void:
	var card := _card_roots[index]
	var def := AugmentCatalog.get_by_id(id)
	var dtype: int = int(def.get("dmg_type", DamageTypes.Type.NONE))
	var type_name: String = DamageTypes.TYPE_NAMES.get(dtype, "일반")
	var kind: String = str(def.get("kind", ""))
	var band: String = "silver"
	if player != null and player.has_method("current_meta_band"):
		band = str(player.call("current_meta_band"))
	var weapon_target := str(def.get("weapon_target", ""))
	if kind == "stat" and weapon_target != "" and player != null and player.has_method("weapon_meta_band_for"):
		band = str(player.call("weapon_meta_band_for", weapon_target))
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

	var acquire_weapon := false
	var acquire_support := false
	if kind == "weapon" and player != null and player.has_method("_owns_weapon"):
		var wid0 := str(def.get("weapon_id", id.replace("weapon:", "")))
		acquire_weapon = not bool(player.call("_owns_weapon", wid0))
	elif kind == "augment":
		var awid0 := str(def.get("weapon", ""))
		if awid0 != "" and player != null and player.has_method("weapon_meta_band_for"):
			band = str(player.call("weapon_meta_band_for", awid0))
		if awid0 != "" and player != null and player.has_method("_owns_weapon"):
			acquire_weapon = not bool(player.call("_owns_weapon", awid0))
	elif kind == "support" and player != null:
		acquire_support = not bool(player.passives.has(id))
	elif kind == "passive_augment" and support_id != "" and player != null:
		acquire_support = not bool(player.passives.has(support_id))
	var is_acquire := acquire_weapon or acquire_support

	var material_key := "blessing" if kind=="blessing" else tier
	var hue: Color = {"silver":Color("becbdc"),"gold":Art.GOLD,"prism":Color("c39af5"),"blessing":Color("ffcc68")}.get(material_key,Art.GOLD)
	var aura = card.find_child("Aura",true,false)
	aura.kind = material_key
	aura.tint = hue
	aura.clock = 0
	aura.queue_redraw()
	var frame := _pixel_panel(Art.INK.lerp(hue,0.105),hue,2,5)
	frame.set_content_margin_all(15)
	card.add_theme_stylebox_override("panel", frame)
	var icon: TextureRect = card.find_child("Icon", true, false)
	icon.texture = AugmentCatalog.icon_texture(id)
	_set_type_badge(card, dtype)

	var title_l: Label = card.find_child("TitleLabel", true, false)
	var title_name := str(def.get("name", id))
	var stat_id := str(def.get("stat_id", ""))
	if stat_id != "":
		title_name = str(AugmentCatalog.get_by_id(stat_id).get("name", stat_id))
	title_l.text = title_name
	if is_acquire:
		UiTheme.apply_font(title_l, 18, UiTheme.C_TEXT, "semibold")
	else:
		UiTheme.apply_font(title_l, 18, Color(0.96, 0.94, 0.9), "semibold")
	var meta_l: Label = card.find_child("MetaLabel", true, false)
	var support_name := ""
	if support_id != "":
		support_name = str(AugmentCatalog.get_by_id(support_id).get("name", "지원"))
	if kind == "stat" and weapon_target != "":
		var wname := str(WeaponCatalog.get_by_id(weapon_target).get("name", weapon_target))
		meta_l.text = "%s  /  %s" % [wname, AugmentCatalog.band_short(band)]
	elif kind == "augment":
		var awid := str(def.get("weapon", ""))
		var aname := str(WeaponCatalog.get_by_id(awid).get("name", awid))
		meta_l.text = "%s  /  %s" % [aname, AugmentCatalog.band_short(str(def.get("tier", band)))]
	elif kind == "passive_augment" and support_name != "":
		meta_l.text = "%s  /  %s" % [support_name, AugmentCatalog.band_short(str(def.get("tier", sband)))]
	elif kind == "weapon" or kind == "support":
		meta_l.text = ""
	else:
		meta_l.text = type_name
	if is_acquire:
		UiTheme.apply_font(meta_l, 13, UiTheme.C_ACCENT_WARM, "medium")
	else:
		UiTheme.apply_font(meta_l, 13, Color(0.78, 0.55, 0.48), "medium")
	var desc_l: Label = card.find_child("DescLabel", true, false)
	if kind == "stat":
		var pct_w := int(round(AugmentCatalog.stat_bonus_pct(band) * 100.0))
		var before := roundi(player.weapon_stat_total_pct(weapon_target,stat_id)*100)
		var unit := "발" if stat_id == "stat_ammo" else "%"
		desc_l.text = "%s\n+%d%s  >  +%d%s" % [def.desc,before,unit,before+pct_w,unit]
	elif kind == "pstat":
		var pct_p := int(round(AugmentCatalog.stat_bonus_pct(sband) * 100.0))
		if str(def.get("stat_key", "")) == "cd" and AugmentCatalog.support_uses_shot_interval(str(def.get("support", ""))):
			desc_l.text = "%s\n%s" % [str(def.get("desc", "")), _interval_pick_text(str(def.get("support", "")), AugmentCatalog.stat_bonus_pct(sband))]
		else:
			var prev := roundi(player.support_stat_total_pct(support_id,def.stat_key)*100)
			desc_l.text = "%s\n+%d%%  >  +%d%%" % [def.desc,prev,prev+pct_p]
	else:
		desc_l.text = str(def.get("desc", ""))
		if kind == "augment" and def.has("weapon"):
			var preview: String = player.preview_trait(def.weapon,id)
			if not preview.is_empty():
				desc_l.text = tr(desc_l.text)+"\n"+preview

	var values := ""
	if desc_l.text.contains("\n") and ("  >  " in desc_l.text or " → " in desc_l.text):
		values = desc_l.text.get_slice("\n",1).replace("  >  "," → ")
	_card_changes(card,desc_l,values)
	if is_acquire:
		meta_l.text = tr("신규")+"   ·   "+meta_l.text if meta_l.text!="" else tr("신규")
		UiTheme.apply_font(meta_l,15,Art.GOLD)
	elif kind in ["stat","augment","pstat","passive_augment"]:
		meta_l.text = tr("보유")+"   ·   "+meta_l.text
		UiTheme.apply_font(meta_l,15,Art.GOOD)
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
	elif player != null and player.has_method("weapon_band_fills_for"):
		var wid_for_gems := ""
		if kind == "stat":
			wid_for_gems = weapon_target
		elif kind == "augment":
			wid_for_gems = str(def.get("weapon", ""))
		elif kind == "weapon":
			wid_for_gems = str(def.get("weapon_id", id.replace("weapon:", "")))
		if wid_for_gems == "" and player.has_method("weapon_band_fills"):
			wid_for_gems = str(player.weapon_id)
		if kind == "augment":
			gem_band = str(def.get("tier", band))
		elif wid_for_gems != "" and player.has_method("weapon_meta_band_for"):
			gem_band = str(player.call("weapon_meta_band_for", wid_for_gems))
		var wfills: Array = player.call("weapon_band_fills_for", wid_for_gems) as Array
		var wbi := AugmentCatalog.BANDS.find(gem_band)
		filled = int(wfills[wbi]) if wbi >= 0 and wbi < wfills.size() else 0
		# 아직 빈 메타 슬롯을 고르는 카드만 1칸 미리보기.
		if (kind == "weapon" or kind == "augment") and filled < 1:
			filled = 1
	elif player != null and player.has_method("meta_filled_in_band"):
		filled = int(player.call("meta_filled_in_band"))
	if gem_row:
		gem_row.visible = kind != "blessing"
		_fill_gems(gem_row, filled, gem_band)

	var rank_l: Label = card.find_child("RankLabel", true, false)
	if kind == "blessing":
		meta_l.text = "희귀 축복   /   이번 전투 한정"
		rank_l.text = "보유 %d개" % player.blessings.get(id,0)
	elif kind in ["augment", "passive_augment"]:
		rank_l.text = "%s +%d%%" % [tr("피해"), roundi(AugmentCatalog.trait_damage(def.tier) * 100)]
	elif is_acquire and acquire_weapon:
		rank_l.text = "새 무기"
	elif is_acquire and acquire_support:
		rank_l.text = "새 지원"
	elif kind == "weapon":
		rank_l.text = "무기"
	elif kind == "heal":
		rank_l.text = "회복"
	elif kind == "stat":
		rank_l.text = "+%d%s" % [roundi(AugmentCatalog.stat_bonus_pct(band)*100), "발" if stat_id == "stat_ammo" else "%"]
	elif kind == "pstat":
		if str(def.get("stat_key", "")) == "cd" and AugmentCatalog.support_uses_shot_interval(str(def.get("support", ""))):
			rank_l.text = _interval_pick_text(str(def.get("support", "")), AugmentCatalog.stat_bonus_pct(sband))
		else:
			rank_l.text = "+%d%%" % int(round(AugmentCatalog.stat_bonus_pct(sband) * 100.0))
	elif kind == "support":
		rank_l.text = "지원"
	else:
		rank_l.text = ""
	if is_acquire:
		UiTheme.apply_font(rank_l, 13, UiTheme.C_ACCENT_WARM, "semibold")
	else:
		UiTheme.apply_font(rank_l, 13, Color(0.95, 0.8, 0.45), "semibold")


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
				_select_card(0)
				get_viewport().set_input_as_handled()
			KEY_2, KEY_KP_2:
				_select_card(1)
				get_viewport().set_input_as_handled()
			KEY_3, KEY_KP_3:
				_select_card(2)
				get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F9 and Loadout.developer and not _pause_open and not _chest_ui_visible() and not overlay.visible:
		_on_admin_boss_pressed()
		get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_M and Game.running:
		toggle_map()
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


func toggle_map() -> void:
	_minimap.scale = Vector2.ONE * (2.2 if _minimap.scale.x < 2 else 1.0)


func _weapon_sheet() -> void:
	_free_children(_record_layer)
	var body := UI.modal(_record_layer,WeaponCatalog.get_by_id(player.weapon_id).name,520,_record_layer.hide)
	var info: Dictionary = player.sheet()
	for key in info:
		var line := UI.row(body)
		UI.label(line,key,17).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.label(line,str(snappedf(info[key],0.001))+(" s" if key in ["재장전","발사 간격"] else ""),17,UiTheme.C_ACCENT)
	_record_layer.show()
