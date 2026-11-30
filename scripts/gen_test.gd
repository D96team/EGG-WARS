extends SceneTree
## 一次性验收脚本：检查固定关卡（ROOM-8 · 8 房间 + 7 通道）的连通性与布局
## 与旧版随机迷宫不同，这张图是固定的，所以只验「每个房间都走得到、出生点看不到鸡窝、墙面数量合理」。


func _init() -> void:
	var W = load("res://scripts/world.gd")
	var w = W.new()
	# 不设 MAP_SEED 就每次抽一张新图（鲁棒性）；设了就跑固定种子（复现某个具体布局）
	var env_seed := OS.get_environment("MAP_SEED")
	if env_seed != "":
		w._rng.seed = int(env_seed)
	w.prepare_grid()
	w._build_nests()

	var open_cells := 0
	for gz in w.GRID:
		for gx in w.GRID:
			if not w.is_wall(gx, gz):
				open_cells += 1

	# 从复活点 BFS
	var spawn: Vector3 = w.spawn_point()
	var sc: Vector2i = w.world_to_cell(spawn)
	var seen := {}
	var q: Array[Vector2i] = [sc]
	seen[sc] = true
	while not q.is_empty():
		var cur: Vector2i = q.pop_front()
		for d in w.DIRS4:
			var nx: int = cur.x + int(d.x)
			var nz: int = cur.y + int(d.y)
			var key := Vector2i(nx, nz)
			if seen.has(key) or w.is_wall(nx, nz):
				continue
			seen[key] = true
			q.append(key)

	# 8 个房间 + 7 条通道，每一处都要能走到
	var zones := [
		["中央广场", w.PLAZA], ["北 · 静默中庭", w.ARENA_N], ["北 · 柱廊残响", w.MAZE_N],
		["东 · 断裂看台", w.ARENA_E], ["东 · 叠笼深巷", w.MAZE_E],
		["西 · 锈蚀机库", w.ARENA_W], ["西 · 断桥回廊", w.MAZE_W], ["南 · 入口废墟", w.MAZE_S],
	]
	var zone_ok := 0
	for z in zones:
		var r: Rect2i = z[1]
		var c := r.position + r.size / 2
		var ok: bool = seen.has(c)
		if not ok:
			# 迷宫房正中可能是墙，找房内任意可达格
			for gz in range(r.position.y, r.position.y + r.size.y):
				for gx in range(r.position.x, r.position.x + r.size.x):
					if seen.has(Vector2i(gx, gz)):
						ok = true
						break
				if ok:
					break
		if ok:
			zone_ok += 1
		else:
			print("    !! %s 走不到" % z[0])

	var corr_ok := 0
	for cr: Rect2i in w.CORRIDORS:
		var hit := false
		for gz in range(cr.position.y, cr.position.y + cr.size.y):
			for gx in range(cr.position.x, cr.position.x + cr.size.x):
				if seen.has(Vector2i(gx, gz)):
					hit = true
					break
			if hit:
				break
		if hit:
			corr_ok += 1
		else:
			print("    !! 通道 %s 走不到" % str(cr))

	# 鸡窝：每间房四个，全部落在空地上、从复活点可达；巷底的窝必须落在暗巷格里
	var nest_ok := 0
	var alley_ok := 0
	for nest: Vector3 in w.nests:
		var nc: Vector2i = w.world_to_cell(nest)
		if w.is_wall(nc.x, nc.y):
			print("    !! 鸡窝埋在墙里 %s" % str(nc))
			continue
		if seen.has(nc):
			nest_ok += 1
	# 巷底鸡窝逐个校验：必须在暗巷格里，且坐标真的落在 L 形通道内部
	for i in w.alley_nests.size():
		var p: Vector3 = w.alley_nests[i]
		var c: Vector2i = w.alley_nest_cells[i]
		if not w.alley_cells.has(c):
			print("    !! 巷底鸡窝不在暗巷格里 %s" % str(c))
			continue
		if not w._in_alley_tunnel(c, p):
			print("    !! 巷底鸡窝跑到墙里去了 %s" % str(p))
			continue
		alley_ok += 1

	var per_room: Array = []
	for ri in w.ROOMS.size():
		var rect: Rect2i = w.ROOMS[ri]["rect"]
		var n := 0
		for nest: Vector3 in w.nests:
			var nc: Vector2i = w.world_to_cell(nest)
			if nc.x >= rect.position.x and nc.x < rect.position.x + rect.size.x \
					and nc.y >= rect.position.y and nc.y < rect.position.y + rect.size.y:
				n += 1
		# 巷底鸡窝在房间外面（墙里），按归属房间补回去
		for key in w.alley_cells:
			if int(w.alley_cells[key]["ri"]) == ri:
				n += 1
		per_room.append(n)

	# 石门：每处「房间 ↔ 通道」的连接口一扇（7 条通道 = 7 扇）
	var sp_cell: Vector2i = w.world_to_cell(spawn)
	w._build_doors()
	var door_n: int = w.doors.size()

	# 死胡同（只统计开敞格，迷宫里天然有；暗巷本身是故意做的死角，单独计数）
	var dead := 0
	var alley_dead := 0
	for gz in range(1, w.GRID - 1):
		for gx in range(1, w.GRID - 1):
			if w.is_wall(gx, gz):
				continue
			var n := 0
			for d in w.DIRS4:
				if not w.is_wall(gx + int(d.x), gz + int(d.y)):
					n += 1
			if n <= 1:
				if w.alley_cells.has(Vector2i(gx, gz)):
					alley_dead += 1
				else:
					dead += 1

	print("[MAP] 地图 %d×%d 格 · %.0f 米见方 · 开敞 %d 格 · 可达 %d 格" % [
		w.GRID, w.GRID, w.GRID * w.CELL, open_cells, seen.size()])
	print("[MAP] 房间连通 %d/8 · 通道连通 %d/7 · 死胡同 %d（暗巷死角 %d）" % [
		zone_ok, corr_ok, dead, alley_dead])
	print("[MAP] 鸡窝 %d 个（可达 %d · 巷底 %d）· 每房 %s · 石门 %d 扇" % [
		w.nests.size(), nest_ok, alley_ok, str(per_room), door_n])
	print("[MAP] 拐角暗巷 %d 条（每关 1 或 3 条 · 净宽 %.1f 米）· 复活点 %s（房内空地=%s）" % [
		w.alley_cells.size(), w.ALLEY_W, str(sp_cell), str(seen.has(sp_cell))])

	var every_room_four := true
	for n in per_room:
		if int(n) != 4:
			every_room_four = false

	# 暗巷条数应该等于配置表的总和（每关 1 或 3 条）
	var alley_want := 0
	for r in w.ROOMS:
		alley_want += int(w.ALLEY_COUNT.get(String(r["kind"]), 1))

	var pass_all: bool = seen.size() == open_cells and zone_ok == 8 and corr_ok == 7 \
			and dead == 0 \
			and w.nests.size() == 4 * w.ROOMS.size() and nest_ok == w.nests.size() \
			and alley_ok == w.alley_nests.size() \
			and every_room_four and w.alley_cells.size() == alley_want \
			and door_n == 7 and seen.has(sp_cell)
	print("[MAP] ===== %s =====" % ("全部通过" if pass_all else "未通过"))
	w.free()
	quit(0 if pass_all else 1)
