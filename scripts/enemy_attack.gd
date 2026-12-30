extends Node2D
## 준비 중에는 적의 자식이다. 발사된 탄은 전장으로 옮겨 원래 주인이 죽어도 같은 궤적으로 날아간다.
const EDGE := Color("39192b")
const RED := Color("ff6446")
const FLARE := Color("fff3a6")
const SHOT_SPEED := 280.0
const SHOT_RADIUS := 6.0
const TARGET_RADIUS := 7.0
const SHELL_TIME := 0.85
const FIELDS := ["kind","path","radius","damage","windup","charge","flight","style","spent"]
const LIMITS := {"shot":5,"shell":3}
const GUNNERS := {"shooter":"사격 신도","skirmisher":"이동 사수","sniper":"저격수","suppressor":"제압 사수"}
# 제압 사수의 예고와 탄도에서 같은 각도를 사용한다. 중앙은 피할 수 있게 비워 둔다.
const FAN := [-0.47, -0.22, 0.22, 0.47]
const SHOT_DELAY := 0.11

var kind: String
var style := ""
var spent := 0
var path: Vector2
var radius: float
var damage: float
var windup: float
var charge := 0.0
var flight := 0.0
var target: Node2D


func _ready() -> void:
	z_index = 24
	set_physics_process(false)
	# 같은 노드가 준비와 비행을 모두 맡아 발사 때 동시 수가 두 번 집계되지 않는다.
	if kind in LIMITS:
		add_to_group("enemy_cast_" + kind)
		add_to_group("enemy_aiming")


static func at_limit(tree: SceneTree, action: String) -> bool:
	# 비행 중인 탄수와 동시에 조준하는 인원은 따로 제한한다.
	var aim_limit := 2 if Game.elapsed < 120.0 else (3 if Game.elapsed < 360.0 else 4)
	return tree.get_node_count_in_group("enemy_aiming") >= aim_limit or tree.get_node_count_in_group("enemy_cast_" + action) >= LIMITS[action]


func prepare(action: String, route: Vector2, seconds: float, reach: float, amount: float) -> void:
	kind = action
	path = route
	windup = seconds
	radius = reach
	damage = amount


func launch(player: Node2D) -> void:
	target = player
	if is_in_group("enemy_aiming"):
		remove_from_group("enemy_aiming")
	add_to_group("enemy_flights")
	set_physics_process(true)
	queue_redraw()


func _flight_time() -> float:
	if kind == "shell":
		return SHELL_TIME
	return path.length() / (510.0 if style == "sniper" else SHOT_SPEED)


func _shot_count() -> int:
	return FAN.size() if style == "suppressor" else 1


func _route(i: int) -> Vector2:
	return path.rotated(FAN[i]) if style == "suppressor" else path


# 준비 중 점선과 실제 탄이 같은 궤적을 따른다. path는 발사점 기준 변위다.
func _point(t: float) -> Vector2:
	if kind == "shell":
		var height := clampf(path.length() * 0.35, 42, 105)
		return path * t + Vector2.UP * (4.0 * height * t * (1.0 - t))
	return path * t


func _physics_process(delta: float) -> void:
	if is_queued_for_deletion() or not Game.running or Game.screen_lock:
		return
	if not is_instance_valid(target) or not target.alive:
		queue_free()
		return
	var duration := _flight_time()
	var total := duration + (_shot_count() - 1) * SHOT_DELAY
	var previous := flight
	flight = minf(flight + delta, total)
	if kind == "shot":
		# 프레임 사이를 선분으로 검사해 저사양 기기에서도 탄이 플레이어를 건너뛰지 않는다.
		var body := to_local(target.global_position)
		for i in _shot_count():
			var delay := i * SHOT_DELAY
			if spent & (1 << i) or flight <= delay or previous >= delay + duration:
				continue
			var route := _route(i)
			var from := route * maxf(0.0, (previous - delay) / duration)
			var at := route * minf(1.0, (flight - delay) / duration)
			var hit := Geometry2D.get_closest_point_to_segment(body, from, at)
			if body.distance_to(hit) <= radius + TARGET_RADIUS:
				spent |= 1 << i
				target.take_damage(damage, false, GUNNERS.get(style, "사격 신도"))
				Vfx.hit_spark(to_global(hit), RED)
		if spent == (1 << _shot_count()) - 1:
			queue_free()
			return
	if flight >= total:
		if kind == "shell":
			var center := to_global(path)
			Vfx.explosion(center, RED, radius)
			Sfx.play("explosion", 0.95, -6.0, 40)
			if center.distance_to(target.global_position) <= radius:
				target.take_damage(damage, false, "폭격")
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var active := is_physics_processing()
	var fill := minf(1.0, charge / windup)
	var accent := Color.WHITE if Loadout.options.contrast else FLARE
	if not active:
		draw_arc(Vector2.ZERO, 22, -PI/2, TAU-PI/2, 24, EDGE, 5)
		draw_arc(Vector2.ZERO, 22, -PI/2, TAU*fill-PI/2, 24, accent, 3)
	match kind:
		"shell":
			_target(path, (charge + flight) / (windup + SHELL_TIME), accent)
			if not active:
				for i in range(0, 24, 2):
					var a := _point(i / 24.0)
					var b := _point((i + 1) / 24.0)
					draw_line(a, b, EDGE, 4)
					draw_line(a, b, accent, 2)
		"shot", "dash":
			if not active:
				if kind == "dash":
					var dir := path.normalized()
					draw_line(dir * 22, path, Color("fc3b2966"), radius * 2)
					for side in [-1, 1]:
						var offset := dir.orthogonal() * radius * float(side)
						draw_line(dir * 22 + offset, path + offset, RED, 2)
				for i in _shot_count():
					_sight(_route(i), fill, accent)
		"pull", "explode":
			_target(Vector2.ZERO, fill, accent)
	if active:
		for i in _shot_count():
			var t := (flight - i * SHOT_DELAY) / _flight_time()
			if t < 0 or t > 1 or spent & (1 << i):
				continue
			var at := _point(t) if kind == "shell" else _route(i) * t
			var tail := maxf(t - 0.05, 0)
			var previous := _point(tail) if kind == "shell" else _route(i) * tail
			var size := 9.0 if kind == "shell" else radius
			draw_line(previous, at, Color("ff663496"), size)
			# 두 픽셀 격자에 십자형 광점과 짙은 외곽선을 찍는다.
			var center := at.snapped(Vector2(2, 2))
			for layer in 3:
				var extent := size + 3 if layer == 0 else (size if layer == 1 else size * 0.5)
				var color := EDGE if layer == 0 else (RED if layer == 1 else accent)
				var half := Vector2(extent, ceilf(extent * 0.6))
				draw_rect(Rect2(center - half, half * 2), color)
				half = Vector2(half.y, half.x)
				draw_rect(Rect2(center - half, half * 2), color)


func _sight(route: Vector2, fill: float, accent: Color) -> void:
	var dir := route.normalized()
	var start := dir * 22
	var width := 4.0 if style == "sniper" else 2.0
	draw_line(start, route, EDGE, width + 3)
	draw_line(start, route, RED, width)
	draw_line(start, start.lerp(route, fill), accent, width)
	for side in [-1, 1]:
		draw_line(route, route - dir.rotated(side * 0.6) * 13, accent, 3)
		if style == "sniper":
			var offset := dir.orthogonal() * float(side) * 10
			draw_dashed_line(start + offset, route + offset, RED, 2, 9)


func _target(center: Vector2, fill: float, accent: Color) -> void:
	var tint := Color("ab83ff") if kind == "pull" else RED
	draw_circle(center, radius, Color(tint, 0.09 + 0.14 * fill))
	var axis := Vector2(1, -1).normalized()
	var d := -radius + 6.0
	while d < radius:
		var mid := center + axis.orthogonal() * d
		var extent := axis * sqrt(maxf(0.0, radius * radius - d * d))
		draw_line(mid - extent, mid + extent, Color(tint, 0.6), 2)
		d += 12.0
	draw_arc(center, radius, 0, TAU, 48, EDGE, 5)
	draw_arc(center, radius, 0, TAU, 48, tint, 3)
	draw_arc(center, radius, -PI/2, TAU*fill-PI/2, 48, accent, 3)
	for dir in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		draw_line(center + dir * (radius - 8), center + dir * (radius + 4), accent, 3)
	if kind == "shell":
		draw_line(center - Vector2.RIGHT * 9, center + Vector2.RIGHT * 9, accent, 2)
		draw_line(center - Vector2.UP * 9, center + Vector2.UP * 9, accent, 2)
