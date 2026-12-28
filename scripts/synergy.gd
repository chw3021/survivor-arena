extends "res://scripts/synergy_effects.gd"
## 한 사격의 모든 산탄·관통·직접 폭발이 같은 문맥을 공유한다.
## 사격을 시작한 교체 순번을 기록해 이전 무기의 투사체로 새 연계를 쓸 수 없게 한다.
const Catalog := preload("res://scripts/synergy_catalog.gd")
const AR := "assault_rifle"
const MG := "machine_gun"
const FT := "flamethrower"
const SN := "sniper"
const EMP := "emp_launcher"
const GL := "grenade_launcher"
const LASER := "taser"
const SG := "shotgun"
const WINDOWS := {3:2.0, 5:1.5, 11:2.0, 13:2.0, 18:1.5, 19:2.0, 21:2.0, 33:2.0, 36:2.0, 37:2.0, 52:2.0, 60:2.0, 62:2.0, 68:1.0, 70:2.0}
const SHOTS := {25:5, 29:15, 41:4, 43:2, 44:10}
var turn := 0
var last_source := ""
var rewarded := false
var marks := {}
var windows := {}
var fuel := {}
var buff := {}
var loaded := {}
var hits := 0
var shots := 0
var last_fired := -1.0
var charge_started := false
var notice := ""
var notice_end := 0.0
var sweep := 0.0
var link_xp := 0
var growth_level := 0
var previous_link := ""
var joint: RefCounted
const SAVED := ["now","turn","last_source","rewarded","buff","loaded","hits","shots","last_fired","charge_started",
	"link_xp","growth_level","previous_link"]


func _init(player) -> void:
	p = player
	joint = preload("res://scripts/joint_attack.gd").new(p)


# 적의 인스턴스 ID는 이어하기 때 바뀌므로 대상별 상태는 적 레코드와 함께 저장한다.
func snapshot() -> Dictionary:
	var state := Game.book.fields(self,SAVED)
	state.loaded = loaded.duplicate()
	if not state.loaded.is_empty():
		state.loaded.targets = {}
	state.joint = joint.snapshot()
	state.fast_reload = p.fast_sniper_reload
	return state


func restore(state: Dictionary) -> void:
	for key in SAVED:
		if key in state and typeof(state[key]) == typeof(get(key)):
			set(key,state[key])
	joint.restore(state.get("joint",{}))
	p.fast_sniper_reload = state.get("fast_reload",false)


func save_target(enemy, record: Dictionary) -> void:
	var id: int = enemy.get_instance_id()
	var state := {}
	for key in ["marks","windows","burns","fuel"]:
		var pool: Dictionary = get(key)
		if pool.has(id) and pool[id].until > now:
			state[key] = pool[id]
	joint.save_enemy(id,state)
	if loaded.get("targets",{}).has(id):
		state.hits = loaded.targets[id]
	if not state.is_empty():
		record.synergy = state


func restore_target(enemy, record: Dictionary) -> void:
	if not record.has("synergy"):
		return
	var state: Dictionary = record.synergy
	record.erase("synergy")
	var id: int = enemy.get_instance_id()
	joint.restore_enemy(id,state)
	for key in ["marks","windows","burns","fuel"]:
		if state.has(key):
			var pool: Dictionary = get(key)
			pool[id] = state[key]
	if state.has("hits") and loaded.has("targets"):
		loaded.targets[id] = state.hits
	if windows.get(id,{}).get("fx") == 68:
		_queue_fuse(id,windows[id])


func equipped() -> bool:
	return p.weapon_slots.size() == 2 and p.weapon_slots[0] != p.weapon_slots[1] and p.weapon_slots[0] in Catalog.data.states and p.weapon_slots[1] in Catalog.data.states


func grade() -> int:
	return Catalog.tier(p, p.weapon_slots[0], p.weapon_slots[1])


func _duration(wid: String) -> float:
	return float(Catalog.data.states[wid].seconds) + grade()


func switched(previous: String) -> void:
	turn += 1
	last_source = previous
	rewarded = false
	hits = 0
	shots = 0
	last_fired = -1.0
	loaded = {}
	charge_started = false
	windows.clear()
	fuel.clear()
	notice_end = 0
	if buff.get("wid") != previous:
		buff = {}


func tick(dt: float) -> void:
	if not equipped():
		return
	joint.advance(dt)
	_tick_effects(dt)
	if loaded.get("fx") in [26,42] and now >= loaded.until:
		loaded = {}
	for i in range(delayed.size()-1,-1,-1):
		if delayed[i].due <= now:
			_finish_batch(delayed.pop_at(i))
	if now >= sweep:
		sweep = now+0.25
		for pool in [marks, windows, fuel]:
			for id in pool.keys():
				if pool[id].until < now or not is_instance_id_valid(id):
					pool.erase(id)


func hint() -> String:
	if not equipped():
		return ""
	if now < notice_end:
		return notice
	var best := 0.0
	var wid := ""
	if buff.get("until",0.0)>now:
		best = buff.until
		wid = buff.wid
	for id in marks:
		var mark: Dictionary = marks[id]
		if mark.until <= maxf(now,best) or not _live(_unit(id)):
			continue
		wid = mark.wid
		best = mark.until
	if wid == "":
		if not loaded.is_empty():
			return "%s  ·  %s" % [Catalog.pair(last_source,p.weapon_id).name,Catalog.TIERS[grade()]]
		if p.weapon_id == AR and hits > 0 and hits < 6:
			return "집중  ·  명중 %d / 6" % hits
		if p.weapon_id == MG and shots > 0 and now-last_fired <= 0.5 and shots < 15:
			return "전투 열기  ·  연사 %d / 15" % shots
		return ""
	var next: String = p.weapon_slot_id(1-p.active_weapon_slot) if wid == p.weapon_id else p.weapon_id
	var label: String = Catalog.pair(wid,next).get("name","")
	var cue := Loadout.key_name("weapon_next")+"  " if wid == p.weapon_id else ""
	return "%s  %.1f초   ·   %s%s" % [Catalog.data.states[wid].state,best-now,cue,label]


func _ready_buff(wid: String) -> void:
	buff = {"wid":wid, "until":now+_duration(wid)}


func _check_buff() -> void:
	if buff.is_empty() or buff.wid != last_source or buff.until < now or p.weapon_id == buff.wid:
		return
	var fx := int(Catalog.pair(buff.wid, p.weapon_id).id)
	loaded = {"fx":fx, "left":SHOTS.get(fx, 1), "until":now+2.0, "count":0, "targets":{}}
	if fx == 30 and not p.has_aug("lz_repeater"):
		p.laser_charge = maxf(p.laser_charge, 0.6)
	buff = {}


func charge() -> void:
	if equipped() and not charge_started:
		_check_buff()
		charge_started = true


func pending() -> int:
	if buff.get("wid") == last_source and buff.get("until",0.0)>now and equipped():
		return int(Catalog.pair(last_source,p.weapon_id).get("id",0))
	return active_buff()


func active_buff() -> int:
	if loaded.is_empty():
		return 0
	return int(loaded.fx)


func begin(w: Dictionary, dir: Vector2) -> Dictionary:
	if not equipped():
		return {}
	_check_buff()
	var wid: String = w.id
	var g := grade()
	var k: float = Catalog.POWER[g]
	var s := {"wid":wid,"turn":turn,"g":g,"k":k,"dir":dir,"origin":p.global_position,
		"bonus":active_buff(),"loaded":loaded,"targets":{},"count":0,"zones":0,"limits":{"hits":{}}}
	charge_started = false
	if wid == MG:
		if now-last_fired > 0.5:
			shots = 0
			hits = 0
		last_fired = now
		shots += 1
		if shots >= 15 and hits > 0:
			_ready_buff(MG)
	match s.bonus:
		25:
			s.precise = randf()
		27:
			w.damage *= 1.0+0.25*k
			if w.pellets == 1:
				w.range *= 1.3
		31:
			w.aoe *= 1.2
		41:
			w.cooldown *= 0.65
		42:
			s.free = int(loaded.count)%3 == 2
		43:
			if loaded.count == 0:
				w.cooldown *= 0.5
		44:
			w.cooldown /= 1.25
		47:
			w.speed *= 1.6
	if s.bonus != 0:
		loaded.count += 1
		s.volley = loaded.count
		if s.bonus not in [26,42] and loaded.count >= (3 if s.bonus == 30 and p.has_aug("lz_repeater") else int(loaded.left)):
			loaded = {}
	w.link_shot = s
	return s


# 최종 탄 퍼짐을 조정해야 다발 사격 특성의 최소 각도에도 보너스가 적용된다.
func spread_multiplier(fx: int, pellets: int) -> float:
	match fx:
		26: return 0.5
		27: return 0.4 if pellets > 1 else 1.0
		29: return 0.3
		42: return 1.30
	return 1.0


func growth_complete() -> bool:
	return growth_level >= Catalog.GROWTH_XP.size() or p.growth_target().is_empty()


# 일반 카드로 획득하거나 강화한 횟수만큼만 보상을 연다. 무료 강화는 다시 한도를 늘리지 않는다.
func growth_limit() -> int:
	if not equipped():
		return 0
	var gems: int = p.weapon_upgrade_count(p.weapon_slot_id(0)) + p.weapon_upgrade_count(p.weapon_slot_id(1))
	return clampi(2+gems-growth_level,0,Catalog.GROWTH_XP.size())


func _earn_link_xp(key: String, rank: String) -> int:
	if not Game.running or not Loadout.practice.is_empty() or growth_complete():
		return 0
	var points := int(Catalog.LINK_XP.get(rank,1))
	if previous_link == p.weapon_id + ">" + last_source:
		points += 1
	previous_link = key
	var before := link_xp
	var threshold: int = Catalog.GROWTH_XP[growth_level]
	var available := growth_level < growth_limit()
	# 한도에 걸려도 다음 레벨까지는 적립한다. 한도 해제 후 새 연계에 성공해야 지급한다.
	link_xp = mini(link_xp+points,Catalog.GROWTH_XP.back() if available else threshold)
	if available and link_xp >= threshold:
		growth_level += 1
		p.queue_synergy_upgrade()
	return link_xp-before


func _success(s: Dictionary, fx: int, enemy) -> void:
	if s.turn != turn or rewarded or last_source == "":
		return
	var key := last_source + ">" + str(s.wid)
	var entry: Dictionary = Catalog.data.combos.get(key,{})
	if int(entry.get("id",0)) != fx:
		return
	rewarded = true
	var fresh: bool = not Game.book.synergies.has(key)
	var reward := stock(last_source, 0, true)
	var points := _earn_link_xp(key,str(enemy.get("rank")))
	if points > 0:
		reward += "  ·  연계 +%d" % points
	notice = "%s%s  ·  %s%s" % ["발견  " if fresh and not Loadout.developer and Loadout.practice.is_empty() else "", entry.name, Catalog.TIERS[s.g], reward]
	notice_end = now+1.5
	var combined: bool = joint.success(key,fx,enemy,s)
	Game.book.discover(key, s.g,combined)
	Vfx.ring(p.global_position, GOLD, 35.0, 0.25)


func stock(wid: String, rounds: int, reward := false) -> String:
	var bag: Dictionary = p.weapon_bags.get(wid, {})
	if bag.is_empty():
		return ""
	var active: bool = wid == p.weapon_id
	var cap := int(p._current_weapon().ammo) if active else int(bag.get("capacity",WeaponCatalog.get_by_id(wid).ammo))
	var ammo := int(p.ammo_left if active else bag.ammo_left)
	var reload := float(p.reload_left if active else bag.reload_left)
	var total := float(p.reload_total if active else bag.reload_total)
	if ammo >= cap:
		return ""
	var text := ""
	if reward and reload > 0.0:
		reload = maxf(0.0,reload-total*Catalog.REWARD)
		if reload <= 0.0:
			ammo = cap
		text = "  ·  장전 +20%"
	else:
		var extra := maxi(1,floori(cap*Catalog.REWARD)) if reward else rounds
		ammo = mini(cap, ammo+extra)
		reload = 0.0
		text = "  ·  +%d발" % mini(extra,cap-int(bag.ammo_left))
	if active:
		p.ammo_left = ammo
		p.reload_left = reload
		p.reload_total = total if reload > 0 else 0
		p._refresh_ammo_label()
	else:
		bag.ammo_left = ammo
		bag.reload_left = reload
		bag.reload_total = total if reload > 0 else 0
	return text


func _mark(e, wid: String, source_turn: int, duration: float) -> void:
	if not _live(e):
		return
	var id: int = e.get_instance_id()
	if marks.has(id) and marks[id].turn > source_turn:
		return
	if wid == SN:
		for other in marks.keys():
			if marks[other].wid == SN:
				marks.erase(other)
	var fresh: bool = not marks.has(id) or marks[id].wid != wid or marks[id].until < now
	marks[id] = {"wid":wid,"turn":source_turn,"until":now+duration}
	if wid == EMP and fresh:
		_slow(e, 1.0, 0.8)
	if e.has_method("show_mark") and (fresh or e.get("rank")=="boss") and (marks.size() <= 12 or e.get("rank") in ["boss","elite"]):
		e.show_mark("electric" if wid in [EMP,LASER] else ("pierce" if wid in ["pierce_pistol",SN] else "vuln"), minf(duration, 1.0))


func _prime(s: Dictionary, e, damage: float, pos: Vector2, immediate := false) -> void:
	var wid: String = s.wid
	if s.turn + 1 < turn:
		return
	if wid in [AR,MG]:
		if s.turn == turn and not s.has("counted"):
			s.counted = true
			hits += 1
			if (wid == AR and hits >= 6) or (wid == MG and shots >= 15):
				_ready_buff(wid)
		return
	if wid == SN:
		if s.has("first"):
			return
		s.first = true
	if wid == FT and not immediate:
		var id: int = e.get_instance_id()
		var stack: Dictionary = fuel.get_or_add(id, {"n":0,"until":0.0})
		stack.n = 1 if stack.until < now else stack.n+1
		stack.until = now+1.0
		if stack.n < 3:
			return
	if not _live(e):
		if s.has("moved"):
			return
		s.moved = true
		e = _nearest(pos, 165, e.get_instance_id())
		if e == null:
			return
	_mark(e,wid,s.turn,_duration(wid))
	if wid == SG and not s.has("moved") and not pos.is_equal_approx(e.global_position) and marks.get(e.get_instance_id(),{}).get("turn") == s.turn:
		# 넉백은 즉시 이동이므로 교체와 저격 충전을 마칠 시간을 둔다.
		marks[e.get_instance_id()].pushed = now + 1.35
	if wid == FT:
		_ignite(e,damage*0.25,_duration(FT))


func _eligible(e, s: Dictionary) -> bool:
	var m: Dictionary = marks.get(e.get_instance_id(),{})
	return not m.is_empty() and m.wid == last_source and m.until >= now and m.turn < s.turn and s.turn == turn


func _others(at: Vector2, id: int, source: String, radius := 210.0) -> Array:
	var result := []
	for e in _near(at, radius, id):
		var m: Dictionary = marks.get(e.get_instance_id(),{})
		if m.get("wid") == source and m.until >= now:
			result.append(e)
	return result


func homing(at: Vector2, dir: Vector2):
	var best = null
	var score := INF
	for e in _near(at, 580):
		var delta: Vector2 = e.global_position-at
		if dir.dot(delta.normalized()) < 0.35:
			continue
		var dist := delta.length() + (0.0 if e.get("rank") in ["elite","boss"] else 600.0)
		if dist < score:
			score = dist
			best = e
	return best


func blast(s: Dictionary, at: Vector2, radius: float, damage: float) -> float:
	if s.is_empty() or s.turn != turn:
		return radius
	s.center = at
	s.radius = radius
	var affected := _near(at,radius)
	s.neighbors = affected.size()
	var biggest := -1.0
	for e in affected:
		if s.bonus == 31 and e.hp > biggest:
			biggest = e.hp
			s.strongest = e.get_instance_id()
		if not _eligible(e,s):
			continue
		if last_source == "pierce_pistol" and s.wid == EMP and e.hp > biggest:
			biggest = e.hp
			s.strongest = e.get_instance_id()
		if last_source == FT and s.wid == GL:
			s.radius = radius*1.3
			radius = s.radius
			break
	if s.bonus == 47:
		_later(0.5,"shock",at,damage*(0.25 if affected.size()==1 else 0.4)*s.k,EMP,0,radius)
	return radius

# 발사 시점과 피격 시점을 분리한다. 한 발이 여러 적을 관통해도 횟수는 한 번이다.
func prepare(s: Dictionary, e, dmg: float, chance: float) -> Dictionary:
	var id: int = e.get_instance_id()
	var pos: Vector2 = e.global_position
	var fx := int(s.bonus)
	var k: float = s.k
	var m: Dictionary = marks.get(id,{})
	var win: Dictionary = {}
	var first: bool = not s.targets.has(id)
	if s.turn == turn:
		if not first:
			fx = s.targets[id].fx
			win = s.targets[id].window
		elif _eligible(e,s):
			fx = int(Catalog.pair(last_source,s.wid).id)
			marks.erase(id)
			if fx in WINDOWS:
				win = {"until":now+WINDOWS[fx],"n":0,"fx":fx,"sum":0.0,"center":pos}
				windows[id] = win
				if fx == 68:
					win.damage = dmg*k
					win.limits = s.limits
					win.limits.max = 1
					_queue_fuse(id,win)
		elif windows.has(id) and now < windows[id].until:
			win = windows[id]
			fx = win.fx
		if first and not win.is_empty():
			win.n += 1
		if fx != 0:
			_success(s,fx,e)
	else:
		fx = 0
	var ctx := {"fx":fx,"first":first,"window":win,"pos":pos,"id":id,"pierce":0,"d":dmg,"chance":chance}
	if first:
		s.targets[id] = ctx
		s.count += 1
	var n := int(win.get("n",1))
	var ratio := float(e.hp)/maxf(float(e.max_hp),1.0)
	match fx:
		2:
			ctx.chance += 0.35
			ctx.d *= 1.0+0.30*k
			ctx.pierce = 1
		3:
			if n <= 3:
				ctx.d *= 1.0+0.35*k
			if n == 1:
				ctx.chance = 1.0
		5: ctx.pierce = 2
		7:
			if id == s.get("strongest",0):
				ctx.d *= 1.0+0.70*k
		8, 32:
			if pos.distance_to(s.center) <= s.radius*0.5:
				ctx.d *= 1.0+k*(0.55 if fx==8 else (1.65 if s.neighbors==1 else 0.4))
		17:
			ctx.d *= 1.0+0.4*k
			ctx.pierce = 1
		18: ctx.d *= 1.0+0.35*k
		19: ctx.d *= 1.0+k*minf(0.40,0.15+0.05*(n-1))
		20: ctx.d *= 1.0+k*(0.28 if m.get("pushed",0.0)>now else 0.15)
		25:
			ctx.chance += 0.25
			if _near(pos,175,id).is_empty():
				ctx.d *= 1.0+0.45*k
		30:
			if _near(pos,175,id).is_empty():
				ctx.d *= 1.0+0.65*k
		28: ctx.d *= 1.0+0.30*k
		31:
			if s.get("neighbors",0)==1:
				ctx.d *= 1.0+2.7*k
			else:
				ctx.d *= 1.0+k*(1.1 if id == s.get("strongest",0) else 0.55)
		33:
			if n <= 4:
				ctx.d *= 1.0+0.5*(1.0-ratio)*k
		34: ctx.low = ratio <= 0.5
		35: ctx.d *= 1.0+k*0.6*clampf((220.0-pos.distance_to(s.origin))/150.0,0.0,1.0)
		36: ctx.d *= 1.0+k*floorf((1.0-ratio)*10.0)*0.05
		38:
			var count := 0
			for other in _near(s.origin,pos.distance_to(s.origin),id):
				if Geometry2D.get_closest_point_to_segment(other.global_position,s.origin,pos).distance_to(other.global_position) <= 16:
					count += 1
			ctx.d *= 1.0+k*minf(0.85,0.25+0.15*count)
		39: ctx.d *= 1.0+k*(0.25+0.15*clampi(s.neighbors-1,0,4))
		43:
			if s.volley == 1:
				s.loaded.targets[id] = true
			elif s.loaded.targets.has(id):
				ctx.d *= 1.0+0.3*k
	return ctx


func _queue_fuse(id: int, win: Dictionary) -> void:
	delayed.append({"fx":68,"due":win.until,"id":id,"pos":win.center,"win":win,"d":win.damage})


func _zone(s: Dictionary, cap := 3) -> bool:
	if s.zones >= cap:
		return false
	s.zones += 1
	return true


func _batch(s: Dictionary, ctx: Dictionary, damage: float) -> void:
	# 서로 다른 프레임에 도착한 산탄도 한 표적당 한 번만 합산한다.
	var main: Dictionary = s.targets[ctx.id]
	if not main.has("batch"):
		if not _zone(s):
			return
		main.batch = {"due":now+0.10,"pos":ctx.pos,"id":ctx.id,"dir":s.dir,"d":0.0,"fx":ctx.fx,"wid":s.wid,"limits":s.limits}
		delayed.append(main.batch)
	main.batch.d += damage


func _finish_batch(b: Dictionary) -> void:
	var at: Vector2 = b.pos
	var d: float = b.d
	var e = _unit(b.id)
	match b.fx:
		10,67:
			Vfx.flame_burst(at,b.dir,GOLD,125)
			for other in _near(at,125,b.id):
				if (other.global_position-at).normalized().dot(b.dir) > 0.55:
					_hit(other,d*(0.65 if b.fx==10 else 0.5),SG,at,48 if b.fx==67 else 0)
		51:
			_area(at,82,d*0.60,SG,ARC,0,b.limits)
		59:
			Vfx.ring(at,ARC,110,0.35)
			for other in _near(at,110):
				_slow(other,1.0,0.5)
				var id: int = other.get_instance_id()
				if id != b.id and not b.limits.hits.has(id):
					b.limits.hits[id] = 1
					_hit(other,d*0.55,SG)
			_hit(e,d*0.40,SG)
		57:
			if b.single: _hit(e,d*0.30,"pierce_pistol")
		68:
			var center: Vector2 = e.global_position if _live(e) else at
			var power := d*mini(b.win.n+1,4)
			if _near(center,75).size()==1:
				power *= 1.75
			_area(center,75,power,AR,FIRE,0,b.win.get("limits",{}))


func _scatter(at: Vector2, damage: float, dir: Vector2) -> void:
	var hits := {}
	for i in 6:
		var vector := dir.rotated(i*TAU/6)
		Vfx.trail_streak(at,vector,GOLD,105)
		var end := at+vector*116
		for e in _near(at,116):
			var id: int = e.get_instance_id()
			if hits.get(id,0)<2 and Geometry2D.get_closest_point_to_segment(e.global_position,at,end).distance_to(e.global_position) <= 12:
				_hit(e,damage,GL)
				hits[id] = hits.get(id,0)+1


func resolve(s: Dictionary, ctx: Dictionary, e, dmg: float, crit: bool, killed: bool) -> void:
	var fx: int = ctx.fx
	var wid: String = s.wid
	var at: Vector2 = ctx.pos
	var id: int = ctx.id
	var k: float = s.k
	var d := dmg*k
	var win: Dictionary = ctx.window
	var n := int(win.get("n",1))
	var other = null
	var burn: Dictionary = burns.get(id,{})
	var instant: bool = fx in [1,18,34,50,58] or (fx==26 and at.distance_to(s.origin)>=s.reach*0.6667)
	if ctx.first:
		_prime(s,e,dmg,at,instant)
	if fx in [10,51,59,67]:
		_batch(s,ctx,d)
	if fx == 35 and killed:
		p.dash_cd_left = maxf(0.0,p.dash_cd_left-1.0)
	if not ctx.first:
		return
	match fx:
		1:
			_ignite(e,dmg*0.25,_duration(FT),"double",k)
		3:
			if crit and win.get("refund",0)<3 and not s.has("refunded"):
				s.refunded = true
				win.refund = win.get("refund",0)+1
				stock(wid,1)
		6:
			if _zone(s):
				var offset: Vector2 = s.dir.orthogonal()*145
				_line(at-offset,at+offset,16,d*0.45,wid)
		9:
			if not burn.is_empty() and burn.until>now:
				s.ember = {"end":burn.until,"d":burn.d}
				s.carry = 3
		11:
			if not burn.is_empty() and n <= 5:
				burn.until += 0.4
				_hit(e,burn.d*3.0*k,FT)
		12:
			if not burn.is_empty():
				var left := maxf(0.0,burn.until-now)
				var ticks := maxi(0,floori((burn.until-burn.next)/0.5+0.001)+1)
				burns.erase(id)
				_hit(e,burn.d*ticks+d*minf(0.10,left*0.025),wid)
		13:
			if n%4 == 0 and n<=12 and _zone(s):
				s.limits.max = 1
				_area(at,63,d*1.5,wid,FIRE,0,s.limits)
		14:
			if _zone(s): _field("wire",s.origin,14,d*0.4,wid,2.0,at)
		15:
			if _zone(s,1): _field("cloud",s.center,s.radius,d*0.15,wid,2.0)
		16:
			if _zone(s,1): _field("fire",s.center,s.radius,d*0.10,wid,3.0)
		21:
			if n%3 == 0 and n<=12:
				for tick in range(1,5):
					_later(tick*0.5,"bleed",at,d*0.5,wid,id)
		22:
			if _zone(s):
				var split := {id:true}
				for angle in [-0.45,0.45]:
					_line(at,at+s.dir.rotated(angle)*190,12,d*0.35,wid,ARC,split)
		23:
			if _zone(s): _area(at,104,d*0.35,wid,ARC,55,s.limits)
		24:
			if _zone(s): _scatter(at,d*(0.65 if s.neighbors==1 else 0.40),s.dir)
		29:
			var targets: Dictionary = s.loaded.targets
			targets[id] = targets.get(id,0)+1
			if targets[id] == 10:
				_hit(e,d*4,wid)
		34:
			if ctx.low: _ignite(e,dmg*0.25,_duration(FT),"aura",k)
		36:
			if killed: stock(wid,ceili(p._current_weapon().ammo*0.3))
		37:
			win.sum += d
			if n%3 == 0 and n<=12:
				_hit(e,win.sum*0.35,wid)
				win.sum = 0.0
		39:
			for unit in _near(at,s.radius,id).slice(0,3):
				_arc(at,unit,d*0.50,wid)
		40:
			_later(0.6,"follow",at,d*0.6,wid,id,s.radius)
		41:
			if s.count==2: stock(wid,1)
		44:
			if s.count==1:
				s.loaded.hits = s.loaded.get("hits",0)+1
				if s.loaded.hits == 6:
					stock(MG,10)
		45:
			if s.count==1:
				if killed:
					stock(wid,1)
				elif p.reload_left > 0:
					p._advance_reload(p.reload_total*0.4)
				else:
					p.fast_sniper_reload = true
		49:
			other = _nearest(at,180,id)
			if other != null:
				_arc(at,other,d*0.60,wid)
			else:
				_hit(e,d*0.30,wid)
		50:
			var neighbors := _near(at,130,id)
			if neighbors.is_empty():
				_hit(e,d*0.75,wid)
			for unit in neighbors.slice(0,3):
				_mark(unit,FT,s.turn,_duration(FT))
				_ignite(unit,d*0.25,_duration(FT))
		52:
			if n%3 == 0 and n<=9 and _zone(s,1): _area(at,64,d*1.5,wid,ARC)
		53:
			_later(0.4,"echo",at,d*0.40,wid,id)
			if _zone(s,1):
				_later(0.4,"echo_splash",at,d*0.25,wid,id)
		54:
			if _zone(s,1): _field("copy",at,85,0.50*k,wid,2.0)
		55:
			if _zone(s): _field("pull",at,114,d*0.60,wid,0.5)
		56:
			if _zone(s):
				for delay in [0.5,1.0]:
					_later(delay,"blast",at,d*0.35,wid,0,75,Vector2.ZERO,s.limits)
		57:
			if s.has("wire_start"):
				_line(s.wire_start,at,14,d*0.6,wid,ARC,s.get_or_add("wired",{}))
			else:
				s.wire_single = {"due":now+0.65,"fx":57,"id":id,"d":d,"pos":at,"single":true}
				delayed.append(s.wire_single)
			if s.has("wire_start"): s.wire_single.single = false
			s.wire_start = at
		58:
			_ignite(e,dmg*0.25,_duration(FT),"spark",k)
		60:
			if n%3==0 and n<=9:
				var arcs := _others(at,id,EMP).slice(0,2)
				if arcs.is_empty():
					_hit(e,d*0.8,wid)
				for unit in arcs:
					_arc(at,unit,d,wid)
		61,63:
			if _zone(s,1):
				var neighbors := _others(at,id,EMP)
				if neighbors.is_empty():
					_hit(e,d*(0.25 if fx==61 else 0.45),wid)
				for unit in neighbors.slice(0,3):
					_arc(at,unit,d*0.4,wid)
		62:
			if n%5==0 and n<=15:
				var highest := 0.0
				var nearby := _near(at,230)
				for unit in nearby:
					if unit.hp > highest:
						highest = unit.hp
						other = unit
				if other != null:
					_arc(other.global_position-Vector2(0,145),other,d*(2 if nearby.size()==1 else 6),wid)
		64:
			if _zone(s,1): _field("mine",s.center,s.radius,d*0.65,wid,3.0)
		65:
			if _zone(s): _later((s.zones-1)*0.1,"blast",at,d*(0.8+0.2*(s.zones-1)),wid,0,75,Vector2.ZERO,s.limits)
		66:
			if _zone(s,1):
				for unit in _others(at,id,GL,160).slice(0,2):
					marks.erase(unit.get_instance_id())
					_area(unit.global_position,68,d*1.5,wid,FIRE,0,s.limits)
				_area(at,78,d*3,wid,FIRE,0,s.limits)
		69:
			if _zone(s):
				s.limits.max = 1
				_later(0.5,"blast",at,d*0.08,wid,0,150 if killed else 75,Vector2.ZERO,s.limits)
		70:
			if n%2==0 and n<=6 and _zone(s,1): _area(at,64,d*1.5,wid)
		71:
			s.get_or_add("fuses",[]).append(at)
		72:
			if _zone(s): _area(at,72,d*0.35,wid,FIRE,0,s.limits)
	if fx!=9 and s.get("carry",0)>0 and s.ember.end > now:
		s.carry -= 1
		_mark(e,FT,s.turn,s.ember.end-now)
		_ignite(e,s.ember.d*k,s.ember.end-now)


func finish_beam(s: Dictionary, a: Vector2, dir: Vector2, reach: float, dmg: float, width: float) -> void:
	if s.get("bonus")==46:
		for delay in [0.3,0.6]:
			_later(delay,"ray",a,dmg*0.3*s.k,LASER,0,clampf(reach*width*0.4,10,60),a+dir*reach)
	if s.has("fuses"):
		var points: Array = s.fuses
		var first: Vector2 = points.front()
		var last := first
		for at in points:
			if dir.dot(at-first)<0: first = at
			if dir.dot(at-last)>0: last = at
		if points.size()==1:
			_field("fire",first,55,dmg*s.k*0.15,LASER,2)
		else:
			_field("fuse",first,25,dmg*s.k*0.15,LASER,2,last)
