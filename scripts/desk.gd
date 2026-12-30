extends Node

const UI = preload("res://scripts/ledger_ui.gd")
@onready var menu = get_parent()


func page(title: String, width := 840, back := Callable()) -> VBoxContainer:
	menu._reset_panel(back)
	return UI.modal(menu._selection,title,width,menu._close_selection)


func has_save() -> bool:
	for path in [Game.book.AUTO,Game.book.SLOT]:
		if FileAccess.file_exists(path) or FileAccess.file_exists(path+".bak") or FileAccess.file_exists(path+".tmp"):
			return true
	return false


func resume() -> void:
	var body := page("이어하기",640)
	for path in [Game.book.SLOT,Game.book.AUTO]:
		var slot: Dictionary = Game.book.read_data(path)
		var caption := "자동 저장" if path == Game.book.AUTO else "수동 저장"
		if slot.is_empty():
			UI.label(body,caption+"   ·   "+("읽기 실패" if FileAccess.file_exists(path) else "비어 있음"))
			continue
		if Game.book.recovered.has(path):
			caption += " (복구)"
		var mode: String = Game.mode_title(slot.rules.stage, slot.rules.trial, slot.get("series",""))
		UI.button(body,"%s    /    %s     %02d:%02d    Lv.%d" % [caption,mode,int(slot.time)/60,int(slot.time)%60,slot.player.level], menu._resume.bind(path==Game.book.AUTO))


func modes() -> void:
	var body := page("전투 선택",970)
	var choices := UI.row(body)
	for key in ["normal","challenge"]:
		var btn := UI.button(choices,{"normal":"일반 전투","challenge":"챌린지"}[key],menu._open_selection.bind(key),key=="normal")
		btn.name = key
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.custom_minimum_size.y = 116
		btn.icon = menu.Art.icon(key)
		btn.add_theme_constant_override("icon_max_width",64)
		btn.add_theme_constant_override("h_separation",18)
		UiTheme.apply_font(btn,21,UiTheme.C_TEXT,"semibold")
	var date := Time.get_date_string_from_system(true)
	var trial: Dictionary = Loadout.TRIALS[Loadout.CHALLENGES[date.hash()%Loadout.CHALLENGES.size()]]
	UI.label(body,"추가 전투  ·  심연과 챌린지 보상은 해금되지 않습니다.",16,UiTheme.C_ACCENT)
	for pair in [["endless","30분 후 태양의 사도를 격파하고 5분마다 다시 상대하세요."],
		["rush","2초 후 시작  ·  여섯 보스를 차례로 처치하세요."],
		["daily",date+" UTC  ·  "+tr(trial.title)+"  /  "+tr(trial.rule)]]:
		var panel := PanelContainer.new()
		UiTheme.apply_slot(panel)
		body.add_child(panel)
		var line := UI.row(panel)
		var launch_btn := UI.button(line,Game.SERIES[pair[0]],launch.bind(pair[0]))
		launch_btn.custom_minimum_size.x = 192
		launch_btn.icon = menu.Art.icon(pair[0])
		launch_btn.add_theme_constant_override("icon_max_width",32)
		UI.label(line,pair[1],16,UiTheme.C_TEXT,true).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := UI.row(body)
	var input := LineEdit.new()
	input.placeholder_text = "시드 입력"
	input.max_length = 32
	input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(input)
	var start := UI.button(h,"시드 전투",func(): launch("seed", input.text))
	start.disabled = true
	input.text_changed.connect(func(t): start.disabled = t.strip_edges().is_empty())
	UI.label(body,"같은 시드는 같은 난수로 시작합니다. 해금 상태와 행동에 따라 결과가 달라집니다.",15,UiTheme.C_MUTED,true)


func launch(mode: String, code := "") -> void:
	Loadout.developer = false
	Game.set_series(mode,code)
	Sfx.ensure_web_unlocked()
	get_tree().change_scene_to_file("res://scenes/main.tscn")


func track(id,detail,list) -> void:
	Loadout.options.goal = "" if Loadout.options.goal == id else id
	Loadout.save_settings()
	menu._trial_info(detail,list,id)


func compare() -> void:
	var body := page("무기 성능 비교",920,menu._open_selection.bind("armory"))
	UI.label(body,"증강 없이 시작 특성을 반영했습니다. 회복량은 초당 탄약 게이지 기준입니다.",16,UiTheme.C_ACCENT)
	var grid := GridContainer.new()
	grid.columns = 7
	grid.add_theme_constant_override("h_separation",20)
	grid.add_theme_constant_override("v_separation",14)
	body.add_child(grid)
	for title in ["무기","속성","피해 × 탄수","발사 간격","사거리","소모량","회복량"]:
		UI.label(grid,title,17,UiTheme.C_ACCENT)
	var profiles := UI.armory_profiles()
	for id in WeaponCatalog.pickable_ids():
		var w: Dictionary = profiles[id]
		for text in [tr(w.name) + ("  ·  "+tr("잠김") if id in Loadout.locked_weapons() else ""),AugmentCatalog.LabCards.STANCE[id][0],"%s × %d"%[snappedf(w.damage,0.01),w.pellets],"%.3fs"%w.cooldown,str(w.range),"%.1f"%w.cost,"%.1f"%w.recovery]:
			UI.label(grid,text,16)


func scores() -> void:
	var body := page("모드별 최고 기록",820,menu._history)
	var list := UI.scroll(body,400)
	if Game.book.records.is_empty():
		UI.label(list,"전투를 마치면 기록이 남습니다.")
	for mode in Game.book.records:
		var r: Dictionary = Game.book.records[mode]
		UI.label(list,"%s    ·    처치 %d    /    생존 %02d:%02d    /    최단 승리 %s" % [mode,r.kills,int(r.time)/60,int(r.time)%60,"%02d:%02d"%[int(r.clear_time)/60,int(r.clear_time)%60] if r.clear_time else "—"],17)


func favorite(record: Dictionary) -> void:
	if record in Game.book.favorites:
		Game.book.favorites.erase(record)
	elif Game.book.favorites.size() >= 100:
		OS.alert("즐겨찾기는 100개까지 저장할 수 있습니다.")
		return
	else:
		Game.book.favorites.push_front(record)
	if not Game.book.save_history():
		OS.alert("기록 저장 실패")
	menu._record(record)


func share() -> void:
	UI.save_image(menu._selection.find_child("SaveImage",true,false))


func settings() -> void:
	var body := page("설정",810)
	var top := UI.row(body)
	UI.button(top,"소리 및 키 설정",audio)
	UI.button(top,"플레이 안내",guide)
	UI.button(top,"저장 데이터",transfer)
	UI.button(top,"업데이트 및 제작진",credits)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation",12)
	grid.add_theme_constant_override("v_separation",7)
	body.add_child(grid)
	var captions := {"low":"저사양 모드","flash":"피격 점멸","contrast":"색각 보조","large":"큰 글자","motion":"전환 연출","autosave":"자동 저장","cursor":"조준점 강조"}
	for key in captions:
		var toggle := CheckButton.new()
		UiTheme.style_toggle(toggle)
		toggle.text = captions[key]
		toggle.button_pressed = Loadout.options[key]
		toggle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		UiTheme.apply_font(toggle,16,UiTheme.C_TEXT)
		toggle.toggled.connect(set_option.bind(key))
		grid.add_child(toggle)
	for item in [["hud_scale","HUD 크기",0.8,1.2,0.05],["hud_alpha","HUD 불투명도",0.45,1.0,0.05],["opacity","효과 불투명도",0.15,1.0,0.05],["touch","터치 크기",0.8,1.3,0.05],["inset","터치 여백",0,60,5]]:
		var row := UI.row(body)
		UI.label(row,item[1],16).custom_minimum_size.x = 144
		var slider := HSlider.new()
		UiTheme.style_slider(slider)
		slider.min_value = item[2]
		slider.max_value = item[3]
		slider.step = item[4]
		slider.value = Loadout.options[item[0]]
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(slider)
		var number := UI.label(row,str(slider.value))
		number.custom_minimum_size.x = 60
		slider.value_changed.connect(func(v): number.text = str(v))
		slider.value_changed.connect(set_option.bind(item[0]))
	var footer := UI.row(body)
	UI.button(footer,"전체 화면",fullscreen)
	for lang in ["ko","en","ja"]:
		UI.button(footer,{"ko":"한국어","en":"English","ja":"日本語"}[lang],language.bind(lang),lang == Loadout.options.language)
	UI.label(body,"자동 저장은 60초마다 최근 전투를 교체합니다. 수동 저장은 유지됩니다.",15,UiTheme.C_MUTED,true)


func set_option(value,key) -> void:
	Loadout.options[key] = int(value) if key=="inset" else value
	Loadout.save_settings()


func fullscreen() -> void:
	var win := get_window()
	win.mode = Window.MODE_WINDOWED if win.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN


func language(lang: String) -> void:
	set_option(lang,"language")
	TranslationServer.set_locale(lang)
	get_tree().reload_current_scene()


func audio() -> void:
	menu._close_selection()
	menu._open_settings()


func guide() -> void:
	var body := page("플레이 안내",800,settings)
	for line in ["WASD  이동     /     Space  대시     /     E  상호작용     /     Esc  일시정지",
		"좌클릭으로 무기 1을, 우클릭으로 무기 2를 발사합니다. 일시정지 중 순서를 바꿀 수 있습니다.",
		"두 버튼을 함께 누르면 나중에 누른 무기를 쏩니다. 떼면 먼저 누른 무기를 계속 쏩니다.",
		"쉬는 무기는 탄약이 자동으로 회복됩니다. 한 자루만 들었다면 잠시 사격을 멈추세요.",
		"실버 특성은 무기 획득 즉시, 골드와 프리즘은 해당 무기의 능력치 강화 4회와 8회에 열립니다.",
		"지원 장비도 속성 반응을 일으킵니다. 예를 들어 불씨가 얼음을 녹이면 물에 전기를 흘릴 수 있습니다.",
		"터치  ·  왼쪽 스틱으로 이동하고 오른쪽의 1 또는 2를 끌어 조준하고 발사합니다.",
		"게임패드  ·  왼쪽 스틱 이동, 오른쪽 스틱 무기 1, RB와 오른쪽 스틱 무기 2",
		"LB 대시   /   Y 상호작용   /   Start 일시정지   /   A 선택   /   B 뒤로"]:
		UI.label(body,line,17,UiTheme.C_TEXT,true)
	UI.button(body,"다음 전투에서 안내 보기",set_option.bind(true,"guide"))


func credits() -> void:
	var body := page("업데이트 및 제작진",780,settings)
	UI.label(body,"SURVIVOR ARENA    /    "+str(ProjectSettings.get_setting("application/config/version")),22,UiTheme.C_ACCENT)
	for line in ["좌우 독립 사격  ·  무기별 성장과 탄약 회복  ·  속성 반응",
		"효과음 6종 개별 조절  ·  전투 성장 그래프와 CSV 저장",
		"추가 전투  ·  무한 모드, 보스 러시, 일일 도전, 시드 전투",
		"전투 분석  ·  마지막 10초, 즐겨찾기, 무기 비교 및 개인 기록",
		"편의 기능  ·  자동 저장, 화면 설정, 게임패드 및 터치 조정",
		"개발  ·  Survivor Arena 팀    /    Godot Engine 4.7",
		"글꼴  ·  Neo둥근모, Black Han Sans, Jua, Noto Sans KR"]:
		UI.label(body,line,17,UiTheme.C_TEXT,true)
	UI.button(body,"Godot Engine 라이선스",func(): OS.shell_open("https://godotengine.org/license/"))


func transfer() -> void:
	var body := page("저장 데이터",820,settings)
	UI.label(body,"해금 진행도와 최고 기록을 복사합니다. 가져오면 더 높은 기록을 유지합니다.",16,UiTheme.C_TEXT,true)
	UI.label(body,"최근 20판과 즐겨찾기 포함  ·  진행 중인 전투와 기기 설정은 제외",15,UiTheme.C_MUTED,true)
	var info := "%s   /   %s   /   %s   /   %d × %d" % [ProjectSettings.get_setting("application/config/version"),OS.get_name(),RenderingServer.get_current_rendering_method(),get_viewport().get_visible_rect().size.x,get_viewport().get_visible_rect().size.y]
	UI.label(body,info,15,UiTheme.C_MUTED,true)
	if Game.book.recovered.has(Game.book.HISTORY):
		UI.label(body,"전투 기록을 백업에서 복구했습니다.",16,UiTheme.C_ACCENT)
	var box := TextEdit.new()
	box.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	box.custom_minimum_size.y = 170
	box.text = JSON.stringify({"format":"arena-1","completed":Loadout.completed,"best":Game.book.best,"records":Game.book.records,"history":Game.book.history,"favorites":Game.book.favorites,"synergies":Game.book.synergies})
	body.add_child(box)
	var msg := UI.label(body,"다른 기기에서는 저장 코드를 붙여 넣으세요.",16,UiTheme.C_ACCENT)
	var row := UI.row(body)
	UI.button(row,"복사",func():
		box.select_all()
		box.copy()
		msg.text = "저장 코드 선택 완료")
	UI.button(row,"가져오기",func(): msg.text = import_progress(box.text))


func import_progress(text: String) -> String:
	if text.length() > 2000000:
		return "잘못된 저장 코드"
	var data = JSON.parse_string(text)
	if not data is Dictionary or data.get("format") != "arena-1" or not data.get("best") is Dictionary or not data.get("completed") is Array or not data.get("records") is Dictionary:
		return "잘못된 저장 코드"
	for key in ["history","favorites"]:
		var items = data.get(key,[])
		if not items is Array or items.size()>200:
			return "잘못된 저장 코드"
		for entry in items:
			if not valid_record(entry):
				return "잘못된 저장 코드"
	Game.book.migrate_history(data)
	preload("res://scripts/synergy_catalog.gd").merge_records(Game.book.synergies,data.get("synergies",{}))
	for id in Loadout.TRIALS:
		if id in data.completed and id not in Loadout.completed:
			Loadout.completed.append(id)
	for id in WeaponCatalog.pickable_ids():
		var amount = data.best.get(id)
		if amount is float and is_finite(amount):
			Game.book.best[id] = maxf(Game.book.best.get(id,0),amount)
	var names := Game.SERIES.values()+Loadout.STAGE_NAMES.values()
	for d in Loadout.TRIALS.values():
		names.append(d.title)
	for stage in Loadout.STAGE_NAMES:
		for id in Loadout.ASCENSIONS:
			names.append(Game.mode_title(stage, id, ""))
	for mode in names:
		if not data.records.get(mode) is Dictionary:
			continue
		var score: Dictionary = Game.book.records.get(mode,{"kills":0,"time":0,"clear_time":0,"rounds":0})
		for k in score:
			var value = data.records[mode].get(k)
			if value is float and value > 0 and value < 1e12:
				score[k] = mini(score[k],value) if k=="clear_time" and score[k]>0 else maxi(score[k],value)
		Game.book.records[mode] = score
	for key in ["history","favorites"]:
		var entries: Array = Game.book.get(key)
		for record in data.get(key,[]):
			if not entries.any(func(e): return e == record or (record.has("stamp") and absf(e.get("stamp",0)-record.stamp)<0.001)):
				entries.append(record)
		if key == "history":
			entries.sort_custom(func(a,b): return a.get("stamp",0) > b.get("stamp",0))
			Game.book.history = entries.slice(0,20)
	Loadout.save_settings()
	for b in menu._menu_row.get_children():
		if b.text.begins_with(tr("무기고")):
			b.text = tr("무기고")+" "+Loadout.weapon_progress()
	return "가져오기 완료" if Game.book.save_history() else "저장 실패"


func valid_record(entry) -> bool:
	if not entry is Dictionary or not entry.get("won") is bool:
		return false
	for k in ["mode","cause"]:
		if not entry.get(k) is String or entry[k].length() > 100:
			return false
	if not entry.get("code","") is String or not entry.get("stamp",0.0) is float:
		return false
	for k in ["time","kills","level","max","healed","received"]:
		if not entry.get(k) is float or not is_finite(entry[k]) or entry[k] < 0:
			return false
	if not entry.get("damage") is Dictionary or not entry.get("build") is Array or not entry.get("hits",[]) is Array:
		return false
	if not Game.book.valid_timeline(entry.get("timeline",[])):
		return false
	for amount in entry.damage.values():
		if not amount is float or not is_finite(amount) or amount < 0:
			return false
	for line in entry.build:
		if not line is String:
			return false
	for hit in entry.get("hits",[]):
		if not hit is Array or hit.size()!=3 or not hit[0] is float or not hit[1] is String or not hit[2] is float:
			return false
	return true
