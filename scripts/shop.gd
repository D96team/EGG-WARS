extends CanvasLayer
## 骷髅商店的交易面板：靠近喷泉旁的摊位按 F 打开，游戏暂停，鼠标点购买。
##
## 这一层只管「显示 + 买得起买不起」，真正的扣金币和发货全在 main.gd 里做。
## 卖两样东西：
##   平底锅 50 —— 买下之后摊位边上会砌出一个烤炉，鸡蛋可以烤了再吃
##   Boss 蛋 150 —— 扔出去孵一只敌对鲨鱼鸡 Boss（血厚、会冲刺、见谁咬谁）

signal closed
signal buy_requested(kind: String)

const BG := Color(0.09, 0.07, 0.06, 0.97)
const EDGE := Color(0.62, 0.45, 0.20)
const GOLD := Color(1.0, 0.82, 0.36)
const DIM := Color(0.68, 0.66, 0.62)

var _root: Control
var _font: Font
var _lb_coins: Label
var _lb_tip: Label
var _buttons := {}          # kind -> Button
var _prices := {}           # kind -> Label
var _pan_cost := 50
var _egg_cost := 150
var _open := false


func _ready() -> void:
	layer = 110
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = _pick_font()
	visible = false


func setup(pan_cost: int, egg_cost: int) -> void:
	_pan_cost = pan_cost
	_egg_cost = egg_cost
	_build()


func _build() -> void:
	if _root != null:
		return
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP      # 挡住底下的点击
	var th := Theme.new()
	th.default_font = _font
	th.default_font_size = 19
	_root.theme = th
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.02, 0.80)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = BG
	sb.border_color = EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	panel.add_child(col)

	var title := _label("骷髅商人的摊位", 34, GOLD)
	col.add_child(title)

	var quote := _label("「钱放桌上，东西拿走。别问这骨头是怎么来的。」", 16, Color(0.62, 0.60, 0.56))
	col.add_child(quote)

	var sep := HSeparator.new()
	col.add_child(sep)

	_lb_coins = _label("金币 0", 21, GOLD)
	col.add_child(_lb_coins)

	col.add_child(_card("pan", "铸铁平底锅", _pan_cost,
		"买下它，我就在摊位边上给你砌个烤炉。\n鸡蛋别生吃了 —— 烤过再吃，回血翻三倍，还多给钱。"))
	col.add_child(_card("boss_egg", "Boss 蛋 · 鲨鱼鸡", _egg_cost,
		"鲨鱼和鸡生下来的东西，装在蛋里。\n按 Q 扔出去会破壳 —— 它不认人，见谁咬谁。\n打死它掉 200 金币和一颗新蛋。"))

	_lb_tip = _label("", 17, Color(0.78, 0.92, 0.72))
	_lb_tip.custom_minimum_size = Vector2(0, 26)
	col.add_child(_lb_tip)

	var close_btn := _btn("离开摊位（Esc / F）", func() -> void: close())
	close_btn.custom_minimum_size = Vector2(0, 44)
	col.add_child(close_btn)


func _card(kind: String, nm: String, price: int, desc: String) -> Control:
	var box := HBoxContainer.new()
	box.add_theme_constant_override("separation", 20)

	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_theme_constant_override("separation", 4)
	left.add_child(_label(nm, 23, Color(0.96, 0.93, 0.86)))
	var d := _label(desc, 16, DIM)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(430, 0)
	left.add_child(d)
	box.add_child(left)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 6)
	right.alignment = BoxContainer.ALIGNMENT_CENTER
	var pl := _label("%d 金币" % price, 20, GOLD)
	pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	right.add_child(pl)
	_prices[kind] = pl

	var b := _btn("买下", func() -> void: buy_requested.emit(kind))
	b.custom_minimum_size = Vector2(132, 46)
	_buttons[kind] = b
	right.add_child(b)

	box.add_child(right)

	var wrap := MarginContainer.new()
	wrap.add_theme_constant_override("margin_top", 8)
	wrap.add_theme_constant_override("margin_bottom", 8)
	wrap.add_child(box)
	return wrap


## 每帧或购买后刷新：谁买得起、谁已经买过，一眼能看出来
func refresh(coins: int, has_pan: bool, boss_eggs: int) -> void:
	if _lb_coins == null:
		return
	_lb_coins.text = "金币 %d" % coins
	if boss_eggs > 0:
		_lb_coins.text += "　　背包里的 Boss 蛋 ×%d" % boss_eggs

	var pan_btn: Button = _buttons.get("pan", null)
	if pan_btn != null:
		if has_pan:
			pan_btn.text = "已拥有"
			pan_btn.disabled = true
			_prices["pan"].text = "烤炉已就位"
		else:
			pan_btn.text = "买下"
			pan_btn.disabled = coins < _pan_cost
			_prices["pan"].text = "%d 金币" % _pan_cost

	var egg_btn: Button = _buttons.get("boss_egg", null)
	if egg_btn != null:
		egg_btn.disabled = coins < _egg_cost
		_buttons["boss_egg"].text = "买下" if coins >= _egg_cost else "金币不足"


func set_tip(text: String, col: Color) -> void:
	if _lb_tip == null:
		return
	_lb_tip.text = text
	_lb_tip.modulate = Color(col.r, col.g, col.b, 1.0)


func open(coins: int, has_pan: bool, boss_eggs: int) -> void:
	refresh(coins, has_pan, boss_eggs)
	set_tip("", Color.WHITE)
	_open = true
	visible = true


func close() -> void:
	if not _open:
		return
	_open = false
	visible = false
	closed.emit()


func is_open() -> bool:
	return _open


func _input(event: InputEvent) -> void:
	if not _open:
		return
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	# F 也能关：设置页同样监听 Esc，万一它先一步把 Esc 吃掉，玩家还不至于被困在面板里
	if event.keycode == KEY_ESCAPE or event.keycode == KEY_F:
		close()
		get_viewport().set_input_as_handled()


# ---------------------------------------------------------------- 小工具
func _label(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.modulate = Color(col.r, col.g, col.b, col.a)
	return l


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	return b


func _pick_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "DengXian",
		"PingFang SC", "Noto Sans CJK SC",
	])
	sf.allow_system_fallback = true
	if sf.get_string_size("骷髅", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x > 0.0:
		return sf
	for path in ["C:/Windows/Fonts/msyh.ttc", "C:/Windows/Fonts/msyhbd.ttc", "C:/Windows/Fonts/simhei.ttf"]:
		if FileAccess.file_exists(path):
			var ff := FontFile.new()
			if ff.load_dynamic_font(path) == OK:
				return ff
	return ThemeDB.fallback_font
