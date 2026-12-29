extends RefCounted
## 직업 ID는 슬롯 순서, 무기 이름과 독립적이며 도감·저장 데이터에서도 그대로 쓴다.
const TIERS := ["실버", "골드", "프리즘"]
const TITLE := "연계의 달인"
const HOW_TO := "서로 다른 주무기 두 개를 소지하면 계열 조합에 따라 직업이 정해집니다. 등급은 두 무기 중 낮은 쪽을 따릅니다."
const SMOKE_TIME := [4.0, 5.0, 6.0]
const SMOKE_CD := 8.0
const SMOKE_RADIUS := 112.0
const RAGE_KILLS := 32
const RAGE_TIME := 2.0
const RAGE_SPEED := [55, 70, 85]
const NUKE_KILLS := 20
const NUKE_RADIUS := 310.0
const EXECUTE_RADIUS := 48.0
const DASH_RADIUS := 52.0
const STACK_PCT := [1.5, 2.0, 2.5]
const MAX_STACKS := 50
const MISS := 10
# 기본 피해와 레벨당 증가량. 등급 보정은 두 항 모두에 적용한다.
const DAMAGE := {"maniac":[95.0,8.0], "executioner":[6.0,0.55], "bulldozer":[12.0,1.1]}
const POWER := [1.0, 1.25, 1.5]
static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/classes.json"))
static var FAMILIES: Dictionary = data.families


static func pair(first: String, second: String) -> Dictionary:
	if first == second or first not in FAMILIES or second not in FAMILIES:
		return {}
	var a: String = FAMILIES[first]
	var b: String = FAMILIES[second]
	for combo in data.combos.values():
		var f: Array = combo.families
		if (a == f[0] and b == f[1]) or (a == f[1] and b == f[0]):
			return combo
	return {}


static func damage(id: String, grade: int, level: int) -> float:
	var base: Array = DAMAGE[id]
	return (base[0] + base[1] * level) * POWER[grade]


static func description(id: String, grade: int) -> String:
	match id:
		"assassin": return "직전 무기로 명중한 뒤 2초 안에 다른 총을 발사하면 %d초간 연막 생성. 안에서 발사한 주무기 치명타 확률 100%%. 재사용 %d초." % [SMOKE_TIME[grade], SMOKE_CD]
		"berserker": return "%d명 처치마다 %d초간 공격 속도 +%d%%, 탄약 무제한." % [RAGE_KILLS, RAGE_TIME, RAGE_SPEED[grade]]
		"executor": return "명중 +1, 빗나감 −%d. 살의당 주무기 피해 +%s%% (최대 %d중첩)." % [MISS, str(STACK_PCT[grade]), MAX_STACKS]
	if not DAMAGE.has(id):
		return ""
	var formula := "피해 %s + 레벨 × %s" % [String.num(damage(id,grade,0),2), String.num(DAMAGE[id][1]*POWER[grade],4)]
	match id:
		"maniac": return "%d명 처치마다 자신 주변 핵폭발. 핵폭발 처치 제외. %s." % [NUKE_KILLS,formula]
		"executioner": return "주무기 적중 시 체력 20%% 이하인 적을 처형. 주변 폭발 %s." % formula
		_: return "대시 경로에 연쇄 폭발. 적마다 1회 %s." % formula


static func effect(first: String, second: String, grade: int) -> String:
	return description(pair(first,second).get("key",""), grade)


static func tier(player, first: String, second: String) -> int:
	var a := AugmentCatalog.BANDS.find(player.weapon_meta_band_for(first))
	var b := AugmentCatalog.BANDS.find(player.weapon_meta_band_for(second))
	return maxi(0, mini(a, b))


static func record_key(raw: String) -> String:
	if raw in data.combos:
		return raw
	var ids := raw.replace("machine_gun","assault_rifle").split(">")
	if ids.size() != 2:
		return ""
	if ids[0] == ids[1]:
		return "berserker" if raw in ["machine_gun>assault_rifle","assault_rifle>machine_gun"] else ""
	return pair(ids[0],ids[1]).get("key","")


static func merge_records(dest: Dictionary, incoming) -> void:
	if not incoming is Dictionary:
		return
	for raw in incoming:
		var key := record_key(str(raw))
		if key.is_empty():
			continue
		var record = incoming.get(raw)
		if not record is Dictionary:
			continue
		var grade = record.get("grade")
		var wins = record.get("wins", 0)
		if typeof(grade) not in [TYPE_FLOAT, TYPE_INT] or typeof(wins) not in [TYPE_FLOAT, TYPE_INT]:
			continue
		if not is_finite(grade) or not is_finite(wins) or grade < 0 or grade > 2 or wins < 0 or wins > 1000000000:
			continue
		var old: Dictionary = dest.get(key, {})
		var peak = record.get("peak",0.0)
		if typeof(peak) not in [TYPE_FLOAT, TYPE_INT] or not is_finite(peak) or peak < 0 or peak > 1e12:
			continue
		dest[key] = {"grade":maxi(grade, old.get("grade", 0)), "wins":maxi(wins, old.get("wins", 0)), "peak":maxf(peak,old.get("peak",0.0)),
			"joint":old.get("joint",false) or is_same(record.get("joint"),true)}
