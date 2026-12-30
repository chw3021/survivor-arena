extends Node2D

const Ink := preload("res://scripts/pixel_ink.gd")

## 조준 궤적(화살표/원뿔/저격 수축) + 머리 위 장전 게이지.

var player: Node = null


func _ready() -> void:
	z_index = 18
	set_process(true)


func _process(_delta: float) -> void:
	queue_redraw()


func _draw() -> void:
	if player == null or not is_instance_valid(player):
		return
	if not bool(player.get("alive")):
		return
	if bool(player.get("choosing_passive")):
		return

	if player.get("lab"):
		preload("res://scripts/arsenal/pixels.gd").draw_combat(self,player.lab.combat)
	if player.lab and player.lab.charge >= 0:
		Ink.arc(self,Vector2.ZERO,32,Color("372035"),5)
		Ink.arc(self,Vector2.ZERO,32,Color("ffe877"),4,-PI/2,TAU*player.lab.charge)
	_draw_reload_ring()
	_draw_aim_preview()
	if Game.running and Loadout.options.cursor and player._touch_controls() == null and player.stick_aim() == Vector2.ZERO:
		var at := get_local_mouse_position().round()
		var color := Color("85fff8") if Loadout.options.contrast else Color("ffe694")
		for dir in [Vector2.UP,Vector2.DOWN,Vector2.RIGHT,Vector2.LEFT]:
			Ink.line(self,at+dir*6,at+dir*15,Color("251422"),5)
			Ink.line(self,at+dir*7,at+dir*14,color,2)


func _draw_reload_ring() -> void:
	var reload_left: float = float(player.get("reload_left"))
	var reload_total: float = float(player.get("reload_total"))
	if reload_left <= 0.0 or reload_total <= 0.001:
		return
	var ratio: float = 1.0 - clampf(reload_left / reload_total, 0.0, 1.0)
	draw_rect(Rect2(-30,-50,60,12),Color("170f26"))
	for i in 9:
		var color := Color("ffd05a") if i < floori(ratio*9) else Color("654451")
		draw_rect(Rect2(-26+i*6,-47,4,6),color)
	draw_rect(Rect2(-26,-41,roundf(52*ratio),2), Color("fff2b0"))


func _draw_aim_preview() -> void:
	if float(player.get("reload_left")) > 0.0:
		return
	var weapon: Dictionary = player.call("_current_weapon")
	if weapon.is_empty():
		return
	var dir: Vector2 = player.call("get_aim_dir")
	if dir == Vector2.ZERO:
		dir = player.get("facing")
	if dir == Vector2.ZERO:
		return
	dir = dir.normalized()

	var shape: Dictionary = weapon
	if player.has_method("_attack_shape"):
		shape = player.call("_attack_shape", weapon)
	var reach: float = float(shape.get("reach", weapon.get("range", 200.0)))
	var dtype: int = int(weapon.get("fx_style", 0))
	var base: Color = DamageTypes.TYPE_COLORS.get(dtype, Color(0.9, 0.9, 0.95))
	var col := Color(base.r, base.g, base.b, 0.55)
	var tip := Color(base.r, base.g, base.b, 0.9)
	var origin := Vector2.ZERO if player.get("lab") else dir * 18.0
	var wid := str(player.get("weapon_id"))
	if wid == "":
		wid = str(weapon.get("id", ""))
	var kind := str(shape.get("kind", weapon.get("kind", "projectile")))
	var pellets: int = int(shape.get("pellets", 1))
	var spread: float = float(shape.get("spread", 0.0))
	var aoe: float = float(shape.get("aoe", 0.0))
	var self_aoe: float = float(shape.get("self_aoe", 0.0))

	if weapon.has("close_range"):
		var arc := maxf(spread,0.09)
		var dist: float = weapon.close_range
		var accent := Color("62f7ff") if player.lab.moving else Color("fff2b5")
		Ink.arc(self,Vector2.ZERO,dist,accent,3,dir.angle()-arc,2*arc,false)
		for side in [-arc,arc]:
			var edge := dir.rotated(side)
			Ink.line(self,edge*(dist-6),edge*(dist+5),accent,3)
	if self_aoe > 1.0:
		Ink.arc(self,Vector2.ZERO,self_aoe,Color(tip.r,tip.g,tip.b,0.45),3,0,TAU,true)

	if player.get("lab") and wid in player.lab.Cards.WEAPONS:
		var range_px: float = weapon.range
		var tint: Color = player.lab.combat.COLORS.get({"hammer":"physical","laser":"light","frost":"ice","harpoon":"shock","crossbow":"poison","disc":"fire","bomb":"bomb"}.get(weapon.element_id,"physical"),tip)
		tint.a = 0.5
		if weapon.spread > 0:
			_draw_cone(origin,dir,range_px,PI if weapon.mods.has("quake") else weapon.spread,Color(tint,0.26),tint)
		elif weapon.element_id in ["bomb","harpoon"]:
			var point: Vector2 = player.lab.combat.destination(dir,range_px)-player.global_position
			Ink.arc(self,point,weapon.aoe if weapon.element_id == "bomb" else 12,tint,3,0,TAU,true)
			_draw_arrow(origin,dir,point.length(),tint)
		else:
			_draw_arrow(origin,dir,range_px,tint)
		return
	if wid == "sniper":
		_draw_arrow(origin, dir, reach, tip)
		_draw_cone(origin, dir, reach, spread, Color(col.r, col.g, col.b, 0.3), Color(tip.r, tip.g, tip.b, 0.55))
		var charge: float = clampf(float(player.get("sniper_charge")), 0.0, 1.0)
		if charge > 0.02:
			var tick := origin + dir * (reach * charge)
			Ink.dot(self,tick,Color(tip.r,tip.g,tip.b,0.95),7)
		return

	if wid == "taser" or kind == "cone":
		_draw_cone(origin, dir, reach, spread, col, tip)
		return

	if kind == "grenade" and player.has_method("grenade_uses_cursor") and bool(player.call("grenade_uses_cursor")):
		var points: Array = player.call("grenade_preview_local")
		var idx := 0
		for point in points:
			var lp: Vector2 = point
			var travel := lp - origin
			var tlen := travel.length()
			var pdir := dir
			if tlen > 8.0:
				pdir = travel / tlen
			else:
				tlen = 8.0
			var mul := 1.0 if idx == 0 else 0.7
			_draw_arrow(origin, pdir, tlen, tip)
			if aoe > 1.0:
				_draw_blast(origin + pdir * tlen, aoe * mul, col, tip)
				if weapon.has("center_ratio"):
					draw_circle(lp,aoe*weapon.center_ratio,Color(tip,0.22))
			idx += 1
		return

	if kind == "grenade" or kind == "emp_orb":
		if pellets > 1 and spread > 0.02:
			_draw_cone(origin, dir, reach, spread, col, tip)
		else:
			_draw_arrow(origin, dir, reach, tip)
		if aoe > 1.0:
			_draw_blast(origin + dir * reach, aoe, col, tip)
			if weapon.has("center_ratio"):
				draw_circle(origin+dir*reach,aoe*weapon.center_ratio,Color(tip,0.22))
		var forks: Array = shape.get("forks", [])
		for ang in forks:
			var fdir := dir.rotated(float(ang))
			var freach := reach * 0.85
			_draw_arrow(origin, fdir, freach, Color(tip.r, tip.g, tip.b, 0.65))
			if aoe > 1.0:
				_draw_blast(origin + fdir * freach, aoe * 0.7, col, tip)
		return

	if pellets > 1 and spread > 0.02:
		_draw_cone(origin, dir, reach, spread, col, tip)
		return

	_draw_arrow(origin, dir, reach, tip)


func _draw_arrow(origin: Vector2, dir: Vector2, reach: float, col: Color) -> void:
	var tip := origin + dir * reach
	Ink.line(self,origin, tip, col,2.0)
	var back := -dir
	var left := back.rotated(-0.55) * 14.0
	var right := back.rotated(0.55) * 14.0
	Ink.line(self,tip, tip + left, col,2.0)
	Ink.line(self,tip, tip + right, col,2.0)


func _draw_blast(center: Vector2, radius: float, fill: Color, edge: Color) -> void:
	Ink.fill(self,center,radius,Color(fill.r,fill.g,fill.b,0.12))
	Ink.arc(self,center,radius,edge,3,0,TAU,true)


func _draw_cone(origin: Vector2, dir: Vector2, reach: float, spread: float, fill: Color, edge: Color) -> void:
	if spread <= 0.001: return
	var left_dir := dir.rotated(-spread)
	var right_dir := dir.rotated(spread)
	var left := origin + left_dir * reach
	var right := origin + right_dir * reach
	for i in range(1,6):
		Ink.arc(self,origin,reach*i/6.0,Color(fill.r,fill.g,fill.b,0.18),3,dir.angle()-spread,2*spread,true)
	Ink.line(self,origin,left,edge,2)
	Ink.line(self,origin,right,edge,2)
	Ink.arc(self,origin,reach,edge,3,dir.angle()-spread,2*spread,true)
