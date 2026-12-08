extends CanvasLayer

const UIFonts := preload("res://scripts/ui/ui_fonts.gd")
## 设置页：游戏里按 Esc 呼出，改完立即生效，关闭时写盘。
## 分四页：手感（视野/顿帧）、操作（灵敏度/反转）、音频、画面。
## 后坐力参数属于武器配置，只在代码/编辑器里调，不对玩家暴露。

signal changed(cfg: Dictionary)
signal closed
signal restart_requested
signal open_requested

const PATH := "user://settings.cfg"
const HudPlateScript := preload("res://scripts/ui/hud_plate.gd")

const DEFAULTS := {
	"sens": 0.0022,
	"fov": 76.0,
	"invert_y": false,
	"hitstop": true,
	"crosshair": true,
	"volume": 1.0,
	"mute": false,
	"shadows": true,
	"msaa": 2,
	"ui_scale": 0,
	"motion": 0,
	"cross_color": 0,
	"cross_thick": false,
	"cross_dot": true,
	"hit_marker": true,
	"feedback": 0,
	"color_aid": false,
	"captions": true,
	"fullscreen": false,
}

var cfg := {}
var _font: Font
var _panel: PanelContainer
var _root: Control
var _tabs: TabContainer
var _sliders := {}      # key -> HSlider
var _values := {}       # key -> Label（滑块右边的数值）
var _checks := {}       # key -> CheckButton
var _fmts := {}         # key -> Callable
var _options: Dictionary = {}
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
	# 旧档里残留的 recoil / aim_recoil 键不会被读取（不在 DEFAULTS 里），
	# 下次 save_cfg() 用新 cfg 整体覆盖时自然清掉，不需要迁移逻辑。


func save_cfg() -> void:
	var f := ConfigFile.new()
	for k in cfg.keys():
		f.set_value("game", k, cfg[k])
	f.save(PATH)


# ---------------------------------------------------------------- UI
## 造扁平样式盒：底色 + 描边 + 小圆角，贴合深底 + 铜金的硬朗调性。
func _sb(bg: Color, border: Color, bw: int, _radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = bw
	s.border_width_right = bw + 1
	s.border_width_top = bw
	s.border_width_bottom = bw + 1
	s.corner_radius_top_left = 0
	s.corner_radius_top_right = 0
	s.corner_radius_bottom_left = 0
	s.corner_radius_bottom_right = 0
	s.content_margin_left = 10.0
	s.content_margin_right = 10.0
	s.content_margin_top = 4.0
	s.content_margin_bottom = 4.0
	return s


## 统一样式：替掉 Godot 默认主题的蓝灰高亮，给按钮/滑块/页签四态与焦点环。
func _install_widget_theme(th: Theme) -> void:
	var normal := _sb(Color(0.12, 0.14, 0.18, 0.95), Color(0.45, 0.48, 0.55, 0.55), 1, 4)
	var hover := _sb(Color(0.20, 0.17, 0.12, 0.98), Color(1.0, 0.80, 0.36, 0.85), 1, 4)
	var pressed := _sb(Color(0.17, 0.14, 0.095, 1.0), Color(1.0, 0.86, 0.42, 1.0), 2, 4)
	var focus := _sb(Color(0, 0, 0, 0), Color(1.0, 0.86, 0.42, 1.0), 3, 0)
	focus.border_width_right = 3
	focus.border_width_bottom = 3
	for t: String in ["Button", "CheckButton", "OptionButton"]:
		th.set_stylebox("normal", t, normal)
		th.set_stylebox("hover", t, hover)
		th.set_stylebox("pressed", t, pressed)
		th.set_stylebox("focus", t, focus)
		th.set_color("font_color", t, Color(0.92, 0.94, 0.98))
		th.set_color("font_hover_color", t, Color(1.0, 0.92, 0.66))
		th.set_color("font_pressed_color", t, Color(1.0, 0.98, 0.90))
		th.set_color("font_focus_color", t, Color(1.0, 0.92, 0.66))

	# HSlider：暗轨道 + 铜金滑块，focus 描边环让键盘/手柄能看清焦点
	th.set_stylebox("slider", "HSlider", _sb(Color(0.06, 0.07, 0.09, 0.95), Color(0.40, 0.42, 0.48, 0.5), 1, 3))
	var grab := _sb(Color(1.0, 0.80, 0.34), Color(1.0, 0.94, 0.72), 1, 3)
	grab.content_margin_left = 2.0
	grab.content_margin_right = 2.0
	grab.content_margin_top = 2.0
	grab.content_margin_bottom = 2.0
	th.set_stylebox("grabber", "HSlider", grab)
	th.set_stylebox("grabber_highlight", "HSlider", _sb(Color(1.0, 0.88, 0.48), Color(1, 1, 1, 0.9), 1, 3))
	th.set_stylebox("focus", "HSlider", focus)

	# TabContainer 页签：选中铜金、未选中深灰
	th.set_stylebox("tab_selected", "TabContainer", _sb(Color(0.12, 0.10, 0.07, 1.0), Color(1.0, 0.80, 0.36, 0.9), 1, 4))
	th.set_stylebox("tab_unselected", "TabContainer", _sb(Color(0.10, 0.11, 0.14, 0.9), Color(0.40, 0.42, 0.48, 0.4), 1, 4))
	th.set_stylebox("panel", "TabContainer", _sb(Color(0.07, 0.08, 0.10, 0.9), Color(0.40, 0.42, 0.48, 0.35), 1, 4))


func _build() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP      # 挡住底下的点击，别把游戏点穿了
	var th := Theme.new()
	th.default_font = _font
	th.default_font_size = 20
	_install_widget_theme(th)
	_root.theme = th
	add_child(_root)

	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.06, 0.78)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	# 面板居中：锚点保证宽高比变化时不会偏左、底部按钮不会被裁掉
	var panel := PanelContainer.new()
	_panel = panel
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	# 面板居中：锚点保证宽高比变化时不会偏左、底部按钮不会被裁掉。
	# 高度故意给得比内容最小尺寸小：PanelContainer 不会被压到 min size 以下，
	# 于是面板自动贴合成最高的那个页签（操作页），底部不再留一大块空白。
	panel.offset_left = -425.0
	panel.offset_top = -239.0
	panel.offset_right = 425.0
	panel.offset_bottom = 239.0
	_root.add_child(panel)
	changed.connect(func(_cfg: Dictionary) -> void: _layout_panel())
	_layout_panel.call_deferred()

	# 面板四角铜金括号：作为 panel 的子节点，PanelContainer 会把它铺满内容区，
	# 于是面板被内容撑大 / 缩小时括号都跟着走。之前按固定 850×588 偏移画，
	# 面板实际尺寸一变就错位。
	var corners := HudPlateScript.new()
	corners.corners_only = true
	corners.set_anchors_preset(Control.PRESET_FULL_RECT)
	corners.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(corners)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 14)
	margin.add_child(vb)

	var head := HBoxContainer.new()
	vb.add_child(head)
	var head_ico := HudPlateScript.new()      # 标题蛋形图标，与 HUD 同源
	head_ico.draw_frame = false
	head_ico.icon_kind = &"egg"
	head_ico.icon_at = Vector2(13.0, 13.0)
	head_ico.icon_scale = 0.9
	head_ico.custom_minimum_size = Vector2(26.0, 26.0)
	head.add_child(head_ico)
	var title := Label.new()
	title.text = "设  置"
	title.add_theme_font_size_override("font_size", 28)
	UIFonts.title_style(title, 700, 2)
	head.add_child(title)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	var hint := Label.new()
	hint.text = "Esc 关闭并继续"
	hint.modulate = Color(1, 1, 1, 0.75)
	hint.add_theme_font_size_override("font_size", 17)
	head.add_child(hint)

	# 铜金分隔线：替代系统灰 HSeparator
	var hsep := HSeparator.new()
	var sl := StyleBoxLine.new()
	sl.color = Color(1.0, 0.80, 0.36, 0.55)
	sl.thickness = 1
	hsep.add_theme_stylebox_override("separator", sl)
	vb.add_child(hsep)

	_tabs = TabContainer.new()
	_tabs.size_flags_vertical = Control.SIZE_FILL
	_tabs.add_theme_font_size_override("font_size", 21)
	vb.add_child(_tabs)

	_build_feel(_page("手感"))
	_build_control(_page("操作"))
	_build_audio(_page("音频"))
	_build_video(_page("画面"))
	_build_accessibility(_page("辅助"))
	# 页签图标：TabContainer 只吃 Texture2D，用 _tab_icon 把 16×16 体素字形烘成贴图
	var kinds: Array[StringName] = [&"feel", &"control", &"audio", &"video", &"feel"]
	for i in _tabs.get_tab_count():
		_tabs.set_tab_title(i, _tabs.get_child(i).name)
		if i < kinds.size():
			_tabs.set_tab_icon(i, _tab_icon(kinds[i]))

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
	b.custom_minimum_size = Vector2(0, 44)
	b.add_theme_font_size_override("font_size", 20)
	b.mouse_entered.connect(func() -> void: _tint_btn(b, true))
	b.mouse_exited.connect(func() -> void: _tint_btn(b, false))
	b.pressed.connect(cb)
	return b


## hover 亮度过渡：复用同一个 tween，重进时掐掉旧的，避免叠加。
func _tint_btn(b: Button, on: bool) -> void:
	if b.has_meta("hover_tw"):
		var old = b.get_meta("hover_tw")
		if old is Tween and (old as Tween).is_valid():
			(old as Tween).kill()
	if int(cfg.get("motion", 0)) == 2:
		b.modulate = Color.WHITE
		return
	var tw := create_tween()
	tw.tween_property(b, "modulate", Color(1.06, 1.04, 0.96) if on else Color.WHITE, 0.12).set_trans(Tween.TRANS_SINE)
	b.set_meta("hover_tw", tw)


func _row_label(text: String) -> Label:
	var l := Label.new()
	l.text = text
	# 关键：不开任意断行时，Label 的最小宽度 = 整串文字宽度，
	# 长标签会把 HBox 撑大 → PanelContainer 跟着撑出屏幕，滑块和底部按钮全被裁掉。
	# 固定 200 宽 + 任意断行：标签只占固定列宽，超长说明换行显示，面板宽度恒定。
	l.custom_minimum_size = Vector2(200, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	l.size_flags_horizontal = Control.SIZE_FILL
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
	_check(p, "hitstop", "命中顿帧（打中/打死时的时间停顿）")
	var tip := Label.new()
	tip.text = "顿帧关掉之后手感会变「软」，但连续射击时画面更稳。\n后坐力按武器配置固定，调试参数见 README 的开发速查。"
	tip.modulate = Color(1, 1, 1, 0.72)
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
	keys.modulate = Color(1, 1, 1, 0.78)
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


# ---- 辅助：紧凑双列，避免新增选项撑出 720p 屏幕。
func _option(page: VBoxContainer, key: String, title: String, values: Array) -> void:
	var row := HBoxContainer.new()
	row.add_child(_row_label(title))
	var option := OptionButton.new()
	option.custom_minimum_size = Vector2(190, 32)
	for value in values:
		option.add_item(String(value))
	option.select(int(cfg[key]))
	option.item_selected.connect(func(i: int) -> void:
		cfg[key] = i
		changed.emit(cfg))
	row.add_child(option)
	page.add_child(row)
	_options[key] = option


func _build_accessibility(p: VBoxContainer) -> void:
	p.add_theme_constant_override("separation", 8)
	_option(p, "ui_scale", "HUD / 设置缩放", ["100%", "115%", "130%"])
	_option(p, "motion", "界面动效", ["完整", "减弱", "关闭"])
	_option(p, "cross_color", "准星颜色", ["柔白", "铜金", "青蓝", "暖红"])
	_option(p, "feedback", "命中反馈", ["完整", "精简", "仅音效"])
	var row := HBoxContainer.new()
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(left)
	row.add_child(right)
	p.add_child(row)
	_check(left, "cross_thick", "加粗准星")
	_check(left, "cross_dot", "准星中心点")
	_check(left, "hit_marker", "命中标记")
	_check(right, "color_aid", "敌人轮廓辅助")
	_check(right, "captions", "关键声音文字提示")


# ---------------------------------------------------------------- 行为
func _reset_defaults() -> void:
	cfg = DEFAULTS.duplicate()
	for k in _sliders.keys():
		_sliders[k].value = float(cfg[k])
		_values[k].text = _fmts[k].call(float(cfg[k]))
	for k in _options.keys():
		_options[k].select(int(cfg[k]))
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


## 把 16×16 体素字形烘成贴图，供 TabContainer.set_tab_icon 使用
func _tab_icon(kind: StringName) -> Texture2D:
	var im := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	im.fill(Color(0, 0, 0, 0))
	var g := Color(1.0, 0.82, 0.38)
	match kind:
		&"feel":     # 准星（带缺口十字）
			_tab_rect(im, 7, 1, 9, 6, g)
			_tab_rect(im, 7, 10, 9, 15, g)
			_tab_rect(im, 1, 7, 6, 9, g)
			_tab_rect(im, 10, 7, 15, 9, g)
		&"control":  # 方向键（实心粗十字）
			_tab_rect(im, 6, 2, 10, 14, g)
			_tab_rect(im, 2, 6, 14, 10, g)
		&"audio":    # 喇叭 + 声波
			_tab_rect(im, 2, 6, 5, 10, g)
			_tab_rect(im, 5, 4, 8, 12, g)
			_tab_rect(im, 9, 5, 11, 11, g)
			_tab_rect(im, 12, 3, 14, 13, g)
		&"video":    # 显示器描边 + 底座
			_tab_rect(im, 1, 2, 15, 3, g)
			_tab_rect(im, 1, 11, 15, 12, g)
			_tab_rect(im, 1, 2, 2, 12, g)
			_tab_rect(im, 14, 2, 15, 12, g)
			_tab_rect(im, 6, 12, 10, 14, g)
		_:
			_tab_rect(im, 6, 6, 10, 10, g)
	return ImageTexture.create_from_image(im)


func _tab_px(im: Image, x: int, y: int, c: Color) -> void:
	if x >= 0 and x < 16 and y >= 0 and y < 16:
		im.set_pixel(x, y, c)


func _tab_rect(im: Image, x0: int, y0: int, x1: int, y1: int, c: Color) -> void:
	for y in range(y0, y1):
		for x in range(x0, x1):
			_tab_px(im, x, y, c)


func _pick_font() -> Font:
	return UIFonts.get_font(500)

func _layout_panel() -> void:
	if _panel == null:
		return
	var factor: float = [1.0, 1.15, 1.30][clampi(int(cfg.get("ui_scale", 0)), 0, 2)]
	# 围绕面板中心缩放，保证三档均留在窗口内。
	_panel.pivot_offset = Vector2(425, 239)
	_panel.scale = Vector2.ONE * factor
