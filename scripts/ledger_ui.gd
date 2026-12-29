extends RefCounted
const Catalog := preload("res://scripts/synergy_catalog.gd")


static func label(parent, caption: String, size := 17, color := Color("fff0d2"), wrap := false, grade := -1) -> Label:
	var item := Label.new()
	item.text = caption
	UiTheme.apply_font(item, size, color)
	if wrap:
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	EffectTips.watch(item,grade)
	parent.add_child(item)
	return item


static func button(parent, caption: String, callback: Callable, active := false) -> Button:
	var btn := Button.new()
	btn.text = caption
	btn.custom_minimum_size = Vector2(100, 38)
	btn.focus_mode = Control.FOCUS_NONE
	UiTheme.style_button(btn, active)
	UiTheme.apply_font(btn, 16, UiTheme.C_TEXT)
	btn.pressed.connect(callback)
	parent.add_child(btn)
	return btn


static func row(parent) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	parent.add_child(h)
	return h


static func column(parent, gap := 9) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", gap)
	parent.add_child(v)
	return v


static func scroll(parent, height: int) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.follow_focus = true
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.custom_minimum_size.y = height
	parent.add_child(sc)
	var v := column(sc)
	v.minimum_size_changed.connect(func():
		sc.custom_minimum_size.y = minf(height, v.get_combined_minimum_size().y)
	)
	return v


static func modal(root, title: String, width: int, close: Callable) -> VBoxContainer:
	var body := column(UiTheme.modal(root, width), 14)
	var h := row(body)
	label(h, title, 25, Color("ffdfad")).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button(h,"돌아가기", close)
	return body


static func armory_profiles() -> Dictionary:
	# 무기고도 플레이어와 같은 정지 사격 프로필을 읽는다.
	var sample = load("res://scripts/player.gd").new()
	sample.enable_arsenal()
	var result := {}
	for id in AugmentCatalog.LabCards.WEAPONS:
		sample.weapon_id = id
		result[id] = sample.lab.profile(id,{},false)
		result[id].reload = sample.lab.reload_duration(result[id].reload)
	sample.free()
	return result


static func weapon_summary(wid: String) -> String:
	var note := str(AugmentCatalog.LabCards.INNATE.get(wid,WeaponCatalog.get_by_id(wid).get("note","")))
	if wid in Catalog.FAMILIES:
		return "%s 계열  ·  %s" % [Catalog.FAMILIES[wid],TranslationServer.translate(note)]
	return note


static func tree(body, wid: String, choose: Callable = Callable(), owned := {}) -> void:
	var cards := AugmentCatalog.LabCards
	label(body,weapon_summary(wid),17,UiTheme.C_TEXT,true,0)
	label(body,"정지  ·  %s      이동  ·  %s" % cards.STANCE[wid],16,UiTheme.C_TEXT,true)
	label(body,"등급마다 증강 한 장을 고릅니다. 상자에서 같은 등급의 증강을 교체할 수 있습니다." if not choose.is_valid() else "사격장에서는 등급마다 증강 한 장을 자유롭게 선택하고 교체할 수 있습니다.",15,UiTheme.C_ACCENT,true)
	var path := Control.new()
	path.custom_minimum_size.y = 24
	body.add_child(path)
	path.draw.connect(func():
		var step := path.size.x / AugmentCatalog.BANDS.size()
		path.draw_line(Vector2(step/2,12),Vector2(path.size.x-step/2,12),UiTheme.C_BORDER,2)
		for i in AugmentCatalog.BANDS.size():
			var p := Vector2(step*(i+0.5),12)
			var col := AugmentCatalog.band_star_color(AugmentCatalog.BANDS[i])
			path.draw_rect(Rect2(p-Vector2(10,10),Vector2(20,20)),UiTheme.C_PANEL)
			path.draw_rect(Rect2(p-Vector2(9,9),Vector2(18,18)),col,false,2)
			for y in range(-2,3):
				var half := 5-2*absi(y)
				path.draw_rect(Rect2(p+Vector2(-half,y*2-1),Vector2(half*2,2)),col)
	)
	var cols := row(body)
	for tier in AugmentCatalog.BANDS:
		var col := column(cols)
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var color := AugmentCatalog.band_star_color(tier)
		label(col, AugmentCatalog.band_label(tier) + "  ·  " + {"silver":"발사 방식","gold":"연계 기능","prism":"최종 개조"}[tier], 18, color)
		for d in cards.cards.values():
			if d.kind != "augment" or d.get("weapon") != wid or d.get("tier") != tier:
				continue
			var panel := PanelContainer.new()
			UiTheme.apply_slot(panel, owned.has(d.id))
			col.add_child(panel)
			var slot := column(panel, 4)
			if d.has("unlock") and not Loadout.sandbox() and not Loadout.has_reward(d.unlock):
				label(slot,"잠김  /  "+Loadout.TRIALS[d.unlock].title, 16, UiTheme.C_MUTED)
				label(slot, d.name+"  ·  "+d.desc, 14, UiTheme.C_MUTED, true)
				continue
			if choose.is_valid():
				button(slot, ("◆  " if owned.has(d.id) else "") + d.name, choose.bind(d.id), owned.has(d.id))
			else:
				label(slot, d.name, 17, color)
			label(slot, d.desc, 15, UiTheme.C_TEXT, true)


static func summary(record: Dictionary) -> String:
	return "%s   ·   %s    %02d:%02d    Lv.%d    처치 %d" % [TranslationServer.translate(record.mode),TranslationServer.translate("승리" if record.won else "패배"), int(record.time)/60, int(record.time)%60, record.level, record.kills]


static func details(body, record: Dictionary, full := true) -> void:
	label(body,"최대 피해 %d     받은 피해 %d     회복 %d" % [record.max, record.received, record.healed], 16, UiTheme.C_ACCENT)
	if not record.won:
		label(body,"사망 원인  ·  " + record.cause, 16, Color("ffad8e"))
	var ids: Array = record.damage.keys()
	ids.sort_custom(func(a, b): return record.damage[a] > record.damage[b])
	var total := 0.0
	for id in ids:
		total += record.damage[id]
	for id in ids.slice(0, ids.size() if full else 5):
		var h := row(body)
		var def := WeaponCatalog.get_by_id(id)
		if def.is_empty():
			def = AugmentCatalog.get_by_id(id)
		label(h, "시너지" if id == "synergy" else def.get("name", id), 16).custom_minimum_size.x = 148
		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size.y = 10
		bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		bar.show_percentage = false
		bar.max_value = maxf(1, total)
		bar.value = record.damage[id]
		for key in ["background","fill"]:
			var st := StyleBoxFlat.new()
			st.bg_color = Color("321f1c") if key == "background" else Color("edab52")
			bar.add_theme_stylebox_override(key, st)
		h.add_child(bar)
		var amount := label(h,"%d   ·   %.1f%%   ·   %.1f DPS" % [record.damage[id], record.damage[id]*100/maxf(1, total), record.damage[id]/maxf(1,record.time)], 15)
		amount.custom_minimum_size.x = 248
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if full:
		report(body,record)
		if not record.get("code","").is_empty():
			label(body,"시드  ·  "+record.code,16,UiTheme.C_ACCENT)
		if not record.get("hits",[]).is_empty():
			label(body,"마지막 10초  ·  받은 피해",19,UiTheme.C_ACCENT)
			for hit in record.hits:
				label(body,"%02d:%02d    %s    −%.1f HP" % [int(hit[0])/60,int(hit[0])%60,hit[1],hit[2]],16)
		label(body,"최종 장비와 특성", 19, UiTheme.C_ACCENT)
		for line in record.build:
			label(body, line, 16, UiTheme.C_TEXT, true)

static func report(body, record: Dictionary) -> void:
	var points: Array = record.get("timeline",[])
	var header := row(body)
	label(header, "평균 DPS는 전체 전투 시간 기준입니다.",15,UiTheme.C_MUTED).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var export_btn := button(header,"CSV 저장",func(): pass)
	export_btn.pressed.connect(save_csv.bind(export_btn,record))
	for previous in Game.book.history:
		if previous.mode == record.mode and previous.get("stamp",0) < record.get("stamp",0):
			label(body,"이전 %s 대비    처치 %+d    레벨 %+d    받은 피해 %+.1f" % [record.mode,record.kills-previous.kills,record.level-previous.level,record.received-previous.received],16)
			break
	if points.size() < 2:
		return
	label(body,"성장 기록   /   누적 처치 %d (금색)   ·   Lv.%d (청록색)" % [record.kills,record.level],17,UiTheme.C_ACCENT)
	var chart := Control.new()
	chart.custom_minimum_size.y = 98
	body.add_child(chart)
	chart.draw.connect(func():
		var span := maxf(1,record.time-points.front()[0])
		chart.draw_rect(Rect2(Vector2.ZERO,chart.size),Color("2c1920"))
		for i in range(1,4):
			chart.draw_line(Vector2(0,24*i),Vector2(chart.size.x,24*i),Color("563330"))
		for k in [1,2]:
			var peak := maxf(1,points.back()[k])
			var color := Color("febb50") if k==1 else Color("72ded4")
			var last := Vector2.ZERO
			for pt in points:
				var at := Vector2(4+(chart.size.x-8)*(pt[0]-points.front()[0])/span,92-86*pt[k]/peak).round()
				if last != Vector2.ZERO:
					chart.draw_line(last,Vector2(at.x,last.y),color,2)
					chart.draw_line(Vector2(at.x,last.y),at,color,2)
				chart.draw_rect(Rect2(at-Vector2(2,2),Vector2(4,4)),color)
				last = at
	)
	var times := row(body)
	for i in 3:
		var t := int(lerpf(points.front()[0],record.time,0.5*i))
		var stamp := label(times,"%02d:%02d" % [t/60,t%60],14,UiTheme.C_MUTED)
		stamp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stamp.horizontal_alignment = i as HorizontalAlignment


static func save_image(btn: Button) -> void:
	var image := btn.get_viewport().get_texture().get_image()
	var filename := "arena-%d.png" % Time.get_unix_time_from_system()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(image.save_png_to_buffer(),filename,"image/png")
	elif image.save_png(OS.get_system_dir(OS.SYSTEM_DIR_PICTURES).path_join(filename)) == OK:
		btn.text = "사진 폴더에 저장됨"
	else:
		btn.text = "저장 실패"


static func save_csv(btn: Button, record: Dictionary) -> void:
	var lines := PackedStringArray(["seconds,kills,level,source,damage,dps"])
	for pt in record.get("timeline",[]):
		lines.append("%d,%d,%d,,," % pt)
	for id in record.damage:
		var safe := String(id).validate_node_name().replace(",","_").replace("\n","_").replace("\r","_")
		lines.append("%d,%d,%d,source_%s,%.2f,%.2f" % [record.time,record.kills,record.level,safe,record.damage[id],record.damage[id]/maxf(1,record.time)])
	var data := "\r\n".join(lines).to_utf8_buffer()
	var path := "battle-%d.csv" % Time.get_unix_time_from_system()
	if OS.has_feature("web"):
		JavaScriptBridge.download_buffer(data,path,"text/csv")
	else:
		var file := FileAccess.open(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(path),FileAccess.WRITE)
		if not file or not file.store_buffer(data):
			btn.text = "저장 실패"
			return
		file.close()
		btn.text = "다운로드 폴더에 저장됨"
