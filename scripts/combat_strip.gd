extends Control

const Art = preload("res://scripts/sun_art.gd")
var hud_size := 1.0
var effects: Array = []
var frame: StyleBoxTexture


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	frame = UiTheme.pixel_box(Color("1e192eee"),Color("ae7156"))
	hud_size = clampf(Loadout.options.hud_scale,0.8,1.2)
	modulate.a = clampf(Loadout.options.hud_alpha,0.45,1)


func caption(at: Vector2, message: String, color: Color, width: int) -> void:
	var font_size := 18 if Loadout.options.large else 16
	draw_string_outline(UiTheme.semibold_font(),at,message,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,2,Art.INK)
	draw_string(UiTheme.semibold_font(),at,message,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,color)


func _draw() -> void:
	var scale_xy := Vector2.ONE * hud_size
	draw_set_transform(Vector2(size.x-10,71),0,scale_xy)
	for i in effects.size():
		var x := -48.0*(i+1)
		var e: Array = effects[i]
		var c := Art.BAD if e[0]=="storm" else Art.GOOD
		draw_style_box(frame, Rect2(x,0,44,50))
		draw_texture_rect(Art.icon(e[0]),Rect2(x+9,3,26,26),false,c)
		caption(Vector2(x,44),"%ds"%e[1],Art.LIGHT,44)
