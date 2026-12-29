class_name WorldWrap
extends Object

## 구조물/격자 칸 크기. 카메라는 칸에 고정하지 않고 플레이어를 따라간다.
## layout: oval 타원 / grid 3x3 / room 1x1 / ew 좌우만 / ns 상하만 / open 사방. 막힌 축은 0번 방에 고정.
const ROOM_BASE := Vector2(1280, 720)
const DEFAULT_MAP_SCALE := 0.5
const MAX_MAP_SCALE := 1.6
# 0%에서도 1×1 방의 양쪽 경계(각 56px) 사이에 전투 공간을 남긴다.
const MIN_ROOM_SCALE := 0.35
static var ROOM := ROOM_BASE * DEFAULT_MAP_SCALE
static var map_scale := DEFAULT_MAP_SCALE
const TILE := 128
const CELLS := Vector2i(30, 17)
const EDGE_MARGIN := 36.0

static var layout: String = "open"


static func apply_map_scale(scale: float) -> void:
	map_scale = clampf(scale, 0.0, MAX_MAP_SCALE)
	var size_scale := map_scale
	if map_scale < DEFAULT_MAP_SCALE:
		size_scale = lerpf(MIN_ROOM_SCALE, DEFAULT_MAP_SCALE, map_scale / DEFAULT_MAP_SCALE)
	# 타원의 두 반지름에 같은 배율을 적용해 16:9 비율과 두 배 면적을 유지한다.
	ROOM = ROOM_BASE * size_scale * (sqrt(2.0) if layout == "oval" else 1.0)


static func box_span() -> Vector2i:
	if layout == "oval":
		return Vector2i(2, 2)
	if layout == "room":
		return Vector2i(1, 1)
	if layout == "grid":
		return Vector2i(3, 3)
	return Vector2i.ZERO


static func is_boxed() -> bool:
	return box_span() != Vector2i.ZERO


## 부쉬 울타리 안쪽. 플레이어와 적이 울타리 충돌면에 멈추는 여백.
static func box_pad() -> float:
	return 56.0


static func grid_bounds() -> Rect2:
	var span := box_span()
	if span == Vector2i.ZERO:
		span = Vector2i(3, 3)
	var origin := room_center(Vector2i.ZERO) - ROOM * 0.5
	return Rect2(origin, ROOM * Vector2(span))


static func clamp_ellipse(pos: Vector2, center: Vector2, radii: Vector2) -> Vector2:
	var local := (pos - center) / radii
	if local.length_squared() <= 1.0:
		return pos
	return center + local.normalized() * radii


static func clamp_box(pos: Vector2, margin: float) -> Vector2:
	if layout == "oval":
		return clamp_ellipse(pos, Vector2.ZERO, ROOM - Vector2.ONE * margin)
	var rect := grid_bounds().grow(-margin)
	return pos.clamp(rect.position, rect.end)


static func xp_required(current_level: int, ten_minute: bool = false) -> int:
	var lv := maxi(1, current_level)
	if lv <= 1:
		return 14
	var n := float(lv - 1)
	# 선형에 거듭제곱을 얹어서 고레벨일수록 다음 레벨이 멀어진다.
	var base := roundi(12.0 + n * 3.8 + pow(n, 1.62) * 1.05)
	# 장비 획득과 실버 특성 분리로 늘어난 선택 비용을 10분 전투 중후반에 보완한다.
	if ten_minute:
		var scale := 1.0 + 1.6 * minf(1.0, (n + 4.0) / 17.0)
		scale -= 0.7 * clampf((lv - 13.0) / 13.0, 0.0, 1.0)
		return roundi(base * scale)
	return base


static func pressure_at(elapsed: float) -> float:
	if elapsed < 30.0:
		return 0.35
	var cycle := fmod(elapsed - 30.0, 70.0)
	if cycle < 42.0:
		return 1.0
	return 0.38


static func archetype_at(elapsed: float, pressure: float, roll: float) -> String:
	var bomber := elapsed >= 180.0
	var kamikaze := elapsed >= 270.0
	var charger := elapsed >= 420.0
	var puller := elapsed >= 720.0
	var r := clampf(roll, 0.0, 0.999)
	if pressure < 0.7:
		if r < 0.08:
			return "shooter"
		if kamikaze and r < 0.12:
			return "kamikaze"
		if r < 0.82:
			return "walker"
		if puller and r > 0.97:
			return "puller"
		if charger and r > 0.92:
			return "runner"
		if bomber:
			return "bomber"
		return "walker"
	# 원거리 공격이 몰리지 않도록 폭격병 도입 이후 사격병 비중을 낮춘다.
	if r < (0.10 if bomber else 0.18):
		return "shooter"
	if kamikaze and r < 0.17:
		return "kamikaze"
	if not bomber:
		return "walker"
	if not charger:
		if r < 0.72:
			return "walker"
		return "bomber"
	if not puller:
		if r < 0.55:
			return "walker"
		if r < 0.72:
			return "bomber"
		return "runner"
	if r < 0.44:
		return "walker"
	if r < 0.55:
		return "bomber"
	if r < 0.8:
		return "runner"
	return "puller"


static func configure(id: String) -> void:
	if id == "oval" or id == "grid" or id == "room" or id == "ew" or id == "ns" or id == "open":
		layout = id
	else:
		layout = "open"
	apply_map_scale(map_scale)


static func is_grid() -> bool:
	return layout == "grid"


static func open_x() -> bool:
	return layout != "ns"


static func open_y() -> bool:
	return layout != "ew"


static func wrap_cell(cell: Vector2i) -> Vector2i:
	var span := box_span()
	if span == Vector2i.ZERO:
		span = Vector2i(3, 3)
	return Vector2i(posmod(cell.x, span.x), posmod(cell.y, span.y))


static func room_center(cell: Vector2i) -> Vector2:
	if is_boxed():
		var shift := Vector2(box_span() - Vector2i.ONE) * 0.5
		return (Vector2(cell) - shift) * ROOM
	return Vector2(float(cell.x) * ROOM.x, float(cell.y) * ROOM.y)


static func room_rect(cell: Vector2i) -> Rect2:
	var c := room_center(cell)
	return Rect2(c - ROOM * 0.5, ROOM)


static func room_of(pos: Vector2) -> Vector2i:
	var origin := room_center(Vector2i.ZERO) - ROOM * 0.5
	var local := pos - origin
	var cell := Vector2i(int(floor(local.x / ROOM.x)), int(floor(local.y / ROOM.y)))
	if is_boxed():
		return wrap_cell(cell)
	if not open_x():
		cell.x = 0
	if not open_y():
		cell.y = 0
	return cell


static func entry_pos(cell: Vector2i, exit_dir: Vector2i, fallback: Vector2) -> Vector2:
	var rect := room_rect(cell)
	var p := fallback
	var m := EDGE_MARGIN
	if exit_dir.x < 0:
		p.x = rect.end.x - m
	elif exit_dir.x > 0:
		p.x = rect.position.x + m
	if exit_dir.y < 0:
		p.y = rect.end.y - m
	elif exit_dir.y > 0:
		p.y = rect.position.y + m
	p.x = clampf(p.x, rect.position.x + m, rect.end.x - m)
	p.y = clampf(p.y, rect.position.y + m, rect.end.y - m)
	return p


static func clamp_closed(pos: Vector2, cell: Vector2i, margin: float) -> Vector2:
	var rect := room_rect(cell)
	var p := pos
	if not open_x():
		p.x = clampf(p.x, rect.position.x + margin, rect.end.x - margin)
	if not open_y():
		p.y = clampf(p.y, rect.position.y + margin, rect.end.y - margin)
	return p


## 화면 안에서 끝나는 사거리. 무제한/장거리도 화면 끝에서 멈춘다.
static func clip_reach(origin: Vector2, dir: Vector2, reach: float, rect: Rect2) -> float:
	var d := dir
	if d.length_squared() < 0.0001:
		return 0.0
	d = d.normalized()
	var t := reach
	if absf(d.x) > 0.0001:
		var bound_x := rect.position.x if d.x < 0.0 else rect.end.x
		var tx := (bound_x - origin.x) / d.x
		if tx > 0.0:
			t = minf(t, tx)
	if absf(d.y) > 0.0001:
		var bound_y := rect.position.y if d.y < 0.0 else rect.end.y
		var ty := (bound_y - origin.y) / d.y
		if ty > 0.0:
			t = minf(t, ty)
	return maxf(12.0, t)
