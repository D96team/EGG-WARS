extends Control
## 小刀美术设计稿 v5 的矢量版面。由 tools/knife_design_sheet.gd 渲染成 PNG。
## 目的：一页说清「模型比例 / 配色数值 / 材质参数 / 握持姿态」，可直接交付建模 AI。

const W := 2560.0
const H := 1600.0

const PAPER := Color("#f4f1ea")
const INK := Color("#1b1f1b")
const SUB := Color("#6a6e64")
const RULE := Color("#cfc8b7")
const ACCENT := Color("#a2762c")
const BAD := Color("#a83a24")
const GOOD := Color("#3f6b3a")

const C_EDGE := Color("#e8ebee")
const C_FACE := Color("#8a9099")
const C_BEVEL := Color("#6e747a")
const C_SPINE := Color("#5a6068")
const C_STONE := Color("#5e6462")
const C_STONE_HI := Color("#737875")
const C_STONE_D := Color("#414744")
const C_WOOD := Color("#6e4a2e")
const C_WOOD_HI := Color("#80583a")
const C_WOOD_D := Color("#4a2f1b")
const C_HAND := Color("#dcc2a8")
const C_SKIN := Color("#d7bda7")
const C_SKIN_D := Color("#b2916f")

const X0 := 270.0
const Z_TIP := -762.0
const Z_GF := -445.0
const Z_GB := -415.0
const Z_CB := -395.0
const Z_GRB := -275.0
const Z_PB := -245.0
const Z_GRIP_MID := -338.0
const Y0 := -120.0

const TIP_YLO := -127.0
const TIP_YHI := -109.4
const BASE_YLO := -156.5
const BASE_YHI := -82.4
const EDGE_H := 7.5
const BASE_BEVEL_TOP := -136.0
const TIP_BEVEL_TOP := -116.5
const GUARD_H := 88.0
const GUARD_Y := -119.45
const COLLAR_H := 62.0
const GRIP_H := 58.0
const POMMEL_H := 62.0
# 刀面法向（X）的厚度：偏航时露出侧面用
const GUARD_X := 88.0
const COLLAR_X := 60.0
const GRIP_X := 56.0
const POMMEL_X := 60.0
const HAND_X := 74.0
# D 图的待机姿态（yaw, pitch, roll）：与 grip_viewer.html 同一套口径
const POSE_IDLE := Vector3(-20.0, 35.0, -25.0)
# D 图的横砍姿态：对齐动画 kind 1「由右向左扫」的 s≈0.40 帧
# （实测刀尖仰角 53°、画面内 124°，刀尖已到屏幕左半）。yaw≈0 是让刀面正对镜头 ——
# 该帧刀面法线 (0, 0.3, 0.9) 基本朝相机，所以不用转偏航。
const POSE_SLASH := Vector3(0.0, 15.0, 34.0)
# 另加的一帧：从左往右扫（用户在预览器里挑的 -135/10/120），刀尖朝左下。
# 动画里没有这一帧（kind 1 是右→左、刀尖朝上；kind 0 是左→右、刀尖也朝上），
# 所以图上只标姿态角、不画扫掠弧 —— 起手/收势角还没定。
const POSE_CHOP := Vector3(-135.0, 10.0, 120.0)
# 这一刀的扫掠范围（画面角度，游戏口径 y 向上）：起手 61° → 扫到左侧 125°
const SWEEP_FROM := 61.0
const SWEEP_TO := 125.0
# 左→右扫：起手就是 POSE_CHOP（刀尖朝左下，画面 210°），收势扫到竖直（画面 90°）。
# 弧线走**上侧**：刀尖从左下经左侧往上抬到竖直，全程 120°（用户指定，不是镜像兜底那版）。
const CHOP_FROM := 210.0
const CHOP_TO := 90.0
# 兼容旧引用：这三条只描述待机姿态
const YAW_DEG := -20.0
# D 图的俯仰角（度）：略微俯视，才看得到护手/手的顶面
const PITCH_DEG := 35.0
# D 图的相机滚转角（度）：绕视线轴歪头，只改构图不改结构；正数 = 画面逆时针
const ROLL_DEG := -25.0

var f_black: Font
var f_bold: Font
var f_reg: Font


func _ready() -> void:
	var fonts: Script = preload("res://scripts/ui/ui_fonts.gd")
	f_black = fonts.get_font(900)
	f_bold = fonts.get_font(700)
	f_reg = fonts.get_font(400)


# ---------------------------------------------------------------- 基础
func _t(pos: Vector2, s: String, size: int, col: Color, font: Font = null) -> void:
	draw_string(font if font != null else f_reg, pos, s,
		HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)


func _tw(s: String, size: int, font: Font = null) -> float:
	return (font if font != null else f_reg).get_string_size(
		s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


func _tr(pos_right: float, y: float, s: String, size: int, col: Color, font: Font = null) -> void:
	_t(Vector2(pos_right - _tw(s, size, font), y), s, size, col, font)


func _hr(y: float, x0: float, x1: float, col := RULE, w := 1.0) -> void:
	draw_line(Vector2(x0, y), Vector2(x1, y), col, w)


func _poly(pts: PackedVector2Array, col: Color) -> void:
	draw_colored_polygon(pts, col)


func _arc_line(a: Vector2, b: Vector2, col: Color, w := 1.2) -> void:
	draw_line(a, b, col, w)
	var d := (b - a).normalized()
	var n := Vector2(-d.y, d.x)
	draw_line(b, b - d * 9.0 + n * 3.5, col, w)
	draw_line(b, b - d * 9.0 - n * 3.5, col, w)
	draw_line(a, a + d * 9.0 + n * 3.5, col, w)
	draw_line(a, a + d * 9.0 - n * 3.5, col, w)


func _dim_h(x0: float, x1: float, y: float, label: String) -> void:
	_arc_line(Vector2(x0, y), Vector2(x1, y), SUB)
	var w := _tw(label, 15)
	var cx := (x0 + x1) * 0.5
	draw_rect(Rect2(cx - w * 0.5 - 7, y - 11, w + 14, 22), PAPER)
	_t(Vector2(cx - w * 0.5, y + 5), label, 15, SUB)


func _dim_v(y0: float, y1: float, x: float, label: String) -> void:
	_arc_line(Vector2(x, y0), Vector2(x, y1), SUB)
	var w := _tw(label, 15)
	var cy := (y0 + y1) * 0.5
	draw_rect(Rect2(x - w * 0.5 - 7, cy - 11, w + 14, 22), PAPER)
	_t(Vector2(x - w * 0.5, cy + 5), label, 15, SUB)


func _callout(a: Vector2, b: Vector2, label: String, left := true) -> void:
	draw_line(a, b, SUB, 1.0)
	draw_circle(a, 2.8, ACCENT)
	var w := _tw(label, 15)
	var lx := b.x - w - 8.0 if left else b.x + 8.0
	draw_rect(Rect2(lx - 4, b.y - 15, w + 8, 21), PAPER)
	_t(Vector2(lx, b.y), label, 15, SUB)


func _dash(a: Vector2, b: Vector2, col: Color, w := 1.2) -> void:
	var n := maxi(int(a.distance_to(b) / 13.0), 1)
	for i in n:
		if i % 2 == 0:
			draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), col, w)


# ---------------------------------------------------------------- 刀体
func _pf(z: float, y: float, k: float, x0: float, cy: float) -> Vector2:
	return Vector2(x0 + (z - Z_TIP) * k, cy - (y - Y0) * k)


func _quad(o: Vector2, k: float, z0: float, z1: float, y0: float, y1: float) -> PackedVector2Array:
	return PackedVector2Array([
		_pf(z0, y1, k, o.x, o.y), _pf(z1, y1, k, o.x, o.y),
		_pf(z1, y0, k, o.x, o.y), _pf(z0, y0, k, o.x, o.y)])


func _draw_knife_front(o: Vector2, k: float) -> void:
	_poly(PackedVector2Array([
		_pf(Z_TIP, TIP_YLO, k, o.x, o.y), _pf(Z_GF, BASE_YLO, k, o.x, o.y),
		_pf(Z_GF, BASE_YHI, k, o.x, o.y), _pf(Z_TIP, TIP_YHI, k, o.x, o.y)]), C_FACE)
	_poly(PackedVector2Array([
		_pf(Z_TIP, TIP_YLO, k, o.x, o.y), _pf(Z_GF, BASE_YLO, k, o.x, o.y),
		_pf(Z_GF, BASE_BEVEL_TOP, k, o.x, o.y), _pf(Z_TIP, TIP_BEVEL_TOP, k, o.x, o.y)]), C_BEVEL)
	_poly(PackedVector2Array([
		_pf(Z_TIP, TIP_YLO, k, o.x, o.y), _pf(Z_GF, BASE_YLO, k, o.x, o.y),
		_pf(Z_GF, BASE_YLO + EDGE_H, k, o.x, o.y), _pf(Z_TIP, TIP_YLO + EDGE_H, k, o.x, o.y)]), C_EDGE)
	_poly(PackedVector2Array([
		_pf(Z_TIP, TIP_YHI - 2.0, k, o.x, o.y), _pf(Z_GF, BASE_YHI - 2.0, k, o.x, o.y),
		_pf(Z_GF, BASE_YHI, k, o.x, o.y), _pf(Z_TIP, TIP_YHI, k, o.x, o.y)]), C_SPINE)
	draw_polyline(PackedVector2Array([
		_pf(Z_TIP, TIP_YLO, k, o.x, o.y), _pf(Z_GF, BASE_YLO, k, o.x, o.y),
		_pf(Z_GF, BASE_YHI, k, o.x, o.y), _pf(Z_TIP, TIP_YHI, k, o.x, o.y),
		_pf(Z_TIP, TIP_YLO, k, o.x, o.y)]), C_SPINE.darkened(0.35), 1.6)

	var g := _quad(o, k, Z_GF, Z_GB, GUARD_Y - GUARD_H * 0.5, GUARD_Y + GUARD_H * 0.5)
	_poly(g, C_STONE)
	_poly(_quad(o, k, Z_GF, Z_GB, GUARD_Y + GUARD_H * 0.5 - 9.0, GUARD_Y + GUARD_H * 0.5), C_STONE_HI)
	_poly(_quad(o, k, Z_GF, Z_GB, GUARD_Y - GUARD_H * 0.5, GUARD_Y - GUARD_H * 0.5 + 13.0), C_STONE_D)
	draw_polyline(g + PackedVector2Array([g[0]]), C_STONE_D.darkened(0.2), 1.4)

	var c := _quad(o, k, Z_GB, Z_CB, Y0 - COLLAR_H * 0.5, Y0 + COLLAR_H * 0.5)
	_poly(c, C_STONE_D)
	_poly(_quad(o, k, Z_GB, Z_CB, Y0 + COLLAR_H * 0.5 - 8.0, Y0 + COLLAR_H * 0.5), C_STONE)
	draw_polyline(c + PackedVector2Array([c[0]]), C_STONE_D.darkened(0.2), 1.2)

	var p := _quad(o, k, Z_CB, Z_GRB, Y0 - GRIP_H * 0.5, Y0 + GRIP_H * 0.5)
	_poly(p, C_WOOD)
	_poly(_quad(o, k, Z_CB, Z_GRB, Y0 + GRIP_H * 0.5 - 12.0, Y0 + GRIP_H * 0.5), C_WOOD_HI)
	_poly(_quad(o, k, Z_CB, Z_GRB, Y0 - GRIP_H * 0.5, Y0 - GRIP_H * 0.5 + 14.0), C_WOOD_D)
	for i in 5:
		var z := Z_CB + 8.0 + i * 21.0
		draw_line(_pf(z, Y0 + GRIP_H * 0.5, k, o.x, o.y), _pf(z, Y0 - GRIP_H * 0.5, k, o.x, o.y),
			C_WOOD_HI, 2.0)
	draw_polyline(p + PackedVector2Array([p[0]]), C_WOOD_HI.darkened(0.25), 1.2)

	var m := _quad(o, k, Z_GRB, Z_PB, Y0 - POMMEL_H * 0.5, Y0 + POMMEL_H * 0.5)
	_poly(m, C_STONE)
	_poly(_quad(o, k, Z_GRB, Z_PB, Y0 + POMMEL_H * 0.5 - 10.0, Y0 + POMMEL_H * 0.5), C_STONE_HI)
	_poly(_quad(o, k, Z_GRB, Z_PB, Y0 - POMMEL_H * 0.5, Y0 - POMMEL_H * 0.5 + 12.0), C_STONE_D)
	draw_polyline(m + PackedVector2Array([m[0]]), C_STONE_D.darkened(0.2), 1.4)


func _draw_knife_side(o: Vector2, k: float) -> void:
	# 侧视图横轴 = z，纵轴 = 刀厚 X（不经过 Y0 偏移）
	var body := PackedVector2Array([
		_ps(Z_TIP, 6.0, k, o.x, o.y), _ps(Z_GF, 8.0, k, o.x, o.y),
		_ps(Z_GF, -8.0, k, o.x, o.y), _ps(Z_TIP, -6.0, k, o.x, o.y)])
	_poly(body, C_FACE)
	_poly(PackedVector2Array([
		_ps(Z_TIP, 6.0, k, o.x, o.y), _ps(Z_GF, 8.0, k, o.x, o.y),
		_ps(Z_GF, 6.4, k, o.x, o.y), _ps(Z_TIP, 4.6, k, o.x, o.y)]), C_BEVEL)
	draw_polyline(body + PackedVector2Array([body[0]]), C_SPINE.darkened(0.35), 1.4)

	var g := _qside(o, k, Z_GF, Z_GB, -GUARD_H * 0.5, GUARD_H * 0.5)
	_poly(g, C_STONE)
	draw_polyline(g + PackedVector2Array([g[0]]), C_STONE_D, 1.4)
	var c := _qside(o, k, Z_GB, Z_CB, -31.0, 31.0)
	_poly(c, C_STONE_D)
	draw_polyline(c + PackedVector2Array([c[0]]), C_STONE_D, 1.2)
	var p := _qside(o, k, Z_CB, Z_GRB, -28.0, 28.0)
	_poly(p, C_WOOD)
	_poly(_qside(o, k, Z_CB, Z_GRB, 14.0, 28.0), C_WOOD_HI)
	draw_polyline(p + PackedVector2Array([p[0]]), C_WOOD_D, 1.2)
	var m := _qside(o, k, Z_GRB, Z_PB, -31.0, 31.0)
	_poly(m, C_STONE)
	draw_polyline(m + PackedVector2Array([m[0]]), C_STONE_D, 1.4)

	# 厚度标注：从刃根 / 刀尖引出
	var tip_x := _ps(Z_TIP, 0.0, k, o.x, o.y).x
	var base_x := _ps(Z_GF, 0.0, k, o.x, o.y).x
	_lead_down(Vector2(tip_x + 40, o.y + 6.0 * k), Vector2(tip_x + 40, o.y + 46), "刀尖 12")
	_lead_down(Vector2(base_x - 46, o.y + 8.0 * k), Vector2(base_x - 46, o.y + 46), "刃根 16")


func _ps(z: float, x: float, k: float, ox: float, oy: float) -> Vector2:
	return Vector2(ox + (z - Z_TIP) * k, oy - x * k)


func _qside(o: Vector2, k: float, z0: float, z1: float, x0: float, x1: float) -> PackedVector2Array:
	return PackedVector2Array([
		_ps(z0, x1, k, o.x, o.y), _ps(z1, x1, k, o.x, o.y),
		_ps(z1, x0, k, o.x, o.y), _ps(z0, x0, k, o.x, o.y)])


func _lead_down(a: Vector2, b: Vector2, label: String) -> void:
	draw_line(a, b, SUB, 1.0)
	draw_circle(a, 2.6, ACCENT)
	var w := _tw(label, 14)
	draw_rect(Rect2(b.x - w * 0.5 - 5, b.y - 1, w + 10, 20), PAPER)
	_t(Vector2(b.x - w * 0.5, b.y + 15), label, 14, SUB)


## ---------------------------------------------------------------------------
## D 图：真三维正交投影（绕竖轴偏航），八边形棱柱逐面绘制 + 平面着色
## ---------------------------------------------------------------------------
const PIVOT := Vector3(270.0, -120.0, -338.0)   # 握柄中心，作为偏航旋转中心
const BLADE_TIP_T := 12.0
const BLADE_BASE_T := 16.0
const EDGE_T := 1.5

var _faces: Array = []
var _yaw_s := 0.0
var _yaw_c := 1.0
var _pit_s := 0.0
var _pit_c := 1.0
var _kv := 1.0
var _radv := 0.0
var _roll_s := 0.0
var _roll_c := 1.0
var _ov := Vector2.ZERO
var _light := Vector3(0.44, 0.78, -0.45).normalized()


func _oct(x: float, y: float, w: float, h: float, c: float) -> PackedVector2Array:
	var hw := w * 0.5
	var hh := h * 0.5
	return PackedVector2Array([
		Vector2(x - hw + c, y - hh), Vector2(x + hw - c, y - hh),
		Vector2(x + hw, y - hh + c), Vector2(x + hw, y + hh - c),
		Vector2(x + hw - c, y + hh), Vector2(x - hw + c, y + hh),
		Vector2(x - hw, y + hh - c), Vector2(x - hw, y - hh + c)])


## 刀身截面：7 边形（刃口平面 / 左右斜面 / 左右大面 / 刀脊倒角），t=0 刀尖，t=1 刃根
func _blade_prof(t: float) -> PackedVector2Array:
	var th := lerpf(BLADE_TIP_T, BLADE_BASE_T, t) * 0.5
	var ylo := lerpf(TIP_YLO, BASE_YLO, t)
	var yhi := lerpf(TIP_YHI, BASE_YHI, t)
	var ybev := lerpf(TIP_BEVEL_TOP, BASE_BEVEL_TOP, t)
	return PackedVector2Array([
		Vector2(X0 - EDGE_T, ylo), Vector2(X0 + EDGE_T, ylo),
		Vector2(X0 + th, ybev), Vector2(X0 + th, yhi - 2.0),
		Vector2(X0, yhi),
		Vector2(X0 - th, yhi - 2.0), Vector2(X0 - th, ybev)])


func _ring(prof: PackedVector2Array, z: float) -> Array:
	var out := []
	for q in prof:
		out.append(Vector3(q.x, q.y, z))
	return out


## 相机旋转：yaw 绕上轴（刀身自转）→ pitch 绕屏幕水平轴（上下看）→ roll 绕视线轴（画面转）
## 输入输出都是「x = 深度、y = 上、z = 右」的视角空间。
func _cam_rot(v: Vector3) -> Vector3:
	var x1 := v.x * _yaw_c - v.z * _yaw_s
	var z1 := v.x * _yaw_s + v.z * _yaw_c
	var x2 := x1 * _pit_c + v.y * _pit_s
	var y2 := -x1 * _pit_s + v.y * _pit_c
	var z3 := z1 * _roll_c - y2 * _roll_s
	var y3 := y2 * _roll_c + z1 * _roll_s
	return Vector3(x2, y3, z3)


## 视角空间的方向 → 屏幕单位向量
func _dir2(v: Vector3) -> Vector2:
	var c := _cam_rot(v)
	return Vector2(c.z, -c.y).normalized()


func _view(p: Vector3) -> Vector3:
	var d := p - PIVOT
	# 第一步：把模型坐标摆成立姿。
	# 模型里刀长轴是 Z（尖 -762、尾 -245）、刀宽是 Y、刀厚是 X；
	# 视角空间要的是「x = 深度、y = 上、z = 右」。
	# 少了这一步，后面的 pitch 会绕到刀长轴上去 —— 那是让刀左右摆，不是俯仰，
	# 和外部预览器 grip_viewer.html 的语义完全对不上。
	var vx := d.x
	var vy := -d.z
	var vz := -d.y
	# 第二步：握持姿态 —— 绕初始深度轴把刀摆到「与竖直 N°」。
	# 这是姿势，不是相机，所以必须在相机旋转之前、在世界里完成，
	# 否则它会和 roll 同轴叠加，把用户看到的角度搅乱。
	var t := -_radv
	var ct := cos(t)
	var st := sin(t)
	return _cam_rot(Vector3(vx, vy * ct - vz * st, vy * st + vz * ct))


func _scr(p: Vector3) -> Vector2:
	return _ov + Vector2(p.z * _kv, -p.y * _kv)


func _face(pts: Array, base: Color, gain := 1.0, bias := 0.0, edge := true) -> void:
	if pts.size() < 3:
		return
	var vp: Array = []
	for q in pts:
		vp.append(_view(q))
	var n: Vector3 = (vp[1] - vp[0]).cross(vp[2] - vp[0])
	if n.length() < 1e-7:
		return
	n = n.normalized()
	if n.x < 0.0:
		n = -n
	var lit := clampf(0.76 + 0.44 * n.dot(_light), 0.46, 1.18)
	var scr := PackedVector2Array()
	# 深度用"面上最靠前的点"：长条面（手/小臂 400 mm）用重心会被拉远，导致柄从拳头里透出来
	var dmax := -1e9
	for q in vp:
		dmax = maxf(dmax, q.x)
		scr.append(_scr(q))
	_faces.append({"pts": scr, "d": dmax + bias, "edge": edge,
		"col": Color(base.r * lit * gain, base.g * lit * gain, base.b * lit * gain)})


func _loft(r0: Array, r1: Array, col: Color, gain := 1.0) -> void:
	var n := r0.size()
	for i in n:
		var j := (i + 1) % n
		_face([r0[i], r0[j], r1[j], r1[i]], col, gain)


func _prism(z0: float, z1: float, prof: PackedVector2Array, col: Color) -> void:
	var a := _ring(prof, z0)
	var b := _ring(prof, z1)
	_loft(a, b, col)
	_face(a, col)
	_face(b, col)


func _draw_grip(o: Vector2, pose: Vector3, k: float, vertical_ref: bool,
		sweep := Vector2(999.0, 999.0)) -> void:
	var g := o

	# 每个姿态都是完整的三段角（yaw 绕刀长轴 / pitch 上下看 / roll 刀身往哪边倒）。
	# 横砍以前只是"在待机基础上再歪一点"，跟用户在预览器里挑出来的姿态对不上；
	# 现在两幅图各自吃一整组角，序号和 grip_viewer.html 完全一致。
	var yaw_use := pose.x
	var pit_use := pose.y
	var roll_use := pose.z

	# 环境变量可临时覆盖三个角（做对照渲染用），只作用于待机那幅
	if OS.get_environment("KNIFE_YAW") != "":
		yaw_use = float(OS.get_environment("KNIFE_YAW"))
	if OS.get_environment("KNIFE_PITCH") != "":
		pit_use = float(OS.get_environment("KNIFE_PITCH"))
	if OS.get_environment("KNIFE_ROLL") != "":
		roll_use = float(OS.get_environment("KNIFE_ROLL"))

	_yaw_s = sin(deg_to_rad(yaw_use))
	_yaw_c = cos(deg_to_rad(yaw_use))
	_pit_s = sin(deg_to_rad(pit_use))
	_pit_c = cos(deg_to_rad(pit_use))
	_roll_s = sin(deg_to_rad(roll_use))
	_roll_c = cos(deg_to_rad(roll_use))
	_kv = k
	_radv = 0.0   # 姿态由 roll 承担，这里不再额外倾斜
	_ov = o
	_faces.clear()

	# ---- 刀身：尖→根渐变的 7 边形棱柱 ----
	var rt := _ring(_blade_prof(0.0), Z_TIP)
	var rb := _ring(_blade_prof(1.0), Z_GF)
	var side_cols := [C_EDGE, C_BEVEL, C_FACE, C_SPINE, C_SPINE, C_FACE, C_BEVEL]
	for i in 7:
		var j := (i + 1) % 7
		_face([rt[i], rt[j], rb[j], rb[i]], side_cols[i], 1.18)
	_face(rt, C_EDGE, 1.18)
	_face(rb, C_FACE, 1.18)

	# ---- 护手 / 套环 / 柄尾：八边形棱柱 ----
	_prism(Z_GF, Z_GB, _oct(X0, GUARD_Y, GUARD_X, GUARD_H, 8.0), C_STONE)
	_prism(Z_GB, Z_CB, _oct(X0, Y0, COLLAR_X, COLLAR_H, 7.0), C_STONE_D)
	_prism(Z_GRB, Z_PB, _oct(X0, Y0, POMMEL_X, POMMEL_H, 10.0), C_STONE)

	# ---- 握柄：带掌部隆起 + 5 道凸棱的八边形管（按 z 排序后逐段连接）----
	var secs := [
		[-395.0, GRIP_X, GRIP_H, 9.0], [-372.0, GRIP_X, GRIP_H, 9.0],
		[-366.0, 60.0, 62.0, 9.0], [-304.0, 60.0, 62.0, 9.0],
		[-298.0, GRIP_X, GRIP_H, 9.0], [-275.0, GRIP_X, GRIP_H, 9.0]]
	for zc in [-385.0, -363.0, -341.0, -319.0, -297.0]:
		secs.append([zc - 3.0, 62.0, 64.0, 10.0])
		secs.append([zc + 3.0, 62.0, 64.0, 10.0])
	secs.sort_custom(func(a, b): return float(a[0]) < float(b[0]))
	var prev: Array = []
	for s in secs:
		var r := _ring(_oct(X0, Y0, float(s[1]), float(s[2]), float(s[3])), float(s[0]))
		if prev.is_empty():
			_face(r, C_WOOD)
		else:
			_loft(prev, r, C_WOOD, 1.06)
		prev = r
	_face(prev, C_WOOD, 1.06)

	# ---- 手 + 前臂：一根长方体（74 × 400 × 78），刀柄横穿其中 ----
	# 沿长轴切成 6 段再各自做面，并整体 bias -800 压到刀之后。
	# 参考图里握柄是从护手到柄尾完整可见的，说明手是从柄的"背后"横穿过去、并不包在前面；
	# 若按真实深度排序，74 mm 厚的手会比 56 mm 的柄更靠前，整根柄就被盖没了。
	# gain 1.14：手的侧面在平面着色下会暗到接近木柄的棕色，抬亮一档才读得出是"手"。
	var hx := 37.0
	var hz := 39.0
	var y_hi := Y0 + 30.0
	var y_lo := Y0 - 230.0
	var bx0 := X0 - hx
	var bx1 := X0 + hx
	var bz0 := Z_GRIP_MID - hz
	var bz1 := Z_GRIP_MID + hz
	var segs := 6
	for si in segs:
		var ya := y_lo + (y_hi - y_lo) * float(si) / float(segs)
		var yb := y_lo + (y_hi - y_lo) * float(si + 1) / float(segs)
		var a00 := Vector3(bx0, ya, bz0)
		var a01 := Vector3(bx0, ya, bz1)
		var a10 := Vector3(bx1, ya, bz0)
		var a11 := Vector3(bx1, ya, bz1)
		var b00 := Vector3(bx0, yb, bz0)
		var b01 := Vector3(bx0, yb, bz1)
		var b10 := Vector3(bx1, yb, bz0)
		var b11 := Vector3(bx1, yb, bz1)
		_face([a00, a01, b01, b00], C_HAND, 0.98, -800.0, false)   # 背面 z-
		_face([a10, b10, b11, a11], C_HAND, 0.98, -800.0, false)   # 正面 z+
		_face([a00, b00, b10, a10], C_HAND, 0.98, -800.0, false)   # 侧面 x-
		_face([a01, a11, b11, b01], C_HAND, 0.98, -800.0, false)   # 侧面 x+
		if si == 0:
			_face([a00, a10, a11, a01], C_HAND, 0.98, -800.0, false)      # 下端封口
		if si == segs - 1:
			_face([b00, b01, b11, b10], C_HAND, 0.98, -800.0, false)      # 上端封口

	# ---- 深度排序后逐面绘制（画家算法）----
	_faces.sort_custom(func(a, b): return float(a["d"]) < float(b["d"]))
	for f in _faces:
		var pts: PackedVector2Array = f["pts"]
		# 三角扇填充：退化或自交多边形直接三角化会失败，扇形逐个三角形总是安全的
		for i in range(1, pts.size() - 1):
			var tri := PackedVector2Array([pts[0], pts[i], pts[i + 1]])
			var cr := absf((tri[1] - tri[0]).cross(tri[2] - tri[0]))
			if cr < 0.6:
				continue
			draw_colored_polygon(tri, f["col"])
		if f.get("edge", true):
			draw_polyline(pts + PackedVector2Array([pts[0]]), f["col"].darkened(0.35), 1.0)

	# ---- 姿态标注（2D 叠加）----
	# 两个参考方向都直接由三维算出来投影：刀轴 = 姿态倾斜后的上轴，竖直 = 世界的上轴。
	# 这样相机一转（尤其 roll），参考轴和画面里的刀身就会一起转，标注不会和画面对不上。
	# 参考轴取"屏幕竖直/水平"：roll 表达的是刀身相对画面的夹角，
	# 若改成世界竖直的投影，roll 会把参考轴一起转走，夹角恒为 0，标注就失效了。
	var up3 := Vector2(0.0, -1.0)
	var blade3 := _dir2(Vector3(0.0, 1.0, 0.0))
	var a_up := atan2(up3.y, up3.x)
	var a_blade := atan2(blade3.y, blade3.x)

	_dash(g + blade3 * (-70.0 * k), g + blade3 * ((Z_GRIP_MID - Z_TIP) * k), ACCENT, 1.2)

	var sc := k / 0.72            # 半径按缩放比走，否则小图上的弧会比刀还大
	var r := 116.0 * sc
	# 参考轴：待机取屏幕竖直；横砍取屏幕水平，且朝刀尖那一侧（否则弧会绕 180° 那一头去量）
	var ref3 := up3
	if not vertical_ref:
		ref3 = Vector2(signf(blade3.x), 0.0)
	var a_ref := atan2(ref3.y, ref3.x)
	var a_gap: float = angle_difference(a_ref, a_blade)
	if sweep.x < 900.0:
		# 扫掠示意：这一刀刀身指向从 sweep.x 扫到 sweep.y（游戏口径角度，y 向上），
		# 弧线上只画"扫过的范围"，末端箭头指出扫的方向 —— 单帧看不出"角度一直在变"。
		# 刀身只在其中一端，径向虚线就画在**另一端**，免得压在刀上。
		var a0 := deg_to_rad(-sweep.x)
		var a1 := deg_to_rad(-sweep.y)
		var rs := 210.0 * sc
		var a_bs := atan2(blade3.y, blade3.x)
		var d0 := absf(angle_difference(a0, a_bs))
		var d1 := absf(angle_difference(a1, a_bs))
		var a_radial := a0 if d1 < d0 else a1
		_dash(g, g + Vector2(cos(a_radial), sin(a_radial)) * rs, SUB.darkened(0.05), 1.0)
		_sweep_arc(g, rs, a0, a1, "扫过 %d°" % int(round(absf(sweep.y - sweep.x))))
	_dash(g, g + ref3 * (r + 46), SUB.darkened(0.05), 1.1)
	_gauge(g, r, a_ref, a_ref + a_gap)
	# 文字放在弧线外侧的角平分线上，且以角平分线中轴居中、垫纸底 ——
	# 否则文字向右长出去，正好压在刀身上（横砍时刀身就在右上）。
	# 待机时夹角只有 20° 出头，角平分线正落在刀身上，文字改到参考轴另一侧，
	# 让弧线完整露出来（刀身永远在角的另一侧）。
	var am := a_ref + a_gap * 0.5
	if vertical_ref:
		# 待机刀身偏在哪一侧，文字就落到竖直轴的另一侧（-sign(a_gap)）
		am = a_up - signf(a_gap) * deg_to_rad(17.0)
	# 数值直接量画面：待机 = 与竖直夹角，横砍 = 与水平夹角（刀尖在下叫俯角）
	var n := int(round(rad_to_deg(absf(a_gap))))
	var label: String
	if vertical_ref:
		label = "与竖直 %d°" % n
	elif blade3.y > 0.0:
		label = "俯角 %d°" % n
	else:
		label = "仰角 %d°" % n
	_angle_tag(g + Vector2(cos(am), sin(am)) * (r + 44), label)



## 扫掠弧：a0 → a1（画面角度，弧度）的虚线圈弧 + 末端箭头，标注压在弧外侧。
func _sweep_arc(c: Vector2, r: float, a0: float, a1: float, label: String) -> void:
	var n := 32
	for i in n:
		if i % 2 == 0:
			var aa := a0 + (a1 - a0) * float(i) / n
			var bb := a0 + (a1 - a0) * float(i + 1) / n
			draw_line(c + Vector2(cos(aa), sin(aa)) * r,
				c + Vector2(cos(bb), sin(bb)) * r, ACCENT, 1.5)
	var p := c + Vector2(cos(a1), sin(a1)) * r
	# 角度减小方向的切线（画面 y 向下，角度减 = 逆时针）
	var tv := Vector2(-sin(a1), cos(a1)) * signf(a1 - a0)
	var nv := Vector2(-tv.y, tv.x)
	draw_line(p, p - tv * 15.0 + nv * 5.5, ACCENT, 1.6)
	draw_line(p, p - tv * 15.0 - nv * 5.5, ACCENT, 1.6)
	var am := (a0 + a1) * 0.5
	_angle_tag(c + Vector2(cos(am), sin(am)) * (r + 26.0), label)


## 角度标注：以 anchor 为中心、垫纸底再写字，保证压在刀身上也读得清。
func _angle_tag(anchor: Vector2, label: String) -> void:
	var w := _tw(label, 16, f_bold)
	var pos := anchor - Vector2(w * 0.5, 6.0)
	draw_rect(Rect2(pos.x - 7, pos.y - 17, w + 14, 24), PAPER)
	_t(pos, label, 16, ACCENT, f_bold)


func _gauge(c: Vector2, r: float, a0: float, a1: float) -> void:
	var steps := 22
	for i in steps:
		var aa := a0 + (a1 - a0) * (float(i) / steps)
		var bb := a0 + (a1 - a0) * (float(i + 1) / steps)
		draw_line(c + Vector2(cos(aa), sin(aa)) * r, c + Vector2(cos(bb), sin(bb)) * r, ACCENT, 1.6)
	draw_line(c + Vector2(cos(a1), sin(a1)) * (r - 9), c + Vector2(cos(a1), sin(a1)) * (r + 9), ACCENT, 1.4)
	draw_line(c + Vector2(cos(a0), sin(a0)) * (r - 9), c + Vector2(cos(a0), sin(a0)) * (r + 9), ACCENT, 1.4)


func _draw() -> void:
	if f_reg == null:
		return
	draw_rect(Rect2(0, 0, W, H), PAPER)
	_header()
	_view_front()
	_view_side()
	_view_section()
	_view_grip()
	_palette_table()
	_size_table()
	_grip_rules()
	_forbidden()
	_footer()


func _header() -> void:
	_t(Vector2(70, 82), "EGG WARS", 26, ACCENT, f_bold)
	_t(Vector2(70, 134), "小刀美术设计稿 v5", 46, INK, f_black)
	_t(Vector2(70, 172), "第一人称近战武器 · 模型比例 / 配色数值 / 材质参数 / 握持姿态", 19, SUB)
	_tr(W - 70, 118, "TARGET v5   2026-12-08", 17, SUB, f_bold)
	_tr(W - 70, 172, "替代 v4（暖白刀身 / 金属度归零 / 单色护手，已确认观感退步）", 17, BAD)
	_hr(196, 70, W - 70, RULE, 2)


func _view_front() -> void:
	var x0 := 96.0
	var cy := 386.0
	var k := 2.02
	_t(Vector2(70, 240), "A · 正视图（看刀面）", 21, INK, f_bold)
	_t(Vector2(70 + 250, 240), "宽面朝向观察者 · 刃口在下侧", 15, SUB)
	_draw_knife_front(Vector2(x0, cy), k)

	var tip_x := x0
	var guard_x := x0 + (Z_GF - Z_TIP) * k
	var end_x := x0 + (Z_PB - Z_TIP) * k
	var cb_x := x0 + (Z_CB - Z_TIP) * k
	var grb_x := x0 + (Z_GRB - Z_TIP) * k

	_dim_h(tip_x, end_x, 486, "全刀长 517 mm")
	_dim_h(tip_x, guard_x, 524, "刀身 317 mm")
	_dim_h(guard_x, end_x, 524, "柄部 200 mm")
	_dim_h(cb_x, grb_x, 562, "握柄 120 mm")
	_dim_v(cy - (BASE_YHI - Y0) * k, cy - (BASE_YLO - Y0) * k, guard_x - 60, "刃高 74")

	_callout(Vector2(tip_x + 125, cy + (Y0 - BASE_YLO) * k + 34), Vector2(196, 302), "刃口亮条 7.5 mm", false)
	_callout(Vector2(tip_x + 334, cy + 2), Vector2(470, 312), "刀身中灰面", false)
	_callout(Vector2(guard_x + 22, cy - GUARD_H * 0.5 * k + 4),
		Vector2(guard_x + 156, 274), "护手 88 × 88 × 30", false)


func _view_side() -> void:
	var x0 := 96.0
	var cy := 726.0
	var k := 1.05
	_t(Vector2(70, 630), "B · 侧视图（看刀厚）", 21, INK, f_bold)
	_t(Vector2(70 + 236, 630), "刃口朝下 · 16 → 12 mm", 15, SUB)
	_draw_knife_side(Vector2(x0, cy), k)
	_t(Vector2(x0, cy + 96), "刃根 16 mm → 刀尖 12 mm，全刀只有这两段，不做渐变", 14, SUB)


func _view_section() -> void:
	var sx := 780.0
	var sy := 630.0
	_t(Vector2(sx, sy), "C · 刀身截面（刃根 · 放大 1.45×）", 21, INK, f_bold)
	var sk := 1.45
	var cx := sx + 210.0
	var yb := sy + 160.0
	var raw := [[-1.5, 0.0], [1.5, 0.0], [8.0, 20.5], [8.0, 72.1], [6.0, 74.1],
		[-6.0, 74.1], [-8.0, 72.1], [-8.0, 20.5]]
	var outer := PackedVector2Array()
	for p in raw:
		outer.append(Vector2(cx + float(p[0]) * sk * 1.8, yb - float(p[1]) * sk))
	_poly(outer, C_FACE)
	_poly(PackedVector2Array([
		Vector2(cx - 1.5 * sk * 1.8, yb), Vector2(cx + 1.5 * sk * 1.8, yb),
		Vector2(cx + 8.0 * sk * 1.8, yb - 20.5 * sk), Vector2(cx - 8.0 * sk * 1.8, yb - 20.5 * sk)]), C_BEVEL)
	_poly(PackedVector2Array([
		Vector2(cx + 1.5 * sk * 1.8, yb), Vector2(cx - 1.5 * sk * 1.8, yb),
		Vector2(cx - 1.5 * sk * 1.8, yb + 7.5 * sk), Vector2(cx + 1.5 * sk * 1.8, yb + 7.5 * sk)]), C_EDGE)
	for i in raw.size():
		var a := Vector2(cx + float(raw[i][0]) * sk * 1.8, yb - float(raw[i][1]) * sk)
		var b := Vector2(cx + float(raw[(i + 1) % raw.size()][0]) * sk * 1.8,
			yb - float(raw[(i + 1) % raw.size()][1]) * sk)
		draw_line(a, b, C_SPINE.darkened(0.35), 1.5)

	_arc_line(Vector2(cx, yb + 50), Vector2(cx, yb + 14), SUB)
	_t(Vector2(cx - 58, yb + 68), "刃口 3 mm", 14, SUB)
	_arc_line(Vector2(cx + 72, yb - 100), Vector2(cx + 14, yb - 96), SUB)
	_t(Vector2(cx + 78, yb - 96), "刀脊倒角", 14, SUB)
	_arc_line(Vector2(cx - 76, yb - 26), Vector2(cx - 14, yb - 26), SUB)
	_t(Vector2(cx - 160, yb - 22), "厚 16 mm", 14, SUB)
	_arc_line(Vector2(cx + 74, yb - 62), Vector2(cx + 14, yb - 62), SUB)
	_t(Vector2(cx + 80, yb - 58), "斜面 13 mm", 14, SUB)
	_tr(cx + 190, yb - 118, "刃高 74 mm", 14, SUB)


func _view_grip() -> void:
	var y := 890.0
	_t(Vector2(70, y), "D · 握持与姿态（待机 / 横砍 / 左→右扫）", 21, INK, f_bold)
	_t(Vector2(70 + 420, y), "手 + 前臂 = 同一根长方体（无手指、无腕关节）· 三张图的角度与 grip_viewer.html 同口径", 15, SUB)

	_draw_grip(Vector2(300.0, 1180.0), POSE_IDLE, 0.56, true)
	_t(Vector2(210, 1400), "待机 · 刀尖朝上，与竖直 %d°" % int(round(absf(ROLL_DEG))), 15, INK, f_bold)

	_draw_grip(Vector2(660.0, 1180.0), POSE_SLASH, 0.56, false, Vector2(SWEEP_FROM, SWEEP_TO))
	_t(Vector2(566, 1400), "横砍 · 右→左 %d° → %d°"
		% [int(SWEEP_FROM), int(SWEEP_TO)], 15, INK, f_bold)

	_draw_grip(Vector2(965.0, 1105.0), POSE_CHOP, 0.56, false, Vector2(CHOP_FROM, CHOP_TO))
	_t(Vector2(856, 1400), "从左往右扫 · 起手在左下", 15, INK, f_bold)

	_t(Vector2(210, 1430), "手 + 前臂 = 一根 260×78×74 mm 长方体，刀柄横穿其间、柄始终完整可见", 14, SUB)
	_t(Vector2(210, 1454), "姿态角 yaw / pitch / roll（与 grip_viewer.html 同口径）：待机 %d/%d/%d · 横砍 %d/%d/%d · 左→右扫 %d/%d/%d"
		% [int(POSE_IDLE.x), int(POSE_IDLE.y), int(POSE_IDLE.z),
		   int(POSE_SLASH.x), int(POSE_SLASH.y), int(POSE_SLASH.z),
		   int(POSE_CHOP.x), int(POSE_CHOP.y), int(POSE_CHOP.z)], 14, SUB)
	_t(Vector2(210, 1478), "横砍取动画 s≈0.40 帧（三维仰角 53°、刀尖已进屏幕左半）；第三幅是左→右扫：起手角用户定稿，"
		+ "收势扫到竖直（roll 0），动画里没有这一刀", 14, SUB)


func _palette_table() -> void:
	var x := 1300.0
	var y := 240.0
	_t(Vector2(x, y), "配色与材质规范", 21, INK, f_bold)
	_tr(W - 70, y, "线性值直接写进 MATERIALS；HEX 仅用于看图", 14, SUB)
	_hr(y + 14, x, W - 70, RULE, 1.4)

	var rows := [
		["刃口", "#E8EBEE", "0.812 / 0.836 / 0.859", "0.60", "0.32", C_EDGE, "刀身 7.5 mm 亮条"],
		["刀身大面", "#8A9099", "0.259 / 0.285 / 0.325", "0.15", "0.72", C_FACE, "两主平面"],
		["刃面斜面", "#6E747A", "0.157 / 0.177 / 0.197", "0.12", "0.78", C_BEVEL, "刃口与大面之间"],
		["石件", "#5E6462", "0.111 / 0.127 / 0.122", "0.00", "0.92", C_STONE, "护手 / 套环 / 柄尾"],
		["木柄", "#6E4A2E", "0.157 / 0.066 / 0.023", "0.00", "0.92", C_WOOD, "握柄，胡桃木"],
	]
	var c_name := x
	var c_hex := x + 186
	var c_lin := x + 296
	var c_met := x + 534
	var c_rou := x + 612
	var c_use := x + 698

	_t(Vector2(c_name, y + 46), "位置", 14, SUB, f_bold)
	_t(Vector2(c_hex, y + 46), "HEX", 14, SUB, f_bold)
	_t(Vector2(c_lin, y + 46), "线性 RGB", 14, SUB, f_bold)
	_t(Vector2(c_met, y + 46), "金属度", 14, SUB, f_bold)
	_t(Vector2(c_rou, y + 46), "粗糙度", 14, SUB, f_bold)
	_t(Vector2(c_use, y + 46), "用途", 14, SUB, f_bold)

	var ry := y + 92
	for r in rows:
		draw_rect(Rect2(c_name, ry - 28, 52, 42), r[5])
		draw_rect(Rect2(c_name, ry - 28, 52, 42), r[5].darkened(0.3), false, 1.2)
		_t(Vector2(c_name + 64, ry), String(r[0]), 18, INK, f_bold)
		_t(Vector2(c_hex, ry), String(r[1]), 16, INK)
		_t(Vector2(c_lin, ry), String(r[2]), 16, INK)
		_t(Vector2(c_met, ry), String(r[3]), 16, INK)
		_t(Vector2(c_rou, ry), String(r[4]), 16, INK)
		_t(Vector2(c_use, ry), String(r[6]), 15, SUB)
		ry += 62.0
	_hr(ry - 34, x, W - 70, RULE, 1)

	# 同材质内的面明暗由顶点色乘子生成，不额外增加 surface
	_t(Vector2(x, ry - 4), "面明暗 = 顶点色乘子（同一材质，不加 surface）", 15, INK, f_bold)
	_t(Vector2(x, ry + 22), "石件 ×1.18（上缘） / ×0.70（侧面） / ×0.46（下缘）", 14, SUB)
	_t(Vector2(x, ry + 44), "木柄 ×1.45（棱顶） / ×1.10（柄身） / ×0.48（凹槽）", 14, SUB)

	_t(Vector2(x, ry + 78), "关键比例（务必满足）", 15, INK, f_bold)
	_t(Vector2(x, ry + 104), "刃口 / 大面 ≈ 2.9 : 1      大面 / 石件 ≈ 2.2 : 1      石件 / 木柄 ≈ 1.9 : 1", 14, SUB)
	_t(Vector2(x, ry + 128), "木柄与石件明度接近，靠冷暖分家（石冷灰 / 木暖棕），不要靠提亮区分", 14, SUB)


func _size_table() -> void:
	var x := 1300.0
	var y := 872.0
	_t(Vector2(x, y), "尺寸规范（mm）", 21, INK, f_bold)
	_hr(y + 14, x, W - 70, RULE, 1.4)
	var rows := [
		["全刀长", "517", "刀尖 → 柄尾"],
		["刀身长", "317", "钝头 → 刃根"],
		["刃高", "74 / 18", "刃根 / 刀尖"],
		["刀身厚", "16 / 12", "刃根 / 刀尖"],
		["刃口平面", "7.5", "单侧宽 1.5"],
		["护手", "88 × 88 × 30", "高 = 刃高 + 14"],
		["套环", "60 × 62 × 20", "石"],
		["握柄", "56 × 58 × 120", "木，5 道凸棱"],
		["柄尾", "60 × 62 × 30", "石"],
		["手 + 前臂", "260 × 78 × 74", "同一长方体，小臂同截面"],
		["三角面", "370 / 12 / 418", "刀 / 手 / 合计（臂另 36）"],
	]
	var ry := y + 46
	for r in rows:
		_t(Vector2(x, ry), String(r[0]), 16, INK)
		_t(Vector2(x + 176, ry), String(r[1]), 16, INK, f_bold)
		_t(Vector2(x + 352, ry), String(r[2]), 14, SUB)
		ry += 29.0
	_hr(ry - 18, x, W - 70, RULE, 1)


func _grip_rules() -> void:
	var x := 1300.0
	var y := 1244.0
	_t(Vector2(x, y), "握持与动作硬指标", 21, INK, f_bold)
	_hr(y + 14, x, 1740, RULE, 1.4)
	var rows := [
		["待机刀身", "与竖直 15–25°（实测 %.1f°）" % absf(ROLL_DEG)],
		["横砍 / 前刺仰角", "≥ 50° / ≥ 35°（实测 52.33° / 37.15°）"],
		["刃口朝向", "领跑刀尖运动方向（实测 237 : 0）"],
		["刀面朝向", "|dot| ≥ 0.30（实测 0.61–0.68）"],
		["待机占屏高", "45–55%（实测 52.4%）"],
		["命中时刻", "81 / 81 / 88 ms（不随外观改动）"],
	]
	var ry := y + 42
	for r in rows:
		draw_circle(Vector2(x + 5, ry - 5), 3.2, GOOD)
		_t(Vector2(x + 18, ry), String(r[0]), 15, INK, f_bold)
		_t(Vector2(x + 196, ry), String(r[1]), 15, SUB)
		ry += 24.0


func _forbidden() -> void:
	var x := 1300.0
	var y := 1452.0
	_t(Vector2(x, y), "禁止 —— v4 已踩过的坑", 19, BAD, f_bold)
	_hr(y + 12, x, W - 70, BAD.lightened(0.5), 1.4)
	_t(Vector2(x, y + 34), "✕ 刀身纯白 #E8E6E1（屏上亮度 206，抢准星）", 14, INK)
	_t(Vector2(x, y + 56), "✕ metallic 全 0 / roughness 全 0.92（金属感消失）", 14, INK)
	_t(Vector2(x + 600, y + 34), "✕ 护手、套环单色（硬边低模失去立体感）", 14, INK)
	_t(Vector2(x + 600, y + 56), "✕ 木柄与手臂同色（柄 / 臂 都是棕，糊成一根）", 14, INK)
	_t(Vector2(x, y + 78), "✕ 贴图逐像素噪点 ±0.03（小部件变麻点）      ✕ 刃口与刀身同色（亮度比 1.15，肉眼看不见）", 14, INK)


func _footer() -> void:
	_hr(H - 40, 70, W - 70, RULE, 1)
	_t(Vector2(70, H - 14), "EGG WARS · 小刀 v5 设计稿 · tools/knife_design_sheet.gd 生成", 13, SUB)
	_tr(W - 70, H - 14, "小刀配色：钢 #8A9099 / 石 #5E6462 / 木柄 #6E4A2E（石与地牢墙地面同调）", 13, SUB)
