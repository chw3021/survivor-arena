extends RefCounted
## 직격은 탄두 하나당 한 대상만 처리한다. 주변 폭발과 후속 전격은 표식을 소모하지 않는다.
const ID := "emp_launcher"
const ARC := Color("6de4ff")
const STORM := Color("b49cff")
const HIT_RADIUS := 20.0
var p
var live: Array[Dictionary] = []
var pulses: Array[Dictionary] = []
var _direct_hits := 0
var _recover_at := 0.0
var _battery_ready := false


func _init(player) -> void:
	p = player


static func configure(w: Dictionary, a: Dictionary, moving: bool) -> void:
	if moving:
		w.cooldown = 0.72
		w.damage *= 0.8
		w.aoe = 64.0
		w.speed *= 1.2
	if a.has("lab:emp_chain"):
		w.damage *= 0.85
	elif a.has("lab:emp_delay"):
		w.speed *= 0.7
		w.aoe *= 1.20
	elif a.has("lab:emp_focus"):
		w.aoe *= 0.80
	if a.has("lab:emp_coil"):
		w.aoe *= 1.25
	elif a.has("lab:emp_battery") and Loadout.trial != "last":
		w.ammo += 2
	elif a.has("lab:emp_accel"):
		w.speed *= 1.45


func _correct(w: Dictionary) -> Vector2:
	var origin: Vector2 = w.origin
	var aim: Vector2 = w.direction
	var end: Vector2 = origin+aim*w.range
	if not w.traits.has("lab:emp_accel") or p.lab.grenades._contact(origin,end,HIT_RADIUS):
		return aim
	# 기폭할 유탄을 직접 겨냥한 경우 자기 가속이 사선을 빼앗지 않는다.
	for g in p.lab.grenades.live:
		if g.state == "fuse" and Geometry2D.get_closest_point_to_segment(g.pos,origin,end).distance_to(g.pos) <= 28:
			return aim
	var closest := deg_to_rad(15.0)
	for e in p.lab.hits.near(origin,w.range):
		var state: Dictionary = p.lab.hits.states.get(e,{})
		if maxf(state.get("weak",0.0),state.get("shock",0.0)) <= p.lab.now:
			continue
		var offset := aim.angle_to(origin.direction_to(e.global_position))
		if absf(offset) <= absf(closest):
			closest = offset
			w.direction = aim.rotated(offset)
	return w.direction


func fire(w: Dictionary) -> void:
	w.direction = _correct(w)
	if w.traits.has("lab:emp_battery") and _battery_ready:
		p.attack_cooldown_left *= 0.7
		_battery_ready = false
	w.interval = p.attack_cooldown_left
	w.overcharge = w.traits.has("lab:emp_overcharge") and w.final and w.spent >= 3
	if w.overcharge:
		w.damage *= 2.0
		p.lab._spent[ID] = 0
		p.lab.notify_hit("과충전")
	var orb := Vfx.projectile_visual(w.fx_style,"orb")
	p.get_parent().add_child(orb)
	orb.global_position = w.origin
	if w.overcharge:
		orb.scale = Vector2.ONE*1.4
	Vfx.muzzle_flash(w.origin+w.direction*22,w.direction,ARC)
	Vfx.attach_trail(orb,ARC,14,14)
	live.append({"w":w,"node":orb,"pos":w.origin,"end":w.origin+w.direction*w.range,
		"state":"travel","due":0.0,"contact":null,"direct":false})


func tick(delta: float) -> void:
	if live.is_empty() and pulses.is_empty():
		return
	var now: float = p.lab.now
	for r in live.duplicate():
		match r.state:
			"travel":
				_fly(r,delta)
			"attached":
				if p.lab.hits.valid(r.contact):
					r.pos = r.contact.global_position
					r.node.global_position = r.pos
					if now < r.due:
						continue
				else:
					# 부착 이력은 남기되 사라진 대상에 직격이나 표식을 다시 적용하지 않는다.
					r.contact = null
				_burst(r)
			"mine":
				if now >= r.due:
					_retire(r)
				elif not p.lab.hits.near(r.pos,HIT_RADIUS).is_empty():
					_burst(r)
	for i in range(pulses.size()-1,-1,-1):
		var event := pulses[i]
		if now+0.00001 < event.due:
			continue
		if event.storm:
			_storm(event,i)
		else:
			p.lab.hits.blast(event.pos,event.radius,event.damage,ID)
		event.ticks -= 1
		event.due += 0.3
		if event.ticks == 0:
			pulses.remove_at(i)


func _fly(r: Dictionary, delta: float) -> void:
	var w: Dictionary = r.w
	var from: Vector2 = r.pos
	r.pos = from.move_toward(r.end,w.speed*delta)
	r.node.global_position = r.pos
	if p.lab.grenades.intercept(from,r.pos,w):
		_retire(r)
		return
	r.contact = p.lab.grenades._contact(from,r.pos,HIT_RADIUS)
	if r.contact:
		r.direct = true
		r.pos = r.contact.global_position
		r.node.global_position = r.pos
		if w.traits.has("lab:emp_delay"):
			r.state = "attached"
			r.due = p.lab.now+0.45
			return
	elif r.pos != r.end and not p._prop_blocks(r.pos,10):
		return
	elif w.traits.has("lab:emp_mine"):
		var waiting := live.filter(func(item): return item.state == "mine")
		if waiting.size() >= 3:
			_retire(waiting[0])
		r.state = "mine"
		r.due = p.lab.now+2.0
		return
	_burst(r)


func _retire(r: Dictionary) -> void:
	r.state = "spent"
	r.node.queue_free()
	live.erase(r)
	p.synergy.finish_shot(r.w.get("link_shot",{}))


func _battery(w: Dictionary) -> void:
	var current: bool = p.weapon_id == ID
	var gun = p if current else p.weapon_bags[ID]
	if Loadout.trial == "last":
		if gun.reload_left > 0:
			gun.reload_left = maxf(0.00001,gun.reload_left - gun.reload_total*0.25)
		return
	var left: float = gun.attack_cooldown_left if current else gun.cooldown
	if gun.reload_left > 0 or left <= 0:
		_battery_ready = true
	elif current:
		p.attack_cooldown_left = maxf(0.0,left-w.interval*0.3)
	else:
		gun.cooldown = maxf(0.0,left-w.interval*0.3)


func _recover(killed: bool) -> void:
	if p.lab.now < _recover_at:
		return
	var gun = p if p.weapon_id == ID else p.weapon_bags[ID]
	if gun.reload_left > 0:
		# 0으로 만들면 재장전 완료 처리를 건너뛰므로 다음 tick에서 완료한다.
		gun.reload_left = maxf(0.00001,gun.reload_left-0.5)
	elif not p.lab.replenish(ID,1):
		return
	if killed:
		p.lab.kill_procs += 1
	_recover_at = p.lab.now+1.3
	p.lab.notify_hit("탄두 회수")


func _direct(r: Dictionary, amount: float) -> Dictionary:
	var w: Dictionary = r.w
	var e = r.contact
	var hits = p.lab.hits
	var focus: bool = w.traits.has("lab:emp_focus")
	var fractured: bool = hits.state(e).fracture > p.lab.now
	var boosted: bool = focus or w.traits.has("lab:emp_delay")
	var impact: Dictionary = hits.direct(e,w,amount*(1.25 if boosted else 1.0),fractured)
	if impact.fractured:
		Vfx.burst(r.pos,Color.WHITE,7,70.0,0.15)
		if focus:
			hits.fragment(w,r.pos,w.direction,w.damage*0.35,e,{},100.0,true)
		if w.traits.has("lab:emp_battery"):
			_battery(w)
	elif hits.valid(e):
		hits.state(e).fracture = p.lab.now+2.5
	return impact


func _control(e, w: Dictionary, direct: bool, blackout: bool, outer := false) -> void:
	var now: float = p.lab.now
	var s: Dictionary = p.lab.hits.state(e)
	var pulse: bool = not outer and w.traits.has("lab:emp_pulse") and now >= s.get("emp_pulse",0.0)
	var duration := 0.2 if direct and not w.moving else 0.0
	if pulse:
		s.emp_pulse = now+1.5
		duration = 0.55
	if blackout:
		duration = 0.8
		if e.rank == "boss":
			s.fracture = now+2.5
	if duration <= 0.0:
		return
	var stunned: bool = p.lab.hits.stun(e,duration)
	if pulse and not stunned and now >= s.get("emp_immune",0.0):
		s.weak = now+2.0
		s.emp_immune = now+3.0


func _burst(r: Dictionary) -> void:
	var w: Dictionary = r.w
	var a: Dictionary = w.traits
	var at: Vector2 = r.pos
	var radius: float = w.aoe
	var hits = p.lab.hits
	var targets: Array = hits.near(at,radius)
	var mine: bool = r.direct and a.has("lab:emp_mine")
	var amount: float = w.damage*(0.7 if mine else 1.0)
	var killed := false
	var fractured := false
	var blackout := false
	Vfx.explosion(at,ARC,radius)
	Sfx.play("explosion",1.25,-5.0,60)
	if r.direct:
		if hits.valid(r.contact):
			var impact := _direct(r,amount)
			killed = impact.killed
			fractured = impact.fractured
		if a.has("lab:emp_blackout"):
			_direct_hits += 1
			blackout = _direct_hits%3 == 0
	var charged := 0
	for e in targets:
		if not hits.valid(e):
			continue
		if e != r.contact:
			hits.extra(e,amount,ID)
			if not hits.valid(e):
				killed = true
				continue
		_control(e,w,r.direct,blackout)
		if a.has("lab:emp_coil") and charged < 4:
			if at.distance_to(e.global_position) >= radius*0.5 or (targets.size()==1 and e==r.contact):
				hits.shock(e,w)
				charged += 1
	for prop in p.get_tree().get_nodes_in_group("world_props"):
		if is_instance_valid(prop) and at.distance_to(p._prop_anchor(prop)) <= radius+16.0:
			p._deal_weapon_hit(prop,amount,w.fx_style,true,0.0,{"no_proc":true,"id":ID})
	p._try_consume_er_at(at)
	_retire(r)
	if a.has("lab:emp_chain"):
		_chain(r)
	if mine:
		_pulse(w,at,0.75,0.55)
	if blackout:
		Vfx.ring(at,STORM,radius*1.45,0.32)
		for e in hits.near(at,radius*1.45):
			hits.extra(e,w.damage*0.65,ID)
			if hits.valid(e) and not targets.has(e):
				_control(e,w,false,true,true)
		p.lab.notify_hit("블랙아웃")
	elif a.has("lab:emp_recover") and (killed or fractured):
		_recover(killed)
	elif a.has("lab:emp_storm"):
		_pulse(w,at,0.3,0.25,true)
	elif w.overcharge and r.direct:
		_pulse(w,at,0.35,0.6)


func _chain(r: Dictionary) -> void:
	var hits = p.lab.hits
	var left := 3
	for e in hits.near(r.pos,120):
		if e == r.contact:
			continue
		Vfx.lightning(r.pos,e.global_position,ARC)
		hits.extra(e,r.w.damage*0.4,ID)
		left -= 1
		if left == 0:
			break
	if left == 3 and hits.valid(r.contact):
		hits.extra(r.contact,r.w.damage*0.25,ID)


func _pulse(w: Dictionary, at: Vector2, delay: float, scale: float, storm := false) -> void:
	pulses.append({"w":w,"pos":at,"radius":w.aoe*(0.85 if storm else 1.0),"damage":w.damage*scale,"due":p.lab.now+delay,
		"ticks":3 if storm else 1,"storm":storm})


func _storm(event: Dictionary, index: int) -> void:
	var hits = p.lab.hits
	Vfx.ring(event.pos,STORM,event.radius,0.23)
	for e in hits.near(event.pos,event.radius):
		var newer := false
		for i in range(index+1,pulses.size()):
			if pulses[i].storm and pulses[i].pos.distance_to(e.global_position) <= pulses[i].radius:
				newer = true
				break
		if newer:
			continue
		Vfx.lightning(event.pos,e.global_position,STORM)
		hits.extra(e,event.damage,ID)
		if not hits.valid(e):
			continue
		if event.ticks == 3:
			hits.shock(e,event.w)
		elif event.ticks == 1:
			hits.push(e,e.global_position.direction_to(event.pos)*20.0)


func draw_marks(layer: Node2D) -> void:
	for r in live:
		if r.state == "travel":
			continue
		var at := layer.to_local(r.pos)
		var life := 0.45 if r.state == "attached" else 2.0
		var radius: float = r.w.aoe if r.state == "attached" else HIT_RADIUS
		layer.draw_circle(at,radius,Color(ARC,0.10))
		layer.draw_arc(at,radius,0,TAU,32,Color(ARC,0.75),1.5)
		layer.draw_arc(at,14,-PI/2,TAU*(r.due-p.lab.now)/life-PI/2,24,Color.WHITE,2)
	for event in pulses:
		var tint := STORM if event.storm else ARC
		layer.draw_circle(layer.to_local(event.pos),event.radius,Color(tint,0.13))
