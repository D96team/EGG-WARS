extends Control
## 屏幕正下方的五格物品栏：枪、蛋和鸡笼都放在同一排，1–5 键 / 滚轮切换。
##
## 这一层只负责「画」——状态（每格装什么、有几个、选中哪格）由 main.gd 每帧喂进来。
## 图标全是 draw_* 手绘的体素剪影，不占贴图资源，缩放也不会糊。
## 选中格：金色描边 + 上方小箭头 + 呼吸光；刚买到/刚捡到的那格会闪一下。

const SLOTS := 5
const SLOT := 64.0
const GAP := 10.0
const BAR_W := SLOT * SLOTS + GAP * (SLOTS - 1)
const BAR_H := SLOT

## 所有可放进栏位的物品名（枪的名字和 WeaponViewScript.DEFS 里保持一致）
const NAMES := {
	"pistol": "手枪",
	"knife": "小刀",
	"rifle": "步枪",
	"shark_gun": "鲨鱼榴弹",
	"egg": "生鸡蛋",
	"fried": "煎蛋",
	"boss_egg": "Boss 蛋",
	"pet_egg": "宝宝蛋",
	"cage": "鸡笼",
}
## 每种物品的图标主色：枪走冷钢，生蛋偏奶白，Boss 蛋走炽橙，宝宝蛋走青绿，鸡笼走藤黄
const TINT := {
	"pistol": Color(0.74, 0.79, 0.88),
	"knife": Color(0.88, 0.91, 0.97),
	"rifle": Color(0.56, 0.72, 0.92),
	"shark_gun": Color(0.52, 0.82, 0.90),
	"egg": Color(0.96, 0.93, 0.84),
	"fried": Color(0.99, 0.96, 0.88),
	"boss_egg": Color(0.98, 0.68, 0.28),
	"pet_egg": Color(0.34, 0.90, 0.80),
	"cage": Color(0.86, 0.66, 0.38),
}

var items: Array = ["", "", "", "", ""]
var counts: Array = [0, 0, 0, 0, 0]
var sel := 0
var font: Font

var _t := 0.0
var _flash: Array = [0.0, 0.0, 0.0, 0.0, 0.0]


func setup(p_font: Font) -> void:
	font = p_font
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(BAR_W, BAR_H)
	size = Vector2(BAR_W, BAR_H)
	set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	offset_left = -BAR_W * 0.5
	offset_right = BAR_W * 0.5
	offset_top = -BAR_H - 14.0
	offset_bottom = -14.0


## 每帧由 main 调用：只在真的变了才重画，避免白白刷 60 次/秒
func set_state(p_items: Array, p_counts: Array, p_sel: int) -> void:
	var dirty := false
	for i in SLOTS:
		var a: String = String(items[i]) if i < items.size() else ""
		var b: String = String(p_items[i]) if i < p_items.size() else ""
		var ca: int = int(counts[i]) if i < counts.size() else 0
		var cb: int = int(p_counts[i]) if i < p_counts.size() else 0
		if a != b or ca != cb:
			dirty = true
	if sel != p_sel:
		dirty = true
	items = p_items.duplicate()
	counts = p_counts.duplicate()
	sel = p_sel
	if dirty:
		queue_redraw()


## 某格闪一下（买入 / 捡到）
func flash(i: int) -> void:
	if i < 0 or i >= SLOTS:
		return
	_flash[i] = 1.0
	queue_redraw()


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	var need := false
	for i in SLOTS:
		if float(_flash[i]) > 0.0:
			_flash[i] = maxf(0.0, float(_flash[i]) - delta * 2.6)
			need = true
	# 选中格有呼吸光，需要连续重画
	if sel >= 0 and sel < SLOTS and i_has(sel):
		need = true
	if need:
		queue_redraw()


func i_has(i: int) -> bool:
	return i >= 0 and i < items.size() and String(items[i]) != ""


func _draw() -> void:
	for i in SLOTS:
		_draw_slot(i)


func _draw_slot(i: int) -> void:
	var x := float(i) * (SLOT + GAP)
	var y := 0.0
	var on: bool = (i == sel)
	var bg := Rect2(x, y, SLOT, SLOT)
	var f: float = clampf(float(_flash[i]), 0.0, 1.0)

	# ---- 底：半透明深色 + 顶部一线高光，方角（和体素美术一致）
	draw_rect(bg, Color(0.05, 0.06, 0.08, 0.76))
	draw_rect(Rect2(x + 1.0, y + 1.0, SLOT - 2.0, 1.0), Color(1, 1, 1, 0.07))

	# ---- 刚买到/捡到：整格泛一下暖光
	if f > 0.0:
		draw_rect(bg, Color(1.0, 0.86, 0.42, 0.16 * f))

	# ---- 边框
	var bcol := Color(0.55, 0.60, 0.68, 0.42)
	if on:
		var breath: float = 0.72 + 0.28 * sin(_t * 3.6)
		bcol = Color(1.0, 0.84, 0.38, 0.72 + 0.24 * breath)
	draw_rect(bg, bcol, false, 2.0)

	if on:
		# 外圈柔光 + 上方小箭头（指着「现在拿在手上的是这格」）
		draw_rect(Rect2(x - 3.0, y - 3.0, SLOT + 6.0, SLOT + 6.0),
			Color(1.0, 0.82, 0.35, 0.10 + 0.05 * sin(_t * 3.6)), false, 2.0)
		var cx: float = x + SLOT * 0.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 7.0, y - 10.0), Vector2(cx + 7.0, y - 10.0), Vector2(cx, y - 3.0),
		]), Color(1.0, 0.86, 0.40, 0.95))

	# ---- 编号 1–5（左上角，永远在）
	_key_number(i, x, y)

	var id := String(items[i]) if i < items.size() else ""
	if id == "":
		# 空格：中间一个淡淡的点，别用「×」显得像坏掉了
		draw_circle(Vector2(x + SLOT * 0.5, y + SLOT * 0.42), 1.8, Color(1, 1, 1, 0.16))
		return

	_draw_icon(id, Vector2(x + SLOT * 0.5, y + SLOT * 0.40))

	# ---- 名字（贴格底）
	var nm := String(NAMES.get(id, id))
	draw_string(font, Vector2(x, y + SLOT - 6.0), nm,
		HORIZONTAL_ALIGNMENT_CENTER, SLOT, 12, Color(0.90, 0.93, 0.98, 0.92))

	# ---- 数量（右上角，>1 才画）
	var n: int = int(counts[i]) if i < counts.size() else 0
	if n > 1:
		draw_string(font, Vector2(x, y + 15.0), "×%d" % n,
			HORIZONTAL_ALIGNMENT_RIGHT, SLOT - 6.0, 13, Color(1.0, 0.84, 0.38))


func _key_number(i: int, x: float, y: float) -> void:
	# 选中格用金色，其余灰一点；空格更暗，一眼看出「这里还空着」
	var col := Color(0.72, 0.78, 0.88, 0.50)
	if i == sel:
		col = Color(1.0, 0.86, 0.42, 0.95)
	elif String(items[i]) == "":
		col = Color(0.72, 0.78, 0.88, 0.22)
	draw_string(font, Vector2(x + 5.0, y + 15.0), str(i + 1),
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, col)


# ---------------------------------------------------------------- 图标
func _draw_icon(id: String, c: Vector2) -> void:
	var tint: Color = TINT.get(id, Color.WHITE)
	match id:
		"pistol":
			_ico_pistol(c, tint)
		"knife":
			_ico_knife(c, tint)
		"rifle":
			_ico_rifle(c, tint)
		"shark_gun":
			_ico_shark_gun(c, tint)
		"egg":
			_ico_egg(c, tint)
			# 生鸡蛋点几个灰斑：和 Boss 蛋的纯色壳一眼分开
			draw_circle(c + Vector2(-6, 4), 2.0, Color(0.74, 0.68, 0.56, 0.85))
			draw_circle(c + Vector2(5, -2), 1.6, Color(0.74, 0.68, 0.56, 0.85))
		"boss_egg":
			_ico_egg(c, tint)
		"pet_egg":
			_ico_pet_egg(c, tint)
		"fried":
			_ico_fried(c, tint)
		"cage":
			_ico_cage(c, tint)


func _ico_pistol(c: Vector2, tint: Color) -> void:
	var dark := tint.darkened(0.58)
	draw_rect(Rect2(c + Vector2(-15, -9), Vector2(25, 8)), tint)            # 套筒
	draw_rect(Rect2(c + Vector2(10, -8), Vector2(9, 6)), tint.darkened(0.18))  # 枪口段
	draw_rect(Rect2(c + Vector2(-14, -8), Vector2(23, 2)), tint.lightened(0.32))  # 高光
	draw_colored_polygon(PackedVector2Array([                              # 握把（后倾）
		c + Vector2(-9, -1), c + Vector2(0, -1), c + Vector2(-3, 14), c + Vector2(-14, 14),
	]), dark)
	draw_rect(Rect2(c + Vector2(-2, -1), Vector2(8, 3)), dark)             # 扳机护圈


func _ico_knife(c: Vector2, tint: Color) -> void:
	draw_colored_polygon(PackedVector2Array([                               # 刀身（斜刃）
		c + Vector2(-11, 3), c + Vector2(7, 2), c + Vector2(17, -4), c + Vector2(3, -3),
	]), tint)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-11, 3), c + Vector2(7, 2), c + Vector2(6, 1), c + Vector2(-11, 1),
	]), tint.lightened(0.35))
	draw_rect(Rect2(c + Vector2(-11, -8), Vector2(3, 12)), tint.darkened(0.30))   # 护手
	draw_rect(Rect2(c + Vector2(-21, -4), Vector2(10, 8)), Color(0.58, 0.38, 0.21))  # 木柄


func _ico_rifle(c: Vector2, tint: Color) -> void:
	var dark := tint.darkened(0.45)
	draw_rect(Rect2(c + Vector2(-19, -4), Vector2(34, 7)), tint)            # 机匣
	draw_rect(Rect2(c + Vector2(15, -3), Vector2(9, 4)), dark)             # 枪管
	draw_rect(Rect2(c + Vector2(-18, -3), Vector2(30, 2)), tint.lightened(0.28))
	draw_colored_polygon(PackedVector2Array([                               # 枪托
		c + Vector2(-19, -4), c + Vector2(-19, 3), c + Vector2(-27, 8), c + Vector2(-27, -2),
	]), dark)
	draw_rect(Rect2(c + Vector2(-4, 3), Vector2(6, 10)), dark.darkened(0.15))   # 弹匣
	draw_rect(Rect2(c + Vector2(-9, -9), Vector2(13, 4)), dark)            # 瞄具


## 鲨鱼榴弹：粗炮管 + 弹鼓 + 鲨鱼牙，和细长的步枪一眼分开
func _ico_shark_gun(c: Vector2, tint: Color) -> void:
	var dark := tint.darkened(0.50)
	draw_rect(Rect2(c + Vector2(-17, -4), Vector2(30, 11)), tint)              # 粗炮管
	draw_rect(Rect2(c + Vector2(-17, -3), Vector2(27, 3)), tint.lightened(0.30))
	draw_rect(Rect2(c + Vector2(13, -5), Vector2(8, 13)), tint.darkened(0.22)) # 鲨鱼嘴
	for i in 3:
		draw_rect(Rect2(c + Vector2(14 + i * 2.6, -1), Vector2(1.6, 4)), Color(0.96, 0.94, 0.86))
	draw_circle(c + Vector2(-3, 12), 8.0, dark)                                # 弹鼓
	draw_circle(c + Vector2(-3, 12), 4.0, dark.darkened(0.25))
	draw_colored_polygon(PackedVector2Array([                                  # 枪托
		c + Vector2(-17, -3), c + Vector2(-17, 5), c + Vector2(-25, 10), c + Vector2(-25, 0),
	]), dark)
	draw_rect(Rect2(c + Vector2(-9, 4), Vector2(6, 9)), dark.darkened(0.12))   # 握把


func _ico_egg(c: Vector2, tint: Color) -> void:	# 地面上的暖光晕：蛋在栏位里也发光，一眼看到
	draw_circle(c + Vector2(0, 6), 19.0, Color(tint.r, tint.g, tint.b, 0.13))
	draw_set_transform(c, 0.0, Vector2(0.80, 1.0))
	draw_circle(Vector2.ZERO, 15.0, tint)
	draw_circle(Vector2(-5, -6), 4.0, tint.lightened(0.50))                # 高光
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 宝宝蛋：青绿壳 + 小背鳍 + 两只眼睛，和敌对的纯色 Boss 蛋一眼分开
func _ico_pet_egg(c: Vector2, tint: Color) -> void:
	_ico_egg(c, tint)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-1, -13), c + Vector2(7, -13), c + Vector2(3, -23),
	]), tint.darkened(0.28))
	draw_circle(c + Vector2(2, 1), 1.7, Color(0.05, 0.16, 0.15, 0.85))
	draw_circle(c + Vector2(7, 1), 1.7, Color(0.05, 0.16, 0.15, 0.85))


## 鸡笼：倒扣的藤篮（口大底小），横竖藤条交成格子，和三种蛋一眼分开
func _ico_cage(c: Vector2, tint: Color) -> void:
	var dark := tint.darkened(0.45)
	# 地面上的暖光晕：和掉落蛋同一套语言
	draw_circle(c + Vector2(0, 10), 18.0, Color(tint.r, tint.g, tint.b, 0.12))
	# 篮身（贴地宽、顶部窄）
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-15, 12), c + Vector2(15, 12), c + Vector2(10, -7), c + Vector2(-10, -7),
	]), tint)
	# 横向藤条
	for i in 3:
		var y: float = 8.0 - i * 5.0
		var w: float = 14.0 - i * 1.7
		draw_line(c + Vector2(-w, y), c + Vector2(w, y), dark, 1.2)
	# 竖向藤条
	for x in [-8.0, 0.0, 8.0]:
		draw_line(c + Vector2(x, 11.0), c + Vector2(x * 0.68, -6.0), dark, 1.0)
	# 口沿（贴地那一圈）+ 笼顶
	draw_line(c + Vector2(-16, 12), c + Vector2(16, 12), tint.lightened(0.38), 2.6)
	draw_rect(Rect2(c + Vector2(-11, -11), Vector2(22, 5)), tint.lightened(0.12))
	draw_rect(Rect2(c + Vector2(-4, -14), Vector2(8, 4)), tint.darkened(0.18))


## 煎蛋：不规则白边（荷包蛋）+ 中间流心蛋黄，和带壳的三种蛋一眼分开
func _ico_fried(c: Vector2, tint: Color) -> void:
	draw_circle(c + Vector2(0, 5), 17.0, Color(1.0, 0.86, 0.42, 0.12))
	var edge := PackedVector2Array([
		c + Vector2(-16, 2), c + Vector2(-11, -8), c + Vector2(-2, -12),
		c + Vector2(9, -10), c + Vector2(16, -3), c + Vector2(14, 6),
		c + Vector2(7, 11), c + Vector2(-4, 12), c + Vector2(-13, 9),
	])
	draw_colored_polygon(edge, tint.darkened(0.10))          # 焦边
	var inner := PackedVector2Array([
		c + Vector2(-13, 1), c + Vector2(-9, -6), c + Vector2(-2, -9),
		c + Vector2(7, -7), c + Vector2(13, -2), c + Vector2(11, 5),
		c + Vector2(5, 9), c + Vector2(-3, 10), c + Vector2(-11, 7),
	])
	draw_colored_polygon(inner, tint)
	draw_circle(c + Vector2(-1, -1), 5.4, Color(1.0, 0.76, 0.20))     # 蛋黄
	draw_circle(c + Vector2(-2.6, -2.6), 2.1, Color(1.0, 0.92, 0.58)) # 蛋黄高光
