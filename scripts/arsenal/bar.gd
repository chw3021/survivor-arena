extends HBoxContainer
## 좌우 사격 슬롯은 고정하고 실제 활성 슬롯만 강조한다.
var p
var _roles := []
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
	offset_left = -240
	offset_right = 240
	offset_top = -62
	offset_bottom = -9
	add_theme_constant_override("separation",6)
	_ready_box = UiTheme.pixel_box(Color("462529f5"),Color("ffbe5f"),9,4)
	_standby_box = UiTheme.pixel_box(Color("20172aeb"),Color("775170"),9,4)
	for i in 2:
		_roles.append(_role())
	modulate.a = clampf(Loadout.options.hud_alpha,0.45,1)
	_event = Label.new()
	_event.name = "ArsenalEffect"
	get_parent().add_child(_event)
	_event.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_event.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_event.offset_left = -160
	_event.offset_right = 160
	_event.offset_top = -96
	_event.offset_bottom = -68
	_event.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_event.add_theme_constant_override("outline_size",6)
	UiTheme.apply_font(_event,17,Color("ffe6a8"),"semibold")
	_event.hide()
	hide()


func _role() -> Dictionary:
	var panel := PanelContainer.new()
	panel.custom_minimum_size.x = 234
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(panel)
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override("separation",6)
	panel.add_child(line)
	var icon := TextureRect.new()
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.custom_minimum_size = Vector2(40,34)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	line.add_child(icon)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_theme_constant_override("separation",3)
	line.add_child(stack)
	var head := HBoxContainer.new()
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(head)
	var title := Label.new()
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.add_child(title)
	var ammo := Label.new()
	ammo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UiTheme.apply_font(ammo,15,Color.WHITE,"semibold")
	head.add_child(ammo)
	var gauge := ProgressBar.new()
	gauge.name = "Ammo"
	gauge.custom_minimum_size.y = 7
	gauge.step = 0.01
	gauge.show_percentage = false
	gauge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("0d0916")
	gauge.add_theme_stylebox_override("background",bg)
	var fill := StyleBoxFlat.new()
	gauge.add_theme_stylebox_override("fill",fill)
	stack.add_child(gauge)
	return {"panel":panel,"title":title,"icon":icon,"ammo":ammo,"gauge":gauge,"fill":fill}


func _process(delta: float) -> void:
	visible = Game.running and p.alive and not p.choosing_passive and p.weapons_picked_count > 0
	var warn: bool = Loadout.trial == "march" and p.still_time >= 0.75
	_event.visible = visible and (warn or p.lab.tag_until > p.lab.now)
	if not visible:
		return
	if _event.visible:
		_event.text = "이동하세요  ·  정지 피해" if warn else p.lab.tag
	var signature := "%s/%s/%d" % [p.weapon_slot_id(0), p.weapon_slot_id(1), p.active_weapon_slot]
	_refresh -= delta
	if _refresh > 0.0 and signature == _last:
		return
	_refresh = 0.05
	for i in 2:
		var part: Dictionary = _roles[i]
		var id: String = p.weapon_slot_id(i)
		var active: bool = i == p.active_weapon_slot
		if signature != _last:
			var prefix: String = "%d번" % (i + 1) if p._touch_controls() else ["좌","우"][i]
			var empty := "한 자루 도전" if Loadout.trial == "solo" else "빈 슬롯"
			part.panel.add_theme_stylebox_override("panel",_ready_box if active else _standby_box)
			part.icon.texture = null if id.is_empty() else AugmentCatalog.icon_texture("weapon:"+id)
			part.title.text = "%s   %s" % [prefix, empty if id.is_empty() else WeaponCatalog.get_by_id(id).name]
			part.panel.modulate = Color.WHITE if active else Color("ded3e0")
			UiTheme.apply_font(part.title,15,Color("fff0c2") if active else Color("e0d8de"),"semibold")
		var amount: float = 0 if id.is_empty() else p.lab.energy(id)
		var charging: bool = not id.is_empty() and p.lab.recovering(id)
		var color := Color("75efc7") if charging else (Color("ff7862") if amount < 15 else Color("ffc57c"))
		var locked: bool = p.lab.reloading(id)
		if locked:
			color = Color("ffad78")
		part.gauge.value = amount
		part.fill.bg_color = color
		part.ammo.modulate = color
		part.ammo.text = "—" if id.is_empty() else ("장전 " if locked else ("↑ " if charging else "")) + "%d%%" % floori(amount)
	_last = signature
