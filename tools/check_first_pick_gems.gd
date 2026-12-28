extends SceneTree
## 획득 → 실버 특성 → 능력치의 순서와 신규 장비 카드의 내용을 검증한다.
const Catalog := preload("res://scripts/synergy_catalog.gd")


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(45.0).timeout.connect(func(): quit(1))
	call_deferred("run")


func card_text(card) -> String:
	var result := ""
	for label in card.find_children("*","Label",true,false):
		if label.is_visible_in_tree():
			result += label.text + " "
	return result


func run():
	var loadout = root.get_node("Loadout")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.large = true
	loadout.options.motion = false
	loadout.options.autosave = false
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 6: await process_frame
	var p = current_scene.player
	var hud = current_scene.hud
	for id in p.peek_offer_options():
		assert(id.begins_with("weapon:"))
	var card = hud._card_roots[0]
	for a in WeaponCatalog.pickable_ids():
		hud._fill_card(0,"weapon:"+a)
		var first_text := card_text(card)
		var first_reward: Dictionary = Catalog.group(a)
		assert(first_text.contains(Catalog.data.states[a].state))
		assert(first_text.contains("두 번째 주무기 획득 시 활성화"))
		assert(first_text.contains(Catalog.data.states[a].group) and first_text.contains(first_reward.name))
		assert(not first_text.contains(first_reward.effect))
		assert(not card.find_child("GemRow",true,false).visible)
		p._equip_run_weapon(a)
		assert(p.weapon_band_fills()==[0,0,0])
		var choices := AugmentCatalog.chest_meta_pool(p._mixed_offer_ctx())
		for id in choices:
			var d := AugmentCatalog.get_by_id(id)
			assert(d.kind in ["support","weapon"] or (d.kind=="augment" and d.weapon==a))
		for b in WeaponCatalog.pickable_ids():
			if b == a: continue
			hud._fill_card(0,"weapon:"+b)
			for i in 3: await process_frame
			var text := card_text(card)
			assert(text.contains(Catalog.data.states[b].state))
			assert(not text.contains("두 번째 주무기 획득 시 활성화"))
			assert(text.contains(Catalog.effect(a,b,0)) and not text.contains(Catalog.effect(b,a,0)))
			var reward: Dictionary = Catalog.group(b)
			assert(text.contains("첫 연계 명중") and text.contains(Catalog.data.states[b].group))
			assert(text.contains(reward.name) and text.contains(reward.effect))
			if reward.name != first_reward.name:
				assert(not text.contains(first_reward.effect))
			assert(root.get_visible_rect().encloses(card.get_global_rect()),str(card.get_global_rect()))
			assert(root.get_visible_rect().encloses(hud._reroll_btn.get_global_rect()),str(hud._reroll_btn.get_global_rect()))
		p.weapons_picked_count = 0
	p._grant_offer_card("weapon:pierce_pistol")
	assert(p.weapon_band_fills()==[0,0,0] and p.augments.is_empty())
	assert(not p._can_gain_new_slot_item("sg_frag") and not p._can_gain_new_slot_item("am_chain"))
	p._grant_offer_card("sg_frag")
	p._grant_offer_card("am_chain")
	assert(p.weapons_picked_count==1 and p.passives.is_empty())
	assert(AugmentCatalog.stat_offer_pool(p._mixed_offer_ctx()).is_empty())
	for data in PassiveCatalog.PASSIVES:
		hud._fill_card(0,data.id)
		assert(card_text(card).contains(data.name) and not card.find_child("GemRow",true,false).visible)
		assert(not card_text(card).contains("골드 기준"))
		assert(AugmentCatalog.card_description(AugmentCatalog.get_by_id(data.id))==data.desc)
	p._grant_offer_card("auto_mine")
	assert(p.has_support("auto_mine") and p.support_band_fills("auto_mine")==[0,0,0])
	assert(AugmentCatalog.stat_offer_pool(p._mixed_offer_ctx()).is_empty())
	var pool := AugmentCatalog.chest_meta_pool(p._mixed_offer_ctx())
	assert("am_chain" in pool and "pp_precise_load" in pool)
	p._grant_offer_card("am_chain")
	p._grant_offer_card("pp_precise_load")
	assert(p.support_band_fills("auto_mine")==[1,0,0] and p.weapon_band_fills()==[1,0,0])
	assert("pstat:auto_mine:dmg" in AugmentCatalog.stat_offer_pool(p._mixed_offer_ctx()))
	print("Acquisitions and 72 directional previews PASS")
	quit(0)
