extends RefCounted
## 공용 무기 증강. lab: 접두어는 이전 저장 및 측정 기록과의 ID 호환을 위해 유지한다.
const WEAPONS := ["pierce_pistol", "shotgun", "flamethrower", "grenade_launcher",
	"assault_rifle", "sniper", "taser", "emp_launcher"]
const BANDS := ["silver", "gold", "prism"]
const INNATE := {
	"pierce_pistol": "최대 4명을 관통해 앞줄의 연소·감전·중독을 다음 적에게 옮깁니다.",
	"shotgun": "전방을 넓게 후려쳐 적을 밀어냅니다.",
	"assault_rifle": "첫 적이나 조준 지점에 줄을 겁니다. 이동하며 줄로 적을 쓸어 감전시킵니다.",
	"flamethrower": "부채꼴로 냉기를 뿌립니다. 세 번 닿으면 적이 얼어붙습니다.",
	"taser": "광선을 유지해 처음 닿는 적에게 연속 피해를 줍니다.",
	"sniper": "최대 2명을 꿰뚫어 중독을 5겹까지 쌓습니다.",
	"emp_launcher": "돌아오는 원반이 가는 길과 오는 길에 한 번씩 적을 태웁니다.",
	"grenade_launcher": "첫 적이나 조준 지점에 폭약을 붙입니다. 1.6초 뒤 폭발합니다."
}
const STANCE := {
	"pierce_pistol": [
		"물리",
		"빙결 파쇄 · 폭약 기폭"
	],
	"shotgun": [
		"물리",
		"빙결 파쇄 · 기름 위 충돌"
	],
	"assault_rifle": [
		"전기",
		"물 전도 · 기름 코팅 후 줄 점화"
	],
	"flamethrower": [
		"얼음",
		"물 → 빙판 · 레이저 분광"
	],
	"taser": [
		"빛",
		"빙결된 적·빙판에서 세 갈래 분광"
	],
	"sniper": [
		"독",
		"관통 상태 전달 · 독구름 폭발"
	],
	"emp_launcher": [
		"불",
		"기름·독구름 점화 · 빙결 해제"
	],
	"grenade_launcher": [
		"화약",
		"물리·불로 기폭 · 얼음으로 정지"
	]
}
const OLD_GRADE := {
	"lab:pp_dual": 0,
	"lab:pp_magnum": 0,
	"lab:pp_revolver": 0,
	"lab:pp_golden": 0,
	"lab:pp_ricochet": 1,
	"lab:pp_tactical_reload": 1,
	"lab:pp_incendiary": 1,
	"lab:pp_sun": 1,
	"lab:pp_dodge_shot": 2,
	"lab:pp_last_round": 2,
	"lab:pp_focus_fire": 2,
	"lab:pp_return": 2,
	"lab:sg_double": 0,
	"lab:sg_slug": 0,
	"lab:sg_auto": 0,
	"lab:sg_riot": 0,
	"lab:sg_explosive": 1,
	"lab:sg_auto_reload": 1,
	"lab:sg_frag": 1,
	"lab:sg_sun": 1,
	"lab:sg_recoil": 2,
	"lab:sg_split": 2,
	"lab:sg_dragon": 2,
	"lab:sg_lifesteal": 2,
	"lab:ar_ak": 0,
	"lab:ar_mp5": 0,
	"lab:ar_p90": 0,
	"lab:ar_mac10": 0,
	"lab:mg_gatling": 0,
	"lab:ar_opening": 1,
	"lab:mg_brace": 1,
	"lab:ar_sun": 1,
	"lab:mg_sun": 1,
	"lab:ar_bullettime": 2,
	"lab:mg_storm": 2,
	"lab:mg_overheat": 2,
	"lab:mg_tracer": 2,
	"lab:ft_jet": 0,
	"lab:ft_heart": 0,
	"lab:ft_super": 0,
	"lab:ft_embers": 0,
	"lab:ft_vacuum": 1,
	"lab:ft_blast": 1,
	"lab:ft_reserve": 1,
	"lab:ft_sun": 1,
	"lab:ft_chain": 2,
	"lab:ft_melt": 2,
	"lab:ft_protocol": 2,
	"lab:ft_overload": 2,
	"lab:lz_repeater": 0,
	"lab:lz_focus": 0,
	"lab:lz_high": 0,
	"lab:lz_push": 0,
	"lab:lz_gravity": 1,
	"lab:lz_mark": 1,
	"lab:lz_homing": 1,
	"lab:lz_sun": 1,
	"lab:lz_afterimage": 2,
	"lab:lz_plasma": 2,
	"lab:lz_trail": 2,
	"lab:lz_split": 2,
	"lab:sn_antimater": 0,
	"lab:sn_semi": 0,
	"lab:sn_rail": 0,
	"lab:sn_ghost": 0,
	"lab:sn_steady": 1,
	"lab:sn_spotter": 1,
	"lab:sn_ap": 1,
	"lab:sn_sun": 1,
	"lab:sn_execute": 2,
	"lab:sn_shockwave": 2,
	"lab:sn_overwatch": 2,
	"lab:sn_pierce_all": 2,
	"lab:emp_chain": 0,
	"lab:emp_delay": 0,
	"lab:emp_mine": 0,
	"lab:emp_focus": 0,
	"lab:emp_pulse": 1,
	"lab:emp_coil": 1,
	"lab:emp_battery": 1,
	"lab:emp_accel": 1,
	"lab:emp_blackout": 2,
	"lab:emp_recover": 2,
	"lab:emp_storm": 2,
	"lab:emp_overcharge": 2,
	"lab:gl_impact": 0,
	"lab:gl_delay": 0,
	"lab:gl_cluster_small": 0,
	"lab:gl_gravity": 0,
	"lab:gl_napalm": 1,
	"lab:gl_thermobaric": 1,
	"lab:gl_belt": 1,
	"lab:gl_sun": 1,
	"lab:gl_path": 2,
	"lab:gl_spread": 2,
	"lab:gl_barrage": 2,
	"lab:gl_chain": 2
}

# 무기별 선택지는 실버·골드·프리즘 순서다. 동일 등급에서는 하나만 장착한다.
const MODS := {
	"pierce_pistol":[["bore","철갑탄","관통 대상이 3명 늘어납니다."],["oil","유막탄","총알이 지나간 길에 기름을 남깁니다."],["fan","삼중 사격","세 방향으로 각각 65% 위력의 탄환을 쏩니다."]],
	"shotgun":[["swing","횡베기","강타 각도를 45% 넓힙니다."],["coil","축전 코일","강타 끝에 전류를 흘려 적과 물을 감전시킵니다."],["quake","지진파","후방에도 같은 위력의 충격을 줍니다."]],
	"assault_rifle":[["wire","긴 강선","줄의 최대 길이와 유지 시간이 50% 늘어납니다."],["coat","기름 코팅","전류 대신 기름을 묻힙니다. 불이 닿으면 회수 전까지 줄이 타오릅니다."],["saw","톱니 강선","줄에 닿는 적의 피해 간격이 0.32초에서 0.18초로 줄어듭니다."]],
	"flamethrower":[["wide","확산 노즐","분사 각도가 45% 넓어집니다."],["valve","해빙 밸브","분사를 멈춘 자리에 물을 남깁니다."],["zero","절대 영도","두 번 닿으면 얼고 빙결이 1초 더 유지됩니다."]],
	"taser":[["focus","집광 렌즈","광선 판정 폭을 두 배로 넓힙니다."],["lens","확산 렌즈","분광 각도가 18°에서 32°로 늘고 갈래 사거리는 20% 줄어듭니다."],["rainbow","무지개 결정","분광 시 갈래의 위력이 80%에서 155%로 증가합니다."]],
	"sniper":[["needle","장침","관통 대상이 2명 늘어납니다."],["spore","포자낭","중독된 적이 죽으면 독구름을 남깁니다."],["venom","이중 독선","한 번에 중독을 2겹 쌓고 최대 8겹까지 누적합니다."]],
	"emp_launcher":[["wheel","대형 원반","원반의 접촉 반경이 16px 늘어납니다."],["blade","분리 날","돌아올 때 불 대신 물리 피해로 빙결을 깨고 폭약을 터뜨립니다."],["twin","쌍륜","좌우로 각각 80% 위력의 원반을 던집니다."]],
	"grenade_launcher":[["fuse","속성 심지","기폭 대기 시간이 0.8초로 줄어듭니다."],["scatter","산포탄","각각 50% 위력의 폭약 세 개를 부채꼴로 붙입니다."],["cloud","독성 탄두","폭발 지점에 독구름을 남깁니다."]],
}
const OPTIONS := [
	[["quick","속사 개조","사격 간격 -20%, 한 발 위력 -10%."],["long","긴 사거리","사거리와 폭발 반경 +22%."]],
	[["heavy","고출력","위력 +35%, 탄약 소모 +15%."],["reserve","절약 장치","탄약 소모 -25%."]],
	[["pulse","맥동","세 번째 공격마다 위력이 2.5배가 됩니다."],["surge","급속 회복","회복 대기 시간 절반, 초당 회복량 +65%."]]
]
const COMMON := {
	"power":["화력","피해 +12%","stat_damage"],
	"speed":["속사","공격 속도 +10%","stat_aspeed"],
	"reach":["사거리","사거리와 폭발 반경 +10%","stat_range"],
	"reload":["재생","초당 탄약 회복량 +18%","stat_reload"],
	"vitality":["생존 훈련","최대 체력 +8, 체력 8 회복","heal_pack"]
}
const ICON_ALIAS := {}
static var cards := _build()


static func innate(wid: String, _selected: Array) -> String:
	return INNATE.get(wid,"")


static func stances(wid: String, _selected: Array) -> Array:
	return STANCE[wid]


static func _build() -> Dictionary:
	var result := {}
	for wid in WEAPONS:
		var label: String = WeaponCatalog.get_by_id(wid).name
		for key in COMMON:
			var own: String = "" if key == "vitality" else wid
			var id := "lab:vitality" if own == "" else "lab:%s:%s" % [wid,key]
			var row: Array = COMMON[key]
			result[id] = {"id":id,"kind":"lab_stat","tier":"silver","weapon":own,"stat_key":key,
				"name":row[0] if own == "" else label+" · "+row[0],"desc":row[1],"icon":row[2]}
		for k in 3:
			var choices: Array = [MODS[wid][k]] + OPTIONS[k]
			if k == 0 and wid == "shotgun":
				choices.append(["charge","모아치기","버튼을 놓으면 강타합니다. 0.7초간 모으면 위력 2.6배. 무기를 바꾸면 취소됩니다."])
			if k == 2 and wid == "pierce_pistol":
				choices.append(["tracer","예광탄","네 번째 탄환마다 피해가 두 배가 됩니다.","rise_1"])
			for row in choices:
				var id := "lab:%s:%s" % [wid,row[0]]
				var card := {"id":id,"kind":"augment","weapon":wid,"tier":BANDS[k],"mod":row[0],
					"name":row[1],"desc":row[2],"icon":"weapon:"+str(wid)}
				if row.size() > 3:
					card.unlock = row[3]
				result[id] = card
	return result


static func pool(wid: String, tier: String, trial: String, has_reward: Callable = Callable()) -> Array[String]:
	var ids: Array[String] = []
	for card in cards.values():
		if card.kind != "augment" or card.weapon != wid or card.tier != tier:
			continue
		if trial == "last" and card.mod == "reserve":
			continue
		if card.has("unlock") and has_reward.is_valid() and not has_reward.call(card.unlock):
			continue
		ids.append(card.id)
	return ids
