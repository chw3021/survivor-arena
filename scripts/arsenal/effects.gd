extends RefCounted
## 본탄만 직업 효과와 표식을 소비한다. 파편, 장판, 정산은 extra()를 쓴다.
const PISTOL := "pierce_pistol"
const SHOTGUN := "shotgun"
const FLAME := "flamethrower"
const GRENADE := "grenade_launcher"
const FIRE := Color("ff7739")
const GOLD := Color("ffd868")
const BLUE := Color("67ddff")
var p
var states := {}
var zones: Array[Dictionary] = []
var _chains: Array[Dictionary] = []
var _chain_active := false


func _init(player) -> void:
	p = player
	Game.slain.connect(_on_slain)


func valid(e) -> bool:
	return is_instance_valid(e) and e.hp > 0 and not e.ward and not e.is_queued_for_deletion()


func enemies() -> Array:
	return p.get_tree().get_nodes_in_group("enemies")


func near(at: Vector2, radius: float) -> Array:
	var result := []
	for e in enemies():
		if valid(e) and at.distance_squared_to(e.global_position) <= radius * radius:
			result.append(e)
	return result


func nearest(at: Vector2, radius: float, skip: Dictionary) -> Node2D:
	var best: Node2D
	var distance := radius * radius
	for e in enemies():
		if not valid(e) or skip.has(e.get_instance_id()):
			continue
		var d := at.distance_squared_to(e.global_position)
		if d <= distance:
			distance = d
			best = e
	return best


func state(e) -> Dictionary:
	if not states.has(e):
		states[e] = {"weak":0.0,"fracture":0.0,"shock":0.0,"seal":0.0,"melt":0.0,"ticks":0,"power":0.0,
			"ignition":0,"heat":0,"bursts":0,"pulse":0.0,"last":-10.0,"blast":0.0}
	var s: Dictionary = states[e]
	s.expiry = p.lab.now + 4.0
	return s


func shock(e, w: Dictionary, duration := 2.5) -> void:
	if not valid(e):
		return
	var s := state(e)
	s.shock = p.lab.now + duration
	s.charged_by = w.id
	s.split = w.traits.has("lab:lz_split")


func stun(e, duration: float) -> bool:
	if not valid(e) or e.rank == "boss" or e.is_in_group("shrine_guard"):
		return false
	var s := state(e)
	if s.get("stun_ready",0.0) > p.lab.now or e.stun_left > 0:
		return false
	e.apply_stun(duration)
	s.stun_ready = p.lab.now + duration + 0.8
	return true


func along(origin: Vector2, dir: Vector2, reach: float, width: float) -> Array:
	var result := []
	for e in enemies():
		if not valid(e):
			continue
		var offset: Vector2 = e.global_position - origin
		var length := offset.dot(dir)
		if length >= 0 and length <= reach and absf(offset.cross(dir)) <= width:
			result.append(e)
	result.sort_custom(func(a,b): return dir.dot(a.global_position) < dir.dot(b.global_position))
	return result


func push(e, motion: Vector2) -> void:
	if valid(e) and e.rank != "boss" and not e.dummy and not e.is_in_group("shrine_guard"):
		var point: Vector2 = e.global_position + motion
		e.global_position = p._clamp_point_to_room(point, 16.0)


func ignite(e, amount: float, source: String, applied_by := -1) -> void:
	if not valid(e):
		return
	var s := state(e)
	if s.ticks == 0:
		s.next = p.lab.now + 0.5
	if s.ticks == 0 or s.power <= amount:
		s.power = amount
		s.source = source
	s.ticks = 4
	s.applied_by = applied_by
	s.ignition = 0


func _drain(s: Dictionary) -> float:
	var amount: float = s.ticks * s.power * 0.15
	s.ticks = 0
	s.heat = 0
	return amount


func settle(e, source: String, skip_shot := -2) -> void:
	if valid(e) and states.has(e) and states[e].ticks > 0 and states[e].applied_by != skip_shot:
		extra(e, _drain(states[e]), source)
		p.lab.notify_hit("연소 정산")


func _on_slain(e) -> void:
	if not _chain_active and states.has(e) and states[e].ticks > 0 and p._has_weapon_aug("lab:ft_chain"):
		_chains.append({"pos":e.global_position,"power":states[e].power})
	states.erase(e)


func chain(at: Vector2, power: float) -> void:
	_chain_active = true
	Vfx.explosion(at,FIRE,90)
	var left := 3
	for other in near(at,90):
		extra(other, power, FLAME)
		if left > 0 and valid(other):
			ignite(other,power,FLAME)
			if other.rank == "normal" and other.slow_left <= 0:
				other.apply_slow(0.5,0.75)
			left -= 1
	_chain_active = false


func extra(e, amount: float, source: String) -> void:
	if valid(e) and amount > 0:
		DmgNumbers.pending_crit = false
		e.take_damage(amount,p.global_position,WeaponCatalog.get_by_id(source).fx_style,false,0.0,source)


func direct(e, w: Dictionary, raw: float, innate: bool, detonate := false) -> Dictionary:
	var s := state(e)
	var at: Vector2 = e.global_position
	var now: float = p.lab.now
	var weak: bool = now < s.weak and w.get("placed_weak",0) != e.get_instance_id()
	var fractured: bool = now < s.fracture and (w.id in [SHOTGUN,GRENADE,"emp_launcher"] or w.traits.has("lab:pp_magnum") or w.traits.has("lab:sn_ap"))
	var shot: Dictionary = w.get("link_shot",{})
	var forced: bool = w.forced_crit or shot.get("crit",false) or w.get("last_round", false)
	var critical: bool = forced or innate or randf() < w.get("crit_chance",0.05)
	var amount: float = raw * shot.get("rate",1.0)
	if critical:
		amount *= 1.6 + float(w.crit_bonus)
		if innate and forced:
			amount *= 1.1
	if weak:
		amount *= 1.3
		s.weak = 0.0
		p.lab.notify_hit("약점 적중")
	if fractured:
		amount *= 1.25
		s.fracture = 0.0
		p.lab.notify_hit("파쇄 적중")
	if s.seal > now:
		amount += s.seal_damage
		s.seal = 0.0
		p.lab.notify_hit("결투의 인장")
	if s.melt > now:
		amount += s.melt_damage
		s.melt = 0.0
		s.fracture = now + 2.5
		p.lab.notify_hit("고열 용해")
	var charged: bool = w.get("charged",false) and w.id == "taser"
	var discharge: bool = now < s.shock and (charged or (w.id != "taser" and w.id != s.get("charged_by","")))
	if charged and w.get("sources",0) >= 2:
		discharge = false
	if discharge:
		s.shock = 0.0
		w.sources = int(w.get("sources",0))+1
	var burned: bool = detonate and s.ticks > 0
	if burned:
		amount += _drain(s)
		p.lab.notify_hit("연소 정산")
	p.lab.last_hit[w.id] = now
	p.lab.grenades.other_hit(w.id)
	var before: float = e.hp
	DmgNumbers.pending_crit = critical
	e.take_damage(amount,w.origin,w.fx_style,false,0.0,w.id)
	var heavy: bool = w.id == SHOTGUN and innate
	Sfx.play("hit",0.74 if heavy else 1.0,-6.0 if heavy else -10.0,80)
	if not shot.is_empty():
		p.synergy.landed(shot)
		p.synergy.resolve(shot,e,before,at)
	if discharge:
		p.lab.laser.discharge(e,at,w,s.get("split",false))
	return {"weak":weak,"fractured":fractured,"burned":burned,"discharged":discharge,
		"critical":critical,"damage":amount,"killed":e.hp <= 0}


func blast(at: Vector2, radius: float, amount: float, source: String, burn := false, counts := {}, skip_shot := -2) -> void:
	Vfx.explosion(at,FIRE if burn else GOLD,radius)
	for e in near(at,radius):
		if counts.get(e,0) >= 2:
			continue
		counts[e] = int(counts.get(e,0)) + 1
		if burn:
			settle(e,source,skip_shot)
		extra(e,amount,source)


func fragment(w: Dictionary, origin: Vector2, dir: Vector2, amount: float, ignore = null, counts := {}, reach := 165.0, pierces := false) -> bool:
	var end := origin + dir * reach
	var first: Node2D
	for e in enemies():
		if not valid(e) or e == ignore or counts.get(e,0) >= 2:
			continue
		var d: Vector2 = e.global_position-origin
		if d.dot(dir) <= 0 or d.dot(dir) > reach or absf(d.cross(dir)) > 17:
			continue
		if pierces:
			counts[e] = int(counts.get(e,0))+1
			extra(e,amount,w.id)
			continue
		if first == null or d.length_squared() < origin.distance_squared_to(first.global_position):
			first = e
	if first:
		end = first.global_position
		counts[first] = int(counts.get(first,0))+1
		extra(first,amount,w.id)
	Vfx.sky_beam(origin,end,GOLD,0.09)
	return first != null


func zone(at: Vector2, radius: float, power: float, source: String) -> void:
	var period := 0.4 if source == FLAME else 0.5
	var total := 0
	for z in zones:
		if z.source == source:
			total += 1
	if total >= (3 if source == FLAME else 6):
		for i in zones.size():
			if zones[i].source == source:
				zones.remove_at(i)
				break
	zones.append({"pos":at,"radius":radius,"power":power,"source":source,"hits":{},"ticks":3,
		"next":p.lab.now+period,"period":period})


func update_effects() -> void:
	var now: float = p.lab.now
	for e in states.keys():
		if not valid(e) or not states.has(e) or states[e].expiry < now:
			states.erase(e)
			continue
		var s: Dictionary = states[e]
		if s.ticks > 0 and s.next <= now + 0.00001:
			s.next += 0.5
			extra(e,s.power*0.15,s.source)
			s.ticks -= 1
			if s.ticks == 0:
				s.heat = 0
	for i in range(zones.size()-1,-1,-1):
		var z := zones[i]
		if now + 0.00001 < z.next:
			continue
		var fire: bool = z.source == FLAME
		for e in near(z.pos,z.radius):
			if not fire:
				var s := state(e)
				if s.get("napalm_at",0.0) > now + 0.00001:
					continue
				s.napalm_at = now+0.5
			extra(e,z.power * (0.35 if fire else 0.20),z.source)
			if not z.hits.has(e):
				ignite(e,z.power,z.source)
				z.hits[e] = true
		z.next += z.period
		z.ticks -= 1
		if z.ticks <= 0:
			zones.remove_at(i)
	while not _chains.is_empty():
		var c: Dictionary = _chains.pop_back()
		p.lab.kill_procs += 1
		chain(c.pos,c.power)


func draw_status(layer: Node2D) -> void:
	var now: float = p.lab.now
	for z in zones:
		var at := layer.to_local(z.pos)
		layer.draw_circle(at,z.radius,Color(1.0,0.28,0.05,0.17))
		layer.draw_arc(at,z.radius,0,TAU,24,FIRE,1.6)
	for e in states:
		if not valid(e):
			continue
		var s: Dictionary = states[e]
		var pos := layer.to_local(e.global_position).round() + Vector2(-5,-36)
		if s.ticks > 0:
			layer.draw_colored_polygon(PackedVector2Array([pos+Vector2(-4,4),pos+Vector2(2,-7),pos+Vector2(4,4)]),FIRE)
			if s.heat > 0:
				for i in 6:
					var pip := Rect2(pos + Vector2(i*4-10,7),Vector2(3,4))
					layer.draw_rect(pip,FIRE if i < s.heat else Color("3e2632"))
			pos.x += 11
		if s.weak > now:
			layer.draw_colored_polygon(PackedVector2Array([pos+Vector2.UP*6,pos+Vector2.RIGHT*5,pos+Vector2.DOWN*6,pos+Vector2.LEFT*5]),GOLD)
			layer.draw_circle(pos,2,Color("421f20"))
			pos.x += 12
		if s.fracture > now:
			layer.draw_line(pos+Vector2(-3,-4),pos+Vector2(2,4),BLUE,3)
			layer.draw_line(pos+Vector2(3,-4),pos+Vector2(8,4),BLUE,3)
			pos.x += 14
		if s.shock > now:
			var bolt := PackedVector2Array([pos+Vector2(2,-7),pos+Vector2(-4,1),pos+Vector2(2,0),pos+Vector2(-2,7)])
			layer.draw_polyline(bolt,Color("241331"),6)
			layer.draw_polyline(bolt,Color("8efaff"),3)
			pos.x += 10
		if s.seal > now or s.melt > now:
			layer.draw_circle(pos,5,Color("ff52bf"))
	if p.lab.barrier > 0:
		layer.draw_arc(Vector2.ZERO,24,0,TAU,24,BLUE,2)
