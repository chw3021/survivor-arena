extends "res://scripts/arsenal/elements.gd"

var discs := []


func destination(dir: Vector2, reach: float) -> Vector2:
	var distance := reach
	if p._touch_controls() == null and p.stick_aim() == Vector2.ZERO:
		var cursor: Vector2 = p.get_global_mouse_position()-p.global_position
		if cursor.normalized().dot(dir) > 0.99:
			distance = clampf(cursor.length(),40,reach)
	return p.global_position+dir*distance


func _entry(origin: Vector2, dir: Vector2, at: Vector2, radius: float) -> float:
	var offset := at-origin
	var side := offset.cross(dir)
	if absf(side) > radius:
		return INF
	var along := offset.dot(dir)
	var half := sqrt(maxf(0,radius*radius-side*side))
	return maxf(0.0,along-half) if along+half >= 0 else INF


func _ray(a: Vector2, dir: Vector2, reach: float, width: float, skip = null) -> Array:
	var list := []
	for e in enemies():
		if not valid(e) or e == skip:
			continue
		var t := _entry(a,dir,e.global_position,width+(30.0 if e.rank == "boss" else 13.0))
		if t <= reach:
			list.append({"e":e,"t":t})
	for prop in p.get_tree().get_nodes_in_group("world_props"):
		if prop.hp <= 0 or prop.is_queued_for_deletion():
			continue
		var t := _entry(a,dir,p._prop_anchor(prop),width+15)
		if t <= reach:
			list.append({"prop":prop,"t":t})
	list.sort_custom(func(x,y): return x.t < y.t)
	return list


func fire(w: Dictionary, dir: Vector2) -> void:
	var at: Vector2 = p.global_position
	match w.element_id:
		"pistol","crossbow":
			for angle in ([-0.16,0,0.16] if w.mods.has("fan") else [0]):
				_bullet(w,at,dir.rotated(angle))
		"laser":
			_laser(w,at,dir)
		"hammer","frost":
			_cone(w,at,dir)
		"harpoon","bomb":
			var length := at.distance_to(destination(dir,w.range))
			for angle in ([-0.24,0,0.24] if w.mods.has("scatter") else [0]):
				var heading := dir.rotated(angle)
				var targets := _ray(at,heading,length,6.0)
				var target = null
				var point := at+heading*length
				if not targets.is_empty():
					target = targets[0].get("e")
					point = target.global_position if target else at+heading*targets[0].t
				if w.element_id == "bomb":
					var charge := w.duplicate()
					if w.mods.has("scatter"):
						charge.damage *= 0.5
					plant(point,target,charge)
					trace(at,point,"bomb",0.09)
				else:
					wire = {"at":point,"target":target,"end":now+(7.5 if w.mods.has("wire") else 5.0),
						"length":w.range*(2.1 if w.mods.has("wire") else 1.4),"next":{},"power":w.damage,
						"kind":"oil" if w.mods.has("coat") else "shock","period":0.18 if w.mods.has("saw") else 0.32}
					# 줄의 첫 접촉은 작살의 직접 피해로 표적이 사망하기 전에 판정한다.
					_tick_wire()
					if valid(target):
						damage(target,w.damage,w.id)
					if target and not valid(target):
						wire.clear()
		"disc":
			for angle in ([-0.19,0.19] if w.mods.has("twin") else [0]):
				discs.append({"at":at,"dir":dir.rotated(angle),"back":false,"left":w.range,
					"seen":{},"end":now+2.5,"w":w})


func _bullet(w: Dictionary, a: Vector2, dir: Vector2) -> void:
	var kind := "poison" if w.element_id == "crossbow" else "physical"
	var carry := {}
	var transferred := false
	var count := 0
	var prev := a
	var end: Vector2 = a+dir*w.range
	var power: float = w.damage*(0.65 if w.mods.has("fan") else 1.0)
	for row in _ray(a,dir,w.range,5.0):
		var at: Vector2 = a+dir*row.t
		trace(prev,at,carry.get("kind",kind))
		prev = at
		if row.has("prop"):
			row.prop.take_damage(power,a,2)
			end = at
			break
		var e = row.e
		var before := status(e)
		if not carry.is_empty():
			mark(e,carry.kind,carry.until,w.id)
			carry = {}
			transferred = true
		elif not transferred:
			carry = before
		hit(e,kind,power,w.id,w.mods)
		count += 1
		if count > w.pierce:
			end = at
			break
	if prev != end:
		trace(prev,end,carry.get("kind",kind))
	interact(a,end,6,kind,w.id)
	if w.mods.has("oil"):
		for i in range(0,ceili(a.distance_to(end)),41):
			zone("oil",a+dir*i,28,w.id)


func _laser(w: Dictionary, a: Vector2, dir: Vector2) -> void:
	var width := 10.0 if w.mods.has("focus") else 5.0
	var targets := _ray(a,dir,w.range,width)
	var front: Dictionary = {} if targets.is_empty() else targets[0]
	var length: float = front.get("t",w.range)
	var prism := false
	for f in fields:
		if f.kind == "ice":
			var entry := _entry(a,dir,f.at,f.r)
			if entry < length:
				length = entry
				front = {}
				prism = true
	var split := a+dir*length
	var seen := {}
	if front.has("e"):
		prism = front.e.elemental_frozen > 0
		seen[front.e] = true
		if prism:
			split = front.e.global_position
		damage(front.e,w.damage,w.id,"light")
	elif front.has("prop"):
		front.prop.take_damage(w.damage,a,3)
	trace(a,split,"light",0.112,6)
	if not prism:
		return
	Sfx.elemental("prism")
	var angle := deg_to_rad(32 if w.mods.has("lens") else 18)
	var reach: float = w.range*(0.6 if w.mods.has("lens") else 0.75)
	for i in 3:
		var path := dir.rotated((i-1)*angle)
		var rays := _ray(split,path,reach,width,front.get("e"))
		var end := split+path*reach
		if not rays.is_empty():
			var target: Dictionary = rays[0]
			end = split+path*target.t
			if target.has("e") and not seen.has(target.e):
				seen[target.e] = true
				damage(target.e,w.damage*(1.55 if w.mods.has("rainbow") else 0.8),w.id,"light")
			elif target.has("prop") and not seen.has(target.prop):
				seen[target.prop] = true
				target.prop.take_damage(w.damage*0.8,a,3)
		trace(split,end,["ice","light","poison"][i],0.112,5)


func _cone(w: Dictionary, a: Vector2, dir: Vector2) -> void:
	var hammer: bool = w.element_id == "hammer"
	var kind := "physical" if hammer else "ice"
	var spread: float = PI if w.mods.has("quake") else w.spread
	for e in near(a,w.range+12):
		if absf(dir.angle_to(e.global_position-a)) <= spread:
			hit(e,kind,w.damage,w.id,w.mods,34.0 if hammer else 0.0)
	p._damage_props_in_wedge(dir,w.range,spread,w.damage,w.fx_style)
	trace(a,a+dir*w.range,"swing" if hammer else "spray",0.17,spread)
	var steps := ceili(spread*w.range/9)
	for i in steps+1:
		var endpoint: Vector2 = a+dir.rotated(lerpf(-spread,spread,float(i)/steps))*w.range
		interact(a,endpoint,8,kind,w.id)
	if w.mods.has("coil"):
		var point: Vector2 = a+dir*w.range
		interact(point,point,67,"shock",w.id)
		for e in near(point,67):
			trace(point,e.global_position,"shock")
			hit(e,"shock",w.damage*0.45,w.id)


func _tick_wire() -> void:
	if wire.is_empty():
		return
	var a: Vector2 = p.global_position
	if valid(wire.target):
		wire.at = wire.target.global_position
	elif not is_same(wire.target,null):
		wire.clear()
		return
	if now >= wire.end or a.distance_to(wire.at) > wire.length:
		wire.clear()
		return
	if wire.kind == "oil":
		for f in fields:
			if f.kind == "fire" and contact(a,wire.at,f.at,f.r):
				wire.kind = "fire"
				Sfx.elemental("ignite")
				break
	for e in enemies():
		if not valid(e) or wire.next.get(e.get_instance_id(),0.0) > now:
			continue
		if contact(a,wire.at,e.global_position,25.0):
			wire.next[e.get_instance_id()] = now+wire.period
			hit(e,wire.kind,wire.power*(0.4 if wire.kind == "oil" else 0.85),"assault_rifle")
	if wire.kind != "oil":
		interact(a,wire.at,4,wire.kind,"assault_rifle")


func tick(delta: float) -> void:
	tick_elements(delta)
	_tick_wire()
	for d in discs.duplicate():
		var w: Dictionary = d.w
		var a: Vector2 = d.at
		var step := 630.0*delta
		var radius := 35.0 if w.mods.has("wheel") else 19.0
		var kind := "physical" if d.back and w.mods.has("blade") else "fire"
		d.at = a.move_toward(p.global_position,step) if d.back else a+d.dir*minf(step,d.left)
		for e in enemies():
			if valid(e) and not d.seen.has(e) and contact(a,d.at,e.global_position,radius+12):
				d.seen[e] = true
				hit(e,kind,w.damage*(0.8 if w.mods.has("twin") else 1.0),w.id)
		interact(a,d.at,radius,kind,w.id)
		trace(a,d.at,kind,0.11,radius*0.6)
		d.left -= step
		for prop in p.get_tree().get_nodes_in_group("world_props"):
			if not d.seen.has(prop) and contact(a,d.at,p._prop_anchor(prop),radius+13):
				d.seen[prop] = true
				prop.take_damage(w.damage,a,w.fx_style)
		if not d.back and d.left <= 0:
			d.back = true
			d.seen.clear()
		if now > d.end or (d.back and d.at.distance_to(p.global_position) < 5):
			discs.erase(d)
