extends RefCounted
## 유탄은 전투 시계로만 진행한다. 발사 당시의 무기와 조준점을 착탄까지 보관한다.
const ID := "grenade_launcher"
const AMBER := Color("ffb556")
const CYAN := Color("64f6ff")
var p
var live: Array[Dictionary] = []
var echoes: Array[Dictionary] = []
var _recent: Array[Vector2] = []
var _belt_until := -1.0
var _belt_at := 0.0
var _centers := 0


func _init(player) -> void:
	p = player


func uses_cursor() -> bool:
	return p.has_aug("lab:gl_delay") or (not p.lab.moving and not p.has_aug("lab:gl_impact"))


func destination(dir: Vector2, reach: float) -> Vector2:
	var origin: Vector2 = p.global_position
	var end := origin+dir*reach
	if uses_cursor():
		if p._touch_controls() != null or p.stick_aim() != Vector2.ZERO:
			var first = _contact(origin,end,28.0)
			if first:
				end = first.global_position
		else:
			var delta: Vector2 = p.get_global_mouse_position()-origin
			end = origin + (delta.limit_length(reach) if delta.length_squared() > 36 else dir * 72)
	return p._clamp_point_to_room(end, 16.0)


func _contact(from: Vector2, to: Vector2, radius: float):
	var best
	var distance := INF
	for e in p.lab.hits.enemies():
		if not p.lab.hits.valid(e):
			continue
		var pos: Vector2 = e.global_position
		var point := Geometry2D.get_closest_point_to_segment(pos,from,to)
		if pos.distance_squared_to(point) > radius*radius:
			continue
		var d := from.distance_squared_to(pos)
		if d < distance:
			distance = d
			best = e
	return best


func fire(w: Dictionary) -> void:
	var point := destination(w.direction,w.range)
	var visual := Vfx.projectile_visual(w.fx_style,"grenade")
	p.get_parent().add_child(visual)
	visual.global_position = w.origin
	visual.rotation = w.direction.angle()
	Vfx.attach_trail(visual,AMBER,10,9)
	live.append({"w":w,"node":visual,"pos":w.origin,"end":point,"state":"travel",
		"due":0.0,"contact":null,"chain":false})
	if w.traits.has("lab:gl_belt"):
		_belt_until = p.lab.now+1.0


func _refund() -> void:
	if p.lab.now >= _belt_at and p.lab.replenish(ID,1):
		_belt_until = -1.0
		_belt_at = p.lab.now+1.5
		_centers = 0
		p.lab.notify_hit("예비 탄띠")


func other_hit(source: String) -> void:
	if source != ID and p.lab.now <= _belt_until:
		_refund()


func intercept(from: Vector2, to: Vector2, w: Dictionary) -> bool:
	if live.is_empty() or w.has("triggered"):
		return false
	var tolerance := 28.0 if p._touch_controls() != null or p.stick_aim() != Vector2.ZERO else 16.0
	for g in live:
		if g.state != "fuse":
			continue
		var point := Geometry2D.get_closest_point_to_segment(g.pos,from,to)
		if point.distance_to(g.pos) <= tolerance:
			w.triggered = true
			other_hit(w.id)
			p.lab.last_hit[w.id] = p.lab.now
			if w.has("link_shot"):
				p.synergy.landed(w.link_shot)
			_burst(g,true,w.direction)
			return true
	return false


func tick(delta: float) -> void:
	if live.is_empty() and echoes.is_empty():
		return
	for g in live.duplicate():
		match g.state:
			"travel":
				_fly(g,delta)
			"gravity":
				for e in p.lab.hits.near(g.pos,88):
					var d: Vector2 = g.pos - e.global_position
					p.lab.hits.push(e,d.limit_length(28*delta/0.35))
				if p.lab.now >= g.due:
					_burst(g)
			"fuse":
				if p.lab.now >= g.due:
					_burst(g)
	for i in range(echoes.size()-1,-1,-1):
		var event := echoes[i]
		if p.lab.now >= event.due:
			echoes.remove_at(i)
			p.lab.hits.blast(event.pos,event.radius,event.amount,ID,false,event.counts)


func _fly(g: Dictionary, delta: float) -> void:
	var w: Dictionary = g.w
	var from: Vector2 = g.pos
	g.pos = from.move_toward(g.end,w.speed*delta)
	g.node.global_position = g.pos
	g.node.rotation += delta*8
	# 같은 총으로 직접 기폭해도 후속 유탄은 조준 지점에 설치된다.
	intercept(from,g.pos,w)
	var contact: bool = w.traits.has("lab:gl_impact")
	if contact or (w.moving and not w.traits.has("lab:gl_delay")):
		g.contact = _contact(from,g.pos,20)
		if g.contact:
			g.pos = g.contact.global_position
			g.node.global_position = g.pos
	if not g.contact and g.pos != g.end and not p._prop_blocks(g.pos,6):
		return
	if w.traits.has("lab:gl_delay"):
		var waiting := live.filter(_waiting)
		if waiting.size() >= 3:
			_burst(waiting[0])
		g.state = "fuse"
		g.due = p.lab.now+1.2
	elif w.traits.has("lab:gl_gravity"):
		g.state = "gravity"
		g.due = p.lab.now+0.35
	else:
		_burst(g)


func _waiting(g: Dictionary) -> bool:
	return g.state == "fuse"


func _retire(g: Dictionary) -> void:
	g.state = "spent"
	g.node.queue_free()
	live.erase(g)
	p.synergy.finish_shot(g.w.get("link_shot",{}))


func _burst(g: Dictionary, manual := false, dir := Vector2.ZERO) -> void:
	var w: Dictionary = g.w
	var a: Dictionary = w.traits
	var at: Vector2 = g.pos
	var radius: float = w.aoe*(1.25 if manual else 1.0)
	var hot := false
	var repeat := false
	var killed := false
	var centered := false
	var hits = p.lab.hits
	Vfx.explosion(at,AMBER,radius)
	Sfx.play("explosion",1.05,-4.0,60)
	for e in hits.near(at,radius):
		var center: bool = at.distance_to(e.global_position) <= radius*w.center_ratio or (a.has("lab:gl_impact") and g.contact == e)
		var hit: Dictionary = hits.direct(e,w,w.damage,center,true)
		centered = centered or center
		hot = hot or (center and hit.burned)
		killed = killed or hit.killed
		repeat = repeat or (center and e.rank == "boss")
		if a.has("lab:gl_thermobaric") and hits.valid(e):
			if center:
				hits.state(e).fracture = p.lab.now+2.5
			else:
				hits.push(e,at.direction_to(e.global_position)*55)
				e.apply_slow(0.6,0.7)
	for prop in p.get_tree().get_nodes_in_group("world_props"):
		if is_instance_valid(prop) and at.distance_to(p._prop_anchor(prop)) <= radius + 16.0:
			p._deal_weapon_hit(prop,w.damage,w.fx_style,false,0.0,{"no_proc":true,"id":ID})
	p._try_consume_er_at(at)
	_retire(g)
	if centered:
		p.lab.notify_hit("폭심 적중")
		if a.has("lab:gl_belt") and p.weapons_picked_count == 1:
			_centers += 1
			if _centers >= 2:
				_refund()
	if manual:
		for i in 4:
			hits.fragment(w,at,dir.rotated(i*PI/2),w.damage*0.15)
		p.lab.notify_hit("직접 기폭")
	if a.has("lab:gl_napalm"):
		hits.zone(at,radius*0.68,w.damage,ID)
	if hot and a.has("lab:gl_sun"):
		hits.blast(at,radius*1.15,w.damage*0.4,ID)
	var counts := {}
	if a.has("lab:gl_path"):
		for i in 3:
			_echo(at.lerp(w.origin,(i+1)*0.25),radius*0.56,w.damage*0.35,(i+1)*0.12,counts)
	elif a.has("lab:gl_spread"):
		for i in 4:
			var ray: Vector2 = dir.rotated((i-1.5)*0.3) if manual else w.direction.rotated(PI*i/2)
			_echo(at+ray*radius*0.80,radius*0.55,w.damage*0.35,0.11,counts)
	elif a.has("lab:gl_barrage"):
		if w.seq % 3 == 0 and _recent.size() == 2:
			for i in 3:
				_echo(_recent[0].lerp(_recent[1],0.5*i),radius*0.72,w.damage*0.5,(i+1)*0.12,counts)
		_recent.append(at)
		if _recent.size()>2:
			_recent.pop_front()
	elif a.has("lab:gl_chain") and (killed or repeat) and not g.chain:
		if killed:
			p.lab.kill_procs += 1
		_echo(at,radius,w.damage*0.65,0.16,counts)
		var remaining := 2
		for next in live:
			if next.state == "fuse" and not next.chain and at.distance_to(next.pos) <= 120:
				next.chain = true
				next.due = minf(next.due,p.lab.now+(3-remaining)*0.12)
				remaining -= 1
				if remaining == 0:
					break


func _echo(at: Vector2, radius: float, amount: float, delay: float, counts: Dictionary) -> void:
	echoes.append({"pos":at,"radius":radius,"amount":amount,"due":p.lab.now+delay,"counts":counts})


func draw_marks(layer: Node2D) -> void:
	for g in live:
		if g.state not in ["fuse","gravity"]:
			continue
		var at := layer.to_local(g.pos)
		var radius: float = g.w.aoe
		var color := CYAN if g.state == "gravity" else AMBER
		layer.draw_circle(at,radius,Color(color,0.1))
		layer.draw_arc(at,radius,0,TAU,36,Color(color,0.60),1.5)
		layer.draw_circle(at,radius*g.w.center_ratio,Color(color,0.20))
		var life := 0.35 if g.state == "gravity" else 1.2
		layer.draw_arc(at,15,-PI/2,TAU*(g.due-p.lab.now)/life-PI/2,24,Color.WHITE,2.5)
	for e in echoes:
		layer.draw_circle(layer.to_local(e.pos),e.radius,Color(AMBER,0.25))
