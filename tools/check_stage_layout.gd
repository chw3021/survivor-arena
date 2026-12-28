extends SceneTree

## 스테이지 축 / 보물 풀 / 경험치 곡선. godot --headless -s res://tools/check_stage_layout.gd

func _init() -> void:
	var ok := true
	ok = _check_rooms() and ok
	ok = _check_pacing() and ok
	ok = _check_chest() and ok
	ok = _check_xp() and ok
	ok = _check_mortar() and ok
	ok = _check_tiles() and ok
	if ok:
		print("stage layout ok")
		quit(0)
	else:
		push_error("stage layout failed")
		quit(1)


func _check_rooms() -> bool:
	var ok := true
	var room := WorldWrap.ROOM
	var sample := Vector2(room.x * 4.2, -room.y * 3.0)
	WorldWrap.configure("ew")
	var ew := WorldWrap.room_of(sample)
	if ew.y != 0 or ew.x != 4:
		push_error("ew room %s" % str(ew))
		ok = false
	var clamped := WorldWrap.clamp_closed(sample, ew, 10.0)
	if clamped.y < WorldWrap.room_rect(ew).position.y:
		push_error("ew clamp failed")
		ok = false
	WorldWrap.configure("ns")
	var ns := WorldWrap.room_of(sample)
	if ns.x != 0 or ns.y != -3:
		push_error("ns room %s" % str(ns))
		ok = false
	WorldWrap.configure("open")
	var opened := WorldWrap.room_of(sample)
	if opened.x != 4 or opened.y != -3:
		push_error("open room %s" % str(opened))
		ok = false
	WorldWrap.configure("grid")
	if WorldWrap.room_of(Vector2.ZERO) != Vector2i(1, 1):
		push_error("grid center %s" % str(WorldWrap.room_of(Vector2.ZERO)))
		ok = false
	var wrapped := WorldWrap.room_of(Vector2(room.x * 3.2, 0))
	if wrapped.x < 0 or wrapped.x > 2 or wrapped.y != 1:
		push_error("grid wrap %s" % str(wrapped))
		ok = false
	WorldWrap.configure("room")
	if not WorldWrap.is_boxed() or WorldWrap.is_grid():
		push_error("room boxed flag")
		ok = false
	if WorldWrap.room_of(Vector2.ZERO) != Vector2i.ZERO:
		push_error("room origin %s" % str(WorldWrap.room_of(Vector2.ZERO)))
		ok = false
	var box := WorldWrap.grid_bounds()
	if absf(box.size.x - room.x) > 1.0 or absf(box.size.y - room.y) > 1.0:
		push_error("room size %s" % str(box.size))
		ok = false
	if WorldWrap.room_of(Vector2(room.x * 2.2, -room.y * 1.4)) != Vector2i.ZERO:
		push_error("room wrap %s" % str(WorldWrap.room_of(Vector2(room.x * 2.2, -room.y * 1.4))))
		ok = false
	WorldWrap.configure("oval")
	for scale in [0.5, 0.7, 1.0, 1.6]:
		WorldWrap.apply_map_scale(scale)
		var size := WorldWrap.grid_bounds().size
		var old_size: Vector2 = WorldWrap.ROOM_BASE * 2.0 * scale
		if not is_equal_approx(size.x * size.y, 2.0 * old_size.x * old_size.y) or not is_equal_approx(size.aspect(), room.aspect()):
			push_error("oval area or ratio changed at scale %s" % scale)
			ok = false
		var radii := WorldWrap.ROOM - Vector2.ONE * WorldWrap.box_pad()
		for i in 32:
			var dir := Vector2.from_angle(i * TAU / 32.0)
			var edge := WorldWrap.clamp_box(dir * radii * 2.0, WorldWrap.box_pad())
			var inside := dir * radii * 0.5
			if not edge.is_equal_approx(dir * radii) or WorldWrap.clamp_box(inside, WorldWrap.box_pad()) != inside:
				push_error("oval clamp failed at %s" % edge)
				ok = false
	WorldWrap.apply_map_scale(WorldWrap.DEFAULT_MAP_SCALE)
	WorldWrap.configure("open")
	if WorldWrap.ROOM != room:
		push_error("oval scale leaked into open layout")
		ok = false
	return ok


func _check_pacing() -> bool:
	var ok := true
	if WorldWrap.archetype_at(10.0, 1.0, 0.5) != "walker":
		push_error("early archetype")
		ok = false
	if WorldWrap.archetype_at(200.0, 1.0, 0.9) != "bomber":
		push_error("ranged archetype")
		ok = false
	if WorldWrap.archetype_at(500.0, 1.0, 0.9) != "runner":
		push_error("charger archetype")
		ok = false
	if WorldWrap.archetype_at(800.0, 1.0, 0.95) != "puller":
		push_error("puller archetype")
		ok = false
	if WorldWrap.archetype_at(800.0, 0.3, 0.4) != "walker":
		push_error("calm archetype")
		ok = false
	if WorldWrap.pressure_at(0.0) >= 0.7 or WorldWrap.pressure_at(40.0) < 0.7:
		push_error("pressure windows")
		ok = false
	return ok


func _check_chest() -> bool:
	var ok := true
	var locked := ["sniper", "machine_gun"]
	var ctx := {"locked_weapons": locked}
	var cards := AugmentCatalog.roll_mixed_offer(ctx, 20)
	if cards.size() != WeaponCatalog.pickable_ids().size() - locked.size():
		push_error("wrong number of unlocked weapons")
		ok = false
	for card in cards + AugmentCatalog.chest_meta_pool(ctx):
		if AugmentCatalog.get_by_id(card).get("weapon_id", "") in locked:
			push_error("locked weapon offered")
			ok = false
	var meta_ctx := {
		"weapons_picked_count": 1,
		"owned_weapon_ids": ["pierce_pistol"],
		"weapon_tracks": [{
			"id": "pierce_pistol",
			"band": "silver",
			"trait_taken": false,
			"band_stat_ids": [],
			"augments": {},
		}],
		"passives": {},
		"passive_augments": {},
		"passive_meta": {},
		"passive_slot_full": true,
	}
	var metas := AugmentCatalog.roll_chest_offer(meta_ctx, 3)
	if metas.is_empty():
		push_error("chest meta empty")
		ok = false
	for id in metas:
		var kind := str(AugmentCatalog.get_by_id(id).get("kind", ""))
		if kind not in ["weapon", "augment"] or (kind=="augment" and AugmentCatalog.get_by_id(id).weapon!="pierce_pistol"):
			push_error("chest meta leaked %s %s" % [id, kind])
			ok = false
	var stat_ctx := {
		"weapons_picked_count": 2,
		"owned_weapon_ids": ["pierce_pistol", "sniper"],
		"weapon_tracks": [{
			"id": "pierce_pistol",
			"band": "silver",
			"trait_taken": true,
			"band_stat_ids": [],
			"augments": {"pp_precise_load": 1},
		}],
		"passives": {},
		"passive_augments": {},
		"passive_meta": {},
		"passive_slot_full": true,
	}
	if not AugmentCatalog.chest_meta_pool(stat_ctx).is_empty():
		push_error("stat ctx still has meta")
		ok = false
	var stats := AugmentCatalog.roll_chest_offer(stat_ctx, 3)
	if stats.is_empty():
		push_error("chest stat empty")
		ok = false
	for id2 in stats:
		if not str(id2).begins_with("wstat:"):
			push_error("chest stat leaked %s" % id2)
			ok = false
	return ok


func _check_tiles() -> bool:
	var mapper := BushTileMap.new()
	if not mapper.load_catalog():
		push_error("bush catalog missing")
		return false
	for size in [Vector2i(1,1), Vector2i(2,7), Vector2i(30,17)]:
		for seed_id in [0,1,7,41,307,9001]:
			var grid := mapper.generate_wrapped(size.x,size.y,seed_id,0.28)
			if grid.is_empty() or grid != mapper.generate_wrapped(size.x,size.y,seed_id,0.28):
				return false
			if mapper.verify(grid) or mapper._wrap_mismatches(grid) or mapper.verify(mapper.generate(size.x,size.y,seed_id,0.28)):
				push_error("disconnected bush edge %s seed %d" % [size,seed_id])
				return false
	print("bush seams OK")
	return true


func _check_xp() -> bool:
	var curve := WorldWrap
	if curve.xp_required(1) != 14 or curve.xp_required(1, true) != 14:
		push_error("both schedules must start at 14 XP")
		return false
	var prev := 0
	var prev_short := 0
	for lv in range(1, 61):
		var need := int(curve.xp_required(lv))
		var short := int(curve.xp_required(lv, true))
		if need <= prev or short <= prev_short or (lv > 1 and short <= need):
			push_error("XP progression at level %d: long %d, ten-minute %d" % [lv, need, short])
			return false
		# The 13-level transition must preserve an increasing cost and the opening pace.
		if lv >= 26 and short != roundi(need * 1.9):
			push_error("ten-minute XP cap at level %d" % lv)
			return false
		prev = need
		prev_short = short
	if curve.xp_required(2, true) != 25 or curve.xp_required(8, true) != 128 or curve.xp_required(13, true) != 291:
		push_error("ten-minute XP ramp changed")
		return false
	var old_20 := 8 + 20 * 4
	if int(curve.xp_required(20)) <= old_20 * 2:
		push_error("xp curve still flat at 20")
		return false
	if int(curve.xp_required(20)) - int(curve.xp_required(10)) <= int(curve.xp_required(10)) - int(curve.xp_required(1)):
		push_error("xp curve does not steepen")
		return false
	return true


func _check_mortar() -> bool:
	var ok := true
	if AugmentCatalog.mortar_shell_count(1) != 3:
		push_error("mortar start")
		ok = false
	if AugmentCatalog.mortar_shell_count(12) != 8:
		push_error("mortar end")
		ok = false
	var prev := 3
	for filled in range(1, 13):
		var n := AugmentCatalog.mortar_shell_count(filled)
		if n < prev or n > 8 or n < 3:
			push_error("mortar step %d -> %d" % [filled, n])
			ok = false
		prev = n
	return ok
