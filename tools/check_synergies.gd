extends SceneTree
## 28개 조합, 실제 발사·충돌, 직업별 판정과 도감을 별도 사용자 폴더에서 검증한다.
const C := preload("res://scripts/synergy_catalog.gd")
var game
var p
var s


func _initialize() -> void:
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	create_timer(100,true,false,true).timeout.connect(func(): quit(1))
	call_deferred("run")


func pair(a: String,b: String) -> void:
	if current_scene:
		current_scene.free()
	game.reset()
	var scene := Node2D.new()
	root.add_child(scene)
	current_scene = scene
	p = load("res://scenes/player.tscn").instantiate()
	scene.add_child(p)
	p.set_physics_process(false)
	p._equip_run_weapon(a)
	s = p.synergy
	assert(not s.equipped())
	p._equip_run_weapon(b)
	assert(s.key() == C.pair(a,b).key and s.grade() == 0)
	assert(s.activations == 0)
	assert(p.weapon_id == b)


func enemy(x: float, health := 1000.0):
	var e = load("res://scenes/enemy.tscn").instantiate()
	e.position = Vector2(x,0)
	e.max_hp = health
	e.target = p
	current_scene.add_child(e)
	e.set_physics_process(false)
	return e


func hit(e,damage := 10.0):
	var w: Dictionary = p._current_weapon()
	w.crit_chance = 0
	s.begin(w,Vector2.RIGHT)
	p._deal_weapon_hit(e,damage,0,false,0.0,w)


func run():
	game = root.get_node("Game")
	var loadout = root.get_node("Loadout")
	loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.autosave = false
	game.book.synergies.clear()
	var ids := WeaponCatalog.pickable_ids()
	assert(ids.size()==8 and C.data.combos.size()==6)
	var count := 0
	for a in ids:
		assert(C.pair(a,a).is_empty())
		for b in ids:
			if a >= b:
				continue
			count += 1
			pair(a,b)
			assert(C.pair(b,a) == C.pair(a,b))
			assert(s.key() in game.book.synergies)
			p.meta_completed_bands = 2
			p.weapon_bags[a].meta_completed = 1
			assert(s.grade()==1)
			p.weapon_bags[a].meta_completed = 2
			s.tick(0.1)
			assert(s.grade()==2 and game.book.synergies[s.key()].grade==2)
			var role: String = s.key()
			p._try_switch_weapon()
			assert(s.key()==role and s.grade()==2)
	assert(count == 28 and game.book.synergies.size()==6)
	assert(not game.book.stats.has("joints"))
	assert(game.book.save_history())
	assert(load("res://scripts/run_book.gd").new().synergies==game.book.synergies)
	# 연막 경계를 떠나도 안에서 쏜 탄환은 치명타. 쿨 중 교체로 연막을 옮길 수 없다.
	pair("pierce_pistol","sniper")
	p._try_switch_weapon()
	assert(s.in_smoke())
	var victim = enemy(95)
	var fired: Dictionary = p._current_weapon()
	s.begin(fired,Vector2.RIGHT)
	fired.crit_chance = 0.0
	p.position.x += C.SMOKE_RADIUS+10
	assert(not s.in_smoke())
	p._deal_weapon_hit(victim,10.0,0,false,0.0,fired)
	assert(is_equal_approx(victim.hp,982.5))
	hit(victim)
	assert(is_equal_approx(victim.hp,972.5))
	p._try_switch_weapon()
	assert(not s.in_smoke() and s.activations==1)
	s.tick(C.SMOKE_CD)
	p._try_switch_weapon()
	assert(s.in_smoke() and s.activations==2)
	# 기존 처치는 이월되지 않는다. 광란은 진행 중인 장전도 취소한다.
	pair("shotgun","assault_rifle")
	p._start_reload(1.0)
	game.kills += C.RAGE_KILLS-1
	s.tick(0.1)
	assert(not s.raging())
	game.add_kill()
	s.tick(0.1)
	assert(s.raging() and p.reload_left==0 and s.attack_rate()>1)
	var rounds: int = p.ammo_left
	p._attack(Vector2.RIGHT)
	assert(p.ammo_left == rounds)
	p._try_switch_weapon()
	rounds = p.ammo_left
	p._attack(Vector2.RIGHT)
	assert(p.ammo_left == rounds)
	s.tick(C.RAGE_TIME)
	p._attack(Vector2.RIGHT)
	assert(not s.raging() and p.ammo_left==rounds-1)
	pair("emp_launcher","grenade_launcher")
	var near = enemy(70,1)
	var far = enemy(C.NUKE_RADIUS+10)
	game.kills += C.NUKE_KILLS+2
	s.tick(0.1)
	assert(near.hp==0 and far.hp==far.max_hp and s.activations==1)
	s.tick(0.1)
	assert(s.kills==2)
	await process_frame
	# 일반/보스 20% 경계. 폭발로 처형 가능 체력이 되어도 연쇄 처형은 없다.
	pair("shotgun","pierce_pistol")
	victim = enemy(100)
	victim.rank = "boss"
	victim.hp = 211
	near = enemy(115)
	near.hp = 201
	hit(victim)
	assert(victim.hp == 201)
	hit(victim,1.0)
	assert(victim.hp==0 and near.hp>0 and near.hp<200 and s.activations==1)
	assert(near._link_mark.visible)
	await process_frame
	# 레이저는 시간 단위가 아닌 한 발당 한 번, 관통해도 1중첩이다.
	pair("grenade_launcher","taser")
	enemy(70)
	enemy(90)
	s.stacks = 24
	p._attack(Vector2.RIGHT)
	assert(s.stacks==25)
	p._attack(Vector2.LEFT)
	assert(s.stacks==15)
	p._try_switch_weapon()
	p.augments.gl_spread = 1
	p._attack(Vector2.RIGHT)
	for frame in 110: await physics_frame
	assert(s.stacks==16,str(s.stacks))
	p._attack(Vector2.LEFT)
	for frame in 110: await physics_frame
	assert(s.stacks==6,str(s.stacks))
	pair("emp_launcher","pierce_pistol")
	enemy(85)
	await physics_frame
	s.stacks = 50
	p._attack(Vector2.RIGHT)
	p._try_switch_weapon()
	for frame in 90: await physics_frame
	assert(s.stacks==50)
	p._attack(Vector2.LEFT)
	for frame in 110: await physics_frame
	assert(s.stacks==40)
	p._attack(Vector2.RIGHT)
	for frame in 110: await physics_frame
	assert(s.stacks==41)
	# 대시 첫 폭발과 마지막 폭발이 겹쳐도 피해는 한 번만 적용.
	pair("shotgun","grenade_launcher")
	victim = enemy(40)
	far = enemy(142)
	p.facing = Vector2.RIGHT
	p._try_dash()
	for i in 16:
		p._tick_timers(1.0/60)
		if p.dash_left>0:
			p.position.x += 9
			s.dash_step(false)
	var dmg := C.damage("bulldozer",0,p.level)
	assert(is_equal_approx(victim.hp,1000-dmg) and is_equal_approx(far.hp,1000-dmg))
	assert(is_equal_approx(game.book.stats.damage.synergy,dmg*2))
	for id in C.DAMAGE:
		assert(C.damage(id,1,10)>C.damage(id,1,1))
		assert(C.damage(id,2,10)>C.damage(id,1,10))
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	current_scene._open_synergies()
	await process_frame
	var guide = current_scene._selection.find_child("SynergyGuide",true,false)
	assert(guide.buttons.size()==9)
	for id in C.data.combos:
		guide._select(id)
		await process_frame
	assert(root.get_visible_rect().encloses(guide.get_global_rect()))
	guide._equip()
	assert(loadout.reward_name(loadout.epithet)=="칭호 · 연계의 달인")
	print("SYNERGY PASS: 28 pairs, 6 passives, UI, discovery")
	quit(0)
