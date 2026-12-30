extends SceneTree
## Verify the live card pools, save migration and practice isolation.
const Cards := preload("res://scripts/arsenal/catalog.gd")
const PP := "pierce_pistol"
const SG := "shotgun"
var settings
var game
var p


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(30).timeout.connect(func(): quit(1))
	call_deferred("run")


func scene(name: String) -> void:
	change_scene_to_file("res://scenes/" + name + ".tscn")
	await scene_changed
	for i in 4:
		await process_frame
	if name == "main":
		p = current_scene.player


func run() -> void:
	settings = root.get_node("Loadout")
	game = root.get_node("Game")
	settings.options.guide = false
	settings.options.autosave = false
	settings.options.motion = false
	settings.completed.clear()
	await scene("main_menu")
	var admin = current_scene.find_child("AdminMode",true,false)
	assert(not admin.button_pressed and not settings.locked_weapons().is_empty())
	admin.button_pressed = true
	assert(settings.admin and not settings.records_enabled() and settings.locked_weapons().is_empty())
	admin.button_pressed = false
	assert(settings.records_enabled() and not settings.can_enter("rise_8"))
	await scene("main")
	assert(p.lab.growth.timed and not settings.sandbox())
	assert(not p._can_gain_new_slot_item("weapon:sniper"))
	for i in 64:
		var first = p._level_choices()
		assert(first.size() == 3)
		for id in first:
			assert(id.begins_with("weapon:") and id.trim_prefix("weapon:") not in settings.locked_weapons())
	p.apply_passive("weapon:" + PP)
	for i in 3: await process_frame
	assert(not p.choosing_passive and p.weapon_band_fills_for(PP) == [0,0,0])
	var weapon_seen := false
	var skipped := false
	for i in 100:
		var options = p._level_choices()
		assert(options.size() == 3 and options[0] in Cards.pool(PP,"silver",""))
		var weapons := 0
		for id in options.slice(1):
			assert(not id.begins_with("lab:"+PP+":"))
			weapons += int(id.begins_with("weapon:"))
		assert(weapons <= 1)
		weapon_seen = weapon_seen or weapons == 1
		skipped = skipped or weapons == 0
	assert(weapon_seen and skipped)
	p.add_xp(p.xp_to_next)
	p._offer_passive_choice_if_needed()
	assert(p.choosing_passive and p._active_offer_kind == "level")
	var old = p.peek_offer_options()[0]
	assert(p.reroll_offer() and p.peek_offer_options()[0] != old)
	p.apply_passive(p.peek_offer_options()[0])
	assert(not p._can_gain_new_slot_item("lab:pierce_pistol:tracer"))
	p._grant_offer_card("lab:pierce_pistol:bore")
	p._grant_offer_card("weapon:" + SG)
	for i in 3: await process_frame
	assert(not p.choosing_passive and p._level_choices()[0] in Cards.pool(SG,"silver",""))
	p._grant_offer_card("lab:shotgun:swing")
	assert(p.weapon_band_fills_for(PP) == [1,0,0] and p.weapon_band_fills_for(SG) == [1,0,0])
	check_offers()
	check_grade_weights()
	check_stats()
	await check_migration()
	await check_practice()
	await scene("main_menu")
	print("PASS elemental offers, ranks, migration and practice")
	quit()


func check_offers() -> void:
	seed(8217)
	var seen := {}
	for i in 300:
		var offer = p._level_choices()
		assert(offer.size() == 3 and Cards.cards[offer[0]].kind == "lab_stat")
		assert(Cards.cards[offer[0]].weapon in [PP,SG])
		for id in offer:
			assert(offer.count(id) == 1 and p._can_gain_new_slot_item(id))
			assert(AugmentCatalog.get_by_id(id).kind in ["support","lab_stat"])
			seen[id] = true
	for item in PassiveCatalog.PASSIVES:
		assert(seen.has(item.id))
	for wid in [PP, SG]:
		for stat in ["power","speed","reach","reload"]:
			assert(seen.has("lab:%s:%s" % [wid,stat]))
	p._grant_offer_card("shield")
	var chest = p._chest_offer_options(100)
	assert("tune_shield" in chest)
	for id in chest:
		if id != "tune_shield":
			assert(Cards.cards[id].tier == "silver" and id not in ["lab:pierce_pistol:bore","lab:shotgun:swing"])
	p._grant_offer_card("tune_shield")
	assert(p.lab.supports.tuned("shield") and "tune_shield" not in p._chest_offer_options(100))


func check_grade_weights() -> void:
	var g = p.lab.growth
	var pool: Array[String] = ["lab:pierce_pistol:bore","lab:pierce_pistol:oil","lab:pierce_pistol:fan"]
	var hits := [0,0,0]
	for i in 20500:
		var out: Array[String] = []
		g._weighted(pool,1,[],out)
		hits[pool.find(out[0])] += 1
	print("GRADE DRAW ",hits)
	for i in 3:
		assert(abs(hits[i]-[10000,6500,4000][i]) < 400)
	for wid in Cards.WEAPONS:
		for key in ["power","speed","reload","reach"]:
			assert(AugmentCatalog.icon_path("lab:"+wid+":"+key)==AugmentCatalog.icon_path("weapon:"+wid))
	for gear in PassiveCatalog.PASSIVES:
		assert(AugmentCatalog.icon_path("pstat:"+gear.id+":dmg")==AugmentCatalog.icon_path(gear.id))
	g.ranks[PP] = {"power":3}
	assert(g._band("lab:pierce_pistol:speed") == "gold")
	g.ranks[PP].power = 6
	assert(g._band("lab:pierce_pistol:speed") == "prism")
	g.ranks.erase(PP)


func check_stats() -> void:
	var before = p.lab.profile(PP,{})
	var other = p.lab.profile(SG,{})
	for stat in ["power","speed","reach","reload"]:
		p._grant_offer_card("lab:%s:%s" % [PP,stat])
	var after = p.lab.profile(PP,{})
	assert(after.damage > before.damage and after.cooldown < before.cooldown)
	assert(after.range > before.range and after.recovery == before.recovery)
	assert(p.weapon_band_fills_for(PP) == [4,0,0])
	assert(p.lab.profile(SG,{}) == other)
	p.lab.growth.schedule()
	p._offer_passive_choice_if_needed()
	assert(not p.choosing_passive)
	p._grant_offer_card("lab:pierce_pistol:oil")
	assert(p.weapon_band_fills_for(PP) == [4,1,0])
	p._grant_offer_card("lab:pierce_pistol:reload")
	assert(p.lab.profile(PP,{}).recovery > before.recovery)
	p._grant_offer_card("lab:pierce_pistol:quick")
	assert(p.weapon_augments_for(PP) == {"lab:pierce_pistol:quick":1,"lab:pierce_pistol:oil":1})


func check_migration() -> void:
	assert(game.book.suspend(current_scene))
	var slot = game.book.read_data(game.book.SLOT)
	slot.arsenal = {"common":{"power":1,"vitality":2}}
	slot.player.weapon_bags[PP].augments = {"lab:pp_dual":1,"lab:pp_ricochet":1}
	slot.player.weapon_bags[SG].augments = {"lab:sg_double":1}
	slot.player.passives = {"auto_mine":1}
	slot.player.passive_meta = {"auto_mine":{"completed":2}}
	assert(game.book.valid_slot(slot) and game.book.write_data(game.book.SLOT,slot))
	assert(game.book.prepare())
	await scene("main")
	assert(p.weapon_band_fills_for(PP) == [4,1,0] and p.weapon_band_fills_for(SG) == [2,0,0])
	assert(p.lab.growth.count_for(PP) == 3 and p.lab.growth.count_for(SG) == 1)
	assert(p.lab.growth.common.vitality == 2 and p.lab.energy(PP) == 100)
	assert(p.passives == {"oil_tank":1} and p.lab.supports.tuned("oil_tank"))


func check_practice() -> void:
	var original = FileAccess.get_file_as_bytes(game.book.SLOT)
	p.lab.growth.ranks.clear()
	var profiles := {}
	for wid in Cards.WEAPONS:
		for tier in Cards.BANDS:
			var pool := Cards.pool(wid,tier,"")
			assert(pool.size() >= 3)
			for id in pool:
				profiles[id] = p.lab.profile(wid,{id:1})
	settings.lab_config = {"mode":"custom","weapons":["sniper",PP],"build":{PP:["lab:pierce_pistol:oil"]}}
	await scene("main")
	assert(not p.lab.growth.timed and not settings.records_enabled())
	assert(p.weapon_id=="sniper" and p.weapon_augments_for(PP).has("lab:pierce_pistol:oil"))
	assert(not game.book.suspend(current_scene) and not game.book.suspend(current_scene,true))
	assert(settings.completed.is_empty() and FileAccess.get_file_as_bytes(game.book.SLOT) == original)
	for id in profiles:
		var wid = Cards.cards[id].weapon
		assert(p.lab.profile(wid,{id:1}) == profiles[id],id)
