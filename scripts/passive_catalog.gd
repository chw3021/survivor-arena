class_name PassiveCatalog
extends Object

## 정규전과 연습에서 사용하는 지원 장비.
const PASSIVES := [
	{"id": "oil_tank", "kind": "support", "tier": "support", "name": "누유 탱크", "period": 1.1, "desc": "기름 · 이동 중 1.1초마다 발밑에 기름막을 남깁니다.", "upgrade": "대형 유조", "effect_text": "정지 중에도 넓은 기름막을 만듭니다."},
	{"id": "water_drone", "kind": "support", "tier": "support", "name": "응축 드론", "period": 2.7, "desc": "물 · 2.7초마다 조준 지점에 물을 뿌립니다.", "upgrade": "냉각 모듈", "effect_text": "웅덩이 가장자리의 적에게 냉기를 더합니다."},
	{"id": "frost_moon", "kind": "support", "tier": "support", "name": "서리 위성", "period": 0.38, "desc": "얼음 · 0.38초마다 가장 가까운 적에게 냉기를 쌓습니다.", "upgrade": "차단 궤도", "effect_text": "돌진형 적을 우선 냉각합니다."},
	{"id": "spore_pack", "kind": "support", "tier": "support", "name": "포자 배낭", "period": 0, "desc": "독 · 대시를 시작한 자리에 독구름을 남깁니다.", "upgrade": "이중 포자", "effect_text": "대시가 끝난 곳에도 작은 독구름을 남깁니다."},
	{"id": "rod", "kind": "support", "tier": "support", "name": "피뢰침", "period": 1.8, "desc": "전기 · 1.8초마다 사격을 준비 중인 가장 먼 적을 감전시킵니다.", "upgrade": "전격 증폭", "effect_text": "전격 전이 거리 82 → 135px."},
	{"id": "mine_drone", "kind": "support", "tier": "support", "name": "매설 드론", "period": 3.2, "desc": "화약 · 3.2초마다 조준 방향에 지연 폭약을 놓습니다.", "upgrade": "독성 매설", "effect_text": "폭발한 자리에 독구름을 남깁니다."},
	{"id": "shield", "kind": "support", "tier": "support", "name": "충격 방패", "period": 2.1, "desc": "물리 · 2.1초마다 가까운 적을 밀치고 빙결을 깨뜨립니다.", "upgrade": "파편 방패", "effect_text": "파쇄 시 주변 적에게 냉기 파편이 튑니다."},
	{"id": "ember", "kind": "support", "tier": "support", "name": "불씨 저장기", "period": 2.2, "desc": "불 · 2.2초마다 무기 1에 불씨를 더해 빙결을 녹이고 기름과 독구름을 점화합니다.", "upgrade": "불똥", "effect_text": "명중 지점 주변 64px까지 불이 번집니다."},
]


static func get_by_id(id: String) -> Dictionary:
	for p in PASSIVES:
		if p["id"] == id:
			return p
	return PASSIVES[0]


static func random_id_excluding(owned: Dictionary) -> String:
	var pool: Array = []
	for p in PASSIVES:
		if not owned.has(p["id"]):
			pool.append(p["id"])
	if pool.is_empty():
		# 전부 보유 시 랜덤 강화.
		return str(PASSIVES[randi() % PASSIVES.size()]["id"])
	return str(pool[randi() % pool.size()])


## 카드 선택용 후보. 미보유 우선, 부족하면 보유 패시브 강화로 채움.
static func roll_choices(owned: Dictionary, count: int = 3) -> Array[String]:
	var fresh: Array[String] = []
	var owned_ids: Array[String] = []
	for p in PASSIVES:
		var id := str(p["id"])
		if owned.has(id):
			owned_ids.append(id)
		else:
			fresh.append(id)
	fresh.shuffle()
	owned_ids.shuffle()

	var picks: Array[String] = []
	for id in fresh:
		if picks.size() >= count:
			break
		picks.append(id)
	for id in owned_ids:
		if picks.size() >= count:
			break
		if not picks.has(id):
			picks.append(id)
	# 그래도 부족하면 전체에서 중복 없이 채움.
	var all_ids: Array[String] = []
	for p in PASSIVES:
		all_ids.append(str(p["id"]))
	all_ids.shuffle()
	for id in all_ids:
		if picks.size() >= count:
			break
		if not picks.has(id):
			picks.append(id)
	return picks
