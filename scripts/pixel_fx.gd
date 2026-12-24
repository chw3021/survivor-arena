extends Node2D

# 한 캔버스의 고정 슬롯을 재사용한다. 연출은 전투 난수를 소비하지 않는다.
const LIMIT := 192
var slots := []
var count := 0
var frame := -1
var budget := 0


func _ready() -> void:
	z_index = 10
	for i in LIMIT:
		slots.append({})
	set_process(false)


func emit_pixel(at: Vector2, offset: Vector2, color: Color, seconds: float, width: int, gravity: float) -> void:
	if frame != Engine.get_process_frames():
		frame = Engine.get_process_frames()
		budget = 32
	if budget <= 0 or count >= LIMIT:
		return
	budget -= 1
	var slot: Dictionary = slots[count]
	slot.at = at
	slot.offset = offset
	slot.color = color
	slot.life = seconds
	slot.age = 0.0
	slot.width = width
	slot.gravity = gravity
	count += 1
	set_process(true)


func _process(delta: float) -> void:
	for i in range(count-1,-1,-1):
		var slot: Dictionary = slots[i]
		slot.age += delta
		if slot.age >= slot.life:
			count -= 1
			slots[i] = slots[count]
			slots[count] = slot
	queue_redraw()
	set_process(count>0)


func _draw() -> void:
	for i in count:
		var s: Dictionary = slots[i]
		var t: float = s.age / s.life
		var pos: Vector2 = s.at + s.offset*t*(2.0-t) + Vector2.DOWN*s.gravity*t*t
		var tint: Color = s.color
		tint.a *= (1.0-t)*float(Loadout.options.opacity)
		draw_rect(Rect2(pos.round(),Vector2.ONE*s.width),tint)
