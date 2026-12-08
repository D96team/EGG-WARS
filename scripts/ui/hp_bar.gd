extends Control
## 分段血条：外部写法完全不变——照旧 `size.x = 满血宽 * ratio`、`color = 正常/低血`。
## 内部 _draw 画纵向渐变 + 分段暗缝 + 两端铜金卡扣 + 掉血延迟条；低血时按时间闪烁。
## 只负责显示，不改任何玩法数值。静态类型 GDScript；中文注释。

## 满血宽度。外部照旧只写 size.x；默认 310（玩家血条），
## Boss 血条传 580 —— 分段暗缝按满血刻度切，掉血只截右侧，段位不漂。
var full_w: float = 310.0:
	set(v):
		if full_w != v:
			full_w = v
			queue_redraw()

## 分段数：玩家 10、Boss 20。做成 var 是因为两种血条共用同一个脚本。
var segments: int = 10:
	set(v):
		if segments != v:
			segments = maxi(1, v)
			queue_redraw()

## 同名属性 + setter：外部每帧赋值也不会白刷，值变了才重画
var color: Color = Color(0.35, 0.85, 0.35):
	set(v):
		if color != v:
			color = v
			queue_redraw()

## 采景/录屏时可置 false，保证低血帧像素可复现
var flicker_enabled: bool = true

## 延迟条：掉血瞬间定格 GHOST_HOLD 秒，再用 GHOST_CATCH 秒 SINE 追平。
## 正文色 #E8ECF4 α0.30，画在色带之下，只在「已掉的血」那一段露出来。
const GHOST_HOLD := 0.45
const GHOST_CATCH := 0.35

## 当前显示的延迟条比例（0..1）
var ghost: float = 0.0
## 采景用：冻结延迟条，_process 不再改它
var ghost_lock: bool = false

var _t: float = 0.0
var _ghost_hold: float = 0.0
var _ghost_anim: bool = false
var _ghost_from: float = 0.0
var _ghost_t: float = 0.0
var _was_dropping: bool = false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_on_resized)


func _on_resized() -> void:
	queue_redraw()


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	var ratio: float = clampf(size.x / full_w, 0.0, 1.0)
	var need: bool = false

	# ---- 延迟条 ----
	if ghost_lock:
		pass
	elif not flicker_enabled:
		# 减弱动效（motion>0）：不做延迟动画，直接贴齐。
		# 这条分支同时保证「静态面板 5 秒像素不变」的验收断言成立。
		_ghost_hold = 0.0
		_ghost_anim = false
		_was_dropping = false
		if not is_equal_approx(ghost, ratio):
			ghost = ratio
			need = true
	else:
		var dropping: bool = ghost > ratio + 0.0005
		if dropping and not _was_dropping:
			_ghost_hold = GHOST_HOLD        # 新的一次掉血：先定格
		_was_dropping = dropping
		if dropping:
			if _ghost_hold > 0.0:
				_ghost_hold -= delta
			else:
				if not _ghost_anim:
					_ghost_anim = true
					_ghost_t = 0.0
					_ghost_from = ghost
				_ghost_t += delta
				var k: float = clampf(_ghost_t / GHOST_CATCH, 0.0, 1.0)
				ghost = lerpf(_ghost_from, ratio, 0.5 - 0.5 * cos(PI * k))
				if k >= 1.0 or ghost <= ratio:
					ghost = ratio
					_ghost_anim = false
				need = true
		else:
			# 回血 / 满血：延迟条直接贴齐，不留尾巴
			_ghost_anim = false
			if not is_equal_approx(ghost, ratio):
				ghost = ratio
				need = true

	# ---- 低血闪烁 ----
	if flicker_enabled and ratio <= 0.35:
		_t += delta
		need = true
	elif not is_zero_approx(_t):
		_t = 0.0
		need = true

	if need:
		queue_redraw()


func _draw() -> void:
	var w: float = roundf(size.x)     # 取整避免右缘落在半像素上
	var h: float = size.y
	if w <= 0.0 or h <= 0.0:
		return
	var ratio: float = clampf(w / full_w, 0.0, 1.0)
	var flash: float = 0.0
	if flicker_enabled and ratio <= 0.35:
		flash = 0.5 + 0.5 * sin(_t * 9.0)
	var c: Color = color.lightened(0.16 * flash)

	# 延迟条：画在最底下，色带会盖住它，只露出「刚掉的那一段」
	if ghost > 0.0:
		draw_rect(Rect2(0.0, 0.0, roundf(full_w * ghost), h), Color("#E8ECF4", 0.30))

	# 纵向渐变：8 条横带，整数边界、不重叠，比纯色矩形有厚度
	var bands: int = 8
	var bh: float = h / float(bands)
	for i in bands:
		var ya: float = roundf(float(i) * bh)
		var yb: float = roundf(float(i + 1) * bh)
		var band_col: Color = c.darkened(0.32).lerp(c.lightened(0.24), float(i) / float(bands - 1))
		draw_rect(Rect2(0.0, ya, w, yb - ya), band_col)

	# 分段暗缝按满血刻度切，掉血只截右侧，段位不漂
	var seg_w: float = full_w / float(segments)
	for i in range(1, segments):
		var sx: float = float(i) * seg_w
		if sx >= w:
			break
		draw_rect(Rect2(roundf(sx - 1.5), 0.0, 3.0, h), Color(0.0, 0.0, 0.0, 0.60))

	# 两端铜金卡扣 + 顶部细高光
	draw_rect(Rect2(0.0, 0.0, 2.0, h), Color("#FFCC5C", 0.90))
	draw_rect(Rect2(w - 2.0, 0.0, 2.0, h), Color("#FFCC5C", 0.90))
	draw_rect(Rect2(2.0, 0.0, maxf(0.0, w - 4.0), 1.0), Color(1.0, 1.0, 1.0, 0.18))
