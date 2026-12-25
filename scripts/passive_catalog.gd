class_name PassiveCatalog
extends Object

## 공통 지원 패시브. 비-5배수 레벨 선택 풀에 섞여 등장.

const PASSIVES := [
	{"id": "bomb_support", "name": "폭격 지원", "dmg_type": DamageTypes.Type.EXPLOSION, "desc": "가까운 시선에 넓고 느린 한 방"},
	{"id": "auto_mine", "name": "자동 지뢰", "dmg_type": DamageTypes.Type.EXPLOSION, "desc": "발밑 자동 지뢰"},
	{"id": "explosive_rounds", "name": "폭발탄약 보급", "dmg_type": DamageTypes.Type.EXPLOSION, "desc": "일정 발수마다 명중 지점 폭발 (최소 간격 0.65초)"},
	{"id": "sniper_support", "name": "저격 지원", "dmg_type": DamageTypes.Type.PIERCE, "desc": "특성마다 저격 대상 +1. 첫 대상 이후 피해 55%"},
	{"id": "auto_turret", "name": "자동포탑", "dmg_type": DamageTypes.Type.PIERCE, "desc": "주변 포탑 자동공격"},
	{"id": "orbit_laser", "name": "궤도 레이저", "dmg_type": DamageTypes.Type.PIERCE, "desc": "하늘에서 직선 레이저"},
	{"id": "combat_drone", "name": "전투드론", "dmg_type": DamageTypes.Type.NONE, "desc": "따라다니며 자동공격"},
	{"id": "tesla_coil", "name": "테슬라코일", "dmg_type": DamageTypes.Type.ELECTRIC, "desc": "조준 방향에 코일을 설치하고 그 자리에서 방전"},
	{"id": "emp_shockwave", "name": "EMP충격파", "dmg_type": DamageTypes.Type.ELECTRIC, "desc": "최소 0.60초 간격으로 EMP 방출. 프리즘은 범위 안 적이 하나면 집중 방전", "is_emp": true},
	{"id": "mortar_support", "name": "박격포 지원", "dmg_type": DamageTypes.Type.EXPLOSION, "desc": "플레이어 사방에 포탄이 떨어진다. 특성을 찍을수록 3발에서 8발"},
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
