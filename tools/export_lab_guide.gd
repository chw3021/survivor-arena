extends SceneTree
## 웹 가이드가 게임의 장비 선택 화면과 속성 반응 도감을 그대로 읽는다.
const Pace := preload("res://scripts/battle_pace.gd")


func _initialize() -> void:
	call_deferred("_export_guide")


func _export_guide() -> void:
	var lab = load("res://scripts/arsenal/catalog.gd")
	var synergy = load("res://scripts/synergy_guide.gd")
	var trials: Dictionary = root.get_node("Loadout").TRIALS
	var weapons := {}
	var cards := {}
	for wid in lab.WEAPONS:
		var ids := []
		for id in lab.cards:
			var card: Dictionary = lab.cards[id]
			if card.kind != "augment" or card.weapon != wid:
				continue
			ids.append(id)
			var unlock: String = trials[card.unlock].title if card.has("unlock") else ""
			cards[id] = {"name":card.name, "tier":card.tier, "desc":card.desc, "unlock":unlock}
		var defaults := []
		for tier in lab.BANDS:
			defaults.append(lab.pool(wid,tier,"").front())
		weapons[wid] = {"name":WeaponCatalog.get_by_id(wid).name, "innate":lab.INNATE[wid],
			"element":lab.STANCE[wid][0], "reaction":lab.STANCE[wid][1],
			"defaults":defaults, "cards":ids}
	var supports := []
	for item in PassiveCatalog.PASSIVES:
		var support: Dictionary = item.duplicate()
		support.icon = "icons/elemental/" + str(item.id) + ".png"
		supports.append(support)
	var pace := {"SECONDS": Pace.SECONDS, "BASE_SPAWN": Pace.BASE_SPAWN,
		"ARRIVALS": Pace.ARRIVALS, "HEALTH": Pace.HEALTH, "MID_HP": Pace.MID_HP,
		"GUARDIAN_HP": Pace.GUARDIAN_HP, "FINAL_HP": Pace.FINAL_HP}
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"weapons":weapons, "cards":cards, "pairs":synergy.PAIRS,
		"pace":pace,"supports":supports,"common":lab.COMMON}, "", false))
	output.close()
	print("GUIDE EXPORTED ", weapons.size(), " weapons, ", cards.size(), " cards, ", supports.size(), " supports")
	quit()
