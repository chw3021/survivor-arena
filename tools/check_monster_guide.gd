extends SceneTree

var portraits := {}
var bank


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		push_error("Use isolated APPDATA under .godot/ui-preview")
		quit(2)
		return
	create_timer(90.0,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("test")


func _matches(enemy, id: String) -> void:
	var sprite: AnimatedSprite2D = enemy.get_meta("art")
	assert(sprite.visible and sprite.animation == "idle")
	assert(sprite.sprite_frames.get_frame_texture(sprite.animation,sprite.frame) == portraits[id], id)
	assert(not enemy.body_visual.visible)
	for child in enemy.get_children():
		if child.has_meta("rank_art"):
			assert(not child.visible)
	assert(enemy.find_children("*","AnimatedSprite2D",false,false).size() == 1)


func _check_pose(enemy, kind: String) -> void:
	var sprite: AnimatedSprite2D = enemy.get_meta("art")
	var rest := sprite.transform
	var shape: CircleShape2D = enemy.get_node("CollisionShape2D").shape
	var radius := shape.radius
	bank.pose(enemy,kind,Vector2.LEFT,0.75)
	assert(not sprite.transform.is_equal_approx(rest))
	assert(shape.radius == radius)
	bank.pose(enemy,kind,Vector2.LEFT,0.85,false)
	assert(sprite.transform.is_equal_approx(rest) and sprite.self_modulate != Color.WHITE)
	bank.pose(enemy,"",Vector2.ZERO,0)
	assert(sprite.transform.is_equal_approx(rest) and sprite.self_modulate == Color.WHITE)


func test() -> void:
	bank = load("res://scripts/sprite_bank.gd")
	var loadout = root.get_node("Loadout")
	loadout.options.motion = true
	loadout.options.guide = false
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	current_scene._open_codex()
	var guide = current_scene._codex_overlay.find_child("MonsterGuide",true,false)
	for tab in 2:
		guide._open_tab(tab)
		await process_frame
		await process_frame
		for i in guide.index_list.get_child_count():
			var id: String = guide.data.units[i].id if tab == 0 else "boss_%d" % (i+1)
			var button: Button = guide.index_list.get_child(i)
			assert(button.icon != null and not portraits.has(id))
			guide.index_scroll.ensure_control_visible(button)
			assert(button.get_global_rect().end.y <= root.get_visible_rect().size.y)
			portraits[id] = button.icon
			assert(button.icon.get_size() == Vector2(64,64))
	assert(portraits.size() == 20)
	current_scene._codex_overlay.hide()
	current_scene._start_run()
	await scene_changed
	await process_frame
	var field = current_scene.field
	var battle = field.battle
	var poses := {"shooter":"shot","runner":"dash","puller":"pull","bomber":"shell","kamikaze":"explode"}
	for id in ["walker","shooter","skirmisher","sniper","suppressor","straggler","bomber","kamikaze","runner","puller","elite","bruiser"]:
		var enemy = field.spawner._spawn_formed(Vector2(230,0),id,"elite" if id == "elite" else "normal")
		_matches(enemy,id)
		if id in poses:
			_check_pose(enemy,poses[id])
	field.summon_guards(1)
	_matches(get_first_node_in_group("solar_guard"),"temple")
	for i in 6:
		var fight = battle.begin_mid(i,Vector2(300,-150))
		_matches(fight.boss,"boss_%d" % (i+1))
		_check_pose(fight.boss,"fan")
		if i == 3:
			fight.pattern("altar")
			_matches(fight.altar,"altar")
	print("PASS guide and live textures match for 14 units and 6 bosses, pose reset and collision radii")
	quit()
