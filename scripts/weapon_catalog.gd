class_name WeaponCatalog
extends Object

## 무기 카탈로그.
## pistol = 시작 전용 낡은 권총. 나머지 무기는 인게임 1레벨 선택.

static var WEAPONS: Array = _catalog()
static var lookup := {}


static func _catalog() -> Array:
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/weapons.json"))
	for w in rows:
		for key in ["ammo", "pierce", "pellets", "burst", "dmg_type"]:
			if key in w:
				w[key] = int(w[key])
	return rows


static func count() -> int:
	return WEAPONS.size()


static func get_weapon(index: int) -> Dictionary:
	return WEAPONS[wrapi(index, 0, WEAPONS.size())]


static func get_by_id(id: String) -> Dictionary:
	if lookup.is_empty():
		for w in WEAPONS:
			lookup[w.id] = w
	return lookup.get(id, {})


static func index_of(id: String) -> int:
	for i in range(WEAPONS.size()):
		if str(WEAPONS[i]["id"]) == id:
			return i
	return 0


static func pickable_ids() -> Array[String]:
	var out: Array[String] = []
	for w in WEAPONS:
		var wid := str(w["id"])
		if bool(w.get("starter", false)):
			continue
		if wid.begins_with("aw_"):
			continue
		out.append(wid)
	return out


static func type_label(dmg_type: int) -> String:
	return str(DamageTypes.TYPE_NAMES.get(dmg_type, "일반"))


static func shot_sfx(weapon: Dictionary) -> String:
	var key := str(weapon.get("sfx_shot", "gunshot"))
	return key if key != "" else "gunshot"


static func reload_sfx(weapon: Dictionary) -> String:
	var key := str(weapon.get("sfx_reload", "reload"))
	return key if key != "" else "reload"
