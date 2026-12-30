class_name DamageTypes
extends Object

## 공격 연출에 쓰는 색상 키. 피해량 계산과는 무관하다.

enum Type { NONE, EXPLOSION, PIERCE, ELECTRIC, ICE, POISON, LIGHT }

const TYPE_COLORS := {
	Type.ICE: Color("a6f8ff"),
	Type.POISON: Color("adf548"),
	Type.LIGHT: Color("ff79b8"),
	Type.NONE: Color(0.85, 0.85, 0.9),
	Type.EXPLOSION: Color(1.0, 0.35, 0.15),
	Type.PIERCE: Color(0.95, 0.88, 0.25),
	Type.ELECTRIC: Color(0.35, 0.75, 1.0),
}


static func stage_damage_scale(elapsed: float) -> float:
	var stage := int(elapsed / 60.0) + 1
	return 1.0 + float(stage - 1) * 0.12
