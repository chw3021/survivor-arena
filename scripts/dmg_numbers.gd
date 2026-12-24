extends Node

## 저비용 플로팅 데미지. Label 풀 + 스로틀.
## Web WASM: await-per-number blows funcref under flamethrower fire rate - drive via _process.
## Keep labels on our own CanvasLayer (no Main reparent mid physics).

const POOL := 36
const MAX_PER_FRAME := 14
const LIFE := 0.55

var pending_crit: bool = false
var _layer: CanvasLayer
var _pool: Array[Label] = []
var _busy: Array[bool] = []
var _spawned_this_frame: int = 0
var _frame_id: int = -1
# Untyped: safer on web than Array[Dictionary] across resumes.
var _anims: Array = []


func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 40
	_layer.name = "DmgNumberLayer"
	add_child(_layer)
	for i in range(POOL):
		var l := Label.new()
		l.visible = false
		l.z_index = 80
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.top_level = false
		_layer.add_child(l)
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
		if not Game.running or not is_instance_valid(l) or t >= LIFE:
			if is_instance_valid(l):
				l.visible = false
			_busy[idx] = false
			_anims.remove_at(i)
			continue
		var u := clampf(t / LIFE, 0.0, 1.0)
		var start: Vector2 = a["start"]
		# Follow world point if camera moved this frame.
		var world: Vector2 = a.get("world", start)
		var screen := _world_to_screen(world) + Vector2(0.0, -28.0 * u)
		l.global_position = screen
		l.modulate.a = 1.0 - u * u
		i += 1


func spawn(at: Vector2, amount: float, color: Color = Color(1, 0.92, 0.75), crit: bool = false) -> void:
	if Loadout.numbers == 0 or (Loadout.numbers == 1 and not crit):
		return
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
	# Defer apply so body_entered physics flush is not mid-tree-edit.
	call_deferred("_spawn_apply", idx, at, amount, color, crit)


func _spawn_apply(idx: int, at: Vector2, amount: float, color: Color, crit: bool) -> void:
	if idx < 0 or idx >= _pool.size():
		return
	var l: Label = _pool[idx]
	if not is_instance_valid(l):
		_busy[idx] = false
		return
	var shown := int(round(amount))
	l.text = ("✦ " if crit else "") + str(shown)
	var size_px := roundi((23 if crit else 14) * float(Loadout.options.number_scale))
	var col := Color("ffbb43") if crit else color
	UiTheme.apply_font(l, size_px, col, "semibold")
	l.visible = true
	l.modulate = Color(1, 1, 1, 1)
	var jitter := Vector2(randf_range(-10.0, 10.0), -18.0)
	var world := at + jitter
	var screen := _world_to_screen(world)
	l.global_position = screen
	_anims.append({
		"idx": idx,
		"label": l,
		"start": screen,
		"world": world,
		"t": 0.0,
	})


func _world_to_screen(world: Vector2) -> Vector2:
	var xf := get_viewport().get_canvas_transform()
	return xf * world


func _acquire() -> int:
	for i in range(POOL):
		if not _busy[i]:
			_busy[i] = true
			return i
	return -1
