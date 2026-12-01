extends SceneTree
## 鸡的卡死 / 穿模回归测试（不依赖 main.gd）
##
## 三个场景：
##   A. 十几只鸡挤在墙角追同一个目标 —— 推挤最容易把它们压进石头里
##   B. 14 只鸡分别出生在 14 条暗巷的巷底 —— 必须自己走出 2.2 米宽的 L 形缝
##   C. 玩家躲进暗巷 —— 鸡要能进巷追人，而不是堵在巷口
##
## 判定：
##   · 穿模：鸡的任何一个采样点落在实心几何里（world.point_solid）
##   · 卡死：场上还剩鸡，但某只 3 秒内位移 < 0.5 米且离目标 > 3 米
## ============================================================

class Dummy extends Node3D:
	var hits := 0
	func hurt(_amount: int, _from: Vector3) -> void:
		hits += 1


var w: Node3D
var target: Dummy
var chickens: Array = []


func _initialize() -> void:
	# 树还没开始跑：延到第一帧再建节点，否则 global_position 全是 Transform3D()
	_go.call_deferred()


func _go() -> void:
	var W = load("res://scripts/world.gd")
	var C = load("res://scripts/chicken.gd")
	w = W.new()
	root.add_child(w)
	w.build(20261129)
	target = Dummy.new()
	root.add_child(target)

	var pass_all := true
	pass_all = _case_a(C) and pass_all
	pass_all = _case_b(C) and pass_all
	pass_all = _case_c(C) and pass_all
	pass_all = _case_d(C) and pass_all
	print("[CHK] " + ("鸡的移动 / 碰撞检查全部通过" if pass_all else "!!! 仍有问题"))
	quit(0 if pass_all else 1)


## 取一个真的能站人的点：喷泉 / 柱子 / 火盆那几格都是实心，不能拿来当目标
func _open(gx: int, gz: int) -> Vector3:
	var c: Vector2i = w._nearest_open_cell(Vector2i(gx, gz))
	var p: Vector3 = w.cell_center(c.x, c.y)
	print("    (目标格 %s → %s)" % [str(Vector2i(gx, gz)), str(c)])
	return p


func _mk(C, pos: Vector3) -> Node3D:
	var c = C.new()
	root.add_child(c)
	c.setup(w, target, false, false)
	c.position = Vector3(pos.x, 0.0, pos.z)
	chickens.append(c)
	return c


func _clear() -> void:
	for c in chickens:
		c.queue_free()
	chickens.clear()


## 逐帧推进；返回 [穿模帧数, 最后 3 秒平均位移]
func _run(frames: int, delta: float = 1.0 / 60.0) -> Dictionary:
	var solid_hits := 0
	var flow_t := 0.0
	var last_pos: Array = []
	for i in frames:
		flow_t -= delta
		if flow_t <= 0.0:
			flow_t = 0.25
			w.compute_flow(target.position)
		for c in chickens:
			if c.alive:
				c.physics_tick(delta)
		if i == frames - 180:
			for c in chickens:
				last_pos.append(c.position)
		for c in chickens:
			if c.alive and w.point_solid(c.position):
				solid_hits += 1
	var moved := []
	for i in chickens.size():
		if i < last_pos.size():
			moved.append(chickens[i].position.distance_to(last_pos[i]))
	return {"solid": solid_hits, "moved3s": moved}


## A. 墙角挤压
func _case_a(C) -> bool:
	_clear()
	var base: Vector3 = _open(22, 22)                  # 广场西北角，三面都是墙
	for i in 10:
		_mk(C, base + Vector3(0.3 * float(i % 3), 0.0, 0.3 * float(i / 3)))
	target.position = _open(27, 26)
	var r := _run(900)
	var stuck := 0
	for m in r["moved3s"]:
		if m < 0.5:
			stuck += 1
	var far := 0
	for c in chickens:
		if c.position.distance_to(target.position) > 3.0:
			far += 1
	print("[A] 墙角挤压 · 穿模帧 %d · 最后3秒不动 %d · 没追上 %d/%d" % [r["solid"], stuck, far, chickens.size()])
	var ok: bool = r["solid"] == 0 and stuck == 0 and far <= 1
	print("[A] %s" % ("通过" if ok else "失败"))
	return ok


## B. 从 14 条暗巷的巷底走出来
func _case_b(C) -> bool:
	_clear()
	# 这个用例横跨所有房间，先解锁路线。关门阻挡由 door_egg_probe 覆盖。
	for door in w.doors:
		w.open_door(door)
	target.position = _open(25, 27)                    # 广场里一块空地
	for n: Vector3 in w.alley_nests:
		_mk(C, n)
	var r := _run(6600)
	var arrived := 0
	for c in chickens:
		if c.position.distance_to(target.position) < 3.0:
			arrived += 1
	var stuck := 0
	for i in chickens.size():
		if i < r["moved3s"].size() and r["moved3s"][i] < 0.5 \
				and chickens[i].position.distance_to(target.position) > 3.0:
			stuck += 1                       # 停着不动、又没到人跟前 = 卡死
	print("[B] 暗巷脱出 · 14 只 · 到达 %d · 穿模帧 %d · 不动 %d" % [arrived, r["solid"], stuck])

	var ok: bool = r["solid"] == 0 and arrived >= 12 and stuck <= 1
	print("[B] %s" % ("通过" if ok else "失败"))
	return ok


## D. 被外力硬塞进墙里：必须自己爬出来（模拟同伴推挤 / 刷怪偏移）
func _case_d(C) -> bool:
	_clear()
	target.position = _open(25, 27)
	# 站到广场靠墙的一格，然后朝外墙方向硬推 1.4 米，把它们塞进石头
	for i in 4:
		var cell := Vector2i(21, 22 + i)              # 广场最西侧一列，外面就是墙
		var p: Vector3 = w.cell_center(cell.x, cell.y)
		var c = _mk(C, p)
		c.position = p + Vector3(-2.6, 0.0, 0.0)      # 硬推进石头里
	var buried := 0
	for c in chickens:
		if w.point_solid(c.position):
			buried += 1
	var r := _run(240)                                  # 4 秒
	var still := 0
	for c in chickens:
		if w.point_solid(c.position):
			still += 1
	print("[D] 塞进墙里 · 初始陷入 %d 只 · 4 秒后仍陷在墙里 %d 只 · 穿模帧 %d" % [
		buried, still, r["solid"]])
	var ok: bool = still == 0
	print("[D] %s" % ("通过" if ok else "失败"))
	return ok


## C. 玩家躲进暗巷，鸡要追进来
func _case_c(C) -> bool:
	_clear()
	var nest: Vector3 = w.alley_nests[0]
	target.position = nest + Vector3(0.0, 0.0, 0.0)
	# 鸡从广场一侧出发
	for i in 4:
		_mk(C, _open(25 + i % 2, 25))
	var r := _run(5400)
	var got := 0
	for c in chickens:
		if c.position.distance_to(target.position) < 2.0:
			got += 1
	print("[C] 追进暗巷 · 到达 %d/4 · 穿模帧 %d" % [got, r["solid"]])
	var ok: bool = r["solid"] == 0 and got >= 1
	print("[C] %s" % ("通过" if ok else "失败"))
	return ok
