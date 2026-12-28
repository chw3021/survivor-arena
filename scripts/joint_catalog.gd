extends RefCounted
## 보류 중인 합동 공격에서만 기존 72개 순서와 36종 공격을 로드한다.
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
