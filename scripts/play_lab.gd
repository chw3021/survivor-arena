extends RefCounted

const UI = preload("res://scripts/ledger_ui.gd")
const Bank = preload("res://scripts/sprite_bank.gd")
const TYPES := {"walker":"보행병","shooter":"사격병","runner":"돌격병","bruiser":"중장병","bomber":"포탄병","kamikaze":"자폭병","puller":"견인병"}
var hitboxes := false
var samples := []


func metrics(field) -> String:
	var total := 0.0
	for amount in Game.book.stats.damage.values():
		total += amount
	samples.append([Game.elapsed,total])
	while samples.size()>1 and samples[0][0]<Game.elapsed-3:
		samples.pop_front()
	var rate := (total-float(samples[0][1]))/maxf(0.1,Game.elapsed-samples[0][0])
	return "FPS %d   /   적 %d   /   노드 %d   /   %.1f MB   /   3초 DPS %.1f" % [
		Engine.get_frames_per_second(),field.get_tree().get_node_count_in_group("enemies"),
		field.get_tree().get_node_count(),Performance.get_monitor(Performance.MEMORY_STATIC)/1048576.0,rate]


func dropdown(row, labels: Array) -> OptionButton:
	var list := OptionButton.new()
	for label in labels:
		list.add_item(label)
	UiTheme.style_button(list,false)
	UiTheme.apply_font(list,16)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(list)
	return list


func number(row, title: String, value: float, limit: int) -> SpinBox:
	UI.label(row,title,16)
	var box := SpinBox.new()
	box.max_value = limit
	box.value = value
	box.custom_minimum_size.x = 104
	row.add_child(box)
	return box


const DRILLS := {
	"shooter": ["사격 신도","조준선 옆으로 피하세요.",Vector2(-248,-44)],
	"runner": ["돌진 광신도","붉은 돌진 경로에서 벗어나세요.",Vector2(-118,128)],
	"bomber": ["폭격 사제","포물선 끝의 착탄 원을 피하세요.",Vector2(260,-84)],
	"kamikaze": ["자폭 신도","폭발 전에 처치하거나 물러나세요.",Vector2(48,43)],
	"puller": ["견인 사제","보라색 범위 밖으로 빠져나가세요.",Vector2(194,132)],
}


func threat_menu(field) -> void:
	if not Loadout.admin or not field.p.lab or Loadout.practice.is_empty():
		return
	var body = field.open("사격장  /  공격 연습",720)
	UI.label(body,"무적 상태로 공격을 관찰합니다. 다시 선택하면 먼저 소환한 적과 탄환이 사라집니다.",16,UiTheme.C_MUTED,true)
	for kind in DRILLS:
		var row := UI.row(body)
		var info: Array = DRILLS[kind]
		var btn := UI.button(row,info[0],_practice.bind(field,[kind]))
		btn.name = "Practice_" + kind
		btn.custom_minimum_size = Vector2(210,56)
		btn.icon = preload("res://scripts/sun_art.gd").monster(kind)
		btn.add_theme_constant_override("icon_max_width",44)
		btn.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		UI.label(row,info[1],17,UiTheme.C_TEXT)
	var actions := UI.row(body)
	UI.button(actions,"모두 소환",_practice.bind(field,DRILLS.keys()),true).name = "PracticeAll"
	UI.button(actions,"소환 해제",_practice.bind(field,[])).name = "PracticeClear"


func _practice(field, kinds: Array) -> void:
	var p = field.p
	if not Loadout.admin or not p.lab or Loadout.practice.is_empty():
		return
	for group in ["practice_threat","enemy_flights"]:
		for node in field.get_tree().get_nodes_in_group(group):
			node.queue_free()
	for kind in kinds:
		var offset: Vector2 = DRILLS[kind][2]
		var pos: Vector2 = p._clamp_point_to_room(p.global_position+offset,24)
		if pos.distance_to(p.global_position) < offset.length()*0.75:
			pos = p._clamp_point_to_room(p.global_position-offset,24)
		var enemy = field.spawner._spawn_formed(pos,kind)
		enemy.add_to_group("practice_threat")
		enemy._dash_cd = 0.0
		enemy._pull_cd = 0.0
		enemy._fire_cd = 0.0
	field.close()


func show_tools(field) -> void:
	if not Loadout.test_controls() or not Loadout.lab_config.is_empty() or (not Game.running and not field.panel.visible):
		return
	var body = field.open("개발자 도구    /    기록 및 해금 제외",846)
	var p = field.p
	var battle = field.battle
	var list := UI.scroll(body,462)
	var row := UI.row(list)
	var weapons := WeaponCatalog.pickable_ids().filter(func(id): return id not in p.equipped_weapon_ids())
	if not weapons.is_empty():
		var weapon := dropdown(row,weapons.map(func(id): return WeaponCatalog.get_by_id(id).name))
		UI.button(row,"무기 장착",func():
			p._equip_run_weapon(weapons[weapon.selected],true)
			p.stats_changed.emit()
			show_tools(field))
	var traits := AugmentCatalog.LabCards.cards.values().filter(func(d): return d.get("weapon","")==p.weapon_id and d.kind=="augment")
	if not traits.is_empty():
		var choice := dropdown(row,traits.map(func(d): return d.tier+"  ·  "+d.name))
		UI.button(row,"특성 적용",func():
			var selected = traits[choice.selected]
			var old := ""
			for id in p.augments:
				if AugmentCatalog.get_by_id(id).tier == selected.tier:
					old = id
			field.replace_trait(selected.id,old)
			field.close())
	UI.label(list,"현재 장비    /    "+WeaponCatalog.get_by_id(p.weapon_id).name+"    ·    같은 등급의 특성은 교체됩니다.",15,UiTheme.C_MUTED,true)
	row = UI.row(list)
	var level := number(row,"레벨",p.level,999)
	level.min_value = 1
	var seconds := number(row,"경과 시간 (초)",Game.elapsed,99999)
	UI.button(row,"적용",func():
		p.level = int(level.value)
		p.xp = 0
		p.xp_to_next = WorldWrap.xp_required(p.level, Loadout.is_normal_run())
		p.stats_changed.emit()
		if not Game.boss_phase:
			Game.elapsed = seconds.value
			Game.time_changed.emit(Game.elapsed)
			Game.book.stats.timeline.clear()
			samples.clear()
		field.close())
	seconds.editable = not Game.boss_phase
	UI.button(row,"체력 회복",func(): p.heal(p.max_hp))
	row = UI.row(list)
	var kind := dropdown(row,TYPES.values())
	var rank := dropdown(row,["일반","정예"])
	var count := number(row,"수량",10,200)
	count.min_value = 1
	UI.button(row,"적 소환",func():
		for i in int(count.value):
			var at: Vector2 = p.position + Vector2.from_angle(i*2.4)*(200+3*(i%70))
			field.spawner._spawn_formed(field.spawner._clamp_pattern_pos(at),TYPES.keys()[kind.selected],["normal","elite"][rank.selected])
		field.close()).disabled = Game.boss_phase
	row = UI.row(list)
	var boss := dropdown(row,battle.NAMES)
	UI.button(row,"보스 소환",func():
		field.close()
		if boss.selected == 5:
			Game.force_boss_phase()
		else:
			battle.begin(boss.selected,field.spawner._clamp_pattern_pos(p.position+Vector2(255,-124)))
	).disabled = Game.boss_phase or battle.index>=0 or battle.transition>0 or not Loadout.trial.is_empty() or not Game.series.is_empty()
	UI.button(row,"장소 재활성화",func():
		for site in field.sites:
			site.remaining = 0.0
		field.close()).disabled = field.guards>0 or Game.boss_phase
	row = UI.row(list)
	UI.button(row,"충돌 판정 표시",func():
		hitboxes = not hitboxes
		field.queue_redraw()
		field.close(),hitboxes)
	UI.button(row,"애니메이션 확인",preview.bind(field))
	UI.button(row,"조절판 숨기기" if field.hud.tuning_visible else "조절판 표시",func():
		field.hud.tuning_visible = not field.hud.tuning_visible
		field.close())
	UI.label(list,"F6  적 50명 추가    ·    F7  60초 경과    ·    F8  개발자 도구",15,UiTheme.C_MUTED,true)


func preview(field) -> void:
	var body = field.open("애니메이션 미리보기",720)
	var keys: Array = Bank.config.actors.keys().filter(func(key): return Bank.frames(key)!=null)
	if keys.is_empty():
		UI.label(body,"등록된 시트가 없어 기본 외형을 사용합니다. data/sprite_sheets.json에 시트를 등록한 뒤 다시 실행하세요.",17,UiTheme.C_MUTED,true)
	else:
		var row := UI.row(body)
		var actor := dropdown(row,keys)
		var clip := dropdown(row,[])
		var view := Control.new()
		view.custom_minimum_size.y = 220
		view.clip_contents = true
		body.add_child(view)
		var sprite := AnimatedSprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		view.add_child(sprite)
		view.resized.connect(func(): sprite.position = view.size*0.5)
		var play := func(idx):
			sprite.stop()
			sprite.play(clip.get_item_text(idx))
		var load_sheet := func(idx):
			sprite.sprite_frames = Bank.frames(keys[idx])
			var cell := Bank.vec(Bank.config.actors[keys[idx]].cell)
			sprite.scale = Vector2.ONE*minf(4,200/maxf(cell.x,cell.y))
			clip.clear()
			for key in sprite.sprite_frames.get_animation_names():
				clip.add_item(key)
			play.call(0)
		actor.item_selected.connect(load_sheet)
		clip.item_selected.connect(play)
		load_sheet.call(0)
		UI.button(row,"재생",func(): play.call(clip.selected))
		UI.button(row,"좌우 반전",func(): sprite.flip_h = not sprite.flip_h)
	UI.button(body,"개발자 도구",show_tools.bind(field))


func draw_shapes(field: Node2D) -> void:
	var actors := field.get_tree().get_nodes_in_group("enemies")
	actors.append(field.p)
	for actor in actors:
		for shape in actor.get_children():
			if shape is CollisionShape2D and shape.shape and not shape.disabled:
				field.draw_set_transform_matrix(field.global_transform.affine_inverse()*shape.global_transform)
				shape.shape.draw(field.get_canvas_item(),Color("75fff980"))
	field.draw_set_transform_matrix(Transform2D.IDENTITY)
