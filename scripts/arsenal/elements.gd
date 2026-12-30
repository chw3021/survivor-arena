extends RefCounted
## 대상 상태와 지면은 독립적으로 처리한다. 2차 피해는 hit 대신 damage로 끝낸다.
var p
var now := 0.0
var states := {}
var fields := []
var bombs := []
var wire := {}
var traces := []
var _next_field := 0.0
var _serial := 0
var _detonating := false
const COLORS := {
	"oil":Color("a18cd7"),"water":Color("439bdf"),"ice":Color("a6f8ff"),
	"fire":Color("ff743c"),"shock":Color("4feaff"),"poison":Color("adf548"),
	"physical":Color("ffda75"),"light":Color("ff5393"),"bomb":Color("ffad46")
}


func _init(player) -> void:
	p = player
	Game.slain.connect(_on_slain)


func valid(e) -> bool:
	return is_instance_valid(e) and e.hp > 0 and not e.ward and not e.is_queued_for_deletion()


func enemies() -> Array:
	return p.get_tree().get_nodes_in_group("enemies")


func near(at: Vector2, radius: float) -> Array:
	var out := []
	for e in enemies():
		if valid(e) and at.distance_squared_to(e.global_position) <= radius*radius:
			out.append(e)
	return out


func trace(a: Vector2, b: Vector2, kind: String, life := 0.10, size := 4.0) -> void:
	traces.append({"a":a,"b":b,"kind":kind,"end":now+life,"life":life,"size":size})


func state(e) -> Dictionary:
	if not states.has(e) or states[e].life != e.life_id:
		states[e] = {"life":e.life_id,"fire":0.0,"shock":0.0,"poison":0.0,"oil":0.0,"ice":0.0,"slip":0.0,
			"cold":0,"stacks":0,"tick":now+0.45,"expires":now+6.0,"order":{}}
	var s: Dictionary = states[e]
	s.expires = now+6.0
	return s


func _on_slain(e) -> void:
	if states.has(e) and states[e].poison > now and states[e].get("spore",false):
		zone("poison",e.global_position,52.0,"sniper")
	states.erase(e)


func status(e) -> Dictionary:
	if not states.has(e):
		return {}
	var s: Dictionary = states[e]
	var latest := -1
	var result := {}
	for kind in ["fire","shock","poison"]:
		if s[kind] > now and s.order.get(kind,0) > latest:
			latest = s.order[kind]
			result = {"kind":kind,"until":s[kind]}
	return result


func mark(e, kind: String, until: float, source: String, layers := 1, cap := 5) -> void:
	if not valid(e) or until <= now:
		return
	var s := state(e)
	if kind == "poison":
		s.stacks = mini(maxi(cap,s.stacks),(s.stacks if s.poison > now else 0)+layers)
	_serial += 1
	s.order[kind] = _serial
	s[kind] = maxf(s[kind],until)
	s[kind+"_source"] = source


func damage(e, amount: float, source: String, kind := "physical", knock := 0.0) -> void:
	if not valid(e) or amount <= 0:
		return
	var style: int = {"fire":1,"shock":3,"physical":2,"bomb":1,"ice":4,"poison":5,"light":6}.get(kind,0)
	e.take_damage(amount,p.global_position,style,false,knock,source)


func hit(e, kind: String, amount: float, source: String, mods := {}, knock := 0.0) -> void:
	if not valid(e):
		return
	var s := state(e)
	var at: Vector2 = e.global_position
	match kind:
		"physical":
			if e.elemental_frozen > 0:
				e.elemental_frozen = 0.0
				amount += 35.0 + amount*0.8
				Vfx.burst(at,COLORS.ice,10,128.0,0.22)
				Sfx.elemental("shatter")
				p.lab.notify_hit("빙결 파쇄")
			elif s.oil > now:
				s.oil = 0.0
				s.slip = now+0.23
				s.dir = p.global_position.direction_to(at)
				s.slide_source = source
		"ice":
			s.cold = (s.cold if s.ice > now else 0)+1
			s.ice = now+1.2
			e.apply_slow(0.6,0.6)
			if s.cold >= (2 if mods.has("zero") else 3):
				s.cold = 0
				e.elemental_frozen = 2.25 if mods.has("zero") else 1.25
				if e.rank == "boss":
					e.apply_slow(0.45,0.65)
				Vfx.burst(at,COLORS.ice,4,65,0.16)
		"fire":
			var duration := 2.0
			if e.elemental_frozen > 0:
				e.elemental_frozen = 0.0
				zone("water",at,54.0,source)
			elif s.oil > now:
				s.oil = 0.0
				duration = 4.0
			mark(e,"fire",now+duration,source)
		"shock":
			mark(e,"shock",now+1.5,source)
			var arcs := 3 if source == "assault_rifle" else 1
			for other in near(at,135.0 if mods.has("fork") or arcs > 1 else 82.0):
				if other != e:
					mark(other,"shock",now+1.5,source)
					trace(at,other.global_position,"shock")
					damage(other,amount*(0.85 if source == "assault_rifle" else 0.55),source,"shock")
					arcs -= 1
					if arcs == 0:
						break
		"poison":
			s.spore = s.get("spore",false) or mods.has("spore")
			mark(e,kind,now+3.0,source,2 if mods.has("venom") else 1,8 if mods.has("venom") else 5)
		"oil":
			mark(e,kind,now+3.5,source)
	damage(e,amount,source,kind,knock)


func zone(kind: String, at: Vector2, radius: float, source: String) -> void:
	for f in fields:
		if f.kind == kind and f.at.distance_to(at) < radius*0.65:
			f.end = now+4.5
			f.r = maxf(f.r,radius)
			return
	if fields.size() >= 48:
		fields.pop_front()
	fields.append({"at":at,"kind":kind,"r":radius,"source":source,"end":now+4.5,"charged":0.0})


func contact(a: Vector2, b: Vector2, at: Vector2, radius: float) -> bool:
	if a == b:
		return a.distance_squared_to(at) <= radius*radius
	return Geometry2D.get_closest_point_to_segment(at,a,b).distance_squared_to(at) <= radius*radius


func conduct(start: Dictionary, source: String) -> void:
	var queue := [start]
	while not queue.is_empty():
		var f: Dictionary = queue.pop_back()
		if f.charged <= now:
			Sfx.elemental("shock")
		f.charged = now+1.7
		f.source = source
		for other in fields:
			if other.kind == "water" and other.charged < now+1.7 and other.at.distance_to(f.at) <= other.r+f.r:
				other.charged = now+1.7
				queue.append(other)


func interact(a: Vector2, b: Vector2, width: float, kind: String, source: String) -> void:
	if kind == "fire" and wire.get("kind","") == "oil":
		if Geometry2D.segment_intersects_segment(a,b,p.global_position,wire.at) != null or contact(p.global_position,wire.at,b,width+5) or contact(a,b,wire.at,width+5):
			wire.kind = "fire"
			Sfx.elemental("ignite")
			p.lab.notify_hit("작살 줄 점화")
	for bomb in bombs.duplicate():
		if not contact(a,b,bomb.at,width+11):
			continue
		if kind == "ice":
			bomb.frozen = true
		elif kind == "fire" and bomb.frozen:
			bomb.frozen = false
		elif kind in ["physical","fire"]:
			explode(bomb)
	if kind == "physical":
		return
	for f in fields.duplicate():
		if not contact(a,b,f.at,width+f.r):
			continue
		if kind == "fire":
			match f.kind:
				"oil":
					f.kind = "fire"
					f.source = source
					f.end = now+3.0
					Sfx.elemental("ignite")
				"ice":
					f.kind = "water"
				"poison":
					fields.erase(f)
					blast(f.at,f.r+32,68,source,false)
		elif f.kind == "water":
			if kind == "ice":
				f.kind = "ice"
				f.charged = 0.0
			elif kind == "shock":
				conduct(f,source)


func plant(at: Vector2, target, w: Dictionary) -> void:
	bombs.append({"at":at,"target":target,"frozen":false,"fuse":0.8 if w.mods.has("fuse") else 1.6,
		"r":w.aoe,"power":w.damage,"source":w.id,"cloud":w.mods.has("cloud")})


func blast(at: Vector2, radius: float, power: float, source: String, cold: bool) -> void:
	trace(at,at,"ice_burst" if cold else "burst",0.24,radius)
	Sfx.elemental("blast")
	Vfx.burst(at,COLORS.ice if cold else COLORS.fire,12,185,0.24)
	for e in near(at,radius):
		if cold:
			hit(e,"ice",power,source)
		else:
			damage(e,power,source,"bomb")
	for prop in p.get_tree().get_nodes_in_group("world_props"):
		if at.distance_to(p._prop_anchor(prop)) <= radius:
			prop.take_damage(power,at,1)


func explode(first: Dictionary) -> void:
	if not bombs.has(first) or _detonating:
		return
	_detonating = true
	var queue := [first]
	var left := 12
	while not queue.is_empty() and left > 0:
		var b: Dictionary = queue.pop_front()
		bombs.erase(b)
		left -= 1
		blast(b.at,b.r,b.power,b.source,b.frozen)
		if b.cloud:
			zone("poison",b.at,b.r*0.7,b.source)
		for other in bombs:
			if other.at.distance_to(b.at) <= b.r and not queue.has(other):
				queue.append(other)
	_detonating = false


func tick_elements(delta: float) -> void:
	now += delta
	traces = traces.filter(func(t): return t.end > now)
	for b in bombs.duplicate():
		if valid(b.target):
			b.at = b.target.global_position
		if not b.frozen:
			b.fuse -= delta
			if b.fuse <= 0:
				explode(b)
	for e in states.keys():
		if not valid(e) or not states.has(e) or states[e].life != e.life_id:
			states.erase(e)
			continue
		var s: Dictionary = states[e]
		e.elemental_frozen = maxf(0,e.elemental_frozen-delta)
		if s.expires <= now:
			e.elemental_slick = false
			states.erase(e)
			continue
		if s.slip > now and e.rank != "boss" and not e.dummy:
			e.global_position += s.dir*delta*375.0
			for other in near(e.global_position,26.0):
				if other != e:
					e.apply_stun(0.45)
					other.apply_stun(0.45)
					s.slip = 0.0
					damage(other,22,s.slide_source)
					break
		if s.tick <= now:
			s.tick = now+0.45
			if s.fire > now:
				damage(e,8,s.fire_source,"fire")
			if s.poison > now:
				damage(e,s.stacks*5,s.poison_source,"poison")
	if now < _next_field:
		return
	_next_field = now+0.25
	for e in states:
		if valid(e):
			e.elemental_slick = false
	fields = fields.filter(func(f): return f.end > now)
	var affected := {}
	for f in fields.duplicate():
		for e in near(f.at,f.r):
			if not affected.has(e):
				affected[e] = {}
			if affected[e].has(f.kind):
				continue
			var s := state(e)
			match f.kind:
				"oil","ice":
					e.elemental_slick = true
					if f.kind == "oil":
						mark(e,"oil",now+1.5,f.source)
				"water":
					if s.shock > now and f.charged <= now:
						conduct(f,s.shock_source)
					if f.charged > now:
						damage(e,13,f.source,"shock")
				"fire":
					hit(e,"fire",11,f.source)
				"poison":
					mark(e,"poison",now+2.0,f.source)
			affected[e][f.kind] = true
