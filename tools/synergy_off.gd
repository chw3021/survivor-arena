extends "res://scripts/synergy.gd"
## 측정 전용. 이전 무기의 탄환과 지속 피해를 제외한 직접 명중을 관측한다.
var hit := false
var disabled := false
var blocked_source := ""


func switched(previous: String, previous_damage := 0.0) -> void:
	hit = false
	if disabled or previous == blocked_source:
		# 정방향 전용 측정에서는 역방향 교체 즉시 효과와 남아 있는 표식도 차단한다.
		marks.clear()
		super.switched("")
	else:
		super.switched(previous,previous_damage)


func prepare(s: Dictionary, e, dmg: float, chance: float) -> Dictionary:
	if s.turn == turn and s.wid == p.weapon_id and _live(e):
		hit = true
	if disabled:
		return {"fx":0,"d":dmg,"chance":chance,"source":"","pos":e.global_position,"power":0.0}
	return super.prepare(s,e,dmg,chance)
