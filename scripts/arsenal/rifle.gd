extends RefCounted
## 자동화기의 발사·명중·실탄 소비는 서로 다른 사건이다. 관통과 보조탄은 발수를 늘리지 않는다.
const ID := "assault_rifle"
var p
var burst_left := 0
var burst_dir := Vector2.ZERO
var _group := {}
var _steps := 0
var _streak := 0
var _spun := 0
var _heat := 0
var _cool_at := 0.0
var _opening_at := 0.0
var _opening := 0
var _braced_at := 0.0
var _standing := 0.0
var _walking := 0.0
var _run_start := -1.0
var _restock := false
var _restock_at := 0.0
var _dodge_until := -1.0
var _mobile := 0
var _mobile_shots := 0
var _mobile_at := 0.0
var _reserve := 0.0
var _spent := 0
var _extra_pierce := false
var free_until := 0.0
var _time_at := 0.0
var _tracers: Array[Dictionary] = []
var _focus := 0


func _init(player) -> void:
	p = player


func configure(w: Dictionary, a: Dictionary, moving: bool) -> void:
	if moving and not (a.has("lab:ar_sun") and _mobile > 0):
		w.cooldown = 0.14
		w.damage *= 0.95
	if not moving and _run_start >= 0 and p.lab.now - _run_start >= 0.6:
		w.spread *= 0.5
	if a.has("lab:ar_ak"):
		w.cooldown = 0.26 if burst_left == 1 else 0.07
	elif a.has("lab:ar_mp5"):
		w.ammo = 30
		w.damage *= 1.0 + 0.05 * _steps
	elif a.has("lab:ar_p90"):
		w.ammo = 44
	elif a.has("lab:ar_mac10"):
		w.cooldown *= 0.70
		w.damage *= 0.88
		w.range *= 0.8
	elif a.has("lab:mg_gatling"):
		w.ammo = 60
		w.damage *= 0.86
		w.cooldown *= 1.0 - 0.02 * _spun
		w.reload *= 1.25
	if a.has("lab:mg_sun"):
		w.ammo += 12
		w.reload *= 1.10


func after_dash() -> void:
	_restock = true
	_dodge_until = p.lab.now+1.0


func movement(delta: float, moving: bool, dash: bool) -> void:
	if moving:
		_standing = 0
		_run_start = -1
		_walking = 0.0 if dash else _walking + delta
		if _walking >= 1.0 and Loadout.trial == "grounded":
			_dodge_until = p.lab.now+1.0
	else:
		if _walking >= 1.0:
			_restock = true
		_walking = 0
		_standing += delta


func cancel_burst() -> void:
	if burst_left > 0:
		p.attack_cooldown_left = maxf(0.26,p.attack_cooldown_left)
	burst_left = 0
	_run_start = -1.0


func tick(delta: float) -> void:
	var now: float = p.lab.now
	var idle: float = now - p.lab.last_shot.get(ID,-10.0)
	if idle >= 0.5:
		_spun = 0
	if idle > 0.28:
		_run_start = -1
	if _heat > 0 and now >= _cool_at:
		_heat = maxi(0,_heat-8)
		_cool_at += 0.4
	if _spent >= 8 and p.weapon_id != ID and p._has_weapon_aug("lab:mg_sun") and p.weapon_bags[ID].reload_left <= 0:
		_reserve += delta*3
		if _reserve >= 1:
			p.lab.replenish(ID,1)
			_reserve -= 1
	for i in range(_tracers.size()-1,-1,-1):
		var event := _tracers[i]
		if now >= event.due:
			_tracers.remove_at(i)
			if p.lab.hits.valid(event.target):
				Vfx.sky_beam(p.global_position,event.target.global_position,Color("fffaa0"),0.16)
				p.lab.hits.extra(event.target,event.damage,ID)


func prepare(w: Dictionary) -> void:
	var now: float = p.lab.now
	var idle: float = now - p.lab.last_shot.get(ID,-10.0)
	if _run_start < 0 and not w.moving:
		_run_start = now
	if p.has_aug("lab:ar_opening"):
		if idle >= 1.0 and now >= _opening_at:
			_opening = 4
			_opening_at = now + 3.0
		if _opening > 0:
			w.opening = true
			w.pierce += 1
	if p.has_aug("lab:ar_ak"):
		if burst_left == 0:
			_group = {}
			burst_dir = w.direction
			burst_left = mini(3,p.ammo_left+1)
		w.burst = _group
		burst_left -= 1
		w.cooldown = 0.07 if burst_left > 0 else 0.26
	elif p.has_aug("lab:ar_p90"):
		_heat += 1
		_cool_at = now + 0.4
		w.hot = _heat >= 12 and _heat%3 == 0
		if _heat == 24:
			w.cooling = true
			_heat = 0
			p.lab.notify_hit("과열 냉각")
	elif p.has_aug("lab:mg_gatling"):
		_spun = mini(16,_spun+1)
	if w.moving and p.has_aug("lab:ar_sun"):
		_mobile = maxi(0,_mobile-1)
		_mobile_shots += 1
		if _mobile_shots%6 == 0:
			_mobile = 3
	if _extra_pierce and p.has_aug("lab:mg_storm"):
		w.pierce += 2
		_extra_pierce = false
	_spent += w.cost


func fire(w: Dictionary) -> void:
	var a: Dictionary = w.traits
	if a.has("lab:ar_ak"):
		p.attack_cooldown_left = w.cooldown
	if w.get("cooling",false):
		p.attack_cooldown_left = maxf(0.5,p.attack_cooldown_left)
	if not w.moving and _restock and a.has("lab:ar_mac10"):
		_restock = false
		if p.lab.now >= _restock_at and p.lab.replenish(ID,6):
			_restock_at = p.lab.now+2
	if a.has("lab:mg_tracer") and w.cost > 0 and _spent%4 == 0:
		w.tracer = true
		w.forced_crit = true
	w.braced = not w.moving and _standing >= 0.35
	p._projectile_attack(w.direction,w,w.damage)
	if a.has("lab:mg_storm") and w.seq%2 == 0:
		var hits := {}
		for angle in [-12,12]:
			p.lab.hits.fragment(w,w.origin,w.direction.rotated(deg_to_rad(angle)),w.damage*0.35,null,hits,w.range)
		_extra_pierce = hits.size() >= 2
	if a.has("lab:mg_overheat") and w.cost > 0:
		var circle: bool = w.final and w.spent >= 6
		if circle or w.spent >= 12:
			p.lab._spent[ID] = 0
			var power: float = w.damage * (3.0 if circle else 2.0)
			if circle:
				Vfx.explosion(w.origin,Color("ff8731"),110)
			else:
				Vfx.flame_cone(w.origin,w.direction,Color("ff8731"),110,0.82)
			for e in p.lab.hits.near(w.origin,110):
				if circle or absf(w.direction.angle_to(e.global_position-w.origin)) <= 0.82:
					p.lab.hits.extra(e,power,ID)
					p.lab.hits.ignite(e,power,ID)


func finished(w: Dictionary) -> void:
	if w.traits.has("lab:ar_mp5") and not w.has("contact"):
		_streak = 0
		_steps = maxi(0,_steps-1)


func hit(e, w: Dictionary) -> void:
	var a: Dictionary = w.traits
	var now: float = p.lab.now
	var s: Dictionary = p.lab.hits.state(e)
	var id: int = e.get_instance_id()
	var at: Vector2 = e.global_position
	var first := not w.has("contact")
	if first:
		w.contact = true
		if w.has("opening") and _opening > 0:
			_opening -= 1
			w.double_focus = true
		if a.has("lab:ar_mp5"):
			_streak += 1
			if _streak%5 == 0:
				_steps = mini(6,_steps+1)
	var drill := false
	if w.has("burst"):
		w.burst[id] = int(w.burst.get(id,0))+1
		drill = w.burst[id] == 3
	var result: Dictionary = p.lab.hits.direct(e,w,w.damage*(1.65 if drill else 1.0),false)
	if drill:
		p.lab.hits.blast(at,45,w.damage*0.35,ID)
	if first and w.get("hot",false):
		p.lab.hits.blast(at,55,w.damage*0.45,ID)
	if result.weak:
		if a.has("lab:ar_sun") and now >= _mobile_at:
			_mobile = mini(3,_mobile+1)
			_mobile_at = now+1
		if a.has("lab:ar_bullettime") and now <= _dodge_until and now >= _time_at:
			_time_at = now+7
			free_until = now+1.2
			for foe in p.lab.hits.enemies():
				if p.lab.hits.valid(foe) and foe.rank == "normal":
					foe.apply_slow(1.2,0.45)
			p.lab.notify_hit("불릿타임")
		if w.has("tracer") and not w.has("traced"):
			w.traced = true
			_tracers.append({"target":e,"damage":w.damage,"due":now+1.5})
	if not p.lab.hits.valid(e):
		return
	var times: Array = s.get("focus_hits",[])
	while not times.is_empty() and now-times[0] > 1.20001:
		times.pop_front()
	times.append(now)
	if w.get("double_focus",false):
		times.append(now)
	if times.size() >= 4:
		times.clear()
		s.weak = now + 2
		if e.rank == "normal" and e.slow_left <= 0:
			e.apply_slow(0.6,0.65)
		p.lab.notify_hit("집중 사격")
		if a.has("lab:mg_brace") and w.braced and now >= _braced_at:
			_braced_at = now+1
			p.lab.hits.extra(e,w.damage*0.8,ID)
	s.focus_hits = times
	_focus = id


func draw_marks(layer: Node2D, dir: Vector2) -> void:
	var target = instance_from_id(_focus) if _focus else null
	var marks := 0
	if p.lab.hits.valid(target) and p.lab.hits.states.has(target):
		for stamp in p.lab.hits.states[target].get("focus_hits",[]):
			if p.lab.now - stamp <= 1.20001:
				marks += 1
		if p.lab.hits.states[target].weak > p.lab.now:
			marks = 4
	var point := dir*62.0 - Vector2(14,17)
	for i in 4:
		layer.draw_rect(Rect2(point+Vector2(i*8,0),Vector2(6,6)),Color("ffda63") if i < marks else Color("382b39"))
	if p.has_aug("lab:ar_p90"):
		layer.draw_rect(Rect2(-24,-42,48,5),Color("211a29"))
		layer.draw_rect(Rect2(-24,-42,_heat*2,5),Color("ff7f43"))
