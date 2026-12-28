class_name PassiveCatalog
extends Object

## 공통 지원 패시브. 비-5배수 레벨 선택 풀에 섞여 등장.

const PASSIVES := [
	{"id": "bomb_support", "name": "폭격 지원", "desc": "조준 방향에 시차를 두고 폭탄을 떨어뜨려 넓은 범위를 공격합니다."},
	{"id": "auto_mine", "name": "자동 지뢰", "desc": "발밑에 지뢰를 자동으로 설치합니다. 적이 접근하면 주변을 폭파합니다."},
	{"id": "explosive_rounds", "name": "폭발탄약 보급", "desc": "주무기를 일정 발수만큼 쏘면 명중 지점에서 추가 폭발이 일어납니다."},
	{"id": "sniper_support", "name": "저격 지원", "desc": "주기적으로 가까운 적을 저격합니다. 특성을 얻을 때마다 저격 대상이 늘어납니다."},
	{"id": "auto_turret", "name": "자동포탑", "desc": "주변의 적을 자동으로 조준하고 사격하는 포탑을 설치합니다."},
	{"id": "orbit_laser", "name": "궤도 레이저", "desc": "하늘에서 내려오는 레이저로 직선 경로 위의 적을 공격합니다."},
	{"id": "combat_drone", "name": "전투드론", "desc": "플레이어를 따라다니며 주변의 적에게 자동으로 사격합니다."},
	{"id": "tesla_coil", "name": "테슬라코일", "desc": "조준 방향에 코일을 설치하고 주변의 적에게 전격을 가합니다."},
	{"id": "emp_shockwave", "name": "EMP충격파", "desc": "주무기를 일정 발수만큼 쏘면 주변의 적에게 EMP 충격파를 방출합니다."},
	{"id": "mortar_support", "name": "박격포 지원", "desc": "가까운 적을 향한 첫 포탄에 이어 주변에 포탄을 흩뿌립니다."},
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
