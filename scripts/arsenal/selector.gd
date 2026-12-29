extends VBoxContainer

const Cards := preload("res://scripts/arsenal/catalog.gd")
const UI := preload("res://scripts/ledger_ui.gd")
const MODES := ["growth", "custom", "range"]
const HEADINGS := ["정지  ·  주무기", "이동  ·  보조무기"]
const DEFAULTS := {
	"assault_rifle":["lab:ar_mp5","lab:ar_opening","lab:mg_storm"],
	"sniper":["lab:sn_antimater","lab:sn_ap","lab:sn_pierce_all"],
	"taser":["lab:lz_repeater","lab:lz_homing","lab:lz_split"],
	"emp_launcher":["lab:emp_focus","lab:emp_pulse","lab:emp_recover"],
	"pierce_pistol":["lab:pp_magnum","lab:pp_ricochet","lab:pp_last_round"],
	"shotgun":["lab:sg_double","lab:sg_explosive","lab:sg_dragon"],
	"flamethrower":["lab:ft_embers","lab:ft_blast","lab:ft_protocol"],
	"grenade_launcher":["lab:gl_delay","lab:gl_belt","lab:gl_spread"],
}
var _launch: Callable
var _mode := "growth"
var _trial := ""
var _weapons := ["shotgun","flamethrower"]
var _chosen := DEFAULTS.duplicate(true)
var _columns: HBoxContainer
var _description: Label
var _difficulty: OptionButton
var _mode_buttons := []
var _start: Button


func setup(launch: Callable, active: Dictionary = {}) -> void:
	name = "LabSelector"
	_launch = launch
	add_theme_constant_override("separation", 12)
	var line := UI.row(self)
	for i in MODES.size():
		var btn := UI.button(line, ["실전 성장", "자유 조합", "사격장"][i], _select_mode.bind(i))
		btn.name = MODES[i]
		btn.custom_minimum_size.x = 140
		_mode_buttons.append(btn)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(spacer)
	UI.label(line, "난이도", 16)
	_difficulty = _dropdown(line, "Difficulty", 224)
	for id in [""] + Loadout.ASCENSIONS + Loadout.CHALLENGES:
		var locked: bool = id != "" and not Loadout.can_enter(id)
		_add(_difficulty, ("기본" if id == "" else Loadout.TRIALS[id].title) + ("  ·  잠김" if locked else ""), id, locked)
	_difficulty.item_selected.connect(_select_trial)
	_description = UI.label(self, "", 16, UiTheme.C_ACCENT, true)
	_description.custom_minimum_size.y = 28
	_columns = UI.row(self)
	_columns.add_theme_constant_override("separation", 16)
	var bottom := UI.row(self)
	var tips := UI.column(bottom, 4)
	UI.label(tips, "사격을 유지하며 이동하거나 멈추세요.   %s / RB   두 무기의 역할 교체" % Loadout.key_name("weapon_next"), 16)
	UI.label(tips, "실험실에서 무기 8종을 모두 체험할 수 있습니다. 전투 기록과 저장은 남지 않습니다.", 14, UiTheme.C_MUTED)
	_start = UI.button(bottom, "", _start_run)
	_start.name = "StartLab"
	_start.custom_minimum_size = Vector2(215, 50)
	UiTheme.style_cta_button(_start)
	if active.is_empty():
		_select_mode(0)
	else:
		_weapons = [active.weapons[0],active.weapons[1] if active.weapons.size() == 2 else ""]
		for wid in active.build:
			_chosen[wid] = active.build[wid].duplicate()
		line.hide()
		_select_mode(2)


func _dropdown(parent: Control, key: String, width: int) -> OptionButton:
	var box := OptionButton.new()
	box.name = key
	box.custom_minimum_size = Vector2(width, 38)
	box.fit_to_longest_item = false
	UiTheme.style_button(box)
	parent.add_child(box)
	box.get_popup().add_theme_font_size_override("font_size", 18)
	box.get_popup().add_theme_constant_override("v_separation", 12)
	return box


func _add(box: OptionButton, caption: String, id: String, locked := false) -> void:
	box.add_item(caption)
	box.set_item_metadata(box.item_count - 1, id)
	box.set_item_disabled(box.item_count - 1, locked)


func _select_trial(idx: int) -> void:
	_trial = _difficulty.get_item_metadata(idx)
	_refresh()


func _select_mode(idx: int) -> void:
	_mode = MODES[idx]
	for i in _mode_buttons.size():
		UiTheme.style_button(_mode_buttons[i], i == idx)
	_difficulty.disabled = _mode == "range"
	if _difficulty.disabled:
		_difficulty.select(0)
		_trial = ""
	_refresh()


func _refresh() -> void:
	for child in _columns.get_children():
		_columns.remove_child(child)
		child.queue_free()
	_start.text = "사격장 입장" if _mode == "range" else "실험 전투 시작"
	_description.text = {
		"growth":"실버는 시작할 때 또는 10초 뒤 선택합니다. 골드는 1:30 · 2:30, 프리즘은 4:00 · 5:30에 열립니다.",
		"custom":"조합을 직접 골라 실전에서 시험하세요. 비워 둔 등급은 해당 전투에서 적용되지 않습니다.",
		"range":"불사 표적 4개로 거리와 화력을 비교하세요. 사격 중에도 ‘조합 변경’으로 다시 고를 수 있습니다.",
	}[_mode]
	if _trial in Loadout.CHALLENGES:
		_description.text = Loadout.TRIALS[_trial].rule + ("   ·   5분 전투에 맞춰 강화 시각이 절반으로 줄어듭니다." if _mode == "growth" else "")
	for slot in 2:
		_column(slot)


func _column(slot: int) -> void:
	var panel := PanelContainer.new()
	panel.name = "Slot%d" % slot
	UiTheme.apply_slot(panel, slot == 0)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.custom_minimum_size = Vector2(475, 340)
	_columns.add_child(panel)
	var col := UI.column(panel, 7)
	var head := UI.row(col)
	UI.label(head, HEADINGS[slot], 19, UiTheme.C_ACCENT).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var box := _dropdown(head, "Weapon", 214)
	var wid: String = "" if slot == 1 and _trial == "solo" else _weapons[slot]
	for id in Cards.WEAPONS:
		_add(box, WeaponCatalog.get_by_id(id).name, id)
		if id == wid:
			box.select(box.item_count-1)
	if slot == 1:
		_add(box, "한 자루로 시작" if _mode == "growth" and _trial != "solo" else "한 자루만 사용", "")
		if wid.is_empty():
			box.select(box.item_count-1)
		box.disabled = _trial == "solo"
	box.item_selected.connect(_change_weapon.bind(slot,box))
	if wid.is_empty():
		UI.label(col, "첫 무기의 이동 사격을 사용합니다. 탄창은 정지 사격과 공유합니다.", 17, UiTheme.C_TEXT, true)
		if _mode == "growth" and _trial != "solo":
			UI.label(col, "레벨업 때 두 번째 총을 고를 수 있습니다.", 16, UiTheme.C_ACCENT)
		return
	var summary := UI.row(col)
	var icon := TextureRect.new()
	icon.custom_minimum_size = Vector2(81, 62)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.texture_filter = TEXTURE_FILTER_NEAREST
	icon.texture = AugmentCatalog.icon_texture("weapon:" + wid)
	summary.add_child(icon)
	var ability := UI.label(summary, Cards.INNATE[wid], 16, UiTheme.C_TEXT, true)
	ability.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(HSeparator.new())
	if _mode == "growth":
		for side in 2:
			var row := UI.row(col)
			UI.label(row, ["정지","이동"][side], 16, UiTheme.C_ACCENT if slot == side else UiTheme.C_MUTED)
			UI.label(row, Cards.STANCE[wid][side], 16)
		UI.label(col, "실버  ·  발사 방식", 16, AugmentCatalog.band_star_color("silver"))
		var names := []
		for id in Cards.pool(wid,"silver",_trial,Loadout.has_reward):
			names.append(Cards.cards[id].name)
		UI.label(col, "  /  ".join(names), 15 if names.size() > 4 else 16, UiTheme.C_TEXT, true)
		UI.label(col, "골드   연계 기능     →     프리즘   최종 개조", 15, UiTheme.C_MUTED)
		return
	for k in 3:
		var bar := UI.row(col)
		var tier: String = Cards.BANDS[k]
		UI.label(bar, AugmentCatalog.band_label(tier), 17, AugmentCatalog.band_star_color(tier)).custom_minimum_size.x = 80
		var pick := _dropdown(bar,"Band%d" % k,245)
		pick.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_add(pick,"적용 안 함","")
		for id in Cards.pool(wid,tier,_trial):
			var card: Dictionary = Cards.cards[id]
			var locked: bool = card.has("unlock") and not Loadout.has_reward(card.unlock)
			var suffix := "  ·  " + str(Loadout.TRIALS[card.unlock].title) + " 잠김" if locked else ""
			_add(pick,card.name+suffix,id,locked)
			if not locked and _chosen[wid][k] == id:
				pick.select(pick.item_count-1)
		var note := UI.label(col,"",14,UiTheme.C_MUTED,true)
		note.custom_minimum_size.y = 37
		pick.item_selected.connect(_change_card.bind(pick,wid,k,note,ability))
		_change_card(pick.selected,pick,wid,k,note,ability)


func _change_card(idx: int, pick: OptionButton, wid: String, k: int, note: Label, ability: Label) -> void:
	var id: String = pick.get_item_metadata(idx)
	_chosen[wid][k] = id
	ability.text = Cards.innate(wid,_chosen[wid])
	note.text = Cards.cards[id].desc if id != "" else "이 등급을 비워 기본 성능과 비교합니다."


func _change_weapon(idx: int, slot: int, box: OptionButton) -> void:
	var wid: String = box.get_item_metadata(idx)
	if wid == _weapons[1-slot]:
		_weapons[1-slot] = _weapons[slot]
		if slot == 1 and _weapons[0].is_empty():
			_weapons[0] = wid
			wid = ""
	_weapons[slot] = wid
	_refresh()


func _start_run() -> void:
	var config := {"mode":_mode,"weapons":[],"build":{}}
	for slot in 2:
		var wid: String = _weapons[slot]
		if wid.is_empty() or (slot == 1 and _trial == "solo"):
			continue
		config.weapons.append(wid)
		if _mode != "growth":
			config.build[wid] = _chosen[wid].duplicate()
	_launch.call(config, _trial)
