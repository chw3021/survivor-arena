extends SceneTree
## 획득 → 실버 특성 → 능력치의 순서와 신규 장비 카드의 내용을 검증한다.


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
			assert(not label.text.contains("재장전"),label.text)
			result += label.text.replace("\n"," ") + " "
	return result


func hover(label: Label, index: int) -> void:
	var event := InputEventMouseMotion.new()
	var local := label.get_character_bounds(index).get_center()
	event.position = root.get_final_transform() * label.get_global_transform_with_canvas() * local
	event.global_position = event.position
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	for i in 4: await process_frame


func run():
	root.size = Vector2i(1280,720)
	var loadout = root.get_node("Loadout")
	var tips = root.get_node("EffectTips")
	var catalog := load("res://scripts/synergy_guide.gd")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.large = true
	loadout.options.motion = false
	loadout.options.autosave = false
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 18: await process_frame
	var p = current_scene.player
	var hud = current_scene.hud
	for id in p.peek_offer_options():
		assert(id.begins_with("weapon:"))
	var card = hud._card_roots[0]
	var previews := 0
	var seen := {}
	assert(WeaponCatalog.pickable_ids().size() == 8)
	for a in WeaponCatalog.pickable_ids():
		hud._fill_card(0,"weapon:"+a)
		var first_text := card_text(card)
		var element: String = AugmentCatalog.LabCards.STANCE[a][0]
		assert(first_text.contains(element) and first_text.contains("무기 1"))
		assert(first_text.contains(AugmentCatalog.LabCards.INNATE[a]),first_text)
		assert(not card.find_child("GemRow",true,false).visible)
		for i in 4: await process_frame
		var desc: Label = card.find_child("DescLabel",true,false)
		if a == "assault_rifle":
			await hover(desc,desc.text.find("감전"))
			assert(tips._panel.visible and tips._current == "감전")
			assert(root.get_visible_rect().encloses(tips._panel.get_global_rect()))
			await hover(desc,0)
			assert(not tips._panel.visible)
		p._equip_run_weapon(a)
		assert(p.weapon_band_fills()==[0,0,0])
		if a == "assault_rifle":
			hud._fill_card(0,"lab:assault_rifle:coat")
			for i in 4: await process_frame
			var wire := card_text(card)
			for part in ["기름 코팅","회수 전까지"]:
				assert(wire.contains(part),wire)
			assert(card.get_global_rect().encloses(desc.get_global_rect()))
			assert(root.get_visible_rect().encloses(hud._reroll_btn.get_global_rect()))
		for id in p._chest_offer_options(50):
			assert(AugmentCatalog.get_by_id(id).kind in ["support","lab_stat"])
		for b in WeaponCatalog.pickable_ids():
			if b == a: continue
			hud._fill_card(0,"weapon:"+b)
			for i in 3: await process_frame
			var text := card_text(card)
			var combo: Array = catalog.pair(a,b)
			assert(combo == catalog.pair(b,a))
			previews += 1
			assert(text.contains(AugmentCatalog.LabCards.STANCE[b][0]) and text.contains("무기 2"))
			if combo.is_empty():
				assert(text.contains(AugmentCatalog.LabCards.STANCE[b][1]),text)
			else:
				seen[combo[2]] = true
				assert(text.contains(combo[2]) and text.contains(combo[3]),text)
			assert(not text.contains("실버") and not text.contains("합동 공격"))
			for item in card.find_child("Changes",true,false).find_children("*","Label",true,false):
				assert(card.get_global_rect().encloses(item.get_global_rect()),str(item.text," ",card.get_global_rect()," ",item.get_global_rect()))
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
		var brief := AugmentCatalog.card_description(AugmentCatalog.get_by_id(data.id))
		assert(not brief.is_empty() and card_text(card).contains(data.desc))
	p._grant_offer_card("oil_tank")
	assert(p.has_support("oil_tank") and not p.passive_augments.has("tune_oil_tank"))
	assert("tune_oil_tank" in p._chest_offer_options(100))
	p._grant_offer_card("tune_oil_tank")
	p._grant_offer_card("lab:pierce_pistol:bore")
	assert(p.passive_augments.has("tune_oil_tank") and p.weapon_band_fills()==[1,0,0])
	assert("lab:pierce_pistol:quick" in p._chest_offer_options(100))
	assert(previews == 56 and seen.size() == catalog.PAIRS.size())
	print("Acquisitions and all 56 elemental previews PASS")
	quit(0)
