extends Node2D
## 작은 도트, 계단형 선, 가산 광원 대신 명암 3단계를 쓴다. 경고는 이펙트 예산에서 제외한다.
const Ink := preload("res://scripts/pixel_ink.gd")
const WHITE := Color("fff5ce")
const INK := Color("331d36")
const WARN := ["danger","mine","target","scope","air","shell"]
const MINOR := ["tail","streak","burst","spark","flash"]
var jobs: Array[Dictionary] = []
var serial := 0


func _ready() -> void:
	z_index = 9
	set_process(false)


func emit_fx(kind: String, at: Vector2, end: Vector2, tint: Color, radius: float, life: float, extra: float, joint: bool) -> void:
	var critical := kind in WARN
	var limit := 50 if Loadout.options.low else 160
	if not critical and not joint and jobs.size() >= (limit/2 if kind in MINOR else limit):
		return
	if not critical and not joint and kind in MINOR and not Loadout.options.motion:
		return
	serial += 1
	jobs.append({"kind":kind,"a":at,"b":end,"col":tint,"r":radius,"age":0.0,"life":maxf(life,0.06),"extra":extra,"id":serial,"joint":joint})
	set_process(true)
	queue_redraw()


func _process(delta: float) -> void:
	if not Game.running:
		return
	for i in range(jobs.size()-1,-1,-1):
		var j := jobs[i]
		j.age += delta
		if j.age >= j.life:
			jobs.remove_at(i)
	set_process(not jobs.is_empty())
	queue_redraw()


func _draw() -> void:
	var viewport := get_viewport_rect().grow(32)
	var cx := get_canvas_transform()
	for job in jobs:
		if viewport.intersects(Rect2(cx*job.a,cx*job.b-cx*job.a).abs().grow(job.r*1.5+94)):
			_paint(job)


func _paint(j: Dictionary) -> void:
	var a: Vector2 = j.a
	var b: Vector2 = j.b
	var d := a.direction_to(b)
	var side := d.orthogonal()
	var r: float = j.r
	var t := clampf(floorf(j.age/j.life*9.0)/9.0,0,1)
	var motion := bool(Loadout.options.motion)
	var frame := int(j.age*16.0) if motion else 0
	var col: Color = j.col
	var alpha := float(Loadout.options.opacity)
	if j.kind in WARN:
		alpha = maxf(0.72,alpha)
	if alpha <= 0.001:
		return
	var light := WHITE.lerp(col,0.18)
	var dark := col.lerp(INK,0.48)
	col.a *= alpha
	dark.a = col.a*0.85
	light.a = col.a
	var k := 1.0-t
	var u := 1.0-k*k
	var seed: int = j.id
	match j.kind:
		"tail","streak":
			col.a *= k*0.55
			Ink.line(self,a,b,col,maxf(2,roundf(r*k*0.6)))
			if j.kind == "streak":
				Ink.line(self,a.lerp(b,0.45),b,light,2)
		"flash","spark","burst","shatter":
			if j.kind == "flash":
				Ink.line(self,a,a.lerp(b,k),col,6)
				for sign_dir in [-1,1]:
					Ink.line(self,a,a+(d+side*sign_dir)*10*k,light,3)
				Ink.dot(self,a+d*6,light,8*k)
				return
			var n := clampi(int(j.extra),4,14) if j.kind=="burst" else 6
			if Loadout.options.low: n = 4
			for i in n:
				var v := Vector2.from_angle(i*TAU/n+seed*0.73)
				var p := a+v*(0.6+0.15*((i+seed)%4))*r*u
				Ink.line(self,p,p+v*minf(12,r*0.36)*k,light if i%3==0 else col,3)
				if j.kind=="shatter":
					Ink.line(self,p,p+v.orthogonal()*8,col,3)
		"nuke":
			# 충격파의 바깥 경계가 실제 피해 반경에 닿는다.
			var front := r*minf(1.0,u*1.25) if motion else r
			col.a *= k
			light.a *= k
			Ink.arc(self,a,front,col,10)
			Ink.arc(self,a,front*0.94,light,5)
			if Loadout.options.flash:
				Ink.fill(self,a,front,Color(col,0.12*col.a),8)
			for i in (8 if Loadout.options.low else 18):
				var axis := Vector2.from_angle(i*2.4)
				var pos := a+axis*front*(0.43+0.17*(i%3))
				Ink.line(self,pos,pos+axis*26*k,light,6)
				Ink.dot(self,pos,col,18*k)
			# 충격파 안쪽에 위로 끓어오르는 화염 기둥과 두 번째 불고리.
			Ink.arc(self,a,front*0.76,col,6,0,TAU,true)
			for i in (6 if Loadout.options.low else 14):
				var axis := Vector2.from_angle(i*2.4+seed)
				var pos := a+axis*front*(0.35+0.12*(i%4))
				var size := (24+i%5*4)*k
				pos.y -= 24*u if motion else 0
				Ink.dot(self,pos,Color("c53a29",0.58*col.a),size)
				Ink.dot(self,pos+Vector2.UP*size*0.4,col,size*0.77)
				Ink.dot(self,pos+Vector2.UP*size*0.6,light,size*0.4)
			Ink.arc(self,a,r*0.25*k,light,8)
		"ring","halo","laser":
			var rad := r*(0.42+0.58*u) if motion and j.kind=="ring" else r
			col.a *= 1.0-t*0.68
			Ink.arc(self,a,rad,col,4.0,0,TAU,j.kind!="halo")
			if j.kind=="laser":
				Ink.line(self,a+Vector2.UP*r,a+Vector2.DOWN*r,light,6*k+2)
				for i in 4:
					var axis := Vector2.from_angle(PI*0.5*i)
					Ink.line(self,a+axis*r*u,a+axis*(r*u+15*k),light,4)
		"target","scope","danger","air","mine":
			if j.kind=="danger":
				dark = Color("8523a8")
				Ink.fill(self,a,r,Color(0.4,0.02,0.38,0.25))
			Ink.arc(self,a,r,dark,5)
			Ink.arc(self,a,r,col,3,-PI/2,TAU*maxf(0.04,t))
			for i in 4:
				var axis := Vector2.from_angle(i*PI/2+(PI/4 if j.kind in ["air","danger"] else 0.0))
				Ink.line(self,a+axis*(r+5),a+axis*(r*0.52),light,3)
			if j.kind=="mine":
				Ink.dot(self,a,INK,18)
				Ink.dot(self,a,dark,14)
				Ink.dot(self,a,light if frame%3==0 else col,6)
			elif j.kind=="scope":
				Ink.arc(self,a,r*0.55*k+5,light,2)
			else:
				Ink.dot(self,a,light,5)
		"shell":
			var at := a.lerp(b,t)+Vector2.UP*sin(t*PI)*minf(95.0,32+a.distance_to(b)*0.24)
			Ink.line(self,at-d*17,at,col,4)
			Ink.dot(self,at,INK,14)
			Ink.dot(self,at,col,10)
			Ink.dot(self,at-Vector2(2,2),light,4)
		"blast","fire","cone","vortex":
			var n := 9 if Loadout.options.low else clampi(int(r/6)+7,10,23)
			if j.kind=="blast":
				Ink.arc(self,a,maxf(6,r*(0.3+u*0.7)),col,4,0,TAU,true)
				if t<0.45:
					Ink.fill(self,a,r*0.45*k,Color(light.r,light.g,light.b,0.45*alpha))
			for i in n:
				var f := float(i+1)/n
				var angle := i*2.4+seed*1.57
				var s := 0.7+0.15*((seed+frame+i*2)%4)
				var at := a+Vector2.from_angle(angle)*r*sqrt(f)*0.83
				var w := clampf(r*0.16,6,16)*s
				if j.kind=="blast":
					at = a+Vector2.from_angle(angle)*r*sqrt(f)*u
					w *= k*1.7
				if j.kind=="cone":
					at = a+d.rotated(sin(angle)*j.extra)*r*sqrt(f)*(0.7+0.3*u)
					w *= 1.1-0.4*t
				if j.kind=="vortex":
					at = a+Vector2(cos(angle+frame)*r*sqrt(f),r*(0.55-f)+sin(angle+frame)*9)
				Ink.dot(self,at,dark,w+4)
				Ink.dot(self,at+Vector2.UP*w*0.38,col,w)
				if i%3!=0: Ink.dot(self,at+Vector2.UP*w*0.68,light,0.55*w)
				if i%4==0: Ink.dot(self,at+Vector2.UP*(w+frame%4*4),col,4)
		"beam","shot","arc","thread","flame":
			var width := clampf(roundf(r*(1.0-t*0.45)),3,14)
			var n := clampi(ceili(a.distance_to(b)/27.0),2,20) if j.kind=="arc" else 1
			var next := a
			for i in n:
				var start := next
				next = a.lerp(b,float(i+1)/n)
				if i < n-1:
					next += side*(6+3*((seed+frame+i)%3))*(1 if i%2==0 else -1)
				Ink.line(self,start,next,dark,width+3)
				Ink.line(self,start,next,col,width)
				if j.kind not in ["thread","shot"] or width>5:
					Ink.line(self,start,next,light,maxf(2,roundf(width*0.42)))
			if j.kind=="shot":
				Ink.line(self,a.lerp(b,maxf(0,u-0.28)),a.lerp(b,u),light,4)
			if j.kind=="flame":
				for i in 12:
					var p := a.lerp(b,i/12.0)
					Ink.line(self,p,p+Vector2.UP*(6+((i*7+frame)%5)*4),col,6)
					Ink.dot(self,p,light,5)
			if j.joint:
				Ink.dot(self,b,light,6)
