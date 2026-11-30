class_name DamageTypes
extends Object

## 공격 속성 / 적 장갑 상성.
## 일반몹은 NONE(무속성). 엘리트/보스만 LIGHT/HEAVY/SPECIAL.
## 경무장(LIGHT) → 폭발, 중장(HEAVY) → 관통, 이능(SPECIAL) → 전격.

enum Type { NONE, EXPLOSION, PIERCE, ELECTRIC }
enum Armor { NONE, LIGHT, HEAVY, SPECIAL }

const TYPE_NAMES := {
	Type.NONE: "일반",
	Type.EXPLOSION: "폭발",
	Type.PIERCE: "관통",
	Type.ELECTRIC: "전격",
}

const ARMOR_NAMES := {
	Armor.NONE: "일반 신도",
	Armor.LIGHT: "경무장 신도",
	Armor.HEAVY: "중장 집행자",
	Armor.SPECIAL: "이능 사제",
}

const ARMOR_COLORS := {
	Armor.NONE: Color(0.72, 0.22, 0.28),
	Armor.LIGHT: Color(0.72, 0.22, 0.28),
	Armor.HEAVY: Color(0.55, 0.42, 0.18),
	Armor.SPECIAL: Color(0.45, 0.28, 0.72),
}

const TYPE_COLORS := {
	Type.NONE: Color(0.85, 0.85, 0.9),
	Type.EXPLOSION: Color(1.0, 0.35, 0.15),
	Type.PIERCE: Color(0.95, 0.88, 0.25),
	Type.ELECTRIC: Color(0.35, 0.75, 1.0),
}


static func is_match(dmg_type: int, armor: int) -> bool:
	if armor == Armor.NONE:
		return false
	return (
		(dmg_type == Type.EXPLOSION and armor == Armor.LIGHT)
		or (dmg_type == Type.PIERCE and armor == Armor.HEAVY)
		or (dmg_type == Type.ELECTRIC and armor == Armor.SPECIAL)
	)


static func multiplier(dmg_type: int, armor: int, is_emp: bool = false) -> float:
	if armor == Armor.NONE or dmg_type == Type.NONE:
		return 1.0
	if is_match(dmg_type, armor):
		return 2.0 if is_emp else 1.75
	return 0.65


static func stage_damage_scale(elapsed: float) -> float:
	var stage := int(elapsed / 60.0) + 1
	return 1.0 + float(stage - 1) * 0.12


static func random_armor() -> int:
	return [Armor.LIGHT, Armor.HEAVY, Armor.SPECIAL][randi() % 3]
