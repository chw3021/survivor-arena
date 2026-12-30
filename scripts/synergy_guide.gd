extends VBoxContainer
## 무기 선택 카드와 도감에 같은 속성 조합을 보여 준다.
const UI := preload("res://scripts/ledger_ui.gd")
const Art := preload("res://scripts/sun_art.gd")
# 준비 무기, 후속 무기, 반응, 발동 조건
const PAIRS := [
	["flamethrower","taser","분광","빙결된 적이나 빙판에 광선을 쏘면 세 갈래로 퍼집니다. 얼음은 남습니다."],
	["assault_rifle","emp_launcher","줄 점화","기름 코팅을 고른 뒤 원반으로 줄에 불을 붙입니다. 이동하며 줄로 적을 쓸어 보세요."],
	["flamethrower","shotgun","파쇄","얼린 적을 망치로 깨면 추가 피해를 줍니다. 관통 권총으로도 깨뜨릴 수 있습니다."],
	["flamethrower","emp_launcher","해빙","빙결된 적이나 빙판에 불을 붙이면 물웅덩이가 남습니다."],
	["flamethrower","assault_rifle","전도","해빙 밸브로 만든 웅덩이에 전류가 흐르는 작살 줄이 닿으면 물이 감전됩니다."],
	["pierce_pistol","emp_launcher","점화","유막탄으로 만든 기름막에 불이 닿으면 불길이 퍼집니다."],
	["sniper","pierce_pistol","상태 전달","중독된 적을 관통해 다음 적에게 중독 한 겹을 옮깁니다. 연소·감전도 옮길 수 있습니다."],
	["sniper","emp_launcher","독 폭발","포자낭으로 남긴 독구름을 점화하면 구름이 즉시 폭발합니다."],
	["grenade_launcher","pierce_pistol","기폭","붙인 폭약을 쏘면 즉시 터집니다. 주변 폭약에도 폭발이 이어집니다."],
	["grenade_launcher","flamethrower","냉동 폭약","폭약을 얼리면 남은 시간이 멈춥니다. 물리 공격으로 터뜨리면 냉기 파편이 퍼집니다."],
]


static func pair(a: String, b: String) -> Array:
	for item in PAIRS:
		if a in [item[0],item[1]] and b in [item[0],item[1]] and a != b:
			return item
	return []


func _ready() -> void:
	name = "ElementGuide"
	UI.label(self,"먼저 왼쪽 무기로 준비한 뒤 오른쪽 무기로 반응을 일으키세요. 지원 장비도 같은 규칙으로 반응합니다.",16,UiTheme.C_ACCENT,true)
	var body := UI.scroll(self,440)
	for pair_info in PAIRS:
		var panel := PanelContainer.new()
		UiTheme.apply_slot(panel)
		body.add_child(panel)
		var line := UI.row(panel)
		_weapon(line,pair_info[0])
		UI.label(line,"→",20,Art.GOLD)
		_weapon(line,pair_info[1])
		line.add_child(VSeparator.new())
		UI.label(line,pair_info[2],18,Art.GOLD).custom_minimum_size.x = 90
		UI.label(line,pair_info[3],16,UiTheme.C_TEXT,true).size_flags_horizontal = Control.SIZE_EXPAND_FILL


func _weapon(line: Control, id: String) -> void:
	var icon := TextureRect.new()
	icon.texture = AugmentCatalog.icon_texture("weapon:" + id)
	icon.custom_minimum_size = Vector2(44,40)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	line.add_child(icon)
	UI.label(line,WeaponCatalog.get_by_id(id).name,16).custom_minimum_size.x = 84
