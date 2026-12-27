extends Node2D

const UI = preload("res://scripts/ledger_ui.gd")
const PICKUP := preload("res://scenes/xp_gem.tscn")
const PLACES := ["저주받은 제단","봉인된 보물상자","떠돌이 상인","오아시스","태양의 신전"]
enum Site { ALTAR, CHEST, MERCHANT, OASIS, TEMPLE }
# PLACES 순서. 상인은 구매 후에도 계속 이용할 수 있다.
const RESPAWN_SECONDS := [150.0, 180.0, 0.0, 90.0, 180.0]
const CHEST_SECONDS := 12.0
const CHEST_RADIUS := 115
const CHEST_WAVES := [6, 7, 8, 9]
const HUES := ["ff8870","ffdd75","ffc07f","79f5db","ffd06a"]
const TIPS := ["최대 체력의 20%를 바치고 특성 선택","봉인 해제 중 적이 몰려옵니다","장비 구매 또는 특성 교체","체력 40% 회복 · 20초간 공격 속도 증가","수호자를 처치하고 축복 획득"]
var p
var spawner
var hud
var battle
var sites := []
var site_scale := 1.0
var guards := 0
var progress := 0.0
var toast: Label
var banner: Label
var banner_left := 0.0
var message_left := 0.0
var action: Button
var nearby := -1
var panel: ColorRect
var storm: TextureRect
var meter: Label
var clock := 0.0
var samples := []
var total := 0.0
var practice_tools: HBoxContainer
var targets := []
var lab = preload("res://scripts/play_lab.gd").new()


func _ready() -> void:
	var world = get_parent()
	p = world.player
	spawner = world.spawner
	hud = world.hud
	battle = preload("res://scripts/sun_battle.gd").new()
	add_child(battle)
	Game.notice.connect(announce)
	Game.slain.connect(_slain)
	var root = hud.root
	toast = UI.label(root,"", 22, Color("ffdc8a"))
	toast.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.position.y = 120
	toast.add_theme_constant_override("outline_size", 6)
	toast.z_index = 16
	banner = UI.label(root,"",20,Color("ffe2a0"))
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner.add_theme_stylebox_override("normal",UiTheme.pixel_box(Color("391c20ef"),Color("e49a53"),18,7))
	banner.z_index = 17
	banner.hide()
	action = UI.button(root,"상호작용", interact, true)
	action.hide()
	action.z_index = 15
	panel = ColorRect.new()
	panel.color = UiTheme.C_DIM
	root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.z_index = 80
	panel.hide()
	if not Loadout.practice.is_empty():
		return
	setup_status()
	if Loadout.developer:
		UI.button(hud._admin_bar,"테스트 도구",lab.show_tools.bind(self))
	var radii := WorldWrap.ROOM * (0.64 if WorldWrap.layout == "oval" else 0.34)
	if WorldWrap.layout != "oval":
		# 작은 방에서는 시설 중심을 울타리 안에 두고 점유 범위도 함께 줄인다.
		site_scale = minf(1.0, WorldWrap.ROOM.y / (WorldWrap.ROOM_BASE.y * 0.7))
		if WorldWrap.layout == "room" or not WorldWrap.open_y():
			radii.y = minf(radii.y, WorldWrap.ROOM.y * 0.5 - WorldWrap.box_pad() - 8.0)
	for i in PLACES.size():
		var spot := Vector2.from_angle(TAU*i/PLACES.size()-0.7)*radii
		if WorldWrap.layout != "oval":
			spot += WorldWrap.room_center(WorldWrap.room_of(p.position))
		for obj in get_tree().get_nodes_in_group("world_props"):
			if obj.position.distance_to(spot) < 85:
				obj.queue_free()
		var marker := UI.label(root, PLACES[i], 15, Color(HUES[i]))
		marker.add_theme_constant_override("outline_size", 5)
		marker.hide()
		sites.append({"pos":spot, "known":false, "used":false, "remaining":0.0, "marker":marker})
	storm = TextureRect.new()
	var sand := GradientTexture2D.new()
	sand.fill = GradientTexture2D.FILL_RADIAL
	sand.fill_from = Vector2(0.5, 0.5)
	sand.fill_to = Vector2(0.5, 1.0)
	sand.gradient = Gradient.new()
	sand.gradient.colors = PackedColorArray([Color("a2500700"), Color("c48332ed")])
	sand.gradient.offsets = PackedFloat32Array([0.30, 1.0])
	storm.texture = sand
	storm.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	storm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(storm)
	storm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	storm.z_index = -1
	storm.hide()
	z_index = 3


func boss_banner(text: String) -> void:
	banner.text = "◆    " + text + "    ◆"
	banner.reset_size()
	banner.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP,Control.PRESET_MODE_KEEP_SIZE)
	banner.position.y = 116
	banner_left = 1.85
	UiTheme.appear(banner)


func announce(text: String) -> void:
	toast.text = "◆   "+tr(text)+"   ◆"
	UiTheme.appear(toast)
	message_left = 2.7


func begin_final(pos: Vector2) -> void:
	# 최종전 진입 시 필드 적은 처치 보상 없이 정리된다. 무한 모드 복귀에 대비한다.
	if guards > 0:
		guards = 0
		_consume(Site.TEMPLE)
	nearby = -1
	for site in sites:
		site.marker.hide()
	action.hide()
	storm.hide()
	Game.storm = false
	var index := Game.round_no if Game.series == "rush" else 5
	if Loadout.ascended(10):
		# 두 번째 보스에서 저장했다면 이미 처치한 수호자는 건너뛴다.
		index = 5 if Game.book.pending.get("field", {}).get("index") == 5 else 4
	battle.begin(index, pos)
	queue_redraw()


func _slain(enemy) -> void:
	if Loadout.trial == "blood":
		p.heal(2.0)
	if guards > 0 and enemy.is_in_group("solar_guard"):
		guards -= 1
		if guards == 0:
			_consume(Site.TEMPLE)
			p.add_gold(20)
			p.rare_reward()
			announce("신전 수복  ·  골드 +20")


func _process(delta: float) -> void:
	var cam = get_parent().camera
	Game.shake_left = maxf(0, Game.shake_left-delta)
	cam.offset = Vector2.from_angle(Game.elapsed*180)*Game.shake_left*28*float(Loadout.options.shake_power) if Loadout.shake and Game.running else Vector2.ZERO
	banner.visible = Game.running and banner_left > 0
	toast.visible = Game.running and message_left > 0 and not banner.visible
	if lessons:
		lessons.visible = Game.running and not hud.weapon_swap.visible
	action.visible = Game.running and nearby >= 0 and not Game.boss_phase
	if practice_tools:
		practice_tools.visible = Game.running
	if not Game.running:
		return
	if Loadout.developer and lab.hitboxes:
		queue_redraw()
	banner_left -= delta
	if not banner.visible:
		message_left -= delta
	if practice_tools:
		tick_range(delta)
		return
	tick_status(delta)
	if Game.boss_phase or Game.screen_lock:
		action.hide()
		return
	var sand := fmod(Game.elapsed, 240.0) >= 215.0
	if sand != Game.storm:
		Game.storm = sand
		storm.visible = sand
		announce("모래폭풍  ·  돌격병과 폭격병 증가" if sand else "시야가 맑아졌습니다")
	nearby = -1
	var nearest := INF
	var screen := get_viewport_rect().size
	for i in sites.size():
		var s: Dictionary = sites[i]
		var marker: Label = s.marker
		marker.visible = false
		var dist: float = p.position.distance_to(s.pos)
		if s.used:
			if i == Site.TEMPLE and guards > 0:
				continue
			s.remaining = maxf(0.0, s.remaining - delta)
			if s.remaining > 0:
				if dist < 240 and not sand:
					var seconds := ceili(s.remaining)
					marker.text = "%s  ·  %02d:%02d" % [tr(PLACES[i]), seconds/60, seconds%60]
					_show_marker(marker, get_canvas_transform()*s.pos, i)
				continue
			s.used = false
			if s.known and message_left <= 0 and banner_left <= 0 and not sand:
				announce(PLACES[i] + "  ·  다시 이용 가능")
			Vfx.ring(s.pos, Color(HUES[i]), 64, 0.55)
		if dist < 640:
			s.known = true
		if s.known and not sand:
			var point: Vector2 = get_canvas_transform()*s.pos
			var clamped := point.clamp(Vector2(96, 224), screen-Vector2(96, 140))
			if point == clamped:
				marker.text = PLACES[i]
			else:
				var angle := (point-screen*0.5).angle()
				var direction: String = ["동","남동","남","남서","서","북서","북","북동"][posmod(roundi(angle*4/PI), 8)]
				marker.text = "%s  %s  %dm" % [direction, PLACES[i], dist/10]
			_show_marker(marker, clamped, i)
		if dist < nearest and dist < (CHEST_RADIUS if i == Site.CHEST else 82) * site_scale:
			nearby = i
			nearest = dist
	if nearby == Site.CHEST:
		_defend_chest(delta)
	action.visible = nearby >= 0
	if nearby >= 0:
		if nearby == Site.CHEST:
			action.text = "%s  ·  %.1f / %d초" % [tr(TIPS[nearby]), progress, CHEST_SECONDS]
		else:
			var tip: String = TIPS[nearby]
			if nearby == Site.OASIS and Loadout.ascended(4):
				tip = "회복 또는 공격 속도 증가 중 하나 선택"
			action.text = "%s    %s  ·  %s" % [Loadout.key_name("active_item"), tr(PLACES[nearby]), tr(tip)]
		action.disabled = nearby == Site.CHEST
		action.reset_size()
		action.position = Vector2((screen.x-action.size.x)/2, screen.y-182)
		if Input.is_action_just_pressed("active_item"):
			interact()
	queue_redraw()


func _show_marker(marker: Label, point: Vector2, site: int) -> void:
	marker.reset_size()
	var at := point - Vector2(marker.size.x*0.5, 82)
	# 좁은 방에서는 아래쪽 두 시설의 이름을 바깥으로 빼서 위쪽 아이콘을 가리지 않는다.
	if site_scale < 1.0 and site in [Site.CHEST, Site.MERCHANT]:
		at.y = point.y + (CHEST_RADIUS if site == Site.CHEST else 66) * site_scale + 6.0
	var hero: Vector2 = get_canvas_transform()*p.position
	# 플레이어가 표식 아래를 지날 때 머리 위 탄약 수치를 가리지 않는다.
	if absf(point.x-hero.x) < marker.size.x*0.5+40 and at.y > hero.y-82 and at.y < hero.y+40:
		at.y = hero.y-82
	marker.position = at.round()
	marker.visible = true


func _consume(index: int) -> void:
	sites[index].used = true
	sites[index].remaining = RESPAWN_SECONDS[index]
	sites[index].marker.hide()
	if nearby == index:
		nearby = -1
		action.hide()


func _defend_chest(delta: float) -> void:
	# 누적 점유 시간으로만 웨이브를 결정해 재진입과 이어하기에 중복 소환을 막는다.
	var before := progress
	progress = minf(CHEST_SECONDS, progress + delta)
	for wave in CHEST_WAVES.size():
		var start := CHEST_SECONDS * wave / CHEST_WAVES.size()
		if before <= start and start < progress:
			spawner.spawn_chest_wave(CHEST_WAVES[wave], wave)
			if Loadout.ascended(2):
				battle.warn(p.global_position, 58, 1.2, 12, "봉인 함정")
	if progress >= CHEST_SECONDS:
		_consume(Site.CHEST)
		progress = 0.0
		p.open_treasure()


func _draw() -> void:
	if Loadout.developer and lab.hitboxes:
		lab.draw_shapes(self)
	if Game.boss_phase:
		return
	for i in sites.size():
		var s: Dictionary = sites[i]
		if s.used:
			continue
		var at: Vector2 = s.pos
		var c := Color(HUES[i])
		var r := (CHEST_RADIUS if i == Site.CHEST else 66) * site_scale
		draw_circle(at, r, Color(c, 0.10))
		draw_arc(at, r, 0, TAU, 48, Color(c, 0.68), 2)
		if i == nearby and Loadout.options.motion:
			draw_arc(at,r+6+sin(Game.elapsed*4)*3,0,TAU,48,Color(c,0.45),2)
		if i == Site.CHEST and progress > 0:
			draw_arc(at, r, -PI/2, TAU*progress/CHEST_SECONDS-PI/2, 48, c, 5)
		for k in 8:
			var ray := Vector2.from_angle(TAU*k/8+Game.elapsed*0.25)
			draw_line(at+ray*(r-8), at+ray*r, c, 3)
		if i == Site.CHEST and at.distance_to(p.position) < 48:
			continue
		draw_circle(at, 26, Color("301b1c"))
		draw_arc(at, 26, 0, TAU, 20, c, 2)
		match i:
			Site.ALTAR:
				draw_polyline(PackedVector2Array([at+Vector2(-15, -12), at+Vector2(0, 15), at+Vector2(15, -12), at+Vector2(-15, -12)]), c, 3)
			Site.CHEST:
				draw_rect(Rect2(at-Vector2(16, 11), Vector2(32, 22)), c, false, 3)
				draw_line(at+Vector2(-15, -2), at+Vector2(15, -2), c, 3)
				draw_circle(at, 5, c)
			Site.MERCHANT:
				draw_circle(at, 13, c)
				draw_rect(Rect2(at-Vector2(5, 5), Vector2(10, 10)), Color("301b1c"))
			Site.OASIS:
				draw_line(at-Vector2(13, 0), at+Vector2(13, 0), c, 7)
				draw_line(at-Vector2(0, 13), at+Vector2(0, 13), c, 7)
			Site.TEMPLE:
				draw_circle(at, 9, c)
				for k in 8:
					var dir := Vector2.from_angle(k*TAU/8)
					draw_line(at+dir*12, at+dir*20, c, 3)


func interact() -> void:
	if not Game.running or Game.boss_phase or Game.screen_lock or nearby < 0 or nearby == Site.CHEST or sites[nearby].used:
		return
	match nearby:
		Site.ALTAR:
			if p.hp <= p.max_hp*0.2:
				announce("체력이 부족합니다")
				return
			p.take_damage(p.max_hp*0.2, true,"제단")
			p.rare_reward()
		Site.MERCHANT:
			shop()
			return
		Site.OASIS:
			if Loadout.ascended(4):
				var body := open("오아시스", 560)
				UI.label(body, "한 가지 효과만 받을 수 있습니다.", 18, UiTheme.C_ACCENT)
				UI.button(body, "최대 체력의 40% 회복", _choose_oasis.bind(true)).name = "OasisHeal"
				UI.button(body, "20초간 공격 속도 +45%", _choose_oasis.bind(false)).name = "OasisHaste"
				return
			_oasis_effect(true, true)
		Site.TEMPLE:
			summon_guards(3)
	_consume(nearby)
	Sfx.play("pickup")


func _choose_oasis(heal: bool) -> void:
	if not panel.visible or nearby != Site.OASIS or sites[Site.OASIS].used:
		return
	_oasis_effect(heal, not heal)
	_consume(Site.OASIS)
	Sfx.play("pickup")
	close()


func _oasis_effect(heal: bool, haste: bool) -> void:
	if heal:
		p.heal(p.max_hp*0.4)
		p.stats_changed.emit()
	if haste:
		p.buff_as_left = 20
		p.attack_speed_mul = 1.45
		announce("오아시스  ·  20초간 공격 속도 +45%")


func summon_guards(n: int) -> void:
	guards = n
	for i in n:
		var e = spawner._spawn_formed(spawner._clamp_pattern_pos(sites[Site.TEMPLE].pos+Vector2.from_angle(i*TAU/n)*185),"bruiser","elite")
		e.add_to_group("solar_guard")
		e.max_hp *= 1.6
		e.hp = e.max_hp
		e.begin_hold(1.2)


func open(title: String, width := 700) -> VBoxContainer:
	Game.running = false
	for child in panel.get_children():
		panel.remove_child(child)
		child.queue_free()
	panel.show()
	return UI.modal(panel, title, width, close)


func close() -> void:
	panel.hide()
	Game.running = true


func shop() -> void:
	var price := 30 if Loadout.ascended(5) else 25
	var swap_price := 20 if Loadout.ascended(5) else 15
	var body := open("떠돌이 상인    /    골드 %d" % p.gold)
	UI.label(body,"장비 구입   ·   실버 특성과 함께 획득", 18, UiTheme.C_ACCENT)
	var choices := []
	if p.weapons_picked_count < 2 and Loadout.trial != "solo":
		choices.append_array(AugmentCatalog._silver_acquire_weapon_cards(p.equipped_weapon_ids(), Loadout.locked_weapons(), Loadout.completed))
	if not p._passive_slot_full() and Loadout.trial != "silent":
		choices.append_array(AugmentCatalog._silver_acquire_support_cards(p.passives, p.passive_augments))
	if choices.is_empty():
		UI.label(body,"장착 가능한 빈칸이 없습니다.")
	for id in choices.slice(0, 4):
		var d := AugmentCatalog.get_by_id(id)
		var item = WeaponCatalog.get_by_id(d.weapon) if d.has("weapon") else AugmentCatalog.get_by_id(d.support)
		UI.button(body,"%s  ·  %s     %d G" % [item.name, d.name, price], buy.bind(id,"", price)).disabled = p.gold < price
	UI.label(body,"현재 무기 특성 교체   ·   같은 등급 내에서 교체", 18, UiTheme.C_ACCENT)
	var list := UI.scroll(body, 152)
	for old in p.augments:
		var prev := AugmentCatalog.get_by_id(old)
		for d in AugmentCatalog.CHOICES:
			if d.has("unlock") and d.unlock not in Loadout.completed:
				continue
			if d.get("weapon") == p.weapon_id and d.tier == prev.tier and d.id != old:
				var btn := UI.button(list,"%s  >  %s     %d G" % [prev.name, d.name, swap_price], buy.bind(d.id, old, swap_price))
				btn.tooltip_text = d.desc
				btn.disabled = p.gold < swap_price
	if list.get_child_count() == 0:
		UI.label(list,"현재 무기에 교체할 특성이 없습니다.")


func buy(id: String, old: String, cost: int) -> void:
	if p.gold < cost:
		return
	if old.is_empty():
		if not p._can_gain_new_slot_item(id):
			return
		p._grant_offer_card(id)
	else:
		replace_trait(id, old)
	p.add_gold(-cost)
	shop()


func replace_trait(id: String, old: String) -> void:
	p.augments.erase(old)
	p.augments[id] = 1
	p._reset_ammo()
	p._save_active_weapon_bag()
	p.stats_changed.emit()


func setup_range() -> void:
	p._pending_passive_picks = 0
	p._pending_levels.clear()
	p._offer_kinds.clear()
	p._equip_run_weapon(Loadout.practice)
	p.god_mode = true
	p.stats_changed.emit()
	practice_tools = UI.row(hud.root)
	practice_tools.position = Vector2(168, 64)
	meter = UI.label(practice_tools,"", 19, Color("ffe596"))
	meter.custom_minimum_size.x = 360
	meter.add_theme_constant_override("outline_size", 5)
	UI.button(practice_tools,"무기 변경", choose_weapon)
	UI.button(practice_tools,"특성 설정", training)
	UI.button(practice_tools,"측정 초기화", reset_meter)
	UI.button(practice_tools,"비교",compare_runs)
	for i in 4:
		var pos := Vector2((i-1.5)*212, -135)
		var e = spawner._spawn_formed(pos,"bruiser","elite")
		e.dummy = true
		targets.append([e, pos])
	reset_meter()


func tick_range(delta: float) -> void:
	clock += delta
	for target in targets:
		target[0].position = target[1]
	total = 0
	for v in Game.book.stats.damage.values():
		total += v
	if samples.is_empty() or clock - samples[-1].x > 0.05:
		samples.append(Vector2(clock, total))
	while samples.size() > 1 and samples[1].x < clock-3:
		samples.pop_front()
	meter.text = "3초 DPS  %.1f     누적 %d     최대 %d" % [(total-samples[0].y)/3.0, total, Game.book.stats.max]


func compare_runs() -> void:
	var body := open("사격장  /  측정 비교",780)
	var names := []
	for id in p.augments:
		names.append(AugmentCatalog.get_by_id(id).name)
	if total > 0:
		var row := "%s   ·   3초 DPS %.1f    /    총 %d    /    최대 %d    %s" % [WeaponCatalog.get_by_id(p.weapon_id).name,(total-samples[0].y)/3.0,total,Game.book.stats.max," · ".join(names)]
		if Game.book.range_log.is_empty() or Game.book.range_log[0] != row:
			Game.book.range_log.push_front(row)
			if Game.book.range_log.size() > 8:
				Game.book.range_log.pop_back()
	UI.label(body,"비교를 누른 시점의 기록  ·  최근 8회",16,UiTheme.C_ACCENT)
	for row in Game.book.range_log:
		UI.label(body,row,16,UiTheme.C_TEXT,true)


func reset_meter() -> void:
	Game.book.reset()
	clock = 0
	samples.clear()
	samples.append(Vector2.ZERO)


func choose_weapon() -> void:
	var body := open(tr("사격장") + "  /  " + tr("무기 변경"))
	var locked := Loadout.locked_weapons()
	if not locked.is_empty():
		UI.label(body, "미해금 무기는 사격장에서만 사용할 수 있습니다.", 16, UiTheme.C_ACCENT, true)
	var list := UI.scroll(body, 450)
	for id in WeaponCatalog.pickable_ids():
		var caption := tr(WeaponCatalog.get_by_id(id).name)
		if id in locked:
			caption += "  ·  " + tr("체험")
		UI.button(list, caption, change_weapon.bind(id), id == p.weapon_id).name = id


func change_weapon(id: String) -> void:
	if Loadout.practice.is_empty() or id not in WeaponCatalog.pickable_ids():
		return
	Loadout.practice = id
	get_tree().reload_current_scene()


func training() -> void:
	var body := open("사격장  /  " + str(WeaponCatalog.get_by_id(p.weapon_id).name), 1080)
	UI.tree(UI.scroll(body, 445), p.weapon_id, pick_trait, p.augments)
	UI.button(body,"특성 초기화", change_weapon.bind(p.weapon_id))


func pick_trait(id: String) -> void:
	var trait_def := AugmentCatalog.get_by_id(id)
	if trait_def.has("unlock") and trait_def.unlock not in Loadout.completed:
		return
	var old := ""
	for prev in p.augments:
		if AugmentCatalog.get_by_id(prev).tier == AugmentCatalog.get_by_id(id).tier:
			old = prev
	replace_trait(id, old)
	reset_meter()
	training()


func snapshot() -> Dictionary:
	var data := {"next":battle.next_index, "sites":[], "cooldowns":[], "guards":guards,"progress":progress}
	for s in sites:
		data.sites.append([s.used, s.known, s.pos])
		data.cooldowns.append(s.remaining)
	data.enemies = []
	data.loot = []
	# 타원 밖에서 진입 중인 행군병은 아직 enemies 그룹에 없다.
	var units := get_tree().get_nodes_in_group("enemies")
	for e in get_tree().get_nodes_in_group("pattern_units"):
		if not e.is_in_group("enemies"):
			units.append(e)
	for e in units:
		if e.hp <= 0 or e.rank == "boss" or e.is_in_group("solar_guard") or e.is_in_group("shrine_guard") or e.is_queued_for_deletion():
			continue
		data.enemies.append(Game.book.fields(e, [
			"global_position","archetype","rank","hp","max_hp","move_speed","touch_damage",
			"_march_exit","_march_dir","_march_origin","_march_gone","_march_weave","_march_freq",
			"_march_phase","_march_speed","_spiral_r","_spiral_ang","_spiral_spin","_hold_left"
		]))
		if e.is_in_group("pattern_units"):
			data.enemies.back()["pattern_unit"] = true
	for item in get_tree().get_nodes_in_group("xp_gems"):
		if not item._collecting and not item.is_queued_for_deletion():
			data.loot.append(Game.book.fields(item, ["global_position","kind","amount","xp_tier","stack"]))
	if is_instance_valid(battle.boss):
		data.step = battle.step
		data.boss = Game.book.fields(battle.boss, ["hp","max_hp","global_position"])
		data.index = battle.index
	data.other_bosses = []
	for encounter in battle.concurrent:
		var record: Dictionary = Game.book.fields(encounter.boss, ["hp", "max_hp", "global_position"])
		record.index = encounter.index
		record.step = encounter.step
		data.other_bosses.append(record)
	return data


func restore(data: Dictionary) -> void:
	battle.next_index = data.next
	# 기존 저장의 세 칸짜리 위치 레코드는 유지하고 사용한 장소에만 대기 시간을 적용한다.
	var cooldowns: Array = data.get("cooldowns", [])
	for i in sites.size():
		sites[i].used = data.sites[i][0]
		sites[i].known = data.sites[i][1]
		sites[i].pos = data.sites[i][2]
		var remaining: float = cooldowns[i] if i < cooldowns.size() else RESPAWN_SECONDS[i]
		sites[i].remaining = remaining if sites[i].used else 0.0
	progress = 0.0 if sites[Site.CHEST].used else clampf(data.progress,0.0,CHEST_SECONDS)
	for saved in data.get("enemies", []):
		var record: Dictionary = saved.duplicate()
		var pattern := record.erase("pattern_unit")
		var e = spawner._spawn_formed(record.global_position, record.archetype, record.rank)
		# begin_march가 진입 전 가시성·충돌을 설정한다. 이동량 등은 저장값으로 복원한다.
		if record.get("_march_exit", false):
			e.begin_march(record._march_dir)
		record.erase("armor") # 이전 저장본의 장갑 값은 더 이상 사용하지 않는다.
		Game.book.apply_fields(e, record)
		if pattern or e._march_exit or e._spiral_r > 0:
			e.add_to_group("pattern_units")
	for record in data.get("loot", []):
		var item = PICKUP.instantiate()
		get_parent().entities.add_child(item)
		item.global_position = record.global_position
		item.setup_loot(p, record.kind, record.amount, record.xp_tier)
		item.stack = record.get("stack",1)
	if data.guards > 0 and not Game.boss_phase:
		summon_guards(data.guards)
	if data.has("boss"):
		if not Game.boss_phase:
			battle.begin(data.index, data.boss.global_position)
		data.boss.erase("armor")
		Game.book.apply_fields(battle.boss, data.boss)
		battle.step = data.get("step", 0)
	for record in data.get("other_bosses", []):
		var encounter = battle.begin_mid(record.index, record.global_position)
		encounter.boss.max_hp = record.max_hp
		encounter.boss.hp = record.hp
		encounter.step = record.step

var status: Label
var lessons: HBoxContainer
var lesson_index := 0
var instructions: Label
var status_clock := 0.0
var danger := false


func setup_status() -> void:
	status = UI.label(hud.root,"",16,Color("ffe6b2"))
	status.add_theme_constant_override("outline_size",5)
	status.position = Vector2(14, 68 if Game.series != "" or Loadout.trial != "" or Loadout.epithet != "" else 34)
	if Loadout.options.guide and Loadout.is_normal_run() and not Loadout.developer and Game.book.pending.is_empty():
		lessons = UI.row(hud.root)
		lessons.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
		lessons.position = Vector2(get_viewport_rect().size.x/2-245,get_viewport_rect().size.y-138)
		instructions = UI.label(lessons,"",17,Color.WHITE)
		instructions.add_theme_constant_override("outline_size",5)
		instructions.custom_minimum_size.x = 370
		UI.button(lessons,"건너뛰기",end_guide)
		lessons.hide()


func end_guide() -> void:
	lessons.queue_free()
	lessons = null
	Loadout.options.guide = false
	Loadout.save_settings()


func tick_status(delta: float) -> void:
	if lessons:
		lessons.visible = Game.running and not hud.weapon_swap.visible
		var steps := ["이동  ·  WASD 또는 왼쪽 스틱으로 이동하세요","사격  ·  마우스 왼쪽 또는 오른쪽 스틱",tr("대시  ·  이동 중 %s 또는 LB") % Loadout.key_name("dash"),"성장  ·  경험치 보석을 모아 레벨을 올리세요"]
		instructions.text = steps[lesson_index]
		if [p.velocity.length_squared()>1,p.attack_count>0,p.dash_left>0,p.level>1][lesson_index]:
			lesson_index += 1
			if lesson_index == steps.size():
				end_guide()
	status_clock -= delta
	if status_clock > 0:
		return
	status_clock = 0.1
	var lines := []
	if not Game.boss_phase and (battle.index < 0 or Loadout.is_normal_run()):
		var target := Game.next_boss_time(battle.next_index)
		var remaining := maxi(0,ceili(target-Game.elapsed))
		lines.append("%s  %02d:%02d"%[tr("다음 보스"),remaining/60,remaining%60])
	if Game.series in ["rush","endless"]:
		lines.append("◆  %d%s" % [Game.round_no," / 6" if Game.series=="rush" else ""])
	var goal: String = Loadout.options.goal
	if goal in Loadout.TRIALS and goal not in Loadout.completed:
		lines.append("◇  "+Loadout.TRIALS[goal].title+"  ·  "+Loadout.reward_name(goal))
	var effects := []
	var storm_left := 240.0 - fmod(Game.elapsed, 240.0) if Game.storm else 0.0
	for effect in [["shield",p.shield_left],["bolt",p.buff_as_left],["speed",p.buff_ms_left],["challenge",p.invincible_left],["storm",storm_left]]:
		if effect[1] > 0:
			effects.append([effect[0],ceili(effect[1])])
	if effects != hud.strip.effects:
		hud.strip.effects = effects
		hud.strip.queue_redraw()
	if Loadout.developer:
		status.position = Vector2(12,216)
		lines.append(lab.metrics(self))
	status.text = "\n".join(lines)
	var low: bool = p.hp <= p.max_hp*0.25
	if low:
		Sfx.play("heartbeat",1,-5,900)
		hud._hurt_vig.visible = true
		hud._hurt_mat.set_shader_parameter("amount",maxf(hud._hurt_alpha,0.18))
	elif danger and hud._hurt_alpha <= 0:
		hud._hurt_vig.hide()
	danger = low


func _unhandled_input(event: InputEvent) -> void:
	if not Loadout.developer or not Game.running or not Loadout.practice.is_empty() or not event is InputEventKey or not event.pressed or event.echo:
		return
	if event.keycode == KEY_F8:
		lab.show_tools(self)
	elif Game.boss_phase:
		return
	elif event.keycode == KEY_F6:
		for i in 50:
			spawner._spawn_one()
	elif event.keycode == KEY_F7:
		Game.elapsed += Game.MID_BOSS_INTERVAL
