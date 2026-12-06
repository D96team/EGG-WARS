extends SceneTree
## 只读探测：验证可变字重对渲染尺寸的影响 + 字体文件大小

func _initialize() -> void:
	for path in ["C:/Windows/Fonts/NotoSansSC-VF.ttf", "C:/Windows/Fonts/NotoSerifSC-VF.ttf"]:
		var f := FontFile.new()
		var err := f.load_dynamic_font(path)
		var sz := FileAccess.get_size(path)
		print("=== ", path.get_file(), " ===")
		print("  err=", err, " name=", f.get_font_name(), " size=%.2f MB" % (float(sz) / 1048576.0))
		if err != OK:
			continue
		print("  可变轴=", f.get_supported_variation_list())
		var txt := "EGG WARS 鸡窝迷宫 0123456789"
		for w in [100.0, 400.0, 700.0, 900.0]:
			f.set_variation_coordinates(0, {2003265652: w})
			var s := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 48)
			print("  wght=%3d -> width=%.1f height=%.1f" % [int(w), s.x, s.y])
		# 数字等宽：对比 1 和 0 的宽度
		f.set_variation_coordinates(0, {2003265652: 400.0})
		var w1 := f.get_string_size("1", HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
		var w0 := f.get_string_size("0", HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x
		print("  数字宽度 1=%.2f 0=%.2f（相等=等宽数字）" % [w1, w0])
	quit()
