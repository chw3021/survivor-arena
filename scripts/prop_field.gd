extends Node2D

## Spawns a sparse ring of Y-sorted props around the arena origin.

const PROP_SCRIPT := preload("res://scripts/world_prop.gd")

var _spawned: bool = false


func ensure_props(parent: Node, around: Vector2 = Vector2.ZERO) -> void:
	if _spawned:
		return
	_spawned = true
	var specs: Array = [
		{"kind": "bush", "pos": around + Vector2(70, -20)},
		{"kind": "bush", "pos": around + Vector2(-90, 40)},
		{"kind": "bush", "pos": around + Vector2(140, 80)},
		{"kind": "bush", "pos": around + Vector2(-40, -110)},
		{"kind": "statue", "pos": around + Vector2(-120, -30)},
		{"kind": "statue", "pos": around + Vector2(110, -70)},
		{"kind": "campfire", "pos": around + Vector2(40, 100)},
		{"kind": "bush", "pos": around + Vector2(-160, 90)},
		{"kind": "statue", "pos": around + Vector2(200, 20)},
		{"kind": "bush", "pos": around + Vector2(20, -160)},
	]
	for spec in specs:
		var prop := StaticBody2D.new()
		prop.set_script(PROP_SCRIPT)
		parent.add_child(prop)
		if prop.has_method("setup"):
			prop.call("setup", str(spec["kind"]), spec["pos"] as Vector2)
