extends SceneTree
## 字重视觉验证：同一串文字用 100 / 400 / 700 / 900 四种可变字重渲染并截图。
## 用法：godot --path . --write-movie "shot_font/w.png" --fixed-fps 30 --quit-after 3 --script res://tools/font_weight_shot.gd

func _initialize() -> void:
	var root_ctl := Control.new()
	root_ctl.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(root_ctl)

	var bg := ColorRect.new()
	bg.color = Color(0.06, 0.08, 0.11)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	root_ctl.add_child(bg)

	var path := "res://assets/fonts/NotoSansSC-VF.ttf"
	var weights := [100.0, 400.0, 700.0, 900.0]
	for i in weights.size():
		var f := FontFile.new()
		f.load_dynamic_font(path)
		f.set_variation_coordinates(0, {2003265652: float(weights[i])})
		var lb := Label.new()
		lb.text = "EGG WARS 鸡窝迷宫 0123 得分 128"
		lb.position = Vector2(60, 40 + i * 80)
		lb.add_theme_font_override("font", f)
		lb.add_theme_font_size_override("font_size", 42)
		lb.add_theme_color_override("font_color", Color(1, 0.86, 0.42))
		root_ctl.add_child(lb)
		var tag := Label.new()
		tag.text = "wght=%d" % int(weights[i])
		tag.position = Vector2(900, 50 + i * 80)
		tag.add_theme_font_size_override("font_size", 22)
		tag.add_theme_color_override("font_color", Color.WHITE)
		root_ctl.add_child(tag)
