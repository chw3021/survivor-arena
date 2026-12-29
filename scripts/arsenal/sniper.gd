extends RefCounted

const ID := "sniper"
const CYAN := Color("8ff9ff")
var p
var _walk := 0.0
var _stand_ready := false
var _walk_ready := false
var _sun_ready := true
var _faster_reload := false
var _last_ray := {}
var _watch := {}
var _watch_at := 0.0


func _init(player) -> void:
	p = player


func movement(delta: float, moving: bool, dash: bool) -> void:
	if dash:
		_walk = 0
	elif moving:
		_walk += delta
		_stand_ready = false
		if _walk >= 1:
			_walk_ready = true
	else:
		if _walk >= 0.4:
			_stand_ready = true
		_walk = 0.0
		_walk_ready = false


func configure(w: Dictionary, a: Dictionary, moving: bool) -> void:
	w.aim_time = 0.28 if moving else 0.48
	w.pierce = 1 if moving else 4
	w.bullet_radius = 7.0
	w.damage *= 1.08
	if moving:
		w.damage *= 0.65
	if a.has("lab:sn_antimater"):
		w.aim_time *= 1.30
		w.reload *= 1.15
		w.damage *= 1.5
	elif a.has("lab:sn_semi"):
		w.ammo = 4
		w.aim_time *= 0.60
		w.damage *= 0.58
		w.cooldown = 0.22
	elif a.has("lab:sn_ghost"):
		w.damage *= 0.90
	if a.has("lab:sn_steady"):
		if moving and _walk_ready:
			w.aim_time *= 0.8
		elif not moving and _stand_ready:
			w.aim_time *= 0.7
	if a.has("lab:sn_ap"):
		w.pierce += 2
		if a.has("lab:sn_pierce_all"):
			w.bullet_radius += 10
	w.first_light = a.has("lab:sn_sun") and _sun_ready and (Loadout.trial != "last" or (p._trait_shots+1)%3 == 0)
	if w.first_light:
		w.bullet_radius += 7.5
	if a.has("lab:sn_pierce_all"):
		w.pierce = 1000000
	w.line_width = 12.0 + w.bullet_radius


func aim(w: Dictionary, a: Dictionary, dir: Vector2, delta: float) -> void:
	if not p.has_aug("lab:sn_antimater") and not p.has_aug("lab:sn_spotter"):
		return
	var hits = p.lab.hits
	var targets: Array = hits.along(p.global_position,dir,w.range,w.line_width)
	if p.has_aug("lab:sn_spotter") and not targets.is_empty() and (a.elapsed >= 0.15 or a.ratio >= 0.99999) and not a.has("spotted"):
		var e = targets[0]
		var mark: Dictionary = hits.state(e)
		if mark.get("spot_at",0.0) <= p.lab.now:
			e.apply_slow(0.6,0.7)
			mark.weak = p.lab.now+2
			mark.spot_at = p.lab.now+3.0
			a.spotted = true
	if not p.has_aug("lab:sn_antimater") or a.accelerated:
		return
	var tracking := {}
	for e in targets:
		if hits.states.has(e) and hits.states[e].fracture > p.lab.now:
			tracking[e] = a.get("tracking",{}).get(e,0.0)+delta
			if tracking[e] >= 0.14999:
				a.ratio += (1.0-a.ratio)*0.5
				a.accelerated = true
				p.lab.notify_hit("조준 가속")
				break
	a.tracking = tracking


func fire(w: Dictionary) -> void:
	_last_ray = {"start":w.origin,"dir":w.direction,"reach":w.range,"width":w.line_width,"damage":w.damage}
	_walk_ready = false
	_stand_ready = false
	_walk = 0.0
	_sun_ready = false
	w.contacts = 0
	w.waves = []
	if not w.traits.has("lab:sn_rail"):
		p._spawn_bullet(w.direction,w,w.damage)
		return
	var hits = p.lab.hits
	var end: Vector2 = w.origin+w.direction*w.range
	Vfx.sky_beam(w.origin,end,CYAN,0.19)
	p.lab.grenades.intercept(w.origin,end,w)
	p._damage_props_in_wedge(w.direction,w.range,0.04,w.damage,w.fx_style)
	for e in hits.along(w.origin,w.direction,w.range,w.line_width+24.0):
		if not hits.valid(e):
			continue
		var offset: Vector2 = e.global_position-w.origin
		if absf(offset.cross(w.direction)) > w.line_width:
			hits.extra(e,w.damage*0.30,ID)
		elif w.contacts <= w.pierce:
			hit(e,w)
	finished(w)
	p.synergy.finish_shot(w.get("link_shot",{}))


func hit(e, w: Dictionary) -> void:
	var a: Dictionary = w.traits
	var hits = p.lab.hits
	var at: Vector2 = e.global_position
	var far: bool = w.origin.distance_to(at) >= 300
	var first: bool = w.contacts == 0
	var condition: bool = far or hits.state(e).weak > p.lab.now
	var amount: float = w.damage
	# 철갑탄으로 넓어진 가장자리만 스치면 중앙 직격보다 약하다.
	if a.has("lab:sn_ap") and a.has("lab:sn_pierce_all"):
		var core: float = w.line_width-10.0
		var shape := e.get_node_or_null("CollisionShape2D") as CollisionShape2D
		if not a.has("lab:sn_rail") and shape and shape.shape is CircleShape2D:
			core = w.bullet_radius-10.0 + shape.shape.radius
		var offset: Vector2 = at-w.origin
		if absf(offset.cross(w.direction)) > core:
			amount *= 0.55
	if a.has("lab:sn_pierce_all"):
		amount *= 1.0 + minf(0.60,w.contacts*0.15 + (0.30 if first and far else 0.0))
	if a.has("lab:sn_execute") and e.hp <= 0.35*e.max_hp:
		amount *= 1.35 if e.rank == "boss" else 1.8
	var result: Dictionary = hits.direct(e,w,amount,condition or not first)
	w.contacts += 1
	if condition or not first:
		p.lab.notify_hit("사선 정렬")
	if w.first_light and condition and not w.has("rewarded"):
		w.rewarded = true
		var gun = p if p.weapon_id == ID else p.weapon_bags[ID]
		if gun.reload_left > 0:
			_shorten(gun)
		else:
			_faster_reload = true
	if first and a.has("lab:sn_ghost"):
		var target
		for other in hits.near(at,150):
			if other != e and (target == null or other.hp < target.hp):
				target = other
		if target:
			Vfx.sky_beam(at,target.global_position,CYAN,0.16)
			hits.extra(target,w.damage*0.55,ID)
		else:
			hits.extra(e,w.damage*0.30,ID)
	if a.has("lab:sn_ap") and result.fractured:
		hits.fragment(w,at,w.direction,w.damage*0.60,e,w.get_or_add("ap_hits",{}),100.0,true)
	if a.has("lab:sn_shockwave") and w.contacts <= 3:
		w.waves.append({"at":at,"crit":result.critical})


func finished(w: Dictionary) -> void:
	var counts := {}
	for wave in w.waves:
		var power := 0.45 if w.contacts == 1 and wave.crit else 0.32
		p.lab.hits.blast(wave.at,65,w.damage*power,ID,false,counts)


func _shorten(gun) -> void:
	gun.reload_left = maxf(0.001,gun.reload_left-gun.reload_total*0.30)
	gun.reload_total *= 0.70


func reload(empty: bool) -> void:
	_sun_ready = empty or not p.has_aug("lab:sn_semi")
	if _faster_reload:
		_shorten(p)
		_faster_reload = false
	if p.has_aug("lab:sn_overwatch") and not _last_ray.is_empty() and p.lab.now >= _watch_at:
		_watch = _last_ray.duplicate()
		_watch.until = p.lab.now+1
		_watch_at = p.lab.now+2.5


func tick() -> void:
	if _watch.is_empty():
		return
	if p.lab.now >= _watch.until:
		_watch.clear()
		return
	var targets: Array = p.lab.hits.along(_watch.start,_watch.dir,_watch.reach,_watch.width)
	if not targets.is_empty():
		Vfx.sky_beam(_watch.start,targets[0].global_position,CYAN,0.12)
		p.lab.hits.extra(targets[0],_watch.damage*0.65,ID)
		_watch.clear()


func draw_watch(layer: Node2D) -> void:
	if not _watch.is_empty():
		var from := layer.to_local(_watch.start)
		layer.draw_dashed_line(from,from+_watch.dir*_watch.reach,Color(CYAN,0.72),2.5,9)


func draw_aim(layer: Node2D, w: Dictionary, dir: Vector2) -> void:
	var left: float = (1.0-p.sniper_charge)*w.aim_time
	var width := dir.orthogonal()*(3.0+14.0*clampf(left/0.1,0.0,1.0))
	var tip: Vector2 = dir*w.range
	for side in [-1,1]:
		layer.draw_line(dir*19+side*width,tip+side*width,Color(CYAN,0.52),1.5)
	var targets: Array = p.lab.hits.along(p.global_position,dir,w.range,w.line_width)
	for i in mini(targets.size(),w.pierce+1):
		var at := layer.to_local(targets[i].global_position)
		layer.draw_line(at-dir.orthogonal()*8,at+dir.orthogonal()*8,Color("ffdf74"),3)
