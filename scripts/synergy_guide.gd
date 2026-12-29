extends VBoxContainer

const UI := preload("res://scripts/ledger_ui.gd")
const Catalog := preload("res://scripts/synergy_catalog.gd")
const Art := preload("res://scripts/sun_art.gd")
const COLORS := {"냉정":Color("86c9ff"),"광폭":Color("ff827c"),"폭발":Color("ffb553")}
var detail: VBoxContainer
var equip_button: Button
var buttons: Array[Button] = []


func _ready() -> void:
	name = "SynergyGuide"
	add_theme_constant_override("separation",12)
	UI.label(self,Catalog.HOW_TO,16,UiTheme.C_TEXT,true)
	var body := UI.row(self)
	body.add_theme_constant_override("separation",24)
	var left := UI.column(body,12)
	left.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_matrix(left)
	left.add_child(HSeparator.new())
	for family in COLORS:
		var line := UI.row(left)
		UI.label(line,family,17,COLORS[family]).custom_minimum_size.x = 52
		var names := PackedStringArray()
		for id in Catalog.FAMILIES:
			if Catalog.FAMILIES[id] == family:
				names.append(tr(WeaponCatalog.get_by_id(id).name))
		UI.label(line,"  ·  ".join(names),15)
	body.add_child(VSeparator.new())
	detail = UI.scroll(body,387)
	detail.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_theme_constant_override("separation",12)
	var complete: bool = Loadout.admin or Game.book.synergies.size() == Catalog.data.combos.size()
	var line := UI.row(self)
	var caption := "모든 직업 발견 완료   ·   %s" % Catalog.TITLE if complete else "모든 직업을 발견하면 칭호 ‘%s’을 획득합니다." % Catalog.TITLE
	if Loadout.admin:
		caption = "관리자 체험   ·   " + Catalog.TITLE
	UI.label(line,caption,16,Art.GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if complete:
		equip_button = UI.button(line,"칭호 장착",_equip)
		if Loadout.epithet == "synergy_master":
			equip_button.text = "장착 중"
			equip_button.disabled = true
	UI.label(line,"테스트 전투와 사격장은 기록에서 제외됩니다.",14,UiTheme.C_MUTED)
	_select(buttons[0].get_meta("key"))


func _equip() -> void:
	Loadout.epithet = "synergy_master"
	Loadout.save_settings()
	equip_button.text = "장착 완료"
	equip_button.disabled = true


func _matrix(parent: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation",6)
	grid.add_theme_constant_override("v_separation",6)
	parent.add_child(grid)
	UI.label(grid,"×",18,UiTheme.C_MUTED).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for family in COLORS:
		UI.label(grid,family,18,COLORS[family]).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for row in COLORS:
		var heading := UI.label(grid,row,18,COLORS[row])
		heading.custom_minimum_size.x = 48
		heading.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		for col in COLORS:
			for combo in Catalog.data.combos.values():
				if not (combo.families == [row,col] or combo.families == [col,row]):
					continue
				var found: bool = Game.book.synergies.has(combo.key)
				var button := UI.button(grid,"%s\n%s" % [combo.name,"발견" if found else "미발견"],_select.bind(combo.key))
				button.set_meta("key",combo.key)
				button.custom_minimum_size = Vector2(122,64)
				buttons.append(button)
				break


func _select(key: String) -> void:
	for button in buttons:
		var id: String = button.get_meta("key")
		UiTheme.style_button(button,id == key)
		if id != key and not Game.book.synergies.has(id):
			button.add_theme_color_override("font_color",UiTheme.C_MUTED)
	for child in detail.get_children():
		detail.remove_child(child)
		child.queue_free()
	detail.get_parent().scroll_vertical = 0
	var combo: Dictionary = Catalog.data.combos[key]
	var header := UI.row(detail)
	UI.label(header,combo.families[0],18,COLORS[combo.families[0]])
	UI.label(header,"×",18,UiTheme.C_MUTED)
	UI.label(header,combo.families[1],18,COLORS[combo.families[1]])
	UI.label(detail,"%s  ·  %s" % [combo.name,combo.skill],24,Art.GOLD,true,0)
	detail.add_child(HSeparator.new())
	for grade in Catalog.TIERS.size():
		var row := UI.row(detail)
		var color := AugmentCatalog.band_star_color(AugmentCatalog.BANDS[grade])
		UI.label(row,Catalog.TIERS[grade],16,color).custom_minimum_size.x = 68
		var effect := UI.label(row,Catalog.description(key,grade),16,UiTheme.C_TEXT,true,grade)
		effect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	detail.add_child(HSeparator.new())
	var record: Dictionary = Game.book.synergies.get(key,{})
	var progress := "이 조합으로 서로 다른 주무기 두 개를 얻으면 기록됩니다."
	if not record.is_empty():
		progress = "최고 %s   ·   승리 %d회" % [Catalog.TIERS[int(record.grade)],record.wins]
	UI.label(detail,progress,15,UiTheme.C_MUTED,true)


# 합동 공격 재활성화 시 사용할 기존 미리보기.
# func _joint_info(spec: Dictionary, found: bool) -> void:
# 	var seen := "발견" if found else "미발견"
# 	UI.label(detail,"%s  ·  %s" % [spec.name,seen],17,Art.GOLD,true)
# 	var preview := TextureRect.new()
# 	var shot := AtlasTexture.new()
# 	var index := int(spec.pair)-1
# 	shot.atlas = load("res://assets/vfx/joint_guide.png")
# 	shot.region = Rect2((index%6)*256,(index/6)*144,256,144)
# 	preview.texture = shot
# 	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
# 	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
# 	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
# 	detail.add_child(preview)
# 	UI.label(detail,spec.effect,16,UiTheme.C_TEXT,true)
# 	UI.label(detail,"%s   ·   %s" % [spec.role,spec.use],15,UiTheme.C_ACCENT,true)
# 	detail.add_child(HSeparator.new())
