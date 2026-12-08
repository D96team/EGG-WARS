extends Control
## 单个键帽：石板面 + 顶部一线高光 + 3px 墨底边 + 1px 描边 + 居中字母。
## 只负责画；尺寸由外部给（键帽提示条 / 打空提示条共用）。
const UIFontsLib := preload("res://scripts/ui/ui_fonts.gd")

var label_text: String = "":
	set(v):
		if label_text != v:
			label_text = v
			queue_redraw()
var face_col: Color = Color("#2C3540")
var frame_col: Color = Color("#FFCC5C", 0.70)
var ink_col: Color = Color("#0B0E13", 0.90)
var label_col: Color = Color("#E8ECF4")
var label_size: int = 11


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _draw() -> void:
	var w: float = roundf(size.x)
	var h: float = size.y
	if w <= 0.0 or h <= 3.0:
		return
	var face_h: float = h - 3.0
	draw_rect(Rect2(0.0, 0.0, w, face_h), face_col)
	draw_rect(Rect2(1.0, 1.0, maxf(0.0, w - 2.0), 1.0), Color(1, 1, 1, 0.22))
	draw_rect(Rect2(0.0, face_h, w, 3.0), ink_col)
	if frame_col.a > 0.0:
		draw_rect(Rect2(0.0, 0.0, w, h), frame_col, false, 1.0)
	if label_text != "":
		draw_string(UIFontsLib.get_font(700), Vector2(0.0, face_h - 5.0), label_text,
			HORIZONTAL_ALIGNMENT_CENTER, w, label_size, label_col)
