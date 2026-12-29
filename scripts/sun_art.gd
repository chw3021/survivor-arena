extends Control
## 게임 난수와 독립적인 픽셀 장식과 공유 아이콘.
const GOLD := Color("ffc454")
const LIGHT := Color("fff4da")
const INK := Color("171224")
const GOOD := Color("78e6be")
const BAD := Color("ff675a")

# 각 행의 비트가 12칸짜리 단색 아이콘의 픽셀이다.
const GLYPHS := {
	"grounded": [0x00e,0x81b,0x433,0x226,0x010,0x0c8,0x130,0x080,0x644,0xcc2,0xd81,0x700],
	"fragile": [0x000,0x39c,0x7be,0xf7f,0xeff,0xf3f,0xfdf,0x7be,0x37c,0x1f8,0x0f0,0x060],
	"last": [0x060,0x0f0,0x0f0,0x1f8,0x1f8,0x1f8,0x108,0x1f8,0x1f8,0x1f8,0x000,0x1f8],
	"solo": [0x000,0x200,0xfff,0xfff,0xffe,0x650,0x660,0xe00,0xe00,0xe00,0,0],
	"silent": [0x006,0x00c,0x018,0x3fc,0x6e6,0xdfb,0xbfd,0x766,0x3fc,0x300,0x600,0],
	"blood": [0x060,0x060,0x0f0,0x0f0,0x1f8,0x3fc,0x37c,0x37c,0x3bc,0x3fc,0x1f8,0x0f0],
	"march": [0x7f0,0x3f0,0x390,0x3f0,0x390,0x3f0,0x3f8,0x7fe,0x7ff,0x7ff,0x000,0x77f],
	"fortune": [0x000,0x3fc,0x7fe,0x666,0x666,0x79e,0x79e,0x666,0x666,0x7fe,0x3fc,0],
	"speed": [0,0xc60,0xe70,0x738,0x39c,0x1ce,0x1ce,0x39c,0x738,0xe70,0xc60,0],
	"storm": [0x00e,0x01b,0x003,0x7fe,0,0xff0,0,0x7fe,0x003,0x01b,0x00e,0],
	"bolt": [0x01e,0x03c,0x078,0x0f0,0x1e0,0x3fe,0x7fc,0x078,0x0f0,0x0e0,0x0c0,0x080],
}
const PALETTE := {
	"k":"180e23", "b":"4e2441", "r":"b42237", "R":"ff4b36", "o":"e97630",
	"y":"ffbd42", "w":"fff4ba", "g":"9d8597", "s":"e0c5af", "t":"45afaf", "T":"9fffe6",
}
const SPRITES := {
	"endless":[
		"..kkkkkkkkkkkk..","..ywwwwwwwwwwy..","..booooooooob...","...gTTTTTTTg....",
		"...g.ttttt.g....","....g.ttt.g.....",".....s.t.s......","......sts.......",
		"......sts.......",".....s.t.s......","....g..t..g.....","...g..tTt..g....",
		"...gttTTTttg....","..booooooooob...","..ywwwwwwwwwwy..","..kkkkkkkkkkkk.."],
	"daily":[
		"................","....ss....ss....",".RRRssRRRRssRRR.",".RrrggrrrrggrrR.",
		".rrrrrrrrrrrrrr.",".bssssssssssssb.",".bwkkkkkkkkkkgb.",".bwkkkkyykkkkgb.",
		".bwkkkkyykkkkgb.",".bwkkyyyyyykkgb.",".bwkyywwwwyykgb.",".bwkkyyyyyykkgb.",
		".bwkkkkyykkkkgb.",".bwwwwwwwwwwwwb.",".bggggggggggggb.","................"],

	"normal":[
		".......kkkkk....","......kooooyk...",".....kroorroyk..",".....krrbbbrok..",
		".....kbbkwkbok..","....kkbbkwkbrk..",".kkk.krrbbrrk...","kRRRkRRRRrok....",
		"krkkrrkrrrrok...",".k..kkrobrook...","....krrrbrrrok..","...krrrbbrrrok..",
		"..kyyyybbryyyyk.","...kkkkkkkkkkk..",".....kbk..kbk...",".....kkk..kkk..."],
	"challenge":[
		"...ww.....ww....","...yww...wwy....","....yo...oy.....","...kkkkkkkkk....",
		"..kwwwwwwwwsk...","..kwsssssssgk...",".kwsbbsssbbsgk..",".kwkrrkskrrkgk..",
		".kwkRRkskRRkgk..","..ksbbskgbbgk...","...kkssksgkk....","....ksgsksk.....",
		"..yykkkkkkkyy...",".yoo.......ooy..","oyo.........oyo.","................"],
	"rise":[
		".......w........","..y....y....y...","...o.......o....","......yyy.......",
		"....yywwwyy.....","....ywwwwwy.....",".oy.yyyyyyy.yo..","....ooooooo.....",
		"...rrrrrrrrr....","......www.......",".....kyyyk......","....kwwwwwk.....",
		"...koyyyyyok....","..kwwwwwwwwwk...",".koyyyyyyyyyok..","kkkkkkkkkkkkkkk."],
	"heart":[
		"..kkkk....kkkk..",".kRRRRk..kRRRRk.","kRwwRRRkkRRRRRrk","kRwRRRRRRRRRRRrk",
		"kRRRRRRRRRRRRRrk","kRRRRRRRRRRRRrrk",".kRRRRRRRRRRrrk.","..kRRRRRRRRrrk..",
		"...kRRRRRRrrk...","....kRRRRrrk....",".....kRRrrk.....","......krrk......",
		".......kk......."],
}
static var textures := {}
static var monster_data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/monster_guide.json"))
var kind: String
var clock := 0.0
var tint := GOLD
var reward := false
# 정적 텍스처는 자동 로드가 준비되기 전에도 읽으므로 화면에 놓인 장식만 설정에 접근한다.
@onready var _loadout := get_node("/root/Loadout")


static func cause_icon(cause: String) -> Texture2D:
	for unit in monster_data.units:
		if cause == unit.name:
			return monster(unit.id)
	var shape := {
		"피의 계약":"blood","제단":"challenge","끝없는 행진":"march","폭격":"bomber","끌어당기기":"priest",
		"사격":"marksman","자폭":"fuse"
	}
	return icon(shape.get(cause,"rush"))


static func icon(key: String) -> Texture2D:
	if not textures.has(key):
		var img := Image.create(16,16,false,Image.FORMAT_RGBA8)
		if SPRITES.has(key) or key == "rush":
			var rows: Array = monster_data.crown if key == "rush" else SPRITES[key]
			for y in rows.size():
				for x in rows[y].length():
					var dot: String = rows[y][x]
					if dot != ".":
						img.set_pixel(x,y,Color(PALETTE[dot]))
		else:
			var mask: Array = GLYPHS[key] if GLYPHS.has(key) else monster_data.masks[key]
			for y in 12:
				for x in 12:
					var bit := 1 << (11-x)
					if int(mask[y]) & bit:
						var bright: bool = y == 0 or not (int(mask[y-1]) & bit)
						img.set_pixel(x+2,y+2,Color.WHITE if bright else Color("ddd2d5"))
		img.resize(64,64,Image.INTERPOLATE_NEAREST)
		textures[key] = ImageTexture.create_from_image(img)
	return textures[key]


# 도감과 전투가 같은 픽셀 원본과 텍스처를 쓴다. 바깥 한 칸은 밝은 지형에서도 보이는 테두리다.
static func monster(id: String) -> Texture2D:
	var key := "monster:" + id
	if textures.has(key):
		return textures[key]
	var colors: Array = monster_data.palettes[id]
	var pixels := {}
	if id.begins_with("boss_"):
		var palette := PALETTE.duplicate()
		palette.merge({"y":colors[0],"o":colors[1],"R":colors[2]},true)
		for y in 16:
			var row: String = monster_data.crown[y]
			for x in 16:
				if row[x] != ".":
					pixels[Vector2i(x,y)] = Color(palette[row[x]])
	else:
		var mask: Array = []
		for unit in monster_data.units:
			if unit.id == id:
				mask = monster_data.masks[unit.icon]
				break
		for y in 12:
			for x in 12:
				var bit := 1 << (11-x)
				if int(mask[y]) & bit:
					var bright: bool = y == 0 or not (int(mask[y-1]) & bit)
					var shadow: bool = y == 11 or not (int(mask[y+1]) & bit)
					pixels[Vector2i(x+2,y+2)] = Color(colors[0 if bright else (2 if shadow else 1)])
	var img := Image.create(16,16,false,Image.FORMAT_RGBA8)
	for pos in pixels:
		img.fill_rect(Rect2i(pos-Vector2i.ONE,Vector2i(3,3)),INK)
	for pos in pixels:
		img.set_pixelv(pos,pixels[pos])
	img.resize(64,64,Image.INTERPOLATE_NEAREST)
	textures[key] = ImageTexture.create_from_image(img)
	return textures[key]


# 7 × 9 lettering. The outline and two lower rows form the shadow in the same grid.
const LETTERS := {
	"S":[62,127,99,96,62,3,99,127,62],
	"U":[99,99,99,99,99,99,99,127,62],
	"R":[126,127,99,99,127,124,110,103,99],
	"V":[99,99,99,99,99,54,54,28,8],
	"I":[63,63,12,12,12,12,12,63,63],
	"O":[62,127,99,99,99,99,99,127,62],
	"A":[28,62,119,99,99,127,127,99,99],
	"E":[127,127,96,96,126,96,96,127,127],
	"N":[99,115,123,123,111,111,103,99,99],
}


static func wordmark() -> Texture2D:
	if not textures.has("wordmark"):
		var face := ["fffde0","fff3b4","fff3b4","ffe490","ffc555","ffa336","ffa336","ff8430","f4652a"]
		var img := Image.create(122,13,false,Image.FORMAT_RGBA8)
		for layer in [2,1,0]:
			var cursor := 1
			for ch in "SURVIVOR ARENA":
				if ch == " ":
					cursor += 5
					continue
				for y in 9:
					for x in 7:
						if not (LETTERS[ch][y] & (1 << (6-x))):
							continue
						var at := Vector2i(cursor+x,y+1)
						if layer == 2:
							img.fill_rect(Rect2i(at-Vector2i.ONE,Vector2i(3,5)),Color("35132d"))
						elif layer == 1:
							if y >= 7:
								img.set_pixelv(at+Vector2i.DOWN*2,Color("962339"))
							img.set_pixelv(at+Vector2i.DOWN,Color("ba3034") if y >= 6 else Color("6d1d36"))
						else:
							img.set_pixelv(at,Color(face[y]))
				cursor += 9
		textures["wordmark"] = ImageTexture.create_from_image(img)
	return textures["wordmark"]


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
	item.set_process(key in ["wind","silver","gold","prism","blessing","win","loss"])
	return item


func _process(delta: float) -> void:
	if not is_visible_in_tree() or not _loadout.options.motion or _loadout.options.low:
		return
	var tick := int(clock*10)
	clock += delta
	if tick == int(clock*10):
		return
	if kind in ["win","loss"] and clock > 1.1:
		return
	queue_redraw()


func _spark(at: Vector2, step: int, color: Color) -> void:
	at = at.round()
	draw_rect(Rect2(at-Vector2(2,0)*step,Vector2(5,1)*step),color)
	draw_rect(Rect2(at-Vector2(0,2)*step,Vector2(1,5)*step),color)
	draw_rect(Rect2(at,Vector2.ONE*step),LIGHT)


func _sun(at: Vector2, radius: float, color: Color) -> void:
	var r := roundi(radius/3.0)
	for y in range(-r,r+1):
		var width := roundi(sqrt(r*r-y*y))
		draw_rect(Rect2(at.round()+Vector2(-width,y)*3,Vector2(6*width+3,3)),color)


func _draw() -> void:
	var p := (size*0.5).round()
	match kind:
		"card_back":
			_card_back(p)
		"wind":
			for i in 40:
				var at := Vector2(fposmod(i*131.9+clock*(11+i%9*4),size.x),size.y*(0.28+fmod(i*0.347,0.65))+sin(i+clock)*7)
				draw_rect(Rect2(at.snapped(Vector2(3,3)),Vector2(3+3*(i%3),3)),Color(LIGHT,0.42+0.32*sin(i+clock)))
		"wordmark":
			var unit := maxi(1, floori(minf(size.x/156.0,size.y/100.0)))
			p.y = roundf(size.y*0.48)
			var extent := Vector2(122,13)*unit
			draw_texture_rect(wordmark(),Rect2((p-extent/2).round(),extent),false)
			for side in [-1,1]:
				_spark(p+Vector2(side*66,-1)*unit,unit,Color("a32c31"))
				_spark(p+Vector2(side*66,-1)*unit+Vector2.ONE*2,maxi(1,unit-3),LIGHT)
		"win","loss":
			_landscape(kind=="win")
		_:
			for y in range(-11,12):
				var h := mini(11,16-absi(y))
				draw_rect(Rect2(p+Vector2(-h*4-2,y*4-2),Vector2(h*8+4,4)),Color(tint,0.13))
				if absi(y)==11:
					draw_rect(Rect2(p+Vector2(-22,y*4-2),Vector2(44,4)),tint)
				else:
					for side in [-1,1]:
						draw_rect(Rect2(p+Vector2(side*h,y)*4-Vector2(2,2),Vector2(4,4)),Color(tint,0.8))
			for i in 4:
				var c := tint.lerp(Color("80eef5"),0.5+0.5*sin(clock+i)) if kind=="prism" else tint
				var offset := Vector2(48 if i%2 else -48,25 if i<2 else -25)
				_spark(p+offset,3 if sin(clock*3+i*2)>0 else 2,c)


func _card_back(center: Vector2) -> void:
	# 앞면의 크기를 그대로 유지한 채 내용과 등급 테두리를 가린다.
	var bounds := Rect2(-position,get_parent_control().size)
	var bronze := Color("a56142")
	draw_rect(bounds,INK)
	draw_rect(bounds.grow(-2),bronze,false,3)
	draw_rect(bounds.grow(-8),Color("32213e"))
	draw_rect(bounds.grow(-14),bronze,false,2)
	for x in [-1,1]:
		for y in [-1,1]:
			var side := Vector2(x,y)
			var corner := center+side*(bounds.size*0.5-Vector2(16,16))
			_spark(corner,3,GOLD)
			for r in [78,86]:
				draw_line(center+Vector2(x*r,0),center+Vector2(0,y*r),bronze,2)
			_spark(center+side*Vector2(78,78),2,bronze)
	for i in 16:
		var ray := Vector2.RIGHT.rotated(i*PI/8)
		var reach := 62 if i%4==0 else (46 if i%2==0 else 38)
		draw_line(center+ray*28,center+ray*reach,GOLD if i%2==0 else bronze,4)
	for side in [-1,1]:
		_spark(center+Vector2(side*86,0),2,GOLD)
		_spark(center+Vector2(0,side*86),2,GOLD)
		_spark(center+Vector2(0,side*115),3,bronze)
	_sun(center,21,GOLD)
	_sun(center,15,Color("b53b32"))
	_spark(center,3,LIGHT)


func _landscape(won: bool) -> void:
	var w := size.x
	var h := size.y
	var c := GOLD if won else BAD
	for i in 7:
		draw_rect(Rect2(0,i*h/7,w,h/7+1),INK.lerp(c,0.20+i*0.12))
	var x := w*0.72
	var t := ease(minf(1,clock),0.3) if _loadout.options.motion and not _loadout.options.low else 1.0
	_sun(Vector2(x,h*(0.57+(-0.20 if won else 0.07)*t)),h*0.23,LIGHT)
	for i in 3:
		for j in range(0,ceili(w),6):
			var u := j/w
			var y := 0.73+0.067*i+0.065*sin(14*u+i*2)-0.14*maxf(0,1-absf(u-0.72)*6)
			var top := roundf(h*y/4)*4
			draw_rect(Rect2(j,top,minf(6,w-j),h-top),c.lerp(INK,0.46+i*0.26))
	if won and reward and t<1:
		for i in 21:
			var spark := Vector2(x+sin(i*14.0)*(50+t*101),h*(0.92-t*(0.47+0.03*(i%15))))
			draw_rect(Rect2(spark.round(),Vector2(4,6)),Color(LIGHT,1-t))
	draw_texture_rect(icon("normal" if won else "challenge"),Rect2(Vector2(x-24,h*0.72-48).round(),Vector2(48,48)),false)
	draw_rect(Rect2(Vector2.ZERO,size),Color(GOLD,0.75),false,2)
