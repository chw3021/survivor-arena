extends HBoxContainer
## 자세가 바뀌어도 두 역할의 위치를 고정한다. Q 입력만 무기 배치를 뒤집는다.
var p
var _roles := []
var _key: Label
var _last := ""
var _ready_box: StyleBox
var _standby_box: StyleBox
var _event: Label
var _refresh := 0.0


func setup(player) -> void:
	p = player
	name = "ArsenalBar"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	grow_horizontal = Control.GROW_DIRECTION_BOTH
	offset_left = -251
	offset_right = 251
	offset_top = -48
	offset_bottom = -9
	add_theme_constant_override("separation",6)
	_ready_box = UiTheme.pixel_box(Color("462529f5"),Color("ffbe5f"),9,4)
	_standby_box = UiTheme.pixel_box(Color("20172aeb"),Color("775170"),9,4)
	_roles.append(_role())
	_key = Label.new()
	_key.custom_minimum_size.x = 45
	_key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_key.add_theme_constant_override("outline_size",5)
	UiTheme.apply_font(_key,16,Color("ffeca4"),"semibold")
	add_child(_key)
	_roles.append(_role())
	_event = Label.new()
	_event.name = "ArsenalEffect"
	get_parent().add_child(_event)
	_event.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_event.offset_left = -160
	_event.offset_right = 160
	_event.offset_top = -111
	_event.offset_bottom = -86
	_event.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event.add_theme_constant_override("outline_size",6)
	UiTheme.apply_font(_event,17,Color("ffe6a8"),"semibold")
	_event.hide()
	hide()


func _role() -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 222
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation",6)
	panel.add_child(line)
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(36,27)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	line.add_child(icon)
	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(title)
	var ammo := Label.new()
	ammo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_font(ammo,15,Color("ffc57c"),"semibold")
	line.add_child(ammo)
	return {"panel":panel,"title":title,"icon":icon,"ammo":ammo}


func _process(delta: float) -> void:
	visible = Game.running and p.alive and not p.choosing_passive and p.weapons_picked_count > 0
	var warn: bool = Loadout.trial == "march" and p.still_time >= 0.75
	_event.visible = visible and (warn or p.lab.tag_until > p.lab.now)
	if not visible:
		return
	if _event.visible:
		_event.text = "이동하세요  ·  정지 피해" if warn else p.lab.tag
	var signature := "%s/%s/%s" % [p.lab.role_id(false),p.lab.role_id(true),p.lab.moving]
	_refresh -= delta
	if _refresh > 0.0 and signature == _last:
		return
	_refresh = 0.05
	for i in 2:
		var part: Dictionary = _roles[i]
		var id: String = p.lab.role_id(i == 1)
		var active: bool = (i == 1) == p.lab.moving
		var gun = p if id == p.weapon_id else p.weapon_bags[id]
		var left: float = gun.reload_left
		part.ammo.text = "%.1f초" % left if left > 0 else "%d / %d" % [gun.ammo_left,p.weapon_bags[id].capacity]
		if signature != _last:
			part.panel.add_theme_stylebox_override("panel",_ready_box if active else _standby_box)
			part.icon.texture = AugmentCatalog.icon_texture("weapon:"+id)
			part.title.text = ("정지  " if i == 0 else "이동  ") + WeaponCatalog.get_by_id(id).name
			part.panel.modulate = Color.WHITE if active else Color("c2b8c8")
			UiTheme.apply_font(part.title,15,Color("fff0c2") if active else Color("e0d8de"),"semibold")
	if signature != _last:
		var key := "교체" if p._touch_controls() != null else Loadout.key_name("weapon_next")
		_key.text = "공유" if p.weapons_picked_count == 1 else "‹ %s ›" % key
	_last = signature
