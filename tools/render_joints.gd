extends SceneTree
## 합동 공격의 두 동작을 같은 장면에 그려 6열 미리보기로 저장한다.
## 격리된 사용자 디렉터리에서 --audio-driver Dummy -s res://tools/render_joints.gd 로 실행한다.
const Catalog := preload("res://scripts/synergy_catalog.gd")
const SIZE := Vector2i(256,144)
# 각 방향을 알아보기 쉬운 연출 단계. 빠른 궤적은 앞 단계도 남긴다.
const FRAMES := [
	0, 3,1,2,1,7,1,4,2, 2,4,2,2,5,3,1,2, 1,3,2,1,4,4,2,5,
	2,4,3,1,3,3,2,2, 3,4,2,1,6,6,2,2, 3,5,3,2,3,5,5,3,
	3,3,1,4,2,5,3,6, 1,1,1,2,1,2,3,2, 1,3,1,4,1,4,3,2
]
class Target extends CharacterBody2D:
	var ward := false
	var dummy := true
	var hp := 500000.0
	var rank := "boss"
	func apply_slow(_time,_mul): pass
	func take_damage(amount, _from, _dtype, _emp, _impulse, _source):
		hp -= amount


func _initialize() -> void:
	if DisplayServer.get_name()=="headless" or not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(12,true,false,true).timeout.connect(func():quit(1))
	call_deferred("render")


func render() -> void:
	var loadout = root.get_node("Loadout")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.opacity = 1.0
	loadout.options.motion = true
	loadout.options.low = false
	root.get_node("Game").reset()
	root.get_node("Sfx").volume_master = 0
	var fx = root.get_node("Vfx")
	fx.quiet = false
	var sheet := Image.create_empty(SIZE.x*6,SIZE.y*6,false,Image.FORMAT_RGBA8)
	var view := SubViewport.new()
	view.size = SIZE
	view.disable_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var holder := Node.new()
	root.add_child(holder)
	current_scene = holder
	holder.add_child(view)
	for key in Catalog.data.combos:
		var spec: Dictionary = Catalog.data.joints[key]
		if key!=spec.key: continue
		var index := int(spec.pair)-1
		var n := int(Catalog.data.combos[key].id)
		var other: int = spec.phases[1]
		var scene := Node2D.new()
		view.add_child(scene)
		var background := ColorRect.new()
		background.position = Vector2(SIZE)*-0.5
		background.size = Vector2(SIZE)*3
		background.color = Color("151525")
		background.z_index = -100
		scene.add_child(background)
		var a: String = key.get_slice(">",0)
		var b: String = key.get_slice(">",1)
		var p = load("res://scenes/player.tscn").instantiate()
		scene.add_child(p)
		p.get_node("Camera2D").enabled = false
		p.set_physics_process(false)
		p.set_process(false)
		for child in p.get_children():
			if child is CanvasItem: child.hide()
		p.position = Vector2(190 if n in [10,42,47,59] or other in [10,42,47,59] else 98,148)
		p._equip_run_weapon(a)
		p._equip_run_weapon(b)
		p._refresh_weapon_visual()
		p.weapon_visual.show()
		p.weapon_visual.rotation = 0.0
		p.weapon_visual.flip_v = false
		p.weapon_visual.position = Vector2(-13,15)
		var target := Target.new()
		scene.add_child(target)
		target.position = p.position+Vector2(170,0)
		target.add_to_group("enemies")
		if n in [3,6,11,15,44,58] or other in [3,6,11,15,44,58]:
			for offset in [Vector2(51,72),Vector2(-56,-76)]:
				var nearby := Target.new()
				scene.add_child(nearby)
				nearby.position = target.position+offset
				nearby.add_to_group("enemies")
		var j = p.synergy.joint
		j.charged = {a:true,b:true}
		if not j.success(key,n,target,{"wid":b}):
			quit(1)
			return
		for child in p.get_children():
			if child is Sprite2D and child.z_index==18:
				child.position = Vector2(-13,-15)
		fx._canvas.jobs.clear()
		fx._canvas.serial = 0
		for phase in spec.phases:
			if phase==other: j._next_phase()
			var count: int = j.STEPS[phase][0]
			var frame: int = FRAMES[phase]
			var offset: int = fx._canvas.jobs.size()
			assert(frame<count,key)
			for i in frame+1:
				if i!=frame and phase in [1,10,13,18,23,24,26,30,31,34,42,47,50,55,58,64,66]: continue
				if i!=0 and i!=frame and i<frame-2 and phase not in [5,19,22,49,52,56,71]: continue
				j._step(i,count)
			for job in fx._canvas.jobs.slice(offset):
				job.age = job.life*(0.52 if phase==n else 0.32)
		fx._canvas.reparent(scene,false)
		var wide := [2,10,15,21,38,46,48,52,59,61,67,69]
		var zoom := 0.39 if n in wide or other in wide else 0.5
		scene.scale = Vector2.ONE*zoom
		scene.position = Vector2(SIZE)*(0.5-zoom)
		fx._canvas.set_process(false)
		fx._canvas.queue_redraw()
		await RenderingServer.frame_post_draw
		var rendered := view.get_texture().get_image()
		rendered.convert(Image.FORMAT_RGBA8)
		sheet.blit_rect(rendered,Rect2i(Vector2i.ZERO,SIZE),Vector2i(index%6,index/6)*SIZE)
		scene.free()
	var result := sheet.save_png("res://assets/vfx/joint_guide.png")
	print("Joint guide ",sheet.get_size()," result ",result)
	quit(result)
