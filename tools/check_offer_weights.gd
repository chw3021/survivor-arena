extends SceneTree
## 실버 특성, 장비 단위 추첨과 지정 보상을 각각 검사한다.
const ROLLS := 3000


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(30.0,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("run")


func check_distribution(rotation: int, chest := false) -> void:
	# 능력치 종류가 각각 6, 5, 2개인 장비를 서로 다른 등급에 배치한다.
	var items := ["shotgun","sniper","combat_drone"]
	var bands := AugmentCatalog.BANDS
	var drone := (rotation+2)%3
	var ctx := {"weapons_picked_count":2,"passive_slot_full":true,
		"weapon_tracks":[{"id":"shotgun","band":bands[rotation],"trait_taken":true},
			{"id":"sniper","band":bands[(rotation+1)%3],"trait_taken":true}],
		"passives":{"combat_drone":1},"passive_meta":{"combat_drone":{"completed":drone,"trait_taken":true}}}
	var first := [0,0,0]
	var seen := [0,0,0]
	var repeated_silver := 0
	for i in ROLLS:
		var cards := AugmentCatalog.roll_chest_offer(ctx) if chest else AugmentCatalog.roll_mixed_offer(ctx)
		assert(cards.size()==3)
		var owners := []
		for card in cards:
			assert(cards.count(card)==1)
			var owner := items.find(card.get_slice(":",1))
			assert(owner>=0)
			var tier := (owner+rotation)%3
			if owners.is_empty(): first[tier] += 1
			if tier not in owners:
				seen[tier] += 1
				owners.append(tier)
		if cards[0].get_slice(":",1) == items[(3-rotation)%3] and cards[0].get_slice(":",1)==cards[1].get_slice(":",1):
			repeated_silver += 1
	assert(absf(float(repeated_silver)/first[0] - 0.5/1.55)<0.05)
	for tier in 3:
		var actual := float(first[tier])/ROLLS
		var expected: float = [1.0,0.65,0.40][tier]/2.05
		assert(absf(actual-expected)<0.04,str(first))
	assert(seen[0]>seen[1] and seen[1]>seen[2],str(seen))
	print("Chest " if chest else "Level ",rotation," first ",first," appeared ",seen," out of ",ROLLS)


func check_offers() -> void:
	var first := AugmentCatalog.roll_mixed_offer({"locked_weapons":["shotgun"]})
	assert(first.size()==3 and "weapon:shotgun" not in first)
	for card in first: assert(card.begins_with("weapon:"))
	var ctx := {"weapons_picked_count":1,"owned_weapon_ids":["shotgun"],
		"weapon_tracks":[{"id":"shotgun","band":"silver","trait_taken":false}],
		"passives":{"combat_drone":1},"passive_meta":{"combat_drone":{"completed":0,"trait_taken":false}},
		"passive_slot_full":true}
	var opening := AugmentCatalog.roll_mixed_offer(ctx)
	assert(opening.size()==3 and opening[0].begins_with("weapon:") and "weapon:shotgun" not in opening)
	var a := AugmentCatalog.get_by_id(opening[1])
	var b := AugmentCatalog.get_by_id(opening[2])
	assert(a.tier=="silver" and b.tier=="silver" and a.kind!=b.kind)
	ctx.weapons_picked_count = 2
	ctx.weapon_tracks[0].band = "prism"
	ctx.passive_meta.combat_drone.completed = 1
	var golden := 0
	for i in 600:
		var card := AugmentCatalog.get_by_id(AugmentCatalog.roll_mixed_offer(ctx,1)[0])
		assert(card.tier in ["prism","gold"])
		if card.tier=="gold": golden += 1
	assert(golden>320 and golden<430,str(golden))
	ctx.passive_meta.combat_drone.trait_taken = true
	for card in AugmentCatalog.roll_chest_offer(ctx):
		assert(AugmentCatalog.get_by_id(card).tier=="prism")
	var fallback := AugmentCatalog.roll_chest_offer(ctx,3,func(id):return id.begins_with("pstat:"))
	assert(fallback.size()==2 and fallback[0]!=fallback[1])
	ctx.passive_meta.combat_drone.completed = 3
	var only := AugmentCatalog.roll_mixed_offer(ctx)
	assert(only.size()==3)
	for card in only:
		assert(AugmentCatalog.get_by_id(card).weapon=="shotgun")
	ctx.weapon_tracks[0].trait_taken = true
	ctx.exclude_ammo = true
	var remaining := AugmentCatalog.roll_mixed_offer(ctx,30)
	assert(remaining.size()==5 and "wstat:shotgun:stat_ammo" not in remaining)
	ctx.weapon_tracks[0].band_stat_ids = ["stat_damage","stat_damage","stat_damage"]
	assert(AugmentCatalog.roll_mixed_offer(ctx).is_empty())


func check_new_supports() -> void:
	var ctx := {"weapons_picked_count":1,"owned_weapon_ids":["shotgun"],
		"weapon_tracks":[{"id":"shotgun","band":"silver","trait_taken":false}]}
	for slots in [1,2]:
		var acquired := 0
		for i in 1200:
			var cards := AugmentCatalog.roll_mixed_offer(ctx)
			if slots==1:
				assert(cards[0].begins_with("weapon:") and AugmentCatalog.get_by_id(cards[1]).weapon=="shotgun")
			for id in cards:
				if AugmentCatalog.get_by_id(id).kind=="support":
					assert(not ctx.get("passives",{}).has(id))
					acquired += 1
					break
		assert(acquired>450 and acquired<730,str(acquired))
		print("New support in 3 cards ",slots," weapon(s) ",acquired," out of 1200")
		ctx.weapons_picked_count = 2
		ctx.weapon_tracks[0].trait_taken = true
		ctx.weapon_tracks.append({"id":"sniper","band":"silver","trait_taken":true})
		ctx.passives = {"auto_mine":1,"bomb_support":1,"combat_drone":1}
		ctx.passive_meta = {}
		for sid in ctx.passives:
			ctx.passive_meta[sid] = {"completed":0,"trait_taken":true}


func run() -> void:
	seed(45672)
	for i in 3: check_distribution(i)
	check_distribution(0, true)
	check_offers()
	check_new_supports()
	print("Equipment weights, first traits, chest priority and exhausted pools PASS")
	quit(0)
