extends Node2D

const UI = preload("res://scripts/ledger_ui.gd")
const PICKUP := preload("res://scenes/xp_gem.tscn")
const PLACES := ["저주받은 제단","봉인된 보물상자","떠돌이 상인","오아시스","태양의 신전"]
const HUES := ["ff8870","ffdd75","ffc07f","79f5db","ffd06a"]
const TIPS := ["최대 체력의 20%를 바치고 특성 선택","원의 안에서 12초 버티기","장비 구매 또는 특성 교체","체력 40% 회복 · 20초간 공격 속도 증가","수호자를 처치하고 축복 획득"]
var p
var spawner
var hud
var battle
var sites := []
var guards := 0
var progress := 0.0
var toast: Label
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
	for i in 5:
		var radii := WorldWrap.ROOM * (0.64 if WorldWrap.layout == "oval" else 0.34)
		var spot := Vector2.from_angle(TAU*i/5.0-0.7)*radii
		if WorldWrap.layout != "oval":
			spot += WorldWrap.room_center(WorldWrap.room_of(p.position))
		for obj in get_tree().get_nodes_in_group("world_props"):
			if obj.position.distance_to(spot) < 85:
				obj.queue_free()
		var marker := UI.label(root, PLACES[i], 15, Color(HUES[i]))
		marker.add_theme_constant_override("outline_size", 5)
		marker.hide()
		sites.append({"pos":spot, "known":false, "used":false, "marker":marker})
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


func announce(text: String) -> void:
	toast.text = text
	message_left = 2.7


func begin_final(pos: Vector2) -> void:
	for site in sites:
		site.marker.hide()
	action.hide()
	storm.hide()
	Game.storm = false
	battle.begin(5, pos)
	queue_redraw()


func _slain(enemy) -> void:
	if Loadout.trial == "blood":
		p.heal(2.0)
	if enemy.is_in_group("solar_guard"):
		guards -= 1
		if guards == 0:
			p.add_gold(20)
			p.rare_reward()
			announce("신전 수복  ·  골드 +20")


func _process(delta: float) -> void:
	var cam = get_parent().camera
	Game.shake_left = maxf(0, Game.shake_left-delta)
	cam.offset = Vector2.from_angle(Game.elapsed*180)*Game.shake_left*28 if Loadout.shake and Game.running else Vector2.ZERO
	toast.visible = Game.running and message_left > 0
	action.visible = Game.running and nearby >= 0 and not Game.boss_phase
	if practice_tools:
		practice_tools.visible = Game.running
	if not Game.running:
		return
	message_left -= delta
	if practice_tools:
		tick_range(delta)
		return
	if Game.boss_phase:
		return
	var sand := fmod(Game.elapsed, 240.0) >= 215.0
	if sand != Game.storm:
		Game.storm = sand
		storm.visible = sand
		announce("모래폭풍  ·  돌격병과 폭격병 증가" if sand else "시야가 맑아졌습니다")
	nearby = -1
	var screen := get_viewport_rect().size
	for i in sites.size():
		var s: Dictionary = sites[i]
		var marker: Label = s.marker
		marker.visible = false
		if s.used:
			continue
		var dist: float = p.position.distance_to(s.pos)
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
			marker.reset_size()
			marker.position = clamped - Vector2(marker.size.x*0.5, 82)
			marker.visible = true
		if dist < (115 if i == 1 else 82):
			nearby = i
	if nearby == 1:
		progress += delta
		if progress >= 12:
			sites[1].used = true
			p.open_treasure()
			nearby = -1
	if nearby >= 0:
		action.text = ("봉인 해제  %.1f / 12초" % progress) if nearby == 1 else "%s    %s  ·  %s" % [Loadout.key_name("active_item"), PLACES[nearby], TIPS[nearby]]
		action.disabled = nearby == 1
		action.reset_size()
		action.position = Vector2((screen.x-action.size.x)/2, screen.y-182)
		if Input.is_action_just_pressed("active_item"):
			interact()
	queue_redraw()


func _draw() -> void:
	if Game.boss_phase:
		return
	for i in sites.size():
		var s: Dictionary = sites[i]
		if s.used:
			continue
		var at: Vector2 = s.pos
		var c := Color(HUES[i])
		var r := 115 if i == 1 else 66
		draw_circle(at, r, Color(c, 0.10))
		draw_arc(at, r, 0, TAU, 48, Color(c, 0.68), 2)
		if i == 1 and progress > 0:
			draw_arc(at, r, -PI/2, TAU*progress/12-PI/2, 48, c, 5)
		for k in 8:
			var ray := Vector2.from_angle(TAU*k/8+Game.elapsed*0.25)
			draw_line(at+ray*(r-8), at+ray*r, c, 3)
		draw_circle(at, 26, Color("301b1c"))
		draw_arc(at, 26, 0, TAU, 20, c, 2)
		match i:
			0:
				draw_polyline(PackedVector2Array([at+Vector2(-15, -12), at+Vector2(0, 15), at+Vector2(15, -12), at+Vector2(-15, -12)]), c, 3)
			1:
				draw_rect(Rect2(at-Vector2(16, 11), Vector2(32, 22)), c, false, 3)
				draw_line(at+Vector2(-15, -2), at+Vector2(15, -2), c, 3)
				draw_circle(at, 5, c)
			2:
				draw_circle(at, 13, c)
				draw_rect(Rect2(at-Vector2(5, 5), Vector2(10, 10)), Color("301b1c"))
			3:
				draw_line(at-Vector2(13, 0), at+Vector2(13, 0), c, 7)
				draw_line(at-Vector2(0, 13), at+Vector2(0, 13), c, 7)
			4:
				draw_circle(at, 9, c)
				for k in 8:
					var dir := Vector2.from_angle(k*TAU/8)
					draw_line(at+dir*12, at+dir*20, c, 3)


func interact() -> void:
	if not Game.running or nearby < 0 or nearby == 1 or sites[nearby].used:
		return
	match nearby:
		0:
			if p.hp <= p.max_hp*0.2:
				announce("체력이 부족합니다")
				return
			p.take_damage(p.max_hp*0.2, true,"제단")
			p.rare_reward()
		2:
			shop()
			return
		3:
			p.heal(p.max_hp*0.4)
			p.stats_changed.emit()
			p.buff_as_left = 20
			p.attack_speed_mul = 1.45
			announce("오아시스  ·  20초간 공격 속도 +45%")
		4:
			summon_guards(3)
	sites[nearby].used = true
	nearby = -1
	Sfx.play("pickup")


func summon_guards(n: int) -> void:
	guards = n
	for i in n:
		var e = spawner._spawn_formed(spawner._clamp_pattern_pos(sites[4].pos+Vector2.from_angle(i*TAU/n)*185),"bruiser","elite")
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
		UI.button(body,"%s  ·  %s     25 G" % [item.name, d.name], buy.bind(id,"", 25)).disabled = p.gold < 25
	UI.label(body,"현재 무기 특성 교체   ·   같은 등급 내에서 교체", 18, UiTheme.C_ACCENT)
	var list := UI.scroll(body, 152)
	for old in p.augments:
		var prev := AugmentCatalog.get_by_id(old)
		for d in AugmentCatalog.CHOICES:
			if d.has("unlock") and d.unlock not in Loadout.completed:
				continue
			if d.get("weapon") == p.weapon_id and d.tier == prev.tier and d.id != old:
				var btn := UI.button(list,"%s  >  %s     15 G" % [prev.name, d.name], buy.bind(d.id, old, 15))
				btn.tooltip_text = d.desc
				btn.disabled = p.gold < 15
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
	meter.custom_minimum_size.x = 450
	meter.add_theme_constant_override("outline_size", 5)
	UI.button(practice_tools,"무기 변경", choose_weapon)
	UI.button(practice_tools,"특성 설정", training)
	UI.button(practice_tools,"측정 초기화", reset_meter)
	for i in 4:
		var pos := Vector2((i-1.5)*212, -135)
		var e = spawner._spawn_formed(pos,"bruiser","elite")
		e.setup(p, 1.0, i,"elite")
		e.dummy = true
		var tag := UI.label(e, DamageTypes.ARMOR_NAMES[i], 16)
		tag.position = Vector2(-56, -68)
		tag.add_theme_constant_override("outline_size", 5)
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


func reset_meter() -> void:
	Game.book.reset()
	clock = 0
	samples.clear()
	samples.append(Vector2.ZERO)


func choose_weapon() -> void:
	var body := open("사격장  /  사용 가능 무기")
	for id in WeaponCatalog.pickable_ids():
		if id not in Loadout.locked_weapons():
			UI.button(body, WeaponCatalog.get_by_id(id).name, change_weapon.bind(id), id == p.weapon_id)


func change_weapon(id: String) -> void:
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
	var data := {"next":battle.next_index, "sites":[], "guards":guards,"progress":progress}
	for s in sites:
		data.sites.append([s.used, s.known, s.pos])
	data.enemies = []
	data.loot = []
	for e in get_tree().get_nodes_in_group("enemies"):
		if e.hp <= 0 or e.rank == "boss" or e.is_in_group("solar_guard") or e.is_in_group("shrine_guard") or e.is_queued_for_deletion():
			continue
		data.enemies.append(Game.book.fields(e, [
			"global_position","archetype","rank","armor","hp","max_hp","move_speed","touch_damage",
			"_march_exit","_march_dir","_march_origin","_march_gone","_march_weave","_march_freq",
			"_march_phase","_march_speed","_spiral_r","_spiral_ang","_spiral_spin"
		]))
	for item in get_tree().get_nodes_in_group("xp_gems"):
		if not item._collecting and not item.is_queued_for_deletion():
			data.loot.append(Game.book.fields(item, ["global_position","kind","amount","xp_tier"]))
	if is_instance_valid(battle.boss):
		data.step = battle.step
		data.boss = Game.book.fields(battle.boss, ["hp","max_hp","global_position","armor"])
		data.index = battle.index
	return data


func restore(data: Dictionary) -> void:
	battle.next_index = data.next
	for i in sites.size():
		sites[i].used = data.sites[i][0]
		sites[i].known = data.sites[i][1]
		sites[i].pos = data.sites[i][2]
	progress = data.progress
	for record in data.get("enemies", []):
		var e = spawner._spawn_formed(record.global_position, record.archetype, record.rank)
		Game.book.apply_fields(e, record)
		if e.rank == "elite":
			e._apply_armor_visual()
		if e._march_exit or e._spiral_r > 0:
			e.add_to_group("pattern_units")
	for record in data.get("loot", []):
		var item = PICKUP.instantiate()
		get_parent().entities.add_child(item)
		item.global_position = record.global_position
		item.setup_loot(p, record.kind, record.amount, record.xp_tier)
	if data.guards > 0 and not Game.boss_phase:
		summon_guards(data.guards)
	if data.has("boss"):
		if not Game.boss_phase:
			battle.begin(data.index, data.boss.global_position)
		Game.book.apply_fields(battle.boss, data.boss)
		battle.boss._apply_armor_visual()
		battle.step = data.get("step", 0)
