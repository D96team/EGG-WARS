extends Control
## 细长进度条：DAY 计时条 / 本关蛋配额条共用。轨道 + 填充 + 刻度 + 1px 描边。
## 纯显示层；只负责画，不读游戏状态。静态类型 GDScript；中文注释。

## 填充比例 0..1
var ratio: float = 1.0:
	set(v):
		var c: float = clampf(v, 0.0, 1.0)
		if not is_equal_approx(ratio, c):
			ratio = c
			queue_redraw()
var fill_col: Color = Color("#FFCC5C"):
	set(v):
		if fill_col != v:
			fill_col = v
			queue_redraw()
var track_col: Color = Color(0.043, 0.055, 0.075, 0.85)
var frame_col: Color = Color(0.0, 0.0, 0.0, 0.0)
## 刻度位置（0..1），画在填充之上；空数组 = 不画
var ticks := PackedFloat32Array()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w: float = roundf(size.x)
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	draw_rect(Rect2(0.0, 0.0, w, h), track_col)
	var fw: float = roundf((w - 2.0) * ratio)
	if fw > 0.0:
		draw_rect(Rect2(1.0, 1.0, fw, maxf(1.0, h - 2.0)), fill_col)
	for t in ticks:
		var tx: float = roundf(w * float(t))
		draw_rect(Rect2(tx, 0.0, 1.0, h), Color(0.043, 0.055, 0.075, 0.90))
	if frame_col.a > 0.0:
		draw_rect(Rect2(0.0, 0.0, w, h), frame_col, false, 1.0)
