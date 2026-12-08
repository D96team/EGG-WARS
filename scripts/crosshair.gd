extends Control
## 动态准星（三角洲行动式的「十字镂空」）
##
## 形态：中心一个小点 + 四条短线。四条线到中心的距离（gap）随**散布**实时变化：
##   站立静止 → 收到几乎贴在一起，看起来就是一个点（准）
##   走路     → 拉开一点
##   冲刺     → 明显散开
##   空中     → 散到最大（三角洲的说法是「基本随缘」）
##   连射     → 每发累积一点，停火后自动回缩
##
## 全部用 draw_colored_polygon 画：Compatibility 渲染器下 draw_line 画细线会退化。

var show_dot := true
var spread := 0.004                 # 当前散布（弧度），由 player.gd 每帧写入
var tint := Color(1, 1, 1, 0.92)    # 横线和线
var dot_color := Color(1, 1, 1, 0.95)
var bar_len := 7.6                  # 每条线的长度（短，少挡视野）
var bar_w := 1.2                    # 内端线宽
var bar_w_out := 1.0                # 外端宽度。别低于 1 px —— 720p 下细过 1 px
                                    # 的多边形覆盖不到像素中心，线尾直接消失
var dot_core := 1.0                 # 中心实心核心的半边长（→ 2×2 px）
var dot_glow := 2.4                 # 核心外的柔光半径（很淡，只负责「圆润」）
const GAP_BASE := 6.0               # 线的起点离中心（留出中心点的空间即可）
const GAP_PER_RAD := 500.0          # 散布 → 像素的换算（0.06 rad ≈ 30 px）

var _last := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


## 由 main.gd 每帧调用。变化很小就跳过重绘，省一次 draw。
func set_spread(v: float) -> void:
	if absf(v - _last) < 0.00004:
		return
	_last = v
	spread = v
	queue_redraw()


func reset_spread() -> void:
	_last = -1.0
	queue_redraw()


func _center() -> Vector2:
	var s := size
	if s.x < 1.0 or s.y < 1.0:
		s = get_viewport_rect().size
	return s * 0.5


func _draw() -> void:
	var c := _center()
	var gap: float = GAP_BASE + spread * GAP_PER_RAD
	# 四条短线：右 / 下 / 左 / 上。每条都是「内端略粗、外端收成针尖」的楔形，
	# 比等宽矩形看着利落得多；外面再垫一层极淡的光晕把它托出来。
	for i in 4:
		var ang: float = PI * 0.5 * float(i)
		var d := Vector2(cos(ang), sin(ang))
		var tang := Vector2(-d.y, d.x)
		var p0 := c + d * gap
		var p1 := c + d * (gap + bar_len)
		# 光晕
		var gi := tang * (bar_w * 0.5 + 0.7)
		var go := tang * (bar_w_out * 0.5 + 0.7)
		draw_colored_polygon(PackedVector2Array([
			p0 + gi, p1 + go, p1 - go, p0 - gi,
		]), Color(tint.r, tint.g, tint.b, tint.a * 0.15))
		# 主线（楔形）
		var wi := tang * (bar_w * 0.5)
		var wo := tang * (bar_w_out * 0.5)
		draw_colored_polygon(PackedVector2Array([
			p0 + wi, p1 + wo, p1 - wo, p0 - wi,
		]), tint)
	# 中心小点：直径 2 px。这么小画不出真圆（抗锯齿会糊成一团灰），
	# 所以用三层叠出「一个亮着的小点」的质感：
	#   外层：极淡的柔光 —— 暗背景里显得圆润、像微微发光
	#   中层：半透明暗底 —— 亮背景（白墙、白鸡）上把白点「托」出来，不然会糊进去
	#   核心：2×2 纯白
	if not show_dot:
		return
	draw_circle(c, dot_glow, Color(dot_color.r, dot_color.g, dot_color.b, 0.22), true, -1.0, true)
	draw_rect(Rect2(c - Vector2(2.0, 2.0), Vector2(4.0, 4.0)), Color(0.0, 0.0, 0.0, 0.45))
	draw_rect(Rect2(c - Vector2(dot_core, dot_core), Vector2(dot_core * 2.0, dot_core * 2.0)), dot_color)
