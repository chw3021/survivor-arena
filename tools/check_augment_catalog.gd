extends SceneTree

## 증강 카탈로그와 구 저장의 승급·재추첨을 검증한다. 저장 테스트는 regression.py의 격리 경로에서만 실행한다.

func _init() -> void:
	var ok := true
	var ids := WeaponCatalog.pickable_ids()
	assert(ids.size() == 8 and "machine_gun" not in ids and "assault_rifle" in ids)
	assert(AugmentCatalog.get_by_id("weapon:machine_gun").is_empty())
	assert(AugmentCatalog.icon_path("mg_gatling").contains("machine_gun"))
	var unlocked := AugmentCatalog._filter_augments("assault_rifle", "silver", {}, ["rise_1"])
	assert("mg_tracer" in unlocked and "mg_sun" not in unlocked)
	assert("mg_tracer" not in AugmentCatalog._filter_augments("assault_rifle", "silver", {}))
	for legacy in AugmentCatalog.LEGACY_TRAITS:
		assert(AugmentCatalog.get_by_id(legacy).is_empty())
		assert(AugmentCatalog.get_by_id(AugmentCatalog.LEGACY_TRAITS[legacy]).weapon == "assault_rifle")
	for card in AugmentCatalog.CHOICES:
		if card.kind == "augment":
			assert(card.weapon in ids)
			assert(card.id in AugmentCatalog._filter_augments(card.weapon, card.tier, {}, [card.get("unlock", "")]))
	for wid in WeaponCatalog.pickable_ids():
		for tier in ["silver", "gold", "prism"]:
			var n := 0
			for c in AugmentCatalog.CHOICES:
				if str(c.get("kind", "")) != "augment":
					continue
				if str(c.get("weapon", "")) != wid:
					continue
				if str(c.get("tier", "")) != tier:
					continue
				n += 1
				if tier == "gold" and str(c.get("mutex", "")) == "":
					push_error("gold missing mutex: %s" % str(c.get("id", "")))
					ok = false
			if n < 3:
				push_error("%s %s count=%d" % [wid, tier, n])
				ok = false
	# 티어당 1종 잠금: silver 1개 보유 시 다른 silver 신규 차단
	var sample_w := "pierce_pistol"
	var owned_lock := {"pp_precise_load": 1}
	var locked := AugmentCatalog._filter_augments(sample_w, "silver", owned_lock)
	if not locked.is_empty():
		push_error("tier lock leaked fresh silver: %s" % str(locked))
		ok = false
	var mixed := AugmentCatalog.roll_mixed_offer({
		"weapon_picked": false,
		"weapon_id": "pistol",
		"band": "silver",
		"trait_taken": false,
		"band_stat_ids": [],
		"augments": {},
		"passives": {},
		"slot_full": false,
	}, 3)
	if mixed.size() != 3:
		push_error("mixed offer size=%d" % mixed.size())
		ok = false
	for row in [["silver", 0.05, 0.10], ["gold", 0.10, 0.20], ["prism", 0.15, 0.35]]:
		if AugmentCatalog.stat_bonus_pct(row[0]) != row[1] or AugmentCatalog.trait_damage(row[0]) != row[2]:
			push_error("unexpected bonuses for " + row[0])
			ok = false
	if AugmentCatalog.shot_interval_cut(0.05 + 0.10 + 0.15) != 6:
		push_error("shot interval upgrades")
		ok = false
	if AugmentCatalog.band_star_count(0) != 1 or AugmentCatalog.band_star_count(3) != 4:
		push_error("star count")
		ok = false
	if AugmentCatalog.get_by_id("heal_pack").is_empty():
		push_error("heal_pack missing")
		ok = false
	var near := AugmentCatalog.sniper_pierce_curve(40.0)
	var far := AugmentCatalog.sniper_pierce_curve(600.0)
	var mid := AugmentCatalog.sniper_pierce_curve(280.0)
	if absf(near.x - 1.0) > 0.001 or absf(near.y - 0.45) > 0.001:
		push_error("pierce curve near %s" % str(near))
		ok = false
	if absf(far.x - 1.85) > 0.001 or far.y > 0.001:
		push_error("pierce curve far %s" % str(far))
		ok = false
	if mid.x <= near.x or mid.y >= near.y or mid.y <= far.y:
		push_error("pierce curve mid %s" % str(mid))
		ok = false
	if not ok:
		quit(1)
		return
	check_stat_pools()
	if OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		call_deferred("check_saved_promotion")
	else:
		print("check_augment_catalog: OK")
		quit(0)


func check_stat_pools() -> void:
	# 구 저장에 실버 3칸이 동일한 능력치로 남아 있어도 전 등급에서 매번 전체 후보를 쓴다.
	for tier in AugmentCatalog.BANDS:
		var ctx := {
			"weapons_picked_count": 2, "passive_slot_full": true,
			"weapon_tracks": [
				{"id":"sniper", "band":tier, "trait_taken":true, "band_stat_ids":["stat_damage"],
					"locked_stat_ids":["stat_damage", "stat_damage", "stat_damage"]},
				{"id":"shotgun", "band":tier, "trait_taken":true, "band_stat_ids":["stat_range", "stat_range"]}],
			"passives":{"auto_mine":1, "combat_drone":1},
			"passive_meta":{
				"auto_mine":{"completed":AugmentCatalog.BANDS.find(tier), "trait_taken":true,
					"stat_picks":["dmg"], "locked_stats":["dmg", "dmg", "dmg"]},
				"combat_drone":{"trait_taken":true, "locked_stats":["cd"]}},
		}
		var expected := AugmentCatalog.stat_offer_pool(ctx)
		assert(expected.size() == 5 + 6 + 3 + 2)
		assert("wstat:sniper:stat_ammo" not in expected and "pstat:combat_drone:cd" not in expected)
		assert("wstat:sniper:stat_damage" in expected and "pstat:auto_mine:area" in expected)
		expected.sort()
		for cards in [AugmentCatalog.roll_mixed_offer(ctx, 32), AugmentCatalog.roll_chest_offer(ctx, 32)]:
			cards.sort()
			assert(cards == expected)
		ctx.exclude_ammo = true
		assert("wstat:shotgun:stat_ammo" not in AugmentCatalog.stat_offer_pool(ctx))


func check_saved_promotion() -> void:
	# 슬롯을 모두 채워 레벨업과 상자에서 능력치만 나오는 상태를 만든다.
	var game = root.get_node("Game")
	var loadout = root.get_node("Loadout")
	loadout.options.autosave = false
	loadout.completed.assign(loadout.TRIALS.keys())
	check_stat_effects()
	loadout.completed.assign(["silent"])
	loadout.perk = "silent"
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	var p = current_scene.player
	assert(p.xp == 7 and p.can_reroll_offer())
	p.apply_passive("weapon:pierce_pistol")
	for id in ["pp_precise_load", "weapon:shotgun", "sg_explosive", "auto_mine", "am_chain", "combat_drone", "cd_twin", "bomb_support", "bs_dual", "sniper_support", "ss_mark"]:
		p._grant_offer_card(id)
	for i in 3:
		p._grant_offer_card("wstat:pierce_pistol:stat_damage")
		p._grant_offer_card("pstat:auto_mine:dmg")
	assert(p.weapon_meta_band_for("pierce_pistol") == "gold" and p.support_rank("auto_mine") == 2)
	p._grant_offer_card("pp_dual")
	p._grant_offer_card("am_cluster")
	p._grant_offer_card("wstat:pierce_pistol:stat_damage")
	p._grant_offer_card("pstat:auto_mine:dmg")
	p.weapon_bags.pierce_pistol.locked_stat_ids = ["stat_damage", "stat_damage", "stat_damage"]
	p.passive_meta.auto_mine.locked_stats = ["dmg", "dmg", "dmg"]
	assert(game.book.suspend(current_scene))
	assert(game.book.prepare())
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	p = current_scene.player
	assert(p.xp == 7 and not p.can_reroll_offer())
	assert(not p.weapon_bags.pierce_pistol.has("locked_stat_ids"))
	assert(not p.passive_meta.auto_mine.has("locked_stats"))
	assert(p.weapon_band_fills_for("pierce_pistol") == [4, 2, 0])
	assert(p.support_band_fills("auto_mine") == [4, 2, 0])
	assert(is_equal_approx(p.weapon_stat_total_pct("pierce_pistol", "stat_damage"), 0.25))
	assert(is_equal_approx(p.support_stat_total_pct("auto_mine", "dmg"), 0.25))
	p.passive_choice_offered.disconnect(current_scene.hud._on_passive_choice_offered)
	seed(813)
	for kind in ["level", "chest"]:
		var seen := {}
		for i in 96:
			p._offer_kinds.append(kind)
			p._pending_passive_picks = 1
			assert(not game.book.suspend(current_scene))
			p._offer_passive_choice_if_needed()
			var chest_count := 0
			if kind == "chest":
				assert(not p.can_reroll_offer())
				chest_count = p.reveal_chest().size()
			assert(p.can_reroll_offer() and p.reroll_offer())
			p._offer_passive_choice_if_needed()
			assert(not p.can_reroll_offer() and not p.reroll_offer())
			if kind == "chest":
				assert(p.reveal_chest().size() == chest_count and p.reveal_chest() == p.peek_offer_options())
			for card in p.peek_offer_options():
				seen[card] = true
			p._close_offer()
		assert("wstat:pierce_pistol:stat_reload" in seen and "pstat:auto_mine:cd" in seen)
		assert("pstat:combat_drone:cd" not in seen)
	for i in 2:
		p._grant_offer_card("wstat:pierce_pistol:stat_reload")
		p._grant_offer_card("pstat:auto_mine:cd")
	assert(p.weapon_meta_band_for("pierce_pistol") == "prism" and p.support_rank("auto_mine") == 3)
	p._grant_offer_card("pp_style")
	p._grant_offer_card("am_nuke")
	for i in 3:
		p._grant_offer_card("wstat:pierce_pistol:stat_aspeed")
		p._grant_offer_card("pstat:auto_mine:area")
	assert(p.weapon_band_fills_for("pierce_pistol") == [4, 4, 4])
	assert(p.support_band_fills("auto_mine") == [4, 4, 4])
	assert(is_equal_approx(p.weapon_stat_total_pct("pierce_pistol", "stat_aspeed"), 0.45))
	assert(is_equal_approx(p.support_stat_total_pct("auto_mine", "area"), 0.45))
	for card in AugmentCatalog.stat_offer_pool(p._mixed_offer_ctx()):
		assert(not card.contains("pierce_pistol") and not card.contains("auto_mine"))
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	print("check_augment_catalog: OK including saved promotion, level and chest rerolls")
	quit(0)

func check_stat_effects() -> void:
	var unit = load("res://scenes/player.tscn")
	var total := 0
	for wid in WeaponCatalog.pickable_ids():
		for stat in AugmentCatalog.weapon_stat_pool(wid):
			var p = unit.instantiate()
			root.add_child(p)
			p._equip_run_weapon(wid)
			p.meta_band_trait_taken = true
			var before: Dictionary = p.sheet()
			p._grant_offer_card("wstat:"+wid+":"+stat)
			var after: Dictionary = p.sheet()
			match stat:
				"stat_damage": assert(after["피해"] > before["피해"])
				"stat_aspeed": assert(after["발사 간격"] < before["발사 간격"])
				"stat_ammo": assert(after["장탄"] == before["장탄"]+5)
				"stat_reload": assert(after["재장전"] < before["재장전"])
				"stat_range": assert(after["사거리"] > before["사거리"])
				"stat_crit_dmg":
					var w: Dictionary = p._current_weapon()
					p._on_attack_fired(w)
					assert(is_equal_approx(w.crit_bonus,0.05))
			p.free()
			total += 1
	assert(total == 47)
	for support in PassiveCatalog.PASSIVES:
		var sid: String = support.id
		for stat in AugmentCatalog.support_stat_keys(sid):
			var p = unit.instantiate()
			root.add_child(p)
			p._grant_offer_card(sid)
			p._ensure_support_meta(sid).trait_taken = true
			var interval: int = p.shot_interval_state(sid).every
			var power: float = p.support_power(sid)
			p._grant_offer_card("pstat:"+sid+":"+stat)
			match stat:
				"dmg": assert(p.support_power(sid) > power)
				"area": assert(p.support_area_scale(sid) > 1.0)
				"cd":
					if AugmentCatalog.support_uses_shot_interval(sid):
						assert(p.shot_interval_state(sid).every < interval)
					else:
						assert(p.support_cd_scale(sid) < 1.0)
			p.free()
			total += 1
	assert(total == 76)
	var p = unit.instantiate()
	root.add_child(p)
	var before: Dictionary = p.sheet()
	var speed: float = p.move_speed
	var hp: float = p.max_hp
	p.hp -= 25
	for id in AugmentCatalog.BLESSINGS:
		p._grant_offer_card(id)
	var after: Dictionary = p.sheet()
	assert(after["피해"] > before["피해"] and after["재장전"] < before["재장전"] and after["사거리"] > before["사거리"])
	assert(p.move_speed > speed and is_equal_approx(p.max_hp,hp+15) and is_equal_approx(p.hp,hp-10))
	p.free()
	print("Stat effects OK: 47 weapon, 29 support, 5 blessings")
