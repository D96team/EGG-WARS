extends SceneTree
## 打印小刀挥砍每一帧的真实姿态：刀尖在相机空间的位置 / 刀身仰角 / 画面内夹角。
## 目的是把设计稿的姿态对到动画的真实帧上，而不是靠眼睛猜。
## 相机空间：x 右、y 上、z 后（-z 为前）。屏幕 x = cam.x，屏幕 y = cam.y。

const W := preload("res://scripts/weapon_view.gd")

func _init() -> void:
	print("[SWING] windup=%.2f strike=%.2f hold=%.2f follow=%.1f"
		% [W.SWING_WINDUP, W.SWING_STRIKE, W.SWING_HOLD, W.SWING_FOLLOW])
	for kind in [1]:
		print("\n--- kind %d ---" % kind)
		print("   s     gripX gripY | tipX  tipY  | elev  scrAng  tipDir")
		for i in 21:
			var s := 0.04 + float(i) * 0.02
			var xf := W.swing_xform(s, kind)
			var grip := W.knife_point(xf, W.KNIFE_GRIP_MODEL)
			var tip := W.knife_point(xf, W.KNIFE_TIP_MODEL)
			var d := tip - grip
			var elev := rad_to_deg(asin(clampf(d.normalized().y, -1.0, 1.0)))
			var sdx := tip.x - grip.x
			var sdy := tip.y - grip.y
			var scr := rad_to_deg(atan2(sdy, sdx))
			var dir := "右" if sdx > 0.0 else "左"
			if absf(sdx) < 0.01:
				dir = "正上" if sdy > 0.0 else "正下"
			print("%.2f  %6.3f %6.3f | %6.3f %6.3f | %5.1f %6.1f  %s"
				% [s, grip.x, grip.y, tip.x, tip.y, elev, scr, dir])
	quit(0)
