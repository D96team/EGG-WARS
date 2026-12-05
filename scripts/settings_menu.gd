extends CanvasLayer
## 设置页：游戏里按 Esc 呼出，改完立即生效，关闭时写盘。
## 分四页：手感（后坐力/顿帧/视野）、操作（灵敏度/反转）、音频、画面。

signal changed(cfg: Dictionary)
signal closed
signal restart_requested
signal open_requested

const PATH := "user://settings.cfg"

const DEFAULTS := {
	"sens": 0.0022,
	"fov": 76.0,
	"invert_y": false,
	"recoil": 1.0,
	"hitstop": true,
	"crosshair": true,
	"volume": 1.0,
	"mute": false,
	"shadows": true,
	"msaa": 2,
	"fullscreen": false,
}

var cfg := {}
var _font: Font
var _root: Control
var _tabs: TabContainer
var _sliders := {}      # key -> HSlider
var _values := {}       # key -> Label（滑块右边的数值）
var _checks := {}       # key -> CheckButton
var _fmts := {}         # key -> Callable
var _msaa_option: OptionButton   # 恢复默认时要同步下拉框显示，否则显示值和实际值不一致


func _ready() -> void:
	layer = 120
	process_mode = Node.PROCESS_MODE_ALWAYS
	_font = _pick_font()
	load_cfg()
	_build()
	visible = false


# ---------------------------------------------------------------- 存储
func load_cfg() -> void:
	cfg = DEFAULTS.duplicate()
	var f := ConfigFile.new()
	if f.load(PATH) == OK:
		for k in DEFAULTS.keys():
			if f.has_section_key("game", k):
				cfg[k] = f.get_value("game", k)


func save_cfg() -> void:
	var f := ConfigFile.new()
	for k in cfg.keys():
		f.set_value("game", k, cfg[k])
	f.save(PATH)


# ---------------------------------------------------------------- UI
func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP      # 挡住底下的点击，别把游戏点穿了
	var th := Theme.new()
	th.default_font = _font
	th.default_font_size = 20
	_root.theme = th
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.06, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var panel := PanelContainer.new()
	panel.position = Vector2(215, 66)
	panel.size = Vector2(850, 588)
	_root.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	margin.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var title := Label.new()
	title.text = "设  置"
	title.add_theme_font_size_override("font_size", 30)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var hint := Label.new()
	hint.text = "Esc 关闭并继续"
	hint.modulate = Color(1, 1, 1, 0.55)
	hint.add_theme_font_size_override("font_size", 17)
	head.add_child(hint)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_tabs.add_theme_font_size_override("font_size", 21)
	vb.add_child(_tabs)

	_build_feel(_page("手感"))
	_build_control(_page("操作"))
	_build_audio(_page("音频"))
	_build_video(_page("画面"))
	for i in _tabs.get_tab_count():
		_tabs.set_tab_title(i, _tabs.get_child(i).name)

	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 12)
	vb.add_child(bar)
	bar.add_child(_btn("恢复默认", _reset_defaults))
	var sp2 := Control.new()
	sp2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(sp2)
	bar.add_child(_btn("重新开始", func(): restart_requested.emit()))
	bar.add_child(_btn("继续游戏 (Esc)", close))


func _page(nm: String) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.name = nm
	v.add_theme_constant_override("separation", 16)
	_tabs.add_child(v)
	return v


func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 40)
	b.add_theme_font_size_override("font_size", 20)
	b.pressed.connect(cb)
	return b


func _row_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	l.custom_minimum_size = Vector2(200, 0)
	l.add_theme_font_size_override("font_size", 20)
	return l


func _slider(page: VBoxContainer, key: String, nm: String, lo: float, hi: float, step: float, fmt: Callable) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.add_child(_row_label(nm))

	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = step
	s.value = float(cfg[key])
	s.custom_minimum_size = Vector2(370, 28)
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(s)

	var val := Label.new()
	val.custom_minimum_size = Vector2(120, 0)
	val.add_theme_font_size_override("font_size", 19)
	val.modulate = Color(1.0, 0.92, 0.6)
	val.text = fmt.call(float(cfg[key]))
	row.add_child(val)

	s.value_changed.connect(func(x: float) -> void:
		cfg[key] = x
		val.text = fmt.call(x)
		changed.emit(cfg))

	page.add_child(row)
	_sliders[key] = s
	_values[key] = val
	_fmts[key] = fmt


func _check(page: VBoxContainer, key: String, nm: String) -> void:
	var cb := CheckButton.new()
	cb.text = nm
	cb.button_pressed = bool(cfg[key])
	cb.add_theme_font_size_override("font_size", 20)
	cb.toggled.connect(func(on: bool) -> void:
		cfg[key] = on
		changed.emit(cfg))
	page.add_child(cb)
	_checks[key] = cb


# ---- 手感
func _build_feel(p: VBoxContainer) -> void:
	_slider(p, "fov", "视野 FOV", 60.0, 110.0, 1.0, func(x: float) -> String: return "%d°" % int(x))
	_slider(p, "recoil", "后坐力强度", 0.0, 1.5, 0.05, func(x: float) -> String: return "%d%%" % int(x * 100.0))
	_check(p, "hitstop", "命中顿帧（打中/打死时的时间停顿）")
	var tip := Label.new()
	tip.text = "顿帧关掉之后手感会变「软」，但连续射击时画面更稳。"
	tip.modulate = Color(1, 1, 1, 0.5)
	tip.add_theme_font_size_override("font_size", 16)
	tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(tip)


# ---- 操作
func _build_control(p: VBoxContainer) -> void:
	_slider(p, "sens", "鼠标灵敏度", 0.0006, 0.0060, 0.0001,
		func(x: float) -> String: return "%.1f" % (x * 1000.0))
	_check(p, "invert_y", "反转鼠标 Y 轴")
	_check(p, "crosshair", "显示准星")

	var keys := Label.new()
	keys.text = "WASD 移动    Shift 冲刺    空格 跳跃\n" \
		+ "左键 射击/挥刀    R 换弹\n" \
		+ "1–5 / 滚轮 选格    Q 丢掉手上这件    E 吃 / 放 Boss 蛋\nF 开门、买货、烹饪、丢收鸡笼或拾取    M 静音    Esc 设置"
	keys.modulate = Color(1, 1, 1, 0.62)
	keys.add_theme_font_size_override("font_size", 17)
	keys.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p.add_child(keys)


# ---- 音频
func _build_audio(p: VBoxContainer) -> void:
	_slider(p, "volume", "主音量", 0.0, 1.0, 0.05, func(x: float) -> String: return "%d%%" % int(x * 100.0))
	_check(p, "mute", "静音（也可以按 M）")


# ---- 画面
func _build_video(p: VBoxContainer) -> void:
	_check(p, "shadows", "开启阴影（关掉会亮一点、帧数高一点）")
	_check(p, "fullscreen", "全屏显示（立即生效）")

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 16)
	row.add_child(_row_label("抗锯齿"))
	var ob := OptionButton.new()
	ob.add_item("关闭", 0)
	ob.add_item("2× MSAA", 1)
	ob.add_item("4× MSAA", 2)
	ob.add_item("8× MSAA", 3)
	ob.selected = int(cfg["msaa"])
	_msaa_option = ob
	ob.custom_minimum_size = Vector2(240, 34)
	ob.item_selected.connect(func(i: int) -> void:
		cfg["msaa"] = i
		changed.emit(cfg))
	row.add_child(ob)
	p.add_child(row)


# ---------------------------------------------------------------- 行为
func _reset_defaults() -> void:
	cfg = DEFAULTS.duplicate()
	for k in _sliders.keys():
		_sliders[k].value = float(cfg[k])
		_values[k].text = _fmts[k].call(float(cfg[k]))
	for k in _checks.keys():
		_checks[k].button_pressed = bool(cfg[k])
	if _msaa_option != null and is_instance_valid(_msaa_option):
		_msaa_option.selected = int(cfg["msaa"])
	changed.emit(cfg)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if event.keycode == KEY_ESCAPE:
		if visible:
			close()
		else:
			open_requested.emit()
		get_viewport().set_input_as_handled()


func open() -> void:
	visible = true
	if _root != null:
		_root.visible = true


func close() -> void:
	save_cfg()
	visible = false
	closed.emit()


func _pick_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "DengXian",
		"PingFang SC", "Noto Sans CJK SC",
	])
	sf.allow_system_fallback = true
	if sf.get_string_size("升级", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x > 0.0:
		return sf
	for path in ["C:/Windows/Fonts/msyh.ttc", "C:/Windows/Fonts/msyhbd.ttc", "C:/Windows/Fonts/simhei.ttf"]:
		if FileAccess.file_exists(path):
			var ff := FontFile.new()
			if ff.load_dynamic_font(path) == OK:
				return ff
	return ThemeDB.fallback_font
