extends RefCounted

# 표시 전용. 프레임 이벤트로 공격이나 충돌을 실행하지 않는다.
const PATH := "res://data/sprite_sheets.json"
const Art := preload("res://scripts/sun_art.gd")
# 도감 16칸을 전투상의 정수 픽셀 격자에 맞춘다. 실제 충돌 반경은 적 스크립트의 값을 유지한다.
const PIXEL_SIZE := {"elite":3,"temple":3,"altar":3,"bruiser":3}
static var config: Dictionary = read_config()
static var cache := {}


static func read_config() -> Dictionary:
	var raw = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if raw is Dictionary and raw.get("actors") is Dictionary and raw.get("weapons") is Dictionary:
		return raw
	push_warning("Invalid sprite manifest. Using default visuals.")
	return {"actors":{},"weapons":{}}


static func vec(pair, fallback := Vector2.ZERO) -> Vector2:
	if pair is Array and pair.size() == 2:
		return Vector2(float(pair[0]),float(pair[1]))
	return fallback


static func frames(key: String) -> SpriteFrames:
	if cache.has(key):
		return cache[key]
	if not config.actors.get(key) is Dictionary:
		return null
	var spec: Dictionary = config.actors[key]
	var path: String = spec.get("file","")
	if path.is_empty() or not ResourceLoader.exists(path) or not spec.get("clips") is Dictionary:
		return null
	var tex := load(path) as Texture2D
	var cell := vec(spec.get("cell"))
	if tex == null or cell.x < 1 or cell.y < 1:
		return null
	var sheet := SpriteFrames.new()
	sheet.remove_animation("default")
	for state in spec.clips:
		var clip = spec.clips[state]
		if not clip is Array or clip.size() != 3:
			continue
		var row := int(clip[0])
		var count := int(clip[1])
		if row < 0 or count < 1 or cell.y*(row+1)>tex.get_height() or cell.x*count>tex.get_width():
			continue
		sheet.add_animation(state)
		sheet.set_animation_speed(state,clampf(clip[2],1,60))
		sheet.set_animation_loop(state,state in ["idle","walk"])
		for x in count:
			var frame := AtlasTexture.new()
			frame.atlas = tex
			frame.region = Rect2(Vector2(x,row)*cell,cell)
			sheet.add_frame(state,frame)
	if not sheet.has_animation("idle"):
		return null
	cache[key] = sheet
	return sheet


static func bind(actor: Node2D, key: String) -> void:
	var sheet := frames(key)
	var fallback_player := key == "player" and sheet == null
	if fallback_player:
		var hero_key: String = "player:" + Loadout.costume
		if not cache.has(hero_key):
			cache[hero_key] = preload("res://scripts/pixel_survivor.gd").frames(Loadout.costume)
		sheet = cache[hero_key]
	var portrait: bool = sheet == null and Art.monster_data.palettes.has(key)
	if portrait:
		var cache_key := "guide:" + key
		if not cache.has(cache_key):
			var still := SpriteFrames.new()
			still.rename_animation("default","idle")
			still.add_frame("idle",Art.monster(key))
			cache[cache_key] = still
		sheet = cache[cache_key]
	if not sheet:
		return
	var spec: Dictionary = config.actors.get(key,{})
	var sprite: AnimatedSprite2D
	if actor.has_meta("art"):
		sprite = actor.get_meta("art")
		pose(actor,"",Vector2.ZERO,0)
	else:
		sprite = AnimatedSprite2D.new()
		sprite.name = "ArtistSprite"
		actor.add_child(sprite)
		actor.set_meta("art",sprite)
	sprite.sprite_frames = sheet
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	if portrait:
		sprite.scale = Vector2.ONE*float(PIXEL_SIZE.get(key,4 if key.begins_with("boss_") else 2))/4
		sprite.position = Vector2.ZERO
		sprite.set_meta("portrait",key)
		sprite.animation = "idle"
		sprite.pause()
	else:
		if sprite.has_meta("portrait"):
			sprite.remove_meta("portrait")
		sprite.scale = Vector2.ONE*clampf(spec.get("scale",1),0.01,20)
		sprite.position = vec(spec.get("offset"))
		sprite.play("idle")
	if fallback_player:
		sprite.scale = Vector2(2,2)
		sprite.z_index = 4
		sprite.set_meta("hero",true)
		# 게임 시계가 멈춘 동안에도 AnimatedSprite2D가 재생되지 않도록 직접 진행한다.
		sprite.pause()
	actor.get_node("BodyVisual").hide()
	for child in actor.get_children():
		if child.has_meta("rank_art"):
			child.hide()


static func cue(actor: Node2D, state: String) -> void:
	if not actor.has_meta("art"):
		return
	var sprite: AnimatedSprite2D = actor.get_meta("art")
	if not sprite.sprite_frames.has_animation(state):
		return
	sprite.stop()
	sprite.play(state)
	if state == "death":
		actor.remove_meta("art")
		sprite.reparent(actor.get_parent())
		sprite.animation_finished.connect(sprite.queue_free,CONNECT_ONE_SHOT)


static func move(actor: Node2D, facing: Vector2) -> void:
	if not actor.has_meta("art"):
		return
	var sprite: AnimatedSprite2D = actor.get_meta("art")
	var portrait := sprite.has_meta("portrait")
	if portrait:
		var tint := Color(1.75,1.75,1.75) if actor._flash_left > 0.0 else (Color(0.65,0.86,1.35) if actor.stun_left > 0.0 else Color.WHITE)
		if sprite.modulate != tint:
			sprite.modulate = tint
	if sprite.has_meta("rest"):
		return
	if absf(facing.x)>0.01:
		sprite.flip_h = facing.x < 0
	if portrait:
		return
	if sprite.has_meta("hero"):
		var run: bool = actor.velocity.length_squared() > 1 and Loadout.options.motion
		sprite.animation = "walk" if run else "idle"
		var sheet := sprite.sprite_frames
		sprite.frame = int(actor.lab.now * sheet.get_animation_speed(sprite.animation)) % sheet.get_frame_count(sprite.animation) if actor.lab and Loadout.options.motion else 0
		var glow := Color.WHITE
		if actor.dash_left > 0 or actor.shield_left > 0:
			glow = Color(0.8,1.5,1.8)
		elif actor.invincible_left > 0:
			glow = Color(1.7,0.64,0.64)
		elif actor.awaken_left > 0:
			glow = Color(1.6,1.3,0.8)
		sprite.modulate = glow
		return
	if sprite.is_playing() and sprite.animation not in ["idle","walk"]:
		return
	var walking: bool = actor.velocity.length_squared()>1 and sprite.sprite_frames.has_animation("walk")
	sprite.play("walk" if walking else "idle")


# 전투 시계에서 받은 진행률만 사용한다. 멈춘 게임이나 취소된 공격에 트윈을 남기지 않는다.
static func pose(actor: Node2D, action: String, direction: Vector2, progress: float, motion := true) -> void:
	if not actor.has_meta("art"):
		return
	var sprite: AnimatedSprite2D = actor.get_meta("art")
	if action.is_empty():
		if sprite.has_meta("rest"):
			sprite.transform = sprite.get_meta("rest")
			sprite.remove_meta("rest")
			sprite.self_modulate = Color.WHITE
		return
	if not sprite.has_meta("rest"):
		sprite.set_meta("rest",sprite.transform)
	var rest: Transform2D = sprite.get_meta("rest")
	var t := clampf(progress,0.0,1.0)
	var charge := 1.0 - (1.0-t)*(1.0-t)
	var dir := direction.normalized()
	if absf(dir.x) > 0.01:
		sprite.flip_h = dir.x < 0.0
	var radius := rest.x.length()*32.0
	var offset := Vector2.ZERO
	var stretch := Vector2.ONE
	var lean := 0.0
	var light := Color(1.55,1.25,0.68)
	match action:
		"dash","rush":
			offset = -dir*0.38 + Vector2.DOWN*0.13
			stretch = Vector2(1.2,0.72)
			lean = dir.x*0.32
		"shot","fan","nova":
			offset = -dir*0.24
			stretch = Vector2(0.89,1.14)
			lean = -dir.x*0.18
			light = Color(1.0,1.4,1.8)
		"shell":
			offset = Vector2.UP*0.40
			stretch = Vector2(0.9,1.22)
			lean = -dir.x*0.28
		"explode":
			stretch = Vector2.ONE*(1.23+0.08*sin(5*TAU*t*t))
			light = Color(2.0,0.60,0.48)
		"pull":
			offset = Vector2.UP*0.25
			stretch = Vector2(1.24,1.08)
			light = Color(1.4,1.1,1.65)
	if motion:
		sprite.scale = rest.get_scale()*Vector2.ONE.lerp(stretch,charge)
		sprite.position = rest.origin + offset*radius*charge
		sprite.rotation = lean*charge
	else:
		sprite.transform = rest
	sprite.self_modulate = Color.WHITE.lerp(light,charge)


static func held(sprite: Sprite2D, key: String) -> Vector2:
	sprite.offset = Vector2.ZERO
	if not config.weapons.get(key) is Dictionary:
		return Vector2.ZERO
	var spec: Dictionary = config.weapons[key]
	if spec.is_empty() or not ResourceLoader.exists(spec.get("file","")):
		return Vector2.ZERO
	var tex := load(spec.file) as Texture2D
	if tex == null:
		return Vector2.ZERO
	sprite.texture = tex
	sprite.scale = Vector2.ONE*clampf(spec.get("scale",1),0.01,20)
	sprite.offset = tex.get_size()*0.5-vec(spec.get("pivot"),tex.get_size()*0.5)
	return vec(spec.get("offset"))



static func afterimage(actor: Node2D) -> Node2D:
	var tint := Color(0.5,0.95,1.0,0.55*Loadout.options.opacity)
	if not actor.has_meta("art"):
		var body := Polygon2D.new()
		body.polygon = actor.get_node("BodyVisual").polygon
		body.color = tint
		return body
	var sprite: AnimatedSprite2D = actor.get_meta("art")
	var ghost := Sprite2D.new()
	ghost.texture = sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame)
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.flip_h = sprite.flip_h
	ghost.scale = sprite.scale
	ghost.modulate = tint
	return ghost
