extends SceneTree
## 设置页截图检查：不开 vision 也能判断面板是不是真的画出来了


func _init() -> void:
	var path := "res://shot_ui/s00000039.png"
	var img := Image.load_from_file(path)
	if img == null:
		print("读不到 %s" % path)
		quit()
		return
	img.convert(Image.FORMAT_RGB8)
	var w := img.get_width()
	var h := img.get_height()
	print("分辨率 %dx%d" % [w, h])

	# 面板区域 vs 面板外：面板外应该是压暗的场景，面板内应该是一块稍亮的灰色底 + 文字
	var regions: Array = [
		["面板内", 240, 90, 1030, 620],
		["面板外", 0, 0, 190, 700],
	]
	for reg in regions:
		var x0: int = int(reg[1])
		var y0: int = int(reg[2])
		var x1: int = int(reg[3])
		var y1: int = int(reg[4])
		var sum := 0.0
		var n := 0
		var mn := 1.0
		var mx := 0.0
		for y in range(y0, y1, 5):
			for x in range(x0, x1, 5):
				var c := img.get_pixel(x, y)
				var l := (c.r + c.g + c.b) / 3.0
				sum += l
				n += 1
				mn = minf(mn, l)
				mx = maxf(mx, l)
		print("%-4s 平均 %.3f   最暗 %.3f   最亮 %.3f   极差 %.3f" % [reg[0], sum / n, mn, mx, mx - mn])

	# 颜色簇数量：纯色面板只有几簇，有文字和滑块会几十上百簇
	var cols := {}
	for y in range(0, h, 3):
		for x in range(0, w, 3):
			var c2 := img.get_pixel(x, y)
			var key := "%d,%d,%d" % [int(c2.r * 10.0), int(c2.g * 10.0), int(c2.b * 10.0)]
			cols[key] = true
	print("不同颜色簇 %d 个（>40 说明文字/控件都画出来了）" % cols.size())
	quit()
