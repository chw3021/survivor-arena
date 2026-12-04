class_name WorldWrap
extends Object

## 화면 한 장 크기. 뷰포트(1280x720)와 같아야 끝이 화면 끝이다.
## layout: grid 3x3 반복 / ew 좌우만 / ns 상하만 / open 사방. 막힌 축은 0번 방에 고정.
const ROOM := Vector2(1280, 720)
const TILE := 128
const CELLS := Vector2i(30, 17)
const EDGE_MARGIN := 36.0

static var layout: String = "open"


static func configure(id: String) -> void:
	if id == "grid" or id == "ew" or id == "ns" or id == "open":
		layout = id
	else:
		layout = "open"


static func is_grid() -> bool:
	return layout == "grid"


static func open_x() -> bool:
	return layout != "ns"


static func open_y() -> bool:
	return layout != "ew"


static func wrap_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(posmod(cell.x, 3), posmod(cell.y, 3))


static func room_center(cell: Vector2i) -> Vector2:
	if is_grid():
		return Vector2((float(cell.x) - 1.0) * ROOM.x, (float(cell.y) - 1.0) * ROOM.y)
	return Vector2(float(cell.x) * ROOM.x, float(cell.y) * ROOM.y)


static func room_rect(cell: Vector2i) -> Rect2:
	var c := room_center(cell)
	return Rect2(c - ROOM * 0.5, ROOM)


static func room_of(pos: Vector2) -> Vector2i:
	var origin := room_center(Vector2i.ZERO) - ROOM * 0.5
	var local := pos - origin
	var cell := Vector2i(int(floor(local.x / ROOM.x)), int(floor(local.y / ROOM.y)))
	if is_grid():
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
