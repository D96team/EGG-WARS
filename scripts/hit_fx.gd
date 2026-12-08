extends Control
## 击中反馈（屏幕空间，挂在 HUD 之上）
##
## 命中标记：准星四周四个红色空心三角形，从中心向外扩散、变细变淡直到消失
##   —— 枪打中鸡、刀砍中鸡都触发；击杀时更大更红
##
## 挥刀刀痕已迁到 weapon_view.gd 的 3D 弧形闪光（角色前方、沿挥刀方向扫出）。
## slash() 接口与计数保留，供自动测试与预览入口使用，但本层不再画屏幕 2D 弧，
## 避免与 3D 刀光叠加成两道方向相反的弧。
##
## 用 _draw() 画命中标记，不用图片资源。只有正在显示时才 queue_redraw()，
## 平时 _process 里计时器为 0，一进函数就 return，零开销。

## 时长（秒）。三种计时法都试过，最后用 delta 累加 + 上限钳制：
##   - 绝对时间戳（Time.get_ticks_msec）：录屏（--write-movie）时渲染很慢，
##     真实时间 2 帧就过了 0.5 秒，刀痕瞬间消失，截图里一个像素都测不到。
##   - 按帧数数：120fps 显示器上快到看不见。
##   - delta 累加 + clamp：正常帧率精确还原，掉帧时变慢而不是瞬移。
const MARK_SEC := 0.36
const SLASH_SEC := 0.52
const DELTA_CAP := 0.05        # 单帧最大步进（相当于 20fps）

var static_motion := false
var reduced_motion := false
var marker_t := 0.0             # 命中标记剩余量（1 → 0）
var marker_kill := false        # 这一下是不是击杀
var marker_head := false        # 这一下是不是爆头（优先级最高，颜色最红）
var slash_t := 0.0              # 刀痕剩余量（1 → 0）

## 测试用的触发器计数（自动测试断言「有没有真的画」靠它）
var marker_calls := 0
var slash_calls := 0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 命中标记（三角洲行动 / COD 式的四条斜线 X 形）
##   普通命中 → 白色细线
##   击杀     → 橙红，线更粗更长
##   爆头     → 亮红，最粗最长（优先级高于击杀）
func marker(kill: bool = false, head: bool = false) -> void:
	marker_t = 1.0
	marker_kill = kill
	marker_head = head
	marker_calls += 1
	queue_redraw()


## 白色弧形刀痕
func slash() -> void:
	slash_t = 1.0
	slash_calls += 1
	queue_redraw()


func is_busy() -> bool:
	return marker_t > 0.0 or slash_t > 0.0


func reset() -> void:
	marker_t = 0.0
	slash_t = 0.0
	queue_redraw()


func _process(delta: float) -> void:
	if marker_t <= 0.0 and slash_t <= 0.0:
		return
	var d: float = clampf(delta, 0.0005, DELTA_CAP)
	marker_t = maxf(0.0, marker_t - d / MARK_SEC)
	slash_t = maxf(0.0, slash_t - d / SLASH_SEC)
	if size.x < 1.0:
		size = get_viewport_rect().size
	queue_redraw()


func _center() -> Vector2:
	var s := size
	if s.x < 1.0 or s.y < 1.0:
		s = get_viewport_rect().size       # 第一帧 size 可能还是 0
	return s * 0.5


func _draw() -> void:
	var c := _center()
	if marker_t > 0.0:
		_draw_marker(c)
	# 刀痕不再在本层绘制：挥刀刀光已改为 weapon_view 的 3D 弧形闪光。
	# slash_t 仍由 slash() 维护，供自动测试计数与时序断言使用。


# ---------------------------------------------------------------- 命中标记
## 准星四角各一段**斜线**，呈 X 形 —— 这是《三角洲行动》《使命召唤》《战地》
## 共用的命中反馈形态（Battlefield Wiki 原话：hitmarkers are represented by
## four separate diagonal lines on the crosshairs）。
##
## 配色也是这几个游戏的老规矩：body=白、headshot=红、kill=橙红/深色。
##   普通命中 → 白，细
##   击杀     → 橙红，粗一点长一点
##   爆头     → 亮红，最粗最长（优先级最高）
##
## 动态：起手贴着准星、向外扩散并收细，像一圈荡开的冲击波。
func _draw_marker(c: Vector2) -> void:
	var prog: float = 1.0 - marker_t
	var a: float = 1.0 if static_motion else minf(1.0, marker_t * 3.0) * pow(marker_t, 1.05)
	if a <= 0.01:
		return
	var col := Color("#F7F3E8", a)                       # 命中：蛋壳白
	var thick := 1.1
	var reach := 7.5
	if marker_kill:
		col = Color("#CF3B2F", a)                        # 击杀：梳红
		thick = 1.3
		reach = 9.0
	if marker_head:
		col = Color("#DC4A33", a)                        # 爆头：梳红提亮
		thick = 1.5
		reach = 10.5
	var ease: float = 0.0 if reduced_motion else 1.0 - pow(1.0 - prog, 2.0)       # 前段扩得快
	# 起点贴着准星内侧（准星线在上下左右，这四条在四个斜角，正好嵌进空隙里不会叠）
	var inner: float = 8.0 + ease * 13.0
	var outer: float = inner + reach
	var w: float = maxf(1.0, thick - ease * 0.45)      # 始终是「一根细线」。下限 1.0：
	                                                   # 再细就覆盖不到像素中心，整条线会消失（踩过）

	
	# 先画一层更宽的深色描边，再压彩色 —— 亮背景（白墙、鸡身）上也看得清，
	# 三角洲/COD 的 hitmarker 都有这层描边。
	var outline := Color(0.02, 0.0, 0.0, a * 0.5)
	for i in 4:
		var ang1: float = PI * 0.25 + PI * 0.5 * float(i)
		var d1 := Vector2(cos(ang1), sin(ang1))
		var tg1 := Vector2(-d1.y, d1.x)
		var a0 := c + d1 * (inner - 0.9)
		var a1 := c + d1 * (outer + 0.9)
		draw_colored_polygon(PackedVector2Array([
			a0 + tg1 * ((w + 0.5) * 0.5), a1 + tg1 * ((w + 0.5) * 0.55),
			a1 - tg1 * ((w + 0.5) * 0.55), a0 - tg1 * ((w + 0.5) * 0.5),
		]), outline)
	# 用楔形多边形而不是 draw_line：Compatibility 渲染器下 draw_line/draw_arc
	# 画又短又粗的线时会退化成看不见的点（刀光那一版已经踩过一次）。
	# 内端略粗、外端收成针尖 —— 一根细线的「质感」全靠这个收尖。
	for i in 4:
		var ang: float = PI * 0.25 + PI * 0.5 * float(i)   # 45° 135° 225° 315°
		var d := Vector2(cos(ang), sin(ang))
		var tang := Vector2(-d.y, d.x)
		var p0 := c + d * inner
		var p1 := c + d * outer
		draw_colored_polygon(PackedVector2Array([
			p0 + tang * (w * 0.5), p1 + tang * (w * 0.55),
			p1 - tang * (w * 0.55), p0 - tang * (w * 0.5),
		]), col)

	if marker_kill:
		# 击杀角标：外圈四个 2×2 铜方块，和「+分」的铜金呼应
		for i in 4:
			var ang_k: float = PI * 0.25 + PI * 0.5 * float(i)
			var dk := Vector2(cos(ang_k), sin(ang_k))
			draw_rect(Rect2(c + dk * (outer + 3.0) - Vector2.ONE, Vector2(2.0, 2.0)),
				Color("#FFCC5C", a))


# ---------------------------------------------------------------- 刀痕
## 一条弯月形的弧：内弧 + 外弧围成闭合多边形填充，中间粗两端细，
## 扫过进度在前 1/5 时间里走完，剩下的时间淡出。
##
## 为什么不用 draw_arc：每段弧只有几度、宽度十几像素时它会退化成看不见的点
## （实测整条刀痕在截图里一个像素都没增加）。填充多边形不存在这个问题。
func _draw_slash(c: Vector2) -> void:
	var prog: float = 1.0 - slash_t
	var sweep: float = clampf(prog * 5.0, 0.0, 1.0)
	if sweep <= 0.0:
		return
	var a: float = pow(slash_t, 1.45)
	var s := size
	if s.x < 1.0 or s.y < 1.0:
		s = get_viewport_rect().size
	var r: float = minf(s.x, s.y) * 0.30
	var start: float = deg_to_rad(-158.0)
	var total: float = deg_to_rad(128.0) * sweep

	_crescent(c, r, start, total, 52.0, a * 0.13)             # 外层辉光
	_crescent(c, r, start, total, 15.0, a)                    # 主刃
	_crescent(c, r - 7.0, start, total, 4.5, a * 0.55)        # 刃口细亮线


## 画一段弯月：半径 r 上的一圈，宽度按 sin 曲线变化
func _crescent(c: Vector2, r: float, start: float, total: float,
		max_w: float, a: float, n: int = 28) -> void:
	if a <= 0.012 or total <= 0.0:
		return
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for i in n + 1:
		var f := float(i) / float(n)
		var ang: float = start + total * f
		var w: float = 1.5 + max_w * sin(f * PI)
		var d := Vector2(cos(ang), sin(ang))
		outer.append(c + d * (r + w * 0.5))
		inner.append(c + d * (r - w * 0.5))
	inner.reverse()
	var poly := outer
	poly.append_array(inner)
	draw_colored_polygon(poly, Color(1.0, 0.98, 0.92, a))
