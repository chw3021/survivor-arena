extends "res://scripts/synergy_effects.gd"
## 선행 무기는 고유 효과를, 후속 무기의 계열은 첫 연계 보상을 결정한다.
const Catalog := preload("res://scripts/synergy_catalog.gd")
const PISTOL := "pierce_pistol"
const AR := "assault_rifle"
const MG := "machine_gun"
const FT := "flamethrower"
const SN := "sniper"
const EMP := "emp_launcher"
const GL := "grenade_launcher"
const LASER := "taser"
const SG := "shotgun"
const FORMAT := 2
const SAVED := ["now", "turn", "last_source", "rewarded", "link_xp", "growth_level", "previous_link"]
var turn := 0
var last_source := ""
var rewarded := false
var marks := {}
var buff_until := 0.0
var active_until := 0.0
var wave_ready_at := 0.0
var notice := ""
var notice_end := 0.0
var link_xp := 0
var growth_level := 0
var previous_link := ""
var joint: RefCounted


func _init(player) -> void:
	p = player
	joint = preload("res://scripts/joint_attack.gd").new(p)


func snapshot() -> Dictionary:
	var state := Game.book.fields(self,SAVED)
	state.format = FORMAT
	state.buff_until = buff_until
	state.active_until = active_until
	state.wave_ready_at = wave_ready_at
	state.joint = joint.snapshot()
	return state


func restore(state: Dictionary) -> void:
	for key in SAVED:
		if key in state and typeof(state[key]) == typeof(get(key)):
			set(key,state[key])
	# 이전 판의 탄수와 표식은 새 효과로 해석하지 않는다. 성장과 합동 공격은 유지한다.
	marks.clear()
	buff_until = 0.0
	active_until = 0.0
	wave_ready_at = 0.0
	if state.get("format") == FORMAT:
		buff_until = state.buff_until
		active_until = state.active_until
		wave_ready_at = state.wave_ready_at
	joint.restore(state.get("joint",{}))


func save_target(enemy, record: Dictionary) -> void:
	var id: int = enemy.get_instance_id()
	var state := {}
	if marks.has(id) and marks[id].until > now:
		state.status = marks[id].duplicate()
	joint.save_enemy(id,state)
	if not state.is_empty():
		record.synergy = state


func restore_target(enemy, record: Dictionary) -> void:
	if not record.has("synergy"):
		return
	var state: Dictionary = record.synergy
	record.erase("synergy")
	var id: int = enemy.get_instance_id()
	joint.restore_enemy(id,state)
	if state.has("status") and state.status.until > now:
		marks[id] = state.status
		_icon(enemy,state.status.wid)


func equipped() -> bool:
	return p.weapon_slots.size()==2 and p.weapon_slots[0]!=p.weapon_slots[1] and p.weapon_slots[0] in Catalog.data.states and p.weapon_slots[1] in Catalog.data.states


func grade() -> int:
	return Catalog.tier(p,p.weapon_slots[0],p.weapon_slots[1])


func switched(previous: String, previous_damage := 0.0) -> void:
	turn += 1
	last_source = previous
	rewarded = false
	active_until = 0.0
	notice_end = 0.0
	var primed := buff_until > now
	buff_until = 0.0
	if not equipped() or not Game.running or previous.is_empty():
		return
	var state: Dictionary = Catalog.data.states[previous]
	if state.type == "디버프" or (state.type == "버프" and not primed):
		return
	active_until = now + state.seconds
	if previous == GL:
		# 충격파의 재사용 시간은 교체 후 첫 명중 보상과 따로 센다.
		if now < wave_ready_at:
			return
		wave_ready_at = active_until
		var wave: float = previous_damage * Catalog.damage_percent(Catalog.pair(previous,p.weapon_id),grade()) * 0.01
		var origin: Vector2 = p.global_position
		Vfx.explosion(origin,GOLD,150)
		for e in _near(origin,150):
			_hit(e,wave,previous,origin,62.0)
	else:
		Vfx.ring(p.global_position,ARC if previous in [MG,LASER] else GOLD,42,0.2)


func _ratio() -> float:
	return float(Catalog.pair(last_source,p.weapon_id).value) * 0.01


func attack_rate() -> float:
	return 1.0 + _ratio() if last_source==MG and active_until>now else 1.0


func movement_rate() -> float:
	return 1.0 + _ratio() if last_source==LASER and active_until>now else 1.0


func tick(dt: float) -> void:
	if not equipped() or not Game.running:
		return
	now += dt
	joint.advance(dt)
	for id in marks.keys():
		var mark: Dictionary = marks[id]
		var e = _unit(id)
		if not _live(e):
			_drop(id,e)
			continue
		# 재명중해도 다음 지속 피해 시점은 뒤로 밀리지 않는다.
		if mark.wid != EMP:
			while mark.next <= minf(now,mark.until) + 0.00001:
				mark.next += 1.0
				_hit(e,mark.damage * 0.25,mark.wid)
		if mark.until <= now:
			_drop(id,e)


func _icon(e, wid: String) -> void:
	if is_instance_valid(e) and e.has_method("set_link_mark"):
		e.set_link_mark(wid)


func _drop(id: int,e) -> void:
	marks.erase(id)
	_icon(e,"")


func hint() -> String:
	if not equipped():
		return ""
	if now < notice_end:
		return notice
	var wid: String = p.weapon_id
	var state: Dictionary = Catalog.data.states[wid]
	var next: String = p.weapon_slot_id(1-p.active_weapon_slot)
	var key := Loadout.key_name("weapon_next")
	var cue := ""
	if state.type=="교체":
		if wid==GL and now<wave_ready_at:
			cue = "충격파 대기 %.1f초" % (wave_ready_at-now)
		else:
			cue = "%s 교체 → %s" % [key,state.state]
	elif buff_until>now:
		cue = "%s  ·  %s 교체 → %s" % [state.state,key,Catalog.pair(wid,next).name]
	else:
		for m in marks.values():
			if m.wid==wid and m.until>now:
				cue = "%s 교체 → %s" % [key,Catalog.pair(wid,next).name]
				break
	if active_until>now and last_source!=GL:
		var active := "%s  %.1f초" % [Catalog.data.states[last_source].state,active_until-now]
		return active if cue.is_empty() else active+"   /   "+cue
	for m in marks.values():
		if m.wid==last_source and m.until>now:
			return Catalog.data.states[last_source].trigger+" 명중"
	if not cue.is_empty():
		return cue
	return "명중 → "+str(state.state)


func begin(w: Dictionary, dir: Vector2) -> Dictionary:
	if not equipped():
		return {}
	var g := grade()
	var shot := {"wid":w.id,"turn":turn,"g":g,"dir":dir,
		"base":w.damage,"splash":{}}
	w.link_shot = shot
	return shot


# 준비와 소모는 주무기 직접 명중에만 적용한다. 합동 공격, 상태 피해와 도탄은 이 경로로 들어오지 않는다.
func prepare(s: Dictionary, e, dmg: float, chance: float) -> Dictionary:
	var ctx := {"fx":0,"d":dmg,"chance":chance,"source":"","pos":e.global_position,"power":0.0}
	if s.turn!=turn or p.weapon_id!=s.wid or not _live(e):
		return ctx
	var id: int = e.get_instance_id()
	var old: Dictionary = marks.get(id,{})
	var trigger: bool = old.get("wid","")==last_source and old.get("until",0.0)>now
	if active_until>now or trigger:
		var combo := Catalog.pair(last_source,s.wid)
		ctx.fx = int(combo.id)
		ctx.source = last_source
		var scale := float(combo.value) * 0.01
		var damage := Catalog.damage_percent(combo,s.g) * 0.01
		if trigger:
			ctx.power = old.damage * damage
			_drop(id,e)
		match last_source:
			PISTOL: ctx.chance += scale
			SG,LASER: ctx.d *= 1.0 + damage
			SN: ctx.power = damage
		if not rewarded:
			_success(s,ctx.fx,e)
			ctx.group_hit = rewarded
	var state: Dictionary = Catalog.data.states[s.wid]
	if state.type=="버프":
		buff_until = now + state.seconds
	elif state.type=="디버프":
		var fresh: bool = old.get("wid")!=s.wid or old.get("until",0.0)<=now
		var next: float = now+1.0 if fresh else old.next
		marks[id] = {"wid":s.wid,"until":now+state.seconds,"next":next,"damage":s.base}
		if fresh:
			_icon(e,s.wid)
			if s.wid==EMP:
				_slow(e,1.0,0.80)
	return ctx


func resolve(s: Dictionary, ctx: Dictionary, e, dmg: float) -> void:
	var at: Vector2 = ctx.pos
	var power: float = ctx.power
	if ctx.get("group_hit",false):
		_group_hit(s,e,at)
	match ctx.source:
		SN:
			var other = _nearest(at,165,e.get_instance_id())
			if other == null:
				other = e
			if _live(other):
				var end: Vector2 = other.global_position
				Vfx.sky_beam(at+Vector2.UP*20,end,STEEL,0.12)
				_hit(other,dmg*power,s.wid,at)
		AR:
			Vfx.burst(at,Color("ff5565"),9,85,0.20)
			_hit(e,power,s.wid,at)
		FT:
			Vfx.explosion(at,FIRE,80)
			for other in _near(at,80):
				_detonate_once(s,other,at,power)
		EMP:
			Vfx.ring(at,ARC,52,0.2)
			_detonate_once(s,e,at,power)
			var count := 0
			for other in _near(at,160,e.get_instance_id()):
				if _detonate_once(s,other,at,power):
					Vfx.lightning(at,other.global_position)
					count += 1
					if count==2:
						break


# 직접 피해 계산을 끝낸 다음 한 번만 발동한다. 다른 적에게 적중해도 연계를 다시 충전하지 않는다.
func _group_hit(shot: Dictionary, enemy, at: Vector2) -> void:
	var wid: String = shot.wid
	var reward := Catalog.group(wid)
	var origin: Vector2 = p.global_position
	match Catalog.data.states[wid].group:
		"총기":
			var dir := origin.direction_to(at)
			if dir.is_zero_approx():
				dir = shot.dir.normalized()
			var end := at+dir*200.0
			var amount: float = p.joint_dps(wid)*reward.power
			Vfx.sky_beam(origin,end,GOLD,0.12)
			_hit(enemy,amount,wid,origin)
			for other in _near(at,202.0,enemy.get_instance_id()):
				var offset: Vector2 = other.global_position-at
				if offset.dot(dir)>=0 and offset.dot(dir)<=200 and absf(offset.cross(dir))<=20:
					_hit(other,amount,wid,origin)
		"분사·광선":
			Vfx.ring(at,ARC,110.0,0.30)
			for other in _near(at,110.0):
				_slow(other,reward.seconds,1.0-reward.slow*0.01)
		"폭발":
			Vfx.explosion(at,FIRE,94.0)
			var amount: float = p.joint_dps(wid)*reward.power
			for other in _near(at,94.0):
				_hit(other,amount,wid,at)


func _detonate_once(shot: Dictionary, enemy, at: Vector2, power: float) -> bool:
	var id: int = enemy.get_instance_id()
	if shot.splash.has(id) or not _live(enemy):
		return false
	shot.splash[id] = true
	_hit(enemy,power,shot.wid,at)
	return true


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
	var reward := _reload_reward(last_source)
	var points := _earn_link_xp(key,str(enemy.get("rank")))
	if points > 0:
		reward += "  ·  연계 +%d" % points
	notice = "%s%s  ·  %s%s" % ["발견  " if fresh and not Loadout.developer and Loadout.practice.is_empty() else "", entry.name, Catalog.TIERS[s.g], reward]
	notice_end = now+1.5
	var combined: bool = joint.success(key,fx,enemy,s)
	Game.book.discover(key, s.g,combined)
	Vfx.ring(p.global_position, GOLD, 35.0, 0.25)


func _reload_reward(wid: String) -> String:
	var bag: Dictionary = p.weapon_bags.get(wid, {})
	if bag.is_empty():
		return ""
	var cap := int(bag.get("capacity",WeaponCatalog.get_by_id(wid).ammo))
	if bag.ammo_left >= cap:
		return ""
	if bag.reload_left > 0.0:
		bag.reload_left = maxf(0.0,bag.reload_left-bag.reload_total*Catalog.REWARD)
		if bag.reload_left <= 0.0:
			bag.ammo_left = p.magazine_size(cap,bag.get("augments",{}))
			bag.reload_total = 0.0
			bag.magazine_count = int(bag.get("magazine_count",1))+1
			bag.magazine_shots = 0
		return "  ·  장전 +20%"
	# 소형 탄창도 같은 비율을 받도록 1발 미만은 다음 성공까지 보관한다.
	var rounds := int(bag.get("reward_hundredths",0)) + (cap-int(bag.ammo_left))*roundi(100*Catalog.REWARD)
	var extra := mini(cap-int(bag.ammo_left),floori(rounds*0.01))
	bag.reward_hundredths = rounds%100
	if extra==0:
		return "  ·  탄약 적립 %d%%" % bag.reward_hundredths
	bag.ammo_left += extra
	return "  ·  +%d발" % extra
