extends RefCounted

# 사격, 조준 미리보기, 일시정지 상세가 같은 값을 읽는다.
static func make(wid: String, traits: Dictionary, p) -> Dictionary:
	var w := WeaponCatalog.get_by_id(wid).duplicate()
	var g = p.lab.growth
	var mods := {}
	for id in traits:
		mods[str(id).get_slice(":",2)] = true
	w.mods = mods
	var reach: float = 1.0 + 0.10 * g.rank_of(wid,"reach") + 0.12 * int(p.blessings.get("sun_scope",0))
	if mods.has("long"):
		reach *= 1.22
	w.range *= reach
	w.aoe *= reach
	w.damage *= (1.0 + 0.12 * g.rank_of(wid,"power") + 0.12 * int(p.blessings.get("sun_flare",0))) * (1.1 if Loadout.bonus("last") else 1.0)
	w.cooldown /= 1.0 + 0.1 * g.rank_of(wid,"speed")
	w.delay = 0.55 * (0.90 if Loadout.bonus("rise_8") else 1.0)
	w.recovery = 37.0 * (1.0 + 0.18*g.rank_of(wid,"reload") + 0.1*int(p.blessings.get("sun_reload",0)))
	if mods.has("quick"):
		w.cooldown *= 0.8
		w.damage *= 0.90
	if mods.has("surge"):
		w.delay *= 0.5
		w.recovery *= 1.65
	if mods.has("reserve"):
		w.cost *= 0.75
	if mods.has("heavy"):
		w.damage *= 1.35
		w.cost *= 1.15
	if mods.has("bore"):
		w.pierce += 3
	if mods.has("needle"):
		w.pierce += 2
	if mods.has("swing") or mods.has("wide"):
		w.spread *= 1.45
	if Loadout.trial == "last":
		w.cost = 100.0
		w.damage *= 5.0
		w.recovery *= 2.0
	return w
