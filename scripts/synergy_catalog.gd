extends RefCounted
## 무기 순서로 도감 기록을 구분하고 고정 번호로 합동 공격을 연결한다.
const TIERS := ["실버", "골드", "프리즘"]
const POWER := [0.7, 1.0, 1.3]
const REWARD := 0.20
# 전투 중 누적 연계 경험치. 실버·골드·프리즘 효과 등급과 별개다.
const GROWTH_XP := [5,11,17,23,29,35,41,47,53,59,65,71,77]
const LINK_XP := {"normal":1,"elite":2,"boss":3}
const HOW_TO := "교체는 무기를 바꾸면 바로 발동합니다. 버프는 한 번 맞히고 교체하면 다음 무기가 강해집니다. 디버프는 상태를 남긴 적을 다른 무기로 맞히면 터집니다."
const GROWTH_HELP := "교체 후 첫 연계에 일반 적 1점, 엘리트 2점, 보스 3점을 얻습니다. 직전 성공과 반대 방향이면 1점을 더 얻습니다. 연계 레벨이 오르면 젬이 적은 주무기를 무료로 강화합니다. 젬 수가 같으면 교체 전 무기를 강화합니다."
const GROWTH_LIMIT := "첫 강화에 5점, 이후 매번 6점이 필요합니다. 주무기 획득·일반 강화 1장당 무료 강화 1회, 전투당 최대 13회입니다. 한도에 도달하면 다음 단계까지 경험치를 모아 둘 수 있습니다."
const JOINT_HELP := "양방향 연계를 한 번씩 성공하면 준비됩니다. 준비 후 다음 연계에 두 무기가 함께 공격합니다. 재사용은 12초 뒤부터 가능하며 대기 중에도 다시 충전됩니다."
const TITLE := "연계의 달인"
const GROUP_HELP := "첫 연계 명중 시 꺼낸 무기의 계열 보상도 한 번 발동합니다."
static var data := _load_catalog()


static func _load_catalog() -> Dictionary:
	var raw: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/synergies.json"))
	# 72개 번호는 도감과 합동 공격용이다. 일반 효과 수치는 선행 무기별로 한 번만 정의한다.
	for key in raw.combos:
		raw.combos[key].merge(raw.states[key.get_slice(">",0)].link)
	return raw


static func group(wid: String) -> Dictionary:
	return data.groups[data.states[wid].group]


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
