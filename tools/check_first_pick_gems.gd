extends SceneTree
## godot --headless -s res://tools/check_first_pick_gems.gd
## 첫 무기/지원 픽이 젬1을 채우는지 band_fills 규칙만 검증.


func _init() -> void:
	var ok := true
	# 무기: trait_taken only → silver filled=1
	var w0: Array = AugmentCatalog.band_fills(0, false, 0)
	var w1: Array = AugmentCatalog.band_fills(0, true, 0)
	var w2: Array = AugmentCatalog.band_fills(0, true, 1)
	if int(w0[0]) != 0 or int(w1[0]) != 1 or int(w2[0]) != 2:
		push_error("weapon silver fills mismatch: %s / %s / %s" % [w0, w1, w2])
		ok = false
	# 지원도 동일 규칙 (첫 픽=trait)
	var s1: Array = AugmentCatalog.band_fills(0, true, 0)
	if int(s1[0]) != 1 or int(s1[1]) != 0:
		push_error("support first-pick fill mismatch: %s" % [s1])
		ok = false
	# 밴드 완료 후 골드 진행
	var g0: Array = AugmentCatalog.band_fills(1, false, 0)
	var g1: Array = AugmentCatalog.band_fills(1, true, 0)
	if int(g0[0]) != 4 or int(g0[1]) != 0 or int(g1[1]) != 1:
		push_error("gold band fills mismatch: %s / %s" % [g0, g1])
		ok = false
	if ok:
		print("check_first_pick_gems: OK")
		quit(0)
	else:
		print("check_first_pick_gems: FAIL")
		quit(1)
