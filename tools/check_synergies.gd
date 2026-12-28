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
	var slow_mul := 1.0
	var dummy := true

	func take_damage(amount, _from, _dtype, _emp, _impulse, _source):
		damage += amount
		hp -= amount
		get_tree().root.get_node("DmgNumbers").pending_crit = false

	func apply_slow(time, mul):
		slow = time
		slow_mul = mul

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
	var syn = load("res://tools/observed_link.gd").new(p)
	p.synergy = syn
	for i in 3:
		var probe := Target.new()
		scene.add_child(probe)
		syn.probes.append(probe)
	p._equip_run_weapon(b)
	assert(p.magazine_count==1 and p.magazine_shots==0)
	assert(not p.synergy.equipped() and p.synergy.begin(p._current_weapon(),Vector2.RIGHT).is_empty())
	p._equip_run_weapon(a)
	assert(p.magazine_count==1 and p.magazine_shots==0)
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
	var mode: String = Catalog.data.states[a].type
	if mode!="교체":
		p.sniper_charge = 1.0
		p.laser_charge = 1.0
		p._attack(Vector2.RIGHT,true)
	for i in 21:
		p.synergy.tick(1.0/60)
		await physics_frame
	assert(not syn.rewarded and syn.last_source.is_empty())
	if mode=="버프": assert(syn.buff_until>syn.now)
	if mode=="디버프": assert(syn.marks.has(targets[0].get_instance_id()))
	var hp_before: float = targets[0].hp
	p._try_switch_weapon()
	assert(p.weapon_id==b)
	assert((syn.active_until>syn.now)==(mode!="디버프"))
	var ratio := float(Catalog.pair(a,b).value)*0.01
	if a=="machine_gun": assert(is_equal_approx(syn.attack_rate(),1.0+ratio))
	if a=="taser": assert(is_equal_approx(syn.movement_rate(),1.0+ratio))
	if a=="grenade_launcher": assert(targets[0].hp<hp_before and syn.wave_ready_at>syn.now)
	var saved: Dictionary = p.weapon_bags[a].duplicate(true)
	for i in 6:
		p._tick_timers(0.05)
		p.synergy.tick(0.05)
	assert(saved==p.weapon_bags[a])
	for t in targets: t.ward = true
	var false_shot: Dictionary = p._current_weapon()
	syn.begin(false_shot,Vector2.RIGHT)
	p._deal_weapon_hit(targets[0],30,0,false,0,false_shot)
	assert(not p.synergy.rewarded)
	for t in targets: t.ward = false
	p._deal_to(targets[0],2,0,false,0,"auto_turret")
	assert(not p.synergy.rewarded)
	if mode=="디버프":
		var clean := Target.new()
		scene.add_child(clean)
		assert(syn.prepare(syn.begin(p._current_weapon(),Vector2.RIGHT),clean,30.0,0.0).fx==0)
		assert(not syn.rewarded)
		clean.queue_free()
	if a in ["assault_rifle","flamethrower"]:
		var before_tick: float = targets[0].hp
		syn.tick(1.01)
		assert(targets[0].hp<before_tick and not syn.rewarded and saved==p.weapon_bags[a])
	assert(syn.group_calls==0 and syn.link_xp==0 and syn.joint.charged.is_empty())
	p.sniper_charge = 1
	p.laser_charge = 1
	p._attack(Vector2.RIGHT,true)
	for i in 54:
		p.synergy.tick(1.0/60)
		await physics_frame
	var key := a+">"+b
	if not p.synergy.rewarded or game.book.stats.get("links",{}).get(key)!=1:
		print("MISSING ",key," ",p.synergy.marks," ",p.synergy.buff_until)
		quit(1)
		return false
	assert(game.book.synergies[key].grade>=1)
	assert(syn.group_calls==1,key)
	assert(p.synergy.link_xp==2 and p.synergy.growth_level==0)
	if saved.reload_left>0:
		assert(is_equal_approx(p.weapon_bags[a].reload_left,saved.reload_left-saved.reload_total*Catalog.REWARD))
	elif saved.ammo_left<saved.capacity:
		var missing: int = saved.capacity-saved.ammo_left
		assert(p.weapon_bags[a].ammo_left==saved.ammo_left+floori(missing*Catalog.REWARD))
		assert(p.weapon_bags[a].reward_hundredths==(missing*20)%100)
	else:
		assert(p.weapon_bags[a]==saved)
	if key in ["taser>sniper","pierce_pistol>sniper"]: _check_execute(p,targets[0],a)
	var ctx: Dictionary = syn.prepare(syn.begin(p._current_weapon(),Vector2.RIGHT),targets[0],100,0)
	match a:
		"shotgun": assert(is_equal_approx(ctx.d,100*(1+ratio)))
		"pierce_pistol": assert(is_equal_approx(ctx.chance,ratio))
		"sniper": assert(is_equal_approx(ctx.power,ratio))
		"taser": assert(is_equal_approx(ctx.d,105.0) and ctx.chance==0.0)
		"flamethrower","assault_rifle","emp_launcher": assert(ctx.fx==0)
	assert(not ctx.get("group_hit",false))
	# 같은 교체에서 새 탄환으로 다시 맞히거나 지속 피해가 발생해도 중복 지급하지 않는다.
	var repeat_shot: Dictionary = p._current_weapon()
	syn.begin(repeat_shot,Vector2.RIGHT)
	p._deal_weapon_hit(targets[0],1,0,false,0,repeat_shot)
	syn.tick(4.01)
	assert(syn.group_calls==1 and syn.link_xp==2 and game.book.stats.links[key]==1,key)
	assert(syn.joint.charged.size()==1 and syn.joint.charged.has(b))
	assert(syn.marks.is_empty() and syn.active_until<=syn.now and syn.buff_until<=syn.now)
	assert(syn.attack_rate()==1.0 and syn.movement_rate()==1.0)
	_check_joint(p,a,b,targets[0])
	_check_rules(p,targets[0],a,b)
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


func _check_rules(p, enemy, a: String, b: String):
	var syn = p.synergy
	if b!="pierce_pistol":
		return
	p._try_switch_weapon()
	assert(p.weapon_id==a)
	var w: Dictionary = p._current_weapon()
	var shot: Dictionary = syn.begin(w,Vector2.RIGHT)
	if a in ["assault_rifle","flamethrower"]:
		syn.prepare(shot,enemy,1,0)
		var before: float = enemy.hp
		syn.tick(0.75)
		syn.prepare(shot,enemy,1,0)
		syn.tick(0.25)
		assert(is_equal_approx(before-enemy.hp,w.damage*0.25))
		syn.tick(3.76)
		assert(syn.marks.is_empty())
		assert(is_equal_approx(before-enemy.hp,w.damage))
	elif a=="shotgun":
		syn.prepare(shot,enemy,1,0)
		syn.tick(4.01)
	p._try_switch_weapon()
	assert(syn.prepare(shot,enemy,1,0).fx==0)
	if a=="grenade_launcher":
		var before: float = enemy.hp
		var ready_at: float = syn.wave_ready_at
		p._try_switch_weapon()
		p._try_switch_weapon()
		assert(is_equal_approx(enemy.hp,before))
		assert(syn.wave_ready_at==ready_at and ready_at>syn.now and syn.active_until>syn.now)
		assert(not syn.rewarded)
		var bag: Dictionary = p.weapon_bags[a]
		bag.ammo_left = bag.capacity-5
		var before_calls: int = syn.group_calls
		var pistol: Dictionary = p._current_weapon()
		syn.begin(pistol,Vector2.RIGHT)
		p._deal_weapon_hit(enemy,1,0,false,0,pistol)
		p._deal_weapon_hit(enemy,1,0,false,0,pistol)
		assert(syn.rewarded and syn.group_calls==before_calls+1)
		assert(bag.ammo_left==bag.capacity-4 and bag.reward_hundredths==0)
	if a in ["shotgun","assault_rifle","flamethrower"]:
		assert(syn.prepare(syn.begin(p._current_weapon(),Vector2.RIGHT),enemy,1,0).fx==0)
		assert(not syn.rewarded)
	var old := {"growth_level":1,"link_xp":7,"active_until":100.0,"loaded":9,"buff_until":100.0}
	syn.restore(old)
	assert(syn.growth_level==1 and syn.link_xp==7)
	assert(syn.active_until==0.0 and syn.buff_until==0.0 and syn.marks.is_empty())


func _check_execute(p,enemy,source: String):
	p.augments["sn_execute"] = 1
	var w: Dictionary = p._current_weapon()
	w.crit_chance = 0.0
	enemy.hp = enemy.max_hp * 0.3
	for guaranteed in [false,true]:
		p.next_shot_guaranteed_crit = guaranteed
		var before: float = enemy.hp
		p.synergy.begin(w,Vector2.RIGHT)
		if source=="pierce_pistol" and not guaranteed:
			# 기본 치명타 확률 0%에서 냉정으로만 치명타가 나는 난수를 고른다.
			for i in 256:
				seed(i)
				if randf()<Catalog.pair(source,"sniper").value*0.01:
					seed(i)
					break
		p._deal_weapon_hit(enemy,100,0,false,0,w)
		# 처형 추가분 300에는 기존 치명타만 곱한다. 레이저의 5%와 냉정 치명타는 직접 타격에만 붙는다.
		var direct := (105.0 if source=="taser" else 100.0)*(1.75 if guaranteed or source=="pierce_pistol" else 1.0)
		var execution := 300.0*(1.75 if guaranteed else 1.0)
		assert(is_equal_approx(before-enemy.hp,direct+execution),source)
	p.augments.erase("sn_execute")


func _check_magazines():
	root.get_node("Game").reset()
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	var p = load("res://scenes/player.tscn").instantiate()
	scene.add_child(p)
	p.set_physics_process(false)
	p._equip_run_weapon("shotgun")
	p.augments["sg_double"] = 1
	p._reset_ammo()
	assert(p.ammo_left==2)
	p.ammo_left = 1
	p.magazine_shots = 1
	var shotgun_mag: int = p.magazine_count
	p._equip_run_weapon("assault_rifle")
	var sg: Dictionary = p.weapon_bags.shotgun
	# 2발 중 1발이 비어 있으면 교체를 반복해도 5번 성공해야 1발을 돌려받는다.
	for n in range(1,6):
		assert(p.magazine_count==1 and p.magazine_shots==0)
		p.synergy._reload_reward("shotgun")
		p._try_switch_weapon()
		assert(p.magazine_count==shotgun_mag and p.magazine_shots==1)
		assert(p.ammo_left==(2 if n==5 else 1) and sg.reward_hundredths==n*20%100)
		p._try_switch_weapon()
	assert(p.synergy._reload_reward("shotgun").is_empty() and sg.reward_hundredths==0)
	p._try_switch_weapon()
	p.ammo_left = 0
	p.magazine_shots = 2
	p._start_reload(1.0)
	p._try_switch_weapon()
	var total: float = sg.reload_total
	p.synergy._reload_reward("shotgun")
	assert(total>0 and is_equal_approx(sg.reload_left,total*0.8))
	assert(sg.magazine_count==shotgun_mag and sg.magazine_shots==2 and sg.ammo_left==0)
	sg.reload_left = total*0.1
	p.synergy._reload_reward("shotgun")
	assert(sg.reload_left==0 and sg.reload_total==0 and sg.ammo_left==2)
	p._try_switch_weapon()
	assert(p.magazine_count==shotgun_mag+1 and p.magazine_shots==0)
	p._try_switch_weapon()
	assert(p.magazine_count==1 and p.magazine_shots==0)

	# 럭키 7의 마지막 강화탄과 연계로 보충한 일반탄을 같은 점사에서 발사한다.
	p.augments["ar_lucky7"] = 1
	for i in 6: p._reset_ammo()
	var w: Dictionary = p._current_weapon()
	var cap := int(w.ammo)
	p.ammo_left = 1
	p.magazine_shots = cap-1
	p._try_switch_weapon()
	p.synergy._reload_reward("assault_rifle")
	p._try_switch_weapon()
	assert(p.magazine_count==7 and p.magazine_shots==cap-1 and p.ammo_left>1)
	await p._attack(Vector2.RIGHT)
	var damage := []
	for bolt in scene.get_children():
		if bolt is Area2D and bolt.has_meta("damage"):
			damage.append(bolt.get_meta("damage"))
	assert(damage.size()==2 and p.magazine_shots==cap+1)
	assert(is_equal_approx(damage[0],w.damage*7.0) and is_equal_approx(damage[1],w.damage))
	p.augments["ar_roulette"] = 1
	p.ammo_left = cap+3
	p._try_switch_weapon()
	p._try_switch_weapon()
	assert(p.ammo_left==cap+3 and p.magazine_count==7 and p.magazine_shots==cap+1)
	# 자동화기를 쏘지 않고 돌아오면 이전 샷건의 발사 간격을 그대로 지킨다.
	p.augments["ar_ak"] = 1
	p._try_switch_weapon()
	p.attack_cooldown_left = 0.55
	p._try_switch_weapon()
	p._try_switch_weapon()
	assert(is_equal_approx(p.attack_cooldown_left,0.55))
	scene.queue_free()
	await process_frame


func _checkpoint():
	var game = root.get_node("Game")
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 5: await process_frame
	var p = current_scene.player
	assert(p.choosing_passive)
	p.apply_passive("weapon:shotgun")
	p._grant_offer_card("weapon:assault_rifle")

	# 구버전은 활성 무기의 탄창 번호만 플레이어에 저장했다. 다른 무기로 번호가 복제되면 안 된다.
	assert(game.book.suspend(current_scene))
	var legacy: Dictionary = game.book.read_one(game.book.SLOT)
	legacy.player.magazine_count = 7
	legacy.player.erase("magazine_shots")
	for bag in legacy.player.weapon_bags.values():
		bag.erase("magazine_count")
		bag.erase("magazine_shots")
		bag.erase("reward_hundredths")
	assert(game.book.valid_slot(legacy))
	assert(game.book.write_data(game.book.SLOT,legacy))
	assert(game.book.prepare())
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	p = current_scene.player
	assert(p.weapon_id=="assault_rifle" and p.magazine_count==7 and p.magazine_shots==0)
	p._try_switch_weapon()
	assert(p.weapon_id=="shotgun" and p.magazine_count==1 and p.magazine_shots==0)
	p._try_switch_weapon()
	assert(p.weapon_id=="assault_rifle" and p.magazine_count==7)

	var target = current_scene.spawner._spawn_formed(Vector2(-220,0),"walker")
	p.ammo_left = 1
	target.max_hp = 3000
	target.hp = 3000
	var ar: Dictionary = p._current_weapon()
	p.synergy.begin(ar,Vector2.LEFT)
	p._deal_weapon_hit(target,2,0,false,0,ar)
	assert(p.synergy.marks.size()==1)
	p.weapon_bags.assault_rifle.reward_hundredths = 60
	p.magazine_count = 7
	p.magazine_shots = int(ar.ammo)-1
	var expected_ammo := 1+floori((ar.ammo-1)*Catalog.REWARD+0.6)
	var special = p.synergy.joint
	special.charged = {"shotgun":true,"assault_rifle":true}
	assert(special.success("shotgun>assault_rifle",19,target,{"wid":"assault_rifle"}))
	special.advance(0.05)
	var paid: float = special.state.hits[target.get_instance_id()]
	assert(paid>0 and special.state.step==1)
	p.synergy.joint.charged = {"assault_rifle":true}
	p.synergy.joint.cooldown = 5.0
	p.synergy.link_xp = 7
	p.synergy.growth_level = 1
	p.synergy.previous_link = "shotgun>assault_rifle"
	p._try_switch_weapon()
	assert(p.weapon_id=="shotgun")
	assert(game.book.suspend(current_scene))
	assert(game.book.prepare())
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	p = current_scene.player
	var syn = p.synergy
	assert(syn.marks.size()==1 and syn.last_source=="assault_rifle")
	assert(p.weapon_bags.assault_rifle.reward_hundredths==60)
	assert(p.weapon_bags.assault_rifle.magazine_count==7 and p.weapon_bags.assault_rifle.magazine_shots==int(ar.ammo)-1)
	assert(syn.joint.charged.has("assault_rifle") and is_equal_approx(syn.joint.cooldown,5.0))
	assert(syn.link_xp==7 and syn.growth_level==1 and syn.previous_link=="shotgun>assault_rifle")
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
	assert(syn.rewarded and p.weapon_bags.assault_rifle.ammo_left==expected_ammo)
	assert(p.weapon_bags.assault_rifle.reward_hundredths==((int(ar.ammo)-1)*20+60)%100)
	assert(syn.link_xp==9 and syn.growth_level==1)
	var hud = current_scene.hud
	hud._refresh_link_growth()
	hud._refresh_joint()
	assert(hud._joint_bar.visible and hud._joint_caption.text.contains("2 / 2"))
	assert(hud._joint_icons[0].texture and hud._joint_icons[1].texture)
	hud._toggle_pause_modal()
	hud._weapon_sheet()
	for i in 5: await process_frame
	assert(hud._pause_help.text.contains("피해 증가"))
	assert(root.get_visible_rect().encloses(hud._record_layer.get_child(-1).get_global_rect()))
	hud._record_layer.hide()
	hud._toggle_pause_modal()
	var wins: int = game.book.synergies["assault_rifle>shotgun"].wins
	game.book.finish(p,true)
	assert(game.book.synergies["assault_rifle>shotgun"].wins==wins+1)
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
	var modes := {"교체":0,"버프":0,"디버프":0}
	var rewards := {"관통탄":0,"둔화":0,"여진":0}
	var names := {}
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
			assert(Catalog.effect(a,b,1)==combo.effect)
			for field in Catalog.data.states[a].link:
				assert(combo[field]==Catalog.data.states[a].link[field])
			if combo.has("damage") and a!="taser": assert(combo.damage==combo.value)
			if Catalog.data.states[a].group==Catalog.data.states[b].group:
				assert(combo.name!=Catalog.pair(b,a).name)
			seen[int(combo.id)] = true
			modes[Catalog.data.states[a].type] += 1
			rewards[Catalog.group(b).name] += 1
			names[combo.name] = true
			if not await pair_test(a,b):
				return
			count += 1
		print(a," PASS ",count)
	assert(modes=={"교체":24,"버프":24,"디버프":24} and names.size()==9)
	assert(rewards=={"관통탄":40,"둔화":16,"여진":16})
	assert(count==72 and game.book.synergies.size()==72)
	assert(game.book.save_history())
	var book = load("res://scripts/run_book.gd").new()
	assert(book.synergies==game.book.synergies)
	for id in range(1,73): assert(id in seen)
	await _check_magazines()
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
