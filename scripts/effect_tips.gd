extends CanvasLayer
## 설명에 쓰인 용어만 강조한다. 실제 입력은 기존 카드 버튼과 스크롤 영역이 받는다.
const Catalog := preload("res://scripts/synergy_catalog.gd")
const TERMS := {
	"치명타": "공격이 적중하면 일정 확률로 더 큰 피해를 줍니다. 치명타 확률은 발생 빈도를, 치명타 위력은 피해량을 높입니다.",
	"취약 표식": "표식이 남은 3초 동안 적이 받는 피해가 25% 증가합니다.",
	"둔화": "효과가 지속되는 동안 적의 이동 속도가 감소합니다.",
	"감속": "효과가 지속되는 동안 적의 이동 속도가 감소합니다.",
	"경직": "적이 잠시 움직이거나 공격할 수 없습니다.",
	"넉백": "적을 공격 방향이나 폭발 중심에서 바깥쪽으로 밀어냅니다.",
	"무적": "지속 시간 동안 피해를 받지 않습니다. 끌어당기는 효과는 받을 수 있습니다.",
	"보호막": "보호막이 유지되는 동안 피해를 막습니다.",
	"태양 낙인": "발밑에 표시가 생기고 1.1초 뒤 폭발합니다. 폭발 전에 원 밖으로 이동하세요.",
	"빙결": "물리 공격으로 깨뜨리거나 불로 녹여 물을 만듭니다. 레이저는 얼음을 통과하며 세 갈래로 퍼집니다.",
	"파쇄": "빙결된 적에게 물리 공격을 가해 얼음을 깨뜨리고 추가 피해를 줍니다.",
	"감전": "전류가 주변 적에게 전해집니다. 감전된 적이 물에 닿으면 물에도 전기가 흐릅니다.",
	"기름 코팅": "골드 개조로 작살 줄에 전류 대신 기름을 묻힙니다. 불을 붙이면 회수할 때까지 줄이 타오릅니다.",
	"분광": "빙결된 적이나 빙판에서 광선이 세 갈래로 퍼집니다. 같은 적은 한 번만 맞습니다.",
	"독구름": "범위 안의 적을 중독시킵니다. 불이 닿으면 구름이 사라지며 폭발합니다.",
	"지속 피해": "한 번 공격한 뒤에도 일정 시간 동안 반복해서 피해를 줍니다.",
	"장판": "바닥에 일정 시간 남아 범위 안에 있는 대상에게 영향을 줍니다.",
	"구르기": "이동 방향으로 짧게 돌진합니다. 구르는 동안 적의 공격을 피할 수 있습니다.",
	"디버프": "적에게 남기는 약화 효과입니다.",
	"버프": "자신에게 부여하는 강화 효과입니다.",
}
const GROUP := &"effect_text"
const INK := Color("ffcf70")
var _skills := {}
var _families := {}
var _common := RegEx.new()
var _links := RegEx.new()
var _panel := PanelContainer.new()
var _title := Label.new()
var _body := Label.new()
var _foot := Label.new()
var _current := ""
var _grade := -1


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	for combo in Catalog.data.combos.values():
		_skills[combo.skill] = combo
	for id in Catalog.FAMILIES:
		var term: String = Catalog.FAMILIES[id]+" 계열"
		if not _families.has(term):
			_families[term] = []
		_families[term].append(WeaponCatalog.get_by_id(id).name)
	_compile(_common,TERMS.keys())
	_compile(_links,TERMS.keys()+_skills.keys()+_families.keys())
	var style := StyleBoxFlat.new()
	style.bg_color = Color("191426")
	style.border_color = INK
	style.set_border_width_all(2)
	style.set_content_margin_all(13)
	style.shadow_color = Color("100917aa")
	style.shadow_size = 4
	style.shadow_offset = Vector2(0,4)
	_panel.add_theme_stylebox_override("panel",style)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.hide()
	add_child(_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_theme_constant_override("separation",6)
	_panel.add_child(column)
	for item in [_title,_body,_foot]:
		item.mouse_filter = Control.MOUSE_FILTER_IGNORE
		item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(item)


func _compile(pattern: RegEx, terms: Array) -> void:
	# '디버프' 안의 '버프', '습관성 장전' 안의 '관성' 등은 별도 효과가 아니다.
	terms.sort_custom(func(a,b): return a.length() > b.length())
	pattern.compile("(?<![가-힣])(?:"+"|".join(terms)+")")


# 계열과 기술은 무기·시너지 설명에만 표시한다.
func watch(label: Label, grade := -1) -> void:
	if label.has_meta(&"effect_grade") and label.get_meta(&"effect_grade") == grade:
		return
	label.set_meta(&"effect_grade",grade)
	var paint := _paint.bind(label)
	if not label.draw.is_connected(paint):
		label.draw.connect(paint)
	label.queue_redraw()


func _paint(label: Label) -> void:
	var caption := label.tr(label.text).replace("\n"," ")
	var links: bool = label.get_meta(&"effect_grade") >= 0
	var matches := (_links if links else _common).search_all(caption)
	if matches.is_empty():
		if label.is_in_group(GROUP):
			label.remove_from_group(GROUP)
			label.remove_meta(&"effect_hits")
		return
	if not label.is_in_group(GROUP):
		label.add_to_group(GROUP)
	var font := label.get_theme_font("font")
	var px := label.get_theme_font_size("font_size")
	# Label은 대체 글꼴까지 포함한 줄 높이의 중앙에 실제 글꼴을 배치한다.
	var face: Font = font.base_font if font is FontVariation else font
	var baseline := face.get_ascent(px) + floorf((label.get_line_height()-face.get_height(px))/2.0)
	var hits := {}
	for found in matches:
		for i in range(found.get_start(),found.get_end()):
			# 줄바꿈, 정렬, 큰 글씨를 반영한 실제 글자 칸에만 밑줄과 굵은 획을 그린다.
			var cell := label.get_character_bounds(i)
			if not cell.has_area():
				continue
			var pos := cell.position + Vector2(0,baseline)
			label.draw_string(font,pos,caption[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px,INK)
			label.draw_string(font,pos+Vector2.LEFT,caption[i],HORIZONTAL_ALIGNMENT_LEFT,-1,px,INK)
			label.draw_rect(Rect2(pos+Vector2(0,4),Vector2(cell.size.x,1)),INK)
			hits[cell] = found.get_string()
	label.set_meta(&"effect_hits",hits)


func _process(_delta: float) -> void:
	var viewport := get_viewport()
	var mouse := viewport.get_mouse_position()
	var over := viewport.gui_get_hovered_control()
	for label: Label in get_tree().get_nodes_in_group(GROUP):
		if not label.is_visible_in_tree():
			continue
		var local := label.get_global_transform_with_canvas().affine_inverse() * mouse
		if not Rect2(Vector2.ZERO,label.size).has_point(local):
			continue
		if over and over != label and not over.is_ancestor_of(label):
			if not over.has_meta(&"card_button") or over.disabled or not over.get_parent().is_ancestor_of(label):
				continue
		var hits: Dictionary = label.get_meta(&"effect_hits")
		for cell: Rect2 in hits:
			if cell.has_point(local) and not _clipped(label,mouse):
				var area := label.get_global_transform_with_canvas() * Rect2(Vector2.ZERO,label.size)
				_show(hits[cell],label.get_meta(&"effect_grade"),area)
				return
	_panel.hide()


func _clipped(label: Label, mouse: Vector2) -> bool:
	var parent := label.get_parent_control()
	while parent:
		if parent.clip_contents:
			var point := parent.get_global_transform_with_canvas().affine_inverse() * mouse
			if not Rect2(Vector2.ZERO,parent.size).has_point(point):
				return true
		parent = parent.get_parent_control()
	return false


func _show(term: String, grade: int, area: Rect2) -> void:
	var limit := get_viewport().get_visible_rect().size - Vector2(8,8)
	_panel.custom_minimum_size.x = minf(390,limit.x-8)
	if not _panel.visible or _current != term or _grade != grade:
		_current = term
		_grade = grade
		UiTheme.apply_font(_title,18,INK,"semibold")
		UiTheme.apply_font(_body,16,UiTheme.C_TEXT)
		_foot.visible = _skills.has(term)
		if _skills.has(term):
			var combo: Dictionary = _skills[term]
			_title.text = "%s  ·  %s" % [combo.name,term]
			_body.text = _wrap(Catalog.description(combo.key,grade))
			UiTheme.apply_font(_foot,14,UiTheme.C_MUTED)
			_foot.text = "%s × %s  ·  %s 기준" % [combo.families[0],combo.families[1],Catalog.TIERS[grade]]
		elif _families.has(term):
			_title.text = term
			_body.text = _wrap(" · ".join(_families[term])+"\n"+Catalog.HOW_TO)
		else:
			_title.text = term
			_body.text = _wrap(TERMS[term])
		_panel.show()
	_panel.reset_size()
	var pos := Vector2(area.get_center().x-_panel.size.x/2,area.end.y+8)
	if pos.y + _panel.size.y > limit.y:
		pos.y = area.position.y - _panel.size.y - 8
	_panel.position = pos.round().clamp(Vector2(8,8),limit-_panel.size)


# 한국어는 자동 줄바꿈이 음절 단위라 수치나 단어 중간에서 끊길 수 있다.
func _wrap(text: String) -> String:
	var font := _body.get_theme_font("font")
	var px := _body.get_theme_font_size("font_size")
	var width := _panel.custom_minimum_size.x - _panel.get_theme_stylebox("panel").get_minimum_size().x
	var lines := PackedStringArray()
	for paragraph in text.split("\n"):
		var line := ""
		for word in paragraph.split(" "):
			var next := word if line.is_empty() else line+" "+word
			if font.get_string_size(next,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x > width:
				lines.append(line)
				line = word
			else:
				line = next
		lines.append(line)
	return "\n".join(lines)
