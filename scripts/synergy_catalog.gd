extends RefCounted
## 목록 순서와 무관하게 저장 키는 선행 무기>후속 무기, 전투 판정은 고정 번호를 쓴다.
const TIERS := ["실버", "골드", "프리즘"]
const POWER := [0.7, 1.0, 1.3]
const REWARD := 0.20
const TITLE := "연계의 달인"
static var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/synergies.json"))


static func pair(first: String, second: String) -> Dictionary:
	return data.combos.get(first + ">" + second, {})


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
		dest[key] = {"grade":maxi(grade, old.get("grade", 0)), "wins":maxi(wins, old.get("wins", 0)), "peak":maxf(peak,old.get("peak",0.0))}
