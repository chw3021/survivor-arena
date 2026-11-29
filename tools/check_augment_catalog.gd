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
	var weapons := AugmentCatalog.roll_weapon_picks(3)
	if weapons.size() != 3:
		push_error("weapon picks size=%d" % weapons.size())
		ok = false
	print("check_augment_catalog: ", "OK" if ok else "FAIL")
	quit(0 if ok else 1)
