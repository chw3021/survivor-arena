extends Node2D

var kind := "bullet"
var tint := Color.WHITE
const SHAPES := {
	"bullet":["  1111  ","12233341","  1111  "],
	"orb":["   111   ","  12221  "," 1234321 ","123343321","124444421","123343321"," 1234321 ","  12221  ","   111   "],
	"grenade":["    11   ","  11221  "," 1222211 ","122333321","123444321","122333221"," 1222221 ","  11111  "]
}


func _draw() -> void:
	var shape: Array = SHAPES.get(kind,SHAPES.bullet)
	var palette := [Color.TRANSPARENT,Color("2b172e"),tint.darkened(0.33),tint.lightened(0.18),Color("fff5c4")]
	var size := 3 if kind == "grenade" else 2
	var center := Vector2(shape[0].length(),shape.size())*size*0.5
	for y in shape.size():
		for x in shape[y].length():
			if shape[y][x] == " ": continue
			var code := int(shape[y][x])
			if code:
				draw_rect(Rect2((Vector2(x,y)*size-center).floor(),Vector2.ONE*size),palette[code])
