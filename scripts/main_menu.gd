extends Control

## 사막 메인 메뉴와 모드 선택.
## 무기는 인게임 1레벨에서 선택.

const UI = preload("res://scripts/ledger_ui.gd")
var _back := Callable()
const Art = preload("res://scripts/sun_art.gd")
var _actions: HBoxContainer
var _admin_panel: PanelContainer
var _admin_switch: CheckBox
var _admin_note: Label
var _continue_button: Button
var _armory_button: Button
var _armory_id := ""
var _pin := ""
const ICON_DIR := "res://assets/icons/"

var _detail_id: String = ""
var _selection: ColorRect
var _menu_row: HBoxContainer
var _menu_title: Control
var _hero: Control
var _codex_overlay: ColorRect
var _stage_btns: Dictionary = {}
var _normal_trial := ""
var _normal_start: Button
var _developer_toggle: CheckBox

@onready var bg: TextureRect = $Root/Bg
@onready var bg_dim: ColorRect = $Root/BgDim
@onready var legacy_layout: Control = $Root/Layout
@onready var play_page: Control = $Root/Layout/MainPane/PlayPage
@onready var equip_page: Control = $Root/Layout/MainPane/EquipPage
@onready var codex_page: Control = $Root/Layout/MainPane/CodexPage
@onready var settings_modal: ColorRect = $Root/SettingsModal
@onready var detail_modal: ColorRect = $Root/DetailModal


var desk = preload("res://scripts/desk.gd").new()
var history_filter := 0
var history_order := 0


func _ready() -> void:
	add_child(desk)
	process_mode = Node.PROCESS_MODE_ALWAYS
	Game.running = false
	Game.book.return_to_menu()
	if not Game.series.is_empty():
		randomize()
	Game.set_series("")
	Loadout.trial = ""
	Loadout.practice = ""
	Loadout.developer = false
	Loadout.lab_config.clear()
	if not UiTheme.theme_changed.is_connected(_on_theme_changed):
		UiTheme.theme_changed.connect(_on_theme_changed)
	if legacy_layout:
		legacy_layout.visible = false
	_rebuild_ui()
	settings_modal.visibility_changed.connect(_sync_landing)
	settings_modal.visible = false
	detail_modal.visible = false
	_sync_landing()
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
	bg.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	bg_dim.color = Color.TRANSPARENT


func _menu_button(caption: String, action: Callable) -> Button:
	var button := Button.new()
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	UiTheme.respond(button)
	button.text = caption
	button.custom_minimum_size = Vector2(94, 52)
	UiTheme.apply_font(button, 19, Color("fff5dc"), "semibold")
	for state in ["normal", "hover", "pressed", "focus", "hover_pressed"]:
		var base := Color("30182ff5") if state == "normal" else Color("702942")
		button.add_theme_stylebox_override(state, UiTheme.pixel_box(base, Color("bb6650") if state == "normal" else Art.GOLD, 18, 8))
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

	Art.place(_hero,"wind")
	_menu_title = Art.place(_hero,"wordmark")
	UiTheme.appear(_hero)
	var launch := CenterContainer.new()
	launch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	launch.anchor_top = 0.675
	launch.anchor_bottom = 0.88
	_hero.add_child(launch)
	_actions = UI.row(launch)
	var start := UI.button(_actions,"전투 시작",desk.modes)
	start.icon = Art.icon("speed")
	start.add_theme_constant_override("icon_max_width",32)
	start.add_theme_constant_override("h_separation",12)
	start.add_theme_color_override("icon_normal_color",Art.GOLD)
	UiTheme.style_cta_button(start)
	UiTheme.apply_font(start,24,Art.LIGHT,"semibold")
	start.custom_minimum_size = Vector2(230,62)
	_continue_button = null
	if desk.has_save():
		var caption := tr("이어하기")
		for path in [Game.book.SLOT,Game.book.AUTO]:
			var slot: Dictionary = Game.book.read_data(path)
			if not slot.is_empty():
				var weapon := WeaponCatalog.get_by_id(slot.player.weapon_id)
				if slot.rules.trial in Loadout.ASCENSIONS:
					caption += "  ·  " + tr(Loadout.TRIALS[slot.rules.trial].title)
				caption += "    %02d:%02d  ·  %s" % [int(slot.time)/60,int(slot.time)%60,tr(weapon.get("name","—"))]
				break
		_continue_button = UI.button(_actions,caption,desk.resume)
		_continue_button.custom_minimum_size = Vector2(230,62)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.anchor_top = 0.825
	_hero.add_child(center)
	_menu_row = UI.row(center)
	_menu_row.add_theme_constant_override("separation",12)
	_armory_button = _menu_button("", _open_selection.bind("armory"))
	_menu_row.add_child(_armory_button)
	_menu_row.add_child(_menu_button("속성 도감", _open_synergies))
	_menu_row.add_child(_menu_button("몬스터 도감", _open_codex))
	_menu_row.add_child(_menu_button("전투 기록",_history))
	_menu_row.add_child(_menu_button("설정", desk.settings))
	_build_admin_switch()
	_selection = ColorRect.new()
	_selection.color = UiTheme.C_DIM
	_selection.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_selection.visible = false
	_hero.add_child(_selection)


func _build_admin_switch() -> void:
	_admin_panel = PanelContainer.new()
	_admin_panel.name = "AdminPanel"
	_admin_panel.add_theme_stylebox_override("panel", UiTheme.pixel_box(Color("21172ced"), Color("a16150"), 12, 6))
	_hero.add_child(_admin_panel)
	_admin_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_admin_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_admin_panel.offset_right = -20
	_admin_panel.offset_left = -252
	_admin_panel.offset_top = 18
	var column := UI.column(_admin_panel, 2)
	_admin_switch = CheckBox.new()
	_admin_switch.name = "AdminMode"
	_admin_switch.custom_minimum_size.y = 35
	_admin_switch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_admin_switch.add_theme_constant_override("h_separation", 10)
	UiTheme.style_toggle(_admin_switch)
	UiTheme.respond(_admin_switch)
	column.add_child(_admin_switch)
	_admin_note = UI.label(column, "", 14, UiTheme.C_MUTED)
	_admin_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_admin_switch.set_pressed_no_signal(Loadout.admin)
	_admin_switch.toggled.connect(_set_admin)
	_set_admin(Loadout.admin)


func _set_admin(enabled: bool) -> void:
	Loadout.set_admin(enabled)
	_admin_switch.text = "관리자 모드   " + ("켜짐" if enabled else "꺼짐")
	UiTheme.apply_font(_admin_switch, 18, Art.GOOD if enabled else Art.LIGHT, "semibold")
	_admin_note.text = "전체 해금  ·  기록 및 저장 제외" if enabled else "심연 · 무기 · 도전 보상 체험"
	_armory_button.text = tr("무기고") + " " + Loadout.weapon_progress()
	if _continue_button:
		_continue_button.disabled = enabled
		_continue_button.tooltip_text = "관리자 모드를 끄면 이어할 수 있습니다." if enabled else ""


func _open_training() -> void:
	_reset_panel(_open_selection.bind("normal"))
	var body := UI.modal(_selection, "일반 전투  /  연습 · 자유 조합", 1080, _close_selection)
	var selector := preload("res://scripts/arsenal/selector.gd").new()
	body.add_child(selector)
	selector.setup(_launch_training, {}, _normal_trial)


func _launch_training(config: Dictionary, trial: String) -> void:
	Loadout.lab_config = config
	if config.mode == "range":
		Loadout.practice = config.weapons[0]
	_start_run(trial)


func _sync_landing() -> void:
	if not is_inside_tree() or not is_instance_valid(_codex_overlay):
		return
	var show_menu := not (_selection.visible or _codex_overlay.visible or settings_modal.visible)
	_actions.visible = show_menu
	_admin_panel.visible = show_menu
	_menu_row.visible = show_menu
	_menu_title.visible = show_menu
	_web_landing(show_menu)


func _exit_tree() -> void:
	_web_landing(false)


func _web_landing(visible_now: bool) -> void:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("window.arenaSetLanding?.(%s)" % JSON.stringify(visible_now))


func _reset_panel(back := Callable()) -> void:
	_back = back
	for child in _selection.get_children():
		_selection.remove_child(child)
		child.queue_free()
	_selection.show()
	_sync_landing()


func _open_selection(mode: String) -> void:
	_reset_panel(Callable() if mode == "armory" else desk.modes)
	var panel := UiTheme.modal(_selection, 1100)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 20)
	panel.add_child(stack)
	var header := HBoxContainer.new()
	stack.add_child(header)
	var title := _section_title({"normal": "일반 전투", "challenge": "챌린지", "armory": "무기고"}[mode], 30)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	if mode == "normal":
		UI.label(header,"중간 보스 1분마다  ·  최종전 10분",16,UiTheme.C_MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var back := _make_btn("돌아가기", Vector2(112, 40))
	back.pressed.connect(_close_selection)
	header.add_child(back)
	if mode == "armory":
		_build_armory(stack)
		return
	if mode == "normal":
		_build_normal_options(stack)
		return
	stack.add_child(_muted_label("타원형 성소  ·  5분간 생존한 뒤 보스를 처치하세요.", 17))
	var content := UI.row(stack)
	content.add_theme_constant_override("separation",24)
	var list := GridContainer.new()
	list.columns = 2
	list.add_theme_constant_override("h_separation",10)
	list.add_theme_constant_override("v_separation",10)
	content.add_child(list)
	var detail := UI.column(content,13)
	var selected := ""
	for id in Loadout.CHALLENGES:
		var done: bool = id in Loadout.completed
		if not done and selected.is_empty():
			selected = id
		var btn := UI.button(list,tr(Loadout.TRIALS[id].title)+"\n"+tr("완료" if done else "도전"),_trial_info.bind(detail,list,id))
		btn.name = id
		btn.custom_minimum_size = Vector2(222,84)
		btn.icon = Art.icon(id)
		btn.add_theme_constant_override("icon_max_width",42)
		btn.add_theme_constant_override("h_separation",14)
		btn.add_theme_color_override("icon_normal_color",Art.GOOD if done else Art.GOLD)
	_trial_info(detail,list,selected if selected != "" else Loadout.CHALLENGES[0])


func _trial_info(detail: VBoxContainer, list: Container, id: String) -> void:
	for c in detail.get_children():
		detail.remove_child(c)
		c.queue_free()
	UiTheme.appear(detail)
	if id in Loadout.CHALLENGES:
		for b in list.get_children():
			UiTheme.style_button(b, b.name == id)
	else:
		_select_difficulty(list, id)
		if id.is_empty():
			_base_difficulty_info(detail, list)
			return
	var d: Dictionary = Loadout.TRIALS[id]
	var heading := UI.row(detail)
	var crest := TextureRect.new()
	crest.custom_minimum_size = Vector2(46,46)
	crest.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	crest.texture = Art.icon(id if id in Loadout.CHALLENGES else "rise")
	crest.modulate = Art.GOLD
	heading.add_child(crest)
	UI.label(heading,d.title,23,UiTheme.C_ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if not Loadout.has_reward(id):
		UI.button(heading,"추적 해제" if Loadout.options.goal == id else "목표 추적",desk.track.bind(id,detail,list))
	if id in Loadout.CHALLENGES:
		var cleared := Loadout.CHALLENGES.filter(func(key): return key in Loadout.completed).size()
		UI.label(detail,"%s    ·    %s %d / %d" % [tr("챌린지"),tr("완료"),cleared,Loadout.CHALLENGES.size()],16,Art.GOOD)
	UI.label(detail,d.rule,18,UiTheme.C_TEXT,true)
	var n := Loadout.ASCENSIONS.find(id)
	if n > 0:
		UI.label(detail,"이전 단계 누적 효과",16,UiTheme.C_ACCENT)
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		scroll.custom_minimum_size.y = 72
		detail.add_child(scroll)
		var rules := UI.column(scroll,4)
		for i in range(n-1,-1,-1):
			UI.label(rules,"%d   %s" % [i+1, tr(Loadout.TRIALS[Loadout.ASCENSIONS[i]].rule)],15,UiTheme.C_MUTED,true)
	elif n == 0:
		UI.label(detail,"승리하면 다음 단계가 열립니다. 이전 단계의 규칙도 유지됩니다.",16,UiTheme.C_MUTED,true)
	_reward_panel(detail,id)
	if id in Loadout.CHALLENGES:
		var pad := Control.new()
		pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
		detail.add_child(pad)
		UI.button(detail,"도전 시작",_start_run.bind(id),true)


func _reward_panel(detail: VBoxContainer, id: String, preview := false) -> void:
	var d: Dictionary = Loadout.TRIALS[id]
	var prize := PanelContainer.new()
	UiTheme.apply_slot(prize)
	detail.add_child(prize)
	var inner := UI.row(prize)
	if d.has("weapon"):
		var icon := TextureRect.new()
		icon.texture = _icon_for(d.weapon)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.custom_minimum_size = Vector2(86,64)
		inner.add_child(icon)
	var reward := UI.column(inner)
	reward.alignment = BoxContainer.ALIGNMENT_CENTER
	var caption := tr("획득 완료" if id in Loadout.completed else "첫 승리 보상")
	if preview:
		caption = tr(d.title) + " " + caption
	UI.label(reward,caption+"   /   "+tr(Loadout.reward_name(id)),18,UiTheme.C_ACCENT,true)
	var extra := Loadout.extra_reward(id)
	if extra != "":
		UI.label(reward,extra,16,UiTheme.C_TEXT,true)
	if d.get("effect","") != "":
		UI.label(reward,tr("일반 전투")+"  ·  "+tr(d.effect),16)


func _tree_page(wid: String) -> void:
	_reset_panel(_open_selection.bind("armory"))
	var body := UI.modal(_selection,WeaponCatalog.get_by_id(wid).name+"   /   특성 트리",1080,_close_selection)
	UI.tree(UI.scroll(body,448),wid)
	_practice_button(body, wid)


func _practice_button(parent: Control, wid: String) -> void:
	var caption := "사격장에서 체험" if wid in Loadout.locked_weapons() else "사격장에서 사용"
	UI.button(parent, caption, _practice.bind(wid), true).name = "PracticeWeapon"


func _practice(wid: String) -> void:
	if wid in WeaponCatalog.pickable_ids():
		Loadout.practice = wid
		Loadout.lab_config = {"mode":"range","weapons":[wid],"build":{wid:["","",""]}}
		_start_run()


func _history() -> void:
	_reset_panel()
	var body := UI.modal(_selection,"전투 기록",1080,_close_selection)
	var controls := UI.row(body)
	UI.button(controls,["전체","승리","패배","즐겨찾기"][history_filter],_filter)
	UI.button(controls,["최근순","처치순","생존순"][history_order],_sort)
	UI.button(controls,"모드별 최고 기록",desk.scores)
	var split := UI.row(body)
	var list := UI.scroll(split,390)
	list.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.get_parent().size_flags_stretch_ratio = 1.85
	UI.label(list,"최근 20판  ·  기록을 누르면 빌드가 표시됩니다.",16,UiTheme.C_ACCENT)
	var entries: Array = Game.book.favorites.duplicate() if history_filter == 3 else Game.book.history.duplicate()
	if history_order > 0:
		var key := "kills" if history_order == 1 else "time"
		entries.sort_custom(func(a,b): return a[key] > b[key])
	var shown := 0
	for record in entries:
		if (history_filter == 1 and not record.won) or (history_filter == 2 and record.won):
			continue
		shown += 1
		UI.button(list,UI.summary(record),_record.bind(record))
	if shown == 0:
		UI.label(list,"해당하는 기록이 없습니다.")
	var col := UI.column(split,14)
	UI.label(col,"무기별 최고 누적 피해",17,UiTheme.C_ACCENT)
	for id in WeaponCatalog.pickable_ids():
		var h := UI.row(col)
		UI.label(h,WeaponCatalog.get_by_id(id).name,16).size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UI.label(h,str(roundi(Game.book.best.get(id,0))),16,UiTheme.C_ACCENT)


func _record(record: Dictionary) -> void:
	_reset_panel(_history)
	var body := UI.modal(_selection,UI.summary(record),866,_close_selection)
	var actions := UI.row(body)
	UI.button(actions,"즐겨찾기 해제" if record in Game.book.favorites else "즐겨찾기",desk.favorite.bind(record))
	UI.button(actions,"기록 이미지 저장",desk.share).name = "SaveImage"
	UI.details(UI.scroll(body,424),record)


func _filter():
	history_filter = (history_filter+1)%4
	_history()


func _sort():
	history_order = (history_order+1)%3
	_history()


func _resume(automatic := false) -> void:
	if Game.book.prepare(automatic):
		get_tree().change_scene_to_file("res://scenes/main.tscn")
	else:
		_reset_panel()
		var body := UI.modal(_selection,"이어하기",600,_close_selection)
		UI.label(body,"저장된 전투를 읽을 수 없습니다.")


func _rewards() -> void:
	_reset_panel(_open_selection.bind("armory"))
	var body := UI.modal(_selection,"도전 보상 장착",950,_close_selection)
	UI.label(body,"시작·무기 특성은 일반 전투에만 적용됩니다. 외형과 칭호는 모든 모드에 적용됩니다.",16)
	var cols := UI.row(body)
	for key in ["perk","costume","epithet"]:
		var col := UI.column(cols)
		UI.label(col,{"perk":"시작 / 무기 특성","costume":"외형","epithet":"칭호"}[key],19,UiTheme.C_ACCENT)
		UI.button(col,"기본",_wear.bind(key,""),Loadout.get(key)=="")
		if key == "epithet" and (Loadout.admin or Game.book.synergies.size() == UI.Catalog.data.combos.size()):
			UI.button(col,UI.Catalog.TITLE,_wear.bind(key,"synergy_master"),Loadout.epithet=="synergy_master")
		for id in Loadout.TRIALS:
			var d: Dictionary = Loadout.TRIALS[id]
			if not d.has("reward"):
				continue
			var slot := "perk" if d.effect != "" else ("costume" if d.reward.begins_with("외형") else "epithet")
			if slot == key:
				var got := Loadout.has_reward(id)
				var caption := str(d.reward).get_slice(" · ",1)
				caption += ("  ·  " + d.effect if not d.effect.is_empty() else "") if got else ("  /  "+d.title)
				UI.button(col,caption,_wear.bind(key,id),Loadout.get(key)==id).disabled = not got


func _wear(key: String,id: String) -> void:
	Loadout.set(key,id)
	Loadout.save_settings()
	_rewards()


func _build_armory(stack: VBoxContainer) -> void:
	var summary := UI.row(stack)
	UI.label(summary,tr("사용 가능")+"   "+Loadout.weapon_progress(),20,Art.GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.button(summary,"무기 성능 비교",desk.compare)
	UI.button(summary,"도전 보상 장착",_rewards)
	_back = _leave_armory
	var split := UI.row(stack)
	split.add_theme_constant_override("separation",24)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",8)
	grid.add_theme_constant_override("v_separation",8)
	split.add_child(grid)
	var detail := UI.column(split,10)
	var ids := WeaponCatalog.pickable_ids()
	var trials := {}
	for id in Loadout.weapon_trials():
		var wid: String = Loadout.TRIALS[id].weapon
		ids.erase(wid)
		trials[wid] = id
	ids.append_array(trials.keys())
	if _armory_id not in ids:
		_armory_id = ids[0]
	var seen := ConfigFile.new()
	seen.load("user://armory_seen.cfg")
	for wid in ids:
		var trial: String = trials.get(wid,"")
		var locked := trial != "" and not Loadout.has_reward(trial)
		var btn := UI.button(grid,"",_inspect_weapon.bind(wid,detail,grid,trials,seen,true))
		btn.name = wid
		btn.custom_minimum_size = Vector2(144,130)
		btn.icon = _icon_for(wid)
		btn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
		btn.expand_icon = true
		btn.add_theme_constant_override("icon_max_width",76)
		var state := "기본 지급" if trial=="" else ("잠김" if locked else "해금 완료")
		if locked:
			for k in ["normal","hover","focus","pressed"]:
				btn.add_theme_color_override("icon_"+k+"_color",Color("211920"))
			btn.tooltip_text = tr(Loadout.TRIALS[trial].title)+"  ·  "+tr("잠김")
		elif Loadout.admin and trial != "" and trial not in Loadout.completed:
			state = "관리자 체험"
		elif trial!="" and not seen.has_section_key("read",wid):
			state = "NEW"
		btn.text = tr(WeaponCatalog.get_by_id(wid).name)+"\n"+tr(state)
	_inspect_weapon(_armory_id,detail,grid,trials,seen,false)


func _inspect_weapon(wid,detail,grid,trials,seen,clicked: bool) -> void:
	_armory_id = wid
	var locked: bool = wid in Loadout.locked_weapons()
	if clicked and not locked and not Loadout.admin and trials.has(wid):
		seen.set_value("read",wid,true)
		seen.save("user://armory_seen.cfg")
	for btn in grid.get_children():
		UiTheme.style_button(btn,btn.name==wid)
		UiTheme.apply_font(btn,15,Art.GOLD if btn.name==wid or btn.text.ends_with("NEW") else Art.LIGHT)
		if btn.name==wid and clicked:
			btn.text = btn.text.replace("NEW",tr("해금 완료"))
		if btn.text.ends_with("NEW"):
			btn.add_theme_constant_override("outline_size",0)
	for c in detail.get_children():
		detail.remove_child(c)
		c.queue_free()
	var profiles := UI.armory_profiles()
	var w: Dictionary = profiles[wid]
	var heading := UI.row(detail)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(150,100)
	icon.texture = _icon_for(wid)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	heading.add_child(icon)
	var info := UI.column(heading,5)
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	UI.label(info,w.name,24,Art.GOLD)
	UI.label(info,UI.weapon_summary(wid),16,UiTheme.C_TEXT,true,1)
	if locked:
		icon.self_modulate = Color("1a1316")
		var padlock := TextureRect.new()
		padlock.texture = Art.icon("lock")
		padlock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		padlock.mouse_filter = Control.MOUSE_FILTER_IGNORE
		padlock.position = Vector2(57,32)
		padlock.size = Vector2(36,36)
		padlock.modulate = Art.GOLD
		icon.add_child(padlock)
		UI.label(info,tr("잠김")+"   /   "+tr("%s 클리어") % tr(Loadout.TRIALS[trials[wid]].title),16,Art.BAD)
	UI.label(info,tr("최고 누적 피해")+"    "+str(roundi(Game.book.best.get(wid,0))),16)
	var other: Dictionary = profiles.get(_pin,{}) if _pin!=wid else {}
	if not other.is_empty():
		UI.label(detail,tr(w.name)+"    /    "+tr(other.name),16,Art.GOLD)
	for stat in [["피해 × 탄수","damage"],["발사 간격","cooldown"],["사거리","range"],["탄약 소모","cost"],["초당 회복","recovery"]]:
		var key: String = stat[1]
		var h := UI.row(detail)
		UI.label(h,stat[0],16).custom_minimum_size.x = 108
		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.custom_minimum_size.y = 9
		bar.show_percentage = false
		bar.max_value = 0.001
		for id in WeaponCatalog.pickable_ids():
			bar.max_value = maxf(bar.max_value,_metric(profiles[id],key))
		bar.value = _metric(w,key)
		for state in ["fill","background"]:
			var st := StyleBoxFlat.new()
			st.bg_color = Art.GOLD if state=="fill" else Art.INK
			bar.add_theme_stylebox_override(state,st)
		h.add_child(bar)
		var color := Art.LIGHT
		if not other.is_empty():
			var diff := (_metric(w,key)-_metric(other,key))*(-1 if key in ["cost","cooldown"] else 1)
			color = Art.LIGHT if is_zero_approx(diff) else (Art.GOOD if diff>0 else Art.BAD)
		UI.label(h,_metric_text(w,key),16,color).custom_minimum_size.x = 92
		if not other.is_empty():
			UI.label(h,_metric_text(other,key),16,UiTheme.C_MUTED).custom_minimum_size.x = 92
	var actions := UI.row(detail)
	var pin_btn := UI.button(actions,"고정 해제" if _pin==wid else "비교 고정",func():
		_pin = "" if _pin==wid else wid
		_inspect_weapon(wid,detail,grid,trials,seen,true),_pin==wid)
	pin_btn.name = "PinWeapon"
	UI.button(actions,"특성 트리",_tree_page.bind(wid)).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_practice_button(detail, wid)
	UiTheme.appear(detail)


func _leave_armory() -> void:
	_back = Callable()
	_pin = ""
	_close_selection()


func _metric(w: Dictionary,key: String) -> float:
	return w.damage*w.pellets if key=="damage" else w[key]


func _metric_text(w: Dictionary,key: String) -> String:
	if key=="damage":
		return "%s × %d" % [snappedf(w.damage,0.01),w.pellets]
	return "%.3fs"%_metric(w,key) if key == "cooldown" else str(snappedf(w[key],0.01))


func _close_selection() -> void:
	if _back.is_valid():
		_back.call()
		return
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
	var split := UI.row(stack)
	split.add_theme_constant_override("separation",32)
	# 규칙이 긴 단계로 바꿔도 선택 버튼과 시작 버튼을 같은 위치에 둔다.
	split.custom_minimum_size.y = 448
	var field := UI.column(split,12)
	field.custom_minimum_size.x = 426
	field.size_flags_horizontal = Control.SIZE_FILL
	UI.label(field,"성소 선택",19,Art.GOLD)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	field.add_child(grid)
	_stage_btns.clear()
	for id in Loadout.STAGE_ORDER:
		var button := _make_btn(Loadout.STAGE_NAMES[id], Vector2(190, 46))
		button.name = id
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(_set_stage.bind(id))
		grid.add_child(button)
		_stage_btns[id] = button
	_set_stage(Loadout.stage)
	field.add_child(_build_field_options())
	_developer_toggle = CheckBox.new()
	UiTheme.style_toggle(_developer_toggle)
	_developer_toggle.text = "개발자 모드  ·  기본 난이도 전용"
	UiTheme.apply_font(_developer_toggle,16,UiTheme.C_MUTED)
	field.add_child(_developer_toggle)
	UI.label(field,"관리자 모드  ·  전체 해금, 기록 및 저장 제외" if Loadout.admin else "개발자 모드에서는 기록과 저장이 비활성화됩니다.",14,UiTheme.C_MUTED,true)

	var options := UI.column(split,12)
	var head := UI.row(options)
	UI.label(head,"난이도",19,Art.GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var count := Loadout.ASCENSIONS.filter(func(key): return key in Loadout.completed).size()
	UI.label(head,"%s  %d / %d" % [tr("심연"), count, Loadout.ASCENSIONS.size()],16,Art.GOOD)
	var list := UI.row(options)
	list.add_theme_constant_override("separation",5)
	var detail := UI.column(options,9)
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for i in Loadout.ASCENSIONS.size()+1:
		var id: String = "" if i == 0 else Loadout.ASCENSIONS[i-1]
		var btn := UI.button(list,"기본" if i == 0 else str(i),_trial_info.bind(detail,list,id))
		btn.name = "DifficultyBase" if i == 0 else id
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size = Vector2(58 if i == 0 else 39,44)
		if i > 0:
			var state := "완료" if id in Loadout.completed else ("도전" if Loadout.can_enter(id) else "잠김")
			btn.tooltip_text = tr(Loadout.TRIALS[id].title)+"  ·  "+tr(state)
	_normal_start = _make_btn("", Vector2(240, 54))
	_normal_start.name = "StartNormal"
	UiTheme.style_cta_button(_normal_start)
	_normal_start.pressed.connect(_start_normal)
	var actions := UI.row(stack)
	_normal_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	actions.add_child(_normal_start)
	var training := UI.button(actions,"연습 · 자유 조합",_open_training)
	training.name = "Training"
	training.custom_minimum_size = Vector2(270,54)
	training.icon = Art.icon("bolt")
	training.add_theme_constant_override("icon_max_width",25)
	training.add_theme_constant_override("h_separation",10)
	training.tooltip_text = "모든 무기와 특성을 사용해 볼 수 있습니다. 기록과 해금은 남지 않습니다."
	_trial_info(detail,list,"")


func _select_difficulty(list: Container, id: String) -> void:
	_normal_trial = id
	_developer_toggle.disabled = not id.is_empty()
	if _developer_toggle.disabled:
		_developer_toggle.button_pressed = false
	for b in list.get_children():
		var key := "" if b.name == "DifficultyBase" else str(b.name)
		UiTheme.style_button(b,key == id)
		for state in ["normal","pressed","focus","hover"]:
			b.get_theme_stylebox(state).set_content_margin_all(3)
		if key != id and key != "":
			if key in Loadout.completed:
				b.add_theme_color_override("font_color",Art.GOOD)
			elif not Loadout.can_enter(key):
				b.add_theme_stylebox_override("normal", UiTheme.pixel_box(Art.INK,Color("5b4761"),3,3))
				b.add_theme_color_override("font_color",Color("b19c94"))
	_normal_start.disabled = not id.is_empty() and not Loadout.can_enter(id)
	if _normal_start.disabled:
		var previous: String = Loadout.ASCENSIONS[Loadout.ASCENSIONS.find(id)-1]
		_normal_start.text = tr("%s 클리어 후 도전 가능") % tr(Loadout.TRIALS[previous].title)
	else:
		_normal_start.text = tr("전투 시작")+"   ·   "+tr("기본" if id.is_empty() else Loadout.TRIALS[id].title)


func _base_difficulty_info(detail: VBoxContainer, list: Container) -> void:
	UI.label(detail,"기본 난이도",23,UiTheme.C_ACCENT)
	UI.label(detail,"추가 규칙 없이 플레이합니다. 위의 숫자를 누르면 심연 단계별 규칙과 보상을 볼 수 있습니다.",17,UiTheme.C_TEXT,true)
	for id in Loadout.ASCENSIONS:
		if not Loadout.has_reward(id) and Loadout.can_enter(id):
			var preview := UI.button(detail,tr("%s 규칙 보기") % tr(Loadout.TRIALS[id].title),_trial_info.bind(detail,list,id))
			preview.icon = Art.icon("rise")
			preview.add_theme_constant_override("icon_max_width",32)
			_reward_panel(detail,id,true)
			break


func _start_normal() -> void:
	Loadout.developer = _normal_trial.is_empty() and _developer_toggle.button_pressed
	_start_run(_normal_trial)


func _build_field_options() -> Control:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var head := Label.new()
	head.text = "전장 설정"
	UiTheme.apply_font(head, 18, UiTheme.C_ACCENT, "semibold")
	box.add_child(head)
	box.add_child(_test_slider("맵 크기", 0.0, WorldWrap.MAX_MAP_SCALE, 0.05, Loadout.map_scale, Loadout.set_map_scale))
	var structures := CheckBox.new()
	UiTheme.style_toggle(structures)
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


func _open_synergies() -> void:
	_reset_panel()
	var body := UI.modal(_selection,"속성 도감",1090,_close_selection)
	body.add_child(preload("res://scripts/synergy_guide.gd").new())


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
	var panel := UiTheme.modal(_codex_overlay, 1030)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 12)
	panel.add_child(outer)

	var head := HBoxContainer.new()
	outer.add_child(head)
	var title := Label.new()
	title.text = "게임 정보  ·  몬스터 도감"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UiTheme.apply_font(title, 24, UiTheme.C_TEXT, "semibold")
	head.add_child(title)
	var close := _make_btn("닫기", Vector2(100, 40))
	close.pressed.connect(func() -> void: _codex_overlay.visible = false)
	head.add_child(close)

	outer.add_child(load("res://scripts/monster_guide.gd").new())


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
	v.add_child(_muted_label("사이비 광신도들이 납치한 고양이를 구출하러 성소를 떠납니다.\n좌클릭은 무기 1, 우클릭은 무기 2입니다. 쉬는 무기는 탄약이 회복됩니다."))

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
	if not id.is_empty() and not (Loadout.can_enter(id) or (Loadout.sandbox() and id in Loadout.TRIALS)):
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
		ICON_DIR + "elemental/" + weapon_id + ".png",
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
	meta.text = "피해 %.0f / 소모 %.1f" % [
		float(w.get("damage", 0.0)),
		float(w.get("cost", 0)),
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

	var lines := [
		UI.weapon_summary(id),
		"피해: %.1f" % float(w["damage"]),
		"공격 간격: %.2fs" % float(w["cooldown"]),
		"사거리: %.0f" % float(w["range"]),
		"탄약 소모 %.1f" % float(w.get("cost",0)),
		"종류: %s" % str(w["kind"]),
	]
	if int(w.get("pierce", 0)) > 0:
		lines.append("관통: %d" % int(w["pierce"]))
	if int(w.get("pellets", 1)) > 1:
		lines.append("펠릿: %d" % int(w["pellets"]))
	for line in lines:
		var lab := Label.new()
		lab.text = line
		EffectTips.watch(lab,1)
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
