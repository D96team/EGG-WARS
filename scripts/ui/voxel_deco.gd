extends RefCounted
class_name VoxelDeco
## 体素装饰静态库：所有函数只通过传入的 CanvasItem 调 draw_*，
## 与 hotbar.gd 的图标同一套语汇；纯显示工具，不碰输入与布局。
## 静态类型 GDScript；中文注释。

const COPPER := Color(1.0, 0.80, 0.36)


## 半透明暗底 + 顶边一线高光 + 铜金细描边 + 四个 L 形装饰角。
## corners_only=true 时只画四角括号（用于全屏/面板外框，不压内容）。
static func panel(ci: CanvasItem, r: Rect2, accent: Color, corners_only: bool = false) -> void:
	if r.size.x <= 0.0 or r.size.y <= 0.0:
		return
	if not corners_only:
		ci.draw_rect(r, Color(0.045, 0.055, 0.075, 0.74))
		ci.draw_rect(Rect2(r.position + Vector2(1.0, 1.0), Vector2(r.size.x - 2.0, 1.0)),
			Color(1.0, 1.0, 1.0, 0.08))
		ci.draw_rect(r, Color(accent.r, accent.g, accent.b, 0.52), false, 1.0)
	var arm: float = minf(13.0, minf(r.size.x, r.size.y) * 0.32)
	var thick: float = 2.0
	for sx in [-1.0, 1.0]:
		for sy in [-1.0, 1.0]:
			var cx: float = r.position.x if sx < 0.0 else r.end.x
			var cy: float = r.position.y if sy < 0.0 else r.end.y
			var hx: float = cx if sx < 0.0 else cx - arm
			var vy: float = cy if sy < 0.0 else cy - arm
			ci.draw_rect(Rect2(hx, cy - thick * 0.5, arm, thick),
				Color(accent.r, accent.g, accent.b, 0.96))
			ci.draw_rect(Rect2(cx - thick * 0.5, vy, thick, arm),
				Color(accent.r, accent.g, accent.b, 0.96))


## 可复用体素图标：egg / coin / sun / moon / shield / heart / bullet。
## c 为中心点，s 为缩放；只用 draw_*，缩放不糊。
static func icon(ci: CanvasItem, kind: StringName, c: Vector2, tint: Color, s: float = 1.0) -> void:
	match kind:
		&"egg":
			ci.draw_colored_polygon(_at(PackedVector2Array([
				Vector2(0, -11), Vector2(6, -9), Vector2(9, -2), Vector2(8, 5),
				Vector2(4, 10), Vector2(-4, 10), Vector2(-8, 5), Vector2(-9, -2), Vector2(-6, -9),
			]), c, s), tint)
			ci.draw_colored_polygon(_at(PackedVector2Array([
				Vector2(-4, -6), Vector2(-1, -8), Vector2(1, -7), Vector2(-2, -3),
			]), c, s), tint.lightened(0.45))
		&"coin":
			ci.draw_colored_polygon(_at(PackedVector2Array([
				Vector2(-5, -10), Vector2(5, -10), Vector2(10, -5), Vector2(10, 5),
				Vector2(5, 10), Vector2(-5, 10), Vector2(-10, 5), Vector2(-10, -5),
			]), c, s), tint.darkened(0.22))
			ci.draw_colored_polygon(_at(PackedVector2Array([
				Vector2(-4, -8), Vector2(4, -8), Vector2(8, -4), Vector2(8, 4),
				Vector2(4, 8), Vector2(-4, 8), Vector2(-8, 4), Vector2(-8, -4),
			]), c, s), tint)
			ci.draw_rect(Rect2(c + Vector2(-4, -6) * s, Vector2(2, 3) * s), tint.lightened(0.5))
		&"sun":
			ci.draw_colored_polygon(_at(PackedVector2Array([
				Vector2(0, -6), Vector2(6, 0), Vector2(0, 6), Vector2(-6, 0),
			]), c, s), tint)
			for i in 8:
				var a: float = TAU * float(i) / 8.0
				var d: Vector2 = Vector2(cos(a), sin(a))
				ci.draw_line(c + d * 8.5 * s, c + d * 11.5 * s, tint, 2.0 * s)
		&"moon":
			# 月牙 = 外圆挖掉一个右移的内圆。两圆交点必须精确闭合，
			# 否则内外弧互相穿过 → 多边形成自交 → draw_colored_polygon 三角化失败刷错误。
			var mr: float = 10.0          # 外圆半径 R
			var mdx: float = 4.0          # 内圆圆心右移量 d
			var mrin: float = 8.0         # 内圆半径 r
			# 两圆交点横坐标：x = (R² − r² + d²) / 2d，纵坐标由外圆方程解出
			var ix: float = (mr * mr - mrin * mrin + mdx * mdx) / (2.0 * mdx)
			var iy: float = sqrt(maxf(mr * mr - ix * ix, 0.0))
			var a_out: float = atan2(-iy, ix)   # 外圆·下交点角（负）
			var a_in: float = atan2(iy, ix - mdx)  # 内圆·上交点角（正）
			var pts := PackedVector2Array()
			# ① 外弧：下交点 → 经最左 → 上交点（顺时针绕左侧长弧）
			var n_out: int = 18
			for i in n_out + 1:
				var t: float = a_out - (TAU + 2.0 * a_out) * float(i) / float(n_out)
				pts.append(Vector2(cos(t), sin(t)) * mr)
			# ② 内弧：上交点 → 经最左凹口 → 下交点（首尾由外弧给出，只取中间点）
			var n_in: int = 14
			for i in range(1, n_in):
				var t2: float = a_in + (TAU - 2.0 * a_in) * float(i) / float(n_in)
				pts.append(Vector2(cos(t2) * mrin + mdx, sin(t2) * mrin))
			pts.reverse()   # 转成逆时针绕序，避免部分平台三角化告警
			ci.draw_colored_polygon(_at(pts, c, s), tint)
		&"shield":
			ci.draw_colored_polygon(_at(PackedVector2Array([
				Vector2(0, -11), Vector2(10, -7), Vector2(9, 3), Vector2(0, 11),
				Vector2(-9, 3), Vector2(-10, -7),
			]), c, s), tint.darkened(0.28))
			ci.draw_colored_polygon(_at(PackedVector2Array([
				Vector2(0, -7), Vector2(6, -4), Vector2(5, 2), Vector2(0, 7),
				Vector2(-5, 2), Vector2(-6, -4),
			]), c, s), tint)
		&"heart":
			ci.draw_rect(Rect2(c + Vector2(-9, -7) * s, Vector2(7, 7) * s), tint)
			ci.draw_rect(Rect2(c + Vector2(2, -7) * s, Vector2(7, 7) * s), tint)
			ci.draw_colored_polygon(_at(PackedVector2Array([
				Vector2(-9, -3), Vector2(9, -3), Vector2(0, 11),
			]), c, s), tint)
		&"bullet":
			ci.draw_rect(Rect2(c + Vector2(-4, -3) * s, Vector2(8, 10) * s), tint.darkened(0.12))
			ci.draw_rect(Rect2(c + Vector2(-4, -3) * s, Vector2(8, 2) * s), tint.lightened(0.35))
			ci.draw_colored_polygon(_at(PackedVector2Array([
				Vector2(-4, -3), Vector2(4, -3), Vector2(0, -10),
			]), c, s), tint)
			ci.draw_rect(Rect2(c + Vector2(-5, 6) * s, Vector2(10, 2) * s), tint.darkened(0.35))
		_:
			ci.draw_rect(Rect2(c - Vector2(3, 3) * s, Vector2(6, 6) * s), tint)


## 把一组局部坐标点平移到 c 并按 s 缩放
static func _at(src: PackedVector2Array, c: Vector2, s: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in src:
		out.append(c + p * s)
	return out
