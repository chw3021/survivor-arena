extends Control

## 왼쪽은 현재 무기, 오른쪽은 대기 무기. 실제 교체 판정은 플레이어가 즉시 처리한다.
const Art = preload("res://scripts/sun_art.gd")
const RADIUS := Vector2(62, 38)
const LAND := 0.44
const FADE_OUT := 0.63
const DURATION := 0.86
var outgoing: Texture2D
var incoming: Texture2D
var elapsed := 0.0
var turn := 0.0
var _from_turn := 0.0
var _from_alpha := 0.0
var _direction := 1.0
var _motion := true
var bottom_margin := 0.0


func _ready() -> void:
	name = "WeaponSwap"
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_stop()


func play(previous: String, current: String) -> void:
	var old_icon := AugmentCatalog.icon_texture("weapon:" + previous)
	var new_icon := AugmentCatalog.icon_texture("weapon:" + current)
	_motion = Loadout.options.motion
	# 도중에 다시 교체하면 화면에 있는 두 무기를 현재 위치에서 되돌린다.
	var reverse := visible and outgoing == new_icon and incoming == old_icon and turn < 1.0
	_from_turn = 1.0 - turn if reverse else 0.0
	_direction = -_direction if reverse else 1.0
	_from_alpha = modulate.a if visible else 0.0
	outgoing = old_icon
	incoming = new_icon
	elapsed = 0.0
	show()
	set_process(true)
	_animate()


func _stop() -> void:
	hide()
	set_process(false)
	modulate.a = 0.0


func _process(delta: float) -> void:
	elapsed += delta
	if not Game.running or elapsed >= DURATION:
		_stop()
		return
	_animate()


func _animate() -> void:
	var opacity := clampf(Loadout.options.hud_alpha, 0.45, 1.0)
	modulate.a = lerpf(_from_alpha, opacity, smoothstep(0.0, 0.09, elapsed))
	modulate.a *= 1.0 - smoothstep(FADE_OUT, DURATION, elapsed)
	# 약 0.22초에 교차하고 교체음의 잠금 소리에 맞춰 착지한다.
	var progress := smoothstep(0.06, LAND, elapsed)
	turn = lerpf(_from_turn, 1.0, progress * (1.25 - 0.25 * progress)) if _motion else 1.0
	queue_redraw()


func _orbit(t: float) -> Vector2:
	return RADIUS * Vector2(-cos(PI * t), _direction * sin(PI * t))


func _draw() -> void:
	var zoom := clampf(Loadout.options.hud_scale, 0.8, 1.2)
	var center := Vector2(size.x * 0.5, size.y - bottom_margin - 88.0 * zoom).round()
	var arc := _orbit(turn)
	var lift := sin(PI * turn)
	draw_set_transform(center, 0, Vector2.ONE * zoom)
	if _motion and not Loadout.options.low and lift > 0.01:
		for side in [-1, 1]:
			var tint := Art.GOLD if side < 0 else Art.LIGHT
			for i in 8:
				var at := maxf(_from_turn, turn - 0.035 * i)
				var last := maxf(_from_turn, at - 0.035)
				if at <= last:
					break
				draw_line(side * _orbit(at), side * _orbit(last), Color(tint, lift * (8 - i) * 0.085), 5.0 - i * 0.5)
	_arrow(-1, Art.GOLD)
	_arrow(1, Art.LIGHT)
	var settle := clampf((elapsed - LAND) / 0.15, 0.0, 1.0)
	var pulse := sin(PI * settle) if _motion else 0.0
	var tilt := 0.32 * lift * _direction
	_weapon(outgoing, center, arc, zoom, tilt, 0.0)
	_weapon(incoming, center, -arc, zoom, -tilt, pulse)
	if pulse > 0.0:
		draw_set_transform(center + Vector2(-89, -15) * zoom, 0, Vector2.ONE * zoom * pulse)
		draw_rect(Rect2(-2, -10, 4, 20), Art.GOLD)
		draw_rect(Rect2(-8, -2, 16, 4), Art.GOLD)
		draw_rect(Rect2(-2, -2, 4, 4), Art.LIGHT)


func _arrow(side: int, tint: Color) -> void:
	var x := side * (3.0 * sin(PI * turn))
	var y := side * _direction * 10
	for shadow in [true, false]:
		var offset := Vector2(x, y + (2 if shadow else 0))
		var color := Art.INK if shadow else tint
		draw_rect(Rect2(offset + Vector2(-16, -2), Vector2(32, 4)), color)
		for i in 4:
			var half := 8 - 2 * i
			draw_rect(Rect2(offset + Vector2(side * (12 + 2 * i) - 1, -half), Vector2(2, half * 2)), color)


func _weapon(icon: Texture2D, center: Vector2, at: Vector2, zoom: float, tilt: float, pulse: float) -> void:
	var active := (1.0 - at.x / RADIUS.x) * 0.5
	var width := lerpf(48.0, 72.0, active) * (1.0 + pulse * 0.1)
	var extent := icon.get_size() * (width / maxf(icon.get_width(),icon.get_height()))
	var rect := Rect2(-extent * 0.5, extent)
	draw_set_transform((center + at * zoom).round(), tilt, Vector2.ONE * zoom)
	draw_texture_rect(icon, Rect2(rect.position + Vector2(1, 4), rect.size), false, Color(0, 0, 0, 0.45))
	var tint := Color("c6c5dbb5").lerp(Color(1.26, 1.2, 1.1), active)
	draw_texture_rect(icon, rect, false, tint)
