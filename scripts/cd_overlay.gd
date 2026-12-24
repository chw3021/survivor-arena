extends Control

## Remaining cooldown, aligned to the same grid as the weapon icon.
var ratio: float = 0.0


func _draw() -> void:
	if ratio <= 0.001:
		return
	var h := minf(size.y,ceili(size.y*clampf(ratio,0,1)/2.0)*2)
	draw_rect(Rect2(0,size.y-h,size.x,h),Color("110c20aa"))
	draw_rect(Rect2(0,size.y-h,size.x,2),Color("ffcf67"))
