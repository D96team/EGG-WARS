extends Control
## 墨底细条：孵化条 / 打空提示 / 连击底板共用。
## 底 ink + 1px 描边 + 左侧色条；可选 N Hz 闪烁（降动效时冻结成静态，像素可复现）。

var fill_col: Color = Color("#0B0E13")
var fill_a: float = 0.80
var frame_col: Color = Color(0.0, 0.0, 0.0, 0.0)
var left_bar_col: Color = Color(0.0, 0.0, 0.0, 0.0)
var left_bar_w: float = 3.0
## >0 时按频率闪烁（打空提示 4Hz）；0 = 不闪
var flash_hz: float = 0.0
var flash_col: Color = Color("#CF3B2F")
## 采景/降动效：闪烁冻结
var static_motion: bool = false

var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


func _process(delta: float) -> void:
	if flash_hz <= 0.0 or static_motion or not is_visible_in_tree():
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	var w: float = roundf(size.x)
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	draw_rect(Rect2(0.0, 0.0, w, h), Color(fill_col, fill_a))
	if flash_hz > 0.0 and not static_motion:
		var k: float = 0.5 + 0.5 * sin(_t * TAU * flash_hz)
		draw_rect(Rect2(0.0, 0.0, w, h), Color(flash_col, 0.20 * k))
	if left_bar_col.a > 0.0:
		draw_rect(Rect2(0.0, 0.0, left_bar_w, h), left_bar_col)
	if frame_col.a > 0.0:
		draw_rect(Rect2(0.0, 0.0, w, h), frame_col, false, 1.0)
