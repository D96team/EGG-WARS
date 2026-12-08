extends Node3D

const UIFonts := preload("res://scripts/ui/ui_fonts.gd")
## ROOM-8 · 密闭空间 —— 固定关卡：8 个房间 + 7 条通道
## 布局按 roguelike-3d-map.html 还原：中央公园广场（枢纽/出生点）+ 南/北/东/西 四条支路，
## 每条支路「空旷战场 → 迷宫」，南支路只有一段密集废墟。
##
## 墙体用 SurfaceTool 逐格铺「露在外面的平面」（_wall_quad），贴图只 load
## assets/dungeon_wall/wall_albedo.png + wall_normal.png。原先想用 dungeon_wall.glb 逐格拼装，
## 但它的三角面绕序与 Godot 相反（见下方弃用说明），已弃用，该 glb 不参与运行时。
## 格子网格 grid 保留给寻路 / 视线遮挡 / 鸡群 AI 使用，格子边长 = CELL。

const GRID := 51                 # 51 × 5.1 ≈ 260 米见方
const CELL := 5.1
const WALL_H := 10.0
const HALF := 25                 # 格子中心 = (GRID-1)/2 的整数版
const HALF_F := 25.0             # 浮点版
const WALL_LAYER := 1
const HUT_H := 2.6               # 鸡窝小棚子的立柱高度（低一点才像鸡窝，不像凉亭）

# ---------------------------------------------------------------- 房间矩形（格子坐标 x, z, 宽, 高）
const PLAZA := Rect2i(21, 21, 9, 9)      # 中央公园广场 · 45.9 见方
const ARENA_N := Rect2i(22, 10, 7, 7)    # 北 · 静默中庭
const MAZE_N := Rect2i(22, 1, 7, 7)      # 北 · 柱廊残响
const ARENA_E := Rect2i(34, 22, 7, 7)    # 东 · 断裂看台
const MAZE_E := Rect2i(43, 22, 7, 7)     # 东 · 叠笼深巷
const ARENA_W := Rect2i(10, 22, 7, 7)    # 西 · 锈蚀机库
const MAZE_W := Rect2i(1, 22, 7, 7)      # 西 · 断桥回廊
const MAZE_S := Rect2i(22, 34, 7, 7)     # 南 · 入口废墟

# 旧接口别名：main.gd / gen_test.gd 还在用这三个名字
const CENTER_ROOM := PLAZA
const ARENA := ARENA_E                   # 夜晚采景要抬头看天窗，挑一间有天窗的战场
const ROOM_A := ARENA_N
const ROOM_B := ARENA_W

## 复活点：北 · 柱廊残响。
## 房间正中（四座鸡窝棚之间）出生，头顶是紫色角落光 + 星空顶。
const SPAWN_ROOM_RECT := MAZE_N
const SPAWN_CELL := Vector2i(25, 4)

## 每个房间四个鸡窝（8 间 × 4 = 32 个）。偏移是房间局部格坐标，按装饰类型分开取：
##   · 空旷战场 / 柱廊厅：正中 3×3 的四角，柱子都在外圈，不挡路
##   · 密集迷宫：四个角上的通路格（DFS 迷宫保证奇数格必通）
##   · 中央广场 9×9：避开正中喷泉和四角火盆
const NEST_OFFS := [Vector2i(2, 2), Vector2i(4, 2), Vector2i(2, 4), Vector2i(4, 4)]
const NEST_OFFS_HUB := [Vector2i(2, 1), Vector2i(6, 1), Vector2i(2, 7), Vector2i(6, 7)]
const NEST_OFFS_MAZE := [Vector2i(1, 1), Vector2i(5, 1), Vector2i(1, 5), Vector2i(5, 5)]

## 拐角暗巷：贴着房间外墙、在墙体内部挖出来的一条缝。
## 净宽 2.2 米（两个人并肩刚好），进去走 5.1 米到 90° 拐弯，再走 2.9 米到尽头 ——
## 尽头那面墙后面就是鸡窝。巷道完全被墙包住，只有巷口朝着房间开，
## 所以从房间正中 / 走廊 / 复活点都看不到巷底，正好当鸡窝的藏身处。
const ALLEY_W := 2.2                 # 巷道净宽（CELL - ALLEY_W 就是拐弯段长度）
const ALLEY_COUNT := {"hub": 3, "arena": 1, "light": 3, "dense": 1}   # 每关 1 条或 3 条

## 石门：每处「房间 ↔ 通道」的连接口一扇。靠近花 1 积分开，两扇门缩进墙里，之后常开。
const DOOR_H := 5.6                 # 门扇高度（上面用石头过梁封到天花板）
const DOOR_THICK := 0.55
const DOOR_OPEN_TIME := 1.6
const DOOR_COST := 1

## 骷髅商店：中央广场西墙边那一格，背贴着墙，柜台朝东对着喷泉。
## 摊位只占一格地面，几何会往旁边探出去一点，不影响西侧走廊门洞的通行。
const SHOP_CELL := Vector2i(21, 26)
const SHOP_FACE := Vector3(1.0, 0.0, 0.0)      # 柜台正面朝向（世界）：正东
const SHOP_WALL_GAP := 1.05                    # 摊位原点离格心的反向偏移，正好让篷子后沿贴住墙面
const OVEN_OFFSET := Vector3(2.9, 0.0, -0.35)  # 烤炉相对摊位原点（局部坐标）：侧后方，别顶进墙
const TABLE_OFFSET := Vector3(1.30, 0.0, 0.52) # 煎蛋小桌相对烤炉（局部坐标）：摆在锅的右手边
const TABLE_CAP := 9                           # 桌上最多摞 9 个煎蛋（3×3 摆开）

## 基因提取站 / 装备兑换站：挨着骷髅摊南侧的西墙，和商店一样柜台朝东对着喷泉。
## 两站各占一格，玩家从广场中心走过来先看到商店，再往南是基因站、装备站。
const GENE_CELL := Vector2i(21, 27)
const GEAR_CELL := Vector2i(21, 28)
const STATION_WALL_GAP := 0.95                 # 站点原点离格心的反向偏移，背板贴墙
const STATION_STAND := 2.6                     # 站在站点原点以东多远的距离能操作

const DIRS4 := [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const DIRS8 := [
	Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1),
	Vector2i(1, 1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(-1, -1),
]

## 通道：两格宽（10.2 米），把广场和支路串起来
const CORRIDORS := [
	Rect2i(24, 17, 2, 4),    # 广场 → 北中庭
	Rect2i(24, 8, 2, 2),     # 北中庭 → 北柱廊
	Rect2i(24, 30, 2, 4),    # 广场 → 南废墟
	Rect2i(30, 24, 4, 2),    # 广场 → 东看台
	Rect2i(41, 24, 2, 2),    # 东看台 → 东深巷
	Rect2i(17, 24, 4, 2),    # 广场 → 西机库
	Rect2i(8, 24, 2, 2),     # 西机库 → 西回廊
]

const Art := preload("res://scripts/art.gd")
const BossEgg := preload("res://scripts/boss_egg.gd")   # 货架上那颗蛋直接复用玩家扔的那种模型
const ChickenCage := preload("res://scripts/chicken_cage.gd")   # 货架上的鸡笼复用世界里的篮子模型

var grid := PackedByteArray()            # 1 = 墙
var nests: Array[Vector3] = []           # 全部鸡窝的世界坐标（每房四个）
var nest_cells: Array[Vector2i] = []     # 同上，格子坐标
var doors: Array = []                    # 石门（字典，见 _make_door）
var shop: Node3D = null                  # 骷髅商店摊位（柜台 + 货架 + 布篷 + 老板）
var oven: Node3D = null                  # 烤炉：买下平底锅之后才由 spawn_oven() 建出来
var oven_table: Node3D = null            # 烤炉旁的煎蛋小桌（跟着烤炉一起建/一起消失）
var table_slots: Array = []              # 桌上 9 个煎蛋模型的槽位，空槽 visible=false
var table_filled := 0                    # 桌上现在摆着几个煎蛋
var shop_pos := Vector3.ZERO             # 柜台前的站位点（世界坐标）
var oven_pos := Vector3.ZERO             # 烤炉前的站位点（世界坐标）
var shop_items: Array = []               # 货架上的货：见 _shelf_add_item()
var shop_skull: Node3D = null            # 骷髅老板（会转头看你）
var _shop_skull_yaw := 0.0

## 两个功能站：模型归 world，扣蛋 / 发货归 main（和商店一样的分工）
var gene_station: Node3D = null
var gear_station: Node3D = null
var gene_pos := Vector3.ZERO             # 基因站前的站位点（世界坐标）
var gear_pos := Vector3.ZERO             # 装备站前的站位点（世界坐标）
var station_items: Array = []            # 交互点：见 _station_add_item()
## 货架价签上的数字。真正的定价在 main.gd（PAN_COST / BOSS_EGG_COST），
## 由 set_shop_prices() 在建图之前推进来 —— 一张价签和扣钱永远用同一个数。
var shop_prices := {"pan": 50, "boss_egg": 150, "cage": 120}
var dist := PackedInt32Array()           # BFS 距离场（格子数），-1 = 不可达
var flow_cell := Vector2i(-1, -1)
var flow_target := Vector3.ZERO          # 上一帧流场的目标（鸡在暗巷里时要朝它走）
var _rng := RandomNumberGenerator.new()

var _cell_scale := {}                    # Vector2i -> Vector3，墙模块的缩放（矮墙 / 瓦砾）
var _no_wall := {}                       # Vector2i -> true，占格但用自定义几何（喷泉）
var _nest_set := {}                      # Vector2i -> true，鸡窝格：装饰不许占
var _door_cells := {}                    # 门洞格 -> 石门，同时用于寻路、碰撞和灯具布局
var _wall_vcount := 0                    # 铺墙面时已写入的顶点数（SurfaceTool 没有 get_vertex_count）
var _lamp_parts: Array = []              # 灯条几何，最后合成一个网格

## 拐角暗巷（见 ALLEY_W 注释）
var alley_cells := {}                    # Vector2i -> {"out":Vector2i, "lat":Vector2i, "ri":int}
var alley_nests: Array[Vector3] = []     # 巷底鸡窝的世界坐标
var alley_nest_cells: Array[Vector2i] = []   # 巷底鸡窝所在的巷格
var alley_mask := PackedByteArray()      # 1 = 巷格：网格上算可通行，几何上仍是墙
var _mouth_set := {}                     # 巷口格（房间边上那格）：装饰不许封住它

## 房间清单：kind 决定装饰风格，exits 决定门在哪几面（避免装饰堵门）
var ROOMS: Array = [
	{"rect": PLAZA, "kind": "hub", "name": "中央公园广场",
		"color": Color(0.25, 0.88, 0.72), "exits": ["N", "S", "E", "W"]},
	{"rect": ARENA_N, "kind": "arena", "name": "北 · 静默中庭",
		"color": Color(0.95, 0.72, 0.30), "exits": ["N", "S"]},
	{"rect": MAZE_N, "kind": "light", "name": "北 · 柱廊残响",
		"color": Color(0.70, 0.45, 0.98), "exits": ["S"]},
	{"rect": ARENA_E, "kind": "arena", "name": "东 · 断裂看台",
		"color": Color(0.95, 0.72, 0.30), "exits": ["W", "E"]},
	{"rect": MAZE_E, "kind": "dense", "name": "东 · 叠笼深巷",
		"color": Color(1.00, 0.42, 0.38), "exits": ["W"]},
	{"rect": ARENA_W, "kind": "arena", "name": "西 · 锈蚀机库",
		"color": Color(0.95, 0.72, 0.30), "exits": ["W", "E"]},
	{"rect": MAZE_W, "kind": "light", "name": "西 · 断桥回廊",
		"color": Color(0.62, 0.55, 0.98), "exits": ["E"]},
	{"rect": MAZE_S, "kind": "dense", "name": "南 · 入口废墟",
		"color": Color(1.00, 0.44, 0.52), "exits": ["N"]},
]


## 货架价签要显示的数字，由 main 在建图之前推进来（PAN_COST / BOSS_EGG_COST / CAGE_COST）
func set_shop_prices(pan: int, egg: int, cage: int = 120) -> void:
	shop_prices = {"pan": pan, "boss_egg": egg, "cage": cage}


func build(seed_value: int = 0) -> void:
	_rng.seed = seed_value if seed_value != 0 else 20261129
	prepare_grid()
	_build_floor()
	_build_walls()
	_build_alley_geometry()               # 拐角暗巷：墙里的 L 形缝 + 巷底暖光
	_build_ceiling()
	_build_doors()                        # 必须在吊灯之前：门下的吊灯要跳过
	_build_corridor_lamps()
	_build_room_lights()
	_build_spawn_lights()                 # 复活点房间：四角紫光 + 星空顶
	_build_room_rings()
	_build_fountain()
	_build_shop()                        # 喷泉旁的骷髅商店
	_build_stations()                    # 商店南侧：基因提取站 + 装备兑换站
	_build_braziers()
	_build_nests()
	_build_nest_huts()
	dist.resize(GRID * GRID)
	dist.fill(-1)


# ---------------------------------------------------------------- 网格：只挖格子，不建几何
## 布局开挖 → 房间装饰占格 → 封边。gen_test.gd 会单独调用它做无渲染验收。
func prepare_grid() -> void:
	grid.resize(GRID * GRID)
	grid.fill(1)
	_cell_scale.clear()
	_no_wall.clear()
	alley_cells.clear()
	alley_mask.resize(GRID * GRID)
	alley_mask.fill(0)

	for r in ROOMS:
		_carve_rect(r["rect"])
	for c in CORRIDORS:
		_carve_rect(c)

	_plan_alleys()                       # 先挖拐角暗巷：巷口要开在房间边上，得赶在装饰之前占位
	_decorate()                          # 再摆柱子和掩体（会跳过巷口格）：鸡窝才知道该藏在谁背后
	_build_nest_layout()                 # 最后定鸡窝：巷底 + 掩体背面
	_seal_border()


## 每间房四个鸡窝，两种藏法：
##   1) 巷底 —— 每间房挖 1 条或 3 条拐角暗巷，尽头的死角各放一个（藏得最深，完全看不见）
##   2) 掩体背面 —— 剩下的放在柱子 / 石垛 / 迷宫墙的背面（背对房间中心的一侧）
## 装饰先跑完，所以这里挑的全是「已经被装饰判定为空地」的格子，不会出现鸡窝埋进石头里的情况。
func _build_nest_layout() -> void:
	nest_cells.clear()
	_nest_set.clear()
	alley_nests.clear()
	alley_nest_cells.clear()

	for ri in ROOMS.size():
		var rect: Rect2i = ROOMS[ri]["rect"]
		var used: Array = []

		# ---- 1) 巷底鸡窝 ----
		for key in alley_cells:
			var cell: Vector2i = key
			var a: Dictionary = alley_cells[cell]
			if int(a["ri"]) != ri:
				continue
			var sa: Vector2i = a["s"]
			var ta: Vector2i = a["t"]
			var cc := _cell_center(float(cell.x), float(cell.y))
			# 巷底正中：沿 -s、-t 各退 1.45 米，正好在拐弯段中间、离尽头墙 1.1 米
			var back: float = CELL * 0.5 - ALLEY_W * 0.5
			var pos := Vector3(
				cc.x - float(sa.x) * back - float(ta.x) * back, 0.0,
				cc.y - float(sa.y) * back - float(ta.y) * back)
			alley_nests.append(pos)
			alley_nest_cells.append(cell)
			used.append(cell)

		# ---- 2) 掩体背面 ----
		var need: int = 4 - used.size()
		for nc: Vector2i in _cover_nest_cells(rect, need):
			if is_wall(nc.x, nc.y):
				continue
			nest_cells.append(nc)
			_nest_set[nc] = true
			used.append(nc)

		# ---- 3) 兜底：掩体不够就退回旧的固定角 ----
		if used.size() < 4:
			var offs: Array = NEST_OFFS
			match String(ROOMS[ri]["kind"]):
				"hub":
					offs = NEST_OFFS_HUB
				"dense":
					offs = NEST_OFFS_MAZE
			for o: Vector2i in offs:
				if used.size() >= 4:
					break
				var c: Vector2i = rect.position + o
				if not _rect_has(rect, c) or is_wall(c.x, c.y) or used.has(c):
					continue
				nest_cells.append(c)
				_nest_set[c] = true
				used.append(c)


# ---------------------------------------------------------------- 拐角暗巷
## 给每间房挑外墙格，挖 L 形暗巷。选格条件很严：那一格本身是实心墙，
## 只有朝向房间的一面是空的（巷口），剩下七面全是实心墙 —— 巷道因此被墙彻底包住。
func _plan_alleys() -> void:
	for ri in ROOMS.size():
		var rect: Rect2i = ROOMS[ri]["rect"]
		var want: int = int(ALLEY_COUNT.get(String(ROOMS[ri]["kind"]), 1))
		var picked := _pick_spread(_alley_candidates(rect), want)
		for p in picked:
			_make_alley(ri, p["cell"], p["out"])


func _alley_candidates(rect: Rect2i) -> Array:
	var res: Array = []
	for out: Vector2i in DIRS4:
		var along_x: bool = out.x != 0
		var span: int = rect.size.x if along_x else rect.size.y
		for i in span:
			var edge: Vector2i
			if along_x:
				edge = Vector2i(
					rect.position.x if out.x < 0 else rect.position.x + rect.size.x - 1,
					rect.position.y + i)
			else:
				edge = Vector2i(
					rect.position.x + i,
					rect.position.y if out.y < 0 else rect.position.y + rect.size.y - 1)
			var cell: Vector2i = edge + out
			if _alley_ok(cell, out, edge):
				res.append({"cell": cell, "out": out})
	return res


func _alley_ok(cell: Vector2i, out: Vector2i, edge: Vector2i) -> bool:
	if not _inb(cell.x, cell.y):
		return false
	if cell.x < 1 or cell.y < 1 or cell.x > GRID - 2 or cell.y > GRID - 2:
		return false                       # 不许挖进最外圈，否则暗巷会捅穿地图边界
	if grid[_idx(cell.x, cell.y)] != 1:
		return false
	if _no_wall.has(cell) or alley_cells.has(cell):
		return false
	if is_wall(edge.x, edge.y):
		return false                       # 巷口必须对着房间里的空地
	# s 轴指向房间（巷口在 +s 那一面）。除了 +s 一侧，其余五个方向（左右两侧、巷底、
	# 巷底的两个斜角）都必须是实心墙，巷道才被彻底包住；+s 一侧的两条斜角允许是房间空地。
	var s_axis := Vector2i(-out.x, -out.y)
	for d: Vector2i in DIRS8:
		if d.x * s_axis.x + d.y * s_axis.y > 0:
			continue
		var n: Vector2i = cell + d
		if not _inb(n.x, n.y) or grid[_idx(n.x, n.y)] != 1:
			return false
		# 邻居是另一条暗巷：它在几何上仍然是墙，除非它的巷口正对着我（那样两条巷会打通）
		if alley_cells.has(n):
			var s2: Vector2i = alley_cells[n]["s"]
			var toward: Vector2i = cell - n
			if toward.x * s2.x + toward.y * s2.y > 0:
				return false
	return true


## 从候选里挑 want 个，尽量分散在房间的不同方位
func _pick_spread(cands: Array, want: int) -> Array:
	var pool := cands.duplicate()
	var picked: Array = []
	if pool.is_empty() or want <= 0:
		return picked
	picked.append(pool.pop_at(_rng.randi() % pool.size()))
	while picked.size() < want and not pool.is_empty():
		var best_i := 0
		var best_d := -1.0
		for i in pool.size():
			var c: Vector2i = pool[i]["cell"]
			var dmin := 1e30
			for p in picked:
				var pc: Vector2i = p["cell"]
				dmin = minf(dmin, float((c - pc).length_squared()))
			if dmin > best_d:
				best_d = dmin
				best_i = i
		picked.append(pool.pop_at(best_i))
	return picked


func _make_alley(ri: int, cell: Vector2i, out: Vector2i) -> void:
	# 局部坐标轴：s 轴指向房间（巷口在 +s），t 轴是拐弯方向（长巷贴 +t 一侧，巷底在 -t）
	var s_axis := Vector2i(-out.x, -out.y)
	var t_axis := Vector2i(-out.y, out.x)
	if _rng.randf() < 0.5:
		t_axis = -t_axis                  # 左右拐随机，别让八条巷子长得一样
	_no_wall[cell] = true                 # 这一格不出默认墙面，由 _build_alley_geometry 自己出
	alley_cells[cell] = {"s": s_axis, "t": t_axis, "ri": ri}
	alley_mask[_idx(cell.x, cell.y)] = 1  # 网格上算可通行，巷里孵出的鸡才走得出来
	_mouth_set[cell + s_axis] = true      # 巷口对着的那格房间空地：装饰/迷宫墙都不许占


## 掩体背面：找房间里够高的柱子 / 石垛，把鸡窝放在它背对房间中心的那一侧
func _cover_nest_cells(rect: Rect2i, need: int) -> Array:
	var res: Array = []
	if need <= 0:
		return res
	var center := _rect_center_cell(rect)
	var cands: Array = []
	for key in _cell_scale:
		var cell: Vector2i = key
		if not _rect_has(rect, cell):
			continue
		var sc: Vector3 = _cell_scale[cell]
		var h: float = sc.y * WALL_H
		if h < 1.4:
			continue                      # 太矮的瓦砾挡不住视线，不算掩体
		var d: Vector2i = cell - center
		var outward: Vector2i
		if absi(d.x) >= absi(d.y):
			outward = Vector2i(signi(d.x), 0)
		else:
			outward = Vector2i(0, signi(d.y))
		if outward == Vector2i.ZERO:
			continue
		var n: Vector2i = cell + outward
		if not _rect_has(rect, n) or is_wall(n.x, n.y):
			continue
		cands.append({"cell": n, "h": h})

	cands.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return float(a["h"]) > float(b["h"]))

	for c in cands:
		if res.size() >= need:
			break
		var cell: Vector2i = c["cell"]
		if res.has(cell):
			continue
		res.append(cell)

	# 掩体后面排不到位置，就在房间内圈找空地补上
	if res.size() < need:
		for gz in range(rect.position.y + 1, rect.position.y + rect.size.y - 1):
			for gx in range(rect.position.x + 1, rect.position.x + rect.size.x - 1):
				if res.size() >= need:
					break
				var c := Vector2i(gx, gz)
				if is_wall(gx, gz) or res.has(c):
					continue
				res.append(c)
	return res


func _rect_has(r: Rect2i, c: Vector2i) -> bool:
	return c.x >= r.position.x and c.x < r.position.x + r.size.x \
			and c.y >= r.position.y and c.y < r.position.y + r.size.y


## 暗巷几何：一格 5.1 × 5.1 的墙块内部挖掉一个 L 形通道，剩下一块 2.9 × 2.9 的实心内芯。
## 内芯的三个面（朝巷口、朝拐弯段、朝尽头段）自己铺四边形，其余面交给邻居墙格去画，
## 所以新几何和原墙面严丝合缝，不会出现双层墙面打架。
func _build_alley_geometry() -> void:
	if alley_cells.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_wall_vcount = 0

	var body := StaticBody3D.new()
	body.name = "AlleyWalls"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	add_child(body)

	var half := CELL * 0.5
	var core := (CELL - ALLEY_W) * 0.5        # 内芯半边长 = 1.45
	var s_min := -half + ALLEY_W              # 内芯沿 s 的近端（靠巷底一侧）= -0.35
	var t_max := -half + core * 2.0           # 内芯沿 t 的远端（靠长巷一侧）= 0.35
	var back := half - ALLEY_W * 0.5          # 巷底中心到格心的距离 = 1.45

	for key in alley_cells:
		var cell: Vector2i = key
		var a: Dictionary = alley_cells[cell]
		var sa: Vector2i = a["s"]
		var ta: Vector2i = a["t"]
		var base := cell_center(cell.x, cell.y)
		var dir_s := Vector3(float(sa.x), 0.0, float(sa.y))
		var dir_t := Vector3(float(ta.x), 0.0, float(ta.y))

		# 内芯三个可见面：朝巷底一侧、朝房间那一面（巷口旁边那面墙）、朝长巷一侧
		_alley_face(st, base, dir_s, dir_t, true, s_min, -half, t_max, -dir_s)
		_alley_face(st, base, dir_s, dir_t, true, half, -half, t_max, dir_s)
		_alley_face(st, base, dir_s, dir_t, false, t_max, s_min, half, dir_t)

		# 内芯碰撞：一整块 2.9 × 10 × 2.9
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(core * 2.0, WALL_H, core * 2.0)
		cs.shape = shape
		cs.position = base + dir_s * (ALLEY_W * 0.5) + dir_t * (-ALLEY_W * 0.5)
		body.add_child(cs)
		var corner := Vector2(cs.position.x - core, cs.position.z - core)
		a["solid_rect"] = Rect2(corner, Vector2.ONE * core * 2.0)

		# 巷底暖光：从巷口漏出来的一点光，是玩家发现这条缝的唯一线索
		var lamp := OmniLight3D.new()
		# 灯挂在巷口内侧：既能照亮整条巷子，又从巷口往房间里漏出一小片暖光堤
		lamp.position = base + dir_s * (half - 0.5) + dir_t * (half - ALLEY_W * 0.5) + Vector3(0, 2.2, 0)
		lamp.light_color = Color(1.0, 0.78, 0.48)
		lamp.light_energy = 2.3
		lamp.omni_range = 5.5
		lamp.omni_attenuation = 0.9
		lamp.shadow_enabled = false
		add_child(lamp)

	st.generate_tangents()
	st.set_material(_wall_material())
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	var mi := MeshInstance3D.new()
	mi.name = "AlleyWalls"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


## 暗巷的一个墙面。along_s = true 表示面落在「沿 out 的某个 t 值」上，反之亦然。
func _alley_face(st: SurfaceTool, base: Vector3, dir_s: Vector3, dir_t: Vector3,
		along_s: bool, fixed: float, a0: float, a1: float, n: Vector3) -> void:
	var p0: Vector3 = base + dir_s * (fixed if along_s else a0) + dir_t * (a0 if along_s else fixed)
	var p1: Vector3 = base + dir_s * (fixed if along_s else a1) + dir_t * (a1 if along_s else fixed)
	var y0 := 0.0
	var y1 := WALL_H
	_wall_quad(st,
		Vector3(p0.x, y0, p0.z), Vector3(p1.x, y0, p1.z),
		Vector3(p1.x, y1, p1.z), Vector3(p0.x, y1, p0.z), n)


## 世界坐标是否落在某条暗巷的实际通道里（格子算「可通行」，但几何上是条 2.2 米宽的缝，
## 视线判定要按真实形状算，不然隔着石头也能看见巷底）
func _in_alley_tunnel(cell: Vector2i, p: Vector3) -> bool:
	var a: Dictionary = alley_cells.get(cell, {})
	if a.is_empty():
		return true
	var sa: Vector2i = a["s"]
	var ta: Vector2i = a["t"]
	var cc := _cell_center(float(cell.x), float(cell.y))
	var d := Vector2(p.x - cc.x, p.z - cc.y)
	var s: float = d.x * float(sa.x) + d.y * float(sa.y)
	var t: float = d.x * float(ta.x) + d.y * float(ta.y)
	var half := CELL * 0.5
	# 长巷贴 +t 一侧（巷口 → 拐弯），拐弯段贴 -s 一侧（拐弯 → 巷底）
	var leg_a: bool = t >= half - ALLEY_W and t <= half and s >= -half and s <= half
	var leg_b: bool = s >= -half and s <= -half + ALLEY_W and t >= -half and t <= half
	return leg_a or leg_b


func _idx(gx: int, gz: int) -> int:
	return gz * GRID + gx


func _inb(gx: int, gz: int) -> bool:
	return gx >= 0 and gx < GRID and gz >= 0 and gz < GRID


func is_wall(gx: int, gz: int) -> bool:
	if not _inb(gx, gz):
		return true
	var i := _idx(gx, gz)
	if grid[i] != 1:
		return false
	return alley_mask[i] == 0            # 巷格：几何上是墙，寻路上当空地（不然巷里的鸡出不来）


func _carve_rect(r: Rect2i) -> void:
	for gz in range(r.position.y, r.position.y + r.size.y):
		for gx in range(r.position.x, r.position.x + r.size.x):
			if _inb(gx, gz):
				grid[_idx(gx, gz)] = 0


## 占一格障碍：默认用整块墙模块，scale 可以把它压成矮垛 / 瓦砾
func _block(cell: Vector2i, scale: Vector3) -> void:
	if not _inb(cell.x, cell.y):
		return
	if _nest_set.has(cell):
		return                           # 鸡窝格永远留空，装饰不许占
	if _mouth_set.has(cell):
		return                           # 暗巷巷口：堵上这条巷子就废了
	grid[_idx(cell.x, cell.y)] = 1
	_cell_scale[cell] = scale


func _rect_center_cell(r: Rect2i) -> Vector2i:
	return r.position + r.size / 2


# ---------------------------------------------------------------- 房间装饰（只打格子）
func _decorate() -> void:
	for r in ROOMS:
		var rect: Rect2i = r["rect"]
		var exits: Array = r["exits"]
		match String(r["kind"]):
			"hub":
				_decor_hub(rect)
			"arena":
				_decor_arena(rect, exits)
			"light":
				_decor_colonnade(rect, exits)
			"dense":
				_decor_dense(rect, exits)
	for r in ROOMS:
		_connect_mouths(r["rect"])


## 巷口格虽然被保住不封，但迷宫墙可能把它围死 —— 从巷口朝房间中心打通一条最短的路。
## 只在房间里走，不会捅到房间外面去。
func _connect_mouths(rect: Rect2i) -> void:
	var center := _rect_center_cell(rect)
	for key in _mouth_set:
		var m: Vector2i = key
		if not _rect_has(rect, m):
			continue
		var cur := m
		for _guard in 12:
			var d: Vector2i = center - cur
			if d == Vector2i.ZERO:
				break
			var step := Vector2i(signi(d.x), 0) if absi(d.x) >= absi(d.y) else Vector2i(0, signi(d.y))
			var nxt: Vector2i = cur + step
			if not _rect_has(rect, nxt):
				break
			if not is_wall(nxt.x, nxt.y):
				break                     # 已经接到空地上，通了
			grid[_idx(nxt.x, nxt.y)] = 0
			_cell_scale.erase(nxt)
			cur = nxt


## 广场：正中一座喷泉（占一格，几何单独建），四角四个火盆矮台
func _decor_hub(rect: Rect2i) -> void:
	var c := _rect_center_cell(rect)
	_block(c, Vector3.ONE)
	_no_wall[c] = true                       # 这一格由 _build_fountain 自己出几何
	for off in [Vector2i(-2, -2), Vector2i(2, -2), Vector2i(-2, 2), Vector2i(2, 2)]:
		_block(c + off, Vector3(0.34, 0.16, 0.34))


## 空旷战场：四角瓦砾 + 没有出口的两面各放一道低掩体（中间留空，保持开阔）
func _decor_arena(rect: Rect2i, exits: Array) -> void:
	var c := _rect_center_cell(rect)
	var far := 2
	for off in [Vector2i(-far, -far), Vector2i(far, -far), Vector2i(-far, far), Vector2i(far, far)]:
		var s := 0.42 + _rng.randf() * 0.16
		_block(c + off, Vector3(s, 0.18 + _rng.randf() * 0.16, s))
	if not exits.has("W"):
		_block(Vector2i(rect.position.x + 1, c.y), Vector3(0.6, 0.26, 1.0))
	if not exits.has("E"):
		_block(Vector2i(rect.position.x + rect.size.x - 2, c.y), Vector3(0.6, 0.26, 1.0))
	if not exits.has("N"):
		_block(Vector2i(c.x, rect.position.y + 1), Vector3(1.0, 0.26, 0.6))
	if not exits.has("S"):
		_block(Vector2i(c.x, rect.position.y + rect.size.y - 2), Vector3(1.0, 0.26, 0.6))


## 柱廊厅：绕一圈残柱，中间 3×3 空出来给鸡窝；门口那两根柱子跳过，别堵路
func _decor_colonnade(rect: Rect2i, exits: Array) -> void:
	var ring := [
		Vector2i(1, 1), Vector2i(1, 5), Vector2i(5, 1), Vector2i(5, 5),
		Vector2i(3, 1), Vector2i(3, 5), Vector2i(1, 3), Vector2i(5, 3),
	]
	for rel: Vector2i in ring:
		if rel.x == 3:
			if exits.has("N") and rel.y == 1:
				continue
			if exits.has("S") and rel.y == 5:
				continue
		if rel.y == 3:
			if exits.has("W") and rel.x == 1:
				continue
			if exits.has("E") and rel.x == 5:
				continue
		var broken: bool = _rng.randf() < 0.3
		var h: float = (0.3 + _rng.randf() * 0.2) if broken else (0.82 + _rng.randf() * 0.16)
		# 0.66 个格子宽 ≈ 3.4 米见方的柱子：整格宽的方块看着像一段墙，
		# 柱廊得看出是一根根立着的柱子
		_block(rect.position + rel, Vector3(0.66, h, 0.66))


## 密集迷宫：房间内做 7×7 DFS 迷宫，只把出口那两格打通
func _decor_dense(rect: Rect2i, exits: Array) -> void:
	var n: int = rect.size.x
	var g := _maze(n)

	for e in exits:
		for i in [2, 3]:
			match String(e):
				"N":
					g[0][i] = 0
					g[1][i] = 0
				"S":
					g[n - 1][i] = 0
					g[n - 2][i] = 0
				"W":
					g[i][0] = 0
					g[i][1] = 0
				"E":
					g[i][n - 1] = 0
					g[i][n - 2] = 0

	# 迷宫墙必须严格满高（scale.y = 1.0 == WALL_H == 10 米）。
	# 矮一点点都不行：天花板底面在 9.7 米，墙只有 9.4 米的话，墙顶和天花板之间会留一条缝，
	# 站在房间里抬头就是一线天空，看上去就像"这面墙是透的"。
	# 之前这里还在随机砍到 0.2~0.34（2~3.4 米），整间房更是能直接看穿。
	for z in n:
		for x in n:
			if g[z][x] != 1:
				continue
			_block(rect.position + Vector2i(x, z), Vector3.ONE)

	_open_single_dead_ends(rect)


## 消掉单格死角：一个格只剩一个出口时，朝「已经比较通」的方向再打通一格。
## 复杂迷宫允许有大回环，但不能有走进去就只有一条路退出来的死胡同（用户明确要求）。
func _open_single_dead_ends(rect: Rect2i) -> void:
	for _pass in 3:
		for gz in range(rect.position.y, rect.position.y + rect.size.y):
			for gx in range(rect.position.x, rect.position.x + rect.size.x):
				if is_wall(gx, gz):
					continue
				var exits := 0
				for d: Vector2i in DIRS4:
					if not is_wall(gx + d.x, gz + d.y):
						exits += 1
				if exits > 1:
					continue
				var best := Vector2i(-1, -1)
				var best_n := -1
				for d: Vector2i in DIRS4:
					var wall_cell := Vector2i(gx + d.x, gz + d.y)
					if not _rect_has(rect, wall_cell) or not is_wall(wall_cell.x, wall_cell.y):
						continue
					if _no_wall.has(wall_cell) or alley_cells.has(wall_cell):
						continue
					var m := 0
					for e: Vector2i in DIRS4:
						if not is_wall(wall_cell.x + e.x, wall_cell.y + e.y):
							m += 1
					if m > best_n:
						best_n = m
						best = wall_cell
				if best_n < 0:
					continue
				grid[_idx(best.x, best.y)] = 0
				_cell_scale.erase(best)


## DFS 挖迷宫，返回 n×n 的 0/1 网格（1 = 墙）。n 取奇数。
func _maze(n: int) -> Array:
	var g := []
	for z in n:
		var row := []
		row.resize(n)
		row.fill(1)
		g.append(row)
	g[1][1] = 0
	var stack: Array[Vector2i] = [Vector2i(1, 1)]
	while not stack.is_empty():
		var cur: Vector2i = stack[stack.size() - 1]
		var opts: Array[Vector2i] = []
		for d in DIRS4:
			var nx: int = cur.x + d.x * 2
			var nz: int = cur.y + d.y * 2
			if nx > 0 and nx < n - 1 and nz > 0 and nz < n - 1 and g[nz][nx] == 1:
				opts.append(Vector2i(nx, nz))
		if opts.is_empty():
			stack.pop_back()
			continue
		var pick: Vector2i = opts[_rng.randi() % opts.size()]
		g[(cur.y + pick.y) >> 1][(cur.x + pick.x) >> 1] = 0
		g[pick.y][pick.x] = 0
		stack.append(pick)
	# 随机打洞：制造回环，别让迷宫全是死路
	for z in range(1, n - 1):
		for x in range(1, n - 1):
			if g[z][x] == 1 and _rng.randf() < 0.12:
				g[z][x] = 0
	return g


## 最外一圈无论如何都要是墙，玩家跑不出地图
func _seal_border() -> void:
	for gx in GRID:
		grid[_idx(gx, 0)] = 1
		grid[_idx(gx, GRID - 1)] = 1
	for gz in GRID:
		grid[_idx(0, gz)] = 1
		grid[_idx(GRID - 1, gz)] = 1


# ---------------------------------------------------------------- 地面
func _build_floor() -> void:
	# 地面模块是 130.4 米见方（旧地图尺寸）。新图 260 米：整块放大 2 倍铺满，
	# 而不是 2×2 拼接 —— 拼接会在广场正中留一道高度接缝，正好落在玩家出生点眼前。
	var floor_scene := load("res://assets/dungeon_props/floor.glb") as PackedScene
	if floor_scene != null:
		var inst: Node3D = floor_scene.instantiate()
		inst.name = "DungeonFloor"
		inst.scale = Vector3(2.0, 1.0, 2.0)
		var fmi: MeshInstance3D = inst.find_child("Floor", true, false) as MeshInstance3D
		if fmi != null:
			var fm: Material = fmi.material_override
			if fm == null and fmi.mesh.get_surface_count() > 0:
				fm = fmi.mesh.surface_get_material(0)
			if fm is StandardMaterial3D:
				var sm: StandardMaterial3D = fm
				sm.cull_mode = BaseMaterial3D.CULL_DISABLED   # 双面：避免法线朝下时整片地面消失
				sm.albedo_color = Color(0.768, 0.792, 0.84)      # 压暗，贴合深黑地牢色调（雾减弱后地面要靠自身反照率撑住可读性）
		add_child(inst)
	else:
		var ground := MeshInstance3D.new()
		var pm := PlaneMesh.new()
		pm.size = Vector2(GRID * CELL + 8, GRID * CELL + 8)
		ground.mesh = pm
		var gmat := StandardMaterial3D.new()
		gmat.albedo_texture = _make_ground_texture()
		gmat.uv1_scale = Vector3(GRID / 2.0, GRID / 2.0, 1.0)
		gmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		ground.material_override = gmat
		add_child(ground)

	# 地面碰撞：一块厚板，不然玩家会直接掉下世界
	var gbody := StaticBody3D.new()
	gbody.name = "Ground"
	gbody.collision_layer = WALL_LAYER
	gbody.collision_mask = 0
	var gcs := CollisionShape3D.new()
	var gshape := BoxShape3D.new()
	gshape.size = Vector3(GRID * CELL + 8, 2.0, GRID * CELL + 8)
	gcs.shape = gshape
	gcs.position = Vector3(0, -1.0, 0)
	gbody.add_child(gcs)
	add_child(gbody)


# ---------------------------------------------------------------- 墙体
## 整张地图的墙体合成一个网格：只给「露在外面」的平面出几何，实心大地块内部不出面。
## 不再一格一块地摆墙模块 —— 那样每块之间会有接缝，而且模块本身的三角面缠绕方向是反的。
func _build_walls() -> void:
	# 只收集「贴着空地」的格子：完全被墙包住的格子不参与，省掉一堆看不见的面。
	var cells: Array[Vector2i] = []
	for gz in GRID:
		for gx in GRID:
			if grid[_idx(gx, gz)] != 1:
				continue
			var c := Vector2i(gx, gz)
			if _no_wall.has(c):
				continue
			if not _touches_open(gx, gz):
				continue
			cells.append(c)

	# ---- 直接铺「露在外面的平面」，不再一格一块地拼装墙模块 ----
	# 原因（实测过）：dungeon_wall.glb 的三角面是按「从外面看逆时针」建的，而 Godot 的正面是
	# 顺时针，于是每块墙的正面都是反面 ——
	#   · 材质双面时：着色器把法线翻过来，墙面被当成背光面，发灰、发空，看着像透明的；
	#   · 材质单面时：整面墙直接被剔除，模型和碰撞都还在，但眼睛看过去是透的。
	# 这里改成按 Godot 的约定自己铺面：法线显式给出、缠绕统一按「从外看顺时针」，
	# 每格的面都落在精确的平面上，相邻格子共面且首尾相接，
	# 整堵墙从任何角度看都是一整面连续的实心墙（不可能再透过去）。
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_wall_vcount = 0
	for c in cells:
		var p := _cell_center(float(c.x), float(c.y))
		var sc: Vector3 = _cell_scale.get(c, Vector3.ONE)
		var h: float = WALL_H * sc.y
		var hx: float = CELL * 0.5 * sc.x
		var hz: float = CELL * 0.5 * sc.z
		var x0: float = p.x - hx
		var x1: float = p.x + hx
		var z0: float = p.y - hz
		var z1: float = p.y + hz

		for d in [Vector2i(0, -1), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, 0)]:
			var yb: float = _face_base(c, d, h)
			if yb < 0.0:
				continue                      # 被同高或更高的邻居完全挡住
			if d == Vector2i(0, -1):
				_wall_quad(st, Vector3(x0, yb, z0), Vector3(x1, yb, z0), Vector3(x1, h, z0), Vector3(x0, h, z0), Vector3(0, 0, -1))
			elif d == Vector2i(0, 1):
				_wall_quad(st, Vector3(x1, yb, z1), Vector3(x0, yb, z1), Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(0, 0, 1))
			elif d == Vector2i(-1, 0):
				_wall_quad(st, Vector3(x0, yb, z1), Vector3(x0, yb, z0), Vector3(x0, h, z0), Vector3(x0, h, z1), Vector3(-1, 0, 0))
			else:
				_wall_quad(st, Vector3(x1, yb, z0), Vector3(x1, yb, z1), Vector3(x1, h, z1), Vector3(x1, h, z0), Vector3(1, 0, 0))

		# 顶面：矮垛 / 瓦砾的顶是看得见的；满高墙的顶在密闭区被天花板盖住，敞开天窗区从上往下也看得到
		_wall_quad(st, Vector3(x0, h, z0), Vector3(x0, h, z1), Vector3(x1, h, z1), Vector3(x1, h, z0), Vector3(0, 1, 0))

	st.generate_tangents()
	st.set_material(_wall_material())
	var mesh := ArrayMesh.new()
	st.commit(mesh)

	# 碰撞：每格一个方块，和视觉墙面严格重合
	var body := StaticBody3D.new()
	body.name = "Walls"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	add_child(body)
	for c in cells:
		var p := _cell_center(float(c.x), float(c.y))
		var sc: Vector3 = _cell_scale.get(c, Vector3.ONE)
		var height: float = WALL_H * sc.y
		var cs := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(CELL * sc.x, height, CELL * sc.z)
		cs.shape = shape
		cs.position = Vector3(p.x, height * 0.5, p.y)
		body.add_child(cs)

	var mi := MeshInstance3D.new()
	mi.name = "WallBlocks"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


## 一格墙在某个方向上的侧面从哪个高度开始：
##   0.0  = 整面暴露（邻居是空地）
##   >=0  = 邻居更矮，只画邻居顶上那一截（台阶）
##   <0   = 邻居同高或更高，这一面完全看不见，不用出
func _face_base(cell: Vector2i, dir: Vector2i, h: float) -> float:
	var n := cell + dir
	if not _inb(n.x, n.y) or grid[_idx(n.x, n.y)] != 1 or _no_wall.has(n):
		return 0.0
	var nsc: Vector3 = _cell_scale.get(n, Vector3.ONE)
	var nh: float = WALL_H * nsc.y
	if nh >= h - 0.01:
		return -1.0
	return nh


## 铺一个墙面四边形。
## corners 随便给，内部检查 (b-a)×(c-a) 与法线是否同向：
## 同向说明这是「从外看逆时针」，换成 Godot 认的顺时针，保证 CULL_BACK 下从外面可见。
## UV 直接用世界坐标算，砖纹跨格子连续流动，不会在每 5.1 米处重启。
func _wall_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
	if (b - a).cross(c - a).dot(n) > 0.0:
		var tmp := b
		b = d
		d = tmp
	var base: int = _wall_vcount
	st.set_normal(n)
	for v in [a, b, c, d]:
		st.set_uv(_wall_uv(v, n))
		st.add_vertex(v)
	_wall_vcount += 4
	st.add_index(base)
	st.add_index(base + 1)
	st.add_index(base + 2)
	st.add_index(base)
	st.add_index(base + 2)
	st.add_index(base + 3)


## 墙面 UV：一个贴图格 = 5.1 米（与墙格同尺寸），按面朝向选投影轴
func _wall_uv(v: Vector3, n: Vector3) -> Vector2:
	var s: float = 1.0 / CELL
	if absf(n.y) > 0.5:
		return Vector2(v.x, v.z) * s
	if absf(n.x) > 0.5:
		return Vector2(v.z, v.y) * s
	return Vector2(v.x, v.y) * s


## 墙材质：不透明、单面（CULL_BACK）、带法线贴图。
## UV 由几何按世界坐标算好，所以不使用三平面投影 —— 三平面在墙角会把两个方向的砖纹混在一起，
## 砖缝会糊成一片。这里每个面一个干净的正投影，砖纹横平竖直。
func _wall_material() -> Material:
	var mat := StandardMaterial3D.new()
	var alb := load("res://assets/dungeon_wall/wall_albedo.png") as Texture2D
	var nrm := load("res://assets/dungeon_wall/wall_normal.png") as Texture2D
	mat.albedo_texture = alb if alb != null else _make_brick_texture()
	# 贴图本身偏暗（平均 0.24），再乘 0.40 只剩 0.019 线性亮度 —— 以前是靠雾色把墙"糊亮"的，
	# 所以一减弱雾，墙立刻全黑。这里把色调提到 0.74，让砖纹靠顶灯/日光自己亮起来。
	mat.albedo_color = Color(0.82, 0.83, 0.86)
	# 完全哑光：之前留了一点高光，掠射角会映出天空的亮蓝，墙面像蒙了层玻璃/塑料，
	# 看上去就是"半透明的"。石头不该有镜面反射。
	mat.roughness = 0.95
	mat.roughness_texture = load("res://assets/dungeon_wall/wall_roughness.png")
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.ao_enabled = true
	mat.ao_texture = load("res://assets/dungeon_wall/wall_ao.png")
	mat.ao_light_affect = 0.15
	mat.metallic = 0.0
	mat.metallic_specular = 0.0
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if nrm != null:
		mat.normal_enabled = true
		mat.normal_texture = nrm
		mat.normal_scale = 1.0
	return mat


func _touches_open(gx: int, gz: int) -> bool:
	for d in DIRS8:
		if not is_wall(gx + d.x, gz + d.y):
			return true
	return false


func _wall_yaw(gx: int, gz: int) -> float:
	var open_z: bool = not is_wall(gx, gz - 1) or not is_wall(gx, gz + 1)
	if open_z:
		return 0.0
	var open_x: bool = not is_wall(gx - 1, gz) or not is_wall(gx + 1, gz)
	return PI * 0.5 if open_x else 0.0


# ---------------------------------------------------------------- 天花板
## 除了中心花园（喷泉广场）露天，其余所有地方都在 WALL_H 盖顶。
## 三间 Arena 原来留有天窗，现在一并封上 —— 阳光进不来，亮度全靠房间吊灯 + 环境光。
func _build_ceiling() -> void:
	var cmat := StandardMaterial3D.new()
	var wall_tex := load("res://assets/dungeon_wall/wall_albedo.png") as Texture2D
	if wall_tex != null:
		cmat.albedo_texture = wall_tex
	else:
		cmat.albedo_texture = _make_brick_texture()
		cmat.uv1_scale = Vector3(2, 2, 2)
	cmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	cmat.albedo_color = Color(0.70, 0.68, 0.66)
	cmat.cull_mode = BaseMaterial3D.CULL_DISABLED

	var parts: Array = []
	for gz in GRID:
		for gx in GRID:
			if _is_skylight(gx, gz):
				continue
			# 注意：墙格也要铺。矮垛 / 瓦砾的高度不到 WALL_H，只铺空地的话，
			# 那些矮块正上方就是一个个露天方洞，抬头能看到天。
			var c := _cell_center(float(gx), float(gz))
			parts.append({"c": Vector3(c.x, WALL_H, c.y), "s": Vector3(CELL, 0.6, CELL), "m": cmat})
	if parts.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "Ceiling"
	mi.mesh = Art.build_voxel_mesh(parts)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)


## 只有一个地方露天：中心花园。其余房间/走廊/迷宫全部封顶。
func _is_skylight(gx: int, gz: int) -> bool:
	return gx >= PLAZA.position.x and gx < PLAZA.position.x + PLAZA.size.x \
			and gz >= PLAZA.position.y and gz < PLAZA.position.y + PLAZA.size.y


## 走廊吊灯：灯条 + 一盏不投影的暖光，封顶后全靠它照亮
func _build_corridor_lamps() -> void:
	for cr: Rect2i in CORRIDORS:
		var horiz: bool = cr.size.x >= cr.size.y
		var length: int = cr.size.x if horiz else cr.size.y
		var mid: Vector2i = cr.position + cr.size / 2
		for i in range(1, length, 3):
			var cell := Vector2i(cr.position.x + i, mid.y) if horiz else Vector2i(mid.x, cr.position.y + i)
			_lamp_at(cell)

	if _lamp_parts.is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "CeilingLamps"
	mi.mesh = Art.build_voxel_mesh(_lamp_parts)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _lamp_at(cell: Vector2i) -> void:
	if not _inb(cell.x, cell.y) or is_wall(cell.x, cell.y):
		return
	if _door_cells.has(cell):
		return                                  # 门洞上方是石头过梁，灯条会埋进去
	var lmat := StandardMaterial3D.new()
	lmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lmat.albedo_color = Color(1.0, 0.94, 0.80)
	var c := _cell_center(float(cell.x), float(cell.y))
	_lamp_parts.append({"c": Vector3(c.x, WALL_H - 0.38, c.y),
		"s": Vector3(CELL * 0.5, 0.18, CELL * 0.12), "m": lmat})
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(c.x, WALL_H - 0.7, c.y)
	lamp.light_color = Color(1.0, 0.90, 0.74)
	lamp.light_energy = 2.2
	lamp.omni_range = 18.0
	lamp.omni_attenuation = 1.1
	lamp.shadow_enabled = false
	add_child(lamp)


## 每个房间一盏主题色灯：一眼就能分辨自己在哪条支路。
## 只有中央花园露天，其余房间都封了顶 —— 阳光进不来，亮度得靠这盏灯顶上，
## 所以非 hub 的房间灯更强、位置更高（贴着天花板），并挂一块发光板说明光从哪来。
func _build_room_lights() -> void:
	for r in ROOMS:
		var kind := String(r["kind"])
		var closed: bool = kind != "hub"
		var c := _rect_center_world(r["rect"])
		if closed:
			# 迷宫房的几何中心可能正好是墙格，顶灯要挪到最近的空地，不然埋进墙里
			var a := _open_cell_near(r["rect"])
			var cc := _cell_center(float(a.x), float(a.y))
			c = Vector3(cc.x, 0.0, cc.y)
		var col: Color = r["color"]
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(c.x, 9.1 if closed else 7.6, c.z)
		lamp.light_color = col.lerp(Color(1.0, 0.95, 0.88), 0.5)
		lamp.light_energy = 1.55 if closed else 0.85
		lamp.omni_range = 56.0 if closed else 52.0
		lamp.omni_attenuation = 1.15
		lamp.shadow_enabled = false
		add_child(lamp)
		if closed:
			_ceiling_lamp(c, col.lerp(Color(1.0, 0.95, 0.88), 0.45))


## 房间里离几何中心最近的一块空地（迷宫房中心常被墙格占着）
func _open_cell_near(rect: Rect2i) -> Vector2i:
	var mid := rect.position + rect.size / 2
	var best := mid
	var best_d := 1e30
	for z in range(rect.position.y, rect.position.y + rect.size.y):
		for x in range(rect.position.x, rect.position.x + rect.size.x):
			if is_wall(x, z):
				continue
			var dx: float = float(x - mid.x)
			var dz: float = float(z - mid.y)
			var d: float = dx * dx + dz * dz
			if d < best_d:
				best_d = d
				best = Vector2i(x, z)
	return best


## 封顶房间的顶灯：一根不参与光照的发光灯管，只为给"光从哪来"一个交代
func _ceiling_lamp(c: Vector3, col: Color = Color(1.0, 0.94, 0.80)) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	var box := BoxMesh.new()
	box.size = Vector3(CELL * 0.62, 0.18, CELL * 0.14)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = mat
	mi.position = Vector3(c.x, WALL_H - 0.40, c.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 地面主题环：给空旷场地一点读距参照，也标出房间色
func _build_room_rings() -> void:
	for r in ROOMS:
		var kind := String(r["kind"])
		if kind == "dense":
			continue
		var rect: Rect2i = r["rect"]
		if rect == SPAWN_ROOM_RECT:
			continue                     # 复活点不画地面光圈（玩家要求删掉）
		if rect == SPAWN_ROOM_RECT:
			continue                     # 复活点不画地面光圈（玩家要求删掉）
		var c := _rect_center_world(rect)
		var col: Color = r["color"]
		var radius: float = float(mini(rect.size.x, rect.size.y)) * CELL * 0.5
		if kind == "hub":
			_ring(c, radius * 0.30, radius * 0.32, col, 0.10)
			_ring(c, radius * 0.56, radius * 0.575, col, 0.10)
		else:
			_ring(c, radius * 0.42, radius * 0.44, col, 0.26)
			_ring(c, radius * 0.66, radius * 0.675, col, 0.13)


func _ring(center: Vector3, r_in: float, r_out: float, col: Color, alpha: float) -> void:
	var tm := TorusMesh.new()
	tm.inner_radius = r_in
	tm.outer_radius = r_out
	tm.rings = 56
	tm.ring_segments = 6
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(col.r, col.g, col.b, alpha)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = tm
	mi.material_override = mat
	mi.position = Vector3(center.x, 0.06, center.z)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- 骷髅商店
## 中央广场喷泉东南角的小摊：柜台 + 红白条纹布篷 + 一块招牌，老板是个骷髅
## （体素拼的：头骨、肋骨、破斗篷，两个眼窝里各点一颗桔色小火）。
## 正面朝喷泉，所以玩家从广场中心就能看见它。烤炉不在 build 里建 ——
## 要等玩家花 50 金币买下平底锅，才由 spawn_oven() 在摊位侧后方搭起来。
func _build_shop() -> void:
	var node := Node3D.new()
	node.name = "SkullShop"
	var face := SHOP_FACE.normalized()
	# 往墙那边退一点，让篷子后沿（局部 z=-1.5）正好压在墙面上，而不是悬在墙前 1 米
	var home := cell_center(SHOP_CELL.x, SHOP_CELL.y) - face * SHOP_WALL_GAP
	node.position = home
	node.rotation.y = atan2(face.x, face.z)     # 局部 +Z 就是柜台的正面
	add_child(node)
	shop = node
	shop_pos = home + face * 2.7

	var wood := Art.mat(Art.pixel_texture("shop_wood",
		Color("#6b4a2f"), [Color("#7d5837"), Color("#5b3d26"), Color("#86603c")], Color("#3a2617")))
	var wood_dark := Art.mat(Art.pixel_texture("shop_wood_d",
		Color("#46301e"), [Color("#523823"), Color("#3a2718"), Color("#5c4029")], Color("#281a10")))
	var cloth_a := Art.mat(null, Color("#b8443c"))
	var cloth_b := Art.mat(null, Color("#e4d9bd"))
	var bone := Art.mat(null, Color("#ece6d4"))
	var bone_dark := Art.mat(null, Color("#c6bda4"))
	var socket := Art.mat(null, Color("#12141a"))
	var cloak := Art.mat(Art.pixel_texture("shop_cloak",
		Color("#333a4c"), [Color("#3d4559"), Color("#2a3040"), Color("#454e64")], Color("#1e222c")))

	# ---- 柜台 ----
	# 台面留空：货是摆在柜台上的两层小货架上的（见 _build_shelf），
	# 原来那堆「蛋篓、两个罐子」挪走了，不然会和货架腿打架。
	var counter := Art.build_voxel_mesh([
		{"c": Vector3(0, 0.52, 0), "s": Vector3(3.2, 1.04, 0.9), "m": wood},
		{"c": Vector3(0, 1.10, 0), "s": Vector3(3.5, 0.12, 1.06), "m": wood_dark},
		{"c": Vector3(0, 0.52, 0.47), "s": Vector3(2.86, 0.78, 0.05), "m": wood_dark},
	])
	var cm := MeshInstance3D.new()
	cm.mesh = counter
	cm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.add_child(cm)

	# ---- 四根柱子 + 条纹布篷 ----
	var posts := [
		{"c": Vector3(-1.55, 1.50, -1.15), "h": 3.0},
		{"c": Vector3(1.55, 1.50, -1.15), "h": 3.0},
		{"c": Vector3(-1.55, 1.25, 1.28), "h": 2.5},
		{"c": Vector3(1.55, 1.25, 1.28), "h": 2.5},
	]
	var post_parts: Array = []
	for p in posts:
		var c: Vector3 = p["c"]
		post_parts.append({"c": c, "s": Vector3(0.15, float(p["h"]), 0.15), "m": wood_dark})
	var pm := MeshInstance3D.new()
	pm.mesh = Art.build_voxel_mesh(post_parts)
	pm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.add_child(pm)

	# 篷顶：前低后高，倾斜一块；再用红白相间的窄条压在边缘做条纹
	# 前低后高（rot 取正），雨水才往外流；镶边跟着一起倾，不然会像一根悬空的白棍
	var canopy: Array = [
		{"c": Vector3(0, 2.94, -0.02), "s": Vector3(3.75, 0.10, 2.85), "m": cloth_a, "rot": Vector3(0.13, 0, 0)},
		{"c": Vector3(0, 2.76, 1.38), "s": Vector3(3.74, 0.14, 0.12), "m": cloth_b, "rot": Vector3(0.13, 0, 0)},
	]
	var cn := MeshInstance3D.new()
	cn.mesh = Art.build_voxel_mesh(canopy)
	cn.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.add_child(cn)

	# ---- 招牌：木板 + 三颗发光的「金币」----
	var bracket := Art.metal(null, Color("#53545a"))
	var rope := Art.mat(null, Color("#a58b62"))
	var board := Art.build_voxel_mesh([
		{"c": Vector3(-1.12, 2.34, -1.33), "s": Vector3(0.10, 0.68, 0.07), "m": bracket},
		{"c": Vector3(1.12, 2.34, -1.33), "s": Vector3(0.10, 0.68, 0.07), "m": bracket},
		{"c": Vector3(-0.95, 2.81, -1.40), "s": Vector3(0.04, 0.35, 0.04), "m": rope},
		{"c": Vector3(0.95, 2.81, -1.40), "s": Vector3(0.04, 0.35, 0.04), "m": rope},
		{"c": Vector3(0, 2.34, -1.40), "s": Vector3(2.5, 0.66, 0.10), "m": wood},
		{"c": Vector3(0, 2.66, -1.40), "s": Vector3(2.62, 0.08, 0.14), "m": wood_dark},
		{"c": Vector3(0, 2.02, -1.40), "s": Vector3(2.62, 0.08, 0.14), "m": wood_dark},
	])
	var bm := MeshInstance3D.new()
	bm.mesh = board
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(bm)

	var coin_mat := StandardMaterial3D.new()
	coin_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	coin_mat.albedo_color = Color(1.0, 0.76, 0.28)
	var coins_mesh := Art.build_voxel_mesh([
		{"c": Vector3(-0.62, 2.34, -1.33), "s": Vector3(0.26, 0.26, 0.05), "m": coin_mat},
		{"c": Vector3(0.00, 2.34, -1.33), "s": Vector3(0.26, 0.26, 0.05), "m": coin_mat},
		{"c": Vector3(0.62, 2.34, -1.33), "s": Vector3(0.26, 0.26, 0.05), "m": coin_mat},
	])
	var cmi := MeshInstance3D.new()
	cmi.mesh = coins_mesh
	cmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(cmi)

	# ---- 老板：骷髅 ----
	var boss := Node3D.new()
	boss.name = "SkullBoss"
	boss.position = Vector3(0, 0, -0.66)     # 贴着柜台站，别缩在柜台后半米远的地方
	node.add_child(boss)

	var skel: Array = [
		# 斗篷（下摆最宽，往上收）
		{"c": Vector3(0, 0.34, 0.0), "s": Vector3(0.86, 0.68, 0.54), "m": cloak},
		{"c": Vector3(0, 0.86, 0.0), "s": Vector3(0.74, 0.40, 0.46), "m": cloak},
		# 胸腔 + 肋骨
		{"c": Vector3(0, 1.28, 0.0), "s": Vector3(0.48, 0.46, 0.30), "m": bone_dark},
		{"c": Vector3(0, 1.38, 0.02), "s": Vector3(0.44, 0.16, 0.32), "m": bone},
		{"c": Vector3(0, 1.20, 0.02), "s": Vector3(0.40, 0.10, 0.31), "m": bone},
		# 颈 + 头骨
		{"c": Vector3(0, 1.56, 0.0), "s": Vector3(0.15, 0.14, 0.15), "m": bone_dark},
		{"c": Vector3(0, 1.84, 0.0), "s": Vector3(0.52, 0.44, 0.46), "m": bone},      # 颅骨
		{"c": Vector3(0, 1.68, 0.06), "s": Vector3(0.50, 0.08, 0.44), "m": bone_dark}, # 颧骨阴影
		{"c": Vector3(0, 1.60, 0.08), "s": Vector3(0.42, 0.12, 0.38), "m": bone},      # 下颌
		{"c": Vector3(0, 1.92, 0.19), "s": Vector3(0.34, 0.10, 0.10), "m": bone_dark}, # 眉骨阴影
		# 眼窝 / 鼻腔（挖成深洞）
		{"c": Vector3(-0.13, 1.86, 0.21), "s": Vector3(0.16, 0.15, 0.10), "m": socket},
		{"c": Vector3(0.13, 1.86, 0.21), "s": Vector3(0.16, 0.15, 0.10), "m": socket},
		{"c": Vector3(0, 1.73, 0.22), "s": Vector3(0.08, 0.10, 0.07), "m": socket},
		# 牙
		{"c": Vector3(-0.11, 1.54, 0.22), "s": Vector3(0.06, 0.08, 0.05), "m": bone},
		{"c": Vector3(0.00, 1.54, 0.22), "s": Vector3(0.06, 0.08, 0.05), "m": bone},
		{"c": Vector3(0.11, 1.54, 0.22), "s": Vector3(0.06, 0.08, 0.05), "m": bone},
		# 两条胳膊一直伸到台面上，手搭在柜台边 —— 骷髅得有「在接待你」的姿势
		{"c": Vector3(-0.34, 1.22, 0.58), "s": Vector3(0.09, 0.09, 0.78), "m": bone},
		{"c": Vector3(0.34, 1.22, 0.58), "s": Vector3(0.09, 0.09, 0.78), "m": bone},
		{"c": Vector3(-0.34, 1.24, 0.92), "s": Vector3(0.14, 0.10, 0.16), "m": bone_dark},
		{"c": Vector3(0.34, 1.24, 0.92), "s": Vector3(0.14, 0.10, 0.16), "m": bone_dark},
	]
	var sm := MeshInstance3D.new()
	sm.mesh = Art.build_voxel_mesh(skel)
	sm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	boss.add_child(sm)

	# 眼窝里的两点火：不受光的小方块，夜里也能一眼看到老板在
	var eye_glow := StandardMaterial3D.new()
	eye_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_glow.albedo_color = Color(1.0, 0.58, 0.18)
	var em := MeshInstance3D.new()
	em.mesh = Art.build_voxel_mesh([
		{"c": Vector3(-0.13, 1.86, 0.24), "s": Vector3(0.09, 0.09, 0.05), "m": eye_glow},
		{"c": Vector3(0.13, 1.86, 0.24), "s": Vector3(0.09, 0.09, 0.05), "m": eye_glow},
	])
	em.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	boss.add_child(em)

	var eyes := OmniLight3D.new()
	eyes.position = Vector3(0, 1.86, 0.45)
	eyes.light_color = Color(1.0, 0.62, 0.24)
	eyes.light_energy = 0.55
	eyes.omni_range = 3.2
	eyes.shadow_enabled = false
	boss.add_child(eyes)

	# ---- 货架：柜台上的两层展示架，货就摆在上面 ----
	# 玩家站在柜台前、准星对着某件货按 F 就直接买下（不再弹暂停面板）。
	# 每件货脚下有一圈光环（被瞄准时更亮），头顶浮一块 billboard 价签。
	shop_skull = boss
	_build_shelf(node, wood, wood_dark)

	# ---- 摊位灯：暖黄，往柜台前的地面照一片，玩家老远就能看见这里有摊 ----
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.5, 0.6)
	lamp.light_color = Color(1.0, 0.78, 0.46)
	lamp.light_energy = 2.9
	lamp.omni_range = 12.0
	lamp.omni_attenuation = 1.0
	lamp.shadow_enabled = false
	node.add_child(lamp)

	# 货架灯：从篷顶往下打一小片冷白光，货的颜色才看得准（暖黄灯会把青色蛋染成黄蛋）
	var goods_light := OmniLight3D.new()
	goods_light.position = Vector3(0.0, 2.55, 0.15)
	goods_light.light_color = Color(1.0, 0.95, 0.86)
	goods_light.light_energy = 1.4
	goods_light.omni_range = 4.2
	goods_light.omni_attenuation = 1.4
	goods_light.shadow_enabled = false
	node.add_child(goods_light)

	# ---- 柜台碰撞：玩家撞不进去，但绕得过去 ----
	var body := StaticBody3D.new()
	body.name = "ShopCounter"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(3.3, 1.2, 1.0)
	cs.shape = shape
	cs.position = Vector3(0, 0.6, 0)
	body.add_child(cs)
	node.add_child(body)


## 货架：柜台上搭两层高低错落的展示板，平底锅摆左边低的、Boss 蛋摆右边高的。
## 两层高度不同是关键 —— 玩家站在柜台前往下看，准星很容易分辨「瞄的是哪一件」。
## shop_items 每一项：
##   kind   商品键（main 里按它扣钱发货）
##   price  价格（只用来显示，真扣钱在 main）
##   node   货的挂点（会轻微上下浮）
##   model  模型（卖掉之后隐藏）
##   label  Label3D 价签（卖掉之后改成「已售罄」）
##   ring   脚下光环的材质（被瞄准时调亮）
##   pos    世界坐标里的瞄准球心
##   radius 瞄准球半径
func _build_shelf(shop_node: Node3D, wood: Material, wood_dark: Material) -> void:
	shop_items.clear()
	var iron := Art.metal(null, Color("#2b2c33"))
	var iron_hi := Art.metal(null, Color("#4a4c56"))

	# 两块板：左低（1.16 台面上）右高（垫一个木箱），后沿各一块薄挡板
	var boards := Art.build_voxel_mesh([
		{"c": Vector3(-0.98, 1.215, -0.02), "s": Vector3(1.42, 0.09, 0.76), "m": wood},
		{"c": Vector3(-0.98, 1.42, -0.37), "s": Vector3(1.42, 0.42, 0.06), "m": wood_dark},
		{"c": Vector3(0.98, 1.33, -0.04), "s": Vector3(1.24, 0.34, 0.66), "m": wood},
		{"c": Vector3(0.98, 1.545, -0.04), "s": Vector3(1.40, 0.09, 0.74), "m": wood},
		{"c": Vector3(0.98, 1.90, -0.36), "s": Vector3(1.40, 0.62, 0.06), "m": wood_dark},
		# 两根小立柱，把两层板连成一整套货架的样子
		{"c": Vector3(-0.36, 1.50, -0.34), "s": Vector3(0.09, 0.70, 0.09), "m": wood_dark},
		{"c": Vector3(1.62, 1.42, -0.34), "s": Vector3(0.09, 0.52, 0.09), "m": wood_dark},
	])
	var bmi := MeshInstance3D.new()
	bmi.mesh = boards
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	shop_node.add_child(bmi)

	# ---- 1. 铸铁平底锅：平放在左边的低板上，把手朝玩家 ----
	var pan := Node3D.new()
	var pan_body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.30
	cyl.bottom_radius = 0.25
	cyl.height = 0.08
	cyl.radial_segments = 14
	pan_body.mesh = cyl
	pan_body.material_override = iron
	pan_body.position = Vector3(0, 0.06, 0)
	pan_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	pan.add_child(pan_body)

	var rim := MeshInstance3D.new()
	var cyl2 := CylinderMesh.new()
	cyl2.top_radius = 0.325
	cyl2.bottom_radius = 0.325
	cyl2.height = 0.03
	cyl2.radial_segments = 14
	rim.mesh = cyl2
	rim.material_override = iron_hi
	rim.position = Vector3(0, 0.105, 0)
	pan.add_child(rim)

	var handle := MeshInstance3D.new()
	handle.mesh = Art.box_mesh(Vector3(0.10, 0.055, 0.50), iron)
	handle.position = Vector3(0, 0.06, 0.47)
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	pan.add_child(handle)
	var pan_price: int = int(shop_prices.get("pan", 50))
	_shelf_add(shop_node, "pan", pan_price, Vector3(-0.98, 1.26, 0.02), 0.52, pan,
		"铸铁平底锅\n%d 金币" % pan_price, false)

	# ---- 2. Boss 蛋：摆在右边的高板上，自己会转 ----
	BossEgg.ensure_assets()
	var egg := Node3D.new()
	var egg_mi := MeshInstance3D.new()
	egg_mi.mesh = BossEgg._mesh
	egg_mi.material_override = BossEgg._mat
	egg_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	egg_mi.position = Vector3(0, 0.34, 0)
	egg.add_child(egg_mi)
	var egg_price: int = int(shop_prices.get("boss_egg", 150))
	_shelf_add(shop_node, "boss_egg", egg_price, Vector3(0.98, 1.60, 0.02), 0.48, egg,
		"Boss 蛋\n%d 金币" % egg_price, true)

	# ---- 3. 鸡笼：体积比锅和蛋大得多，摆在柜台右前方地面上，像一只待售的笼子 ----
	# 位置要避开前排立柱：放在 z=1.50（立柱在 1.28），从玩家站位看过去柱子不会穿过篮子。
	# 标签单独抬高（label_dy 1.42）：不能吊在笼口里，也不能和上头两块价签打架。
	ChickenCage.ensure_assets()
	var cage := Node3D.new()
	var cage_mi := MeshInstance3D.new()
	cage_mi.mesh = ChickenCage._mesh
	cage_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	cage.add_child(cage_mi)
	var cage_price: int = int(shop_prices.get("cage", 120))
	_shelf_add(shop_node, "cage", cage_price, Vector3(2.15, 0.0, 1.50), 0.58, cage,
		"鸡笼\n%d 金币" % cage_price, false, 1.42)


## 往货架上放一件货：光环 + 货 + 价签，并登记进 shop_items
func _shelf_add(shop_node: Node3D, kind: String, price: int, at: Vector3, radius: float,
		model: Node3D, label_text: String, spin: bool, label_dy: float = 0.95) -> void:
	var holder := Node3D.new()
	holder.position = at
	shop_node.add_child(holder)
	holder.add_child(model)

	# 脚下光环：不受光、加法混合，靠调 albedo 的 alpha 表现「有没有被瞄准」
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.disable_receive_shadows = true
	ring_mat.albedo_color = Color(1.0, 0.84, 0.38, 0.26)
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.80
	tm.outer_radius = radius * 0.95
	tm.rings = 20
	tm.ring_segments = 8
	var ring := MeshInstance3D.new()
	ring.mesh = tm
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ring.position = Vector3(0, 0.03, 0)
	holder.add_child(ring)

	var lb := Label3D.new()
	lb.text = label_text
	lb.font = _shop_font()
	lb.font_size = 52
	lb.pixel_size = 0.0042
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.double_sided = true
	lb.outline_size = 6
	lb.outline_modulate = Color(0.06, 0.04, 0.02, 0.95)
	lb.modulate = Color(1.0, 0.87, 0.44)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.position = Vector3(0, label_dy, 0.0)
	lb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(lb)

	shop_items.append({
		"kind": kind,
		"price": price,
		"node": holder,
		"model": model,
		"label": lb,
		"label_text": label_text,
		"ring": ring_mat,
		"pos": holder.global_position + Vector3(0, 0.22, 0),
		"radius": radius,
		"base_y": at.y,
		"spin": spin,
		"t": 0.0,
		"sold": false,
	})


func _shop_font() -> Font:
	return UIFonts.get_font(700)

## 每帧（只在玩家靠近摊位时调）：骷髅转头看你，货轻轻浮/转
func shop_tick(delta: float, p: Vector3) -> void:
	if shop == null or not is_instance_valid(shop):
		return
	if shop_skull != null and is_instance_valid(shop_skull):
		var local: Vector3 = shop.to_local(p)
		var want: float = clampf(atan2(local.x, local.z), -0.6, 0.6)
		_shop_skull_yaw = lerpf(_shop_skull_yaw, want, minf(1.0, delta * 2.6))
		shop_skull.rotation.y = _shop_skull_yaw
	for it in shop_items:
		var holder: Node3D = it["node"]
		if not is_instance_valid(holder) or bool(it["sold"]):
			continue
		it["t"] = float(it["t"]) + delta
		var tt: float = float(it["t"])
		holder.position.y = float(it["base_y"]) + sin(tt * 1.6) * 0.03
		if bool(it["spin"]):
			var mdl: Node3D = it["model"]
			if mdl != null:
				mdl.rotation.y = tt * 0.8


## 准星瞄中某件货 → 它的光环亮起来；瞄其它地方（或全部卖掉）→ 都暗下去
func shop_highlight(kind: String) -> void:
	for it in shop_items:
		var m: StandardMaterial3D = it["ring"]
		var on: bool = String(it["kind"]) == kind and not bool(it["sold"])
		m.albedo_color = Color(1.0, 0.84, 0.38, 0.72 if on else 0.24)


## 卖掉了：隐藏模型、价签改成「已售罄」、光环熄灭
func shop_mark_sold(kind: String) -> void:
	for it in shop_items:
		if String(it["kind"]) != kind:
			continue
		it["sold"] = true
		var mdl: Node3D = it["model"]
		if mdl != null:
			mdl.visible = false
		var lb: Label3D = it["label"]
		if lb != null:
			lb.text = "已售罄"
			lb.modulate = Color(0.60, 0.58, 0.54)
	shop_highlight("")


## 买完东西老板点一下头（纯表现）
func shop_nod() -> void:
	if shop_skull == null or not is_instance_valid(shop_skull):
		return
	var tw := shop_skull.create_tween()
	tw.tween_property(shop_skull, "rotation:x", 0.22, 0.12)
	tw.tween_property(shop_skull, "rotation:x", 0.0, 0.26).set_trans(Tween.TRANS_BACK)


# ---------------------------------------------------------------- 基因提取站 / 装备兑换站
## 两座简易功能站：world 只建模型 + 登记交互点，扣蛋和发货都在 main。
## 交互点的判定方式和商店货架一致：准星射线打包围球，走近按 F。
func _build_stations() -> void:
	station_items.clear()
	BossEgg.ensure_assets()             # 孵化舱里摆的就是玩家扔出去的那种蛋
	gene_station = _station_root(GENE_CELL, "GeneStation")
	# 局部 +Z 朝东 → 站位点 = 原点 + (STATION_STAND, 0, 0)。
	# 这里手动算而不是 to_global()：采景脚本在 _initialize 里建图，节点有时还没进树。
	gene_pos = gene_station.position + Vector3(STATION_STAND, 0, 0)
	_build_gene_station(gene_station)
	gear_station = _station_root(GEAR_CELL, "GearStation")
	gear_pos = gear_station.position + Vector3(STATION_STAND, 0, 0)
	_build_gear_station(gear_station)


## 站点原点：背贴西墙，局部 +Z 朝东（和骷髅摊同一个朝向）
func _station_root(cell: Vector2i, node_name: String) -> Node3D:
	var node := Node3D.new()
	node.name = node_name
	node.position = cell_center(cell.x, cell.y) - Vector3(STATION_WALL_GAP, 0, 0)
	node.rotation.y = PI * 0.5
	add_child(node)
	return node


func _station_collision(node: Node3D, size: Vector3, center: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = "StationBody"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position = center
	body.add_child(cs)
	node.add_child(body)


func _station_cyl(parent: Node3D, pos: Vector3, radius: float, height: float,
		mat: Material, segments: int = 16) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.radial_segments = segments
	mi.mesh = cyl
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


## 往站点上放一个可交互物件：模型 + 地面光环 + 悬浮标签，并登记进 station_items。
## ring_dy 是光环相对挂点的垂直偏移：让光环落在台面上，而不是悬在半空。
func _station_add_item(station: Node3D, kind: String, at: Vector3, radius: float,
		label_text: String, model: Node3D, ring_color: Color, ring_dy: float,
		label_dy: float) -> void:
	var holder := Node3D.new()
	holder.position = at
	station.add_child(holder)
	holder.add_child(model)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.disable_receive_shadows = true
	ring_mat.albedo_color = Color(ring_color.r, ring_color.g, ring_color.b, 0.24)
	var tm := TorusMesh.new()
	tm.inner_radius = radius * 0.76
	tm.outer_radius = radius * 0.96
	tm.rings = 18
	tm.ring_segments = 8
	var ring := MeshInstance3D.new()
	ring.mesh = tm
	ring.material_override = ring_mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ring.position = Vector3(0, ring_dy, 0)
	holder.add_child(ring)

	var lb := Label3D.new()
	lb.text = label_text
	lb.font = _shop_font()
	lb.font_size = 38
	lb.pixel_size = 0.0034
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.double_sided = true
	lb.no_depth_test = true              # 别让罐体/背板把字挡掉一半
	lb.render_priority = 2
	lb.outline_size = 6
	lb.outline_modulate = Color(0.04, 0.07, 0.05, 0.95)
	lb.modulate = Color(0.80, 1.0, 0.86)
	lb.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lb.position = Vector3(0, label_dy, 0.0)
	lb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(lb)

	station_items.append({
		"kind": kind,
		"node": holder,
		"label": lb,
		"ring": ring_mat,
		"ring_color": ring_color,
		"radius": radius,
		"base_y": at.y,
		"t": 0.0,
	})


## 基因提取站：中间的玻璃萃取罐 + 左侧孵化舱（宠物）+ 右侧药剂架。
func _build_gene_station(node: Node3D) -> void:
	var metal := Art.metal(Art.pixel_texture("gene_metal",
		Color("#3a4550"), [Color("#46525e"), Color("#2f3942"), Color("#515e6a")], Color("#222a31")))
	var metal_hi := Art.metal(null, Color("#6b7884"))
	var dark := Art.mat(null, Color("#1b2026"))
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.36, 0.96, 0.72, 0.20)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	glass.roughness = 0.12
	glass.metallic = 0.0
	var goo := StandardMaterial3D.new()
	goo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	goo.albedo_color = Color(0.26, 1.0, 0.60, 0.90)
	goo.emission_enabled = true
	goo.emission = Color(0.16, 0.88, 0.48)
	goo.emission_energy_multiplier = 1.4
	var screen := StandardMaterial3D.new()
	screen.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	screen.albedo_color = Color(0.42, 1.0, 0.78)
	screen.emission_enabled = true
	screen.emission = Color(0.20, 0.86, 0.62)
	screen.emission_energy_multiplier = 0.9

	# 底座与背架
	var frame := Art.build_voxel_mesh([
		{"c": Vector3(0, 0.32, 0), "s": Vector3(2.34, 0.64, 1.10), "m": metal},
		{"c": Vector3(0, 0.66, 0), "s": Vector3(2.50, 0.10, 1.24), "m": metal_hi},
		{"c": Vector3(-0.94, 1.42, -0.30), "s": Vector3(0.14, 1.56, 0.14), "m": metal},
		{"c": Vector3(0.94, 1.42, -0.30), "s": Vector3(0.14, 1.56, 0.14), "m": metal},
		{"c": Vector3(0, 2.16, -0.30), "s": Vector3(2.02, 0.14, 0.14), "m": metal},
		{"c": Vector3(0, 2.36, -0.30), "s": Vector3(0.34, 0.30, 0.34), "m": metal_hi},
		# 正面控制面板：黑框 + 发光屏
		{"c": Vector3(0, 1.30, 0.53), "s": Vector3(0.82, 0.50, 0.10), "m": dark},
		{"c": Vector3(0, 1.30, 0.59), "s": Vector3(0.62, 0.30, 0.03), "m": screen},
		{"c": Vector3(0, 1.16, 0.61), "s": Vector3(0.42, 0.03, 0.02), "m": goo},
		{"c": Vector3(0, 1.38, 0.61), "s": Vector3(0.28, 0.03, 0.02), "m": goo},
	])
	var fm := MeshInstance3D.new()
	fm.mesh = frame
	node.add_child(fm)

	# 中央萃取罐：玻璃壳 + 发光液体 + 顶盖
	_station_cyl(node, Vector3(0, 1.42, 0), 0.52, 1.34, glass, 20)
	_station_cyl(node, Vector3(0, 1.30, 0), 0.44, 1.02, goo, 20)
	_station_cyl(node, Vector3(0, 2.10, 0), 0.58, 0.16, metal_hi, 20)
	_station_cyl(node, Vector3(0, 1.06, 0), 0.58, 0.12, metal, 20)

	# 两侧小台：左孵宠物，右放药剂
	var pods := Art.build_voxel_mesh([
		{"c": Vector3(-1.02, 0.50, 0.34), "s": Vector3(0.42, 0.56, 0.42), "m": metal},
		{"c": Vector3(-1.02, 0.82, 0.34), "s": Vector3(0.54, 0.10, 0.54), "m": metal_hi},
		{"c": Vector3(1.02, 0.50, 0.34), "s": Vector3(0.42, 0.56, 0.42), "m": metal},
		{"c": Vector3(1.02, 0.82, 0.34), "s": Vector3(0.54, 0.10, 0.54), "m": metal_hi},
	])
	var pm := MeshInstance3D.new()
	pm.mesh = pods
	node.add_child(pm)

	# 孵化舱：青绿色的宠物蛋
	var egg := MeshInstance3D.new()
	egg.mesh = BossEgg._mesh
	egg.material_override = BossEgg._mat_pet
	egg.scale = Vector3.ONE * 0.56
	egg.position = Vector3(0, 0.10, 0)
	egg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var egg_root := Node3D.new()
	egg_root.add_child(egg)
	_station_add_item(node, "gene_pet", Vector3(-1.02, 0.98, 0.34), 0.30,
		"孵化 · 1 宝宝蛋", egg_root, Color(0.40, 1.0, 0.82), -0.14, 0.62)

	# 药剂架：一支发光小瓶
	var vial_root := Node3D.new()
	var vial := Art.build_voxel_mesh([
		{"c": Vector3(0, 0.16, 0), "s": Vector3(0.20, 0.36, 0.20), "m": glass},
		{"c": Vector3(0, 0.14, 0), "s": Vector3(0.13, 0.20, 0.13), "m": goo},
		{"c": Vector3(0, 0.37, 0), "s": Vector3(0.09, 0.10, 0.09), "m": metal_hi},
		{"c": Vector3(0, 0.44, 0), "s": Vector3(0.16, 0.04, 0.16), "m": dark},
	])
	var vm := MeshInstance3D.new()
	vm.mesh = vial
	vial_root.add_child(vm)
	_station_add_item(node, "gene_serum", Vector3(1.02, 0.92, 0.34), 0.30,
		"药剂 · 1 宝宝蛋", vial_root, Color(0.55, 1.0, 0.62), -0.08, 0.62)

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 1.55, 0.85)
	lamp.light_color = Color(0.38, 1.0, 0.68)
	lamp.light_energy = 2.2
	lamp.omni_range = 7.5
	lamp.shadow_enabled = false
	node.add_child(lamp)

	_station_collision(node, Vector3(2.56, 1.5, 1.2), Vector3(0, 0.75, 0))


## 装备兑换站：铁柜台 + 背板 + 挂在板上的鲨鱼榴弹（后面加武器只需再挂一件）。
func _build_gear_station(node: Node3D) -> void:
	var metal := Art.metal(Art.pixel_texture("gear_metal",
		Color("#463c36"), [Color("#544840"), Color("#3a312c"), Color("#5f5249")], Color("#2a2320")))
	var metal_hi := Art.metal(null, Color("#8a7768"))
	var dark := Art.mat(null, Color("#1d1a19"))
	var orange := StandardMaterial3D.new()
	orange.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	orange.albedo_color = Color(1.0, 0.58, 0.24)
	orange.emission_enabled = true
	orange.emission = Color(1.0, 0.42, 0.12)
	orange.emission_energy_multiplier = 1.1
	var shark_blue := Art.mat(null, Color("#5f7f96"))
	var tooth := Art.mat(null, Color("#f0ead8"))

	var body := Art.build_voxel_mesh([
		{"c": Vector3(0, 0.52, 0), "s": Vector3(2.30, 1.04, 0.92), "m": metal},
		{"c": Vector3(0, 1.08, 0), "s": Vector3(2.46, 0.10, 1.02), "m": metal_hi},
		# 背板 + 三道横槽
		{"c": Vector3(0, 1.98, -0.40), "s": Vector3(2.30, 1.62, 0.12), "m": dark},
		{"c": Vector3(0, 2.66, -0.40), "s": Vector3(2.42, 0.10, 0.16), "m": metal_hi},
		{"c": Vector3(-0.70, 1.98, -0.32), "s": Vector3(0.06, 1.44, 0.06), "m": metal},
		{"c": Vector3(0.70, 1.98, -0.32), "s": Vector3(0.06, 1.44, 0.06), "m": metal},
		{"c": Vector3(0, 1.34, -0.28), "s": Vector3(2.06, 0.08, 0.26), "m": metal},
		# 柜台前的两盏小警示灯
		{"c": Vector3(-0.92, 1.14, 0.42), "s": Vector3(0.10, 0.08, 0.06), "m": orange},
		{"c": Vector3(0.92, 1.14, 0.42), "s": Vector3(0.10, 0.08, 0.06), "m": orange},
	])
	var bm := MeshInstance3D.new()
	bm.mesh = body
	node.add_child(bm)

	# 挂在背板上的鲨鱼榴弹展示模型（枪口朝东，别穿进背板）
	var gun_root := Node3D.new()
	var gun := Art.build_voxel_mesh([
		{"c": Vector3(0, 0, -0.30), "s": Vector3(0.26, 0.30, 0.56), "m": metal_hi},   # 机匣
		{"c": Vector3(0, 0.01, 0.26), "s": Vector3(0.22, 0.24, 0.62), "m": shark_blue},  # 粗炮管
		{"c": Vector3(0, 0.01, 0.58), "s": Vector3(0.26, 0.28, 0.10), "m": shark_blue},  # 鲨鱼嘴
		{"c": Vector3(0, -0.12, 0.62), "s": Vector3(0.20, 0.06, 0.08), "m": dark},
		{"c": Vector3(-0.09, -0.09, 0.63), "s": Vector3(0.04, 0.08, 0.05), "m": tooth},
		{"c": Vector3(0.09, -0.09, 0.63), "s": Vector3(0.04, 0.08, 0.05), "m": tooth},
		{"c": Vector3(0, -0.09, 0.63), "s": Vector3(0.04, 0.07, 0.05), "m": tooth},
		{"c": Vector3(0, -0.20, -0.06), "s": Vector3(0.30, 0.30, 0.26), "m": dark},   # 弹鼓
		{"c": Vector3(0, -0.22, -0.52), "s": Vector3(0.16, 0.30, 0.18), "m": metal},  # 握把
		{"c": Vector3(0, 0.02, -0.62), "s": Vector3(0.24, 0.24, 0.34), "m": metal},   # 枪托
		{"c": Vector3(0, 0.17, 0.10), "s": Vector3(0.06, 0.06, 0.34), "m": metal_hi},  # 顶部导轨
	])
	var gm := MeshInstance3D.new()
	gm.mesh = gun
	gun_root.add_child(gm)
	gun_root.scale = Vector3.ONE * 1.18
	_station_add_item(node, "gear_shark", Vector3(0, 1.92, -0.10), 0.62,
		"鲨鱼榴弹 · 1 宝宝蛋", gun_root, Color(1.0, 0.62, 0.26), 0.0, 0.80)

	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0, 2.05, 0.75)
	lamp.light_color = Color(1.0, 0.62, 0.30)
	lamp.light_energy = 1.9
	lamp.omni_range = 7.0
	lamp.shadow_enabled = false
	node.add_child(lamp)

	_station_collision(node, Vector3(2.56, 1.2, 1.15), Vector3(0, 0.60, 0))


## 每帧：交互物件轻轻上下浮
func station_tick(delta: float) -> void:
	for it in station_items:
		it["t"] = float(it["t"]) + delta
		var holder: Node3D = it["node"]
		if is_instance_valid(holder):
			holder.position.y = float(it["base_y"]) + sin(float(it["t"]) * 1.7) * 0.035


## 准星瞄中哪个交互点就点亮哪个光环
func station_highlight(kind: String) -> void:
	for it in station_items:
		var m: StandardMaterial3D = it["ring"]
		var c: Color = it["ring_color"]
		var on: bool = String(it["kind"]) == kind
		m.albedo_color = Color(c.r, c.g, c.b, 0.72 if on else 0.24)


## 烤炉：买下平底锅之后才出现，就搭在摊位侧后方（局部 OVEN_OFFSET）。
## 炉口带火光，顶上架着那口刚买的平底锅 —— 玩家一眼能看出「锅买了、炉子有了」。
func spawn_oven() -> void:
	if oven != null and is_instance_valid(oven):
		return
	if shop == null or not is_instance_valid(shop):
		return
	var node := Node3D.new()
	node.name = "Oven"
	node.position = OVEN_OFFSET
	shop.add_child(node)
	oven = node
	oven_pos = shop.to_global(OVEN_OFFSET + Vector3(0, 0, 1.9))

	var stone := Art.mat(Art.pixel_texture("oven_stone",
		Color("#5a5a60"), [Color("#67676e"), Color("#4e4e54"), Color("#727277")], Color("#3b3b41")))
	var soot := Art.mat(null, Color("#22232a"))
	var iron := Art.metal(null, Color("#2b2c33"))
	var iron_hi := Art.metal(null, Color("#4a4c56"))

	var body_mesh := Art.build_voxel_mesh([
		{"c": Vector3(0, 0.55, 0), "s": Vector3(1.55, 1.10, 1.45), "m": stone},
		{"c": Vector3(0, 1.16, 0), "s": Vector3(1.80, 0.14, 1.70), "m": stone},   # 炉台
		{"c": Vector3(0, 1.95, -0.42), "s": Vector3(0.44, 1.45, 0.44), "m": stone},  # 烟囱
		{"c": Vector3(0, 2.72, -0.42), "s": Vector3(0.58, 0.12, 0.58), "m": soot},   # 烟囱帽
		# 炉口（挖黑）
		{"c": Vector3(0, 0.60, 0.73), "s": Vector3(0.78, 0.52, 0.10), "m": soot},
		# 炉口上的铁挡板
		{"c": Vector3(0, 0.90, 0.76), "s": Vector3(0.94, 0.08, 0.08), "m": iron},
	])
	var bm := MeshInstance3D.new()
	bm.mesh = body_mesh
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	node.add_child(bm)

	# 炉膛里的火：一块不受光的橙色方块 + 一盏暖光
	var fire_mat := StandardMaterial3D.new()
	fire_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fire_mat.albedo_color = Color(1.0, 0.52, 0.16)
	var fm := MeshInstance3D.new()
	fm.mesh = Art.build_voxel_mesh([
		{"c": Vector3(-0.18, 0.50, 0.66), "s": Vector3(0.26, 0.30, 0.06), "m": fire_mat},
		{"c": Vector3(0.16, 0.46, 0.66), "s": Vector3(0.22, 0.22, 0.06), "m": fire_mat},
	])
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fm.name = "Fire"
	node.add_child(fm)

	var fire := OmniLight3D.new()
	fire.name = "FireLight"
	fire.position = Vector3(0, 0.75, 0.95)
	fire.light_color = Color(1.0, 0.55, 0.22)
	fire.light_energy = 2.6
	fire.omni_range = 7.5
	fire.omni_attenuation = 1.1
	fire.shadow_enabled = false
	node.add_child(fire)

	# 平底锅：架在炉口前的一块铁板上，黑色锅身 + 长把手
	var pan := Node3D.new()
	pan.name = "Pan"
	pan.position = Vector3(0, 1.30, 0.30)
	node.add_child(pan)

	var pan_body := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.34
	cyl.bottom_radius = 0.28
	cyl.height = 0.10
	cyl.radial_segments = 14
	pan_body.mesh = cyl
	pan_body.material_override = iron
	pan_body.position = Vector3(0, 0, 0)
	pan_body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	pan.add_child(pan_body)

	var rim := MeshInstance3D.new()
	var cyl2 := CylinderMesh.new()
	cyl2.top_radius = 0.36
	cyl2.bottom_radius = 0.36
	cyl2.height = 0.03
	cyl2.radial_segments = 14
	rim.mesh = cyl2
	rim.material_override = iron_hi
	rim.position = Vector3(0, 0.055, 0)
	pan.add_child(rim)

	var handle := MeshInstance3D.new()
	handle.mesh = Art.box_mesh(Vector3(0.62, 0.055, 0.09), iron)
	handle.position = Vector3(0.63, 0.02, 0)
	handle.rotation.z = 0.12
	handle.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	pan.add_child(handle)

	# 锅右手边的小桌：物品栏塞不下时，煎蛋就码在这里
	_build_oven_table(node)

	var body := StaticBody3D.new()
	body.name = "OvenBody"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 1.3, 1.5)
	cs.shape = shape
	cs.position = Vector3(0, 0.65, 0)
	body.add_child(cs)
	node.add_child(body)


# ---------------------------------------------------------------- 煎蛋小桌
## 烤炉旁边那张木桌：台面上 3×3 摆 9 个槽位，煎蛋出锅而物品栏塞不下时就码在这里。
## 桌面只负责「摆」—— 加减是 main 通过 table_add() / table_take() 说的。
func _build_oven_table(parent: Node3D) -> void:
	var table := Node3D.new()
	table.name = "OvenTable"
	table.position = TABLE_OFFSET
	parent.add_child(table)
	oven_table = table
	table_slots = []
	table_filled = 0

	var wood := Art.mat(Art.pixel_texture("table_wood",
		Color("#8a6236"), [Color("#9a7040"), Color("#7b562f"), Color("#a67c48")], Color("#5f4224")))
	var wood_dark := Art.mat(null, Color("#5b3f22"))

	var top := MeshInstance3D.new()
	top.mesh = Art.build_voxel_mesh([
		{"c": Vector3(0, 0.86, 0), "s": Vector3(0.90, 0.10, 0.68), "m": wood},
		{"c": Vector3(-0.20, 0.912, 0), "s": Vector3(0.012, 0.004, 0.62), "m": wood_dark},
		{"c": Vector3(0.20, 0.912, 0), "s": Vector3(0.012, 0.004, 0.62), "m": wood_dark},
		{"c": Vector3(0, 0.805, 0.30), "s": Vector3(0.94, 0.06, 0.05), "m": wood_dark},   # 前沿压条
	])
	top.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	table.add_child(top)

	var legs := MeshInstance3D.new()
	legs.mesh = Art.build_voxel_mesh([
		{"c": Vector3(-0.36, 0.41, -0.24), "s": Vector3(0.10, 0.82, 0.10), "m": wood_dark},
		{"c": Vector3(0.36, 0.41, -0.24), "s": Vector3(0.10, 0.82, 0.10), "m": wood_dark},
		{"c": Vector3(-0.36, 0.41, 0.24), "s": Vector3(0.10, 0.82, 0.10), "m": wood_dark},
		{"c": Vector3(0.36, 0.41, 0.24), "s": Vector3(0.10, 0.82, 0.10), "m": wood_dark},
		{"c": Vector3(0, 0.36, 0.24), "s": Vector3(0.74, 0.07, 0.06), "m": wood},   # 横撑
	])
	legs.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	table.add_child(legs)

	# 9 个槽位：3×3，先全藏起来，有蛋才亮
	for r in 3:
		for c in 3:
			var slot := Node3D.new()
			slot.position = Vector3(-0.24 + c * 0.24, 0.925, -0.19 + r * 0.19)
			slot.visible = false
			table.add_child(slot)
			slot.add_child(_fried_egg_mesh())
			table_slots.append(slot)

	# 桌子也得挡住人：不给碰撞的话玩家会直接穿过桌面
	var body := StaticBody3D.new()
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.9, 0.92, 0.68)
	cs.shape = shape
	cs.position = Vector3(0, 0.46, 0)
	body.add_child(cs)
	table.add_child(body)


## 一个煎蛋的模型：白边 + 流心蛋黄（桌上一次最多摆 9 个，所以做得小）
func _fried_egg_mesh() -> Node3D:
	var n := Node3D.new()

	var white := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.095
	cm.bottom_radius = 0.086
	cm.height = 0.028
	cm.radial_segments = 12
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.97, 0.94, 0.86)
	wm.roughness = 0.62
	white.mesh = cm
	white.material_override = wm
	white.position = Vector3(0, 0.014, 0)
	white.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	n.add_child(white)

	var yolk := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.042
	sm.height = 0.05
	sm.radial_segments = 10
	sm.rings = 6
	var ym := StandardMaterial3D.new()
	ym.albedo_color = Color(0.96, 0.71, 0.18)
	ym.emission_enabled = true
	ym.emission = Color(0.48, 0.27, 0.02)
	ym.emission_energy_multiplier = 0.55
	yolk.mesh = sm
	yolk.material_override = ym
	yolk.position = Vector3(0, 0.036, 0)
	n.add_child(yolk)
	return n


func table_count() -> int:
	return table_filled


func table_cap() -> int:
	return TABLE_CAP


func table_room() -> int:
	if oven_table == null or not is_instance_valid(oven_table):
		return 0
	return maxi(0, TABLE_CAP - table_filled)


## 往桌上码 n 个煎蛋，返回真正码上去的数量（桌子满 / 还没买锅 → 0）
func table_add(n: int = 1) -> int:
	if oven_table == null or not is_instance_valid(oven_table):
		return 0
	if table_slots.size() < TABLE_CAP:
		return 0                  # 桌子被 table_clear() 清过（重开 / 场景复位）：没有槽位可放
	var put: int = mini(n, TABLE_CAP - table_filled)
	for k in put:
		var slot: Node3D = table_slots[table_filled]
		table_filled += 1
		slot.visible = true
		slot.scale = Vector3(0.25, 0.25, 0.25)
		var tw := slot.create_tween()
		tw.tween_property(slot, "scale", Vector3.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	return put


## 从桌上取走 n 个，返回真正取到的数量
func table_take(n: int = 1) -> int:
	if oven_table == null or not is_instance_valid(oven_table):
		return 0
	var got: int = mini(n, table_filled)
	for k in got:
		table_filled -= 1
		var slot: Node3D = table_slots[table_filled]
		if is_instance_valid(slot):
			slot.visible = false
	return got


## 重开一局：桌上的蛋清空（烤炉本身会被 reset_state 一起拆掉）
func table_clear() -> void:
	for s in table_slots:
		if s != null and is_instance_valid(s):
			s.visible = false
	table_filled = 0
	table_slots = []
	oven_table = null


# ---------------------------------------------------------------- 广场中央喷泉
func _build_fountain() -> void:
	var c := _rect_center_world(CENTER_ROOM)
	var stone := Art.mat(Art.pixel_texture("fountain_stone", Color("#6e6a63"), [Color("#827c70"), Color("#625f59")], Color("#4c4943")))

	var base := MeshInstance3D.new()
	var bm := CylinderMesh.new()
	bm.top_radius = 2.5
	bm.bottom_radius = 2.55
	bm.height = 0.95
	bm.radial_segments = 16
	bm.material = stone
	base.mesh = bm
	base.position = Vector3(c.x, 0.475, c.z)
	base.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(base)

	var water := MeshInstance3D.new()
	var wm := CylinderMesh.new()
	wm.top_radius = 2.18
	wm.bottom_radius = 2.18
	wm.height = 0.12
	wm.radial_segments = 16
	var wmat := Art.mat(null, Color("#527c77"))
	Art.organic(wmat, 0.025)
	wmat.roughness = 0.40
	water.mesh = wm
	water.material_override = wmat
	water.position = Vector3(c.x, 0.96, c.z)
	add_child(water)
	var lip := MeshInstance3D.new()
	var lip_mesh := TorusMesh.new()
	lip_mesh.inner_radius = 2.20
	lip_mesh.outer_radius = 2.43
	lip_mesh.rings = 16
	lip_mesh.ring_segments = 4
	lip.mesh = lip_mesh
	lip.material_override = Art.metal(null, Color("#aa8148"))
	lip.position = Vector3(c.x, 0.94, c.z)
	add_child(lip)

	var pillar := MeshInstance3D.new()
	var pm := CylinderMesh.new()
	pm.top_radius = 0.55
	pm.bottom_radius = 0.82
	pm.height = 2.1
	pm.radial_segments = 10
	pm.material = stone
	pillar.mesh = pm
	pillar.position = Vector3(c.x, 2.0, c.z)
	pillar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(pillar)

	var bowl := MeshInstance3D.new()
	var bwm := CylinderMesh.new()
	bwm.top_radius = 1.1
	bwm.bottom_radius = 0.45
	bwm.height = 0.42
	bwm.radial_segments = 12
	bwm.material = stone
	bowl.mesh = bwm
	bowl.position = Vector3(c.x, 3.25, c.z)
	bowl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(bowl)

	# 顶端的地标光条：绿松石色，和广场主题环呼应
	var glow := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(1.5, 0.16, 0.16)
	var gmat := StandardMaterial3D.new()
	gmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gmat.albedo_color = Color(0.45, 1.0, 0.88)
	glow.mesh = gm
	glow.material_override = gmat
	glow.position = Vector3(c.x, 3.6, c.z)
	add_child(glow)

	var light := OmniLight3D.new()
	light.position = Vector3(c.x, 3.9, c.z)
	light.light_color = Color(0.45, 0.95, 0.86)
	light.light_energy = 1.6
	light.omni_range = 16.0
	light.shadow_enabled = false
	add_child(light)

	var body := StaticBody3D.new()
	body.name = "Fountain"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 2.5
	shape.height = 0.95
	cs.shape = shape
	cs.position = Vector3(c.x, 0.475, c.z)
	body.add_child(cs)
	add_child(body)


## 广场四角的火盆：矮石台 + 一块自发光火心 + 一盏暖光
func _build_braziers() -> void:
	var c := _rect_center_cell(CENTER_ROOM)
	var ember := StandardMaterial3D.new()
	ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember.albedo_color = Color(1.0, 0.62, 0.26)
	for off in [Vector2i(-2, -2), Vector2i(2, -2), Vector2i(-2, 2), Vector2i(2, 2)]:
		var cell: Vector2i = c + off
		var p := cell_center(cell.x, cell.y)
		var fire := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(0.7, 0.7, 0.7)
		fire.mesh = fm
		fire.material_override = ember
		fire.position = Vector3(p.x, 1.95, p.z)
		add_child(fire)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(p.x, 2.3, p.z)
		lamp.light_color = Color(1.0, 0.66, 0.32)
		lamp.light_energy = 1.5
		lamp.omni_range = 14.0
		lamp.shadow_enabled = false
		add_child(lamp)


# ---------------------------------------------------------------- 鸡窝
func _build_nests() -> void:
	nests.clear()
	for c: Vector2i in nest_cells:
		var p := _cell_center(float(c.x), float(c.y))
		nests.append(Vector3(p.x, 0.0, p.y))
	# 巷底鸡窝（没有棚子，藏在墙缝尽头）
	for p: Vector3 in alley_nests:
		nests.append(p)


## 每个鸡窝搭一个简略小棚子：四根木柱 + 一块略斜的棚顶。
## 棚子压到一格以内（每间房四个，挤不下更大的），立柱离中心 1.5 米，棚顶 4.4 米见方。
## 只有中央广场的窝额外挂灯：其余房间的顶灯不投影，光直接穿过棚顶照进窝里，
## 再给 32 个窝各挂一盏，全图就多出三十来盏点光源，兼容渲染器会明显掉帧。
func _build_nest_huts() -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.34, 0.23, 0.14)
	wood.roughness = 0.95
	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = Color(0.44, 0.31, 0.18)
	roof_mat.roughness = 0.92

	var body := StaticBody3D.new()
	body.name = "Huts"
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	add_child(body)

	var span := CELL * 0.30
	var post := Vector3(0.34, HUT_H, 0.34)
	var roof_size := CELL * 0.84

	for c: Vector2i in nest_cells:
		var center := cell_center(c.x, c.y)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				var px: float = center.x + sx * span
				var pz: float = center.z + sz * span
				var mi := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = post
				bm.material = wood
				mi.mesh = bm
				mi.position = Vector3(px, HUT_H * 0.5, pz)
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
				add_child(mi)
				var cs := CollisionShape3D.new()
				var bs := BoxShape3D.new()
				bs.size = post
				cs.shape = bs
				cs.position = mi.position
				body.add_child(cs)
		var roof := MeshInstance3D.new()
		var rm := BoxMesh.new()
		rm.size = Vector3(roof_size, 0.30, roof_size)
		rm.material = roof_mat
		roof.mesh = rm
		roof.position = Vector3(center.x, HUT_H + 0.08, center.z)
		roof.rotation.x = 0.16
		roof.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		add_child(roof)
		var ri := _room_at(c)
		if ri >= 0 and String(ROOMS[ri]["kind"]) == "hub":      # 只有露天广场的窝要补光
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(center.x, HUT_H - 0.35, center.z)
			lamp.light_color = Color(1.0, 0.86, 0.62)
			lamp.light_energy = 2.3
			lamp.omni_range = 7.5
			lamp.omni_attenuation = 0.85
			lamp.shadow_enabled = false
			add_child(lamp)


# ---------------------------------------------------------------- 石门
## 每处「房间 ↔ 通道」的连接口一扇石门（7 条通道 = 7 扇）。
## 门装在「更深」的那一端：广场(0) → 三间战场(1) → 四条支路末端(2)，
## 这样短通道里不会出现两扇门面对面（10 米长的洞里连缴两次费）。
## 靠近按 F 花 1 积分开，两扇门缩进两侧墙里，之后再也不会关。
## 门扇 5.6 米高，上面用石头过梁封到天花板，既不透光也不会露缝。
func _build_doors() -> void:
	doors.clear()
	_door_cells.clear()
	flow_cell = Vector2i(-1, -1)
	for cr: Rect2i in CORRIDORS:
		var x0: int = cr.position.x
		var z0: int = cr.position.y
		var x1: int = x0 + cr.size.x - 1
		var z1: int = z0 + cr.size.y - 1
		var midx: float = float(x0) + (float(cr.size.x) - 1.0) * 0.5
		var midz: float = float(z0) + (float(cr.size.y) - 1.0) * 0.5
		# 四条边逐个看：哪一侧外面是房间，就是一个候选门位
		# （2×2 的通道四个方向都可能是房间，不能只按长宽比猜朝向）
		var cands: Array = []
		var ri_w := _room_at(Vector2i(x0 - 1, z0))
		if ri_w >= 0:
			cands.append({"c": Vector2(float(x0), midz), "axis": Vector3(0, 0, 1),
				"w": float(cr.size.y) * CELL, "cells": [Vector2i(x0, z0), Vector2i(x0, z1)],
				"depth": _room_depth(ri_w), "room": ri_w})
		var ri_e := _room_at(Vector2i(x1 + 1, z0))
		if ri_e >= 0:
			cands.append({"c": Vector2(float(x1), midz), "axis": Vector3(0, 0, 1),
				"w": float(cr.size.y) * CELL, "cells": [Vector2i(x1, z0), Vector2i(x1, z1)],
				"depth": _room_depth(ri_e), "room": ri_e})
		var ri_n := _room_at(Vector2i(x0, z0 - 1))
		if ri_n >= 0:
			cands.append({"c": Vector2(midx, float(z0)), "axis": Vector3(1, 0, 0),
				"w": float(cr.size.x) * CELL, "cells": [Vector2i(x0, z0), Vector2i(x1, z0)],
				"depth": _room_depth(ri_n), "room": ri_n})
		var ri_s := _room_at(Vector2i(x0, z1 + 1))
		if ri_s >= 0:
			cands.append({"c": Vector2(midx, float(z1)), "axis": Vector3(1, 0, 0),
				"w": float(cr.size.x) * CELL, "cells": [Vector2i(x0, z1), Vector2i(x1, z1)],
				"depth": _room_depth(ri_s), "room": ri_s})
		if cands.is_empty():
			continue
		var pick: Dictionary = cands[0]
		for cd in cands:
			if int(cd["depth"]) > int(pick["depth"]):
				pick = cd
		var rc: Vector3 = _rect_center_world(ROOMS[int(pick["room"])]["rect"])
		var pc := _cell_center(pick["c"].x, pick["c"].y)
		var out := Vector3(rc.x - pc.x, 0.0, rc.z - pc.y)
		if out.length() > 0.01:
			out = out.normalized()
		_make_door(pick["c"], pick["axis"], pick["w"], out)
		for cell in pick["cells"]:
			_door_cells[cell] = doors.back()
	print("[WORLD] 石门 %d 扇 · 鸡窝 %d 个（棚下 %d · 巷底 %d）· 拐角暗巷 %d 条" % [
		doors.size(), nest_cells.size() + alley_nests.size(),
		nest_cells.size(), alley_nests.size(), alley_cells.size()])


## 房间深度：广场 0、三间空旷战场 1、四条支路末端 2
func _room_depth(ri: int) -> int:
	var rect: Rect2i = ROOMS[ri]["rect"]
	if rect == PLAZA:
		return 0
	if rect == MAZE_N or rect == MAZE_E or rect == MAZE_W or rect == MAZE_S:
		return 2
	return 1


## 一格属于哪间房（-1 = 不在任何房间矩形里）
func _room_at(cell: Vector2i) -> int:
	for i in ROOMS.size():
		var r: Rect2i = ROOMS[i]["rect"]
		if cell.x >= r.position.x and cell.x < r.position.x + r.size.x \
				and cell.y >= r.position.y and cell.y < r.position.y + r.size.y:
			return i
	return -1


func _door_material(col: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	var tex := load("res://assets/dungeon_wall/wall_albedo.png") as Texture2D
	if tex != null:
		m.albedo_texture = tex
		m.uv1_scale = Vector3(1.6, 1.6, 1.6)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.albedo_color = col
	m.roughness = 1.0
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


func _make_door(cc: Vector2, axis: Vector3, width: float, out: Vector3) -> void:
	var p := _cell_center(cc.x, cc.y)
	var root := Node3D.new()
	root.name = "StoneDoor"
	root.position = Vector3(p.x, 0.0, p.y)
	# 局部 +X 对齐门宽方向，这样门扇只要沿 local X 平移就能收进墙里
	root.rotation.y = 0.0 if absf(axis.x) > 0.5 else PI * 0.5
	add_child(root)

	var stone := _door_material(Color(0.19, 0.20, 0.26))
	stone.uv1_scale = Vector3(2.8, 2.8, 2.8)      # 砖纹比墙大一号，一眼能分出这是门不是墙
	var trim := Art.metal(null, Color("#997d53"))
	var dark := _door_material(Color(0.17, 0.17, 0.23))
	dark.uv1_scale = Vector3(2.8, 2.8, 2.8)
	var rune := StandardMaterial3D.new()
	rune.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rune.albedo_color = Color(0.72, 0.46, 1.0)

	var half: float = width * 0.5
	var leaves: Array = []
	for i in 2:
		var side: float = -1.0 if i == 0 else 1.0
		var leaf := Node3D.new()
		leaf.position = Vector3(side * width * 0.25, 0.0, 0.0)
		root.add_child(leaf)

		# 门扇本体：深色石块
		var slab := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(half * 0.97, DOOR_H, DOOR_THICK)
		slab.mesh = sm
		slab.material_override = stone
		slab.position = Vector3(0.0, DOOR_H * 0.5, 0.0)
		leaf.add_child(slab)

		# 外圈亮色门框（比门扇厚一点点，正面看就是一圈边框）
		var frame := MeshInstance3D.new()
		var fm := BoxMesh.new()
		fm.size = Vector3(half * 0.97 + 0.16, DOOR_H + 0.14, DOOR_THICK - 0.06)
		frame.mesh = fm
		frame.material_override = trim
		frame.position = Vector3(0.0, DOOR_H * 0.5, 0.0)
		leaf.add_child(frame)

		# 中央凸起石板 + 凹陷的暗色芯板：三段高度把"这是一扇门"交代清楚
		var panel := MeshInstance3D.new()
		var pm := BoxMesh.new()
		pm.size = Vector3(half * 0.62, DOOR_H * 0.62, DOOR_THICK + 0.12)
		panel.mesh = pm
		panel.material_override = trim
		panel.position = Vector3(0.0, DOOR_H * 0.55, 0.0)
		leaf.add_child(panel)

		var core := MeshInstance3D.new()
		var cm := BoxMesh.new()
		cm.size = Vector3(half * 0.48, DOOR_H * 0.50, DOOR_THICK + 0.20)
		core.mesh = cm
		core.material_override = dark
		core.position = Vector3(0.0, DOOR_H * 0.55, 0.0)
		leaf.add_child(core)

		# 上下两道横箍
		for by in [0.16, 0.84]:
			var belt := MeshInstance3D.new()
			var bmm := BoxMesh.new()
			bmm.size = Vector3(half * 0.92, 0.20, DOOR_THICK + 0.08)
			belt.mesh = bmm
			belt.material_override = trim
			belt.position = Vector3(0.0, DOOR_H * by, 0.0)
			leaf.add_child(belt)

		# 门缝处一道紫色符文：两扇各半个，合起来正好一道细缝，开门时随门扇分开
		var g := MeshInstance3D.new()
		var gm := BoxMesh.new()
		gm.size = Vector3(0.055, DOOR_H * 0.40, DOOR_THICK + 0.30)
		g.mesh = gm
		g.material_override = rune
		g.position = Vector3(-side * (width * 0.25 - 0.06), DOOR_H * 0.52, 0.0)
		leaf.add_child(g)

		var studs: Array = []
		for x in [-half * 0.35, half * 0.35]:
			for y in [DOOR_H * 0.16, DOOR_H * 0.84]:
				studs.append({"c": Vector3(x, y, DOOR_THICK * 0.5 + 0.09), "s": Vector3(0.10, 0.10, 0.08), "m": trim})
		var bolts := MeshInstance3D.new()
		bolts.mesh = Art.build_voxel_mesh(studs)
		leaf.add_child(bolts)
		leaves.append(leaf)

	# 过梁：门顶到天花板之间整块石头，不漏光也不露缝
	var lintel := MeshInstance3D.new()
	var lm := BoxMesh.new()
	lm.size = Vector3(width + 0.6, WALL_H - DOOR_H, 1.4)
	lintel.mesh = lm
	lintel.material_override = stone
	lintel.position = Vector3(0.0, (DOOR_H + WALL_H) * 0.5, 0.0)
	lintel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	root.add_child(lintel)

	# 门楣压条
	var band := MeshInstance3D.new()
	var bm2 := BoxMesh.new()
	bm2.size = Vector3(width + 0.6, 0.32, 1.7)
	band.mesh = bm2
	band.material_override = trim
	band.position = Vector3(0.0, DOOR_H + 0.16, 0.0)
	root.add_child(band)

	var body := StaticBody3D.new()
	body.collision_layer = WALL_LAYER
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	const THICKNESS := 1.1
	shape.size = Vector3(width, DOOR_H, THICKNESS)
	cs.shape = shape
	cs.position = Vector3(0.0, DOOR_H * 0.5, 0.0)
	body.add_child(cs)
	root.add_child(body)

	# 门前的紫光：封顶之后走廊里一点光都没有，门必须能一眼看见。
	# 主灯放在门的「房间侧」（把门扇正面照亮），另一侧再补一盏很弱的，
	# 免得门洞里外一黑到底。灯不能贴在门缝中间 —— 那样光在门扇体内，正面反而全黑。
	var ry: float = root.rotation.y
	var lz: float = out.x * sin(ry) + out.z * cos(ry)
	var side: float = 1.0 if lz >= 0.0 else -1.0
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.0, 3.2, side * 2.6)
	lamp.light_color = Color(0.62, 0.36, 1.0)
	lamp.light_energy = 7.0
	lamp.omni_range = 15.0
	lamp.omni_attenuation = 0.9
	lamp.shadow_enabled = false
	root.add_child(lamp)

	# 门楣下沿一条紫色灯带：不参与光照，纯粹当"这里有一扇门"的记号
	var hous := MeshInstance3D.new()
	var hm := BoxMesh.new()
	hm.size = Vector3(1.05, 0.15, 0.20)
	hous.mesh = hm
	hous.material_override = rune
	hous.position = Vector3(0.0, DOOR_H - 0.30, side * 0.42)
	hous.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(hous)

	var back := OmniLight3D.new()
	back.position = Vector3(0.0, 3.2, -side * 2.6)
	back.light_color = Color(0.58, 0.40, 0.95)
	back.light_energy = 1.8
	back.omni_range = 10.0
	back.omni_attenuation = 1.1
	back.shadow_enabled = false
	root.add_child(back)

	var half_extents := axis * width * 0.5 + Vector3(axis.z, 0, axis.x) * THICKNESS * 0.5
	half_extents.y = DOOR_H * 0.5
	var bounds := AABB(Vector3(p.x, half_extents.y, p.y) - half_extents, half_extents * 2.0)
	doors.append({
		"bounds": bounds,
		"center": Vector3(p.x, 0.0, p.y), "axis": axis, "width": width,
		"opened": false, "leaves": leaves, "shape": cs, "lamp": lamp,
	})


## 离玩家最近的一扇「还没开」的门。距离按门洞线段算，站在门边任何位置都不会漏提示。
func nearest_door(pos: Vector3, max_dist: float, require_sight := false) -> Dictionary:
	var best: Dictionary = {}
	var best_d: float = max_dist * max_dist
	for d in doors:
		if d["opened"]:
			continue
		var c: Vector3 = d["center"]
		var ax: Vector3 = d["axis"]
		var rel := Vector3(pos.x - c.x, 0.0, pos.z - c.z)
		var along: float = clampf(rel.dot(ax), -float(d["width"]) * 0.5, float(d["width"]) * 0.5)
		var off := rel - ax * along
		var dd: float = off.length_squared()
		if dd < best_d and (not require_sight or _can_reach_door(pos, c + ax * along, d)):
			best_d = dd
			best = d
	return best


## 从玩家胸口检查最近的门面。射线遇到目标门本身也算可交互。
func _can_reach_door(pos: Vector3, point: Vector3, door: Dictionary) -> bool:
	var start := pos + Vector3.UP
	var end := point + Vector3.UP
	if not visible_from(start, end, door):
		return false
	var query := PhysicsRayQueryParameters3D.create(start, end, WALL_LAYER)
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == door.shape.get_parent()


## 开门：门扇沿 local X 向两侧滑进墙里，碰撞立刻关掉，之后随便进出
func open_door(d: Dictionary) -> bool:
	if d.is_empty() or d["opened"]:
		return false
	d["opened"] = true
	flow_cell = Vector2i(-1, -1)
	compute_flow(flow_target)
	var cs: CollisionShape3D = d["shape"]
	if cs != null and is_instance_valid(cs):
		cs.set_deferred("disabled", true)
	var w: float = d["width"]
	var tw := create_tween()
	tw.set_parallel(true)
	tw.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	for i in 2:
		var leaf: Node3D = d["leaves"][i]
		var side: float = -1.0 if i == 0 else 1.0
		tw.tween_property(leaf, "position:x", side * w * 0.75, DOOR_OPEN_TIME)
	# 门洞的紫光调弱：门开了，光不该还那么抢眼
	var lamp: OmniLight3D = d.get("lamp", null)
	if lamp != null and is_instance_valid(lamp):
		tw.tween_property(lamp, "light_energy", 0.9, DOOR_OPEN_TIME)
	d["tween"] = tw          # 记下来：重开一局时要先 kill 掉这个补间，否则复位后还会被它拖走
	return true


## 重开一局：把「世界自己的进度」清回开局状态。
## main._clear_all() 只清实体，烤箱 / 货架 / 石门都是 world 建的，得单独复位：
## 否则第二局会出现「炉子还在但用不了」「锅永远显示已售罄」「门全开着」。
func reset_state() -> void:
	if oven != null and is_instance_valid(oven):
		oven.queue_free()
	oven = null
	oven_pos = Vector3.ZERO
	table_clear()                 # 桌上的煎蛋跟着烤炉一起清空

	for it in shop_items:
		it["sold"] = false
		it["t"] = 0.0
		var holder: Node3D = it["node"]
		if holder != null and is_instance_valid(holder):
			holder.position.y = float(it["base_y"])
		var mdl: Node3D = it["model"]
		if mdl != null and is_instance_valid(mdl):
			mdl.visible = true
			mdl.rotation = Vector3.ZERO
		var lb: Label3D = it["label"]
		if lb != null and is_instance_valid(lb):
			lb.text = String(it.get("label_text", ""))
			lb.modulate = Color(1.0, 0.87, 0.44)
		var m: StandardMaterial3D = it["ring"]
		if m != null:
			m.albedo_color = Color(1.0, 0.84, 0.38, 0.24)
	shop_highlight("")

	for d in doors:
		var tw: Tween = d.get("tween", null)
		if tw != null and tw.is_valid():
			tw.kill()
		d["tween"] = null
		d["opened"] = false
		var w: float = d["width"]
		for i in 2:
			var leaf: Node3D = d["leaves"][i]
			if leaf != null and is_instance_valid(leaf):
				leaf.position.x = (-1.0 if i == 0 else 1.0) * w * 0.25
		var cs: CollisionShape3D = d["shape"]
		if cs != null and is_instance_valid(cs):
			cs.set_deferred("disabled", false)
		var lamp: OmniLight3D = d.get("lamp", null)
		if lamp != null and is_instance_valid(lamp):
			lamp.light_energy = 7.0

	flow_cell = Vector2i(-1, -1)
	compute_flow(spawn_point())
	_shop_skull_yaw = 0.0
	if shop_skull != null and is_instance_valid(shop_skull):
		shop_skull.rotation = Vector3.ZERO


# ---------------------------------------------------------------- 复活点：紫光 + 星空顶
## 复活点房间（北 · 柱廊残响）的天花板：四个角落各一盏紫色光源，
## 顶面铺满白色点点——不是贴图，是几百颗自发光小方块，抬头就是一片星空。
func _build_spawn_lights() -> void:
	var rect: Rect2i = SPAWN_ROOM_RECT
	var xs := [float(rect.position.x) - 0.5, float(rect.position.x + rect.size.x) - 0.5]
	var zs := [float(rect.position.y) - 0.5, float(rect.position.y + rect.size.y) - 0.5]
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(0.68, 0.42, 1.0)
	var lamp_mesh := BoxMesh.new()
	lamp_mesh.size = Vector3(0.46, 0.46, 0.46)
	var mid := _rect_center_world(rect)
	for x in xs:
		for z in zs:
			var c := _cell_center(x, z)
			# 角落往房间中心挪一点，免得灯体和墙、天花板叠在一起
			var dx: float = signf(mid.x - c.x) * 0.7
			var dz: float = signf(mid.z - c.y) * 0.7
			var mi := MeshInstance3D.new()
			mi.mesh = lamp_mesh
			mi.material_override = glow
			mi.position = Vector3(c.x + dx, WALL_H - 0.72, c.y + dz)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mi)
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(c.x + dx * 1.8, WALL_H - 1.1, c.y + dz * 1.8)
			lamp.light_color = Color(0.62, 0.36, 1.0)
			lamp.light_energy = 3.0
			lamp.omni_range = 17.0
			lamp.omni_attenuation = 1.05
			lamp.shadow_enabled = false
			add_child(lamp)

	# ---- 星空：每格撒几颗，尺寸和色温随机 ----
	var star_mats: Array = []
	for sc in [Color(1.0, 1.0, 1.0), Color(0.80, 0.86, 1.0), Color(0.58, 0.62, 0.94), Color(0.88, 0.74, 1.0)]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = sc
		star_mats.append(m)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7717
	var parts: Array = []
	for gz in range(rect.position.y, rect.position.y + rect.size.y):
		for gx in range(rect.position.x, rect.position.x + rect.size.x):
			var base := _cell_center(float(gx), float(gz))
			for k in 5:
				var sx: float = base.x + rng.randf_range(-CELL * 0.44, CELL * 0.44)
				var sz: float = base.y + rng.randf_range(-CELL * 0.44, CELL * 0.44)
				var s: float = rng.randf_range(0.05, 0.12)
				if rng.randf() < 0.09:
					s = rng.randf_range(0.14, 0.20)
				parts.append({
					"c": Vector3(sx, WALL_H - 0.34, sz), "s": Vector3(s, 0.06, s),
					"m": star_mats[rng.randi() % star_mats.size()],
				})
	if not parts.is_empty():
		var mi2 := MeshInstance3D.new()
		mi2.name = "StarCeiling"
		mi2.mesh = Art.build_voxel_mesh(parts)
		mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi2)

	# 一点点冷白底光，让星空下的石头不至于全黑
	var fill := OmniLight3D.new()
	var fc := _rect_center_world(rect)
	fill.position = Vector3(fc.x, WALL_H - 1.4, fc.z)
	fill.light_color = Color(0.72, 0.75, 1.0)
	fill.light_energy = 1.1
	fill.omni_range = 26.0
	fill.omni_attenuation = 1.2
	fill.shadow_enabled = false
	add_child(fill)


# ---------------------------------------------------------------- 坐标换算
func _cell_center(fx: float, fz: float) -> Vector2:
	return Vector2((fx - HALF_F) * CELL, (fz - HALF_F) * CELL)


func _rect_center_world(r: Rect2i) -> Vector3:
	var c := _rect_center_cell(r)
	return cell_center(c.x, c.y)


## 中央花园（喷泉）的世界坐标 —— 鲨鱼鸡用它绕开喷泉这根圆柱
func plaza_center() -> Vector3:
	return _rect_center_world(CENTER_ROOM)


func world_to_cell(p: Vector3) -> Vector2i:
	return Vector2i(roundi(p.x / CELL + HALF_F), roundi(p.z / CELL + HALF_F))


func cell_center(gx: int, gz: int) -> Vector3:
	var c := _cell_center(float(gx), float(gz))
	return Vector3(c.x, 0.0, c.y)


func spawn_point() -> Vector3:
	return cell_center(SPAWN_CELL.x, SPAWN_CELL.y)


# ---------------------------------------------------------------- 寻路
func _flow_blocked(x: int, z: int) -> bool:
	var door = _door_cells.get(Vector2i(x, z))
	return is_wall(x, z) or (door != null and not door.opened)


## 门扇位于格心。目标贴门站立时，从玩家所在一侧开始寻路。
func compute_flow(target: Vector3) -> void:
	var t := world_to_cell(target)
	var door = _door_cells.get(t)
	if door != null and not door.opened:
		var normal := Vector3.UP.cross(door.axis)
		var side := signf(normal.dot(target - Vector3(door.center)))
		t += Vector2i(roundi(normal.x * side), roundi(normal.z * side))
	if not _inb(t.x, t.y):
		return
	if _flow_blocked(t.x, t.y):
		# 玩家站在喷泉 / 柱子这类实心格上时不能直接放弃：早退会让 dist 全停在 -1，
		# 场上所有鸡都退回「原地晃动」（就是玩家看到的「鸡不动」）。就近挪到空地格再算。
		t = _nearest_open_cell(t)
		if t.x < 0:
			return
	flow_target = target
	if t == flow_cell:
		return
	flow_cell = t
	dist.fill(-1)
	var head := 0
	var queue: Array[Vector2i] = [t]
	dist[_idx(t.x, t.y)] = 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		var d := dist[_idx(c.x, c.y)]
		for step in DIRS4:
			var nx: int = c.x + step.x
			var nz: int = c.y + step.y
			if not _inb(nx, nz) or _flow_blocked(nx, nz):
				continue
			if dist[_idx(nx, nz)] != -1:
				continue
			dist[_idx(nx, nz)] = d + 1
			queue.append(Vector2i(nx, nz))


## 离 c 最近的开敞格（螺旋搜索，最多 4 圈）。找不到返回 (-1,-1)
func _nearest_open_cell(c: Vector2i) -> Vector2i:
	if not _flow_blocked(c.x, c.y):
		return c
	for r in range(1, 5):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dz) != r:
					continue                     # 只看这一圈
				var nc: Vector2i = c + Vector2i(dx, dz)
				if not _inb(nc.x, nc.y) or _flow_blocked(nc.x, nc.y):
					continue
				var d := float(dx * dx + dz * dz)
				if d < best_d:
					best_d = d
					best = nc
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


## 从 pos 出发，沿着 dist 下降最快的方向返回单位向量
func flow_dir(pos: Vector3) -> Vector3:
	var c := world_to_cell(pos)
	if not _inb(c.x, c.y):
		return Vector3.ZERO
	var cur_d := dist[_idx(c.x, c.y)]
	if cur_d < 0:
		return Vector3.ZERO
	var best := Vector2i(-1, -1)
	var best_d := cur_d
	for step in DIRS8:
		var nx: int = c.x + step.x
		var nz: int = c.y + step.y
		if not _inb(nx, nz) or is_wall(nx, nz):
			continue
		# 斜向不切角
		if step.x != 0 and step.y != 0:
			if _flow_blocked(c.x + step.x, c.y) or _flow_blocked(c.x, c.y + step.y):
				continue
		var d := dist[_idx(nx, nz)]
		if d >= 0 and d < best_d:
			best_d = d
			best = Vector2i(nx, nz)
	# 巷格的格心是那块 2.9×2.9 的实心内芯：照 grid 直接瞄格心，鸡会一头撞进石头里，
	# 撞进去以后四个方向全 blocked —— 表现出来就是「鸡不动 + 穿模」。
	# 所以巷道里的目标点必须按真实形状给。
	var in_alley: bool = alley_mask[_idx(c.x, c.y)] == 1
	var target: Vector3
	if world_to_cell(flow_target) == c:
		# 鸡和玩家在同一格。原来这里找不到更近的邻格就直接返回零向量 ——
		# 表现出来就是「鸡站着原地晃」（玩家躲进暗巷 / 就在面前时最明显）。
		if in_alley:
			target = alley_route_point(c, pos, flow_target)   # 巷道里要沿 L 形绕，不能直连
		else:
			target = flow_target
	elif in_alley:
		# 鸡在巷子里、人不在本格：朝巷口「外面」一点走
		# （只瞄巷口内侧的话，走到那儿方向就归零，鸡会永久戳在巷口）
		target = alley_exit_point(c)
	elif best.x >= 0 and alley_mask[_idx(best.x, best.y)] == 1:
		# 下一跳是巷格：从巷口进去，不能瞄格心（那是石头）
		target = alley_mouth_point(best)
	elif best.x >= 0:
		target = cell_center(best.x, best.y)
	else:
		return Vector3.ZERO

	var v := Vector3(target.x - pos.x, 0.0, target.z - pos.z)
	if v.length() < 0.001:
		return Vector3.ZERO
	return v.normalized()


## 巷格内 (s, t) 平面坐标 → 世界坐标。s 沿「巷口朝外」方向，t 沿拐弯方向。
func _alley_point_st(cell: Vector2i, s: float, t: float) -> Vector3:
	var a: Dictionary = alley_cells[cell]
	var sa: Vector2i = a["s"]
	var ta: Vector2i = a["t"]
	var cc := _cell_center(float(cell.x), float(cell.y))
	return Vector3(cc.x + float(sa.x) * s + float(ta.x) * t, 0.0,
		cc.y + float(sa.y) * s + float(ta.y) * t)


## 世界坐标 → 该巷格的 (s, t)
func _alley_st(cell: Vector2i, p: Vector3) -> Vector2:
	var a: Dictionary = alley_cells[cell]
	var sa: Vector2i = a["s"]
	var ta: Vector2i = a["t"]
	var cc := _cell_center(float(cell.x), float(cell.y))
	var d := Vector2(p.x - cc.x, p.z - cc.y)
	return Vector2(d.x * float(sa.x) + d.y * float(sa.y), d.x * float(ta.x) + d.y * float(ta.y))


## 巷口的通道点（长巷中线靠房间那一头）。鸡从房间进巷时瞄这里。
func alley_mouth_point(cell: Vector2i) -> Vector3:
	var half := CELL * 0.5
	return _alley_point_st(cell, half - 0.8, half - ALLEY_W * 0.5)


## 巷口外一点（长巷中线延长到房间里）。鸡在巷内要朝这里走，才能真正跨出格子边界。
func alley_exit_point(cell: Vector2i) -> Vector3:
	var half := CELL * 0.5
	return _alley_point_st(cell, half + 1.1, half - ALLEY_W * 0.5)


## 巷内路点：人在巷子里时，鸡要沿真实通道追过去，不能直接连线 ——
## 长巷腿和拐弯腿不在一条直线上，直线连线会从内芯的角上切过去（鸡会撞墙、穿墙）。
func alley_route_point(cell: Vector2i, from: Vector3, near: Vector3) -> Vector3:
	var half := CELL * 0.5
	var mid_t := half - ALLEY_W * 0.5          # 长巷中线
	var mid_s := -half + ALLEY_W * 0.5         # 拐弯段中线
	var sf := _alley_st(cell, from)
	var sn := _alley_st(cell, near)
	var lo := -half + 0.4
	var hi := half - 0.4

	# 双方都在长巷腿（t 偏大）→ 沿长巷中线走，直接对着人
	if sn.y > half - ALLEY_W and sf.y > half - ALLEY_W:
		return _alley_point_st(cell, clampf(sn.x, lo, hi), mid_t)
	# 其余情况先走到拐弯角，再沿拐弯腿过去
	if absf(sf.x - mid_s) + absf(sf.y - mid_t) > 0.7:
		return _alley_point_st(cell, mid_s, mid_t)
	return _alley_point_st(cell, mid_s, clampf(sn.y, lo, hi))


## 鸡的水平占地为正方形。通常只覆盖一个空地格，靠墙时至多检查四格。
## 暗巷内芯与关闭门扇使用创建碰撞体时保存的边界。
func footprint_blocked(x: float, z: float, radius: float) -> bool:
	var min_x := roundi((x - radius) / CELL + HALF_F)
	var max_x := roundi((x + radius) / CELL + HALF_F)
	var min_z := roundi((z - radius) / CELL + HALF_F)
	var max_z := roundi((z + radius) / CELL + HALF_F)
	for gz in range(min_z, max_z + 1):
		for gx in range(min_x, max_x + 1):
			if is_wall(gx, gz):
				return true
			var cell := Vector2i(gx, gz)
			if alley_mask[_idx(gx, gz)]:
				var core: Rect2 = alley_cells[cell]["solid_rect"]
				if core.grow(radius).has_point(Vector2(x, z)):
					return true
			var door = _door_cells.get(cell)
			if door != null and not door.opened:
				var bounds: AABB = door.bounds
				if bounds.grow(radius).has_point(Vector3(x, 0.0, z)):
					return true
	return false


## 世界坐标是不是实心。巷格在 grid 上算「可通行」（不然巷里的鸡走不出来），
## 但几何上只有一条 2.2 米宽的 L 形缝，剩下的都是石头 —— 碰撞判定不能只看 grid。
func point_solid(p: Vector3) -> bool:
	var c := world_to_cell(p)
	var door = _door_cells.get(c)
	if door != null and not door.opened and door.bounds.has_point(p):
		return true
	if is_wall(c.x, c.y):
		return true
	if alley_mask[_idx(c.x, c.y)] == 1 and not _in_alley_tunnel(c, p):
		return true
	return false


## 两个世界坐标之间有没有墙挡着（沿格子走 DDA，够用）
func visible_from(a: Vector3, b: Vector3, ignore_door: Dictionary = {}) -> bool:
	for door in doors:
		if not door.opened and not is_same(door, ignore_door) and door.bounds.intersects_segment(a, b) != null:
			return false
	var dir := Vector3(b.x - a.x, 0.0, b.z - a.z)
	var length := dir.length()
	if length < 0.01:
		return true
	dir /= length
	var steps := int(length / (CELL * 0.34)) + 1
	var prev := Vector2i(-999, -999)
	for i in range(1, steps + 1):
		var t := float(i) / float(steps)
		var p := a + dir * (length * t)
		var c := world_to_cell(p)
		if c == prev:
			continue
		prev = c
		if is_wall(c.x, c.y):
			return false
		# 巷格在网格上是「空地」，但几何上只是墙里的一条 2.2 米宽的缝：
		# 按真实通道形状再判一次，隔着石头看不见巷底
		if alley_mask[_idx(c.x, c.y)] == 1 and not _in_alley_tunnel(c, p):
			return false
	return true


# ---------------------------------------------------------------- 贴图（GLB 缺失时的回退）
func _make_brick_texture() -> ImageTexture:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var mortar := Color(0.42, 0.30, 0.24)
	var brick_a := Color(0.46, 0.26, 0.21)
	var brick_b := Color(0.40, 0.23, 0.18)
	for y in size:
		var row := y / 16
		var offset := 16 if row % 2 == 1 else 0
		for x in size:
			var bx := (x + offset) % 32
			var by := y % 16
			var c := mortar
			if bx >= 2 and by >= 2 and by < 14:
				c = brick_a if (x / 32 + row) % 2 == 0 else brick_b
				var n := (sin(x * 12.9898 + y * 78.233) * 43758.5453)
				n = n - floor(n)
				c = c.lerp(Color(0.7, 0.45, 0.35), n * 0.18)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)


func _make_ground_texture() -> ImageTexture:
	var size := 64
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var base := Color(0.30, 0.29, 0.23)
	for y in size:
		for x in size:
			var n := (sin(x * 12.9898 + y * 78.233) * 43758.5453)
			n = n - floor(n)
			var c := base.lerp(Color(0.38, 0.37, 0.29), n * 0.5)
			if (x % 32 == 0) or (y % 32 == 0):
				c = base.darkened(0.22)
			img.set_pixel(x, y, c)
	return ImageTexture.create_from_image(img)
