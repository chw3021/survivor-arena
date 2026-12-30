extends SceneTree
## 실제 전투 씬에서 타격·전환·성장·저장을 확인한다.
var game
var settings
var p
var c
var switches := 0


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(30).timeout.connect(func(): quit(1))
	call_deferred("_run")


func scene() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 6:
		await process_frame
	p = current_scene.player
	c = p.lab.combat
	current_scene.spawner.set_process(false)


func mob(at: Vector2):
	var e = current_scene.spawner._spawn_formed(at+p.global_position,"runner")
	e.set_physics_process(false)
	e.hp = 5000
	e.max_hp = 5000
	return e


func capture(id: String) -> void:
	if "--capture" in OS.get_cmdline_user_args():
		p._update_weapon_visual()
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://build/"+id+".png")


func setup_pair(a: String,b: String,build := {}) -> void:
	settings.lab_config = {"mode":"custom","weapons":[a,b],"build":build}
	await scene()
	p.set_physics_process(false)
	p.facing = Vector2.RIGHT
	var controls = current_scene.get_node("TouchControls")
	controls.enabled = true
	controls.aim_held = true
	controls.aim_vector = Vector2.RIGHT
	p._update_weapon_visual()
	for e in get_nodes_in_group("enemies"):
		e.free()
	for prop in get_nodes_in_group("world_props"):
		prop.free()
	assert(game.running and p.weapon_id == a)


func _run() -> void:
	settings = root.get_node("Loadout")
	game = root.get_node("Game")
	settings.options.guide = false
	settings.options.autosave = false
	settings.options.motion = false
	settings.indoor_structures = false
	settings.completed.assign(settings.TRIALS.keys())
	settings.lab_config.clear()
	await scene()
	assert(p.choosing_passive)
	p.apply_passive("weapon:assault_rifle")
	for i in 3: await process_frame
	assert(not p.choosing_passive)
	p._grant_offer_card("lab:assault_rifle:wire")
	game.elapsed = 55.1
	for i in 4: await process_frame
	assert(not p.choosing_passive)
	p._grant_offer_card("weapon:emp_launcher")
	for i in 3: await process_frame
	assert(not p.choosing_passive)
	p._grant_offer_card("lab:emp_launcher:wheel")
	for k in [1,2]:
		for n in 3:
			p._grant_offer_card("lab:assault_rifle:power")
			p.lab.growth.schedule()
			assert(p._pending_passive_picks == 0)
		for i in 3: await process_frame
		assert(not p.choosing_passive)
		var next_id := "lab:assault_rifle:coat" if k == 1 else "lab:assault_rifle:saw"
		var found := false
		for attempt in 200:
			if next_id in p._level_choices():
				found = true
				break
		assert(found)
		p._grant_offer_card("lab:assault_rifle:coat" if k == 1 else "lab:assault_rifle:saw")
	assert(p.weapon_band_fills_for("assault_rifle") == [4,4,1])
	for n in 3:
		p._grant_offer_card("lab:assault_rifle:power")
		assert(p.weapon_band_fills_for("assault_rifle") == [4,4,n+2])
	assert(p.lab.growth.count_for("emp_launcher") == 0)
	assert(p.lab.growth.count_for("assault_rifle") == 9)
	assert(not p.lab.growth.allowed("lab:assault_rifle:power"))
	p.lab.charges.assault_rifle = p._current_weapon().cost
	p.lab.fire_slot(0,0.01,Vector2.RIGHT)
	assert(p.lab.reloading("assault_rifle"))
	p.lab.charges.assault_rifle = 36.0
	p.lab.waits.assault_rifle = 0.5
	assert(game.book.suspend(current_scene))
	assert(game.book.prepare())
	await scene()
	assert(p.lab.growth.count_for("assault_rifle") == 9 and p.lab.energy("assault_rifle") == 36)
	assert(p.augments.has("lab:assault_rifle:coat"))
	assert(p.lab.reloading("assault_rifle"))
	p.attack_cooldown_left = 0
	p.lab.fire_slot(0,0.01,Vector2.RIGHT)
	assert(p.lab.energy("assault_rifle") == 36)
	p.weapon_bags.assault_rifle.augments = {"lab:ar_ak":1,"lab:mg_brace":1}
	p.lab.growth.restore({"common":{"power":1}})
	assert(p.weapon_bags.assault_rifle.augments.has("lab:assault_rifle:coat"))
	print("PASS progression, independent ranks, resume and legacy conversion")
	await setup_pair("taser","flamethrower")
	var shots: int = p.attack_count
	for i in 27:
		p.attack_cooldown_left = 0
		p.lab.fire_slot(0,0.1,Vector2.RIGHT)
	assert(p.attack_count == shots+27 and p.lab.reloading("taser"))
	assert(p.lab.energy("taser") > 0 and p.lab.energy("taser") < p._current_weapon().cost)
	p.lab.fire_slot(-1,0.01,Vector2.RIGHT)
	p.lab.fire_slot(1,0.01,Vector2.RIGHT)
	assert(p.attack_count == shots+28 and not p.lab.reloading("flamethrower"))
	p.lab.tick(1.0)
	p.lab.fire_slot(0,0.01,Vector2.RIGHT)
	assert(p.attack_count == shots+28 and p.lab.energy("taser") > 10)
	p.lab.charges.taser = 99.9
	p.lab.fire_slot(0,0.01,Vector2.RIGHT)
	assert(p.attack_count == shots+28)
	p.lab.tick(0.01)
	assert(p.lab.energy("taser") == 100)
	p.lab.fire_slot(0,0.01,Vector2.RIGHT)
	assert(p.attack_count == shots+29 and not p.lab.reloading("taser"))
	print("PASS empty automatic weapon, swap, 99.9% lock and held restart")
	await setup_pair("flamethrower","taser")
	var front = mob(Vector2(114,0))
	var rear := []
	for i in [-1,0,1]:
		rear.append(mob(Vector2(114,0)+Vector2.RIGHT.rotated(i*PI/10)*208))
	for i in 3:
		c.fire(p._current_weapon(),Vector2.RIGHT)
	assert(front.elemental_frozen > 0)
	p.lab.select_slot(1)
	p.lab.trigger(0.01,true,Vector2.RIGHT)
	for e in rear:
		assert(is_equal_approx(e.hp,5000-p._current_weapon().damage*0.8))
	assert(front.elemental_frozen > 0)
	await capture("prism")
	c.hit(front,"fire",2,"ember")
	assert(front.elemental_frozen == 0 and c.fields[0].kind == "water")
	c.interact(front.global_position,front.global_position,2,"ice","flamethrower")
	assert(c.fields[0].kind == "ice")
	c.interact(front.global_position,front.global_position,2,"fire","ember")
	c.interact(front.global_position,front.global_position,2,"shock","rod")
	assert(c.fields[0].charged > c.now)
	print("PASS refraction and ice/water/electricity")
	await setup_pair("assault_rifle","emp_launcher",{"assault_rifle":["lab:assault_rifle:coat"]})
	var anchor = mob(Vector2(290,0))
	var swept = mob(Vector2(140,54))
	p.weapon_switched.connect(func(_old,_new): switches+=1)
	p.lab.fire_slot(p.lab.button_slot(true,false),0.01,Vector2.RIGHT)
	assert(c.wire.kind == "oil" and c.wire.target == anchor)
	p.global_position.y += 108
	c.tick(0.03)
	assert(c.states[swept].oil > c.now)
	p.lab.fire_slot(p.lab.button_slot(true,true),0.01,Vector2.RIGHT)
	c.tick(0.016)
	assert(c.wire.kind == "fire")
	p.lab.fire_slot(p.lab.button_slot(true,false),0.01,Vector2.RIGHT)
	assert(switches == 2 and p.attack_count == 2 and p.attack_cooldown_left > 0)
	p.lab.tick(0.36)
	assert(c.states[swept].fire > c.now)
	await capture("harpoon")
	p.lab.tick(0.34)
	assert(p.lab.recovering("assault_rifle") and p.lab.energy("assault_rifle") > 78)
	anchor.hp = 0
	c.tick(0.016)
	assert(c.wire.is_empty())
	print("PASS input order, cooldowns, recovery, oil and fire wire")
	await setup_pair("pierce_pistol","grenade_launcher")
	var first = mob(Vector2(90,0))
	var second = mob(Vector2(160,0))
	var third = mob(Vector2(240,0))
	c.mark(first,"fire",c.now+3,"ember")
	c.mark(first,"poison",c.now+2,"sniper",3)
	c.fire(p._current_weapon(),Vector2.RIGHT)
	assert(c.states[first].stacks == 3 and c.states[second].stacks == 1)
	assert(c.states[third].poison == 0 and c.states[second].fire == 0)
	p.lab.select_slot(1)
	c.fire(p._current_weapon(),Vector2.RIGHT)
	c.interact(first.global_position,first.global_position,1,"ice","flamethrower")
	c.tick(2)
	assert(c.bombs.size() == 1 and c.bombs[0].frozen)
	c.interact(first.global_position,first.global_position,1,"physical","pierce_pistol")
	assert(c.bombs.is_empty())
	c.zone("poison",first.global_position,58,"spore_pack")
	c.interact(first.global_position,first.global_position,2,"fire","ember")
	assert(c.fields.is_empty())
	print("PASS status transfer, frozen bomb and poison explosion")
	await setup_pair("shotgun","sniper")
	p.lab.growth.install("lab:shotgun:charge")
	p.lab.fire_slot(0,0.7,Vector2.RIGHT)
	assert(p.lab.charge == 1 and p.lab.energy("shotgun") == 100)
	p.lab.fire_slot(1,0.1,Vector2.RIGHT)
	assert(p.lab.charge < 0 and p.lab.energy("shotgun") == 100)
	p.lab.tick(0.5)
	p.attack_cooldown_left = 0.0
	p.lab.fire_slot(0,0.7,Vector2.RIGHT)
	p.lab.charges.shotgun = p._current_weapon().cost
	var target = mob(Vector2(80,0))
	target.elemental_frozen = 1
	p.lab.fire_slot(-1,0.1,Vector2.RIGHT)
	assert(not p.lab.reloading("shotgun"))
	assert(target.hp < 4900 and target.elemental_frozen == 0)
	p.lab.fire_slot(1,0.1,Vector2.RIGHT)
	assert(c.states[target].stacks == 1)
	for gear in PassiveCatalog.PASSIVES:
		p.passives[gear.id] = 1
		p.passive_augments["tune_"+gear.id] = 1
	p.lab.supports.on_dash()
	p.lab.supports.after_dash(p.global_position)
	p.lab.tick(0.02)
	assert(c.bombs.size() == 1 and c.fields.size() >= 3)
	for wid in p.lab.Cards.WEAPONS:
		for tier in p.lab.Cards.BANDS:
			for id in p.lab.Cards.pool(wid,tier,""):
				var w: Dictionary = p.lab.profile(wid,{id:1})
				assert(w.mods.size() == 1 and w == p.lab.profile(wid,{id:1},true))
				c.fire(w,Vector2.RIGHT)
				c.tick(0.04)
	print("PASS shatter, supports and every weapon profile")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	for i in 4: await process_frame
	quit()
