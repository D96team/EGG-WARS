extends SceneTree
## 复检：一局结束后按 R 重开，世界的「进度状态」有没有被重置
## 用法：godot --headless --path . --script res://tools/review_probe.gd
##
## 关注三样：烤炉（world.oven）、货架（shop_items 的 sold）、石门（doors[].opened）

var m


func _initialize() -> void:
	var ps: PackedScene = load("res://main.tscn")
	m = ps.instantiate()
	root.add_child(m)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	m._start_game()
	await process_frame

	# ---- 第一局：买锅 + 开一扇门 ----
	m.coins = 500
	m.player.global_position = m.world.shop_pos
	m._look_at_item("pan")
	var bought: bool = m._try_shop()
	var oven_after_buy: bool = m.world.oven != null and is_instance_valid(m.world.oven)

	m.score = 10
	var door: Dictionary = m.world.doors[0]
	m.world.open_door(door)
	var door_after: bool = bool(m.world.doors[0]["opened"])
	print("[R] 第一局 · 买锅=%s · 烤炉出现=%s · 门已开=%s · has_pan=%s" % [
		str(bought), str(oven_after_buy), str(door_after), str(m.has_pan)])

	# ---- 第二局：按 R 重开 ----
	m._start_game()
	await process_frame

	var pan_sold := false
	for it in m.world.shop_items:
		if String(it["kind"]) == "pan":
			pan_sold = bool(it["sold"])
	var pan_now: bool = m.has_pan
	var oven_now: bool = m.world.oven != null and is_instance_valid(m.world.oven)
	var door_now: bool = bool(m.world.doors[0]["opened"])

	print("[R] 重开后 · has_pan=%s · 烤炉还在=%s · 平底锅仍标记已售=%s · 门仍开着=%s" % [
		str(m.has_pan), str(oven_now), str(pan_sold), str(door_now)])
	print("[R] 新手局能不能重新买锅：%s" % str(m.world.shop_items.size() > 0))
	# 实际再买一次，看会不会被「已售」挡住
	m.coins = 500
	m.player.global_position = m.world.shop_pos
	m._look_at_item("pan")
	var bought2: bool = m._try_shop()
	print("[R] 第二局重新买锅结果 = %s（应为 true；false 说明商店状态没重置）" % str(bought2))

	# 烤炉能不能用（has_pan 为 false 时 _try_oven 直接 return false）
	m.player.global_position = m.world.oven_pos
	var ok_oven: bool = m._try_oven()
	print("[R] 第二局炉子可用 = %s" % str(ok_oven))

	var bad := 0
	if pan_now or oven_now or not bought or not door_after or not oven_after_buy or not bought2:
		bad += 1
	if pan_sold:
		bad += 1
	if door_now:
		bad += 1
	print("[R] 结论：%s（问题计数 %d）" % ["状态没重置，重开后残留上一局进度" if bad > 0 else "通过", bad])
	preload("res://scripts/check_exit.gd").finish(self, m, 0 if bad == 0 else 1)
