extends SceneTree
## 격리한 저장소에서 실제 발사, 충돌, 교체, 발견과 양방향 보상을 검사한다.
const Catalog := preload("res://scripts/synergy_catalog.gd")

class Target extends CharacterBody2D:
	var ward := false
	var hp := 300000.0
	var max_hp := 500000.0
	var rank := "elite"
	var vuln_left := 0.0
	var damage := 0.0
	var slow := 0.0
	var dummy := true

	func take_damage(amount, _from, _dtype, _emp, _impulse, _source):
		damage += amount
		hp -= amount
		get_tree().root.get_node("DmgNumbers").pending_crit = false

	func apply_slow(time, _mul):
		slow = time

	func apply_stun(_duration):
		pass


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(240,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("run")


func pair_test(a: String,b: String):
	var game = root.get_node("Game")
	game.reset()
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var p = load("res://scenes/player.tscn").instantiate()
	scene.add_child(p)
	p.set_physics_process(false)
	p.get_node("Camera2D").enabled = false
	p._equip_run_weapon(b)
	assert(not p.synergy.equipped() and p.synergy.begin(p._current_weapon(),Vector2.RIGHT).is_empty())
	p._equip_run_weapon(a)
	assert(p.synergy.grade()==0)
	p.meta_completed_bands = 2
	p.weapon_bags[b].meta_completed = 1
	assert(p.synergy.grade()==1)
	p.weapon_bags[b].meta_completed = 2
	assert(p.synergy.grade()==2)
	p.meta_completed_bands = 1
	var targets := []
	for x in [68,99,130]:
		var t := Target.new()
		var c := CollisionShape2D.new()
		c.shape = CircleShape2D.new()
		c.shape.radius = 16
		t.collision_layer = 2
		t.collision_mask = 0
		t.add_child(c)
		scene.add_child(t)
		t.add_to_group("enemies")
		t.position = Vector2(x,0)
		targets.append(t)
	await physics_frame
	var mouse := InputEventMouseMotion.new()
	mouse.position = p.get_canvas_transform()*Vector2(90,0)
	Input.parse_input_event(mouse)
	Input.flush_buffered_events()
	var count: int = {"flamethrower":3,"assault_rifle":6,"machine_gun":15}.get(a,1)
	for i in count:
		p.sniper_charge = 1.0
		p.laser_charge = 1.0
		p._attack(Vector2.RIGHT,true)
		p.synergy.tick(0.07)
		await physics_frame
	for i in 21:
		p.synergy.tick(1.0/60)
		await physics_frame
	assert(not p.synergy.rewarded)
	p._try_switch_weapon()
	assert(p.weapon_id==b)
	var saved: Dictionary = p.weapon_bags[a].duplicate(true)
	for i in 6:
		p._tick_timers(0.05)
		p.synergy.tick(0.05)
	assert(saved==p.weapon_bags[a])
	for t in targets: t.ward = true
	var false_shot: Dictionary = p._current_weapon()
	p._deal_weapon_hit(targets[0],30,0,false,0,false_shot)
	assert(not p.synergy.rewarded)
	for t in targets: t.ward = false
	p._deal_to(targets[0],2,0,false,0,"auto_turret")
	assert(not p.synergy.rewarded)
	var rounds: int = {"flamethrower":4,"assault_rifle":8,"machine_gun":15,"shotgun":2,"pierce_pistol":4}.get(b,1)
	for i in rounds:
		p.sniper_charge = 1
		p.laser_charge = 1
		p._attack(Vector2.RIGHT,true)
		p.synergy.tick(0.06)
		await physics_frame
	for i in 54:
		p.synergy.tick(1.0/60)
		await physics_frame
	var key := a+">"+b
	if not p.synergy.rewarded or game.book.stats.get("links",{}).get(key)!=1:
		print("MISSING ",key," ",p.synergy.marks," ",p.synergy.buff)
		quit(1)
		return false
	assert(game.book.synergies[key].grade>=1)
	assert(p.synergy.link_xp==2 and p.synergy.growth_level==0)
	if saved.reload_left>0:
		assert(is_equal_approx(p.weapon_bags[a].reload_left,saved.reload_left-saved.reload_total*0.2))
	else:
		var extra := 10 if key=="machine_gun>assault_rifle" else 0
		assert(p.weapon_bags[a].ammo_left==mini(saved.capacity,saved.ammo_left+maxi(1,floori(saved.capacity*0.20))+extra))
	if key == "taser>sniper":
		_check_execute(p,targets[0],targets[1])
	if key == "shotgun>pierce_pistol":
		assert(targets[2].damage > 0)
	if key == "shotgun>assault_rifle":
		_check_pursuit(p,targets[0])
	if key == "assault_rifle>shotgun":
		var original: Dictionary = p._current_weapon()
		var boosted: Dictionary = original.duplicate()
		p.synergy._ready_buff(a)
		p.synergy.begin(boosted,Vector2.RIGHT)
		assert(is_equal_approx(boosted.damage,original.damage*1.25))
		assert(is_equal_approx(p._attack_shape(boosted).spread,p._attack_shape(original).spread*0.4))
		var normal: Dictionary = p._current_weapon()
		assert(p.synergy.begin(normal,Vector2.RIGHT).bonus==0)
		assert(is_equal_approx(normal.damage,original.damage))
	p.synergy.tick(0.11)
	for i in 39:
		p.synergy.tick(0.1)
	assert(p.synergy.fields.is_empty())
	assert(p.synergy.events.is_empty())
	assert(p.synergy.delayed.is_empty())
	_check_joint(p,a,b,targets[0])
	scene.queue_free()
	await process_frame
	return true


func _check_joint(p, a: String,b: String, target):
	var syn = p.synergy
	var joint = syn.joint
	assert(joint.charged.size()==1 and joint.charged.has(b))
	var link := a+">"+b
	var vfx = root.get_node("Vfx")
	var silent: bool = vfx.quiet
	vfx.quiet = false
	for wid in [a,b]:
		p._try_switch_weapon()
		assert(p.weapon_id==wid)
		var shot := {"wid":wid,"g":syn.grade(),"turn":syn.turn,"dir":Vector2.RIGHT}
		var fx := int(Catalog.pair(syn.last_source,wid).id)
		syn._success(shot,fx,target)
		syn._success(shot,fx,target)
		if wid==a: assert(joint.ready() and joint.fired.is_empty())
	assert(joint.fired.get(link)==1 and not joint.ready())
	assert(not joint.state.is_empty() and joint.charged.is_empty())
	var budget: float = joint.state.left
	var cap: float = joint.state.limit
	var hp: float = target.hp
	for tick in 192:
		joint.advance(1.0/60)
	assert(joint.state.is_empty())
	assert(is_instance_valid(vfx._canvas) and vfx._canvas.jobs.any(func(job):return job.joint))
	assert(p.get_children().any(func(child):return child is Sprite2D and child.z_index==18 and child.texture!=null))
	vfx.quiet = silent
	assert(joint.damage>0 and joint.damage<=budget+0.01,link)
	assert(target.hp>=hp-cap-0.01,link)
	assert(joint.fired.size()==1 and joint.cooldown>8)
	assert(root.get_node("Game").book.synergies[link].joint)
	for wid in [a,b]:
		p._try_switch_weapon()
		syn._success({"wid":wid,"g":syn.grade(),"turn":syn.turn},int(Catalog.pair(syn.last_source,wid).id),target)
	assert(not joint.ready() and joint.charged.size()==2)
	joint.advance(9.0)
	assert(joint.ready() and joint.fired.size()==1)


func _check_pursuit(p, enemy):
	# 첫 탄, 같은 대상 연속 적중, 상한, 효과 종료와 탄약 중복 지급을 확인한다.
	var syn = p.synergy
	var ammo: int = p.weapon_bags.shotgun.ammo_left
	for tier in 3:
		p.meta_completed_bands = tier
		p.weapon_bags.shotgun.meta_completed = tier
		syn._mark(enemy,"shotgun",syn.turn-1,syn._duration("shotgun"))
		assert(is_equal_approx(syn.marks[enemy.get_instance_id()].until-syn.now,4.0+tier))
		for bonus in [15,20,25,30,35,40,40]:
			var w: Dictionary = p._current_weapon()
			w.crit_chance = 0
			syn.begin(w,Vector2.RIGHT)
			var before: float = enemy.hp
			p._deal_weapon_hit(enemy,100,0,false,0,w)
			assert(is_equal_approx(before-enemy.hp,100.0+bonus*Catalog.POWER[tier]))
			syn.tick(0.1)
		syn.tick(2.1)
		assert(syn.prepare(syn.begin(p._current_weapon(),Vector2.RIGHT),enemy,100,0).fx==0)
		assert(p.weapon_bags.shotgun.ammo_left==ammo)
	syn._mark(enemy,"shotgun",syn.turn-1,0.1)
	syn.tick(0.11)
	assert(syn.prepare(syn.begin(p._current_weapon(),Vector2.RIGHT),enemy,100,0).fx==0)


func _check_execute(p,enemy,neighbor):
	p.augments["sn_execute"] = 1
	var syn = p.synergy
	var w: Dictionary = p._current_weapon()
	w.crit_chance = 0.0
	p.next_shot_guaranteed_crit = false
	enemy.hp = enemy.max_hp * 0.3
	var before: float = enemy.hp
	var other: float = neighbor.hp
	syn.marks.clear()
	syn._mark(enemy,"taser",syn.turn-1,3.0)
	syn.begin(w,Vector2.RIGHT)
	p._deal_weapon_hit(enemy,100,0,false,0,w)
	assert(is_equal_approx(before-enemy.hp,400.0))
	syn.tick(0.5)
	assert(is_equal_approx(before-enemy.hp,400.0+40.0*Catalog.POWER[syn.grade()]))
	assert(is_equal_approx(other-neighbor.hp,25.0*Catalog.POWER[syn.grade()]))


func _checkpoint():
	var game = root.get_node("Game")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 5: await process_frame
	var p = current_scene.player
	assert(p.choosing_passive)
	p.apply_passive("weapon:assault_rifle")
	p._grant_offer_card("weapon:shotgun")
	var target = current_scene.spawner._spawn_formed(Vector2(-220,0),"walker")
	p.synergy._mark(target,"shotgun",p.synergy.turn,3.0)
	p.ammo_left = 1
	target.max_hp = 3000
	target.hp = 3000
	var special = p.synergy.joint
	special.charged = {"shotgun":true,"assault_rifle":true}
	assert(special.success("shotgun>assault_rifle",19,target,{"wid":"assault_rifle"}))
	special.advance(0.05)
	var paid: float = special.state.hits[target.get_instance_id()]
	assert(paid>0 and special.state.step==1)
	p.synergy.joint.charged = {"shotgun":true}
	p.synergy.joint.cooldown = 5.0
	p.synergy.link_xp = 7
	p.synergy.growth_level = 1
	p.synergy.previous_link = "assault_rifle>shotgun"
	p._try_switch_weapon()
	assert(p.weapon_id=="assault_rifle")
	assert(game.book.suspend(current_scene))
	assert(game.book.prepare())
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	p = current_scene.player
	var syn = p.synergy
	assert(syn.marks.size()==1 and syn.last_source=="shotgun")
	assert(syn.joint.charged.has("shotgun") and is_equal_approx(syn.joint.cooldown,5.0))
	assert(syn.link_xp==7 and syn.growth_level==1 and syn.previous_link=="assault_rifle>shotgun")
	var restored = instance_from_id(syn.marks.keys()[0])
	assert(is_instance_valid(restored) and restored.is_in_group("enemies"))
	assert(syn.joint.state.step==1 and syn.joint.state.target==restored.get_instance_id())
	assert(is_equal_approx(syn.joint.state.hits[restored.get_instance_id()],paid))
	var original: float = syn.joint.state.left
	var remaining: float = syn.joint.state.limit-paid
	syn.joint.advance(0.6)
	assert(syn.joint.state.is_empty() and syn.joint.damage<=original+0.01)
	assert(is_equal_approx(syn.joint.damage,remaining))
	var w: Dictionary = p._current_weapon()
	syn.begin(w,Vector2.LEFT)
	p._deal_weapon_hit(restored,2,0,false,0,w)
	assert(syn.rewarded and p.weapon_bags.shotgun.ammo_left==2)
	assert(syn.link_xp==9 and syn.growth_level==1)
	var hud = current_scene.hud
	hud._refresh_link_growth()
	hud._refresh_joint()
	assert(hud._joint_bar.visible and hud._joint_caption.text.contains("2 / 2"))
	assert(hud._joint_icons[0].texture and hud._joint_icons[1].texture)
	hud._toggle_pause_modal()
	hud._weapon_sheet()
	for i in 5: await process_frame
	assert(hud._pause_help.text.contains("집요한 추격"))
	assert(root.get_visible_rect().encloses(hud._record_layer.get_child(-1).get_global_rect()))
	hud._record_layer.hide()
	hud._toggle_pause_modal()
	var wins: int = game.book.synergies["shotgun>assault_rifle"].wins
	game.book.finish(p,true)
	assert(game.book.synergies["shotgun>assault_rifle"].wins==wins+1)
	print("Synergy checkpoint, pause and victory PASS")


func run():
	var loadout = root.get_node("Loadout")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.low = true
	loadout.options.motion = false
	var game = root.get_node("Game")
	var audio = root.get_node("Sfx")
	audio.volume_master = 0
	var cues := {}
	for number in range(1,37):
		var id := "joint_%02d" % number
		assert(audio._streams.has(id) and audio._streams[id].get_length()>0.35,id)
		assert(audio._next_voice(id) not in [audio._weapon_swap,audio._reload])
		var checksum := hash(audio._streams[id].data)
		assert(not cues.has(checksum))
		cues[checksum] = true
	game.book.synergies.clear()
	var seen := {}
	var count := 0
	seed(764)
	for a in WeaponCatalog.pickable_ids():
		assert(audio._streams.has("switch_"+a))
		assert(audio._next_voice("switch_"+a) == audio._weapon_swap)
		assert(Catalog.data.states[a].name==WeaponCatalog.get_by_id(a).name)
		for b in WeaponCatalog.pickable_ids():
			if a==b:
				assert(Catalog.pair(a,b).is_empty())
				continue
			var spec: Dictionary = Catalog.data.joints[a+">"+b]
			var opposite: Dictionary = Catalog.data.joints[b+">"+a]
			assert(spec.name==opposite.name and spec.effect!=opposite.effect)
			assert(spec.pair==opposite.pair and spec.pair>=1 and spec.pair<=36)
			var combo := Catalog.pair(a,b)
			assert(int(combo.id) not in seen and not combo.effect.is_empty())
			seen[int(combo.id)] = true
			if not await pair_test(a,b):
				return
			count += 1
		print(a," PASS ",count)
	assert(count==72 and game.book.synergies.size()==72)
	assert(game.book.save_history())
	var book = load("res://scripts/run_book.gd").new()
	assert(book.synergies==game.book.synergies)
	for id in range(1,73): assert(id in seen)
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	current_scene._open_synergies()
	await process_frame
	var guide = current_scene._selection.find_child("SynergyGuide", true, false)
	assert(guide != null and guide.sources.get_child_count()==9 and guide.targets.get_child_count()==8)
	guide._swap()
	assert(guide.first=="assault_rifle" and guide.second=="shotgun")
	await process_frame
	assert(root.get_visible_rect().encloses(guide.get_global_rect()),str(guide.get_global_rect()))
	guide._equip()
	assert(loadout.reward_name(loadout.epithet)=="칭호 · 연계의 달인")
	var transfer := JSON.stringify({"format":"arena-1","best":{},"completed":[],"records":{},"synergies":book.synergies})
	game.book.synergies.clear()
	assert(current_scene.desk.import_progress(transfer)=="가져오기 완료")
	assert(game.book.synergies.size()==72)
	for key in Catalog.data.joints:
		assert(game.book.synergies[key].joint)
	await _checkpoint()
	print("SYNERGY PASS ",count)
	quit(0)
