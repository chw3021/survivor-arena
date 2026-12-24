extends RefCounted

# 표시 전용. 프레임 이벤트로 공격이나 충돌을 실행하지 않는다.
const PATH := "res://data/sprite_sheets.json"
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
	if not config.actors.has(key):
		return
	var sheet := frames(key)
	if not sheet:
		return
	var spec: Dictionary = config.actors[key]
	var sprite := AnimatedSprite2D.new()
	sprite.name = "ArtistSprite"
	sprite.sprite_frames = sheet
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.scale = Vector2.ONE*clampf(spec.get("scale",1),0.01,20)
	sprite.position = vec(spec.get("offset"))
	actor.add_child(sprite)
	actor.get_node("BodyVisual").hide()
	for child in actor.get_children():
		if child.has_meta("rank_art"):
			child.hide()
	sprite.play("idle")
	actor.set_meta("art",sprite)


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
	if absf(facing.x)>0.01:
		sprite.flip_h = facing.x < 0
	if sprite.is_playing() and sprite.animation not in ["idle","walk"]:
		return
	var walking: bool = actor.velocity.length_squared()>1 and sprite.sprite_frames.has_animation("walk")
	sprite.play("walk" if walking else "idle")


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
