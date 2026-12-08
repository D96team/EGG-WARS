extends Control
## 通用 HUD 装饰件：半透明卡片 / 单体体素图标 / 仅四角括号。
## 纯显示层、MOUSE_FILTER_IGNORE、不进容器；加多少都不改变既有 Label 的坐标与锚点。
## 静态类型 GDScript；中文注释。
## 用 preload 而非全局类名引用绘制库：不依赖编辑器类缓存刷新，即时可编译。

const VoxelDecoLib := preload("res://scripts/ui/voxel_deco.gd")

@export var accent: Color = VoxelDecoLib.COPPER:
	set(v):
		if accent != v:
			accent = v
			queue_redraw()
@export var show_rivets: bool = false
## Boss 卡左侧铜金强调条（6,8 → 4×h-16）；结果卡等默认不开
@export var accent_bar: bool = false
@export var draw_frame: bool = true
@export var corners_only: bool = false
@export var icon_kind: StringName = &"":
	set(v):
		if icon_kind != v:
			icon_kind = v
			queue_redraw()
@export var icon_at: Vector2 = Vector2(12.0, 12.0)
@export var icon_scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 外部改 offset/size 后必须重画，否则卡片还停在旧尺寸
	resized.connect(queue_redraw)


func _draw() -> void:
	if draw_frame:
		if corners_only:
			VoxelDecoLib.panel(self, Rect2(Vector2(1, 1), size - Vector2(2, 2)), accent, true)
		else:
			_draw_panel()
	if icon_kind != &"":
		VoxelDecoLib.icon(self, icon_kind, icon_at, accent, icon_scale)


func _octagon(inset: float, cut: float) -> PackedVector2Array:
	var a := Vector2.ONE * inset
	var b := size - a
	return PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y),
		Vector2(b.x, a.y + cut), Vector2(b.x, b.y - cut), Vector2(b.x - cut, b.y),
		Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), Vector2(a.x, a.y + cut)])


## Sutherland–Hodgman：把凸多边形裁到 ya <= y <= yb 的水平条带，两次半平面裁剪串联。
## 返回的点列可能退化（<3 点 / 面积为 0），调用方必须过滤后再 draw_colored_polygon。
static func clip_band(pts: PackedVector2Array, ya: float, yb: float) -> PackedVector2Array:
	var a: PackedVector2Array = _clip_half(pts, ya, true)
	if a.size() < 3:
		return PackedVector2Array()
	return _clip_half(a, yb, false)


## 单条水平裁剪线。keep_above=true 保留 y >= y，否则保留 y <= y。
## 边 a→b 只在 ia != ib 时跨过裁剪线，此时 a.y != b.y，除法不会除零。
static func _clip_half(pts: PackedVector2Array, y: float, keep_above: bool) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n: int = pts.size()
	for i in n:
		var a: Vector2 = pts[i]
		var b: Vector2 = pts[(i + 1) % n]
		var ia: bool = (a.y >= y) if keep_above else (a.y <= y)
		var ib: bool = (b.y >= y) if keep_above else (b.y <= y)
		if ia:
			out.append(a)
		if ia != ib:
			var t: float = (y - a.y) / (b.y - a.y)
			out.append(Vector2(a.x + (b.x - a.x) * t, y))
	return out


## 鞋带公式求面积。Godot 对零面积多边形会报三角化错误并刷屏，
## 而 SVG 画不出来时是静默的 —— 所以这里补一道面积守卫。
static func _poly_area(p: PackedVector2Array) -> float:
	var s: float = 0.0
	var n: int = p.size()
	for i in n:
		var a: Vector2 = p[i]
		var b: Vector2 = p[(i + 1) % n]
		s += a.x * b.y - b.x * a.y
	return s * 0.5


func _cut_rect(inset: float, cut: float) -> PackedVector2Array:
	var p: PackedVector2Array = _octagon(inset, cut)
	p.append(p[0])      # 闭合点：draw_polyline 需要首尾相接
	return p


func _draw_panel() -> void:
	if size.x < 16.0 or size.y < 16.0:
		return
	var cut: float = minf(6.0, size.y * 0.09)
	var oct: PackedVector2Array = _octagon(1.0, cut)
	# 色带 = 八边形 ∩ 水平条带。原来用内缩矩形 Rect2(2+cut, y, size.x-4-cut*2, h)，
	# 左右各比 inset 1 的描边缩进 1+cut（5~7px），漏出场景 → 黑色缺口。
	# 多边形填充正好落在 2px 描边的中线上，两侧不再漏。
	var top: float = 2.0
	var bot: float = size.y - 2.0
	var ca := Color("#13171F")
	var cb := Color("#090B10")
	for i in 6:
		var ya: float = roundf(top + (bot - top) * float(i) / 6.0)
		var yb: float = roundf(top + (bot - top) * float(i + 1) / 6.0)
		var band: PackedVector2Array = clip_band(oct, ya, yb)
		if band.size() < 3 or absf(_poly_area(band)) < 0.5:
			continue
		var c: Color = ca.lerp(cb, float(i) / 5.0)
		c.a = 0.96
		draw_colored_polygon(band, c)
	# 装饰线只剩两层：2px 外描边 + 顶部一线高光
	draw_polyline(_cut_rect(1.0, cut), Color(accent, 0.65), 2.0, true)
	draw_rect(Rect2(8.0, 3.0, size.x - 16.0, 1.0), Color("#F2E0B3", 0.26))
	if show_rivets:
		# 铆钉放在 x+4 / x+w-10：避开 Boss 条左侧强调条（x+6..x+10）与条底右缘（x+590）
		for rx in [4.0, size.x - 10.0]:
			for ry in [9.0, size.y - 11.0]:
				draw_rect(Rect2(rx, ry, 2.0, 2.0), Color(accent, 0.45))
	if accent_bar:
		draw_rect(Rect2(6.0, 8.0, 4.0, size.y - 16.0), Color(accent, 0.90))
