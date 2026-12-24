extends RefCounted


static func label(parent, caption: String, size := 17, color := Color("fff0d2"), wrap := false) -> Label:
	var item := Label.new()
	item.text = caption
	UiTheme.apply_font(item, size, color)
	if wrap:
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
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


static func tree(body, wid: String, choose: Callable = Callable(), owned := {}) -> void:
	var w := WeaponCatalog.get_by_id(wid)
	label(body,"%s   ·   기본 피해 %s   /   장탄 %d   /   재장전 %.2f초" % [WeaponCatalog.type_label(w.dmg_type), w.damage, w.ammo, w.reload*1.4], 16)
	label(body,"각 등급에서 특성 1개와 능력치 3개를 고르면 다음 등급이 열립니다." if not choose.is_valid() else "사격장에서는 등급마다 특성 하나를 자유롭게 선택하고 교체할 수 있습니다.", 15, UiTheme.C_ACCENT)
	var stats := []
	for id in AugmentCatalog.weapon_stat_pool(wid):
		stats.append(AugmentCatalog.get_by_id(id).name)
	label(body,"강화 항목   /   " + " · ".join(stats), 15, UiTheme.C_MUTED, true)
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
		label(col, AugmentCatalog.band_label(tier) + "   ·   능력치 +%d%%" % roundi(AugmentCatalog.stat_bonus_pct(tier)*100), 18, color)
		for d in AugmentCatalog.CHOICES:
			if d.get("weapon") != wid or d.get("tier") != tier:
				continue
			var panel := PanelContainer.new()
			UiTheme.apply_slot(panel, owned.has(d.id))
			col.add_child(panel)
			var slot := column(panel, 4)
			if d.has("unlock") and d.unlock not in Loadout.completed:
				label(slot,"잠김  /  "+Loadout.TRIALS[d.unlock].title, 16, UiTheme.C_MUTED)
				label(slot, d.name+"  ·  "+d.desc, 14, UiTheme.C_MUTED, true)
				continue
			if choose.is_valid():
				button(slot, ("◆  " if owned.has(d.id) else "") + d.name, choose.bind(d.id), owned.has(d.id))
			else:
				label(slot, d.name, 17, color)
			label(slot, d.desc, 15, UiTheme.C_TEXT, true)


static func summary(record: Dictionary) -> String:
	return "%s   ·   %s    %02d:%02d    Lv.%d    처치 %d" % [TranslationServer.translate(record.mode),TranslationServer.translate("승리" if record.won else "패배"), record.time/60, record.time%60, record.level, record.kills]


static func details(body, record: Dictionary, full := true) -> void:
	label(body,"최대 피해 %d     받은 피해 %d     회복 %d     획득 골드 %d" % [record.max, record.received, record.healed, record.gold], 16, UiTheme.C_ACCENT)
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
		label(h, def.get("name", id), 16).custom_minimum_size.x = 148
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
		var amount := label(h,"%d   ·   %.1f%%" % [record.damage[id], record.damage[id]*100/maxf(1, total)], 16)
		amount.custom_minimum_size.x = 162
		amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	if full:
		if not record.get("code","").is_empty():
			label(body,"시드  ·  "+record.code,16,UiTheme.C_ACCENT)
		if not record.get("hits",[]).is_empty():
			label(body,"마지막 10초  ·  받은 피해",19,UiTheme.C_ACCENT)
			for hit in record.hits:
				label(body,"%02d:%02d    %s    −%.1f HP" % [int(hit[0])/60,int(hit[0])%60,hit[1],hit[2]],16)
		label(body,"최종 장비와 특성", 19, UiTheme.C_ACCENT)
		for line in record.build:
			label(body, line, 16, UiTheme.C_TEXT, true)
