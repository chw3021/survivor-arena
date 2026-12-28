extends RefCounted
## 그리드의 정수 좌표에만 찍고 수평·수직선은 한 번에 그린다.

static func dot(c: CanvasItem, pos: Vector2, tint: Color, size := 3.0) -> void:
	var n := maxf(2.0,roundf(size))
	c.draw_rect(Rect2((pos-Vector2.ONE*n*0.5).snapped(Vector2(2,2)),Vector2.ONE*n),tint)


static func line(c: CanvasItem, a: Vector2, b: Vector2, tint: Color, width := 3.0) -> void:
	var diff := b-a
	var grid := clampf(floorf(width),2,5)
	var span := maxf(absf(diff.x),absf(diff.y))
	if minf(absf(diff.x),absf(diff.y)) < 1.0:
		c.draw_rect(Rect2((a.min(b)-Vector2.ONE*width*0.5).round(),diff.abs().round()+Vector2.ONE*width),tint)
		return
	var count := maxi(1,ceili(span/grid))
	for i in count+1:
		var at := a.lerp(b,float(i)/count).snapped(Vector2.ONE*grid)
		c.draw_rect(Rect2(at-Vector2.ONE*floorf(width/2),Vector2.ONE*width),tint)


static func arc(c: CanvasItem, center: Vector2, radius: float, color: Color, size := 4.0, start := 0.0, angle := TAU, dashed := false) -> void:
	var steps := maxi(4,ceili(radius*absf(angle)/size))
	for i in steps+1:
		if dashed and i%6 >= 4:
			continue
		var xy := Vector2.from_angle(start+angle*float(i)/steps)*radius
		c.draw_rect(Rect2(center.round()+xy.snapped(Vector2.ONE*size)-Vector2.ONE*floorf(size/2),Vector2.ONE*size),color)


static func fill(c: CanvasItem, center: Vector2, radius: float, color: Color, step := 4.0) -> void:
	var n := ceili(radius/step)
	for y in range(-n,n+1):
		var half := floorf(sqrt(maxf(0.0,radius*radius-y*y*step*step))/step)*step
		c.draw_rect(Rect2(center.round()+Vector2(-half,y*step),Vector2(2*half+step,step)),color)
