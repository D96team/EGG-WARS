extends Control
## 分段血条：外部写法完全不变——照旧 `size.x = 264.0 * ratio`、`color = 绿/红`。
## 内部 _draw 画纵向渐变 + 8 段暗缝 + 两端铜金卡扣；低血时按时间闪烁。
## 只负责显示，不改任何玩法数值。静态类型 GDScript；中文注释。

const FULL_W := 264.0
const SEGMENTS := 8

## 满血宽度。外部照旧只写 size.x；默认 264（玩家血条），
## Boss 血条传 596 —— 分段暗缝按满血刻度切，掉血只截右侧，段位不漂。
var full_w: float = FULL_W:
	set(v):
		if full_w != v:
			full_w = v
			queue_redraw()

## 同名属性 + setter：外部每帧赋值也不会白刷，值变了才重画
var color: Color = Color(0.35, 0.85, 0.35):
	set(v):
		if color != v:
			color = v
			queue_redraw()

## 采景/录屏时可置 false，保证低血帧像素可复现
var flicker_enabled: bool = true

var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_on_resized)


func _on_resized() -> void:
	queue_redraw()


func _process(delta: float) -> void:
	var ratio: float = clampf(size.x / full_w, 0.0, 1.0)
	if flicker_enabled and ratio <= 0.35:
		_t += delta
		queue_redraw()
	elif not is_zero_approx(_t):
		_t = 0.0
		queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	var ratio: float = clampf(w / full_w, 0.0, 1.0)
	var flash: float = 0.0
	if flicker_enabled and ratio <= 0.35:
		flash = 0.5 + 0.5 * sin(_t * 9.0)
	var c: Color = color.lightened(0.16 * flash)

	# 纵向渐变：8 条横带，比纯色矩形有厚度，不用贴图/着色器
	var bands: int = 8
	var bh: float = h / float(bands)
	for i in bands:
		var t: float = float(i) / float(bands - 1)
		var band_col: Color = c.darkened(0.32).lerp(c.lightened(0.24), t)
		draw_rect(Rect2(0.0, float(i) * bh, w, ceilf(bh) + 1.0), band_col)

	# 分段暗缝按满血刻度切，掉血只截右侧，段位不漂
	var seg_w: float = full_w / float(SEGMENTS)
	for i in range(1, SEGMENTS):
		var x: float = float(i) * seg_w
		if x >= w:
			break
		draw_rect(Rect2(x - 1.5, 0.0, 3.0, h), Color(0.0, 0.0, 0.0, 0.60))

	# 两端铜金卡扣 + 顶部细高光
	draw_rect(Rect2(0.0, 0.0, 2.0, h), Color(1.0, 0.80, 0.36, 0.90))
	draw_rect(Rect2(w - 2.0, 0.0, 2.0, h), Color(1.0, 0.80, 0.36, 0.90))
	draw_rect(Rect2(2.0, 0.0, maxf(0.0, w - 4.0), 1.0), Color(1.0, 1.0, 1.0, 0.18))
