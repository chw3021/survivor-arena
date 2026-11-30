extends Node

## 저비용 플로팅 데미지. Label 풀 + 스로틀.
## Web WASM: await-per-number blows funcref under flamethrower fire rate - drive via _process.

const POOL := 28
const MAX_PER_FRAME := 10
const LIFE := 0.45

var pending_crit: bool = false
var _pool: Array[Label] = []
var _busy: Array[bool] = []
var _spawned_this_frame: int = 0
var _frame_id: int = -1
# Untyped: safer on web than Array[Dictionary] across resumes.
var _anims: Array = []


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


func _process(delta: float) -> void:
	if _anims.is_empty():
		return
	var i := 0
	while i < _anims.size():
		var a: Dictionary = _anims[i]
		var idx := int(a["idx"])
		var l: Label = a["label"]
		var t := float(a["t"]) + delta
		a["t"] = t
		if not is_instance_valid(l) or t >= LIFE:
			if is_instance_valid(l):
				l.visible = false
			_busy[idx] = false
			_anims.remove_at(i)
			continue
		var u := clampf(t / LIFE, 0.0, 1.0)
		var start: Vector2 = a["start"]
		l.global_position = start + Vector2(0.0, -28.0 * u)
		l.modulate.a = 1.0 - u * u
		i += 1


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
	# Defer reparent: physics body_entered must not remove/add_child into Main mid-flush.
	call_deferred("_spawn_apply", idx, at, amount, color, crit)


func _spawn_apply(idx: int, at: Vector2, amount: float, color: Color, crit: bool) -> void:
	if idx < 0 or idx >= _pool.size():
		return
	var l: Label = _pool[idx]
	if not is_instance_valid(l):
		_busy[idx] = false
		return
	var parent := get_tree().current_scene
	if parent == null or not is_instance_valid(parent):
		_busy[idx] = false
		return
	if not _ensure_under(l, parent):
		_busy[idx] = false
		return
	var shown := int(round(amount))
	l.text = str(shown)
	var size_px := 18 if crit else 14
	var col := Color(1.0, 0.55, 0.25) if crit else color
	UiTheme.apply_font(l, size_px, col, "semibold")
	l.visible = true
	l.modulate = Color(1, 1, 1, 1)
	l.global_position = at + Vector2(randf_range(-10.0, 10.0), -18.0)
	_anims.append({
		"idx": idx,
		"label": l,
		"start": l.global_position,
		"t": 0.0,
	})


func _ensure_under(l: Label, parent: Node) -> bool:
	var cur := l.get_parent()
	if cur == parent:
		return true
	if cur != null:
		# reparent avoids "already has a parent" if remove/add races
		if is_instance_valid(cur):
			l.reparent(parent)
		else:
			parent.add_child(l)
	else:
		parent.add_child(l)
	return l.get_parent() == parent


func _acquire() -> int:
	for i in range(POOL):
		if not _busy[i]:
			_busy[i] = true
			return i
	return -1
