extends RefCounted
## 메인 화면의 모래빛 옷과 붉은 스카프를 전투 격자에 맞춰 그린다.
const INK := Color("21132d")
const BASE := {
	"#": INK, "h": Color("41213b"), "H": Color("6e3343"), "R": Color("ad5c50"),
	"f": Color("ae5343"), "t": Color("f0965a"), "T": Color("ffce8c"), "w": Color("fff4cb"),
	"b": Color("6a3848"), "B": Color("bd6842"), "y": Color("ffce65"),
}
# 겉옷 그림자와 밝은 면, 스카프의 그림자와 밝은 면
const CLOTH := {
	"": ["904956","eb974f","ffdb8d","9b1838","e33543","ff8455"],
	"rise_7": ["24628b","48bbd1","b8fffb","3148ac","4b91fa","91edff"],
	"rise_9": ["77422f","d37530","ffbf45","513553","9c5362","ffb35d"],
	"blood": ["822344","da2744","ff6f62","6e1a3f","de0f42","ff9674"],
}
const HEAD := [
	"....######...",
	"..##HHHHhh##.",
	".#HRHHhhHhh#.",
	"#HHHhhHHhhhhh",
	"#HHhhHhhhhhh#",
	"#hhhHHhh#h#h#",
	"#hhhhh#tt#tt#",
	".#h#hhTw#TT##",
	".#hf#tTT#TT#.",
	"..##ftTTTtt#.",
]
const BODY := [
	"..#rrSssrrr#.",
	".#sSSSssssr#.",
	".#rrrssrrrY#.",
	"#DoY#rrr#Yo#.",
	"#YYo#oYo#Dt#.",
	"#Yoo#ooo#Dt#.",
	".#t#bbbybb#..",
	".##oDooYYo#..",
	".#oYYooDDo#..",
	".#DDDD####...",
]
const BOOT := ["#bb#", "#bBB#", "#####" ]
const TAIL := ["..##rr#","#rssSS#","##rrr#.",".###..."]


static func _stamp(image: Image, rows: Array, origin: Vector2i, palette: Dictionary) -> void:
	for y in rows.size():
		var row: String = rows[y]
		for x in row.length():
			if row[x] != ".":
				image.set_pixel(origin.x+x,origin.y+y,palette[row[x]])


static func _pose(palette: Dictionary, index: int, walking: bool) -> Texture2D:
	var image := Image.create_empty(26,26,false,Image.FORMAT_RGBA8)
	var step: int = [0,1,2,0,-1,-2][index] if walking else 0
	var lift := 1 if walking and index in [1,4] else 0
	var wave: int = [0,-1,-1,0,1,1][index]
	var bob := lift if walking else int(index > 2)
	image.fill_rect(Rect2i(6,21,15,2),Color("24173576"))
	image.fill_rect(Rect2i(8,23,11,1),Color("24173545"))
	_stamp(image,BOOT,Vector2i(9-step,20-int(step<0)),palette)
	_stamp(image,BOOT,Vector2i(15+step,20-int(step>0)),palette)
	_stamp(image,TAIL,Vector2i(1,11+wave),palette)
	_stamp(image,BODY,Vector2i(8,11-lift),palette)
	_stamp(image,HEAD,Vector2i(8,2-bob),palette)
	# 얇은 외곽선을 더해 밝은 모래와 어두운 지면에서 모두 윤곽이 보이게 한다.
	var mask := image.duplicate()
	for y in range(1,25):
		for x in range(1,25):
			if mask.get_pixel(x,y).a < 1:
				continue
			for offset in [Vector2i.UP,Vector2i.DOWN,Vector2i.LEFT,Vector2i.RIGHT]:
				if mask.get_pixel(x+offset.x,y+offset.y).a < 1:
					image.set_pixel(x+offset.x,y+offset.y,INK)
	return ImageTexture.create_from_image(image)


static func frames(costume: String) -> SpriteFrames:
	var palette := BASE.duplicate()
	var tones: Array = CLOTH.get(costume,CLOTH[""])
	for i in 6:
		palette["DoYrsS"[i]] = Color(tones[i])
	var sheet := SpriteFrames.new()
	sheet.remove_animation("default")
	for state in ["idle","walk"]:
		var walking: bool = state == "walk"
		sheet.add_animation(state)
		sheet.set_animation_speed(state,13 if walking else 4)
		sheet.set_animation_loop(state,true)
		for i in 6:
			sheet.add_frame(state,_pose(palette,i,walking))
	return sheet
