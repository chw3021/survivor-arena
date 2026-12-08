extends SceneTree

## 증강 카탈로그 무결성 체크. godot --headless -s res://tools/check_augment_catalog.gd

func _init() -> void:
	var ok := true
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
	if AugmentCatalog.stat_bonus_pct("silver") != 0.04:
		push_error("silver bonus")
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
	print("check_augment_catalog: ", "OK" if ok else "FAIL")
	quit(0 if ok else 1)
