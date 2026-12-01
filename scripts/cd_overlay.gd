extends Control

## Clockwise remaining-cooldown wedge drawn over support tray icons.
var ratio: float = 0.0


func _draw() -> void:
	if ratio <= 0.001:
		return
	var r := mini(size.x, size.y) * 0.5
	var center := size * 0.5
	var start := -PI * 0.5
	var sweep := TAU * clampf(ratio, 0.0, 1.0)
	var pts := PackedVector2Array([center])
	var steps := maxi(8, int(sweep / 0.2))
	for i in range(steps + 1):
		var a := start + sweep * (float(i) / float(steps))
		pts.append(center + Vector2(cos(a), sin(a)) * r)
	draw_colored_polygon(pts, Color(0.02, 0.02, 0.05, 0.62))
	draw_arc(center, r * 0.92, start, start + sweep, steps, Color(1.0, 0.85, 0.45, 0.85), 2.0, true)
