extends "res://scripts/synergy_effects.gd"
## 충전은 슬롯이 아니라 성공한 순서로 구별한다. 모든 타격은 하나의 한도를 나누어 쓴다.
const Catalog := preload("res://scripts/synergy_catalog.gd")
const COLORS := {"pierce_pistol":"ffd583","flamethrower":"ff682f","shotgun":"ff9b5b","assault_rifle":"ffde5d",
	"sniper":"9acaff","machine_gun":"ff844e","taser":"71ffcf","emp_launcher":"70caff","grenade_launcher":"ffc43a"}
const CD := 12.0
# 두 무기 평균 지속 화력의 초 단위. 강한 관통 조합은 광역 중첩을 억제한다.
const TOTAL := 4.5
const POWER_BY_PAIR := {
	4:1.8, 11:1.7, 17:1.6, 19:1.9, 28:1.9, 30:1.6,
	7:4.0, 9:4.9, 10:4.6, 20:4.4, 25:4.5, 32:4.1,
	5:2.2, 23:2.2, 31:2.2
}
const ISOLATED := {
	2:3.8, 3:1.5, 4:2.5, 9:1.8, 17:2.1, 18:1.4,
	19:3.6, 20:4.3, 21:4.3, 24:1.4, 25:2.0, 26:1.7,
	28:1.5, 29:2.8, 30:2.6
}
# 한 명을 맞힐 때와 주변에 다른 적이 있을 때의 피해 예산을 따로 조정한다.
const FOCUS_SCALE := {
	1:0.7, 6:0.65, 7:0.4, 8:0.4, 10:0.45, 12:0.55,
	13:0.65, 22:0.5, 23:0.5, 27:0.7, 36:0.65
}
const CROWD_SCALE := {
	1:0.55, 2:1.5, 4:2.8, 5:1.45, 7:4.0, 11:0.5,
	12:2.4, 14:0.6, 16:0.25, 17:2.55, 18:0.6, 19:3.2,
	20:5.8, 23:0.55, 25:5.5, 28:2.2, 29:6.0, 30:2.2,
	31:2.5, 32:5.6, 33:1.5, 34:2.0, 36:5.0
}
# 기존 연계 번호별 연출 단계 수와 간격. 순서는 도감과 동일하다.
const STEPS := [
	[0,0],
	[9,0.25],[2,0.18],[4,0.13],[2,0.21],[16,0.10],[2,0.17],[12,0.10],[3,0.12],
	[3,0.09],[5,0.07],[3,0.20],[3,0.14],[16,0.125],[6,0.07],[3,0.5],[3,0.26],
	[2,0.16],[9,0.25],[6,0.095],[2,0.18],[8,0.09],[5,0.12],[5,0.10],[31,0.10],
	[3,0.11],[10,0.21],[5,0.08],[2,0.25],[8,0.10],[9,0.25],[6,0.11],[3,0.27],
	[4,0.10],[10,0.15],[3,0.12],[3,0.5],[7,0.095],[7,0.105],[9,0.25],[3,0.13],
	[6,0.09],[16,0.125],[6,0.08],[6,0.25],[5,0.10],[16,0.09],[16,0.125],[4,0.21],
	[4,0.10],[6,0.11],[2,0.16],[6,0.10],[5,0.085],[8,0.07],[9,0.16],[9,0.13],
	[2,0.17],[3,0.63],[2,0.17],[3,0.16],[2,0.24],[3,0.17],[8,0.09],[6,0.095],
	[2,0.18],[7,0.115],[2,0.21],[5,0.16],[2,0.15],[6,0.12],[12,0.085],[6,0.085]
]
var enabled := true
var charged := {}
var cooldown := 0.0
var state := {}
var fired := {}
var damage := 0.0
var banner := ""
var show_left := 0.0


func _init(player) -> void:
	p = player


func ready() -> bool:
	return charged.size()==2 and cooldown<=0.0


func snapshot() -> Dictionary:
	var a := state.duplicate(true)
	if not a.is_empty():
		a.target = 0
		a.hits = {}
		a.chosen = {}
	return {"cooldown":cooldown,"charged":charged.duplicate(),"state":a}


func restore(data: Dictionary) -> void:
	cooldown = clampf(data.get("cooldown",0.0),0.0,CD)
	charged = data.get("charged",{}).duplicate()
	state = data.get("state",{}).duplicate(true)


func save_enemy(id: int, data: Dictionary) -> void:
	if state.is_empty(): return
	if id==state.target: data.focus = true
	if id in state.hits: data.spent = state.hits[id]
	if id in state.chosen: data.chosen = true


func restore_enemy(id: int, data: Dictionary) -> void:
	if state.is_empty(): return
	if data.has("focus"): state.target = id
	if data.has("spent"): state.hits[id] = data.spent
	if data.has("chosen"): state.chosen[id] = true


func success(key: String, _fx_id: int, foe, shot: Dictionary) -> bool:
	if not enabled or not Game.running or not Loadout.practice.is_empty() or not foe is Node2D:
		return false
	var wid: String = shot.wid
	if not ready():
		charged[wid] = true
		return false
	var spec: Dictionary = Catalog.data.joints[key]
	var first: String = spec.key.get_slice(">",0)
	var second: String = spec.key.get_slice(">",1)
	var origin: Vector2 = p.global_position
	var aim: Vector2 = foe.global_position
	var dir := origin.direction_to(aim)
	if dir.is_zero_approx(): dir = shot.get("dir",Vector2.RIGHT)
	charged.clear()
	cooldown = CD
	var dps: float = (p.joint_dps(first)+p.joint_dps(second))*0.5
	# 두 동작의 기존 대상별 계수 평균을 사용한다. 역할 설명은 피해량에 영향을 주지 않는다.
	var cap := float(spec.cap)
	var pair := int(spec.pair)
	cap *= float(POWER_BY_PAIR.get(pair,3.2))
	var budget := TOTAL
	if _near(aim,175,foe.get_instance_id()).is_empty():
		cap = maxf(cap,ISOLATED.get(pair,0.0))*float(FOCUS_SCALE.get(pair,1.0))
	else:
		var scale := float(CROWD_SCALE.get(pair,1.0))
		cap *= scale
		budget *= scale
	state = {"fx":spec.phases[0],"next_fx":spec.phases[1],"source":second,"next_source":first,
		"a":origin,"b":aim,"dir":dir,"target":foe.get_instance_id(),"reserve":dps*budget*0.5,
		"c":Color(COLORS[first]),"d":Color(COLORS[second]),"hits":{},"chosen":{},"age":0.0,"step":0,
		"limit":dps*cap,"left":dps*budget,"mines":7,"velocity":foe.velocity if foe is CharacterBody2D else Vector2.ZERO}
	fired[spec.key] = fired.get(spec.key,0)+1
	banner = "합동 공격  ·  "+str(spec.name)
	show_left = 1.15
	Vfx.dual(p,key.get_slice(">",0),dir,state.c,state.d)
	Sfx.play("joint_%02d"%pair,1.0,-1.0,0)
	return true


func advance(delta: float) -> void:
	if not Game.running: return
	cooldown = maxf(0.0,cooldown-delta)
	show_left = maxf(0.0,show_left-delta)
	if state.is_empty(): return
	state.age += delta
	while not state.is_empty():
		var timing: Array = STEPS[state.fx]
		if state.age+0.0001 < state.step*timing[1]:
			return
		_step(state.step,timing[0])
		state.step += 1
		if state.step>=timing[0]:
			# 구버전 저장에는 진행 중인 단일 동작만 남아 있다.
			if not state.has("next_fx"):
				state = {}
				return
			state.age -= (timing[0]-1)*timing[1]+0.10
			_next_phase()


func _next_phase() -> void:
	state.fx = state.next_fx
	state.source = state.next_source
	state.erase("next_fx")
	state.erase("next_source")
	state.erase("reserve")
	var first_color: Color = state.c
	state.c = state.d
	state.d = first_color
	state.step = 0
	state.chosen.clear()


# 합동 공격의 모든 보조 판정은 직접 공격을 재호출하지 않는다.
func _apply(e, fraction: float, from: Vector2, push: float, slow: bool) -> void:
	if not _live(e): return
	if slow: _slow(e,0.65,0.55)
	if push < 0: _pull(e,from,-push)
	var id: int = e.get_instance_id()
	var spent: float = state.hits.get(id,0.0)
	# 첫 동작에서 모든 피해를 소진하지 않도록 절반을 남긴다. 남은 한도는 두 번째 동작에 이월한다.
	var limit: float = state.limit * (0.5 if state.has("next_fx") else 1.0)
	var amount := minf(state.left-state.get("reserve",0.0),minf(limit-spent,limit*fraction))
	if amount <= 0.001: return
	state.hits[id] = spent+amount
	state.left -= amount
	damage += amount
	_hit(e,amount,state.source,from,maxf(0,push))


func _fx(kind: String, a: Vector2, b: Vector2, c: Color, radius := 6.0, life := 0.16) -> void:
	Vfx.paint(kind,a,b,c,radius,life,0,true)


func _ray(a: Vector2,b: Vector2,c: Color,kind := "shot",width := 14.0,power := 1.0,push := 0.0,slow := false) -> void:
	_fx(kind,a,b,c,clampf(width*0.43,4,12))
	for e in _near((a+b)*0.5,a.distance_to(b)*0.5+width+10):
		var pt: Vector2 = e.global_position
		var point := a if a.is_equal_approx(b) else Geometry2D.get_closest_point_to_segment(pt,a,b)
		if point.distance_to(pt)<=width+9:
			_apply(e,power,pt-(b-a).normalized()*24,push,slow)


func _disc(at: Vector2,r: float,c: Color,kind := "blast",power := 1.0,push := 0.0,slow := false,inner := 0.0) -> void:
	_fx(kind,at,at,c,r,0.21)
	for e in _near(at,r+9):
		if inner<=0 or e.global_position.distance_to(at)>=inner-9:
			_apply(e,power,at,push,slow)


func _pick(at: Vector2, radius: float, far := false, unique := false):
	var best = null
	var score := -1.0
	for e in _near(at,radius):
		if unique and e.get_instance_id() in state.chosen: continue
		var dist: float = e.global_position.distance_to(at)
		var weight := dist if far else radius-dist
		if weight>score:
			best = e
			score = weight
	if best!=null and unique: state.chosen[best.get_instance_id()] = true
	return best


func _fan(a: Vector2,dir: Vector2,length: float,spread: float,count: int,c: Color,kind := "shot",power := 1.0,push := 0.0) -> void:
	for i in count:
		_ray(a,a+dir.rotated(lerpf(-spread,spread,float(i)/(count-1)))*length,c,kind,13,power,push)


func _step(i: int, count: int) -> void:
	var t := float(i)/(count-1)
	var a: Vector2 = state.a
	var b: Vector2 = state.b
	var d: Vector2 = state.dir
	var s := d.orthogonal()
	var c: Color = state.c
	var f: Color = state.d
	var origin: Vector2 = p.global_position
	var end := b+d*134
	var enemy = _unit(state.target)
	var focus: Vector2 = enemy.global_position if _live(enemy) else b
	var pos: Vector2
	var v := d.rotated(TAU*t)
	var unit = null
	match int(state.fx):
		1: # 불길 역류
			if i==0: _fx("shot",a,end,c)
			_ray(end,end.lerp(a,minf(t*3+0.1,1)),f,"flame",23,0.23)
		2:
			if i==0:
				_fx("shot",a,end,c)
				for h in [-1,1]: _fx("thread",a+s*45*h,end,f)
			else: _fan(end,-d,a.distance_to(end)+35,0.49,7,f)
		3:
			unit = _pick(b,220,false,true)
			pos = unit.global_position if unit else focus
			_fx("scope",pos,pos,c,22)
			for j in 3: _ray(origin+s*(j-1)*9,pos,f,"shot",8,0.25)
		4:
			if i==0: _fx("shot",a,end,c)
			else:
				_fx("shot",end,focus,c,9)
				_fx("beam",origin,focus,f,11)
				_disc(focus,32,c,"laser")
		5:
			if i==0: _fx("shot",a,b,c)
			_ray(b,b+v*121,f,"shot",20,0.33)
			_fx("thread",b+v.rotated(-0.42)*121,b+v*121,c)
		6:
			_fx("shatter",b,b,c,24)
			_ray(origin,b,f,"beam")
			if i==1:
				unit = _pick(b,280,true)
				pos = unit.global_position if unit else end
				_ray(b,pos+b.direction_to(pos)*70,f,"beam")
		7:
			pos = a.lerp(end,1.0-absf(fmod(t*4,2)-1))
			for pin in [a,end]: _fx("spark",pin,pin,c,15)
			_fx("arc",a,end,f,4)
			_disc(pos,42,f,"halo",0.34,0,true)
		8:
			var mid := b+Vector2.UP*105
			if i==0:
				_fx("shell",a,mid,f,8,0.12)
				_fx("shot",a,mid,c)
			pos = b+s*(i-1)*72
			_fx("shot",mid,pos,f)
			_disc(pos,55,f)
		9:
			if i==0:
				for h in [-1,1]: _fx("flame",a+s*52*h,b,c)
			else:
				_ray(a,end,f,"beam",22,0.65)
				pos = a.lerp(end,0.35*i)
				_ray(pos-s*64,pos+s*64,c,"flame",26,0.48)
		10:
			_disc(origin,36+134*t,c,"halo",1,48,false,134*t-12)
			if i==0 or i==4: _fx("blast",origin,origin,f,62+90*t)
		11:
			pos = a+d*44+s*(i-1)*46
			unit = _pick(b,235,false,true)
			_fx("shot",origin,pos,f)
			_fx("fire",pos,pos,c,18)
			var dest: Vector2 = unit.global_position if unit else focus
			_ray(pos,dest,c,"flame",14,0.5)
			_disc(dest,34,c,"blast",0.35)
		12:
			if i==0: _ray(a,end,Color("fff2a4"),"beam",14,0.70)
			else:
				for h in [-1,1]:
					var off: Vector2 = s*h*27*i
					_ray(a+off,end+off,c,"flame",24,0.40)
					for e in _near(b+off,125):
						if absf((e.global_position-b).dot(s)-27*i*h)<24:
							_apply(e,0.2,e.global_position-s*h*15,30,false)
		13:
			pos = a.lerp(end,t)
			_disc(pos,73,c,"vortex",0.24,-0.28)
			_fx("shot",pos+v*70,pos+v.rotated(1.6)*70,f)
		14:
			pos = a.lerp(end,t)
			for j in range(-3,3):
				_ray(pos+s*j*34-d*j*j*5,pos+s*(j+1)*34-d*(j+1)*(j+1)*5,f if j%2 else c,"flame",23,0.65)
		15:
			unit = _pick(b,225,false,true)
			pos = unit.global_position if unit else focus
			_fx("vortex",pos+Vector2.UP*115,pos,c,48,0.45)
			_ray(pos+Vector2.UP*120,pos,f,"arc",16,0.65)
			_disc(pos,46,c,"fire",0.35)
		16:
			pos = b+d*(i-1)*78
			if i==0: _fx("shell",a,pos,f,8,0.16)
			if i<2: _fx("shell",pos,pos+d*78,f,8,0.25)
			_disc(pos,56,c)
			_ray(pos,pos+Vector2.UP*70,c,"flame",25,0.5)
		17:
			if i==0:
				for j in 6: _fx("shot",a+d*36+s*(j-2.5)*22,a+d*52,c)
			else:
				_ray(a,end,f,"shot",18)
				_fx("blast",focus,focus,c,36)
		18:
			for j in range(-3,3):
				var length := clampf(a.distance_to(b),76,144)
				pos = a+d.rotated(j*0.38)*length
				if i==0: _fx("shot",a,pos,c)
				_ray(pos,a+d.rotated((j+1)*0.38)*length,f,"flame",20,0.22)
		19: # 포위 사격
			if i==0:
				for j in 6: _fx("shot",a,b+d.rotated(j*TAU/6)*79,c)
			pos = b+d.rotated(i*TAU/6)*79
			_fx("shot",origin,pos,f)
			_ray(pos,focus,c,"shot",10,1.0/6)
		20:
			if i==0:
				for j in 6: _fx("shot",b+Vector2.from_angle(j*TAU/6)*65,b,c)
			else:
				_fx("beam",origin,focus,f,14)
				_disc(focus,24,c,"blast")
		21:
			for h in [-1,1]:
				pos = b+s*112*h*(1-t)
				_ray(a+s*30*h,pos+d*64,f,"shot",18,0.5)
				_fx("spark",pos,pos,c,14)
		22:
			var pts := [b-d*95,b+s*86,b+d*95,b-s*86]
			if i==0:
				for pt in pts: _fx("spark",pt,pt,c,19,0.54)
			_ray(pts[i%4],pts[(i+1)%4] if i<4 else pts[2],f,"beam",15,0.65 if i<4 else 1.0)
		23:
			_disc(b,120-20*i,f,"halo",0.3,-0.34)
			for j in 6: _fx("shot",b+d.rotated(j*PI/3)*(123-19*i),b,c,5)
		24:
			for j in 3:
				if (int(state.mines)&(1<<j))==0: continue
				pos = b+s*78*(j-1)
				if i==0: _fx("shell",a,pos,c,7,0.25)
				if i==30 or (i>=3 and not _near(pos,43).is_empty()):
					state.mines = int(state.mines)&~(1<<j)
					_disc(pos,62,f)
					_fan(pos,Vector2.UP,65,0.7,4,c)
				else: _fx("mine",pos,pos,f,36,0.11)
		25:
			var pts := [a,b+s*87+d*38,b-s*87+d*38,focus]
			_fx("spark",pts[i+1],pts[i+1],c,18)
			_ray(pts[i],pts[i+1],f,"shot",14,0.8)
		26:
			for j in 5:
				pos = a.lerp(end,j*0.2)+s*40*(1 if j%2 else -1)
				var next := a.lerp(end,(j+1)*0.2)-s*40*(1 if j%2 else -1)
				if i==0: _fx("shot",a,next,c)
				if i>=j: _ray(pos,next,f,"flame",20,0.23)
		27,41:
			var spread := 62.0 if state.fx==27 else 43.0
			pos = a.lerp(end,t)
			for h in [-1,1]:
				var edge: Vector2 = s*h*spread
				if i==0: _fx("thread",a+edge,end+edge,c,4,0.4)
				_ray(pos,pos+edge,f,"shot",32,1,54)
				if state.fx==41: _fx("shot",a+edge,pos+edge,c,9)
		28:
			for j in 3:
				pos = b+Vector2.from_angle(j*TAU/3-PI/2)*93
				if i==0: _fx("shot",a,pos,c,6,0.3)
				else: _ray(pos,focus,f,"beam",12,0.34)
			if i==1: _fx("laser",focus,focus,f,44)
		29:
			pos = a.lerp(end,0.26+0.6*t)
			for h in [-1,1]:
				var gun: Vector2 = a+s*70*h
				_ray(gun,pos+gun.direction_to(pos)*139,c if h<0 else f,"shot",13,0.27)
		30:
			for j in 6:
				var alt := 1 if j%2 else -1
				pos = a.lerp(end,j/6.0)+s*63*alt
				if i==0: _fx("shot",a,pos,c)
				_ray(pos,a.lerp(end,(j+1)/6.0)-s*63*alt,f,"thread",12,0.35)
		31:
			for j in 3:
				var radius := 132*(1-t)+12
				pos = b+d.rotated(j*TAU/3)*radius
				if i==0: _fx("shot",origin,pos,c)
				_fx("arc",pos,b+d.rotated((j+1)*TAU/3)*radius,f)
			_disc(b,134-98*t,f,"blast" if i==5 else "halo",0.25,-0.33,true)
		32:
			var speed: Vector2 = state.velocity
			pos = b+speed.limit_length(260)*0.27*i
			_fx("target",pos,pos,c,35)
			_fx("shot",pos+Vector2.UP*116,pos,f)
			_disc(pos,58,f,"blast",0.46)
		33:
			if i==0: _fx("beam",a,end,c)
			_ray(end.lerp(a,i/4.0),end.lerp(a,(i+1)/4.0),f,"shot",19)
		34:
			if i==0: _fx("scope",focus,focus,c,32)
			_disc(focus,45,f,"fire",0.12)
			_fx("flame",focus,focus+Vector2.UP*68,f)
		35:
			if i==0: _fx("beam",a,end,c,6,0.3)
			pos = b+d*(i-1)*62
			for h in [-1,1]:
				_fan(pos,s*h,113,0.38,3,f,"shot",0.60)
		36:
			if not _live(enemy):
				unit = _pick(b,235)
				if unit:
					state.target = unit.get_instance_id()
					focus = unit.global_position
			_fx("thread",origin,focus,c,4,0.46)
			for j in 3: _ray(origin+s*(j-1)*14,focus,f,"shot",11,1.0/9)
		37:
			_fx("shot",focus-d*26,focus+d*7,c,12)
			if i<6: _ray(origin+s*(i%2*2-1)*10,focus,f,"shot",11,0.11)
			else: _ray(focus-d*20,focus+d*138,c,"beam",19,0.42)
		38:
			if i<6: _fx("halo",focus,focus,f,112-17*i,0.115)
			else:
				_ray(focus+Vector2.UP*280,focus+Vector2.DOWN*16,f,"beam",16)
				_fx("laser",focus,focus,c,57)
		39:
			_fx("shot",focus+Vector2.UP*38,focus,c)
			_fx("arc",focus+Vector2.UP*67,focus,f)
			_disc(focus,90 if i%4==0 else 58,f,"halo",0.5 if i in [2,6] else 0.0,0,true)
		40:
			pos = focus+Vector2.UP*126+s*(i-1)*95
			if i==0: _fx("scope",focus,focus,c,38,0.4)
			_fx("shot",pos,focus,f,9)
			_disc(focus,37,f,"blast",0.34)
		42,47:
			var elec: bool = state.fx==47
			for j in 5:
				var normal := v.rotated(j*TAU/5)
				pos = origin+normal*81
				_fx("shot",pos-normal*9,pos,c)
				_fx("arc" if elec else "flame",pos,pos+normal.orthogonal()*21,f,4)
			_disc(origin,92,f,"halo",0.15,0,elec)
		43:
			pos = a.lerp(end,t)
			_ray(pos-s*92,pos+s*92,c,"thread",24,0.7)
			_fx("shot",pos-d*48,pos,f,10)
			for e in _near(pos,112):
				if absf((e.global_position-pos).dot(d))<35: _apply(e,0.3,e.global_position-d*12,36,false)
			if i==5: _disc(pos,90,f)
		44:
			_ray(origin,origin+d.rotated(0.13*sin(i*3.7))*266,c,"shot",15,0.23)
			if i%2==0:
				var nearest := INF
				for e in _near(origin,281):
					var diff: Vector2 = e.global_position-origin
					if diff.normalized().dot(d)<0.46 and diff.length()<nearest:
						unit = e
						nearest = diff.length()
				pos = unit.global_position if unit else focus
				_ray(origin,pos,f,"shot",15,0.34)
		45:
			if i==0: _ray(a,end,f,"beam",18,0.52)
			else: _ray(a+s*(i-2.5)*28,end,c,"shot",14,0.20)
		46:
			for j in range(-1,2):
				var angle := -0.87*cos(t*TAU)+j*0.2
				var muzzle := origin+d.rotated(j*TAU/3+i)*12
				_ray(muzzle,origin+d.rotated(angle)*326,f,"beam",11,0.15)
				_fx("flash",origin,muzzle,c)
		48:
			pos = b+s*(i-1.5)*65
			if i==0: _fx("thread",b-s*124,b+s*124,c,5,0.7)
			_fx("shot",pos+Vector2.UP*136,pos,f,10)
			_disc(pos,58,f,"blast",0.7)
		49:
			for h in [-1,1]: _fx("thread",a+s*h*58,end+s*h*58,c,4)
			var alt := 1 if i%2==0 else -1
			pos = a.lerp(end,i/4.0)+s*58*alt
			_ray(pos,a.lerp(end,(i+1)/4.0)-s*58*alt,f,"shot",18)
		50:
			for h in [-1,1]:
				pos = b+s*83*h*(1-t)
				_ray(pos-d*70,pos+d*70,c if i==0 else f,"flame",19,0.35)
			if i==5: _disc(b,49,f,"blast",0.5)
		51:
			if i==0:
				_fx("beam",a+d*58-s*102,a+d*58+s*102,c)
				_fan(a,d,87,1.06,7,f)
			else:
				for j in range(-3,4):
					_ray(a+d*58+s*j*29,end+s*j*29,c,"beam",12)
		52:
			if i==0: _fx("beam",a,end,c,6,0.58)
			pos = a.lerp(end,0.19+i*0.14)
			_ray(origin,pos,f,"shot",11,0.31)
			_ray(pos,pos+s*(1 if i%2 else -1)*142,f,"shot",23,0.58)
		53:
			if i==0: _ray(a,end,f,"shot",13,0.55)
			for h in [-1,1]:
				var offset: Vector2 = s*h*i*24
				_ray(a+offset,end+offset,c,"beam",15,0.50)
		54:
			for h in [-1,1]: _fx("thread",origin+s*h*12,focus+s*h*12,c,3,0.09)
			_ray(origin+s*(1 if i%2 else -1)*9,focus,f,"shot",10,0.125)
		55:
			for h in [-1,1]: _fx("beam",b+s*h*85-d*74,b+s*h*85+d*74,c)
			pos = b+d*74*(1-absf(t*4-2))
			_ray(pos-s*85,pos+s*85,f,"arc",19,0.33,0,true)
			if i==8:
				for h in [-1,1]: _ray(b+d*h*74-s*85,b+d*h*74+s*85,c,"beam",14,0.5)
		56:
			pos = b+v*94
			_fx("halo",b,b,c,94,0.14)
			_fx("spark",pos,pos,f,19)
			if i%2==0 and i<8: _fan(pos,-v,105,0.38,3,f,"shot",0.14)
			if i==8: _disc(b,77,f,"blast",0.55)
		57:
			if i==0:
				for h in [-1,1]: _fx("arc",a+s*h*25,end+s*h*25,c,6,0.32)
			else:
				_ray(a,end,f,"beam",21)
				for j in 5:
					pos = a.lerp(end,j/5.0)
					_ray(pos-s*55,pos+s*55,c,"arc",14,0.45)
		58:
			pos = origin-d*41
			unit = _pick(pos,235)
			var aim: Vector2 = unit.global_position if unit else focus
			_fx("halo",pos,pos,c,26,0.61)
			_fx("fire",pos,pos,f,19,0.61)
			_ray(pos,aim,f,"flame",23,0.4)
		59:
			if i==0:
				for j in 12:
					var normal := d.rotated(j*PI/6)
					_fx("shot",origin+normal*85,origin+normal*22,c)
			else:
				for j in 12:
					_ray(origin,origin+d.rotated(j*PI/6)*150,f,"shot",16,0.65,32)
				_disc(origin,120,c,"ring",0.45,38)
		60:
			pos = focus+Vector2.from_angle(i*TAU/3)*93
			_fx("halo",pos,pos,c,19)
			_fx("shot",origin,pos,f)
			_ray(pos,focus,c,"arc",12,0.34)
		61:
			if i==0:
				for j in 5: _fx("arc",b+d.rotated(j*TAU/5)*90,b,c,5,0.25)
			else:
				_fx("shot",origin,focus,f)
				_ray(focus+Vector2.UP*235,focus,c,"arc",20)
				_fx("laser",focus,focus,c,58)
		62:
			var normal := d.rotated((i-1)*0.65)
			pos = origin+normal*38
			_fx("halo",pos,pos,c,15)
			_fx("shot",origin,pos,f)
			_fan(pos,normal,234,0.31,5,c,"arc",0.65)
		63:
			pos = a.lerp(end,t)
			for h in [-1,1]: _fx("halo",pos+s*h*107,pos+s*h*107,c,16)
			_ray(pos-s*107,pos+s*107,f,"beam",23,0.75)
		64:
			if i==0: _fx("blast",b,b,f,123,0.3)
			for j in 8:
				var normal := d.rotated(j*TAU/8)
				_fx("shot",b+normal*139*(1-t),b+normal*111*(1-t),f)
			_disc(b,132-103*t,c,"halo",0.15,-0.33)
			if i==5: _disc(b,61,f,"blast",0.65)
		65:
			pos = focus+Vector2.UP*88
			if i==0: _fx("shell",a,pos,c,9,0.17)
			else:
				_fx("shot",origin,pos,f)
				_fan(pos,Vector2.DOWN,106,0.21,5,c,"shot",0.30)
		66:
			pos = b
			_disc(pos,118-106*t,f,"halo",0.56,0,false,88-106*t)
			for j in 7:
				var normal := d.rotated(j*TAU/7)
				_fx("fire",pos+normal*(118-106*t),pos,f,18)
			if i==6: _disc(pos,48,c,"blast",0.6)
		67:
			pos = end+Vector2.UP*38
			_fx("blast",pos,pos,c,45)
			_fan(pos,pos.direction_to(a),a.distance_to(end)+45,0.47,7,f,"shot",0.56)
		68:
			pos = end.lerp(a,0.09+i*0.19)
			if i==0:
				for j in 5:
					var mine := end.lerp(a,0.09+j*0.19)
					_fx("mine",mine,mine,c,13,0.15+j*0.16)
			_fx("shot",origin,pos,f)
			_disc(pos,51,c,"blast",0.7)
		69:
			if i==0:
				_fx("shot",origin,b,f)
				for h in [-1,1]: _fx("shell",b,b+s*h*49,c,7,0.15)
			else:
				for h in [-1,1]:
					pos = b+s*h*49
					_fan(pos,s*h,116,0.8,5,c,"shot",1,41)
					_disc(pos,47,c,"blast",0.65,32)
		70:
			pos = b+Vector2.UP*(77 if i<5 else 8)
			_fx("shot",origin,pos,f)
			if i<5: _fan(pos,Vector2.DOWN,102,0.34,4,c,"shot",0.044)
			else: _disc(b,50,c,"blast",0.43)
		71:
			var normal := d.rotated(t*PI)
			_fx("shatter",b,b,c,26)
			_ray(b-normal*143,b+normal*143,f,"beam",12,0.28)
		72:
			if i==0:
				for j in 8:
					pos = b+d.rotated(j*PI/4)*118
					_fx("spark",pos,pos,c,25,0.42)
			_disc(b,33+44*(i%3),f,"halo",0.55,35,i%3==2,44*(i%3)-19)
