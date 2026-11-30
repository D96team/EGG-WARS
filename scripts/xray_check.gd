extends SceneTree
## 对比两帧：开着轮廓 vs 关掉轮廓，暖橙色像素差多少 —— 差得多就证明真的隔墙可见


func _count(file_name: String, label: String) -> int:
	var img := Image.load_from_file("res://shot_xray/" + file_name)
	if img == null:
		print("%s 读不到" % label)
		return -1
	img.convert(Image.FORMAT_RGB8)
	var w := img.get_width()
	var h := img.get_height()
	var amber := 0
	for y in range(0, h, 2):
		for x in range(0, w, 2):
			var c := img.get_pixel(x, y)
			# 放宽：只要明显偏暖（红 > 蓝）且够亮，就算轮廓的一部分
			if c.r > 0.45 and c.r > c.b * 1.25 and c.g > c.b * 1.02:
				amber += 1
	print("%-16s 暖橙色像素 %d" % [label, amber])
	return amber


func _init() -> void:
	var on_n := _count("s00000012.png", "轮廓开 第12帧")
	var off_n := _count("s00000038.png", "轮廓关 第38帧")
	if on_n < 0 or off_n < 0:
		quit()
		return
	var diff := on_n - off_n
	print("差值 %d（开着比关着多出来的就是穿墙看到的）" % diff)
	if diff > 200:
		print("判定：隔墙轮廓有效 ✓")
	elif diff > 40:
		print("判定：有轮廓但面积小（可能太远/太小）")
	else:
		print("判定：轮廓没画出来 ✗")
	quit()
