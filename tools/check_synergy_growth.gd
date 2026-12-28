extends SceneTree
## 실제 보상 대기열, 카드 선택, 무기별 강화 및 전투 내 한도를 검사한다.
const Catalog := preload("res://scripts/synergy_catalog.gd")
var game
var loadout
var p
var hud


class Hit extends RefCounted:
	var rank := "normal"


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(45.0,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("run")


func link(rank: String) -> void:
	p._try_switch_weapon()
	var enemy := Hit.new()
	enemy.rank = rank
	var s = p.synergy
	var fx := int(Catalog.pair(s.last_source,p.weapon_id).id)
	var shot := {"turn":s.turn,"g":s.grade(),"wid":p.weapon_id}
	s._success(shot,fx,enemy)
	var points: int = s.link_xp
	var queued: int = p._pending_passive_picks
	s._success(shot,fx,enemy)
	assert(points==s.link_xp and queued==p._pending_passive_picks)


func paid(wid: String) -> void:
	var pool: Array = p._growth_pool(wid)
	assert(not pool.is_empty())
	p._grant_offer_card(pool[0])


func claim() -> void:
	var target: String = p.growth_target()
	var other: String = p.weapon_slot_id(1) if target==p.weapon_slot_id(0) else p.weapon_slot_id(0)
	var before: int = p.weapon_upgrade_count(target)
	var other_before: int = p.weapon_upgrade_count(other)
	var lv: int = p.level
	assert(p._offer_kinds[0]=="synergy")
	p._offer_passive_choice_if_needed()
	assert(p.choosing_passive and not game.running and p.peek_offer_title().contains("무료 강화"))
	assert(not game.book.suspend(current_scene))
	assert(p.can_reroll_offer() and p.reroll_offer() and not p.can_reroll_offer())
	p.apply_passive("auto_mine")
	assert(p.choosing_passive and not p.has_support("auto_mine"))
	var options: Array = p.peek_offer_options()
	assert(not options.is_empty() and options.size()<=3)
	for id in options:
		var card := AugmentCatalog.get_by_id(id)
		if before%4==0:
			assert(card.kind=="augment" and card.weapon==target and card.tier==AugmentCatalog.BANDS[before/4])
		else:
			assert(card.kind=="stat" and card.weapon_target==target)
	assert(hud.passive_select.visible)
	hud._select_card(0)
	assert(p.weapon_upgrade_count(target)==before+1 and p.weapon_upgrade_count(other)==other_before)
	assert(p.level==lv and p._pending_levels.is_empty() and not p.choosing_passive)


func run():
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	loadout.options.autosave = false
	loadout.options.motion = false
	loadout.completed.assign(loadout.TRIALS.keys())
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 5: await process_frame
	p = current_scene.player
	hud = current_scene.hud
	p.apply_passive("weapon:shotgun")
	hud.passive_select.hide()
	assert(p.synergy.growth_limit()==0)
	p._grant_offer_card("weapon:assault_rifle")
	var s = p.synergy
	assert(s.growth_limit()==2 and s.link_xp==0 and s.growth_level==0)
	loadout.practice = "shotgun"
	link("boss")
	assert(s.link_xp==0 and s.previous_link=="")
	loadout.practice = ""
	link("normal")
	assert(s.link_xp==1)
	p._try_switch_weapon() # 중간에 실패한 교체는 마지막 성공 방향을 바꾸지 않는다.
	link("elite")
	assert(s.link_xp==3 and s.growth_level==0)
	link("boss")
	assert(s.link_xp==7 and s.growth_level==1 and p._pending_passive_picks==1)
	assert(p.growth_target()==s.last_source)
	claim()
	assert(s.growth_limit()==2)
	link("boss")
	assert(s.link_xp==11 and s.growth_level==2)
	claim()
	assert(p.weapon_upgrade_count("shotgun")==1 and p.weapon_upgrade_count("assault_rifle")==1)
	for i in 5: link("boss")
	assert(s.link_xp==17 and s.growth_level==2 and p._pending_passive_picks==0)
	hud._refresh_link_growth()
	assert(hud._link_growth.visible and hud._link_caption.text.contains("주무기 강화 필요"))
	paid("assault_rifle")
	assert(s.growth_limit()==3 and p._pending_passive_picks==0)
	hud._refresh_link_growth()
	assert(hud._link_caption.text.contains("연계 성공 시 강화"))
	link("normal")
	assert(p.growth_target()=="shotgun")
	claim()
	for i in 10:
		paid("assault_rifle")
		for j in 4:
			if p._pending_passive_picks: break
			link("boss")
		claim()
	assert(s.growth_level==13 and s.growth_complete())
	assert(p.weapon_upgrade_count("shotgun")==12 and p.weapon_upgrade_count("assault_rifle")==12)
	for i in 3: link("boss")
	assert(p._pending_passive_picks==0)
	assert(p.passives.is_empty() and p.level==1)
	await check_queue()
	print("Link XP, mixed offers, duplicate prevention, card budget, rerolls and max growth PASS")
	quit(0)


func check_queue():
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	for i in 5: await process_frame
	p = current_scene.player
	hud = current_scene.hud
	p.apply_passive("weapon:shotgun")
	hud.passive_select.hide()
	p._grant_offer_card("weapon:assault_rifle")
	assert(p.synergy.link_xp==0 and p.synergy.growth_level==0)
	link("boss")
	link("boss")
	p._absorb_xp(p.xp_to_next)
	assert(p._offer_kinds==["synergy","level"] and p._pending_levels==[2])
	p._offer_passive_choice_if_needed()
	hud._select_card(0)
	assert(p._pending_levels==[2] and p._pending_passive_picks==1)
	await process_frame
	assert(p.choosing_passive and p._active_offer_kind=="level")
	hud._select_card(0)
	assert(p._pending_levels.is_empty() and p.level==2 and game.running)
	loadout.trial = "fortune"
	link("boss")
	var target: String = p.growth_target()
	var before: int = p.weapon_upgrade_count(target)
	p._offer_passive_choice_if_needed()
	assert(p.weapon_upgrade_count(target)==before+1 and game.running)
	assert(p.level==2 and p._pending_passive_picks==0 and not p.choosing_passive)
	loadout.trial = ""
