extends Node

## 도트/링/머즐 + SVG 투사체 + Line2D 트레일.

const PROJ_DIR := "res://assets/projectiles/"
const VFX_DIR := "res://assets/vfx/"
const MINE_ICON := "res://assets/icons/augments/auto_mine.png"
const MAX_ACTIVE_FLYERS := 48
## 전투 이펙트 전체 투명. 1에 가까울수록 진하다.
const FX_ALPHA := 0.78

var _proj_tex: Dictionary = {}
var _vfx_tex: Dictionary = {}
var _active_flyers: int = 0
# Untyped trail jobs: avoid await-per-trail under bullet spam (web funcref).
var _trails: Array = []
var _shells: Array = []


func burst(at: Vector2, color: Color, count: int = 10, speed: float = 140.0, life: float = 0.35) -> void:
	if _scene() == null:
		return
	var reduced := bool(Loadout.options.low) or not get_viewport().get_visible_rect().grow(120).has_point(get_viewport().get_canvas_transform()*at)
	if _active_flyers >= MAX_ACTIVE_FLYERS:
		count = mini(count, 2)
	elif _active_flyers > MAX_ACTIVE_FLYERS / 2:
		count = mini(count, maxi(2, count / 2))
	for i in range(count):
		var size_a := randf_range(3.0, 5.5)
		var size_b := randf_range(1.4, 2.6)
		var dir := Vector2.RIGHT.rotated(randf() * TAU)
		var dist := randf_range(speed * 0.35, speed)
		var life_i := life * randf_range(0.7, 1.15)
		if reduced and i >= 2:
			continue
		var glow := _make_poly(color, size_a, 0.35)
		var core := _make_poly(Color(1, 1, 1, 0.9).lerp(color, 0.35), size_b, 1.0)
		if not _add_to_scene(glow) or not _add_to_scene(core):
			continue
		glow.global_position = at
		core.modulate.a *= Loadout.options.opacity
		glow.modulate.a *= Loadout.options.opacity
		core.global_position = at
		_fly_pair(glow, core, dir * dist, life_i)


func ring(at: Vector2, color: Color, radius: float, life: float = 0.25) -> void:
	var node := Node2D.new()
	if not _add_to_scene(node):
		return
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
	var marker := _make_poly(Color(color.r, color.g, color.b, 0.9), 5.0, 1.0)
	if not _add_to_scene(marker):
		return
	marker.global_position = at
	_blink_then_free(marker, delay)


func telegraph_strike(at: Vector2, color: Color, delay: float, radius: float = 24.0) -> void:
	var root := Node2D.new()
	if not _add_to_scene(root):
		return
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


## 저격 지원 조준. 도트 스코프가 타겟에 맞춰 앉는다.
func sniper_scope(at: Vector2, color: Color, delay: float, radius: float = 18.0) -> void:
	var tex := _vfx_texture("sniper_scope")
	if tex == null:
		telegraph_strike(at, color, delay, radius)
		return
	var root := Node2D.new()
	if not _add_to_scene(root):
		return
	root.global_position = at
	var spr := Sprite2D.new()
	spr.texture = tex
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.centered = true
	var fit := maxf(12.0, radius * 2.0) / float(tex.get_width())
	spr.scale = Vector2(fit, fit)
	spr.modulate = Color(color.r, color.g, color.b, 0.95)
	root.add_child(spr)
	_scope_then_free(root, delay)


## 저격이 나가는 순간 조준점이 갈라지며 사라진다.
func scope_shatter(at: Vector2, color: Color) -> void:
	var root := Node2D.new()
	if not _add_to_scene(root):
		return
	root.global_position = at
	root.z_index = 30
	var ring := Polygon2D.new()
	ring.color = Color(color.r, color.g, color.b, 0.85)
	ring.polygon = _ring_band(9.0, 13.0, 16)
	root.add_child(ring)
	var ring_tw := ring.create_tween()
	ring_tw.tween_property(ring, "scale", Vector2(2.3, 2.3), 0.2)
	ring_tw.parallel().tween_property(ring, "modulate:a", 0.0, 0.2)
	for i in 4:
		var line := Line2D.new()
		var dir := Vector2.RIGHT.rotated(float(i) * TAU / 4.0 + 0.15)
		line.width = 2.5
		line.default_color = Color(1, 1, 1, 0.95).lerp(color, 0.35)
		line.joint_mode = Line2D.LINE_JOINT_ROUND
		line.begin_cap_mode = Line2D.LINE_CAP_ROUND
		line.end_cap_mode = Line2D.LINE_CAP_ROUND
		line.points = PackedVector2Array([dir * 3.0, dir * 13.0])
		root.add_child(line)
		var tw := line.create_tween()
		tw.tween_property(line, "position", dir * 20.0, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(line, "modulate:a", 0.0, 0.22)
	var life := root.create_tween()
	life.tween_interval(0.24)
	life.tween_callback(root.queue_free)


## 폭격 지원 예고. 크고 짧은 공중 표식.
func air_strike_mark(at: Vector2, delay: float, radius: float) -> void:
	var col := Color(1.0, 0.28, 0.18)
	telegraph_strike(at, col, delay, radius)
	ring(at, Color(col.r, col.g, col.b, 0.85), radius * 1.05, delay)


## 박격포탄. 출발점에서 탄착점까지 포물선을 그린다.
func launch_mortar_shell(from: Vector2, to: Vector2, duration: float) -> void:
	var spr := Sprite2D.new()
	var path := PROJ_DIR + "grenade.png"
	if ResourceLoader.exists(path):
		spr.texture = load(path)
	spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	spr.scale = Vector2(1.7, 1.7)
	if not _add_to_scene(spr):
		return
	spr.global_position = from
	_shells.append({
		"spr": spr,
		"from": from,
		"to": to,
		"dur": maxf(0.2, duration),
		"t": 0.0,
	})


## 적 폭격 예고. 플레이어 원형 조준과 다르게 육각 + 독색.
func enemy_mark(at: Vector2, delay: float, radius: float = 24.0) -> void:
	var acid := Color(0.55, 0.95, 0.28)
	var venom := Color(0.42, 0.12, 0.72)
	var root := Node2D.new()
	if not _add_to_scene(root):
		return
	root.global_position = at
	var fill := Polygon2D.new()
	fill.color = Color(acid.r, acid.g, acid.b, 0.2)
	fill.polygon = _circle_points(radius * 0.92, 6)
	root.add_child(fill)
	var rim := Polygon2D.new()
	rim.color = Color(venom.r, venom.g, venom.b, 0.85)
	rim.polygon = _ring_band(radius * 0.78, radius, 6)
	root.add_child(rim)
	var slash := Polygon2D.new()
	slash.color = Color(acid.r, acid.g, acid.b, 0.9)
	var w := 2.2
	var h := radius * 0.72
	slash.polygon = PackedVector2Array([
		Vector2(-w, -h), Vector2(w, -h), Vector2(w, h), Vector2(-w, h),
		Vector2(-h, -w), Vector2(h, -w), Vector2(h, w), Vector2(-h, w),
	])
	slash.rotation = PI * 0.25
	root.add_child(slash)
	_pulse_then_free(root, delay)


## 적 폭격 폭발. 원형 화염 대신 별/가시 + 독녹색.
func enemy_blast(at: Vector2, radius: float = 48.0) -> void:
	var acid := Color(0.62, 1.0, 0.28)
	var venom := Color(0.48, 0.1, 0.78)
	var root := Node2D.new()
	if _add_to_scene(root):
		root.global_position = at
		var star := Polygon2D.new()
		star.color = Color(acid.r, acid.g, acid.b, 0.9)
		star.polygon = _star_points(radius * 0.95, radius * 0.38, 6)
		root.add_child(star)
		var core := Polygon2D.new()
		core.color = Color(0.85, 1.0, 0.55, 0.95)
		core.polygon = _circle_points(radius * 0.22, 4)
		core.rotation = PI * 0.25
		root.add_child(core)
		for i in range(6):
			var spike := Polygon2D.new()
			spike.color = Color(venom.r, venom.g, venom.b, 0.9)
			var tip := radius * 1.05
			spike.polygon = PackedVector2Array([
				Vector2(-7.0, 8.0), Vector2(7.0, 8.0), Vector2(0.0, -tip),
			])
			spike.rotation = TAU * float(i) / 6.0
			root.add_child(spike)
		_fade_scale(root, 1.45, 0.26)
	ring(at, Color(venom.r, venom.g, venom.b, 0.85), radius, 0.3)
	burst(at, acid, 10, radius * 2.2, 0.26)
	burst(at, venom, 6, radius * 1.3, 0.2)


func sky_beam(from: Vector2, to: Vector2, color: Color, life: float = 0.4) -> void:
	var laser_tex := _vfx_texture("laser_beam")
	if laser_tex != null:
		var spr := Sprite2D.new()
		spr.texture = laser_tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.modulate = Color(color.r, color.g, color.b, 0.95).lerp(Color(1, 1, 1, 1), 0.25)
		var delta := to - from
		var dist := maxf(8.0, delta.length())
		var tw := float(laser_tex.get_width())
		var th := float(laser_tex.get_height())
		spr.scale = Vector2(maxf(0.35, 10.0 / maxf(1.0, tw)), dist / maxf(1.0, th))
		spr.rotation = delta.angle() + PI * 0.5
		if _add_to_scene(spr):
			spr.global_position = from.lerp(to, 0.5)
			_fade_out(spr, life)
	var line := Line2D.new()
	line.width = 5.0
	line.default_color = Color(color.r, color.g, color.b, 0.75)
	line.points = PackedVector2Array([from, to])
	if not _add_to_scene(line):
		return
	var bloom := Line2D.new()
	bloom.width = 12.0
	bloom.default_color = Color(color.r, color.g, color.b, 0.22)
	bloom.points = PackedVector2Array([from, to])
	if _add_to_scene(bloom):
		_fade_out(bloom, life * 0.9)
	_fade_out(line, life)
	burst(to, color, 10, 110.0, 0.22)


func mine_marker(at: Vector2, life: float, radius: float = 20.0) -> void:
	## Planted mine: real icon + soft warn ring until detonation.
	var root := Node2D.new()
	if not _add_to_scene(root):
		return
	root.global_position = at
	var rim := Polygon2D.new()
	rim.color = Color(0.85, 0.35, 0.18, 0.22)
	rim.polygon = _ring_band(radius * 0.78, radius, 20)
	root.add_child(rim)
	var tex: Texture2D = load(MINE_ICON) if ResourceLoader.exists(MINE_ICON) else null
	if tex != null:
		var spr := Sprite2D.new()
		spr.texture = tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		var long_axis := maxf(tex.get_size().x, tex.get_size().y)
		var s := 36.0 / maxf(1.0, long_axis)
		spr.scale = Vector2(s, s)
		root.add_child(spr)
	else:
		root.add_child(_make_poly(Color(0.75, 0.35, 0.2, 0.95), 7.0, 1.0))
	_pulse_then_free(root, life)


func muzzle_flash(at: Vector2, dir: Vector2, color: Color) -> void:
	var muz := _vfx_texture("muzzle")
	if muz != null:
		var spr := Sprite2D.new()
		spr.texture = muz
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.modulate = Color(1, 1, 1, 0.95).lerp(color, 0.35)
		spr.rotation = dir.angle()
		var long_axis := maxf(muz.get_size().x, muz.get_size().y)
		var s := 28.0 / maxf(1.0, long_axis)
		spr.scale = Vector2(s, s)
		if _add_to_scene(spr):
			spr.global_position = at
			_fade_out(spr, 0.07)
	var flash := Polygon2D.new()
	flash.color = Color(1, 1, 1, 0.95).lerp(color, 0.4)
	flash.polygon = PackedVector2Array([
		Vector2(-2, -5), Vector2(14, 0), Vector2(-2, 5), Vector2(2, 0)
	])
	if not _add_to_scene(flash):
		return
	flash.global_position = at
	flash.rotation = dir.angle()
	var bloom := _make_poly(Color(color.r, color.g, color.b, 0.45), 7.0, 1.0)
	if _add_to_scene(bloom):
		bloom.global_position = at
		_fade_out(bloom, 0.08)
	_fade_out(flash, 0.06)


func hit_spark(at: Vector2, color: Color) -> void:
	var spark := _vfx_texture("hit_spark")
	if spark != null:
		var spr := Sprite2D.new()
		spr.texture = spark
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.modulate = Color(1, 1, 1, 0.95).lerp(color, 0.4)
		spr.rotation = randf() * TAU
		var s := 22.0 / maxf(1.0, maxf(spark.get_size().x, spark.get_size().y))
		spr.scale = Vector2(s, s)
		if _add_to_scene(spr):
			spr.global_position = at
			_fade_scale(spr, 1.4, 0.12)
	burst(at, color, 5, 90.0, 0.16)
	ring(at, color, 10.0, 0.1)


func laser_blast(at: Vector2, color: Color, radius: float = 28.0) -> void:
	## Orbit / pierce laser impact - thin beam flash, not an explosion blob.
	var laser_tex := _vfx_texture("laser_beam")
	if laser_tex != null:
		var spr := Sprite2D.new()
		spr.texture = laser_tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.modulate = Color(color.r, color.g, color.b, 0.95).lerp(Color(1, 1, 1, 1), 0.35)
		var tw := float(laser_tex.get_width())
		var th := float(laser_tex.get_height())
		spr.scale = Vector2(maxf(0.2, (radius * 0.35) / maxf(1.0, tw)), maxf(0.55, (radius * 2.4) / maxf(1.0, th)))
		spr.rotation = randf_range(-0.2, 0.2)
		if _add_to_scene(spr):
			spr.global_position = at
			_fade_scale(spr, 1.15, 0.12)
		var cross := Sprite2D.new()
		cross.texture = laser_tex
		cross.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		cross.centered = true
		cross.modulate = Color(1, 1, 1, 0.7).lerp(color, 0.45)
		cross.scale = spr.scale * Vector2(0.7, 0.55)
		cross.rotation = spr.rotation + PI * 0.5
		if _add_to_scene(cross):
			cross.global_position = at
			_fade_out(cross, 0.1)
	hit_spark(at, color)
	ring(at, Color(color.r, color.g, color.b, 0.75), radius * 0.55, 0.12)
	burst(at, color, 4, radius * 1.4, 0.1)


func fire_patch(at: Vector2, radius: float, color: Color, life: float) -> void:
	var node := Node2D.new()
	if not _add_to_scene(node):
		return
	node.global_position = at
	node.z_index = -4
	var fill := Polygon2D.new()
	fill.color = Color(color.r, color.g, color.b, 0.42)
	fill.polygon = _circle_points(radius, 8)
	node.add_child(fill)
	var core := Polygon2D.new()
	core.color = Color(1, 1, 1, 0.35).lerp(color, 0.6)
	core.polygon = _circle_points(radius * 0.45, 6)
	node.add_child(core)
	_fade_out(node, life)


func flame_cone(at: Vector2, dir: Vector2, color: Color, reach: float = 120.0, spread: float = 0.55) -> void:
	## One pixel flame jet. Overlapping shots read as a stream, not pellets.
	var aim := dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	var ang := aim.angle()
	var half := clampf(spread, 0.2, 1.2)
	var jet := _vfx_texture("flame_jet")
	if jet != null:
		var spr := Sprite2D.new()
		spr.texture = jet
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = false
		spr.offset = Vector2(0, -jet.get_height() * 0.5)
		# Texture is a triangle: nozzle at the left, mouth across the full height.
		# Map that mouth onto the same rays the aim cone uses.
		var sx := (reach * cos(half)) / maxf(1.0, float(jet.get_width()))
		var sy := (2.0 * reach * sin(half)) / maxf(1.0, float(jet.get_height()))
		spr.scale = Vector2(sx, sy)
		spr.rotation = ang
		spr.modulate = Color(1, 1, 1, 0.92).lerp(color, 0.15)
		if _add_to_scene(spr):
			spr.global_position = at
			_fade_out(spr, 0.16)
	# Slow embers along the jet. Not bullet-speed streaks.
	var n := 5
	for i in range(n):
		var t := randf_range(0.15, 0.92)
		var side := randf_range(-half, half) * t
		var hot := Color(1.0, 0.95, 0.8, 0.95).lerp(color, 0.55)
		var edge := Color(color.r, color.g, color.b, 0.9)
		var ember := _make_poly(hot if i % 2 == 0 else edge, 2.0, 1.0)
		if not _add_to_scene(ember):
			continue
		ember.global_position = at + aim.rotated(side) * (reach * t)
		var drift := aim.rotated(side * 0.35) * randf_range(10.0, 22.0) + Vector2(0, -randf_range(6.0, 16.0))
		var life := randf_range(0.12, 0.2)
		var tw := ember.create_tween()
		tw.set_parallel(true)
		tw.tween_property(ember, "global_position", ember.global_position + drift, life)
		tw.tween_property(ember, "modulate:a", 0.0, life)
		tw.chain().tween_callback(ember.queue_free)


func explosion(at: Vector2, color: Color, radius: float = 48.0) -> void:
	var is_emp := color.b > color.r + 0.15 and color.b > 0.55
	var key := "emp_burst" if is_emp else "explosion"
	var boom_tex := _vfx_texture(key)
	if boom_tex == null and key != "explosion":
		boom_tex = _vfx_texture("explosion")
	if boom_tex != null:
		var spr := Sprite2D.new()
		spr.texture = boom_tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.modulate = Color(1, 1, 1, 0.95).lerp(color, 0.35)
		var long_axis := maxf(boom_tex.get_size().x, boom_tex.get_size().y)
		var s := (radius * 2.2) / maxf(1.0, long_axis)
		spr.scale = Vector2(s, s)
		if _add_to_scene(spr):
			spr.global_position = at
			_fade_scale(spr, 1.35, 0.22)
	burst(at, color, 14, radius * 2.4, 0.28)
	burst(at, Color(1, 0.92, 0.55).lerp(color, 0.35), 8, radius * 1.5, 0.18)
	ring(at, Color(color.r, color.g, color.b, 0.9), radius, 0.28)
	ring(at, Color(1, 0.85, 0.45, 0.55), radius * 0.55, 0.16)
	var core := _make_poly(Color(1, 1, 1, 0.95).lerp(color, 0.25), maxf(6.0, radius * 0.22), 1.0)
	if _add_to_scene(core):
		core.modulate.a *= Loadout.options.opacity
		core.global_position = at
		_fade_scale(core, 2.1, 0.14)


func flame_burst(at: Vector2, dir: Vector2, color: Color, reach: float = 80.0) -> void:
	## Flamethrower cone: a few chunky flame sprites along the stream.
	var flame_tex := _vfx_texture("flame")
	if flame_tex == null:
		burst(at + dir * 40.0, color, 4, 90.0, 0.14)
		return
	var n := clampi(int(reach / 36.0), 2, 4)
	for i in range(n):
		var t := (float(i) + 0.55) / float(n)
		var spr := Sprite2D.new()
		spr.texture = flame_tex
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.modulate = Color(1, 1, 1, 0.9 - t * 0.35).lerp(color, 0.25)
		spr.rotation = dir.angle() + PI * 0.5 + randf_range(-0.12, 0.12)
		var long_axis := maxf(flame_tex.get_size().x, flame_tex.get_size().y)
		var s := (28.0 + t * 18.0) / maxf(1.0, long_axis)
		spr.scale = Vector2(s * randf_range(0.85, 1.1), s * randf_range(0.9, 1.15))
		if _add_to_scene(spr):
			spr.global_position = at + dir * (reach * t) + dir.orthogonal() * randf_range(-8.0, 8.0)
			_fade_out(spr, 0.12 + t * 0.06)


func lightning(from: Vector2, to: Vector2, color: Color = Color(0.55, 0.85, 1.0), life: float = 0.16) -> void:
	var bolt := _vfx_texture("lightning")
	if bolt != null:
		var spr := Sprite2D.new()
		spr.texture = bolt
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		spr.centered = true
		spr.modulate = Color(color.r, color.g, color.b, 0.95)
		var delta := to - from
		var dist := maxf(8.0, delta.length())
		spr.rotation = delta.angle() + PI * 0.5
		var tw := float(bolt.get_width())
		var th := float(bolt.get_height())
		spr.scale = Vector2(maxf(0.4, 14.0 / maxf(1.0, tw)), dist / maxf(1.0, th))
		if _add_to_scene(spr):
			spr.global_position = from.lerp(to, 0.5)
			_fade_out(spr, life)
	var line := Line2D.new()
	line.width = 3.5
	line.default_color = Color(color.r, color.g, color.b, 0.95)
	line.begin_cap_mode = Line2D.LINE_CAP_ROUND
	line.end_cap_mode = Line2D.LINE_CAP_ROUND
	var mid := from.lerp(to, 0.5) + Vector2(randf_range(-18, 18), randf_range(-18, 18))
	line.points = PackedVector2Array([from, mid, to])
	if not _add_to_scene(line):
		return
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
		spr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		match kind:
			"orb":
				spr.scale = Vector2(0.85, 0.85)
			"grenade":
				spr.scale = Vector2(2.0, 2.0)
				spr.modulate = Color(1, 1, 1, 1)
				glow.modulate = Color(1.0, 0.55, 0.2, 0.28)
				glow.scale = Vector2(2.4, 2.4)
			_:
				spr.scale = Vector2(0.95, 0.95)
		root.add_child(spr)
		root.modulate.a = FX_ALPHA
		return root
	# fallback polygon
	return _polygon_projectile(dtype, kind, color)


func attach_trail(host: Node2D, color: Color, width: float = 10.0, length: int = 10) -> Line2D:
	## host에 Line2D 트레일을 붙이고, 매 프레임 월드 좌표를 따라가게 한다.
	if Loadout.options.low:
		return null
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
	trail.modulate.a *= FX_ALPHA * Loadout.options.opacity
	_trails.append({"serial":host.get_meta("serial",0),"host": host, "trail": trail, "length": length, "pts": PackedVector2Array()})
	return trail


func trail_streak(at: Vector2, dir: Vector2, color: Color, length: float = 18.0) -> void:
	if Loadout.options.low:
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
	if not _add_to_scene(streak):
		return
	streak.global_position = Vector2.ZERO
	_fade_out(streak, 0.14)


func _tick_shells(delta: float) -> void:
	var i := 0
	while i < _shells.size():
		var job: Dictionary = _shells[i]
		var spr = job.get("spr")
		if not is_instance_valid(spr):
			_shells.remove_at(i)
			continue
		var dur := float(job["dur"])
		var t := float(job["t"]) + delta
		job["t"] = t
		var u := clampf(t / dur, 0.0, 1.0)
		var from: Vector2 = job["from"]
		var to: Vector2 = job["to"]
		var p := from.lerp(to, u)
		p.y -= sin(u * PI) * 120.0
		spr.global_position = p
		spr.rotation += delta * 10.0
		if u >= 1.0:
			spr.queue_free()
			_shells.remove_at(i)
			continue
		i += 1


func trail_dot(at: Vector2, color: Color) -> void:
	var d := _make_poly(Color(color.r, color.g, color.b, 0.55), randf_range(1.5, 2.8), 1.0)
	if not _add_to_scene(d):
		return
	d.global_position = at
	_fade_out(d, 0.12)


func _physics_process(delta: float) -> void:
	_tick_shells(delta)
	if _trails.is_empty():
		return
	var i := 0
	while i < _trails.size():
		var job: Dictionary = _trails[i]
		var host = job.get("host")
		var trail = job.get("trail")
		if not is_instance_valid(host) or not host.is_inside_tree() or not is_instance_valid(trail) or job.get("serial",0) != host.get_meta("serial",0):
			if is_instance_valid(trail):
				_fade_out(trail, 0.12)
			_trails.remove_at(i)
			continue
		var pts: PackedVector2Array = job["pts"]
		var p: Vector2 = host.global_position
		if pts.is_empty() or pts[pts.size() - 1].distance_to(p) >= 3.0:
			pts.append(p)
			var max_len := int(job["length"])
			while pts.size() > max_len:
				pts.remove_at(0)
			job["pts"] = pts
			trail.points = pts
		i += 1


func _vfx_texture(key: String) -> Texture2D:
	if _vfx_tex.has(key):
		return _vfx_tex[key]
	var path := VFX_DIR + key + ".png"
	if not ResourceLoader.exists(path):
		return null
	var tex: Texture2D = load(path)
	_vfx_tex[key] = tex
	return tex


func _projectile_texture(dtype: int, kind: String) -> Texture2D:
	if kind == "grenade":
		if _proj_tex.has("grenade"):
			return _proj_tex["grenade"]
		var grenade_path := PROJ_DIR + "grenade.png"
		if not ResourceLoader.exists(grenade_path):
			return null
		var grenade_tex: Texture2D = load(grenade_path)
		_proj_tex["grenade"] = grenade_tex
		return grenade_tex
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
	root.modulate.a = FX_ALPHA
	return root


func _scene() -> Node:
	return get_tree().current_scene


func _add_to_scene(node: Node) -> bool:
	var parent := _scene()
	if parent == null or not is_instance_valid(node):
		return false
	if node.get_parent() == parent:
		return true
	if node.get_parent() != null:
		return false
	parent.add_child(node)
	if node is CanvasItem:
		(node as CanvasItem).modulate.a *= FX_ALPHA
	return true

func _make_poly(color: Color, size: float, _a: float) -> Polygon2D:
	var p := Polygon2D.new()
	p.color = color
	p.polygon = PackedVector2Array([
		Vector2(-size, -size), Vector2(size, -size), Vector2(size, size), Vector2(-size, size)
	])
	return p


func _star_points(outer_r: float, inner_r: float, points: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(3, points)
	for i in range(n * 2):
		var a := -PI * 0.5 + TAU * float(i) / float(n * 2)
		var r := outer_r if i % 2 == 0 else inner_r
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts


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


func _scope_then_free(node: Node2D, delay: float) -> void:
	if not is_instance_valid(node):
		return
	node.scale = Vector2(1.22, 1.22)
	var tw := node.create_tween()
	var settle := maxf(0.05, delay * 0.55)
	tw.tween_property(node, "scale", Vector2.ONE, settle).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	var rest := maxf(0.05, delay - settle)
	tw.tween_interval(rest * 0.55)
	tw.tween_property(node, "modulate:a", 0.0, rest * 0.45)
	tw.tween_callback(node.queue_free)


func _pulse_then_free(node: Node2D, delay: float) -> void:
	if not is_instance_valid(node):
		return
	var tw := node.create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "scale", Vector2(1.35, 1.35), delay)
	tw.tween_property(node, "modulate:a", 0.2, delay)
	tw.chain().tween_callback(node.queue_free)


func pixel(at: Vector2, offset: Vector2, color: Color, duration: float, width: int) -> void:
	if Loadout.options.low or not Loadout.options.motion or not _scene():
		return
	if not get_viewport().get_visible_rect().grow(80).has_point(get_viewport().get_canvas_transform()*at):
		return
	var fragment := Polygon2D.new()
	fragment.polygon = PackedVector2Array([Vector2.ZERO,Vector2(width,0),Vector2(width,width),Vector2(0,width)])
	fragment.color = color
	fragment.modulate.a = Loadout.options.opacity
	fragment.position = at
	fragment.z_index = 10
	_scene().add_child(fragment)
	var tween := fragment.create_tween().set_parallel()
	tween.tween_property(fragment,"position",at+offset,duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tween.tween_property(fragment,"rotation",3.0,duration)
	tween.tween_property(fragment,"modulate:a",0.0,duration)
	tween.chain().tween_callback(fragment.queue_free)
