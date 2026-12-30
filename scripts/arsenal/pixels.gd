extends RefCounted
## 적 조준선보다 낮은 층에서 2~5px 격자로 그린다.
const Ink := preload("res://scripts/pixel_ink.gd")
const EDGE := Color("25182d")
const WHITE := Color("fff9d9")


static func draw_combat(c: Node2D, combat) -> void:
	var offset := c.global_position
	var frame := int(combat.now*14)
	var palette: Dictionary = combat.COLORS
	for field in combat.fields:
		var at: Vector2 = field.at-offset
		var color: Color = palette["shock" if field.charged > combat.now else field.kind]
		var fade := clampf((field.end-combat.now)*3,0,1)
		Ink.fill(c,at,field.r,Color(color,0.19*fade),6)
		Ink.arc(c,at,field.r,Color(color,0.68*fade),4,0,TAU,true)
		for i in 7:
			var pt: Vector2 = at+Vector2.from_angle(i*2.4)*field.r*(i+2)*0.095
			var shift := (i*5+frame)%8
			match field.kind:
				"fire":
					flame(c,pt,shift)
				"poison":
					Ink.dot(c,pt-Vector2(0,shift*2),Color(color,0.72),7-shift/2.0)
				"ice":
					Ink.line(c,pt,pt+Vector2(7,-7),Color(WHITE,0.6),3)
				_:
					if field.charged > combat.now:
						zigzag(c,pt,pt+Vector2(19,-4),frame)
					else:
						Ink.line(c,pt,pt+Vector2(shift+4,0),Color(color,0.8),3)
	for e in combat.states:
		if not combat.valid(e):
			continue
		var s: Dictionary = combat.states[e]
		var at: Vector2 = e.global_position-offset
		if e.elemental_frozen > 0:
			for x in [-12,0,12]:
				var point := at+Vector2(x,12)
				var top := point-Vector2(-4,34 if x == 0 else 21)
				Ink.line(c,point,top,Color("2583baa0"),11)
				Ink.line(c,point+Vector2(-4,0),top,Color("b8ffff"),4)
				Ink.dot(c,top,WHITE,5)
		var dx := -8
		for k in ["oil","fire","shock","poison"]:
			if s[k] > combat.now:
				var center := at+Vector2(dx,-23)
				Ink.dot(c,center,EDGE,9)
				Ink.dot(c,center,palette[k],6)
				if k == "fire":
					flame(c,center,(frame+dx)%6)
				dx += 9
	if not combat.wire.is_empty():
		var tip: Vector2 = combat.wire.at-offset
		var kind: String = combat.wire.kind
		Ink.line(c,Vector2.ZERO,tip,EDGE,8)
		Ink.line(c,Vector2.ZERO,tip,palette[kind],4)
		if kind == "shock":
			zigzag(c,Vector2.ZERO,tip,frame)
		else:
			for i in range(0,int(tip.length()),14):
				var here := tip.normalized()*i
				if kind == "fire":
					flame(c,here,(frame+i)%8)
				else:
					Ink.dot(c,here+Vector2(0,3),Color("8060be"),5)
		for angle in [-0.6,0.6]:
			Ink.line(c,tip,tip-tip.normalized().rotated(angle)*12,WHITE,4)
	for b in combat.bombs:
		var at: Vector2 = b.at-offset
		var color: Color = palette.ice if b.frozen else palette.bomb
		Ink.arc(c,at,b.r,Color(color,0.42),3,0,TAU,true)
		Ink.dot(c,at,EDGE,20)
		Ink.dot(c,at,color,14)
		Ink.dot(c,at,EDGE,8)
		Ink.line(c,at+Vector2(-10,-14),at+Vector2(-10+20*b.fuse/1.6,-14),color,3)
		if not b.frozen and frame%2:
			Ink.dot(c,at,WHITE,5)
	for d in combat.discs:
		var at: Vector2 = d.at-offset
		var radius := 24.0 if d.w.mods.has("wheel") else 14.0
		var color: Color = palette.physical if d.back and d.w.mods.has("blade") else palette.fire
		Ink.arc(c,at,radius,EDGE,8)
		Ink.arc(c,at,radius,color,5)
		for i in 3:
			Ink.arc(c,at,radius-4,WHITE,3,frame*0.7+i*TAU/3,0.85)
	for line in combat.traces:
		var a: Vector2 = line.a-offset
		var b: Vector2 = line.b-offset
		var u: float = clampf((line.end-combat.now)/line.life,0,1)
		var size: float = line.size
		match line.kind:
			"burst","ice_burst","shield":
				var color: Color = palette.fire if line.kind == "burst" else palette.ice
				Ink.arc(c,a,size*(1-u*u),Color(color,u),6)
				Ink.arc(c,a,size*(1-u*u)*0.78,Color(WHITE,u),4,0,TAU,true)
			"swing":
				var axis := (b-a).angle()
				Ink.arc(c,a,a.distance_to(b)*(1-u*0.3),Color(palette.physical,u),8,axis-size,size*2)
				Ink.arc(c,a,a.distance_to(b)*(1-u*0.3)-6,Color(WHITE,u),4,axis-size,size*2)
			"spray":
				for i in 30:
					var dir := (b-a).rotated(sin(i*8.3)*size)
					var point := a+dir*(1-u*0.75)*((i%7+5)/11.0)
					Ink.dot(c,point,Color(WHITE if i%3 == 0 else palette.ice,u),4+(i%3)*3)
			"shock":
				zigzag(c,a,b,frame)
			_:
				var col: Color = palette[line.kind]
				Ink.line(c,a,b,Color(col,0.28*u),size+5)
				Ink.line(c,a,b,Color(col,0.55+0.45*u),size)
				Ink.line(c,a,b,Color(WHITE,u),2)
				Ink.dot(c,b,WHITE,7)


static func flame(c: Node2D, at: Vector2, phase: int) -> void:
	Ink.dot(c,at,Color("d7402a"),9)
	Ink.line(c,at,at+Vector2(phase-3,-5-phase),Color("ff903b"),6)
	Ink.dot(c,at,Color("fff490"),4)


static func zigzag(c: Node2D, a: Vector2, b: Vector2, frame: int) -> void:
	var n := maxi(3,ceili(a.distance_to(b)/15))
	var from := a
	for i in range(1,n+1):
		var to := a.lerp(b,float(i)/n)
		if i < n:
			to += (b-a).normalized().orthogonal()*sin(i*2.9+frame*1.6)*6
		Ink.line(c,from,to,Color("48caff"),5)
		Ink.line(c,from,to,Color("eaffff"),2)
		from = to
