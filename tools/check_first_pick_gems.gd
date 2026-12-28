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
			assert(not label.text.contains("→"),label.text)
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
		var family: String = Catalog.FAMILIES[a]+" 계열"
		assert(first_text.contains(family))
		assert(first_text.contains(WeaponCatalog.get_by_id(a).note))
		# 획득 카드에는 지금 쓸 수 있는 기본 공격만 소개한다.
		assert(not first_text.contains("특성"),first_text)
		if a == "assault_rifle":
			assert("기관총" not in first_text and "연사" in first_text and "최대 3명" in first_text,first_text)
		assert(not first_text.contains("연계"))
		assert(not card.find_child("GemRow",true,false).visible)
		for i in 4: await process_frame
		var desc: Label = card.find_child("DescLabel",true,false)
		var start := desc.text.find(family)
		assert(start >= 0)
		await hover(desc,start)
		assert(tips._panel.visible and tips._current == family)
		assert(tips._body.text.contains(WeaponCatalog.get_by_id(a).name))
		assert(root.get_visible_rect().encloses(tips._panel.get_global_rect()))
		await hover(desc,start+family.length()+1)
		assert(not tips._panel.visible)
		p._equip_run_weapon(a)
		assert(p.weapon_band_fills()==[0,0,0])
		if a == "assault_rifle":
			hud._fill_card(0, "mg_gatling")
			for i in 4: await process_frame
			var gatling := card_text(card)
			for part in ["기관총","탄창 +36발","최대 +90%","퍼짐 +50%","재장전 시간 +25%","이동 속도 -15%","장탄 60발"]:
				assert(gatling.contains(part),gatling)
			assert(card.get_global_rect().encloses(desc.get_global_rect()))
			assert(root.get_visible_rect().encloses(hud._reroll_btn.get_global_rect()))
		var choices := AugmentCatalog.chest_meta_pool(p._mixed_offer_ctx())
		for id in choices:
			var d := AugmentCatalog.get_by_id(id)
			assert(d.kind in ["support","weapon"] or (d.kind=="augment" and d.weapon==a))
		for b in WeaponCatalog.pickable_ids():
			if b == a: continue
			hud._fill_card(0,"weapon:"+b)
			for i in 3: await process_frame
			var text := card_text(card)
			var combo := Catalog.pair(a,b)
			assert(combo == Catalog.pair(b,a))
			seen[combo.key] = true
			previews += 1
			assert(text.contains(Catalog.FAMILIES[b]+" 계열"))
			assert(text.contains(combo.name) and text.contains(combo.skill),text)
			var summary := Catalog.description(combo.key,0)
			assert(not summary.contains("{") and text.contains(summary),text)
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
		assert(brief.length() < data.desc.length() and card_text(card).contains(brief))
	p._grant_offer_card("auto_mine")
	assert(p.has_support("auto_mine") and p.support_band_fills("auto_mine")==[0,0,0])
	assert(AugmentCatalog.stat_offer_pool(p._mixed_offer_ctx()).is_empty())
	var pool := AugmentCatalog.chest_meta_pool(p._mixed_offer_ctx())
	assert("am_chain" in pool and "pp_precise_load" in pool)
	p._grant_offer_card("am_chain")
	p._grant_offer_card("pp_precise_load")
	assert(p.support_band_fills("auto_mine")==[1,0,0] and p.weapon_band_fills()==[1,0,0])
	assert("pstat:auto_mine:dmg" in AugmentCatalog.stat_offer_pool(p._mixed_offer_ctx()))
	assert(previews == 56 and seen.size() == 6)
	print("Acquisitions and all 56 previews for 6 classes PASS")
	quit(0)
