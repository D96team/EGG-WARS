extends Control
## 低血暗角：血量 ≤35% 时四周向内压 6 圈梳红 + 四角括号。
## 动效开时 1.43 秒呼吸；降动效（static_motion）时静态，保证像素可复现。

var ratio: float = 1.0:
	set(v):
		var c: float = clampf(v, 0.0, 1.0)
		if not is_equal_approx(ratio, c):
			ratio = c
			visible = c <= 0.35
			queue_redraw()
var static_motion: bool = false:
	set(v):
		if static_motion != v:
			static_motion = v
			queue_redraw()

const COMB := Color("#CF3B2F")
## [内缩, 厚度, 透明度]，由外向内共 54px，硬阶梯无渐变
const RINGS := [[0.0, 14.0, 0.34], [14.0, 12.0, 0.26], [26.0, 10.0, 0.19],
	[36.0, 8.0, 0.13], [44.0, 6.0, 0.08], [50.0, 4.0, 0.04]]

var _t: float = 0.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func _process(delta: float) -> void:
	if static_motion or not visible:
		return
	_t += delta
	queue_redraw()


func _draw() -> void:
	var w: float = size.x
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	var s: float = clampf((0.35 - ratio) / 0.20, 0.0, 1.0)
	var k: float = (0.60 + 0.40 * s) * 0.78
	if not static_motion:
		k *= 1.0 + 0.22 * sin(_t * TAU / 1.43)
	for e in RINGS:
		var o: float = float(e[0])
		var th: float = float(e[1])
		var c: Color = Color(COMB, float(e[2]) * k)
		draw_rect(Rect2(0.0, o, w, th), c)
		draw_rect(Rect2(0.0, h - o - th, w, th), c)
		draw_rect(Rect2(o, 0.0, th, h), c)
		draw_rect(Rect2(w - o - th, 0.0, th, h), c)
	var arm: float = 44.0
	var th2: float = 4.0
	var o2: float = 8.0
	var bc: Color = Color(COMB, 0.85)
	for sx in [0.0, 1.0]:
		for sy in [0.0, 1.0]:
			var hx: float = o2 if sx < 0.5 else w - o2 - arm
			var vy: float = o2 if sy < 0.5 else h - o2 - arm
			var hy: float = o2 if sy < 0.5 else h - o2 - th2
			var vx: float = o2 if sx < 0.5 else w - o2 - th2
			draw_rect(Rect2(hx, hy, arm, th2), bc)
			draw_rect(Rect2(vx, vy, th2, arm), bc)
