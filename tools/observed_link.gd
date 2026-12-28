extends "res://scripts/synergy.gd"
# 실제 연계 처리 중에만 보조 표적을 노출해 직접 타격, 상태 피해와 계열 보상을 분리한다.
var group_calls := 0
var probes := []

func _group_hit(shot: Dictionary, enemy, at: Vector2) -> void:
	group_calls += 1
	var dir := p.global_position.direction_to(at)
	var offsets := [dir*150,dir.orthogonal()*70,dir.orthogonal()*105]
	for i in probes.size():
		probes[i].global_position = at+offsets[i]
		probes[i].damage = 0.0
		probes[i].slow = 0.0
		probes[i].add_to_group("enemies")
	var before: float = enemy.damage
	super._group_hit(shot,enemy,at)
	for t in probes:
		t.remove_from_group("enemies")
	var reward := Catalog.group(shot.wid)
	var amount: float = enemy.damage-before
	match reward.name:
		"관통탄":
			assert(is_equal_approx(amount,p.joint_dps(shot.wid)*reward.power) and amount>0)
			assert(is_equal_approx(probes[0].damage,amount) and probes[1].damage==0 and probes[2].damage==0)
		"여진":
			assert(is_equal_approx(amount,p.joint_dps(shot.wid)*reward.power) and amount>0)
			assert(probes[0].damage==0 and is_equal_approx(probes[1].damage,amount) and probes[2].damage==0)
		"둔화":
			assert(amount==0 and probes[0].slow==0)
			for t in [enemy,probes[1],probes[2]]:
				assert(t.slow==2.0 and is_equal_approx(t.slow_mul,0.70))
		_:
			assert(false,shot.wid)
