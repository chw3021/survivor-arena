extends VBoxContainer

const UI := preload("res://scripts/ledger_ui.gd")
const Catalog := preload("res://scripts/synergy_catalog.gd")
const Art := preload("res://scripts/sun_art.gd")
var sources: VBoxContainer
var targets: VBoxContainer
var detail: VBoxContainer
var equip_button: Button
var first := "shotgun"
var second := "assault_rifle"


func _ready() -> void:
	name = "SynergyGuide"
	var body := UI.row(self)
	sources = _list(body,"먼저 사용할 무기")
	targets = _list(body,"교체할 무기")
	detail = UI.scroll(body,410)
	detail.get_parent().size_flags_horizontal = Control.SIZE_EXPAND_FILL
	UI.label(self,"일반 전투에서 두 무기로 연계를 성공시키면 도감에 기록됩니다. 개발자 모드와 사격장은 제외됩니다.",15,UiTheme.C_MUTED,true)
	var total: int = Game.book.synergies.size()
	var line := UI.row(self)
	var caption := "모든 연계를 발견하면 칭호 ‘연계의 달인’을 획득합니다." if total < 72 else "72가지 연계 발견 완료   ·   연계의 달인"
	UI.label(line,caption,16,Art.GOLD).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if total == 72:
		equip_button = UI.button(line,"칭호 장착",_equip)
		if Loadout.epithet == "synergy_master":
			equip_button.text = "장착 중"
			equip_button.disabled = true
	UI.button(line,"순서 바꾸기",_swap)
	_select(first,second)


func _equip() -> void:
	Loadout.epithet = "synergy_master"
	Loadout.save_settings()
	equip_button.text = "장착 완료"
	equip_button.disabled = true


func _list(parent, title: String) -> VBoxContainer:
	var col := UI.column(parent,5)
	col.custom_minimum_size.x = 187
	col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	UI.label(col,title,17,UiTheme.C_ACCENT)
	return UI.column(col,4)


func _clear(box: Control) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _swap() -> void:
	_select(second, first)


func _select(a: String,b: String) -> void:
	first = a
	second = b
	_clear(sources)
	_clear(targets)
	_clear(detail)
	detail.get_parent().scroll_vertical = 0
	for id in Catalog.data.states:
		var title: String = Catalog.data.states[id].name
		var btn := UI.button(sources,title,_select.bind(id,first if id==second else second),id==first)
		_icon(btn,id)
		if id != first:
			var found: bool = Game.book.synergies.has(first+">"+id)
			btn = UI.button(targets,title+("  ✓" if found else ""),_select.bind(first,id),id==second)
			_icon(btn,id)
	var pairs := {}
	var found_directions := 0
	for key in Catalog.data.joints:
		if Game.book.synergies.get(key,{}).get("joint",false):
			pairs[Catalog.data.joints[key].pair] = true
			found_directions += 1
	_info(first,second)
	_info(second,first)
	UI.label(detail,"합동 공격   ·   %d / 36종   ·   %d / 72방향" % [pairs.size(),found_directions],18,Art.GOLD)
	UI.label(detail,Catalog.JOINT_HELP,15,UiTheme.C_TEXT,true)
	_joint_info(first,second)
	_joint_info(second,first)
	UI.label(detail,"연계 방법   ·   교체 / 버프 / 디버프",18,Art.GOOD)
	UI.label(detail,Catalog.HOW_TO,15,UiTheme.C_TEXT,true)
	add_link_rules(detail)
	UI.label(detail,"연계 성장   ·   전투마다 초기화",18,Art.GOOD)
	UI.label(detail,Catalog.GROWTH_HELP,16,UiTheme.C_TEXT,true)
	UI.label(detail,Catalog.GROWTH_LIMIT,16,UiTheme.C_MUTED,true)
	if "sniper" in [first,second]:
		UI.label(detail,"처형 조준의 4배 효과는 저격 자체 피해에만 적용됩니다. 연계로 추가된 피해에는 적용되지 않습니다.",16,UiTheme.C_MUTED,true)
	UI.label(detail,"시너지 등급   ·   효과 설명은 골드 기준",18,Art.GOLD)
	UI.label(detail,"두 무기 중 낮은 등급을 따릅니다. 추가 피해는 실버 70%, 골드 100%, 프리즘 130%입니다. 확률과 속도는 등급에 관계없이 같습니다.",16,UiTheme.C_TEXT,true)


static func add_link_rules(box: VBoxContainer) -> void:
	UI.label(box,"같은 등급에서는 어떤 무기로 바꿔도 먼저 쓴 무기의 효과가 같습니다. 상태와 강화는 4초간 유지됩니다.",15,UiTheme.C_MUTED,true)
	UI.label(box,Catalog.GROUP_HELP,15,Art.GOLD,true)
	var percent := roundi(Catalog.REWARD * 100)
	UI.label(box,"첫 연계 명중 시 이전 무기의 부족한 탄약 중 %d%%를 채웁니다. 1발 미만의 잔량은 다음 보상에 누적됩니다. 장전 중이면 전체 장전 시간의 %d%%만큼 단축됩니다." % [percent,percent],15,UiTheme.C_TEXT,true)
	UI.label(box,"충격파는 4초마다 한 번 발동합니다. 대기 중에도 연계 보상은 받을 수 있습니다.",15,UiTheme.C_MUTED,true)


static func add_direction(box: VBoxContainer, a: String, b: String, grade: int) -> void:
	var state: Dictionary = Catalog.data.states[a]
	var target: Dictionary = Catalog.data.states[b]
	var reward: Dictionary = Catalog.group(b)
	UI.label(box,"%s → %s  ·  %s" % [state.name,target.name,Catalog.pair(a,b).name],18,Art.GOLD,true)
	UI.label(box,"%s  ·  %s     %s" % [state.type,state.state,Catalog.how(a)],15,UiTheme.C_ACCENT,true)
	UI.label(box,Catalog.effect(a,b,grade),16,UiTheme.C_TEXT,true)
	UI.label(box,"첫 연계 명중  ·  %s  ·  %s" % [target.group,reward.name],15,Art.GOOD,true)
	UI.label(box,reward.effect,16,UiTheme.C_TEXT,true)


func _icon(btn: Button,id: String) -> void:
	btn.icon = AugmentCatalog.icon_texture("weapon:"+id)
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.add_theme_constant_override("icon_max_width",32)
	btn.custom_minimum_size = Vector2(180,37)


func _info(a: String,b: String) -> void:
	var record: Dictionary = Game.book.synergies.get(a+">"+b,{})
	add_direction(detail,a,b,1)
	var progress := "골드 기준  ·  미발견"
	if not record.is_empty():
		progress = "골드 기준  ·  최고 %s   ·   승리 %d회   ·   직접 공격 최대 피해 %d" % [Catalog.TIERS[record.grade],record.wins,roundi(record.get("peak",0.0))]
	UI.label(detail,progress,15,UiTheme.C_MUTED,true)
	detail.add_child(HSeparator.new())


func _joint_info(a: String,b: String) -> void:
	var record: Dictionary = Game.book.synergies.get(a+">"+b,{})
	var spec: Dictionary = Catalog.data.joints[a+">"+b]
	var seen := "발견" if record.get("joint",false) else "미발견"
	UI.label(detail,"%s → %s  ·  %s  ·  %s" % [Catalog.data.states[a].name,Catalog.data.states[b].name,spec.name,seen],17,Art.GOLD,true)
	var preview := TextureRect.new()
	var shot := AtlasTexture.new()
	var index := int(Catalog.pair(a,b).id)-1
	shot.atlas = load("res://assets/vfx/joint_guide.png")
	shot.region = Rect2((index%8)*256,(index/8)*144,256,144)
	preview.texture = shot
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(preview)
	UI.label(detail,spec.effect,16,UiTheme.C_TEXT,true)
	UI.label(detail,"%s   ·   %s" % [spec.role,spec.use],15,UiTheme.C_ACCENT,true)
	detail.add_child(HSeparator.new())
