class_name WeaponCatalog
extends Object

## 무기 카탈로그.
## pistol = 시작 전용 낡은 권총. 나머지 무기는 인게임 1레벨 선택.

const WEAPONS := [
	{
		"id": "pistol",
		"name": "낡은 권총",
		"damage": 9.0,
		"cooldown": 0.28,
		"range": 240.0,
		"kind": "projectile",
		"dmg_type": DamageTypes.Type.NONE,
		"spread": 0.04,
		"pellets": 1,
		"pierce": 0,
		"ammo": 10,
		"reload": 0.85,
		"speed": 480.0,
		"sfx_shot": "shot_pistol",
		"sfx_reload": "reload_pistol",
		"note": "시작 전용. 인게임에서 본 무기를 고른다.",
		"starter": true,
	},
	{
		"id": "pierce_pistol",
		"name": "관통 권총",
		"damage": 12.0,
		"cooldown": 0.22,
		"range": 280.0,
		"kind": "projectile",
		"dmg_type": DamageTypes.Type.PIERCE,
		"spread": 0.0,
		"pellets": 1,
		"pierce": 1,
		"ammo": 12,
		"reload": 2.0,
		"speed": 560.0,
		"crit_chance": 0.10,
		"sfx_shot": "shot_pistol",
		"sfx_reload": "reload_pistol",
		"note": "관통 권총. 장전 2초 / 장탄 12 / 치명타 10%",
	},
	{
		"id": "flamethrower",
		"name": "화염방사기",
		"damage": 6.0,
		"cooldown": 0.08,
		"range": 120.0,
		"kind": "cone",
		"dmg_type": DamageTypes.Type.EXPLOSION,
		"spread": 0.55,
		"pellets": 1,
		"pierce": 0,
		"ammo": 40,
		"reload": 1.1,
		"speed": 0.0,
		"sfx_shot": "shot_flame",
		"sfx_reload": "reload_rifle",
		"note": "폭발 광역 화염",
	},
	{
		"id": "shotgun",
		"name": "샷건",
		"damage": 7.0,
		"cooldown": 0.55,
		"range": 170.0,
		"kind": "projectile",
		"dmg_type": DamageTypes.Type.PIERCE,
		"spread": 0.35,
		"pellets": 5,
		"pierce": 0,
		"ammo": 6,
		"reload": 1.0,
		"speed": 460.0,
		"sfx_shot": "shot_shotgun",
		"sfx_reload": "reload_shotgun",
		"note": "관통 산탄",
	},
	{
		"id": "assault_rifle",
		"name": "자동화기",
		"damage": 8.0,
		"cooldown": 0.14,
		"range": 300.0,
		"kind": "projectile",
		"dmg_type": DamageTypes.Type.PIERCE,
		"spread": 0.08,
		"pellets": 1,
		"pierce": 2,
		"ammo": 24,
		"reload": 1.0,
		"speed": 600.0,
		"burst": 2,
		"sfx_shot": "shot_assault",
		"sfx_reload": "reload_rifle",
		"note": "2점사 자동화기",
	},
	{
		"id": "sniper",
		"name": "저격총",
		"damage": 42.0,
		"cooldown": 0.15,
		"range": 520.0,
		"kind": "projectile",
		"dmg_type": DamageTypes.Type.PIERCE,
		"spread": 0.0,
		"pellets": 1,
		"pierce": 4,
		"ammo": 1,
		"reload": 1.15,
		"speed": 900.0,
		"sfx_shot": "shot_sniper",
		"sfx_reload": "reload_heavy",
		"note": "관통 고화력, 조준 수축 후 단발",
	},
	{
		"id": "machine_gun",
		"name": "기관총",
		"damage": 5.5,
		"cooldown": 0.07,
		"range": 320.0,
		"kind": "projectile",
		"dmg_type": DamageTypes.Type.PIERCE,
		"spread": 0.12,
		"pellets": 1,
		"pierce": 1,
		"ammo": 50,
		"reload": 2.0,
		"speed": 580.0,
		"sfx_shot": "shot_mg",
		"sfx_reload": "reload_heavy",
		"note": "관통 지속사격",
	},
	{
		"id": "taser",
		"name": "레이저 소총",
		"damage": 16.0,
		"cooldown": 0.35,
		"range": 260.0,
		"kind": "beam",
		"dmg_type": DamageTypes.Type.ELECTRIC,
		"spread": 0.0,
		"pellets": 1,
		"pierce": 0,
		"ammo": 10,
		"reload": 1.0,
		"speed": 0.0,
		"stun": 0.35,
		"charge_time": 0.7,
		"sfx_shot": "shot_taser",
		"sfx_reload": "reload_energy",
		"note": "전격 레이저. 충전 공격 가능",
	},
	{
		"id": "emp_launcher",
		"name": "EMP발사기",
		"damage": 16.0,
		"cooldown": 0.7,
		"range": 260.0,
		"kind": "emp_orb",
		"dmg_type": DamageTypes.Type.ELECTRIC,
		"spread": 0.0,
		"pellets": 1,
		"pierce": 0,
		"ammo": 5,
		"reload": 1.2,
		"speed": 340.0,
		"aoe": 70.0,
		"is_emp": true,
		"sfx_shot": "shot_emp",
		"sfx_reload": "reload_energy",
		"note": "전격 광역, 속성일치 200%",
	},
	{
		"id": "grenade_launcher",
		"name": "유탄발사기",
		"damage": 22.0,
		"cooldown": 0.65,
		"range": 300.0,
		"kind": "grenade",
		"dmg_type": DamageTypes.Type.EXPLOSION,
		"spread": 0.05,
		"pellets": 1,
		"pierce": 0,
		"ammo": 6,
		"reload": 1.4,
		"speed": 380.0,
		"aoe": 78.0,
		"sfx_shot": "shot_emp",
		"sfx_reload": "reload_heavy",
		"note": "폭발 유탄",
	},
]


static func count() -> int:
	return WEAPONS.size()


static func get_weapon(index: int) -> Dictionary:
	return WEAPONS[wrapi(index, 0, WEAPONS.size())]


static func get_by_id(id: String) -> Dictionary:
	for w in WEAPONS:
		if str(w["id"]) == id:
			return w
	return {}


static func index_of(id: String) -> int:
	for i in range(WEAPONS.size()):
		if str(WEAPONS[i]["id"]) == id:
			return i
	return 0


static func pickable_ids() -> Array[String]:
	var out: Array[String] = []
	for w in WEAPONS:
		if bool(w.get("starter", false)):
			continue
		out.append(str(w["id"]))
	return out


static func type_label(dmg_type: int) -> String:
	return str(DamageTypes.TYPE_NAMES.get(dmg_type, "일반"))


static func shot_sfx(weapon: Dictionary) -> String:
	var key := str(weapon.get("sfx_shot", "gunshot"))
	return key if key != "" else "gunshot"


static func reload_sfx(weapon: Dictionary) -> String:
	var key := str(weapon.get("sfx_reload", "reload"))
	return key if key != "" else "reload"
