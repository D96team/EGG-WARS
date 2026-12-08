extends Control
## 键帽提示条：把 "[F] 拾取步枪" 这类文案里的方括号片段画成键帽，其余照常排字。
## 全角 ［］ 与半角 [] 都认。紧凑档（compact）用于左上卡片里的手持物品那一行。
const UIFontsLib := preload("res://scripts/ui/ui_fonts.gd")

## 主文案；赋值即重排重画。语义同原来的 Label.text
var text: String = "":
	set(v):
		if text != v:
			text = v
			queue_redraw()
## 文字颜色（_show_tip 传入的事件色）；不影响墨底与键帽
var text_col: Color = Color("#E8ECF4"):
	set(v):
		if text_col != v:
			text_col = v
			queue_redraw()
## 紧凑档：键帽更小，塞进 190 宽卡片
var compact: bool = false:
	set(v):
		if compact != v:
			compact = v
			queue_redraw()
## 是否画条底（卡片内的手持行不要）
var chrome: bool = true

const GAP := 6.0
const GAP_COMPACT := 4.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(queue_redraw)


## 切成「键帽 / 普通文本」token 序列。未闭合的方括号当普通字符处理。
func _tokens() -> Array:
	var out: Array = []
	var buf: String = ""
	var i: int = 0
	var n: int = text.length()
	while i < n:
		var ch: String = text[i]
		if ch == "[" or ch == "［":
			if buf != "":
				out.append({"cap": false, "s": buf})
				buf = ""
			var j: int = i + 1
			var inner: String = ""
			while j < n and text[j] != "]" and text[j] != "］":
				inner += text[j]
				j += 1
			if j < n:
				out.append({"cap": true, "s": inner})
				i = j + 1
				continue
			buf += ch
			i += 1
			continue
		buf += ch
		i += 1
	if buf != "":
		out.append({"cap": false, "s": buf})
	return out


func _draw() -> void:
	if text == "":
		return
	var f: Font = UIFontsLib.get_font(500)
	var fs: int = 15 if compact else 20
	var cap_small: float = 26.0 if compact else 24.0
	var cap_big: float = 34.0
	var cap_h: float = 18.0 if compact else 24.0
	var gap: float = GAP_COMPACT if compact else GAP
	var toks: Array = _tokens()
	var widths: Array = []
	var total: float = 0.0
	for t in toks:
		var tw: float = 0.0
		if bool(t["cap"]):
			tw = cap_big if String(t["s"]).length() >= 2 else cap_small
		else:
			tw = f.get_string_size(String(t["s"]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		widths.append(tw)
		total += tw
	if toks.size() > 1:
		total += gap * float(toks.size() - 1)
	var x: float = roundf((size.x - total) * 0.5)
	var by: float = roundf((size.y - cap_h) * 0.5)
	var baseline: float = roundf(size.y * 0.5) + 7.0
	if chrome:
		draw_rect(Rect2(x - 14.0, 0.0, total + 28.0, size.y), Color("#0B0E13", 0.72))
		draw_rect(Rect2(x - 14.0, 0.0, total + 28.0, 1.0), Color("#FFCC5C", 0.30))
		draw_rect(Rect2(x - 14.0, size.y - 1.0, total + 28.0, 1.0), Color("#FFCC5C", 0.30))
		draw_rect(Rect2(x - 14.0, 0.0, 3.0, size.y), Color("#FFCC5C", 0.80))
		draw_rect(Rect2(x + total + 11.0, 0.0, 3.0, size.y), Color("#FFCC5C", 0.80))
	for i in toks.size():
		var t: Dictionary = toks[i]
		if bool(t["cap"]):
			var cw: float = float(widths[i])
			var face_h: float = cap_h - 3.0
			draw_rect(Rect2(x, by, cw, face_h), Color("#2C3540"))
			draw_rect(Rect2(x + 1.0, by + 1.0, maxf(0.0, cw - 2.0), 1.0), Color(1, 1, 1, 0.22))
			draw_rect(Rect2(x, by + face_h, cw, 3.0), Color("#0B0E13", 0.90))
			draw_rect(Rect2(x, by, cw, cap_h), Color("#FFCC5C", 0.70), false, 1.0)
			var lsz: int = 10 if compact else 11
			draw_string(UIFontsLib.get_font(700), Vector2(x, by + face_h - 5.0), String(t["s"]),
				HORIZONTAL_ALIGNMENT_CENTER, cw, lsz, Color("#E8ECF4"))
		else:
			draw_string(f, Vector2(x, baseline), String(t["s"]),
				HORIZONTAL_ALIGNMENT_LEFT, -1, fs, text_col)
		x += float(widths[i]) + gap
