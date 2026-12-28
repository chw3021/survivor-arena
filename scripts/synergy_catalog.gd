extends RefCounted
## 무기 순서로 도감 기록을 구분하고 고정 번호로 합동 공격을 연결한다.
const TIERS := ["실버", "골드", "프리즘"]
const POWER := [0.7, 1.0, 1.3]
const REWARD := 0.20
# 전투 중 누적 연계 경험치. 실버·골드·프리즘 효과 등급과 별개다.
const GROWTH_XP := [5,11,17,23,29,35,41,47,53,59,65,71,77]
const LINK_XP := {"normal":2,"elite":2,"boss":3}
const HOW_TO := "교체는 무기를 바꾸면 바로 발동합니다. 버프는 한 번 맞히고 교체하면 다음 무기가 강해집니다. 디버프는 상태를 남긴 적을 다른 무기로 맞히면 터집니다."
const GROWTH_HELP := "교체 후 첫 연계에 일반 적과 엘리트는 2점, 보스는 3점을 얻습니다. 직전 성공과 반대 방향이면 1점을 더 얻습니다. 연계 레벨이 오르면 젬이 적은 주무기를 무료로 강화합니다. 젬 수가 같으면 교체 전 무기를 강화합니다."
const GROWTH_LIMIT := "첫 강화에 5점, 이후 매번 6점이 필요합니다. 주무기 획득·일반 강화 1장당 무료 강화 1회, 전투당 최대 13회입니다. 한도에 도달하면 다음 단계까지 경험치를 모아 둘 수 있습니다."
const JOINT_HELP := "두 무기로 한 번씩 연계하면 다음 연계에서 합동 공격이 나갑니다. 무기 순서와 상관없이 두 동작이 이어집니다. 재사용 대기 중에도 충전되며 12초 뒤 다시 쓸 수 있습니다."
const TITLE := "연계의 달인"
static var data := _load_catalog()


static func _load_catalog() -> Dictionary:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/synergies.json"))
	# 72개 번호는 도감과 합동 공격용이다. 일반 효과 수치는 선행 무기별로 한 번만 정의한다.
	for key in raw.combos:
		raw.combos[key].merge(raw.states[key.get_slice(">",0)].link)
	# 조합마다 공격은 하나이며, 어느 방향에서 조회해도 같은 두 동작을 실행한다.
	for key in raw.joints.keys():
		var reverse: String = key.get_slice(">",1)+">"+key.get_slice(">",0)
		var spec: Dictionary = raw.joints[key]
		spec.key = key
		spec.phases = [int(raw.combos[key].id), int(raw.combos[reverse].id)]
		raw.joints[reverse] = spec
	return raw


static func pair(first: String, second: String) -> Dictionary:
	return data.combos.get(first + ">" + second, {})


static func damage_percent(combo: Dictionary, grade: int) -> float:
	return float(combo.get("damage",0.0)) * POWER[grade]


static func effect(first: String, second: String, grade: int) -> String:
	var combo := pair(first,second)
	if not combo.has("damage"):
		return combo.effect
	var number := String.num(damage_percent(combo,grade),1).trim_suffix(".0")
	return combo.effect.replace("%d%%" % combo.damage,number+"%")


static func card_link(first: String, second: String) -> String:
	# 두 번째 무기를 획득하는 순간의 시너지는 항상 실버다.
	var combo := pair(first,second)
	return str(data.states[first].card_link).format({
		"value": int(combo.value),
		"damage": String.num(damage_percent(combo,0),1).trim_suffix(".0"),
	})


static func how(first: String) -> String:
	var state: Dictionary = data.states[first]
	match state.type:
		"교체": return "교체 즉시 발동"
		"버프": return "한 번 맞히고 교체"
		_: return "%s 상태인 적을 다시 공격" % state.state


static func tier(player, first: String, second: String) -> int:
	var a := AugmentCatalog.BANDS.find(player.weapon_meta_band_for(first))
	var b := AugmentCatalog.BANDS.find(player.weapon_meta_band_for(second))
	return maxi(0, mini(a, b))


static func merge_records(dest: Dictionary, incoming) -> void:
	if not incoming is Dictionary:
		return
	for key in data.combos:
		var record = incoming.get(key)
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
