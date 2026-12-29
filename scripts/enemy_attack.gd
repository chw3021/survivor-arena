extends Node2D
## 준비 중에는 적의 자식이다. 발사된 탄은 전장으로 옮겨 원래 주인이 죽어도 같은 궤적으로 날아간다.
const EDGE := Color("39192b")
const RED := Color("ff6446")
const FLARE := Color("fff3a6")
const SHOT_SPEED := 280.0
const SHOT_RADIUS := 6.0
const TARGET_RADIUS := 7.0
const SHELL_TIME := 0.85
const FIELDS := ["kind","path","radius","damage","windup","charge","flight"]
const LIMITS := {"shot":5,"shell":3}

var kind: String
var path: Vector2
var radius: float
var damage: float
var windup: float
var charge := 0.0
var flight := 0.0
var target: Node2D


func _ready() -> void:
	z_index = 12
	set_physics_process(false)
	# 같은 노드가 준비와 비행을 모두 맡아 발사 때 동시 수가 두 번 집계되지 않는다.
	if kind in LIMITS:
		add_to_group("enemy_cast_" + kind)


static func at_limit(tree: SceneTree, action: String) -> bool:
	return tree.get_node_count_in_group("enemy_cast_" + action) >= LIMITS[action]


func prepare(action: String, route: Vector2, seconds: float, reach: float, amount: float) -> void:
	kind = action
	path = route
	windup = seconds
	radius = reach
	damage = amount


func launch(player: Node2D) -> void:
	target = player
	add_to_group("enemy_flights")
	set_physics_process(true)
	queue_redraw()


func _flight_time() -> float:
	return SHELL_TIME if kind == "shell" else path.length() / SHOT_SPEED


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
	var total := _flight_time()
	var from := _point(flight / total)
	flight = minf(flight + delta, total)
	var at := _point(flight / total)
	if kind == "shot":
		# 프레임 사이를 선분으로 검사해 저사양 기기에서도 탄이 플레이어를 건너뛰지 않는다.
		var body := to_local(target.global_position)
		var hit := Geometry2D.get_closest_point_to_segment(body, from, at)
		if body.distance_to(hit) <= SHOT_RADIUS + TARGET_RADIUS:
			target.take_damage(damage, false, "사격 신도")
			Vfx.hit_spark(to_global(hit), RED)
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
			var dir := path.normalized()
			if not active:
				if kind == "dash":
					draw_line(dir * 22, path, Color("fc3b2966"), radius * 2)
					for side in [-1, 1]:
						var offset := dir.orthogonal() * radius * float(side)
						draw_line(dir * 22 + offset, path + offset, RED, 2)
				draw_line(dir * 22, path, Color("39192ba8"), 4)
				draw_line(dir * 22, path, RED, 2)
				draw_line(dir * 22, (dir * 22).lerp(path, fill), accent, 2)
				for side in [-1, 1]:
					draw_line(path, path - dir.rotated(side * 0.6) * 13, accent, 3)
		"pull", "explode":
			_target(Vector2.ZERO, fill, accent)
	if active:
		var t := flight / _flight_time()
		var at := _point(t)
		var previous := _point(maxf(t - 0.05, 0))
		var size := 9.0 if kind == "shell" else SHOT_RADIUS
		draw_line(previous, at, Color("ff663496"), size)
		draw_circle(at, size + 2, EDGE)
		draw_circle(at, size, RED)
		draw_circle(at, size * 0.6, accent)


func _target(center: Vector2, fill: float, accent: Color) -> void:
	var tint := Color("ab83ff") if kind == "pull" else RED
	draw_circle(center, radius, Color(tint, 0.09 + 0.14 * fill))
	draw_arc(center, radius, 0, TAU, 48, EDGE, 5)
	draw_arc(center, radius, 0, TAU, 48, tint, 3)
	draw_arc(center, radius, -PI/2, TAU*fill-PI/2, 48, accent, 3)
	for dir in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
		draw_line(center + dir * (radius - 8), center + dir * (radius + 4), accent, 3)
	if kind == "shell":
		draw_line(center - Vector2.RIGHT * 9, center + Vector2.RIGHT * 9, accent, 2)
		draw_line(center - Vector2.UP * 9, center + Vector2.UP * 9, accent, 2)
