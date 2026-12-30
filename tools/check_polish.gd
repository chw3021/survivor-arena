extends SceneTree

var game
var loadout
var failures := 0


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
		for i in (65 if id in ["loss","win"] else 19):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("res://.godot/style-"+id+".png")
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


func terrain():
	if DisplayServer.get_name()=="headless":
		return
	var ground = preload("res://scripts/bush_ground.gd").new()
	root.add_child(ground)
	var variants = ground._map.VARIANTS
	ground._grid_w = 4
	ground._grid_h = 4
	for y in 4:
		ground._grid.append(variants.slice(4*y,4*y+4))
		for x in 4:
			ground._spawn_sprite(Vector2i(x,y))
	await screen("terrain")
	var image := root.get_texture().get_image()
	var scale := image.get_width()/1280.0
	var clear := image.get_pixel(0,0)
	var bush := image.get_pixel(int(450*scale),int(450*scale))
	assert(clear!=bush)
	for i in 16:
		var base := Vector2i(i%4,i/4)*128
		var tile = ground._map.tiles[variants[i]]
		var bad := 0
		for n in 128:
			var pixels := [Vector2i(n,0),Vector2i(127,n),Vector2i(n,127),Vector2i(0,n)]
			for side in 4:
				var pt := Vector2i((Vector2(base+pixels[side])+Vector2(0.5,0.5))*scale)
				var actual := image.get_pixelv(pt)
				var expected := bush if tile[["N","E","S","W"][side]][n/16] else clear
				if actual != expected:
					bad += 1
		if bad:
			push_error("%s mismatches %d" % [variants[i],bad])
			failures += bad
	print("tile edge mismatch pixels ",failures," / 8192")
	ground.queue_free()
	await process_frame


func button(parent, caption):
	for btn in parent.find_children("*","Button",true,false):
		if btn.text==caption and btn.is_visible_in_tree():
			return btn
	push_error("Missing button "+caption)


func check_assets():
	# 캐릭터 시트는 자동 로드된 Loadout의 스킨과 모션 설정을 참조한다.
	var bank = load("res://scripts/sprite_bank.gd")
	var config = bank.config
	bank.config = {"actors":{"sample":{"file":"res://assets/icons/held/shotgun.png","cell":[8,8],"clips":{"idle":[0,2,8],"walk":[1,3,10]}}},"weapons":{}}
	var sheet = bank.frames("sample")
	assert(sheet!=null and sheet.get_frame_count("walk")==3 and sheet.get_animation_loop("idle"))
	assert(sheet.get_frame_texture("walk",2).region==Rect2(16,8,8,8))
	bank.config = config
	bank.cache.erase("sample")
	print("PASS sprite frames")


func check_range():
	loadout.completed.clear()
	var locked = loadout.locked_weapons()
	var records = game.book.history.duplicate(true)
	assert("taser" in locked and "sniper" in locked)
	current_scene._open_selection("armory")
	current_scene._selection.find_child("taser",true,false).pressed.emit()
	var trial = current_scene._selection.find_child("PracticeWeapon",true,false)
	assert(trial.text == "사격장에서 체험" and not trial.disabled)
	await screen("trial")
	trial.pressed.emit()
	await scene_changed
	assert(current_scene.player.weapon_id == "taser")
	assert(not game.book.suspend(current_scene))
	current_scene.field.choose_weapon()
	await screen("range-weapons")
	var panel = current_scene.field.panel
	for id in WeaponCatalog.pickable_ids():
		var btn = panel.find_child(id,true,false)
		assert(btn and not btn.disabled and btn.text.ends_with("체험") == (id in locked))
	panel.find_child("sniper",true,false).pressed.emit()
	await scene_changed
	assert(current_scene.player.weapon_id == "sniper")
	assert(loadout.lab_config.weapons==["sniper"] and current_scene.player.lab)
	assert(current_scene.player.equipped_weapon_ids()==["sniper"])
	current_scene.hud._go_menu()
	await scene_changed
	assert(loadout.practice.is_empty() and loadout.locked_weapons() == locked)
	current_scene._tree_page("emp_launcher")
	current_scene._selection.find_child("PracticeWeapon",true,false).pressed.emit()
	await scene_changed
	assert(current_scene.player.weapon_id == "emp_launcher")
	var numbers = root.get_node("DmgNumbers")
	loadout.numbers = 2
	numbers.spawn(Vector2(-125,0),123,Color.WHITE,true)
	numbers.spawn(Vector2(125,0),45,Color.WHITE,false)
	await screen("damage")
	assert(numbers._pool[0].text == "123" and numbers._pool[0].critical)
	assert(numbers._pool[1].text == "45" and not numbers._pool[1].critical)
	for i in 36:
		await process_frame
	numbers.spawn(Vector2.ZERO,7)
	await process_frame
	await process_frame
	assert(numbers._pool[0].text == "7" and not numbers._pool[0].critical)
	current_scene.hud._go_menu()
	await scene_changed
	assert(game.book.history == records and loadout.locked_weapons() == locked)
	assert(loadout.practice.is_empty())


func check_element_assets(audio):
	var cues := ["prism","ignite","shatter","shock","blast"]
	for wid in WeaponCatalog.pickable_ids():
		var w = WeaponCatalog.get_by_id(wid)
		assert(w.element_id not in cues and WeaponCatalog.shot_sfx(w) == "element_" + w.element_id)
		cues.append(w.element_id)
		check_sprite(wid,32)
	for sid in ["oil_tank","water_drone","frost_moon","spore_pack","rod","mine_drone","shield","ember"]:
		check_sprite(sid,20)
	assert(cues.size() == 13)
	for id in cues:
		var key = "element_" + id
		assert(audio.ELEMENTAL.has(id))
		var clip = audio._streams[key]
		assert(clip.loop_mode == AudioStreamWAV.LOOP_DISABLED and clip.get_length() > 0.10)
		assert(clip.get_length() < (0.25 if id in ["laser","frost"] else 0.75))
		assert(audio._channel(key) == ("blasts" if id == "blast" else "shots"))
	for channel in audio.CHANNELS:
		var key = audio.CHANNELS[channel][1]
		assert(audio._streams.has(key) and audio._channel(key) == channel)
	print("PASS elemental sprites, weapon audio, reactions and mixer routing")


func check_sprite(id, width):
	var tex = load("res://assets/icons/elemental/%s.png" % id)
	assert(tex is Texture2D and tex.get_size() == Vector2(width,20))
	var img = tex.get_image()
	assert(not img.has_mipmaps() and img.get_pixel(0,0).a == 0 and img.get_used_rect().size.y >= 15)


func test():
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	loadout.options.guide = false
	TranslationServer.set_locale("ko")
	check_assets()
	await terrain()
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	var audio = root.get_node("Sfx")
	check_element_assets(audio)
	current_scene._open_settings()
	var modal = current_scene.settings_modal
	await process_frame
	button(modal,"닫기").grab_focus()
	var tab := InputEventKey.new()
	tab.pressed = true
	tab.keycode = KEY_TAB
	root.push_input(tab,true)
	await process_frame
	assert(root.gui_get_focus_owner()==button(modal,"음량"))
	for name in ["효과음별 조절","조작 및 접근성","음량"]:
		button(modal,name).pressed.emit()
		await screen(["mixer","controls","volume"][["효과음별 조절","조작 및 접근성","음량"].find(name)])
		var panel = modal.get_child(0).get_child(0)
		assert(current_scene.get_viewport_rect().encloses(panel.get_global_rect()))
		if name=="효과음별 조절":
			var sliders = modal.find_children("*","HSlider",true,false).filter(func(s):return s.visible and s.is_visible_in_tree())
			assert(sliders.size()==6)
			sliders[0].value = 24
			assert(is_equal_approx(audio.mix.shots,0.24))
			button(modal,"듣기").pressed.emit()
			sliders[0].value = 100
	modal.hide()
	var pistol_clip = audio.CHANNELS.shots[1]
	assert(audio._streams.has(pistol_clip))
	assert(WeaponCatalog.shot_sfx(WeaponCatalog.get_by_id("pierce_pistol")) == pistol_clip)
	await check_range()
	loadout.developer = true
	var records = game.book.history.size()
	current_scene._start_run()
	await scene_changed
	await choose()
	var field = current_scene.field
	var p = field.p
	p.god_mode = true
	assert(loadout.developer)
	assert(p.has_meta("art") != p.get_node("BodyVisual").visible)
	field.lab.show_tools(field)
	await screen("lab")
	button(field.panel,"애니메이션 확인").pressed.emit()
	await screen("sheets")
	button(field.panel,"개발자 도구").pressed.emit()
	var weapon = p.weapon_id
	button(field.panel,"무기 장착").pressed.emit()
	assert(weapon!=p.weapon_id)
	button(field.panel,"특성 적용").pressed.emit()
	assert(not p.augments.is_empty())
	field.lab.show_tools(field)
	button(field.panel,"충돌 판정 표시").pressed.emit()
	field.lab.show_tools(field)
	button(field.panel,"적 소환").pressed.emit()
	await screen("hitboxes")
	assert(get_node_count_in_group("enemies")>=10)
	field.lab.hitboxes = false
	field.lab.show_tools(field)
	button(field.panel,"조절판 숨기기").pressed.emit()
	await process_frame
	await process_frame
	assert(not field.hud._tune_root.visible)
	field.lab.show_tools(field)
	button(field.panel,"보스 소환").pressed.emit()
	assert(field.battle.index==0)
	await process_frame
	await process_frame
	field.battle.boss.hp *= 0.64
	await screen("boss")
	assert(field.banner.visible and field.hud._lag_hp>=field.battle.boss.hp)
	for i in range(1,6):
		game.elapsed = 30*i
		game.kills += i*10
		p.level += i
		game.book.sample(p)
	game.book.hit(p.weapon_id,3200)
	assert(not game.book.suspend(current_scene))
	p.god_mode = false
	p.take_damage(90000,true,"테스트")
	await screen("result")
	assert(game.book.history.size()==records and game.book.last.timeline.size()>=6)
	field.hud._inspect_record()
	await screen("analysis")
	assert(game.book.valid_timeline(game.book.last.timeline))
	assert(not game.book.valid_timeline([[5,12,1],[4,10,2]]))
	var from_json = JSON.parse_string(JSON.stringify(game.book.last))
	assert(not load("res://scripts/ledger_ui.gd").summary(from_json).is_empty())
	field.hud._go_menu()
	await scene_changed
	await process_frame
	quit(1 if failures else 0)
