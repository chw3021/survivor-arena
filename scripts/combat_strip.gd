extends Control

const Art = preload("res://scripts/sun_art.gd")
var actor: Node
var capacity := 0
var mobile := false
var hud_size := 1.0
var effects: Array = []
var reload_cover: Control
var last_state := []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hud_size = clampf(Loadout.options.hud_scale,0.8,1.2)
	modulate.a = clampf(Loadout.options.hud_alpha,0.45,1)


func attach(p: Node) -> void:
	actor = p
	capacity = p._current_weapon().ammo
	queue_redraw()


func _process(_delta: float) -> void:
	if not is_instance_valid(actor):
		return
	var state := [actor.hp,actor.max_hp,actor.ammo_left,actor.reload_left,actor.dash_cd_left]
	if last_state != state:
		last_state = state
		if is_instance_valid(reload_cover):
			reload_cover.set("ratio",actor.reload_left/maxf(0.001,actor.reload_total))
			reload_cover.queue_redraw()
		queue_redraw()


func plate(rect: Rect2) -> void:
	draw_rect(rect,Color("171316eb"))
	draw_rect(rect,Color("91663d"),false,1)


func caption(at: Vector2, message: String, color: Color, width: int) -> void:
	draw_string(UiTheme.semibold_font(),at,message,HORIZONTAL_ALIGNMENT_CENTER,width,17 if Loadout.options.large else 15,color)


func _draw() -> void:
	if not is_instance_valid(actor):
		return
	var lift := 0.0
	if mobile:
		lift = 202.0 + Loadout.options.inset + maxf(0,150*(Loadout.options.touch-1))
	var scale_xy := Vector2.ONE*hud_size
	draw_set_transform(Vector2(12,size.y-12-lift),0,scale_xy)
	plate(Rect2(0,-32,244,32))
	var hp_ratio := clampf(actor.hp/maxf(1,actor.max_hp),0,1)
	draw_rect(Rect2(32,-25,204,18),Color("41222b"))
	draw_rect(Rect2(32,-25,204*hp_ratio,18),Color("a33238"))
	draw_rect(Rect2(32,-25,204*hp_ratio,3),Art.BAD)
	draw_colored_polygon(PackedVector2Array([Vector2(16,-29),Vector2(26,-16),Vector2(16,-3),Vector2(6,-16)]),Art.BAD)
	draw_line(Vector2(16,-26),Vector2(10,-16),Art.LIGHT,2)
	caption(Vector2(32,-10),"%d / %d" % [actor.hp,actor.max_hp],Art.LIGHT,204)

	draw_set_transform(Vector2(size.x-256*hud_size-12,size.y-12-lift),0,scale_xy)
	plate(Rect2(0,-32,256,32))
	var loading: bool = actor.reload_left>0
	var ammo_color := Art.BAD if actor.ammo_left<=2 else Art.GOLD
	if loading:
		var ratio := clampf(1.0-actor.reload_left/maxf(actor.reload_total,0.001),0,1)
		draw_rect(Rect2(6,-22,146*ratio,12),Art.GOLD)
		caption(Vector2(154,-10),tr("장전중")+" %.1f"%actor.reload_left,Art.LIGHT,100)
	else:
		if Loadout.options.rounds:
			var count := clampi(capacity,1,24)
			var step := 144.0/count
			for i in count:
				var col := ammo_color if i*capacity < actor.ammo_left*count else Color("53413e")
				var x := 6+(i+0.5)*step
				var half := minf(4,step*0.33)
				draw_rect(Rect2(x-half,-21,half*2,12),col)
				draw_rect(Rect2(x-half*0.6,-24,half*1.2,3),col)
		else:
			draw_rect(Rect2(6,-21,144*clampf(float(actor.ammo_left)/maxi(1,capacity),0,1),10),ammo_color)
		caption(Vector2(150,-10),"%d / %d"%[actor.ammo_left,capacity],ammo_color,106)

	if Loadout.trial!="grounded":
		draw_set_transform(Vector2(size.x/2,size.y-42*hud_size),0,scale_xy)
		var ratio := clampf(actor.get_dash_ready_ratio(),0,1)
		var c := Art.GOLD if ratio>=1 else Art.LIGHT
		draw_circle(Vector2.ZERO,26,Color("171316d9"))
		draw_arc(Vector2.ZERO,24,-PI/2,TAU*ratio-PI/2,48,c,3,true)
		if ratio>=1:
			draw_texture_rect(Art.icon("speed"),Rect2(-14,-14,28,28),false,c)
		else:
			caption(Vector2(-22,5),"%.1f"%actor.dash_cd_left,c,44)

	draw_set_transform(Vector2(size.x-10,71),0,scale_xy)
	for i in effects.size():
		var x := -48.0*(i+1)
		var e: Array = effects[i]
		var c := Art.BAD if e[0]=="storm" else Art.GOOD
		plate(Rect2(x,0,44,50))
		draw_texture_rect(Art.icon(e[0]),Rect2(x+9,3,26,26),false,c)
		caption(Vector2(x,44),"%ds"%e[1],Art.LIGHT,44)
