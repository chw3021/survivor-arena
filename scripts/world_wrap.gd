class_name WorldWrap
extends Object

## 필드 한 바퀴. 타일 격자 크기와 같아야 좌우/상하가 맞물린다.
const TILE := 128
const CELLS := Vector2i(48, 36)
const SIZE := Vector2(CELLS.x * TILE, CELLS.y * TILE)


## origin 기준으로 가장 가까운 사본 위치. 화면 안에서 끊기지 않게 쓴다.
static func wrap_near(pos: Vector2, origin: Vector2) -> Vector2:
	var half := SIZE * 0.5
	var d := pos - origin
	d.x = wrapf(d.x, -half.x, half.x)
	d.y = wrapf(d.y, -half.y, half.y)
	return origin + d
