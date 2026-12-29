extends "res://scripts/arsenal/effects.gd"
## 산탄은 같은 발사와 대상에 속한 낱알을 묶고, 관통은 대상마다 판정한다.
var _volleys: Array[Dictionary] = []
var _echoes: Array[Dictionary] = []
var _weak_count := 0
var _dual_target := 0
var _dual_hand := 0
var _dual_ready := false
var _focus := 0
var _focus_count := 0
var _focus_sum := 0.0
var _close_hits := 0
var _pull_at := 0.0


func tick(_delta: float) -> void:
	while not _volleys.is_empty() and _volleys[0].at <= p.lab.now:
		var v: Dictionary = _volleys.pop_front()
		if valid(v.enemy):
			_shotgun(v.enemy, v.w, v.w.volleys[v.id], v.point)
	update_effects()


func pistol_fire(w: Dictionary) -> void:
	if w.moving and p.lab.grenades.live.is_empty():
		# 이동형 조준 보정은 발사 순간 한 번만 적용한다. 설치 유탄을 노릴 때는 보정하지 않는다.
		var best := 0.09
		var ray: Vector2 = w.direction
		for e in near(w.origin,w.range):
			var aim: Vector2 = w.origin.direction_to(e.global_position)
			var distance := absf(ray.angle_to(aim))
			if distance < best:
				best = distance
				w.direction = ray.slerp(aim,0.45)
	var origin: Vector2 = w.origin + w.direction*22
	if w.traits.has("lab:pp_dual"):
		origin += w.direction.orthogonal() * (6 if w.seq % 2 == 0 else -6)
		w.bounce = _dual_ready
		_dual_ready = false
	if w.traits.has("lab:pp_return"):
		w.record = {"end":origin,"amount":w.damage}
		_echoes.append(w.record)
		if _echoes.size() > 4:
			_echoes.pop_front()
	p._spawn_bullet_at(origin,w.direction,w,w.damage)


func recall() -> void:
	if _echoes.size() < 4:
		_echoes.clear()
		return
	var counts := {}
	var to: Vector2 = p.global_position
	for shot in _echoes:
		var from: Vector2 = shot.end
		Vfx.sky_beam(from,to,BLUE,0.18)
		for e in enemies():
			if not valid(e) or counts.get(e,0) >= 2:
				continue
			var closest := Geometry2D.get_closest_point_to_segment(e.global_position,from,to)
			if closest.distance_squared_to(e.global_position) <= 19*19:
				extra(e,shot.amount*0.4,PISTOL)
				counts[e] = int(counts.get(e,0))+1
	_echoes.clear()
	p.lab.notify_hit("은빛 귀환")


func bullet(e, bolt: Area2D, w: Dictionary) -> void:
	if not valid(e) or not Game.running:
		return
	if w.id == "assault_rifle":
		p.lab.rifle.hit(e,w)
		return
	if w.id == "sniper":
		p.lab.sniper.hit(e,w)
		return
	if w.id == PISTOL:
		_pistol(e,bolt,w)
		return
	if w.has("link_shot"):
		p.synergy.landed(w.link_shot)
	if not w.has("volleys"):
		w.volleys = {}
	var id: int = e.get_instance_id()
	if w.volleys.has(id):
		w.volleys[id] += 1
		return
	w.volleys[id] = 1
	_volleys.append({"at":p.lab.now+0.036,"point":e.global_position,"enemy":e,"w":w,"id":id})


func _pistol(e, bolt: Area2D, w: Dictionary) -> void:
	var at: Vector2 = e.global_position
	var id: int = e.get_instance_id()
	var dir: Vector2 = bolt.get_meta("move_dir")
	var hits: Dictionary = bolt.get_meta("hit_ids")
	var a: Dictionary = w.traits
	var hit := direct(e,w,w.damage,w.precise)
	var first: bool = not w.has("contact")
	w.contact = true
	if w.precise and first:
		p.lab.notify_hit("정밀장전")
	if w.moving:
		_weak_count += 1
		if _weak_count % 3 == 0 and valid(e):
			state(e).weak = p.lab.now + 2.0
	if first and a.has("lab:pp_dual"):
		if _dual_target == id and _dual_hand != w.seq % 2:
			_dual_ready = true
			_dual_target = 0
		else:
			_dual_target = id
			_dual_hand = w.seq % 2
	if hit.fractured and a.has("lab:pp_magnum"):
		fragment(w,at,dir,w.damage*0.7,e,{},200.0,true)
	if first and w.get("bounce",false):
		_bounce(e,at,w.damage*0.35,false)
	if first and a.has("lab:pp_ricochet"):
		_bounce(e,at,w.damage*0.5,true)
	if w.get("ignite",false):
		ignite(e,w.damage,PISTOL)
		var skip := {id:true}
		for i in 2:
			var other := nearest(at,48,skip)
			if other:
				ignite(other,w.damage,PISTOL)
				skip[other.get_instance_id()] = true
	if a.has("lab:pp_sun") and hit.weak and not first:
		var behind := nearest(at + dir*68,68,hits)
		if behind:
			w.placed_weak = behind.get_instance_id()
			state(behind).weak = p.lab.now + 2.0
	var golden: bool = a.has("lab:pp_golden")
	var precise_turn: bool = not w.moving and hit.weak
	if golden and hit.weak and not w.has("extended"):
		w.extended = true
		bolt.set_meta("pierce_left",int(bolt.get_meta("pierce_left"))+1)
	if (golden and (first or w.get("extended",false))) or precise_turn:
		var target := nearest(at,140,hits)
		if target:
			var turn := bolt.global_position.direction_to(target.global_position)
			bolt.set_meta("move_dir",turn)
			bolt.rotation = turn.angle()
	# 관통한 뒷줄은 조준 중인 첫 적의 연속 명중을 끊지 않는다.
	if first and a.has("lab:pp_focus_fire"):
		if _focus != id:
			_focus_count = 0
			_focus_sum = 0
			_focus = id
		_focus_sum += w.damage
		_focus_count += 1
		if _focus_count >= 3 and valid(e):
			var s := state(e)
			s.seal = p.lab.now + 2.0
			s.seal_damage = _focus_sum*0.45
			_focus_count = 0
			_focus_sum = 0.0
	if first and w.get("last_round",false):
		blast(at,75,w.damage,PISTOL)
		p.lab.notify_hit("비장의 한 발")


func _bounce(e, at: Vector2, amount: float, solo: bool) -> void:
	var next := nearest(at,160,{e.get_instance_id():true})
	if next:
		Vfx.sky_beam(at,next.global_position,GOLD,0.14)
		extra(next,amount,PISTOL)
	elif solo:
		extra(e,amount*0.5,PISTOL)


func _shotgun(e, w: Dictionary, count: int, at: Vector2) -> void:
	var close: bool = count * 2 >= w.pellets and at.distance_to(w.origin) <= w.close_range
	var a: Dictionary = w.traits
	var power: float = w.damage * w.pellets
	var hit := direct(e,w,w.damage*count,close)
	if close:
		p.lab.notify_hit("영거리 제압")
		if w.moving and valid(e):
			state(e).fracture = p.lab.now + 2.5
		elif not w.moving:
			push(e,w.direction*24)
		if a.has("lab:sg_riot"):
			for other in near(at,80):
				if other != e:
					push(other,at.direction_to(other.global_position)*18)
		if a.has("lab:sg_lifesteal") and not w.has("shield_hit") and p.lab.barrier <= 0:
			w.shield_hit = true
			_close_hits += 1
			if _close_hits >= 3:
				_close_hits = 0
				p.lab.barrier = p.max_hp*0.06
				p.lab.barrier_until = p.lab.now + 3.0
				p.lab.notify_hit("보호막")
		if a.has("lab:sg_split") and not w.has("split"):
			w.split = true
			var counts := {}
			var landed := false
			for angle in [-0.48,-0.13,0.13,0.48]:
				if fragment(w,at,w.direction.rotated(angle),power*0.18,e,counts):
					landed = true
			if not landed:
				for angle in [-0.13,0.13]:
					Vfx.sky_beam(at+w.direction.rotated(angle)*54,at,GOLD,0.09)
					extra(e,power*0.18,SHOTGUN)
	if a.has("lab:sg_frag"):
		if (close or hit.fractured) and valid(e):
			state(e).weak = p.lab.now + 2.0
		if hit.fractured:
			for angle in [-0.16,0.16]:
				fragment(w,at,w.direction.rotated(angle),power*0.35,e)
	if a.has("lab:sg_explosive") and not w.has("exploded"):
		w.exploded = true
		blast(at,58,power*0.25,SHOTGUN,true,{},w.seq)


func shotgun_finish(w: Dictionary) -> void:
	var power: float = w.pellets*w.damage
	var recoil: bool = w.traits.has("lab:sg_recoil")
	if recoil or w.traits.has("lab:sg_double"):
		p.move_and_collide(-w.direction*(64 if recoil else 24))
	if recoil:
		Vfx.ring(w.origin,GOLD,42)
		Vfx.ring(p.global_position,GOLD,42)
		for e in enemies():
			if not valid(e):
				continue
			var point := Geometry2D.get_closest_point_to_segment(e.global_position,w.origin,p.global_position)
			if point.distance_to(e.global_position) <= 42:
				extra(e,power*0.5,SHOTGUN)
	if w.traits.has("lab:sg_dragon"):
		Vfx.flame_cone(w.origin,w.direction,FIRE,150,0.68)
		for e in near(w.origin,150):
			if absf(w.direction.angle_to(e.global_position-w.origin)) > 0.68:
				continue
			settle(e,SHOTGUN)
			extra(e,power*0.6,SHOTGUN)
			ignite(e,power*0.6,SHOTGUN,w.seq)
		p.lab.notify_hit("용의 숨결")


func spray(w: Dictionary) -> void:
	var a: Dictionary = w.traits
	var blue: bool = a.has("lab:ft_protocol") and w.seq % 6 == 0
	var aura: bool = a.has("lab:ft_heart") and w.seq % 2 == 0
	var overload: bool = a.has("lab:ft_overload") and w.final and w.spent >= 16
	var pull: bool = a.has("lab:ft_vacuum") and p.lab.now >= _pull_at
	var amount: float = w.damage * (2.60 if blue else 1.0)
	var reach: float = w.range * (1.65 if blue else 1.0)
	if pull:
		_pull_at = p.lab.now+0.35
	Vfx.flame_cone(w.origin,w.direction,BLUE if blue else FIRE,reach,w.spread)
	p._damage_props_in_wedge(w.direction,reach,w.spread,amount,w.fx_style)
	if aura:
		Vfx.ring(w.origin,FIRE,96,0.14)
	if a.has("lab:ft_embers") and w.seq % 4 == 0:
		zone(w.origin + w.direction*reach,56,w.damage,FLAME)
	if overload:
		Vfx.flame_cone(w.origin,w.direction,GOLD,150,0.75)
		p.lab.notify_hit("임계 과부하")
	var any := false
	for e in near(w.origin,maxf(reach,150.0)):
		var offset: Vector2 = e.global_position - w.origin
		var angle := absf(w.direction.angle_to(offset))
		if offset.length() <= reach and angle <= w.spread:
			direct(e,w,amount,false)
			any = true
			if valid(e):
				_heat(e,w,pull,blue)
		elif aura and offset.length() <= 96:
			extra(e,w.damage*0.70,FLAME)
			if valid(e):
				_heat(e,w,false,false,true)
		if overload and angle <= 0.75 and offset.length() <= 150:
			settle(e,FLAME)
			extra(e,w.damage*5.0,FLAME)
	if any:
		p._try_consume_er_at(w.origin+w.direction*reach*0.65)
	p.synergy.finish_shot(w.get("link_shot",{}))


func _heat(e, w: Dictionary, pull: bool, blue: bool, aura_only := false) -> void:
	var s := state(e)
	var a: Dictionary = w.traits
	var now: float = p.lab.now
	if pull:
		var mid := Geometry2D.get_closest_point_to_segment(e.global_position,w.origin,w.origin+w.direction*w.range)
		var delta: Vector2 = mid-e.global_position
		push(e,delta.limit_length(28))
	if not aura_only and a.has("lab:ft_blast") and w.seq % 4 == 0 and now >= s.blast:
		s.blast = now + 1.0
		push(e,w.direction*40)
		s.fracture = now+2.5
	var window := 3.0 if Loadout.trial == "last" else 0.8
	if now-s.last > window:
		s.heat = 0
	s.last = now
	if s.ticks == 0:
		if s.ignition == 0 or now-s.started > window:
			s.started = now
			s.ignition = 0
		var hot: bool = a.has("lab:ft_sun") and (p.hp <= p.max_hp*0.5 or p.ammo_left <= w.ammo*0.25)
		s.ignition += w.heat
		if s.ignition >= (2 if hot else 3):
			ignite(e,w.damage,FLAME)
			if a.has("lab:ft_melt") and e.rank == "normal":
				s.melt = now + 3.0
				s.melt_damage = w.damage*1.5
			if a.has("lab:ft_vacuum") and e.rank == "boss":
				s.weak = now+2.0
		return
	if aura_only:
		return
	if blue:
		ignite(e,w.damage,FLAME)
	s.heat += 1
	if s.heat < 6 or now < s.pulse:
		return
	s.heat = 0
	s.bursts += 1
	s.pulse = now + 0.6
	blast(e.global_position,48,w.damage,FLAME,false,w.get_or_add("heat_hits",{}))
	p.lab.notify_hit("열 폭발")
	if a.has("lab:ft_sun"):
		p.lab.burst_speed_until = now + 2.0
	if s.bursts%2 == 0 and valid(e):
		if a.has("lab:ft_chain") and e.rank == "boss":
			chain(e.global_position,w.damage)
		elif a.has("lab:ft_melt"):
			s.melt = now + 3.0
			s.melt_damage = w.damage*2.5
