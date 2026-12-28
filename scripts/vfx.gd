extends Node
## 모든 전투 효과의 월드 좌표를 한 픽셀 캔버스로 보낸다. 전투 판정이나 난수는 쓰지 않는다.
const SpriteBank := preload("res://scripts/sprite_bank.gd")
const FX_ALPHA := 0.78
const Canvas := preload("res://scripts/combat_pixels.gd")
var _canvas: Node2D
var _pixels: Node2D
var quiet := DisplayServer.get_name() == "headless"
var _trails: Array = []


func paint(kind: String, at: Vector2, end: Vector2, tint: Color, radius: float, life: float, extra := 0.0, joint := false) -> void:
	if quiet or life <= 0.0:
		return
	var scene := get_tree().current_scene
	if not scene:
		return
	if not is_instance_valid(_canvas) or _canvas.get_parent() != scene:
		_canvas = Canvas.new()
		scene.add_child(_canvas)
	_canvas.emit_fx(kind,at,end,tint,radius,life,extra,joint)


func burst(at: Vector2, color: Color, count := 10, speed := 140.0, life := 0.35) -> void:
	paint("burst",at,at,color,speed*life,life,count)


func ring(at: Vector2, color: Color, radius: float, life := 0.25) -> void:
	paint("ring",at,at,color,radius,life)


func telegraph_dot(at: Vector2, color: Color, delay: float) -> void:
	paint("target",at,at,color,10,delay)


func telegraph_strike(at: Vector2, color: Color, delay: float, radius := 24.0) -> void:
	paint("target",at,at,color,radius,delay)


func sniper_scope(at: Vector2, color: Color, delay: float, radius := 18.0) -> void:
	paint("scope",at,at,color,radius,delay)


func scope_shatter(at: Vector2, color: Color) -> void:
	paint("shatter",at,at,color,32,0.24)


func air_strike_mark(at: Vector2, delay: float, radius: float) -> void:
	paint("air",at,at,Color("ff7051"),radius,delay)


func launch_mortar_shell(from: Vector2, to: Vector2, duration: float) -> void:
	paint("shell",from,to,Color("ffc563"),7,duration)


func enemy_mark(at: Vector2, delay: float, radius := 24.0) -> void:
	paint("danger",at,at,Color("b3f43e"),radius,delay)


func enemy_blast(at: Vector2, radius := 48.0) -> void:
	paint("blast",at,at,Color("b3f43e"),radius,0.32)


func sky_beam(from: Vector2, to: Vector2, color: Color, life := 0.4) -> void:
	paint("beam",from,to,color,8,life)


func mine_marker(at: Vector2, life: float, radius := 20.0) -> void:
	paint("mine",at,at,Color("ff703d"),radius,life)


func muzzle_flash(at: Vector2, dir: Vector2, color: Color) -> void:
	paint("flash",at,at+dir*28,color,8,0.10)


func hit_spark(at: Vector2, color: Color) -> void:
	paint("spark",at,at,color,16,0.13)


func laser_blast(at: Vector2, color: Color, radius := 28.0) -> void:
	paint("laser",at,at,color,radius,0.32)


func fire_patch(at: Vector2, radius: float, color: Color, life: float) -> void:
	paint("fire",at,at,color,radius,life)


func flame_cone(at: Vector2, dir: Vector2, color: Color, reach := 120.0, spread := 0.55) -> void:
	paint("cone",at,at+dir*reach,color,reach,0.20,spread)


func explosion(at: Vector2, color: Color, radius := 48.0) -> void:
	paint("blast",at,at,color,radius,0.31)


func flame_burst(at: Vector2, dir: Vector2, color: Color, reach := 80.0) -> void:
	paint("cone",at,at+dir*reach,color,reach,0.24,0.88)


func lightning(from: Vector2, to: Vector2, color := Color("8ad9ff"), life := 0.16) -> void:
	paint("arc",from,to,color,5,life)


func dual(player: Node2D, first: String, dir: Vector2, primary: Color, secondary: Color) -> void:
	if quiet: return
	var gun := Sprite2D.new()
	gun.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	gun.z_index = 18
	gun.rotation = dir.angle()
	gun.flip_v = dir.x<0
	gun.texture = load("res://assets/icons/held/%s.png" % first)
	var size := gun.texture.get_size()
	gun.scale = Vector2.ONE*78.0/maxf(size.x,size.y)
	var grip := SpriteBank.held(gun,first)
	var side := dir.orthogonal() * (-1.0 if dir.x < 0 else 1.0)
	gun.position = dir*12 + side*27 + Vector2(grip.x*signf(dir.x),grip.y)
	gun.modulate.a = float(Loadout.options.opacity)
	player.add_child(gun)
	muzzle_flash(gun.global_position+dir*35,dir,primary)
	muzzle_flash(player.global_position+dir*54,dir,secondary)
	paint("shatter",gun.global_position+dir*35,gun.global_position,primary,30,0.25,0,true)
	var tween := gun.create_tween()
	tween.tween_interval(0.28)
	tween.tween_property(gun,"modulate:a",0.0,0.17)
	tween.tween_callback(gun.queue_free)


func projectile_visual(dtype: int, kind := "bullet") -> Node2D:
	if quiet:
		return Node2D.new()
	var node := preload("res://scripts/pixel_projectile.gd").new()
	node.tint = DamageTypes.TYPE_COLORS.get(dtype,Color("ffdd89"))
	node.kind = kind
	node.modulate.a = float(Loadout.options.opacity)
	return node


func attach_trail(host: Node2D, color: Color, width := 10.0, length := 10) -> void:
	if quiet or Loadout.options.low or not Loadout.options.motion:
		return
	_trails.append({"host":host,"serial":host.get_meta("serial",0),"at":host.global_position,"width":width,"color":color,"life":length/60.0})


func trail_streak(at: Vector2, dir: Vector2, color: Color, length := 18.0) -> void:
	if not Loadout.options.low:
		paint("streak",at-dir*length,at,color,4,0.105)


func trail_dot(at: Vector2, color: Color) -> void:
	paint("spark",at,at,color,5,0.10)


func _physics_process(_delta: float) -> void:
	for i in range(_trails.size()-1,-1,-1):
		var job: Dictionary = _trails[i]
		var host = job.host
		if not is_instance_valid(host) or not host.is_inside_tree() or host.get_meta("serial",0) != job.serial:
			_trails.remove_at(i)
		elif host.global_position.distance_squared_to(job.at) > 90:
			paint("tail",job.at,host.global_position,job.color,job.width,job.life)
			job.at = host.global_position


func pixel(at: Vector2, offset: Vector2, color: Color, duration: float, width: int, gravity := 0.0) -> void:
	if quiet or Loadout.options.low or not Loadout.options.motion or not get_tree().current_scene:
		return
	if not get_viewport().get_visible_rect().grow(80).has_point(get_viewport().get_canvas_transform()*at):
		return
	if not is_instance_valid(_pixels) or _pixels.get_parent() != get_tree().current_scene:
		_pixels = preload("res://scripts/pixel_fx.gd").new()
		get_tree().current_scene.add_child(_pixels)
	_pixels.emit_pixel(at,offset,color,duration,width,gravity)
