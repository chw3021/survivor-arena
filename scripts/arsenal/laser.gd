extends RefCounted

const ID := "taser"
const BLUE := Color("65f1ff")
var p
var _boost := false
var _light_hits := 0
var _move_shots := 0
var _pull_at := 0.0
var _guide_at := 0.0
var _prism_at := 0.0
var _split_at := 0.0
var _lines: Array[Dictionary] = []


func _init(player) -> void:
	p = player


func configure(w: Dictionary, a: Dictionary, moving: bool) -> void:
	w.aim_time = 0.0 if moving else 0.50
	w.cooldown = 0.32 if moving else 0.25
	w.charged = not moving
	w.line_width = 13.0 if moving else 24.0
	if moving:
		w.range = 200.0
	if a.has("lab:lz_repeater"):
		var period := 3 if a.has("lab:lz_sun") else 4
		w.charged = (p._trait_shots+1)%period == 0
		w.aim_time = 0.0
		w.cooldown = 0.18
		if w.charged:
			if moving:
				w.damage *= 0.80
			w.line_width = 17.0 if moving else 24.0
			w.range = 260.0
			if a.has("lab:lz_sun"):
				w.damage *= 0.90
		else:
			w.damage *= 0.256 if moving else 0.32
		return
	if a.has("lab:lz_high"):
		if moving:
			w.cooldown = 0.46
			w.damage *= 0.72
		else:
			w.aim_time = 0.55 if _boost else 0.80
			w.damage *= 1.65
	elif moving:
		w.damage *= 0.46
	if a.has("lab:lz_focus"):
		w.line_width *= 0.70
		w.range *= 1.30
		w.damage *= 1.25
	elif a.has("lab:lz_push"):
		w.line_width *= 1.40
		w.damage *= 0.97
	if a.has("lab:lz_sun"):
		w.aim_time *= 0.75
		if moving:
			w.cooldown *= 0.85
		else:
			w.damage *= 0.90


func discharge(e, at: Vector2, w: Dictionary, split: bool) -> void:
	var charged: bool = w.id == ID
	var count := 2 if charged else 1
	var power := 0.60 if charged else 0.45
	var solo := 0.45 if charged else 0.30
	if (split or w.traits.has("lab:lz_split")) and p.lab.now >= _split_at:
		count = 3
		power = 0.40
		solo = 0.55
		_split_at = p.lab.now+0.6
	var used: Dictionary = w.get_or_add("arcs",{})
	var skip := {e.get_instance_id():true}
	var alone := true
	for i in count:
		var target = p.lab.hits.nearest(at,130,skip)
		if not target:
			break
		alone = false
		skip[target.get_instance_id()] = true
		if used.has(target):
			continue
		used[target] = true
		Vfx.sky_beam(at,target.global_position,BLUE,0.14)
		p.lab.hits.extra(target,w.damage*power,w.id)
	if alone and not used.has(e):
		used[e] = true
		Vfx.ring(at,BLUE,29,0.18)
		p.lab.hits.extra(e,w.damage*solo,w.id)
	p.lab.notify_hit("공명 방전" if charged else "감전 소모")


func fire(w: Dictionary) -> void:
	var now: float = p.lab.now
	var hits = p.lab.hits
	var a: Dictionary = w.traits
	var end: Vector2 = w.origin+w.direction*w.range
	if a.has("lab:lz_gravity") and now >= _pull_at:
		_pull_at = now+0.6
		for e in hits.along(w.origin,w.direction,w.range,55):
			if e.rank == "normal":
				var point := Geometry2D.get_closest_point_to_segment(e.global_position,w.origin,end)
				var delta: Vector2 = point-e.global_position
				hits.push(e,delta.limit_length(30))
	var targets: Array = hits.along(w.origin,w.direction,w.range,w.line_width)
	Vfx.sky_beam(w.origin,end,BLUE,0.15 if w.charged else 0.08)
	if w.charged:
		_boost = false
		Vfx.sky_beam(w.origin,end,Color.WHITE,0.09)
	elif not a.has("lab:lz_repeater"):
		_move_shots += 1
		if a.has("lab:lz_high") and not targets.is_empty():
			_light_hits += 1
			if _light_hits % 2 == 0:
				_boost = true
	p.lab.grenades.intercept(w.origin,end,w)
	p._damage_props_in_wedge(w.direction,w.range,0.045,w.damage,w.fx_style)
	var excluded := {}
	var first
	var point: Vector2 = end
	for e in targets:
		if not hits.valid(e):
			continue
		if first == null:
			first = e
		excluded[e.get_instance_id()] = true
		point = e.global_position
		var result: Dictionary = hits.direct(e,w,w.damage,false)
		if hits.valid(e):
			_impact(e,w,result,targets.size()==1)
	if first != null:
		p._try_consume_er_at(point)
		if a.has("lab:lz_homing") and now >= _guide_at:
			_guide_at = now+0.65
			var other = hits.nearest(first.global_position,150,excluded)
			if other:
				Vfx.sky_beam(first.global_position,other.global_position,BLUE,0.16)
				hits.extra(other,w.damage*0.45,ID)
				hits.shock(other,w)
			else:
				hits.extra(first,w.damage*0.25,ID)
	if w.charged or (not a.has("lab:lz_repeater") and _move_shots%3 == 0):
		_prism(w,point)
	p.synergy.finish_shot(w.get("link_shot",{}))


func _impact(e, w: Dictionary, result: Dictionary, single: bool) -> void:
	var hits = p.lab.hits
	var now: float = p.lab.now
	var s: Dictionary = hits.state(e)
	var a: Dictionary = w.traits
	var duration := 3.5 if single and a.has("lab:lz_focus") else 2.5
	if a.has("lab:lz_push") and now >= s.get("push_at",0.0):
		s.push_at = now+0.6
		if e.rank == "boss" or e.is_in_group("shrine_guard"):
			duration += 0.5
		else:
			hits.push(e,w.direction*(50.0 if w.charged else 20.0))
	if w.charged:
		hits.stun(e,0.25)
		s.light_hits = 0
		if not result.discharged and s.shock <= now:
			hits.shock(e,w,duration)
	else:
		s.light_hits = int(s.get("light_hits",0))+1
		if s.light_hits%2 == 0:
			hits.shock(e,w,duration)
	if a.has("lab:lz_mark"):
		s.resonance = int(s.get("resonance",0))+1
		if s.resonance >= 2 and now >= s.get("resonate_at",0.0):
			s.resonance = 0
			s.resonate_at = now+0.75
			hits.blast(e.global_position,55,w.damage*0.4,ID,false,w.get_or_add("mark_hits",{}))


func _prism(w: Dictionary, point: Vector2) -> void:
	var a: Dictionary = w.traits
	if a.has("lab:lz_trail") or (a.has("lab:lz_afterimage") and p.lab.now >= _prism_at):
		var trail: bool = a.has("lab:lz_trail")
		if not trail:
			_prism_at = p.lab.now+0.55
		_lines.append({"w":w,"due":p.lab.now+(0.4 if trail else 0.35),"ticks":3 if trail else 1,"fire":trail})
	elif a.has("lab:lz_plasma") and p.lab.now >= _prism_at:
		_prism_at = p.lab.now+0.60
		Vfx.explosion(point,BLUE,85)
		for e in p.lab.hits.near(point,85):
			var s: Dictionary = p.lab.hits.state(e)
			if s.shock > p.lab.now:
				s.fracture = p.lab.now+2.5
			p.lab.hits.extra(e,w.damage*0.8,ID)


func tick() -> void:
	for i in range(_lines.size()-1,-1,-1):
		var line := _lines[i]
		if line.due > p.lab.now+0.00001:
			continue
		var w: Dictionary = line.w
		if not line.fire:
			Vfx.sky_beam(w.origin,w.origin+w.direction*w.range,BLUE,0.12)
		for e in p.lab.hits.along(w.origin,w.direction,w.range,w.line_width):
			if line.fire:
				_burn_tick(i,e)
			else:
				p.lab.hits.extra(e,w.damage*0.55,ID)
		line.ticks -= 1
		line.due += 0.4
		if line.ticks == 0:
			_lines.remove_at(i)


# 새 선이 겹쳐도 이미 예정된 피해를 지우지 않는다. 같은 적은 0.4초에 한 번만 맞는다.
func _burn_tick(index: int, e) -> void:
	var now: float = p.lab.now
	var s: Dictionary = p.lab.hits.state(e)
	var elapsed: float = now-s.get("trail_at",-2.0)
	if elapsed < 0.39999:
		return
	var power: float = _lines[index].w.damage
	for i in range(_lines.size()-1,index,-1):
		var w: Dictionary = _lines[i].w
		var rel: Vector2 = e.global_position-w.origin
		if _lines[i].fire and rel.dot(w.direction) >= 0 and rel.dot(w.direction) <= w.range and absf(rel.cross(w.direction)) <= w.line_width:
			power = w.damage
			break
	s.trail_at = now
	s.trail_hits = 1 if elapsed > 0.8 else int(s.get("trail_hits",0))+1
	p.lab.hits.extra(e,power*0.25,ID)
	if s.trail_hits%3 == 0:
		p.lab.hits.ignite(e,power,ID)


func draw_lines(layer: Node2D) -> void:
	for line in _lines:
		var w: Dictionary = line.w
		var at := layer.to_local(w.origin)
		var end: Vector2 = at+w.direction*w.range
		if line.fire:
			layer.draw_line(at,end,Color("ff581f40"),w.line_width*2)
			layer.draw_line(at,end,Color("ffa137"),3)
		else:
			layer.draw_dashed_line(at,end,Color(BLUE,0.6),2,8)


func draw_aim(layer: Node2D, w: Dictionary, dir: Vector2) -> void:
	var width: Vector2 = dir.orthogonal()*w.line_width
	var end: Vector2 = dir*w.range
	for side in [-1,1]:
		layer.draw_line(dir*20+width*side,end+width*side,Color(BLUE,0.55),2)
	layer.draw_line(Vector2.ZERO,end*p.laser_charge,BLUE,4)
	if not w.charged:
		return
	var links := 0
	for e in p.lab.hits.along(p.global_position,dir,w.range,w.line_width):
		if not p.lab.hits.states.has(e) or p.lab.hits.states[e].shock <= p.lab.now:
			continue
		var other = p.lab.hits.nearest(e.global_position,130,{e.get_instance_id():true})
		if other:
			layer.draw_dashed_line(layer.to_local(e.global_position),layer.to_local(other.global_position),Color(BLUE,0.8),2.0,6.0)
		links += 1
		if links >= 2:
			break
