extends Control
## 메뉴와 전투 화면에 공통으로 쓰는 선화. 게임 난수와 독립적인 화면 좌표만 사용한다.
const GOLD := Color("e8b65c")
const LIGHT := Color("fff0d2")
const INK := Color("171316")
const GOOD := Color("78dcc1")
const BAD := Color("ed7160")
const GLYPHS := {
	"priest":"M12 1L20 6L22 18L16 22H8L2 18L4 6ZM6 11L12 6L18 11L16 17L12 20L8 17ZM9 12L11 13M15 12L13 13",
	"pilgrim":"M12 2Q4 2 4 14L2 21L12 18L22 21L20 14Q20 2 12 2ZM7 11Q12 6 17 11L12 16ZM11 12H13",
	"guard":"M3 6L12 1L21 6V16L16 21V12L19 9H5L8 12V21L3 16ZM12 4V22",
	"bomber":"M12 6L18 10V16L12 22L6 16V10ZM12 2V4M2 5L5 7M22 5L19 7M8 12L12 14L16 12M2 18L5 17M19 17L22 18",
	"zealot":"M12 1L20 7L17 19L12 23L7 19L4 7ZM7 8L11 11M17 8L13 11M10 18L12 15L14 18M4 12L1 8M20 12L23 8",
	"grounded":"M8 14L5 17A5 5 0 0 0 12 24L16 20M16 10L20 6A5 5 0 0 0 13 0L9 4M6 7L1 5M10 10L7 13M14 14L17 11M18 17L23 19",
	"fragile":"M12 22L2 12Q-1 1 8 3L12 6L16 3Q25 1 22 12ZM12 6L9 11L14 13L11 17",
	"last":"M8 19V8L12 2L16 8V19ZM8 10H16M7 22H17",
	"solo":"M2 6H22V11H11L9 20H3L6 11H2ZM11 15H15L16 11M5 8H9",
	"silent":"M2 12L9 8L12 9L15 8L22 12Q12 23 2 12ZM3 12H21M4 21L20 3",
	"blood":"M12 2Q4 12 5 16A7 7 0 0 0 19 16Q20 12 12 2ZM9 15L12 18M12 10V16",
	"march":"M6 3H15L13 12L21 16V20H3V16L6 12ZM4 16H20M10 7H14M9 10H13",
	"fortune":"M2 6L12 1L22 6V17L12 23L2 17ZM2 6L12 11L22 6M12 11V22M6 11V12M9 16V17M17 13V14M12 5V6",
	"endless":"M5 2H19L18 7L8 16L6 22H18L16 16L6 7ZM7 6H17M10 19H14",
	"rush":"M2 2L8 7L12 4L16 7L22 2L20 16L12 22L4 16ZM6 11L10 13M14 13L18 11M10 17H14",
	"daily":"M2 5H22V22H2ZM2 9H22M7 2V6M17 2V6M12 12L13 14L16 15L13 16L12 19L11 16L8 15L11 14Z",
	"rise":"M2 21H22M5 18H19M8 15H16M12 2V4M4 5L6 7M20 5L18 7M8 12A4 4 0 0 1 16 12",
	"normal":"M9 8L8 5L12 1L16 5L15 8L20 20L12 18L4 21ZM8 9L3 7L1 9M10 6H14M10 19L9 23M14 19L15 23",
	"challenge":"M12 1L15 6L21 4L19 10L23 13L18 16L19 22L12 19L5 22L6 16L1 13L5 10L3 4L9 6ZM8 12A4 4 0 1 0 16 12A4 4 0 1 0 8 12",
	"lock":"M5 10H19V21H5ZM8 10V7A4 4 0 0 1 16 7V10M12 14V17",
	"shield":"M3 5L12 2L21 5L19 16L12 22L5 16ZM12 5V18",
	"speed":"M3 5L10 12L3 19M12 5L19 12L12 19",
	"storm":"M2 7H13Q18 1 21 7L19 11H5M1 15H16L19 18L16 22H12",
	"bolt":"M15 1L4 14H11L9 23L20 10H13Z",
}
static var textures := {}
var kind: String
var clock := 0.0
var tint := GOLD
var reward := false


static func cause_icon(cause: String) -> Texture2D:
	var shape := {
		"피의 계약":"blood","제단":"challenge","끝없는 행진":"march","폭격":"bomber","끌어당기기":"priest",
		"순례 신도":"pilgrim","견인 사제":"priest","중장 신도":"guard","폭격 사제":"bomber","돌진 광신도":"zealot"
	}
	return icon(shape.get(cause,"rush"))


static func icon(key: String) -> Texture2D:
	if not textures.has(key):
		var src := '<svg xmlns="http://www.w3.org/2000/svg" width="96" height="96" viewBox="-2 -2 28 28"><path fill="none" stroke="white" stroke-width="1.65" stroke-linejoin="round" stroke-linecap="round" d="%s"/></svg>'
		var img := Image.new()
		img.load_svg_from_string(src % GLYPHS[key])
		textures[key] = ImageTexture.create_from_image(img)
	return textures[key]


static func place(parent: Control, key: String, height := 0, color := GOLD) -> Control:
	var item = new()
	item.kind = key
	item.tint = color
	item.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(item)
	if height:
		item.custom_minimum_size.y = height
	else:
		item.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	item.set_process(key in ["wind","silver","gold","prism","blessing","ascent","win","loss"])
	return item


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not Loadout.options.motion or Loadout.options.low:
		return
	clock += delta
	if kind in ["win","loss","ascent"] and clock > 1.1:
		return
	queue_redraw()


func sun(p: Vector2,r: float,c: Color) -> void:
	draw_circle(p,r,c)
	draw_arc(p,r*1.26,0,TAU,64,c,1.2,true)
	for i in 16:
		var dir := Vector2.from_angle(i*TAU/16)
		draw_line(p+dir*r*1.42,p+dir*r*(1.7 if i%2 else 2.15),c,1.5,true)


func _draw() -> void:
	var p := size*0.5
	match kind:
		"wind":
			_wind_details()
			for i in 58:
				var at := Vector2(fposmod(i*131.9+clock*(11+i%9*4),size.x),size.y*(0.25+fmod(i*0.347,0.7))+sin(i+clock)*7)
				draw_line(at,at+Vector2(2+i%5,0),Color(LIGHT,0.32+0.2*sin(i+clock)),1+i%2)
		"seal":
			sun(p,10,LIGHT)
			for side in [-1,1]:
				draw_line(p+Vector2(side*30,0),p+Vector2(side*184,0),LIGHT,1.4)
				draw_circle(p+Vector2(side*184,0),2.5,LIGHT)
		"ascent":
			sun(Vector2(size.x-45,42),18+2*sin(clock*PI),GOLD)
			for i in 10:
				var at := Vector2(26+i*44,340-i*28)
				var done: bool = Loadout.ASCENSIONS[i] in Loadout.completed
				var color := GOLD if done else Color("977a66")
				draw_rect(Rect2(at+Vector2(-21,22),Vector2(44,size.y-at.y-22)),Color(color,0.09))
				draw_line(at+Vector2(-21,22),at+Vector2(22,22),color,2)
				if i < 9:
					draw_line(at+Vector2(22,22),at+Vector2(22,-6),color,2)
				if not done:
					for j in 5:
						draw_circle(at+Vector2(0,48+j*12),32,Color(LIGHT,0.023))
		"win","loss":
			_landscape(kind=="win")
		_:
			for i in 8:
				draw_circle(p,53-i*4,Color(tint,0.034))
			draw_arc(p,44,0,TAU,64,tint,1.4,true)
			if kind=="blessing":
				sun(p,28,Color(tint,0.58))
			for i in 8:
				var dir := Vector2.from_angle(i*PI/4+clock*0.16)
				var c := tint.lerp(Color("80eef5"),0.5+0.5*sin(clock+i)) if kind=="prism" else tint
				draw_line(p+dir*47,p+dir*(52 if i%2 else 57),c,2,true)
			if kind=="gold":
				draw_arc(p,45,clock*2,clock*2+0.54,16,LIGHT,3,true)


func _wind_details() -> void:
	# Dawn uses centered aspect-cover. Draw loose strands at its original landmarks.
	var factor := maxf(size.x/1280.0,size.y/720.0)
	draw_set_transform((size-Vector2(1280,720)*factor)/2,0,Vector2.ONE*factor)
	for i in 3:
		var pts := PackedVector2Array()
		for j in 19:
			var u := j/18.0
			pts.append(Vector2(270-41*u,422+i*4+6*u*sin(5*u-clock*2.5+i*0.7)))
		draw_polyline(pts,Color("52201d99"),1.15,true)
	for i in 2:
		var pts := PackedVector2Array()
		for j in 30:
			var u := j/29.0
			var y := lerpf(456,450+i*38,u)+u*6*sin(7*u-clock*2.3)
			pts.append(Vector2(244-u*109,y))
		draw_polyline(pts,Color("9f1b17ac"),1.8,true)
	draw_set_transform(Vector2.ZERO)


func _landscape(won: bool) -> void:
	var w := size.x
	var h := size.y
	var c := GOLD if won else BAD
	for i in 24:
		draw_rect(Rect2(0,i*h/24,w,h/24+1),INK.lerp(c,0.18+i*0.029))
	var x := w*0.72
	var t := ease(minf(1,clock),0.3) if Loadout.options.motion and not Loadout.options.low else 1.0
	sun(Vector2(x,h*(0.57+(-0.20 if won else 0.07)*t)),h*0.23,LIGHT)
	for i in 3:
		var pts := PackedVector2Array([Vector2(0,h)])
		for j in 61:
			var u := j/60.0
			var y := 0.73+0.067*i+0.065*sin(14*u+i*2)-0.14*maxf(0,1-absf(u-0.72)*6)
			pts.append(Vector2(w*u,h*y))
		pts.append(size)
		draw_colored_polygon(pts,c.lerp(INK,0.46+i*0.26))
	if won and reward and t<1:
		for i in 21:
			var spark := Vector2(x+sin(i*14.0)*(50+t*101),h*(0.92-t*(0.47+0.03*(i%15))))
			draw_line(spark,spark+Vector2.DOWN*6,Color(LIGHT,1-t),2)
	var foot := Vector2(x,h*0.74)
	if won:
		draw_circle(foot+Vector2(0,-28),6,INK)
		draw_colored_polygon(PackedVector2Array([foot+Vector2(-4,-24),foot+Vector2(4,-24),foot+Vector2(12,4),foot+Vector2(-13,6)]),INK)
		draw_polyline(PackedVector2Array([foot+Vector2(4,-23),foot+Vector2(-14,-24),foot+Vector2(-27,-18),foot+Vector2(-43,-20)]),Color("ad3028"),4,true)
	else:
		draw_line(foot+Vector2(-17,3),foot+Vector2(12,-22),INK,6,true)
		draw_line(foot+Vector2(3,-12),foot+Vector2(9,-5),INK,4,true)
		draw_colored_polygon(PackedVector2Array([foot+Vector2(-9,-6),foot+Vector2(-38,4),foot+Vector2(5,10)]),Color("972e24"))
	draw_rect(Rect2(Vector2.ZERO,size),Color(GOLD,0.65),false,1)
