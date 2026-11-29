extends Node2D

const FLOOR_MARGIN := 160.0

@onready var player: CharacterBody2D = $Player
@onready var spawner: Node2D = $EnemySpawner
@onready var hud: CanvasLayer = $HUD
@onready var camera: Camera2D = $Player/Camera2D
@onready var floor_poly: Polygon2D = $Arena/Floor


func _ready() -> void:
	Game.reset()
	Sfx.ensure_web_unlocked()
	Sfx.play_bgm(Sfx.BGM_ARENA, true)
	spawner.setup(player)
	hud.setup(player)
	camera.make_current()
	_keep_floor_under_player()
	# HUD 신호 연결 이후에 1레벨 무기 선택 강제 오픈
	if player.has_method("_offer_passive_choice_if_needed"):
		player.call_deferred("_offer_passive_choice_if_needed")


func _process(_delta: float) -> void:
	_keep_floor_under_player()


func _keep_floor_under_player() -> void:
	# Infinite arena: floor always covers the camera, no hard map edge.
	if player == null or not is_instance_valid(player):
		return
	var half := _cover_half()
	var p := player.global_position
	floor_poly.polygon = PackedVector2Array([
		p + Vector2(-half.x, -half.y),
		p + Vector2(half.x, -half.y),
		p + Vector2(half.x, half.y),
		p + Vector2(-half.x, half.y),
	])


func _cover_half() -> Vector2:
	var vp := get_viewport().get_visible_rect().size
	var zoom := camera.zoom if camera != null else Vector2.ONE
	return Vector2(vp.x / zoom.x, vp.y / zoom.y) * 0.5 + Vector2(FLOOR_MARGIN, FLOOR_MARGIN)
