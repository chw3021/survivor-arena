extends "res://tools/check_arsenal.gd"
## 같은 60Hz 물리 전장에서 매 표본마다 새 플레이어와 불사 표적을 만든다.
const LAYOUTS := {
	"near":[Vector2(0,-50)],
	"mid":[Vector2(0,-100)],
	"group":[Vector2(0,-60),Vector2(0,-99),Vector2(-34,-80),Vector2(34,-80)],
}
var player_scene: PackedScene
var target_scene: PackedScene
var seconds: int
var trial_seed: int


func time_limit() -> float:
	return 2000000.0


func test() -> void:
	game = root.get_node("Game")
	loadout = root.get_node("Loadout")
	cards = load("res://scripts/arsenal/catalog.gd")
	player_scene = load("res://scenes/player.tscn")
	target_scene = load("res://scenes/enemy.tscn")
	loadout.set_admin(true)
	loadout.trial = ""
	loadout.options.guide = false
	loadout.options.motion = false
	loadout.options.flash = false
	loadout.options.low = true
	loadout.numbers = 0
	root.get_node("Vfx").quiet = true
	root.get_node("Sfx").volume_master = 0
	var args := OS.get_cmdline_user_args()
	var shard := int(args[0])
	var shards := int(args[1])
	seconds = int(args[2])
	trial_seed = int(args[3])
	var path := args[4]
	var file := FileAccess.open(path,FileAccess.WRITE)
	assert(file and Engine.physics_ticks_per_second == 60)
	var serial := 0
	var total := 0
	var start := Time.get_ticks_msec()
	if args.size() > 5 and args[5] == "pairs":
		var builds: Dictionary = load("res://scripts/arsenal/selector.gd").DEFAULTS
		for wid in cards.WEAPONS:
			for other in cards.WEAPONS:
				if wid == other:
					continue
				serial += 1
				if (serial-1)%shards != shard:
					continue
				for scenario in LAYOUTS:
					var damage := await sample(wid,builds[wid],scenario,false,other,builds[other])
					file.store_line(JSON.stringify({"rest":wid,"move":other,"scenario":scenario,"dps":damage/seconds}))
				total += 1
		file.close()
		print("DONE %d %dms" % [total,Time.get_ticks_msec()-start])
		quit()
		return
	for wid in cards.WEAPONS:
		if args.size() > 6 and not args[6].is_empty() and args[6] != wid:
			continue
		var options := []
		for tier in cards.BANDS:
			var ids: Array = cards.pool(wid,tier,"",loadout.has_reward)
			ids.push_front("")
			options.append(ids)
		for silver in options[0]:
			for gold in options[1]:
				for prism in options[2]:
					serial += 1
					if (serial-1)%shards != shard:
						continue
					var build := [silver,gold,prism]
					var labels := []
					for id in build:
						labels.append(cards.cards[id].name if id != "" else "")
					for scenario in LAYOUTS:
						var fixed := await sample(wid,build,scenario,false)
						var mobile := await sample(wid,build,scenario,true)
						file.store_line(JSON.stringify({"weapon":wid,"name":WeaponCatalog.get_by_id(wid).name,
							"cards":build,"labels":labels,"scenario":scenario,"damage":[fixed,mobile]}))
					total += 1
					if total%10 == 0:
						file.flush()
						print("SAMPLE %d %s %dms" % [total,wid,Time.get_ticks_msec()-start])
	file.close()
	print("DONE %d %dms" % [total,Time.get_ticks_msec()-start])
	quit()


func sample(wid: String, build: Array, scenario: String, moving: bool, other := "", secondary := []) -> float:
	loadout.practice = wid
	loadout.lab_config = {"weapons":[wid],"mode":"range","build":{wid:build}}
	if other != "":
		loadout.lab_config.weapons.append(other)
		loadout.lab_config.build[other] = secondary
	game.reset()
	var field := Node2D.new()
	root.add_child(field)
	current_scene = field
	p = player_scene.instantiate()
	p.enable_arsenal()
	field.add_child(p)
	p.set_physics_process(false)
	p.god_mode = true
	p.lab.growth.start()
	for id in build + secondary:
		assert(id == "" or p._has_weapon_aug(id))
	for offset in LAYOUTS[scenario]:
		var enemy = target_scene.instantiate()
		field.add_child(enemy)
		enemy.setup(p,1.0,"elite","bruiser")
		enemy.dummy = true
		enemy.position = offset
	p.position = Vector2.ZERO
	var step := 1.0/Engine.physics_ticks_per_second
	var strength := 1.0 if moving else 0.0
	p.lab.move_input = Vector2.RIGHT*strength
	for i in 10:
		await physics_frame
		p._tick_timers(step)
		p.lab.stance(step,strength,false)
	assert(p.lab.moving == moving)
	seed(trial_seed)
	for i in seconds*Engine.physics_ticks_per_second:
		await physics_frame
		if other != "":
			strength = 0.0 if i%(4*Engine.physics_ticks_per_second) < 2*Engine.physics_ticks_per_second else 1.0
			p.lab.move_input = Vector2.RIGHT*strength
		p.position = Vector2.ZERO
		p._tick_timers(step)
		p.synergy.tick(step)
		p.lab.stance(step,strength,false)
		var count: int = p.attack_count
		p.lab.trigger(step,true,Vector2.UP)
		if p.weapon_id == GL and p.attack_count != count and p.lab.grenades.uses_cursor():
			p.lab.grenades.live.back().end = LAYOUTS[scenario][0]
	var damage: float = game.book.stats.damage.get(wid,0.0)
	if other != "":
		var mobile: float = game.book.stats.damage.get(other,0.0)
		assert(damage > 0.0 and mobile > 0.0, wid + "/" + other)
		damage += mobile
	assert(p.attack_count > 0 and is_finite(damage))
	current_scene = null
	field.queue_free()
	await process_frame
	await physics_frame
	return damage
