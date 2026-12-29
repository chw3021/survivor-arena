extends RefCounted
## 실험실 카드의 lab: 접두어는 기존 전투와 저장 파일의 특성 ID를 분리한다.
const WEAPONS := ["pierce_pistol", "shotgun", "flamethrower", "grenade_launcher"]
const BANDS := ["silver", "gold", "prism"]
const INNATE := {
	"pierce_pistol": "정밀장전  ·  빈 탄창 장전 후 첫 탄과 대시 종료 후 1초 내 첫 탄은 치명타입니다.",
	"shotgun": "영거리 제압  ·  90px 이내에서 산탄 절반 이상을 같은 적에게 맞히면 치명타입니다.",
	"flamethrower": "발화점  ·  3회 분사로 불을 붙이고 연소 중 6회 더 맞히면 열 폭발을 일으킵니다.",
	"grenade_launcher": "폭심 조준  ·  중심 35% 안에서 치명타가 발생하고 남은 연소 피해를 한 번에 줍니다.",
}
const STANCE := {
	"pierce_pistol": ["약점 공격 후 추적 관통", "세 번 맞힐 때마다 약점 부여"],
	"shotgun": ["근접 치명타로 적 밀기", "근접 치명타로 파쇄 부여"],
	"flamethrower": ["긴 사거리로 집중 분사", "넓고 짧은 부채꼴 분사"],
	"grenade_launcher": ["조준 지점에 넓은 폭발", "첫 적에 닿으면 폭발"],
}
# 등급별로 한 줄만 적용한다. 동일한 이름의 기존 카드와 규칙을 공유하지 않는다.
const FORMS := {
	"pierce_pistol": [
		["pp_dual", "쌍권총", "18발 · 간격 −30% · 위력 72%. 양손이 같은 적을 맞히면 다음 탄이 35% 위력으로 튑니다."],
		["pp_magnum", "대구경 권총", "6발 · 위력 165% · 간격 +30%. 파쇄를 소모하면 뒤로 70% 관통탄을 쏩니다."],
		["pp_revolver", "속사 리볼버", "6발 · 간격 −35% · 위력 85%. 0.2초마다 한 발씩 장전하며 도중에도 쏠 수 있습니다."],
		["pp_golden", "황금총", "위력 90%. 첫 관통 후 140px 안의 다른 적을 추적합니다. 정지 약점 공격 시 1명 추가."],
		["pp_ricochet", "도비탄", "첫 명중 후 다른 적에게 50% 위력으로 튑니다. 혼자면 25% 파편 피해를 줍니다."],
		["pp_tactical_reload", "전술 재장전", "대시 종료 또는 1초 이동 사격 시 2발을 보충합니다. 재사용 2초."],
		["pp_incendiary", "작열 탄환", "탄창 내 3발마다 맞힌 적과 48px 안의 다른 적 최대 2명에게 연소를 부여합니다."],
		["pp_sun", "일점 돌파", "관통 +2 · 탄창 −2. 관통 후 약점을 소모하면 뒤쪽 적에게도 약점을 남깁니다.", "last"],
		["pp_dodge_shot", "회피 사격", "대시 후 또는 1초 이동 후 멈춰 쏘면 55% 추가탄 3발을 발사합니다. 재사용 2초."],
		["pp_last_round", "비장의 한 발", "마지막 탄은 확정 치명타와 75px 폭발을 일으킵니다. 다시 발동하려면 4발을 써야 합니다."],
		["pp_focus_fire", "결투의 인장", "같은 적에게 3회 연속 명중하면 2초간 인장을 남깁니다. 다음 직접 공격에 세 발 기본 피해 합계의 45% 추가 피해."],
		["pp_return", "은빛 귀환", "4발 소모 후 완전히 장전하면 마지막 4발이 40% 위력으로 돌아옵니다. 한 적에게 최대 2회."],
	],
	"shotgun": [
		["sg_double", "더블배럴", "2발 · 좁은 산탄 2립 · 립당 위력 230%. 간격 −35%, 장전 −30%. 마지막 발에 후퇴합니다."],
		["sg_slug", "슬러그", "산탄 합계의 95% 위력으로 1발 발사. 사거리 +35%, 최대 3명 관통. 근접 직격 시 치명타."],
		["sg_auto", "자동 샷건", "12발 · 간격 −40% · 위력 65%. 퍼짐 +15%, 세 번째 연속 사격부터 추가로 10% 넓어집니다."],
		["sg_riot", "진압용 샷건", "산탄 +4립 · 위력 65% · 퍼짐 +45% · 사거리 −25%. 근접 성공 시 주변 적도 밀어냅니다."],
		["sg_explosive", "폭발 산탄", "첫 직격 위치에서 산탄 합계의 25%로 폭발해 주변 적의 남은 연소 피해를 즉시 줍니다."],
		["sg_auto_reload", "습관성 장전", "사격 중단 0.65초 뒤부터 0.45초마다 1발 보충. 다른 무기를 쓸 때도 작동합니다."],
		["sg_frag", "파편탄", "근접 성공 시 약점을 남깁니다. 파쇄된 적은 약점과 함께 뒤로 35% 파편 2개를 냅니다."],
		["sg_sun", "좁은 길", "산탄 퍼짐 −40%, 근접 거리 115px. 슬러그는 대신 탄 폭 +40%와 근접 거리 증가.", "solo"],
		["sg_recoil", "과도한 반동", "마지막 발 위력 +70%. 64px 후퇴하며 경로에 50% 충격파를 일으킵니다. 무적은 없습니다."],
		["sg_split", "분리탄", "근접 성공 시 뒤로 18% 파편 4개 발사. 적 하나당 최대 2회. 혼자면 2개가 되돌아옵니다."],
		["sg_dragon", "용의 숨결", "마지막 발로 전방 150px에 60% 화염 피해를 줍니다. 남은 연소 피해를 정산한 뒤 다시 불을 붙입니다."],
		["sg_lifesteal", "피의 갈증", "근접 성공 3회마다 3초간 최대 체력 6%의 보호막을 얻습니다. 보호막이 남아 있으면 충전하지 않습니다."],
	],
	"flamethrower": [
		["ft_jet", "과압 사출", "분사 폭 −55% · 사거리 +50% · 위력 125%. 좁고 길게 분사합니다."],
		["ft_heart", "지옥의 심장", "직접 위력 75%. 2회마다 주변 80px에 50% 화염과 발화 1회를 줍니다. 전방과 중복되지 않습니다."],
		["ft_super", "슈퍼차저", "연료 2 소모 · 위력 170%. 발화가 2회씩 쌓입니다. 연료 1이면 일반 분사."],
		["ft_embers", "잔불 분사기", "위력 75%. 4회마다 끝에 1.2초 잔불을 남겨 35% 피해를 3회 주고 연소시킵니다. 최대 3곳."],
		["ft_vacuum", "진공 흡기노즐", "0.35초마다 적을 분사 중심선으로 28px 당깁니다. 보스에게는 발화 시 약점을 남깁니다."],
		["ft_blast", "압축공기분사", "4회마다 적을 40px 밀고 파쇄합니다. 대상별 1초 간격. 보스에게는 파쇄만 적용됩니다."],
		["ft_reserve", "전술연료탱크", "분사 중단 0.45초 뒤부터 초당 연료 6 회복. 6번째 분사는 무료입니다."],
		["ft_sun", "붉은 숨결", "체력 50% 이하 또는 연료 25% 이하이면 2회에 발화. 열 폭발 시 2초간 이동 속도 +12%.", "blood"],
		["ft_chain", "연쇄 연소", "연소 중인 적을 처치하면 90px 폭발과 주변 3명 연소. 보스는 열 폭발 2회마다 발동합니다."],
		["ft_melt", "고열 용해", "열 폭발 2회로 3초간 용해합니다. 다음 직접 공격에 열 폭발의 250% 추가 피해와 파쇄를 줍니다."],
		["ft_protocol", "청염 분출", "6번째 분사는 푸른 불꽃으로 위력 300%, 사거리 +65%. 연소 시간을 2초로 갱신합니다."],
		["ft_overload", "임계 과부하", "연료를 16 이상 소모하고 탱크가 비면 전방 150px에 500% 폭발과 남은 연소 피해를 줍니다."],
	],
	"grenade_launcher": [
		["gl_impact", "충격 신관", "탄속 +55% · 반경 −15%. 적에게 닿는 즉시 터지며 직격은 항상 폭심으로 판정합니다."],
		["gl_delay", "지연 신관", "착지 1.2초 뒤 폭발합니다. 직접 쏴서 터뜨리면 반경 +25%와 파편 4개. 최대 3개 설치."],
		["gl_cluster_small", "고밀도 소형탄", "14발 · 간격 −38% · 반경 −25% · 위력 68%. 매 3번째 탄은 기본 반경으로 폭발합니다."],
		["gl_gravity", "중력장 유탄", "착지 후 0.35초간 적을 당겨 폭발합니다. 폭심 45%, 위력 90%."],
		["gl_napalm", "네이팜 유탄", "1.5초간 잔화를 남겨 20% 피해를 3회 주고 처음 닿으면 연소시킵니다. 잔화는 중첩되지 않습니다."],
		["gl_thermobaric", "열압력 유탄", "폭심 적에게 파쇄, 외곽 적에게 55px 밀치기와 0.6초간 30% 둔화를 줍니다."],
		["gl_belt", "예비 탄띠", "발사 후 1초 안에 다른 총으로 적이나 유탄을 맞히면 1발 보충. 단독 시 폭심 2회. 재사용 1.5초."],
		["gl_sun", "열풍", "반경 +25%, 탄창 −1. 폭심에서 연소를 정산하면 40% 열파를 방출합니다.", "silent"],
		["gl_path", "파쇄 경로", "폭발 직후 비행 경로 3곳이 0.12초 간격으로 터집니다. 각 35%, 적 하나당 최대 2회."],
		["gl_spread", "확산 집속탄", "외곽에 35% 자탄 4개를 뿌립니다. 직접 기폭하면 조준 방향으로 모입니다. 적 하나당 최대 2회."],
		["gl_barrage", "융단 폭격 프로토콜", "3발마다 직전 두 착탄점 사이에 50% 추가 폭격 3회. 한 적에게 최대 2회."],
		["gl_chain", "연쇄 기폭", "주 폭발 처치 또는 보스 폭심 명중 시 65% 재폭발. 주변 대기 유탄 최대 2개를 순차 기폭합니다."],
	],
}
const COMMON := {
	"power":["합동 화력", "두 무기의 기본 피해가 8% 증가합니다.", "stat_damage"],
	"speed":["기민한 방아쇠", "두 무기의 공격 속도가 6% 증가합니다.", "stat_aspeed"],
	"reach":["사거리 확장", "두 무기의 사거리와 폭발 반경이 6% 증가합니다.", "stat_range"],
	"reload":["신속 장전", "두 무기의 장전 시간이 8% 단축됩니다.", "stat_reload"],
	"vitality":["생존 훈련", "최대 체력이 8 증가하고 체력을 8 회복합니다.", "heal_pack"],
}
const ICON_ALIAS := {"pp_return":"pp_style", "ft_embers":"ft_armageddon", "gl_path":"gl_ap"}
static var cards := _build()


static func innate(wid: String, selected: Array) -> String:
	match wid:
		"shotgun":
			var reach := 115 if "lab:sg_sun" in selected else 90
			if "lab:sg_slug" in selected:
				return "영거리 제압  ·  %dpx 이내에서 슬러그를 직격시키면 치명타입니다." % reach
			if reach == 115:
				return "영거리 제압  ·  115px 이내에서 산탄 절반 이상을 같은 적에게 맞히면 치명타입니다."
		"grenade_launcher":
			if "lab:gl_gravity" in selected:
				return "폭심 조준  ·  중심 45% 안에서 치명타가 발생하고 남은 연소 피해를 한 번에 줍니다."
		"flamethrower":
			if "lab:ft_sun" in selected:
				return "발화점  ·  발화 3중첩(체력이나 연료 부족 시 2중첩)으로 불을 붙이고 6회 더 맞히면 열 폭발합니다."
			if "lab:ft_super" in selected:
				return "발화점  ·  발화 3중첩으로 불을 붙이고 연소 중 6회 더 맞히면 열 폭발을 일으킵니다."
	return INNATE[wid]


static func stances(wid: String, selected: Array) -> Array:
	if wid == "grenade_launcher":
		if "lab:gl_delay" in selected:
			return ["조준 지점에 지연 유탄 설치", "조준 지점에 지연 유탄 설치"]
		if "lab:gl_impact" in selected:
			return ["첫 적에 닿으면 즉시 폭발", "첫 적에 닿으면 즉시 폭발"]
		if "lab:gl_gravity" in selected:
			return ["조준 지점으로 당긴 뒤 폭발", "첫 적 쪽으로 당긴 뒤 폭발"]
	return STANCE[wid]


static func _build() -> Dictionary:
	var result := {}
	for key in COMMON:
		var id := "lab:" + str(key)
		var row: Array = COMMON[key]
		result[id] = {"id":id, "kind":"lab_stat", "tier":"silver", "name":row[0], "desc":row[1], "icon":row[2]}
	for wid in WEAPONS:
		var track := "lab:choose_" + str(wid)
		result[track] = {"id":track,"kind":"lab_track","weapon":wid,"tier":"gold","name":WeaponCatalog.get_by_id(wid).name,
			"desc":INNATE[wid],"icon":"weapon:" + str(wid)}
		for i in FORMS[wid].size():
			var row: Array = FORMS[wid][i]
			var id := "lab:" + str(row[0])
			var item := {"id":id, "kind":"augment", "weapon":wid, "tier":BANDS[i / 4], "name":row[1], "desc":row[2]}
			if row.size() > 3:
				item.unlock = row[3]
			result[id] = item
	return result


static func pool(wid: String, tier: String, trial: String, has_reward: Callable = Callable()) -> Array[String]:
	var ids: Array[String] = []
	for id in cards:
		var card: Dictionary = cards[id]
		if card.kind != "augment" or card.weapon != wid or card.tier != tier:
			continue
		if trial == "last" and id in ["lab:pp_tactical_reload", "lab:sg_auto_reload", "lab:ft_super", "lab:gl_belt"]:
			continue
		if card.has("unlock") and has_reward.is_valid() and not has_reward.call(card.unlock):
			continue
		ids.append(id)
	return ids
