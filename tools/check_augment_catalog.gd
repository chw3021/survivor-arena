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
	for id in locked:
		if str(id) != "pp_precise_load":
			push_error("tier lock leaked fresh silver: %s" % id)
			ok = false
	var weapons := AugmentCatalog.roll_weapon_picks(3)
	if weapons.size() != 3:
		push_error("weapon picks size=%d" % weapons.size())
		ok = false
	if AugmentCatalog.get_by_id("heal_pack").is_empty():
		push_error("heal_pack missing")
		ok = false
	print("check_augment_catalog: ", "OK" if ok else "FAIL")
	quit(0 if ok else 1)
