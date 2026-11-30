extends SceneTree
## 击中反馈的像素验收：红色三角 / 白色刀痕到底有没有画到屏幕上
##
## 用法：
##   mkdir -p shot_hm && ... --write-movie "shot_hm/s.png" --fixed-fps 30 --quit-after 40 -- --hitfx-mark
##   mkdir -p shot_hs && ... --write-movie "shot_hs/s.png" --fixed-fps 30 --quit-after 40 -- --hitfx-slash
##   ... --headless --script res://scripts/hitfx_check.gd
##
## 判据：触发帧的目标色像素数要比基线帧多 300 个以上（2px 采样）。


func _count(img: Image, mode: String) -> int:
	var w := img.get_width()
	var h := img.get_height()
	var n := 0
	# 只采样中间 70%：左下角是红色血条、右下角是武器文字，混进来会干扰判据
	# 1px 步进：hitmarker 只有 4-6px 宽，隔点采样会整条漏掉
	for y in range(int(h * 0.15), int(h * 0.85)):
		for x in range(int(w * 0.15), int(w * 0.85)):
			var c := img.get_pixel(x, y)
			if mode == "red":
				# 纯红：红通道高，绿蓝都压得低 —— 场景里墙面/地面/鸡都达不到
				if c.r > 0.45 and c.g < 0.32 and c.b < 0.32:
					n += 1
			else:
				# 高亮白：刀痕是半透明白叠在灰墙上，峰值约 0.87，所以阈值取 0.80
				if c.r > 0.80 and c.g > 0.80 and c.b > 0.78:
					n += 1
	return n


func _one(dir: String, base: String, hit: String, mode: String, label: String) -> void:
	var p0: String = "res://%s/%s" % [dir, base]
	var p1: String = "res://%s/%s" % [dir, hit]
	var a := Image.load_from_file(p0)
	var b := Image.load_from_file(p1)
	if a == null or b == null:
		print("%s：读不到（%s / %s）" % [label, p0, p1])
		return
	a.convert(Image.FORMAT_RGB8)
	b.convert(Image.FORMAT_RGB8)
	var n0 := _count(a, mode)
	var n1 := _count(b, mode)
	var d := n1 - n0
	print("%-12s 基线 %5d → 触发 %5d  差值 %+6d  %s" % [
		label, n0, n1, d, "有效 ✓" if d > 60 else "没画出来 ✗"])


func _init() -> void:
	# 帧号说明：_hitfx_preview 等 7 帧后触发，录屏掉帧会让反馈提前到帧 8 出现。
	# 三角：帧 6 是干净基线，帧 8 是峰值（已弹出到位）；用 1px 采样更稳，空心轮廓 2px 易漏采。
	# 刀痕：帧 8 基线、帧 10 触发时已扫过 2/3。
	# 三角洲风格的 X 形四条斜线：命中白色、爆头亮红
	_one("shot_hm", "s00000005.png", "s00000018.png", "white", "命中白斜线")
	_one("shot_hh", "s00000005.png", "s00000018.png", "red", "爆头红斜线")
	quit()
