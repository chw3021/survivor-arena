extends SceneTree
## 웹 가이드가 게임의 장비 선택 화면 및 직업 도감과 같은 데이터를 사용한다.


func _initialize() -> void:
	call_deferred("_export_guide")


func _export_guide() -> void:
	var lab = load("res://scripts/arsenal/catalog.gd")
	var selector = load("res://scripts/arsenal/selector.gd")
	var synergy = load("res://scripts/synergy_catalog.gd")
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
		weapons[wid] = {"name":lab.cards["lab:choose_"+wid].name, "innate":lab.INNATE[wid],
			"rest":lab.STANCE[wid][0], "move":lab.STANCE[wid][1],
			"defaults":selector.DEFAULTS[wid], "cards":ids}
	var supports := []
	for item in PassiveCatalog.PASSIVES:
		var bands := {}
		for tier in lab.BANDS:
			var choices := []
			for id in AugmentCatalog._filter_passive_augments_for(item.id,tier,{}):
				var card := AugmentCatalog.get_by_id(id)
				choices.append({"name":card.name,"desc":card.desc})
			bands[tier] = choices
		supports.append({"id":item.id,"kind":"support","name":item.name,"bands":bands,
			"icon":"icons/augments/"+str(item.id)+".png"})
	var classes := {}
	for id in synergy.data.combos:
		var effects := []
		for grade in synergy.TIERS.size():
			effects.append(synergy.description(id, grade))
		classes[id] = effects
	var output := FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE)
	output.store_string(JSON.stringify({"weapons":weapons, "cards":cards, "classes":classes,
		"tiers":synergy.TIERS,"supports":supports,"common":lab.COMMON}, "", false))
	output.close()
	print("GUIDE EXPORTED ", weapons.size(), " weapons, ", cards.size(), " cards, ", classes.size(), " classes")
	quit()
