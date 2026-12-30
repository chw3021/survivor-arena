extends SceneTree
## Actual combat. Optional pair argument fixes only the weapon picks at their normal opportunities.
## Usage and argument selection in simulate_runs.py.
const FPS := 60
const PARTNERS := {
	"pierce_pistol":"grenade_launcher","flamethrower":"taser","shotgun":"flamethrower","assault_rifle":"emp_launcher",
	"sniper":"emp_launcher","taser":"flamethrower","emp_launcher":"assault_rifle","grenade_launcher":"pierce_pistol"
}
var fixed_second := ""
var dual := false
var next_switch := 0.0
const BLESSINGS := ["sun_quick", "sun_flare", "sun_scope", "sun_reload", "sun_heart"]
const PRIORITIES := {
	"area":["water_drone","mine_drone","oil_tank","shield"],
	"focus":["rod","frost_moon","water_drone","ember"],
	"trigger":["ember","spore_pack","shield","rod"],
	"mixed":["frost_moon","shield","rod","mine_drone"],
}
var game
var p
var stick
var strategy: String
var preferred: String
var style: String
var draft_rng: RandomNumberGenerator
var bosses := []
var trail := []
var picks := []
var snapshots := []
var rerolls := 0
var peak := 0
var reach := 0.0
var evade_warning := false


func _initialize():
	if not OS.get_user_data_dir().simplify_path().begins_with(ProjectSettings.globalize_path("res://.godot/ui-preview/")):
		quit(2)
		return
	call_deferred("run")


func score(id: String) -> int:
	var info := AugmentCatalog.get_by_id(id)
	match info.get("kind", ""):
		"blessing":
			var order := BLESSINGS.find(id)
			return 120 - order if order >= 0 else 70
		"weapon":
			if p.weapons_picked_count:
				if dual and info.weapon_id == PARTNERS[p.weapon_slot_id(0)]:
					return 115
				return 85 if dual else -20
			return 110 if info.weapon_id == preferred else 65
		"support":
			var slot: int = PRIORITIES[strategy].find(id)
			return 90 - slot if slot >= 0 else 55
		"augment":
			if info.mod == "charge":
				return -1
			if info.mod == "coat" and "emp_launcher" not in [preferred,fixed_second]:
				return -1
			if info.mod in ["coat","oil","spore","lens"]:
				return 110
			return 95 if info.weapon == p.weapon_id or (dual and info.weapon in p.weapon_slots) else -10
		"passive_augment":
			var pos: int = PRIORITIES[strategy].find(info.support)
			if pos >= 0:
				return 90 - pos
			return 75 if p.has_support(info.support) else 55
		"lab_stat":
			if id == "lab:vitality" and p.hp < p.max_hp * 0.55:
				return 92
			return 71 if info.stat_key in ["power","speed","reload"] else 48
		"lab_track":
			return 100 if info.weapon == preferred else 50
		"stat":
			if info.get("weapon_target", "") != p.weapon_id and not (dual and info.get("weapon_target", "") in p.weapon_slots):
				return 2
			return 70 if info.stat_id in ["stat_damage", "stat_aspeed", "stat_reload"] else 44
		"pstat":
			return 68 if info.stat_key in ["dmg", "cd"] else 41
		"heal":
			return 82 if p.hp < p.max_hp * 0.45 else -12
	return 0


func choose(cards: Array, _title: String) -> void:
	assert(not cards.is_empty() and p.choosing_passive)
	var pick: String = cards[0]
	if style == "random" and not picks.is_empty():
		# Same opening weapon and movement. Draw independently of the game's RNG.
		pick = cards[draft_rng.randi_range(0, cards.size() - 1)]
	else:
		for card in cards:
			if score(card) > score(pick):
				pick = card
		if p._active_offer_kind == "level" and score(pick) < 47 and p.can_reroll_offer():
			rerolls += 1
			var rolled: bool = p.reroll_offer()
			assert(rolled)
			return
	assert(pick in cards)
	if fixed_second != "":
		if p.weapons_picked_count == 0:
			pick = "weapon:"+preferred
		elif p.weapons_picked_count == 1 and cards.any(func(id): return id.begins_with("weapon:")):
			pick = "weapon:"+fixed_second
	picks.append([snappedf(game.elapsed, 0.01), p.level, p._active_offer_kind, cards.duplicate(), pick])
	if p._active_offer_kind == "chest":
		p.take_chest_card(pick)
	else:
		p.apply_passive(pick)


func chest() -> void:
	choose(p.reveal_chest(), "")


func run():
	var args := OS.get_cmdline_user_args()
	var trial_seed := int(args[0])
	preferred = args[1]
	strategy = args[2]
	style = args[3]
	if args.size() > 6:
		fixed_second = args[6]
	dual = args.size() > 5 and args[5] == "dual"
	assert(strategy in PRIORITIES and style in ["careful", "basic", "random", "precise", "scout"])
	if style == "random":
		draft_rng = RandomNumberGenerator.new()
		draft_rng.seed = trial_seed
	assert(Engine.physics_ticks_per_second == FPS)
	root.size = Vector2i(1280, 720)
	game = root.get_node("Game")
	var loadout = root.get_node("Loadout")
	if args.size() < 5 or args[4] != "fresh":
		loadout.completed.assign(loadout.TRIALS.keys())
	loadout.options.autosave = false
	loadout.options.low = true
	loadout.options.motion = false
	loadout.options.flash = false
	loadout.numbers = 0
	loadout.shake = false
	loadout.stage = "oval"
	loadout.perk = ""
	root.get_node("Sfx").volume_master = 0
	seed(trial_seed)
	change_scene_to_file("res://scenes/main.tscn")
	await scene_changed
	await process_frame
	p = current_scene.player
	assert(loadout.is_normal_run() and loadout.records_enabled() and p.lab.growth.timed and not p.god_mode and p.level == 1)
	assert(p.choosing_passive)
	print("OFFER ", JSON.stringify(p.peek_offer_options().map(func(id): return AugmentCatalog.get_by_id(id).weapon_id)))
	if style == "scout":
		quit()
		return
	var hud = current_scene.hud
	hud.process_mode = Node.PROCESS_MODE_DISABLED
	game.time_changed.disconnect(hud._refresh_text)
	game.kills_changed.disconnect(hud._refresh_text)
	game.wave_changed.disconnect(hud._refresh_text)
	p.stats_changed.disconnect(hud._refresh_all)
	p.weapon_switched.disconnect(hud._show_swap)
	p.passive_choice_offered.disconnect(hud._on_passive_choice_offered)
	for connection in p.treasure_waiting.get_connections():
		if connection.callable.get_object() == hud:
			p.treasure_waiting.disconnect(connection.callable)
	p.passive_choice_offered.connect(choose)
	p.treasure_waiting.connect(chest)
	choose(p.peek_offer_options(), "")
	stick = current_scene.get_node("TouchControls")
	stick.enabled = true
	stick.move_held = true
	game.slain.connect(func(e):
		if e.rank == "boss":
			bosses.append([e.cultist_title, snappedf(game.elapsed, 0.01)]))
	var next := 30
	var progress := -1.0
	var stalled := 0
	var shots := [0,0]
	var fired := 0
	for frame in (FPS * 780):
		shots[p.active_weapon_slot] += p.attack_count - fired
		fired = p.attack_count
		if game.cleared or not p.alive:
			break
		var t: float = game.elapsed
		stalled = stalled + 1 if t == progress else 0
		assert(stalled < FPS * 3, "stuck in a choice")
		progress = t
		var enemies := get_nodes_in_group("enemies")
		peak = maxi(peak, enemies.size())
		if t >= next:
			var damage := 0.0
			for value in game.book.stats.damage.values():
				damage += value
			var row := [next, p.level, game.kills, roundi(p.hp), roundi(game.book.stats.received),
				enemies.size(), peak, bosses.size(), roundi(damage), p.xp, p.weapon_id, p.passives.keys()]
			snapshots.append(row)
			print("SAMPLE ", JSON.stringify(row))
			peak = 0
			next += 30
		drive(frame, t, enemies)
		await physics_frame
	var result := {
		"hp":p.hp,"max_hp":p.max_hp,"leftShots": shots[0], "rightShots": shots[1], "ranks": p.lab.growth.ranks,"milestones":p.lab.growth.milestones,
		"second": p.weapon_slot_id(1), "role": p.synergy.key(), "activations": p.synergy.activations,
		"seed": trial_seed, "preferred": preferred, "strategy": strategy, "style": style,
		"fresh": loadout.completed.is_empty(), "weapon": p.weapon_slot_id(0), "supports": p.passives.keys(),
		"won": game.cleared, "alive": p.alive, "level": p.level, "kills": game.kills,
		"end": snappedf(game.elapsed, 0.01), "received": snappedf(game.book.stats.received, 0.1),
		"bosses": bosses, "damage": game.book.stats.damage, "choices": picks, "rerolls": rerolls,
		"samples": snapshots, "cause": game.book.stats.cause,
	}
	print("RESULT ", JSON.stringify(result))
	change_scene_to_file("res://scenes/main_menu.tscn")
	await scene_changed
	await process_frame
	quit(0)


func drive(frame: int, t: float, enemies: Array) -> void:
	if frame % 6 == 0:
		reach = p._current_weapon().range
		if dual and p.weapons_picked_count == 2:
			reach = maxf(reach,p.lab.profile(p.weapon_slot_id(1-p.active_weapon_slot),{},false).range)
	var nearest := INF
	var best := INF
	var target = null
	stick.aim_held = false
	for e in enemies:
		if e.hp <= 0 or e.is_queued_for_deletion():
			continue
		var delta: Vector2 = e.position - p.position
		var distance := delta.length()
		nearest = minf(nearest, distance)
		if e.ward or distance > reach:
			continue
		var cost := distance * (0.45 if e.rank == "boss" or e.is_in_group("shrine_guard") else 1.0)
		if cost < best:
			best = cost
			target = e
			stick.aim_held = true
			stick.aim_vector = delta.normalized()
	stick._order.clear()
	if stick.aim_held:
		var slot: int = p.active_weapon_slot
		if dual and p.weapons_picked_count == 2:
			var other := 1-slot
			var alt: String = p.weapon_slot_id(other)
			var choice: String = p.weapon_id
			if target.elemental_frozen > 0 and alt in ["taser","shotgun","pierce_pistol"]:
				choice = alt
			elif not p.lab.combat.bombs.is_empty() and alt == "pierce_pistol":
				choice = alt
			elif not p.lab.combat.wire.is_empty() and p.weapon_id == "assault_rifle":
				choice = alt
			elif target.elemental_frozen > 0 and p.weapon_id == "taser" and p.lab.energy("taser") > 8:
				choice = "taser"
			elif t >= next_switch or p.lab.energy(p.weapon_id) < 14 or p.global_position.distance_to(target.global_position) > p._current_weapon().range:
				choice = alt
			if p.lab.reloading(p.weapon_id):
				choice = alt
			if choice == alt and p.lab.can_fire(p.lab.profile(alt,p.weapon_augments_for(alt))):
				slot = other
				next_switch = t+1.45
		stick._order.append(slot)
	if frame % 6 == 0:
		var center: Vector2 = current_scene._arena_center if game.boss_phase else Vector2.ZERO
		var move: Vector2 = p.position.direction_to(center + Vector2.from_angle(t * 0.84) * 185.0)
		var reward := 360.0
		var item = null
		if not game.boss_phase:
			for gem in get_nodes_in_group("xp_gems"):
				if gem._collecting or gem.kind not in ["xp", "heart", "magnet"] or (gem.kind == "heart" and p.hp >= p.max_hp):
					continue
				if enemies.size() >= 15 and gem.kind == "xp":
					continue
				var distance: float = p.position.distance_to(gem.position)
				if gem.kind in ["magnet", "heart"]:
					distance *= 0.25
				if distance < reward:
					reward = distance
					item = gem
		if item:
			move = move.lerp(p.position.direction_to(item.position), 0.82)
		stick.move_vector = steer(enemies, move.normalized())
		# 안전하게 조준할 틈에는 잠시 정지하고 전리품 회수 및 위험 회피를 우선한다.
		if style == "precise" and not item and stick.aim_held and nearest > 165 and not evade_warning and fmod(t,3.0) < 1.35:
			stick.move_vector = Vector2.ZERO
	if style != "basic" and (nearest < 36 or evade_warning) and p.dash_cd_left <= 0:
		var direction: Vector2 = stick.move_vector
		var hor := "move_left" if direction.x < 0 else "move_right"
		var ver := "move_up" if direction.y < 0 else "move_down"
		Input.action_press(hor, absf(direction.x))
		Input.action_press(ver, absf(direction.y))
		p._try_dash()
		Input.action_release(hor)
		Input.action_release(ver)


func steer(enemies: Array, target: Vector2) -> Vector2:
	trail.push_front(p.position)
	if trail.size() > 9:
		trail.pop_back()
	var near: Array[Vector2] = []
	for e in enemies:
		var offset: Vector2 = e.position - p.position
		if offset.length_squared() < 140.0 * 140.0 and e.hp > 0:
			near.append(offset + e.velocity.limit_length(220.0) * 0.24)
	# Read the circles, countdowns and motion lines drawn by SunBattle.
	var zones: Array[Vector3] = []
	evade_warning = false
	if style == "precise":
		var battle = current_scene.field.battle
		for active in [battle] + battle.concurrent:
			for h in active.hazards:
				if h.t > 0.8:
					continue
				var at: Vector2 = h.pos - p.position
				if at.length() > h.r + 170:
					continue
				if h.t <= 0.14 and at.length() < h.r + 14:
					evade_warning = true
				at += h.v * clampf(0.24 - h.t, 0.0, 0.24)
				zones.append(Vector3(at.x, at.y, h.r + 16))
	var forward: Vector2 = p.velocity.normalized()
	if near.is_empty() and zones.is_empty() and target.dot(forward) > 0.5 and trail.size() < 8:
		return target
	var best := INF
	var direction := target
	for j in 12:
		var heading := target.rotated(j * TAU / 12)
		var step: Vector2 = heading * p.move_speed * 0.24
		# Avoid reversing every tick and standing still in delayed blasts.
		var risk := 1.0 - target.dot(heading) + 1.5 * (1.0 - forward.dot(heading))
		if trail.size() >= 8:
			for k in [5, 6, 7]:
				var gap: float = (p.position + step).distance_squared_to(trail[k])
				if gap < 101 * 101:
					risk += 5.5 * (1.0 - gap / (101 * 101))
		for at in near:
			var d := step.distance_squared_to(at)
			risk += 8.0 / (1.0 + d / 650.0)
		for zone in zones:
			var gap := step.distance_to(Vector2(zone.x, zone.y))
			risk += 12.0 * maxf(0, 1.0 - gap / zone.z)
		if risk < best:
			best = risk
			direction = heading
	return direction
