extends "res://scripts/synergy_effects.gd"
## 두 슬롯의 계열이 직업을 결정한다. 교체해도 직업과 진행도는 유지된다.
const Catalog := preload("res://scripts/synergy_catalog.gd")
const FORMAT := 3
const SAVED := ["turn","active_left","cooldown","center","stacks","kills","activations"]
var turn := 0
var active_left := 0.0
var cooldown := 0.0
var center := Vector2.ZERO
var stacks := 0
var kills := 0
var activations := 0
var _first := ""
var _second := ""
var _key := ""
var _recorded := -1
var _last_kills := 0
var _dash_at := Vector2.ZERO
var _dash_hits := {}
var _serial := 0

# 보류한 합동 공격은 별도 카탈로그와 36종 구현을 보존한다.
# var joint = preload("res://scripts/joint_attack.gd").new(p)
# joint.advance(dt)
# joint.success(previous + ">" + current, fx, enemy, shot)


func _init(player) -> void:
	p = player


func key() -> String:
	if p.lab:
		return ""
	var a: String = p.weapon_slot_id(0)
	var b: String = p.weapon_slot_id(1)
	if a != _first or b != _second:
		_first = a
		_second = b
		_key = Catalog.pair(a,b).get("key","")
		_serial += 1
		_recorded = -1
		active_left = 0.0
		cooldown = 0.0
		stacks = 0
		kills = 0
		activations = 0
		_last_kills = Game.kills
		_dash_hits.clear()
		p.queue_redraw()
	return _key


func equipped() -> bool:
	return key() != ""


func grade() -> int:
	return Catalog.tier(p,_first,_second) if equipped() else 0


func _discover() -> void:
	if not equipped():
		return
	var g := grade()
	if g != _recorded:
		_recorded = g
		Game.book.discover(key(),g)


func snapshot() -> Dictionary:
	var id := key()
	var state := Game.book.fields(self,SAVED)
	state.format = FORMAT
	state.id = id
	if id in ["berserker","maniac"]:
		state.kills += maxi(0,Game.kills-_last_kills)
	return state


func restore(state: Dictionary) -> void:
	var id := key()
	_last_kills = Game.kills
	if state.get("format") == FORMAT and state.get("id") == id:
		for field in SAVED:
			if field in state and typeof(state[field]) == typeof(get(field)):
				set(field,state[field])
	_discover()
	p.queue_redraw()


func switched(previous: String) -> void:
	turn += 1
	_discover()
	if raging():
		_ready_magazine()
	if not previous.is_empty():
		on_cross_fire()


func on_cross_fire() -> void:
	if key() != "assassin" or not Game.running or cooldown > 0:
		return
	center = p.global_position
	active_left = Catalog.SMOKE_TIME[grade()]
	cooldown = Catalog.SMOKE_CD
	activations += 1
	Vfx.burst(center,STEEL,12,240,0.38)
	Vfx.ring(center,ARC,Catalog.SMOKE_RADIUS,0.32)
	p.queue_redraw()


func in_smoke() -> bool:
	return key() == "assassin" and active_left > 0 and p.global_position.distance_squared_to(center) <= Catalog.SMOKE_RADIUS ** 2


func raging() -> bool:
	return key() == "berserker" and active_left > 0


func _ready_magazine() -> void:
	if p.reload_left > 0 or p.ammo_left <= 0:
		if p.reload_left > 0:
			Sfx.finish_reload(p.weapon_id)
		p._reset_ammo()


func attack_rate() -> float:
	return 1.0 + Catalog.RAGE_SPEED[grade()]*0.01 if raging() else 1.0


func tick(dt: float) -> void:
	if not Game.running or not equipped():
		return
	_discover()
	now += dt
	if active_left > 0:
		active_left = 0.0 if active_left <= dt+0.00001 else active_left-dt
		p.queue_redraw()
	cooldown = 0.0 if cooldown <= dt+0.00001 else cooldown-dt
	var id := key()
	if id not in ["berserker","maniac"]:
		return
	kills += maxi(0,Game.kills-_last_kills)
	_last_kills = Game.kills
	if id == "berserker" and kills >= Catalog.RAGE_KILLS:
		kills -= Catalog.RAGE_KILLS
		activations += 1
		active_left = Catalog.RAGE_TIME
		_ready_magazine()
		Vfx.burst(p.global_position,Color("ff4227"),14,230,0.32)
		Vfx.ring(p.global_position,Color("ff6147"),78)
		p.queue_redraw()
	elif id == "maniac" and kills >= Catalog.NUKE_KILLS:
		kills -= Catalog.NUKE_KILLS
		activations += 1
		var at := p.global_position
		var radius := Catalog.NUKE_RADIUS
		Game.shake_left = 0.22
		Sfx.play("explosion",0.68,-3.0,80)
		Vfx.paint("nuke",at,at,FIRE,radius,0.72,0,true)
		_blast(at,radius,id)
		# 핵폭발 자체의 처치로 재충전되는 무한 연쇄 방지.
		_last_kills = Game.kills


func dash_start() -> void:
	if key() != "bulldozer":
		return
	activations += 1
	_dash_hits.clear()
	_dash_at = p.global_position
	Sfx.play("explosion",1.25,-7,40)
	_blast(_dash_at,Catalog.DASH_RADIUS,"bulldozer")


func dash_step(final: bool) -> void:
	if key() != "bulldozer":
		return
	var at := p.global_position
	if _dash_at.distance_to(at) < (1.0 if final else 22.0):
		return
	_dash_at = at
	_blast(at,Catalog.DASH_RADIUS,"bulldozer")


func _blast(at: Vector2, radius: float, id: String) -> void:
	var damage := Catalog.damage(id,grade(),p.level)
	var dash := id == "bulldozer"
	if dash:
		Vfx.explosion(at,FIRE,radius)
	elif id == "executioner":
		Vfx.explosion(at,Color("e83e58"),radius)
		for angle in [-0.78,0.78]:
			var offset := Vector2.from_angle(angle)*32
			Vfx.sky_beam(at-offset,at+offset,GOLD,0.15)
	for e in _near(at,radius):
		if dash:
			var uid: int = e.get_instance_id()
			if _dash_hits.has(uid):
				continue
			_dash_hits[uid] = true
		_damage(e,damage,id)


func _damage(e,amount: float,id: String) -> void:
	if not Game.running or not _live(e):
		return
	var before: float = e.hp
	DmgNumbers.pending_crit = false
	e.take_damage(amount,Vector2.ZERO,DamageTypes.Type.EXPLOSION,false,0.0,"synergy")
	Game.book.synergy_hit(id,maxf(0,before-e.hp))


# 한 발의 모든 산탄, 관통, 분산 유탄이 같은 판정 정보를 공유한다.
func begin(w: Dictionary, _dir: Vector2) -> Dictionary:
	if not equipped():
		return {}
	var shot := {"turn":turn,"serial":_serial,"hit":false,"pending":0,"crit":in_smoke(),
		"crit_bonus":p._stat_bonus("stat_crit_dmg"),
		"rate":1.0 + stacks*Catalog.STACK_PCT[grade()]*0.01 if key()=="executor" else 1.0}
	w.link_shot = shot
	return shot


func finish_shot(shot: Dictionary) -> void:
	if shot.is_empty() or key() != "executor" or shot.serial != _serial or shot.hit:
		return
	shot.pending -= 1
	if shot.pending <= 0:
		stacks = maxi(0,stacks-Catalog.MISS)


func landed(shot: Dictionary) -> void:
	if key() == "executor" and shot.serial == _serial and not shot.hit:
		shot.hit = true
		activations += 1
		if stacks == Catalog.MAX_STACKS:
			return
		stacks += 1
		if stacks == Catalog.MAX_STACKS:
			Vfx.ring(p.global_position,GOLD,26,0.18)


func resolve(shot: Dictionary, e, before: float, at: Vector2) -> void:
	if not equipped() or shot.serial != _serial:
		return
	Game.book.synergy_hit(key(),maxf(0,before-e.hp))
	if key() != "executioner" or e.ward or e.get("dummy") == true or e.hp > e.max_hp*0.2:
		return
	# 한 번에 20% 구간을 건너뛴 일반 처치와 폭발의 재귀 처형은 제외한다.
	if e.hp <= 0 and before > e.max_hp*0.2:
		return
	activations += 1
	if e.hp > 0:
		_damage(e,e.hp,"executioner")
	Sfx.play("explosion",1.42,-9,55)
	_blast(at,Catalog.EXECUTE_RADIUS,"executioner")


func status_text() -> String:
	match key():
		"assassin":
			if active_left > 0:
				return "%s %.1f초" % ["치명타" if in_smoke() else "연막 밖", active_left]
			return "대기 %.1f초" % cooldown if cooldown > 0 else "교체 준비"
		"berserker": return "%.1f초" % active_left if raging() else "처치 %d / %d" % [kills,Catalog.RAGE_KILLS]
		"maniac": return "처치 %d / %d" % [kills,Catalog.NUKE_KILLS]
		"executor": return "%d / %d" % [stacks,Catalog.MAX_STACKS]
		"executioner": return "체력 20% 이하"
		"bulldozer": return "대시 시 발동"
		_: return ""


func progress() -> float:
	match key():
		"assassin": return active_left/Catalog.SMOKE_TIME[grade()] if active_left>0 else 1.0-cooldown/Catalog.SMOKE_CD
		"berserker": return active_left/Catalog.RAGE_TIME if raging() else float(kills)/Catalog.RAGE_KILLS
		"maniac": return float(kills)/Catalog.NUKE_KILLS
		"executor": return float(stacks)/Catalog.MAX_STACKS
		_: return 0.0


const Ink := preload("res://scripts/pixel_ink.gd")


func draw_aura() -> void:
	var alpha := float(Loadout.options.opacity)
	var t := now if Loadout.options.motion else 0.0
	if key() == "assassin":
		var at := p.to_local(center)
		var radius := Catalog.SMOKE_RADIUS
		Ink.fill(p,at,radius,Color("476991",0.17*alpha),6)
		Ink.arc(p,at,radius,Color(ARC,maxf(0.5,alpha)),4,0,TAU,true)
		for i in (5 if Loadout.options.low else 12):
			var axis := Vector2.from_angle(i*2.4+t*0.15)
			var pos := at+axis*(42+26*sin(i+t))
			Ink.fill(p,pos,32+7*cos(t+i),Color(STEEL,0.11*alpha),8)
	elif raging():
		Ink.arc(p,Vector2.ZERO,27,Color("ff513f",alpha),4,t,TAU,true)
		for i in 8:
			var pos := Vector2.from_angle(i*TAU/8.0)*23
			Ink.line(p,pos,pos+Vector2.UP*(10+8*sin(t*19+i)),Color("ff5341",alpha),5)
