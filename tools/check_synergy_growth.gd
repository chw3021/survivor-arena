extends SceneTree
## 실전 저장본에서 등급, 처치 게이지, 진행 중인 효과와 구 무기 이전을 검사한다.
const Catalog := preload("res://scripts/synergy_catalog.gd")


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(60.0,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("run")


func run():
	var game = root.get_node("Game")
	var loadout = root.get_node("Loadout")
	loadout.options.autosave = false
	loadout.completed.assign(loadout.TRIALS.keys())
	var old := {"machine_gun>sniper":{"grade":1,"wins":4,"peak":20.0},
		"taser>shotgun":{"grade":2,"wins":2,"peak":40.0},"machine_gun>assault_rifle":{"grade":0},
		"unknown":{"grade":2},"pierce_pistol>sniper":{"grade":8}}
	var merged := {}
	Catalog.merge_records(merged,old)
	Catalog.merge_records(merged,old)
	assert(merged.size()==2 and merged.has("berserker"))
	assert(merged.executioner.grade==2 and merged.executioner.wins==4 and merged.executioner.peak==40)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 5: await process_frame
	var p = current_scene.player
	p.apply_passive("weapon:shotgun")
	p._grant_offer_card("weapon:assault_rifle")
	assert(p.synergy.key()=="berserker" and p.lab.rest_slot==0)
	p._try_switch_weapon()
	assert(p.lab.rest_slot==1 and p.weapon_id=="assault_rifle")
	game.kills += Catalog.RAGE_KILLS+5
	p.synergy.tick(0.1)
	assert(p.synergy.raging() and p.synergy.kills==5)
	p.magazine_count = 7
	assert(game.book.suspend(current_scene))
	var legacy: Dictionary = game.book.read_one(game.book.SLOT)
	assert(game.book.prepare())
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	p = current_scene.player
	assert(p.weapon_id=="assault_rifle" and p.magazine_count==7 and p.lab.rest_slot==1)
	assert(p.synergy.raging() and p.synergy.kills==5)
	p._try_switch_weapon()
	assert(p.weapon_id=="shotgun" and p.magazine_count==1)
	assert(p.synergy.raging() and p.synergy.kills==5)
	p.synergy.tick(Catalog.RAGE_TIME)
	assert(not p.synergy.raging() and p.synergy.kills==5)
	# 기존 기관총 단독 및 두 자동화기 동시 장착의 이전. 도감과 전투 기록 키도 함께 변경한다.
	legacy.player.weapon_slots[1] = "machine_gun"
	legacy.player.weapon_id = "machine_gun"
	var bags: Dictionary = legacy.player.weapon_bags
	bags.machine_gun = bags.assault_rifle
	bags.erase("assault_rifle")
	bags.machine_gun.augments = {"mg_incendiary":1}
	legacy.stats.links = {"shotgun>machine_gun":1}
	legacy.stats.damage = {"machine_gun":160.0}
	legacy.field.synergy = {"format":2,"joint":{"charged":{"shotgun":true}}}
	var dual := legacy.duplicate(true)
	dual.player.weapon_slots[0] = "assault_rifle"
	dual.player.weapon_bags.assault_rifle = dual.player.weapon_bags.shotgun
	dual.player.weapon_bags.erase("shotgun")
	game.book.migrate_weapons(dual)
	assert(dual.player.weapon_slots==["assault_rifle","shotgun"])
	assert(dual.player.weapon_bags.shotgun.augments.has("sg_auto"))
	assert(dual.player.weapon_id=="shotgun")
	assert(game.book.write_data(game.book.SLOT,legacy))
	assert(game.book.prepare())
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	p = current_scene.player
	assert(p.weapon_id=="assault_rifle" and p.has_aug("lab:mg_gatling"))
	assert(p.synergy.key()=="berserker" and p.synergy.kills==0 and not p.synergy.raging())
	assert(game.book.stats.damage.assault_rifle==160.0)
	assert(game.book.stats.links=={"berserker":true})
	assert(p._pending_passive_picks==0 and p._offer_kinds.is_empty())
	assert(game.book.suspend(current_scene))
	print("CLASS SAVE PASS: discovery, cooldowns, weapon migration, slot restore")
	quit(0)
