extends "res://tools/check_arsenal.gd"
## 실제 본게임 씬에서 획득, 저장, 잠금과 실험실 전투 프로필의 일치를 검증한다.


func test() -> void:
	loadout = root.get_node("Loadout")
	game = root.get_node("Game")
	cards = load("res://scripts/arsenal/catalog.gd")
	loadout.completed.clear()
	loadout.options.autosave = false
	loadout.options.motion = false
	loadout.options.guide = false
	loadout.perk = ""
	loadout.lab_config.clear()
	await scene("main")
	p = current_scene.player
	assert(p.lab and p.lab.growth.timed and loadout.records_enabled())
	assert(p.choosing_passive and p.peek_offer_options().size()==3)
	for i in 50:
		for option in p._level_choices():
			assert(option.begins_with("weapon:") and option.trim_prefix("weapon:") not in loadout.locked_weapons())
	assert(not p._can_gain_new_slot_item("weapon:sniper"))
	p.apply_passive("weapon:"+PP)
	await frames(3)
	assert(p.lab.growth.can_defer() and p.lab.growth.target==PP)
	p.lab.growth.defer_silver()
	assert(game.running and not p._can_gain_new_slot_item("lab:pp_sun"))
	p._grant_offer_card("lab:power")
	p._grant_offer_card("lab:vitality")
	assert(game.book.suspend(current_scene))
	assert(game.book.prepare())
	await scene("main")
	p = current_scene.player
	assert(game.running and p.lab.growth.common.power==1 and p.lab.growth.common.vitality==1)
	game.elapsed=11
	await frames(3)
	assert(p.choosing_passive and not p.lab.growth.can_defer())
	current_scene.hud._select_card(0)
	p._grant_offer_card("weapon:"+SG)
	await frames(3)
	assert(p.lab.growth.target==SG and p.choosing_passive)
	current_scene.hud._select_card(0)
	assert(p.synergy.key()=="executioner" and p.synergy.grade()==0)
	for t in [90,150,240,330]:
		game.elapsed=t
		await frames(4)
		if t in [90,240]:
			assert(p.lab.growth.choosing_track)
			current_scene.hud._select_card(0)
			await frames(3)
		assert(p.choosing_passive and p.peek_offer_options()[0].begins_with("lab:"))
		current_scene.hud._select_card(0)
		assert(p.synergy.grade()==int(t>=150)+int(t>=330))
	var first = p.weapon_augments_for(PP).duplicate()
	assert(first.size()==3 and p.weapon_augments_for(SG).size()==3)
	p.lab.stance(0.2,0,false)
	assert(p.weapon_id==PP)
	p.lab.stance(0.1,1,false)
	assert(p.weapon_id==SG)
	p.lab.stance(0.1,1,true)
	assert(p.weapon_id==PP)
	assert(game.book.suspend(current_scene,true) and game.book.prepare(true))
	await scene("main")
	p = current_scene.player
	assert(p.lab.rest_slot==1 and p.lab.role_id(true)==PP and p.synergy.grade()==2)
	assert(first==p.weapon_augments_for(PP) and p.lab.growth.common.power==1)
	var original = FileAccess.get_file_as_bytes(game.book.SLOT)
	loadout.lab_config={"mode":"custom","weapons":["sniper",PP],"build":{PP:["lab:pp_sun"]}}
	await scene("main")
	p = current_scene.player
	assert(not loadout.records_enabled() and not p.lab.growth.timed and p.weapon_id=="sniper")
	assert(p.weapon_augments_for(PP).has("lab:pp_sun") and p.synergy.key()=="assassin")
	assert(not game.book.suspend(current_scene) and not game.book.suspend(current_scene,true))
	assert(loadout.completed.is_empty() and FileAccess.get_file_as_bytes(game.book.SLOT)==original)
	await compare_profiles()
	await scene("main_menu")
	print("UNIFIED PASS: main and sandbox 97 cards, actual role swaps, tiers, locks and saves")
	quit()


func compare_profiles() -> void:
	loadout.completed.assign(loadout.TRIALS.keys())
	var profiles := {}
	for sandbox in [false,true]:
		loadout.lab_config = {"mode":"custom","weapons":[PP],"build":{}} if sandbox else {}
		await scene("main")
		p = current_scene.player
		p.set_physics_process(false)
		if not sandbox:
			p.apply_passive("weapon:"+PP)
		for id in cards.cards:
			var c: Dictionary = cards.cards[id]
			if c.kind != "augment":
				continue
			p.weapons_picked_count=0
			p._equip_run_weapon(c.weapon)
			assert(p._can_gain_new_slot_item(id))
			p._grant_offer_card(id)
			assert(p.has_aug(id) and p.augments.size()==1)
			for moving in [false,true]:
				p.lab.stance(0.2,float(moving),false)
				var profile = p._current_weapon()
				var key := str(id,"/",moving)
				if sandbox:
					assert(profiles[key]==profile,key)
				else:
					profiles[key]=profile
	assert(profiles.size()==194)
