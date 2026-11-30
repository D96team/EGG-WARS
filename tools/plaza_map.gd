extends SceneTree
## 打印中心广场（含外圈墙）的网格：墙/空地/鸡窝/商店/火盆，用来挑「背贴墙」的摊位格

var _world: Node3D


func _initialize() -> void:
	var scr: GDScript = load("res://scripts/world.gd")
	_world = scr.new()
	root.add_child(_world)
	_world.build(20261126)

	var nests: Array = []
	for n: Vector3 in _world.nests:
		nests.append(_world.world_to_cell(n))

	print("     " + "".join(range(19, 32).map(func(i): return "%2d" % i)))
	for z in range(19, 32):
		var row := "z%2d  " % z
		for x in range(19, 32):
			var ch := "#" if _world.is_wall(x, z) else "."
			var c := Vector2i(x, z)
			if c == _world.SHOP_CELL:
				ch = "S"
			elif nests.has(c):
				ch = "N"
			elif c in [Vector2i(25, 25)]:
				ch = "F"
			elif c in [Vector2i(23, 23), Vector2i(27, 23), Vector2i(23, 27), Vector2i(27, 27)]:
				ch = "b"
			row += " " + ch
		print(row)

	# 广场里的暗巷格，确认没和摊位撞
	print("---- 广场内的巷格（alley_cells 中落在 19..31 的）")
	for k in _world.alley_cells.keys():
		var c: Vector2i = k
		if c.x >= 19 and c.x <= 31 and c.y >= 19 and c.y <= 31:
			print("   巷格 %s" % str(c))
	print("---- 摊位")
	print("   SHOP_CELL %s · 原点 %s · 交互点 %s" % [
		str(_world.SHOP_CELL), str(_world.shop.position.round()), str(_world.shop_pos.round())])

	# 每个「贴墙空地」的墙在哪个方向 + 该方向墙面到格心的距离
	print("---- 贴墙空地与墙面距离")
	for z in range(21, 30):
		for x in range(21, 30):
			if _world.is_wall(x, z):
				continue
			var dirs := {"W": Vector2i(-1, 0), "E": Vector2i(1, 0), "N": Vector2i(0, -1), "S": Vector2i(0, 1)}
			for k in dirs:
				var d: Vector2i = dirs[k]
				if _world.is_wall(x + d.x, z + d.y):
					var p: Vector3 = _world.cell_center(x, z)
					var q: Vector3 = _world.cell_center(x + d.x, z + d.y)
					print("  格(%d,%d) %s 侧贴墙 · 格心间距 %.1f 米" % [x, z, k, p.distance_to(q)])
	quit()
