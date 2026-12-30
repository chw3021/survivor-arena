extends SceneTree

var game
var loadout


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		push_error("Use isolated APPDATA under .godot/ui-preview")
		quit(2)
		return
	create_timer(100.0,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("test")


func screen(id):
	await process_frame
	await process_frame
	if DisplayServer.get_name() != "headless":
		for i in 11:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/release-"+id+".png")
	print("PASS ",id)


func choose():
	var stable := 0
	for i in 90:
		await process_frame
		if current_scene.hud.passive_select.visible:
			current_scene.hud._select_card(0)
			stable = 0
		elif game.running and not game.screen_lock and not current_scene.player._pending_passive_picks:
			stable += 1
			if stable >= 4:
				return
		else:
			stable = 0
	assert(false,"Weapon and upgrade choices did not finish")


func test():
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	loadout.completed.clear()
	loadout.options.guide = true
	loadout.options.language = "ko"
	TranslationServer.set_locale("ko")
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	var desk = current_scene.desk
	var font = load("res://fonts/NotoSansKR-Regular.ttf")
	for words in JSON.parse_string(FileAccess.get_file_as_string("res://data/messages.json")).values():
		for i in words[1].length():
			assert(font.has_char(words[1].unicode_at(i)),words[1])
	assert(desk.tr("설정")=="설정")
	await screen("title")
	current_scene._open_codex()
	var guide = current_scene._codex_overlay.find_child("MonsterGuide", true, false)
	var battle = load("res://scripts/sun_battle.gd")
	assert(guide.data.units.size() == 14 and guide.data.bosses.size() == battle.NAMES.size())
	assert(guide.data.abyss.size() == 10)
	for tab in guide.TABS.size():
		guide._open_tab(tab)
		if tab in [0, 1]:
			for index in guide.index_list.get_child_count():
				guide._show_entry(tab, index)
				if tab == 1:
					for move in battle.MOVES[index]:
						assert(not guide.data.moves[move].text.is_empty())
				assert(guide.details.get_child_count() > 0)
		assert(guide.details.get_child_count() > 0)
	current_scene._codex_overlay.hide()
	for id in ["modes","settings","credits","guide","compare","transfer","scores"]:
		desk.call(id)
		await screen(id)
	assert(desk.import_progress("{}") == "잘못된 저장 코드")
	assert(desk.import_progress(JSON.stringify({"format":"arena-1","best":{"shotgun":345},"completed":["rise_1","bad"],"records":{}}))=="가져오기 완료")
	assert(loadout.completed.size()==1)
	loadout.completed.clear()
	for lang in ["en","ja"]:
		TranslationServer.set_locale(lang)
		assert(desk.tr("설정") != "설정")
		desk.settings()
		await screen(lang)
	TranslationServer.set_locale("ko")
	desk.launch("rush")
	await scene_changed
	await choose()
	game.elapsed = 3
	await process_frame
	await process_frame
	var audio = root.get_node("Sfx")
	var tracks := ["rite_of_red_sand_1","rite_of_red_sand_2","rite_of_red_sand_1","rite_of_red_sand_2","rite_of_red_sand_1","apostle_of_the_sun"]
	for i in 6:
		var fight = current_scene.field.battle
		assert(fight.index==i and is_instance_valid(fight.boss))
		assert(audio._pending_bgm == tracks[i])
		assert(audio._streams[tracks[i]].loop and audio._streams[tracks[i]].get_length() > 60.0)
		if DisplayServer.get_name() != "headless":
			assert(audio._bgm.stream == audio._streams[tracks[i]] and audio._bgm.playing)
		fight.boss.take_damage(100000)
		await choose_if_needed()
		if i<5:
			fight._process(2.6)
	assert(game.cleared and game.round_no==6 and loadout.completed.is_empty())
	current_scene.hud._go_menu()
	await scene_changed
	current_scene.desk.favorite(game.book.history[0])
	var export_text = JSON.stringify({"format":"arena-1","best":game.book.best,"completed":[],"records":game.book.records,"history":game.book.history,"favorites":game.book.favorites})
	game.book.favorites.clear()
	assert(current_scene.desk.import_progress(export_text)=="가져오기 완료")
	assert(not game.book.favorites.is_empty())
	await screen("favorite")
	current_scene.desk.launch("endless")
	await scene_changed
	await choose()
	game.elapsed = 1801
	await process_frame
	await process_frame
	await choose()
	var field = current_scene.field
	field.battle.boss.take_damage(1000000)
	await choose_if_needed()
	field.battle._process(3.0)
	assert(not game.cleared and not game.boss_phase and game.round_no==1)
	game.elapsed = game.next_final + 1
	await process_frame
	await process_frame
	await choose()
	assert(game.boss_phase and field.battle.index==5)
	assert(audio._pending_bgm == "apostle_of_the_sun")
	assert(game.book.suspend(current_scene))
	var path = game.book.SLOT
	var manual = FileAccess.get_file_as_bytes(path)
	var slot = game.book.read_data(path)
	assert(not slot.is_empty())
	slot.stats.erase("timeline")
	assert(game.book.valid_slot(slot))
	var check_path := "user://interrupted-test.dat"
	game.book.discard(check_path)
	var temp := FileAccess.open(check_path+".tmp",FileAccess.WRITE)
	temp.store_var(slot)
	temp.close()
	assert(game.book.read_data(check_path)==slot and game.book.recovered.get(check_path)==".tmp")
	game.book.discard(check_path)
	assert(game.book.read_data(check_path).is_empty())
	slot.field.cooldowns = ["invalid"]
	assert(not game.book.valid_slot(slot))
	current_scene.hud._go_menu()
	await scene_changed
	current_scene.desk.launch("seed","TEST-001")
	await scene_changed
	await choose()
	current_scene.auto_clock = 61
	await process_frame
	await process_frame
	assert(game.book.auto_owned and manual == FileAccess.get_file_as_bytes(path))
	assert(game.book.suspend(current_scene,true))
	var file := FileAccess.open(game.book.AUTO,FileAccess.WRITE)
	file.store_var({"version":1})
	file.close()
	current_scene.hud._go_menu()
	await scene_changed
	current_scene.desk.resume()
	await screen("slots")
	current_scene._resume(true)
	await scene_changed
	assert(game.series=="seed" and game.code=="TEST-001" and game.book.auto_owned)
	game.book.hurt("old",5)
	game.elapsed += 11
	game.book.hurt("recent",8)
	assert(game.book.recent_hits().size()==1)
	current_scene.player.take_damage(90000,true)
	await process_frame
	assert(not FileAccess.file_exists(game.book.AUTO) and manual == FileAccess.get_file_as_bytes(path))
	current_scene.hud._go_menu()
	await scene_changed
	current_scene._resume()
	await scene_changed
	assert(game.series=="endless" and game.round_no==1 and game.boss_phase)
	current_scene.hud._go_menu()
	await scene_changed
	current_scene.desk.launch("daily")
	await scene_changed
	await choose()
	game.elapsed = 301
	await process_frame
	await process_frame
	await choose()
	current_scene.field.battle.boss.take_damage(1000000)
	assert(game.cleared and loadout.completed.is_empty())
	current_scene.hud._go_menu()
	await scene_changed
	current_scene._start_run()
	await scene_changed
	await choose()
	await screen("hud")
	current_scene.hud._toggle_pause_modal()
	await screen("pause")
	current_scene.hud._weapon_sheet()
	await screen("stats")
	current_scene.hud._record_layer.hide()
	current_scene.hud._toggle_pause_modal()
	var p = current_scene.player
	p.god_mode = true
	if p.weapon_id != "shotgun":
		p._grant_offer_card("weapon:shotgun")
		await choose()
		p.lab.select_slot(p.weapon_slots.find("shotgun"))
	assert(p.weapon_id == "shotgun")
	var before = p.sheet()
	var preview = p.lab.profile("shotgun",{"lab:shotgun:swing":true},false)
	assert(preview.spread > p.lab.profile("shotgun",{},false).spread)
	assert(before == p.sheet())
	var pack = load("res://scenes/xp_gem.tscn")
	for i in 2:
		var item = game.take_gem(pack)
		item.position = Vector2(700,320)
		current_scene.entities.add_child(item)
		item.setup_loot(p,"xp",2,1)
	current_scene._merge_gems()
	var stacked = false
	for gem in get_nodes_in_group("xp_gems"):
		if gem.stack == 2:
			stacked = true
	assert(stacked)
	# 무작위 실버에 모아치기가 있더라도 이 검사는 즉발 강타와 회복을 측정한다.
	p.lab.growth.install("lab:shotgun:swing")
	assert(p.augments.has("lab:shotgun:swing"))
	var count = p.attack_count
	p._attack(Vector2.RIGHT)
	assert(p.attack_count == count + 1 and p.lab.energy("shotgun") < 100)
	for i in 140:
		await physics_frame
	assert(p.lab.energy("shotgun") == 100)
	p._attack(Vector2.UP)
	assert(p.attack_count == count + 2)
	for i in 10:
		await physics_frame
	for i in 150:
		current_scene.spawner._spawn_one()
	var unit = current_scene.spawner._spawn_formed(p.position+Vector2(45,0),"walker")
	unit._spawn_pickup(current_scene.entities,"xp",1)
	await process_frame
	for gem in get_nodes_in_group("xp_gems"):
		gem._collect()
	await process_frame
	await process_frame
	assert(game.gems.size()>0)
	unit._spawn_pickup(current_scene.entities,"xp",1)
	await process_frame
	print("STRESS nodes ", get_node_count(), " memory ",Performance.get_monitor(Performance.MEMORY_STATIC))
	current_scene.hud._go_menu()
	await scene_changed
	await process_frame
	root.get_node("Sfx").shutdown()
	for frame in 18:
		await process_frame
	print("RELEASE CHECKS PASSED")
	quit(0)


func choose_if_needed():
	await process_frame
	await process_frame
	if current_scene.hud.passive_select.visible:
		await choose()
