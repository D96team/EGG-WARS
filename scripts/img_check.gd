extends SceneTree
## 不开 vision 也能验收：统计每张截图平均亮度 / 过曝比例 / 死黑比例


func _init() -> void:
	var files := [
		["s00000015.png", "复活点 · 初始"],
		["s00000050.png", "复活点 · 看北"],
		["s00000110.png", "复活点 · 看东"],
		["s00000200.png", "近窝西北 · 远景"],
		["s00000260.png", "近窝西北 · 棚内"],
		["s00000310.png", "空旷场所"],
		["s00000385.png", "封闭房间 A"],
		["s00000450.png", "开火 1"],
		["s00000475.png", "开火 2"],
		["s00000500.png", "开火 3"],
	]
	for item in files:
		var path: String = "res://shot_w/" + String(item[0])
		var img := Image.load_from_file(path)
		if img == null:
			print("%s 读不到" % item[1])
			continue
		img.convert(Image.FORMAT_RGB8)
		var w := img.get_width()
		var h := img.get_height()
		var sum := 0.0
		var over := 0
		var dark := 0
		var n := 0
		# 只看画面中间 80%，避开 HUD 文字
		for y in range(int(h * 0.1), int(h * 0.9), 4):
			for x in range(int(w * 0.1), int(w * 0.9), 4):
				var c := img.get_pixel(x, y)
				var l := (c.r + c.g + c.b) / 3.0
				sum += l
				if l > 0.92:
					over += 1
				if l < 0.05:
					dark += 1
				n += 1
		print("%-16s %dx%d  平均亮度 %.3f  过曝 %5.1f%%  死黑 %5.1f%%" % [
			item[1], w, h, sum / n, 100.0 * over / n, 100.0 * dark / n])
	quit()
