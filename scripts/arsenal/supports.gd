extends RefCounted

var p
var cooldowns := {}
const OLD := {"bomb_support":"mine_drone","auto_mine":"oil_tank","explosive_rounds":"ember",
	"sniper_support":"rod","auto_turret":"frost_moon","orbit_laser":"water_drone",
	"combat_drone":"spore_pack","tesla_coil":"rod","emp_shockwave":"shield","mortar_support":"mine_drone"}


func _init(player) -> void:
	p = player


func migrate() -> void:
	var saved: Dictionary = p.passives.duplicate()
	p.passives.clear()
	p.passive_augments.clear()
	p.passive_tiers.clear()
	p.support_stat_bonus.clear()
	for id in saved:
		var next: String = OLD.get(id,id)
		if p.passives.has(next) or (next == "spore_pack" and Loadout.trial == "grounded"):
			for option in PassiveCatalog.PASSIVES:
				if not p.passives.has(option.id) and not (Loadout.trial == "grounded" and option.id == "spore_pack"):
					next = option.id
					break
		p.passives[next] = 1
		p.passive_tiers[next] = "silver"
		if p.passive_meta.get(id,{}).get("completed",0) > 0:
			p.passive_augments["tune_"+next] = 1
	p.passive_meta.clear()
	for id in p.passives:
		p._ensure_support_meta(id).completed = int(tuned(id))


func tuned(id: String) -> bool:
	return p.passive_augments.has("tune_"+id)


func on_dash() -> void:
	if p.passives.has("spore_pack"):
		p.lab.combat.zone("poison",p.global_position,75,"spore_pack")


func after_dash(at: Vector2) -> void:
	if tuned("spore_pack"):
		p.lab.combat.zone("poison",at,52,"spore_pack")


func on_shot(w: Dictionary, dir: Vector2) -> void:
	if not p.passives.has("ember") or p.active_weapon_slot != 0 or cooldowns.get("ember",0) > 0:
		return
	var c = p.lab.combat
	var origin: Vector2 = p.global_position
	var end: Vector2 = c.destination(dir,w.range)
	var ray: Array = c._ray(origin,dir,origin.distance_to(end),8)
	if not ray.is_empty():
		end = origin+dir*ray[0].t
		if ray[0].has("e"):
			end = ray[0].e.global_position
	c.trace(origin,end,"fire",0.2,6)
	c.interact(origin,end,6,"fire","ember")
	for e in c.near(end,64 if tuned("ember") else 14):
		c.hit(e,"fire",14,"ember")
	cooldowns.ember = 2.2


func tick(delta: float) -> void:
	var c = p.lab.combat
	var at: Vector2 = p.global_position
	for id in p.passives:
		cooldowns[id] = maxf(0,cooldowns.get(id,0)-delta)
		if cooldowns[id] > 0 or id in ["spore_pack","ember"]:
			continue
		var point: Vector2 = c.destination(p.get_aim_dir(),290)
		var mod := tuned(id)
		cooldowns[id] = PassiveCatalog.get_by_id(id).period
		match id:
			"oil_tank":
				if p.lab.moving or mod:
					c.zone("oil",at,39 if p.lab.moving else 70,id)
				else:
					cooldowns[id] = 0.1
			"water_drone":
				c.zone("water",point,68,id)
				c.trace(at,point,"water",0.15)
				if mod:
					for e in c.near(point,84):
						if e.global_position.distance_to(point) >= 48:
							c.hit(e,"ice",8,id)
			"frost_moon","rod":
				var target = null
				var score := -INF
				for e in c.near(at,540 if id == "rod" else 175):
					var dist := at.distance_to(e.global_position)
					if id == "rod" and not e.is_preparing_shot():
						continue
					var weight := dist if id == "rod" else -dist
					if id == "frost_moon" and mod and e.archetype == "charger":
						weight += 200
					if weight > score:
						target = e
						score = weight
				if target == null:
					cooldowns[id] = 0.12
					continue
				var kind := "shock" if id == "rod" else "ice"
				c.trace(at,target.global_position,kind,0.17)
				c.hit(target,kind,42 if id == "rod" else 8,id,{"fork":true} if mod else {})
			"mine_drone":
				c.plant(point,null,{"id":id,"aoe":90.0,"damage":64.0,"mods":{"cloud":true} if mod else {}})
			"shield":
				var group: Array = c.near(at,106)
				if group.is_empty():
					cooldowns[id] = 0.12
					continue
				c.trace(at,at,"shield",0.2,106)
				c.interact(at,at,106,"physical",id)
				for e in group:
					if mod and e.elemental_frozen > 0:
						for other in c.near(e.global_position,66):
							if other != e:
								c.hit(other,"ice",12,id)
					c.hit(e,"physical",25,id,{},45.0)
