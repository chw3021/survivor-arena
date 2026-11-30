extends Node

## 저비용 플로팅 데미지. Label 풀 + 스로틀.

const POOL := 28
const MAX_PER_FRAME := 10

var pending_crit: bool = false
var _pool: Array[Label] = []
var _busy: Array[bool] = []
var _spawned_this_frame: int = 0
var _frame_id: int = -1


func _ready() -> void:
	for i in range(POOL):
		var l := Label.new()
		l.visible = false
		l.z_index = 80
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
		_pool.append(l)
		_busy.append(false)


func spawn(at: Vector2, amount: float, color: Color = Color(1, 0.92, 0.75), crit: bool = false) -> void:
	if amount < 0.5:
		return
	var fid := Engine.get_process_frames()
	if fid != _frame_id:
		_frame_id = fid
		_spawned_this_frame = 0
	if _spawned_this_frame >= MAX_PER_FRAME:
		return
	var idx := _acquire()
	if idx < 0:
		return
	_spawned_this_frame += 1
	var l: Label = _pool[idx]
	var parent := get_tree().current_scene
	if parent == null:
		_busy[idx] = false
		return
	if l.get_parent() != parent:
		if l.get_parent() != null:
			l.get_parent().remove_child(l)
		parent.add_child(l)
	var shown := int(round(amount))
	l.text = str(shown)
	var size_px := 18 if crit else 14
	var col := Color(1.0, 0.55, 0.25) if crit else color
	UiTheme.apply_font(l, size_px, col, "semibold")
	l.visible = true
	l.modulate = Color(1, 1, 1, 1)
	l.global_position = at + Vector2(randf_range(-10.0, 10.0), -18.0)
	_animate(idx, l)


func _acquire() -> int:
	for i in range(POOL):
		if not _busy[i]:
			_busy[i] = true
			return i
	return -1


func _animate(idx: int, l: Label) -> void:
	var start := l.global_position
	var life := 0.45
	var t := 0.0
	while is_instance_valid(l) and t < life:
		t += get_process_delta_time()
		var u := clampf(t / life, 0.0, 1.0)
		l.global_position = start + Vector2(0.0, -28.0 * u)
		l.modulate.a = 1.0 - u * u
		await get_tree().process_frame
	if is_instance_valid(l):
		l.visible = false
	_busy[idx] = false
