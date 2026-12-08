extends Control
## 弹匣格点：一格一发，n 发就 n 格；换弹时格子按进度依次点亮。
## mode 0=实弹 1=换弹 2=近战（画一条细横线）。纯显示层；不读游戏状态。

var count: int = 0:
	set(v):
		var c: int = maxi(0, v)
		if count != c:
			count = c
			queue_redraw()
## 实弹模式下 = 已装填发数
var filled: int = 0:
	set(v):
		var c: int = maxi(0, v)
		if filled != c:
			filled = c
			queue_redraw()
## 换弹模式下 = 换弹进度 0..1
var progress: float = 0.0:
	set(v):
		var c: float = clampf(v, 0.0, 1.0)
		if not is_equal_approx(progress, c):
			progress = c
			queue_redraw()
var mode: int = 0:
	set(v):
		var c: int = clampi(v, 0, 2)
		if mode != c:
			mode = c
			queue_redraw()
var low: bool = false:
	set(v):
		if low != v:
			low = v
			queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var h: float = size.y
	if size.x <= 0.0 or h <= 0.0:
		return
	if mode == 2:
		draw_rect(Rect2(0.0, roundf(h * 0.5) - 1.0, roundf(size.x), 2.0), Color("#FFCC5C", 0.35))
		return
	var n: int = count
	if n <= 0:
		return
	# 格多就挤窄：4 发以内留宽缝，12 发以上贴紧，整行居中
	var gap: float = 4.0 if n <= 4 else (3.0 if n <= 12 else 2.0)
	var pw: float = clampf(floorf((size.x - float(n - 1) * gap) / float(n)), 3.0, 40.0)
	var total: float = float(n) * pw + float(n - 1) * gap
	var px: float = roundf((size.x - total) * 0.5)
	var lit: int = filled
	if mode == 1:
		lit = int(ceilf(progress * float(n)))
	var base_col: Color = Color("#CF3B2F") if low else Color("#E8ECF4")
	for i in n:
		var x: float = px + float(i) * (pw + gap)
		if i < lit:
			if mode == 1:
				draw_rect(Rect2(x, 0.0, pw, h), Color("#FFCC5C"))
				draw_rect(Rect2(x, 0.0, pw, 2.0), Color(0.969, 0.953, 0.910, 0.90))
			else:
				draw_rect(Rect2(x, 0.0, pw, h), base_col)
				draw_rect(Rect2(x, 0.0, pw, 2.0),
					Color("#CF3B2F").lightened(0.30) if low else Color("#F7F3E8"))
			draw_rect(Rect2(x, 0.0, pw, h), Color("#0B0E13", 0.70), false, 1.0)
		else:
			draw_rect(Rect2(x, 0.0, pw, h), Color("#0B0E13", 0.85))
			draw_rect(Rect2(x, 0.0, pw, h),
				Color("#CF3B2F", 0.90) if low else Color("#6E6A63", 0.55), false, 1.0)
