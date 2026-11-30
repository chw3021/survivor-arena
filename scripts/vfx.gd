extends Node

## 도트/링/머즐 + SVG 투사체 + Line2D 트레일.

const PROJ_DIR := "res://assets/projectiles/"
const MAX_ACTIVE_FLYERS := 48

var _proj_tex: Dictionary = {}
var _active_flyers: int = 0
# Untyped trail jobs: avoid await-per-trail under bullet spam (web funcref).
var _trails: Array = []


func burst(at: Vector2, color: Color, count: int = 10, speed: float = 140.0, life: float = 0.35) -> void:
	var parent := _scene()
	if parent == null:
		return
	if _active_flyers >= MAX_ACTIVE_FLYERS:
		count = mini(count, 2)
	elif _active_flyers > MAX_ACTIVE_FLYERS / 2:
		count = mini(count, maxi(2, count / 2))
	for i in range(count):
		var glow := _make_poly(color, randf_range(3.0, 5.5), 0.35)
		var core := _make_poly(Color(1, 1, 1, 0.9).lerp(color, 0.35), randf_range(1.4, 2.6), 1.0)
		parent.add_child(glow)
		parent.add_child(core)
		glow.global_position = at
		core.global_position = at
		var dir := Vector2.RIGHT.rotated(randf() * TAU)
		var dist := randf_range(speed * 0.35, speed)
		var life_i := life * randf_range(0.7, 1.15)
		_fly_pair(glow, core, dir * dist, life_i)


func ring(at: Vector2, color: Color, radius: float, life: float = 0.25) -> void:
	var parent := _scene()
	if parent == null:
		return
	var node := Node2D.new()
	parent.add_child(node)
	node.global_position = at
	var fill := Polygon2D.new()
	fill.color = Color(color.r, color.g, color.b, 0.22)
	fill.polygon = _circle_points(radius, 28)
	node.add_child(fill)
	var rim := Polygon2D.new()
	rim.color = Color(color.r, color.g, color.b, 0.7)
	rim.polygon = _ring_band(radius * 0.92, radius, 28)
	node.add_child(rim)
	_fade_scale(node, 1.35, life)


func telegraph_dot(at: Vector2, color: Color, delay: float) -> void:
	var parent := _scene()
	if parent == null:
		return
	var marker := _make_poly(Color(color.r, color.g, color.b, 0.9), 5.0, 1.0)
	parent.add_child(marker)
	marker.global_position = at
	_blink_then_free(marker, delay)


func telegraph_strike(at: Vector2, color: Color, delay: float, radius: float = 24.0) -> void:
	var parent := _scene()
	if parent == null:
		return
	var root := Node2D.new()
	parent.add_child(root)
	root.global_position = at
	var fill := Polygon2D.new()
	fill.color = Color(color.r, color.g, color.b, 0.18)
	fill.polygon = _circle_points(radius, 24)
	root.add_child(fill)
	var rim := Polygon2D.new()
	rim.color = Color(color.r, color.g, color.b, 0.75)
	rim.polygon = _ring_band(radius * 0.86, radius, 24)
	root.add_child(rim)
	# crosshair
	var cross := Polygon2D.new()
	cross.color = Color(1, 1, 1, 0.85).lerp(color, 0.35)
	cross.polygon = PackedVector2Array([
		Vector2(-2, -radius * 0.7), Vector2(2, -radius * 0.7), Vector2(2, radius * 0.7), Vector2(-2, radius * 0.7),
		Vector2(-radius * 0.7, -2), Vector2(radius * 0.7, -2), Vector2(radius * 0.7, 2), Vector2(-radius * 0.7, 2),
	])
	root.add_child(cross)
	_pulse_then_free(root, delay)


func sky_beam(from: Vector2, to: Vector2, color: Color, life: float = 0.4) -> void:
	var parent := _scene()
	if parent == null:
		return
	var line := Line2D.new()
	line.width = 6.0
	line.default_color = Color(color.r, color.g, color.b, 0.85)
	line.points = PackedVector2Array([from, to])
	parent.add_child(line)
	var bloom := Line2D.new()
	bloom.width = 14.0
	bloom.default_color = Color(color.r, color.g, color.b, 0.28)
	bloom.points = PackedVector2Array([from, to])
	parent.add_child(bloom)
	_fade_out(line, life)
	_fade_out(bloom, life * 0.9)
	burst(to, color, 10, 110.0, 0.22)


func muzzle_flash(at: Vector2, dir: Vector2, color: Color) -> void:
	var parent := _scene()
	if parent == null:
		return
	var flash := Polygon2D.new()
	flash.color = Color(1, 1, 1, 0.95).lerp(color, 0.4)
	flash.polygon = PackedVector2Array([
		Vector2(-2, -5), Vector2(14, 0), Vector2(-2, 5), Vector2(2, 0)
	])
	parent.add_child(flash)
	flash.global_position = at
	flash.rotation = dir.angle()
	var bloom := _make_poly(Color(color.r, color.g, color.b, 0.45), 7.0, 1.0)
	parent.add_child(bloom)
	bloom.global_position = at
	_fade_out(flash, 0.06)
	_fade_out(bloom, 0.08)


func hit_spark(at: Vector2, color: Color) -> void:
	burst(at, color, 5, 90.0, 0.16)
	ring(at, color, 10.0, 0.1)


func explosion(at: Vector2, color: Color, radius: float = 48.0) -> void:
	burst(at, color, 14, radius * 2.4, 0.28)
	burst(at, Color(1, 0.92, 0.55).lerp(color, 0.35), 8, radius * 1.5, 0.18)
	ring(at, Color(color.r, color.g, color.b, 0.9), radius, 0.28)
	ring(at, Color(1, 0.85, 0.45, 0.55), radius * 0.55, 0.16)
	var parent := _scene()
	if parent == null:
		return
	var core := _make_poly(Color(1, 1, 1, 0.95).lerp(color, 0.25), maxf(6.0, radius * 0.22), 1.0)
	parent.add_child(core)
	core.global_position = at
	_fade_scale(core, 2.1, 0.14)


func lightning(from: Vector2, to: Vector2, color: Color = Color(0.55, 0.85, 1.0), life: float = 0.16) -> void:
	var parent := _scene()
	if parent == null:
		return
	var line := Line2D.new()
	line.width = 3.5
	line.default_color = Color(color.r, color.g, color.b, 0.95)
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	var mid := from.lerp(to, 0.5) + Vector2(randf_range(-18, 18), randf_range(-18, 18))
	line.points = PackedVector2Array([from, mid, to])
	parent.add_child(line)
	burst(to, color, 6, 70.0, 0.12)
	ring(to, color, 14.0, 0.1)
	_fade_free(line, life)


func _fade_free(node: Node, life: float) -> void:
	var tw := node.create_tween()
	tw.tween_property(node, "modulate:a", 0.0, life)
	tw.tween_callback(node.queue_free)


func projectile_visual(dtype: int, kind: String = "bullet") -> Node2D:
	var root := Node2D.new()
	var color: Color = DamageTypes.TYPE_COLORS.get(dtype, Color(0.9, 0.9, 0.95))
	var tex := _projectile_texture(dtype, kind)
	if tex != null:
		var glow := Sprite2D.new()
		glow.texture = tex
		glow.modulate = Color(color.r, color.g, color.b, 0.35)
		glow.scale = Vector2(1.35, 1.55)
		glow.z_index = -1
		root.add_child(glow)
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.centered = true
		match kind:
			"orb":
				spr.scale = Vector2(0.85, 0.85)
			_:
				spr.scale = Vector2(0.95, 0.95)
		root.add_child(spr)
		return root
	# fallback polygon
	return _polygon_projectile(dtype, kind, color)


func attach_trail(host: Node2D, color: Color, width: float = 10.0, length: int = 10) -> Line2D:
	## host에 Line2D 트레일을 붙이고, 매 프레임 월드 좌표를 따라가게 한다.
	var trail := Line2D.new()
	trail.width = width
	trail.default_color = Color(color.r, color.g, color.b, 0.75)
	trail.joint_mode = Line2D.LINE_JOINT_ROUND
	trail.begin_cap_mode = Line2D.LINE_CAP_ROUND
	trail.end_cap_mode = Line2D.LINE_CAP_ROUND
	trail.antialiased = true
	trail.z_index = -2
	trail.top_level = true
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(color.r, color.g, color.b, 0.0),
		Color(color.r, color.g, color.b, 0.15),
		Color(1, 1, 1, 0.85).lerp(color, 0.35),
	])
	grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
	trail.gradient = grad
	var wcurve := Curve.new()
	wcurve.add_point(Vector2(0.0, 0.15))
	wcurve.add_point(Vector2(0.55, 0.7))
	wcurve.add_point(Vector2(1.0, 1.0))
	trail.width_curve = wcurve
	host.add_child(trail)
	_trails.append({"host": host, "trail": trail, "length": length, "pts": PackedVector2Array()})
	return trail


func trail_streak(at: Vector2, dir: Vector2, color: Color, length: float = 18.0) -> void:
	var parent := _scene()
	if parent == null:
		return
	var streak := Line2D.new()
	streak.width = 5.0
	streak.default_color = Color(color.r, color.g, color.b, 0.7)
	streak.antialiased = true
	streak.begin_cap_mode = Line2D.LINE_CAP_ROUND
	streak.end_cap_mode = Line2D.LINE_CAP_ROUND
	var back := at - dir.normalized() * length
	streak.points = PackedVector2Array([back, at])
	var grad := Gradient.new()
	grad.colors = PackedColorArray([
		Color(color.r, color.g, color.b, 0.0),
		Color(color.r, color.g, color.b, 0.75),
	])
	streak.gradient = grad
	parent.add_child(streak)
	streak.global_position = Vector2.ZERO
	_fade_out(streak, 0.14)


func trail_dot(at: Vector2, color: Color) -> void:
	var parent := _scene()
	if parent == null:
		return
	var d := _make_poly(Color(color.r, color.g, color.b, 0.55), randf_range(1.5, 2.8), 1.0)
	parent.add_child(d)
	d.global_position = at
	_fade_out(d, 0.12)


func _physics_process(_delta: float) -> void:
	if _trails.is_empty():
		return
	var i := 0
	while i < _trails.size():
		var job: Dictionary = _trails[i]
		var host: Node2D = job.get("host")
		var trail: Line2D = job.get("trail")
		if not is_instance_valid(host) or not is_instance_valid(trail):
			if is_instance_valid(trail):
				_fade_out(trail, 0.12)
			_trails.remove_at(i)
			continue
		var pts: PackedVector2Array = job["pts"]
		var p := host.global_position
		if pts.is_empty() or pts[pts.size() - 1].distance_to(p) >= 3.0:
			pts.append(p)
			var max_len := int(job["length"])
			while pts.size() > max_len:
				pts.remove_at(0)
			job["pts"] = pts
			trail.points = pts
		i += 1


func _projectile_texture(dtype: int, kind: String) -> Texture2D:
	var key := kind
	if kind == "orb":
		key = "orb_emp"
	else:
		match dtype:
			DamageTypes.Type.PIERCE:
				key = "bullet_pierce"
			DamageTypes.Type.EXPLOSION:
				key = "bullet_explosion"
			DamageTypes.Type.ELECTRIC:
				key = "bullet_electric"
			_:
				key = "bullet_normal"
	if _proj_tex.has(key):
		return _proj_tex[key]
	var path := PROJ_DIR + key + ".svg"
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	_proj_tex[key] = tex
	return tex


func _polygon_projectile(dtype: int, kind: String, color: Color) -> Node2D:
	var root := Node2D.new()
	var glow := Polygon2D.new()
	glow.z_index = -1
	glow.color = Color(color.r, color.g, color.b, 0.28)
	var mid := Polygon2D.new()
	mid.z_index = -1
	mid.color = Color(color.r, color.g, color.b, 0.55)
	var core := Polygon2D.new()
	core.color = Color(1, 1, 1, 0.96).lerp(color, 0.25)
	match kind:
		"orb":
			glow.polygon = _circle_points(14.0, 14)
			mid.polygon = _circle_points(9.0, 12)
			core.polygon = _circle_points(5.5, 10)
		_:
			match dtype:
				DamageTypes.Type.PIERCE:
					glow.polygon = PackedVector2Array([Vector2(-14, -4), Vector2(18, 0), Vector2(-14, 4)])
					mid.polygon = PackedVector2Array([Vector2(-10, -2.4), Vector2(14, 0), Vector2(-10, 2.4)])
					core.polygon = PackedVector2Array([Vector2(-4, -1.2), Vector2(16, 0), Vector2(-4, 1.2)])
				DamageTypes.Type.EXPLOSION:
					glow.polygon = PackedVector2Array([
						Vector2(-8, -7), Vector2(10, -3), Vector2(12, 0), Vector2(10, 3), Vector2(-8, 7), Vector2(-4, 0)
					])
					mid.polygon = PackedVector2Array([
						Vector2(-5, -4), Vector2(8, -2), Vector2(9, 0), Vector2(8, 2), Vector2(-5, 4)
					])
					core.polygon = _circle_points(3.5, 8)
				DamageTypes.Type.ELECTRIC:
					glow.polygon = PackedVector2Array([
						Vector2(-12, -2), Vector2(-2, -6), Vector2(4, -1), Vector2(16, 0),
						Vector2(4, 1), Vector2(-2, 6), Vector2(-12, 2)
					])
					mid.polygon = PackedVector2Array([
						Vector2(-8, -1.5), Vector2(0, -3.5), Vector2(12, 0), Vector2(0, 3.5), Vector2(-8, 1.5)
					])
					core.polygon = PackedVector2Array([Vector2(-3, -0.8), Vector2(11, 0), Vector2(-3, 0.8)])
				_:
					glow.polygon = PackedVector2Array([
						Vector2(-11, -5), Vector2(8, -2.5), Vector2(15, 0), Vector2(8, 2.5), Vector2(-11, 5), Vector2(-7, 0)
					])
					mid.polygon = PackedVector2Array([Vector2(-7, -2.8), Vector2(10, 0), Vector2(-7, 2.8)])
					core.polygon = PackedVector2Array([Vector2(-2, -1.3), Vector2(12, 0), Vector2(-2, 1.3)])
	root.add_child(glow)
	root.add_child(mid)
	root.add_child(core)
	return root


func _scene() -> Node:
	return get_tree().current_scene


func _make_poly(color: Color, size: float, _a: float) -> Polygon2D:
	var p := Polygon2D.new()
	p.color = color
	p.polygon = PackedVector2Array([
		Vector2(-size, -size), Vector2(size, -size), Vector2(size, size), Vector2(-size, size)
	])
	return p


func _circle_points(radius: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments):
		var a := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(a), sin(a)) * radius)
	return pts


func _ring_band(inner_r: float, outer_r: float, segments: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(segments + 1):
		var a := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(a), sin(a)) * outer_r)
	for i in range(segments, -1, -1):
		var a2 := TAU * float(i) / float(segments)
		pts.append(Vector2(cos(a2), sin(a2)) * inner_r)
	return pts


func _fly_pair(glow: Polygon2D, core: Polygon2D, delta_pos: Vector2, life: float) -> void:
	# Tween + named free: await-per-particle blew WASM funcref under flamethrower rate.
	_active_flyers += 1
	var end_pos := glow.global_position + delta_pos
	var tw := glow.create_tween()
	tw.set_parallel(true)
	tw.tween_property(glow, "global_position", end_pos, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(glow, "modulate:a", 0.0, life)
	tw.tween_property(glow, "scale", Vector2(1.4, 1.4), life)
	if is_instance_valid(core):
		tw.tween_property(core, "global_position", end_pos, life).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(core, "modulate:a", 0.0, life)
	tw.chain().tween_callback(_fly_pair_done.bind(glow, core))


func _fly_pair_done(glow: Polygon2D, core: Polygon2D) -> void:
	if is_instance_valid(glow):
		glow.queue_free()
	if is_instance_valid(core):
		core.queue_free()
	_active_flyers = maxi(0, _active_flyers - 1)


func _fade_scale(node: Node2D, end_scale: float, life: float) -> void:
	if not is_instance_valid(node):
		return
	var tw := node.create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector2.ONE * end_scale, life)
	tw.tween_property(node, "modulate:a", 0.0, life)
	tw.chain().tween_callback(node.queue_free)


func _fade_out(node: CanvasItem, life: float) -> void:
	if not is_instance_valid(node):
		return
	var tw := node.create_tween()
	tw.tween_property(node, "modulate:a", 0.0, life)
	tw.tween_callback(node.queue_free)


func _blink_then_free(marker: Polygon2D, delay: float) -> void:
	if not is_instance_valid(marker):
		return
	var tw := marker.create_tween()
	tw.tween_property(marker, "scale", Vector2(1.15, 1.15), delay * 0.5)
	tw.tween_property(marker, "scale", Vector2.ONE, delay * 0.5)
	tw.tween_callback(marker.queue_free)


func _pulse_then_free(node: Node2D, delay: float) -> void:
	if not is_instance_valid(node):
		return
	var tw := node.create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector2(1.35, 1.35), delay)
	tw.tween_property(node, "modulate:a", 0.2, delay)
	tw.chain().tween_callback(node.queue_free)
