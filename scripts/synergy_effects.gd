extends RefCounted
## 연계로 나온 공격은 원래 무기의 피해로 집계하되 직접 공격 판정을 다시 거치지 않는다.
const FIRE := Color("ff9245")
const ARC := Color("68dbfa")
const GOLD := Color("ffdb8a")
const STEEL := Color("bbe3ff")
var p: CharacterBody2D
var now := 0.0
var events := []
var burns := {}
var fields := []
var delayed := []


func _live(e) -> bool:
	return is_instance_valid(e) and e.is_inside_tree() and not e.is_queued_for_deletion() and e.hp > 0 and not e.ward


func _unit(id: int):
	return instance_from_id(id) if is_instance_id_valid(id) else null


func _near(at: Vector2, radius: float, exclude := 0) -> Array:
	var result := []
	for e in p.get_tree().get_nodes_in_group("enemies"):
		if _live(e) and e.get_instance_id() != exclude and e.global_position.distance_squared_to(at) <= radius * radius:
			result.append(e)
	return result


func _nearest(at: Vector2, radius: float, exclude: int):
	var best = null
	for e in _near(at, radius, exclude):
		var d: float = at.distance_to(e.global_position)
		if d <= radius:
			best = e
			radius = d
	return best


func _hit(e, amount: float, source: String, at := Vector2.ZERO, force := 0.0) -> void:
	if not _live(e) or amount <= 0 or not Game.running:
		return
	DmgNumbers.pending_crit = false
	var style := int(WeaponCatalog.get_by_id(source).get("fx_style", 0))
	e.take_damage(amount, at, style, source == "emp_launcher", force, source)


func _arc(at: Vector2, e, amount: float, source: String) -> void:
	if _live(e):
		Vfx.lightning(at, e.global_position, ARC)
		_hit(e, amount, source)


func _slow(e, duration: float, speed: float) -> void:
	if _live(e) and e.has_method("apply_slow"):
		e.apply_slow(duration, speed)


func _pull(e, at: Vector2, strength: float) -> void:
	if e.get("rank") != "boss" and not e.is_in_group("shrine_guard") and e.get("dummy") != true:
		e.global_position = e.global_position.lerp(at, strength)


func _area(at: Vector2, radius: float, damage: float, source: String, color := FIRE, force := 0.0, limits := {}) -> void:
	Vfx.explosion(at, color, radius)
	for e in _near(at, radius):
		var id: int = e.get_instance_id()
		if limits.has("hits"):
			var hits: Dictionary = limits.hits
			if hits.get(id, 0) >= limits.get("max", 2):
				continue
			hits[id] = hits.get(id, 0) + 1
		if force < 0.0:
			_pull(e, at, -force)
		_hit(e, damage, source, at, maxf(0, force))


func _line(a: Vector2, b: Vector2, width: float, damage: float, source: String, color := ARC, seen := {}) -> void:
	Vfx.sky_beam(a, b, color, 0.14)
	for e in _near((a+b)*0.5, a.distance_to(b)*0.5+width):
		var id: int = e.get_instance_id()
		if seen.has(id):
			continue
		if a.distance_squared_to(b) < 0.01 or Geometry2D.get_closest_point_to_segment(e.global_position, a, b).distance_to(e.global_position) <= width:
			seen[id] = true
			_hit(e, damage, source)


func _later(delay: float, kind: String, at: Vector2, damage: float, wid: String, id := 0, radius := 75.0, end := Vector2.ZERO, limits := {}) -> void:
	events.append({"due":now+delay, "kind":kind, "pos":at, "d":damage, "wid":wid, "id":id, "r":radius, "end":end, "limits":limits})


func _event(ev: Dictionary) -> void:
	var e = _unit(ev.id)
	match ev.kind:
		"bleed":
			_hit(e, ev.d, ev.wid)
		"echo":
			if _live(e):
				Vfx.scope_shatter(e.global_position, STEEL)
				_hit(e, ev.d, ev.wid)
		"echo_splash":
			for other in _near(e.global_position if _live(e) else ev.pos,85,ev.id):
				_hit(other, ev.d, ev.wid)
		"ray":
			_line(ev.pos, ev.end, ev.r, ev.d, ev.wid, STEEL)
		"blast":
			_area(ev.pos, ev.r, ev.d, ev.wid, FIRE, 0, ev.limits)
		"follow":
			var center: Vector2 = e.global_position if _live(e) else ev.pos
			var isolated := _near(center,ev.r).size()==1
			_area(center,ev.r,ev.d*(3.0 if isolated else 1.0),ev.wid)
		"shock":
			_area(ev.pos, ev.r, ev.d, ev.wid, ARC)
			for other in _near(ev.pos, ev.r):
				_slow(other, 1.0, 0.8)


func _field(kind: String, at: Vector2, radius: float, damage: float, source: String, duration: float, end := Vector2.ZERO) -> void:
	fields.append({"kind":kind,"pos":at,"end":end,"r":radius,"d":damage,"wid":source,
		"until":now+duration,"next":now+(0.1 if kind in ["wire","pull"] else 0.5),"seen":{},"count":0})
	match kind:
		"mine": Vfx.mine_marker(at, duration, radius)
		"copy", "cloud", "pull": Vfx.ring(at, ARC, radius, duration)
		"wire", "fuse": Vfx.sky_beam(at, end, FIRE, duration)
		_: Vfx.fire_patch(at, radius, FIRE, duration)


func _field_step(f: Dictionary) -> void:
	match f.kind:
		"mine":
			if not _near(f.pos, f.r).is_empty():
				f.until = 0
				_area(f.pos, f.r, f.d, f.wid, ARC, -0.45)
		"pull":
			for e in _near(f.pos, f.r):
				_pull(e, f.pos, 0.25)
			if f.next + 0.01 >= f.until:
				_area(f.pos, f.r, f.d, f.wid, ARC)
		"wire":
			_line(f.pos, f.end, 14, f.d, f.wid, FIRE, f.seen)
		"fuse":
			_line(f.pos, f.end, 24, f.d, f.wid, FIRE)
		"fire", "cloud":
			for e in _near(f.pos, f.r):
				_hit(e, f.d, f.wid)


func _ignite(e, damage: float, length: float, mode := "", strength := 1.0) -> void:
	if not _live(e):
		return
	var id: int = e.get_instance_id()
	var burn: Dictionary = burns.get_or_add(id, {"next":now+0.5,"mode":"","bonus_end":0.0,"strength":1.0})
	burn.until = maxf(burn.get("until", 0.0), now+length)
	burn.d = damage
	if mode != "":
		burn.mode = mode
		burn.bonus_end = now+(3.0 if mode=="aura" else 2.0)
		burn.strength = strength


func _burn_tick(id: int, e, burn: Dictionary) -> void:
	var mode: String = burn.mode if burn.next <= burn.bonus_end+0.001 else ""
	var d := float(burn.d)
	if mode in ["aura","double"]:
		d *= 1.0+float(burn.strength)
	var pos: Vector2 = e.global_position
	_hit(e, d, "flamethrower")
	if mode == "spark":
		_arc(pos, _nearest(pos, 145, id), d*burn.strength, "flamethrower")
	elif mode == "aura":
		for other in _near(pos, 72, id):
			_hit(other, d, "flamethrower")


func _tick_effects(dt: float) -> void:
	now += dt
	for i in range(events.size()-1, -1, -1):
		if now+0.00001 >= events[i].due:
			_event(events.pop_at(i))
	for id in burns.keys():
		var e = _unit(id)
		var burn: Dictionary = burns[id]
		if not is_instance_valid(e) or e.hp <= 0:
			burns.erase(id)
			continue
		while burn.next <= now+0.00001 and burn.next <= burn.until+0.00001:
			_burn_tick(id, e, burn)
			burn.next += 0.5
		if burn.until <= now+0.00001:
			burns.erase(id)
	for i in range(fields.size()-1,-1,-1):
		var f: Dictionary = fields[i]
		if f.kind != "copy" and now+0.00001 >= f.next:
			_field_step(f)
			f.next += 0.1 if f.kind in ["mine","wire","pull"] else 0.5
		if now+0.00001 >= f.until:
			fields.remove_at(i)


func crossing(bolt: Area2D) -> void:
	# 복제탄은 원래 탄도만 따르며 무기 특성이나 새 연계를 일으키지 않는다.
	if fields.is_empty():
		return
	for f in fields:
		if f.kind != "copy" or f.count >= 8 or bolt.global_position.distance_to(f.pos) > f.r:
			continue
		var id := bolt.get_instance_id()
		if f.seen.get(id) == bolt.get_meta("serial"):
			continue
		f.seen[id] = bolt.get_meta("serial")
		f.count += 1
		var start := bolt.global_position
		var dir: Vector2 = bolt.get_meta("move_dir")
		_line(start, start + dir*250, 16, float(bolt.get_meta("damage"))*f.d, "machine_gun", STEEL)
