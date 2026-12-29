extends RefCounted

## 자세와 카드에 따른 발사 직전 값. 미리보기와 실제 사격이 같은 결과를 사용한다.
static func make(wid: String, a: Dictionary, moving: bool, p, common: Dictionary) -> Dictionary:
	var w := WeaponCatalog.get_by_id(wid).duplicate()
	var power := 1.0 + 0.08 * int(common.power) + 0.12 * int(p.blessings.get("sun_flare",0))
	var reach := 1.0 + 0.06 * int(common.reach) + 0.12 * int(p.blessings.get("sun_scope",0))
	match wid:
		"assault_rifle":
			p.lab.rifle.configure(w,a,moving)
		"sniper":
			p.lab.sniper.configure(w,a,moving)
		"taser":
			p.lab.laser.configure(w,a,moving)
		"emp_launcher":
			preload("res://scripts/arsenal/rockets.gd").configure(w,a,moving)
		"pierce_pistol":
			if moving:
				w.cooldown = 0.24
				w.damage *= 0.85
			if a.has("lab:pp_dual"):
				w.cooldown *= 0.7
				w.damage *= 0.84
				w.ammo = 18
			elif a.has("lab:pp_magnum"):
				w.cooldown *= 1.3
				w.damage *= 1.65
				w.ammo = 6
			elif moving and a.has("lab:pp_golden"):
				w.damage *= 1.10
			elif a.has("lab:pp_revolver"):
				w.cooldown *= 0.65
				w.damage *= 0.73
				w.ammo = 6
				if Loadout.trial != "last":
					w.reload = 0.20
			if a.has("lab:pp_sun"):
				w.pierce += 2
				w.ammo -= 2
		"shotgun":
			w.damage *= 0.88
			if moving:
				w.pellets = 4
				w.damage *= 0.9
				w.cooldown = 0.60
				if not a.has("lab:sg_auto") and not a.has("lab:sg_riot"):
					w.spread *= 1.2
			if a.has("lab:sg_double"):
				w.pellets = 2
				# 두 발만 발사하므로 최대 사거리에서도 조준선 중앙에 공백을 남기지 않는다.
				w.spread *= 0.20
				w.damage *= 1.70 if moving else 2.20
				w.cooldown *= 0.65
				w.ammo = 2
				w.reload *= 0.7
			elif a.has("lab:sg_slug"):
				w.damage *= w.pellets * 0.95
				w.pellets = 1
				w.pierce = 2
				w.spread = 0.0
				w.range *= 1.35
			elif a.has("lab:sg_auto"):
				w.ammo = 12
				w.cooldown *= 0.6
				w.damage *= 0.70
				w.spread *= 1.08
				if p.lab.shotgun_streak >= 2 and p.lab.now - p.lab.last_shot.get(wid,-5.0) <= 0.55:
					w.spread *= 1.1
			elif a.has("lab:sg_riot"):
				w.pellets += 4
				w.damage *= 0.65
				w.spread *= 1.12
				w.range *= 0.75
			w.close_range = 115.0 if a.has("lab:sg_sun") else 90.0
			if a.has("lab:sg_sun"):
				w.spread *= 0.6
				if a.has("lab:sg_slug"):
					w.bullet_radius = 9.8
		"flamethrower":
			if moving:
				w.damage *= 0.85
				w.range = 105.0
				w.cooldown = 0.10
				w.spread *= 1.25
			if a.has("lab:ft_jet"):
				w.spread *= 0.45
				w.range *= 1.5
				w.damage *= 1.25
			elif a.has("lab:ft_embers"):
				w.damage *= 0.98
			elif a.has("lab:ft_super") and p.ammo_left >= 2:
				w.damage *= 1.45
		"grenade_launcher":
			if moving:
				w.cooldown = 0.72
				w.damage *= 0.8
				w.aoe = 66.0
			if a.has("lab:gl_impact"):
				w.speed *= 1.55
				w.aoe *= 0.85
			elif a.has("lab:gl_cluster_small"):
				w.ammo = 14
				w.cooldown *= 0.62
				w.damage *= 0.68
				if (p._trait_shots + 1) % 3 != 0:
					w.aoe *= 0.75
			elif a.has("lab:gl_gravity"):
				w.damage *= 0.90
			if a.has("lab:gl_sun"):
				w.aoe *= 1.25
				if Loadout.trial == "last":
					w.cooldown *= 1.15
				else:
					w.ammo -= 1
			w.center_ratio = 0.45 if a.has("lab:gl_gravity") else 0.35
	w.damage *= power * (1.1 if Loadout.bonus("last") else 1.0)
	w.range *= reach
	if w.has("aoe"):
		w.aoe *= reach
	var haste := 1.0 + 0.06 * int(common.speed)
	if not a.has("lab:ar_ak"):
		w.cooldown /= haste
	if w.has("aim_time"):
		w.aim_time /= haste
	if Loadout.trial == "last":
		w.ammo = 1
		w.damage *= 5.0
	return w
