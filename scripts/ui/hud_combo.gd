extends Control
## 连击计数：×N + 3 秒衰减条。纯显示；count / remaining 由 main 每帧喂进来。
const UIFontsLib := preload("res://scripts/ui/ui_fonts.gd")
const COPPER := Color("#FFCC5C")

var count: int = 0:
	set(v):
		var c: int = maxi(0, v)
		if count != c:
			count = c
			visible = c >= 2
			queue_redraw()
## 衰减条剩余时间（秒）
var remaining: float = 0.0:
	set(v):
		var c: float = maxf(0.0, v)
		if absf(remaining - c) > 0.01:
			remaining = c
			queue_redraw()
## 衰减窗口（秒）
var window: float = 3.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false
	resized.connect(queue_redraw)


func _draw() -> void:
	if count < 2:
		return
	var w: float = roundf(size.x)
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	draw_rect(Rect2(0.0, 0.0, w, h), Color("#0B0E13", 0.80))
	draw_rect(Rect2(0.0, 0.0, 3.0, h), Color(COPPER, 0.90))
	draw_rect(Rect2(0.0, 0.0, w, h), Color(COPPER, 0.35), false, 1.0)
	draw_string(UIFontsLib.get_font(500), Vector2(14.0, 23.0), "连击",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#E8ECF4", 0.85))
	# 连击越高字号越大：34 / 40 / 46 三档，不做缩放补间
	var fs: int = 34 if count < 5 else (40 if count < 10 else 46)
	draw_string(UIFontsLib.get_font(900), Vector2(62.0, 42.0), "×%d" % count,
		HORIZONTAL_ALIGNMENT_LEFT, -1, fs, COPPER)
	draw_rect(Rect2(14.0, h - 8.0, w - 28.0, 4.0), Color("#0B0E13", 0.85))
	var k: float = clampf(remaining / maxf(0.001, window), 0.0, 1.0)
	draw_rect(Rect2(14.0, h - 8.0, roundf((w - 28.0) * k), 4.0), Color(COPPER, 0.95))
