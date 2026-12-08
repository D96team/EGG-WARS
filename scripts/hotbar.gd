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
## 手持枪械剩余 ≤25%（换弹中不亮）：选中格右下角闪一个红点
var low_ammo := false:
	set(v):
		if low_ammo != v:
			low_ammo = v
			queue_redraw()
## 700：键帽数字 + 数量角标
var font: Font
## 500：物品名
var name_font: Font

var motion_enabled := true
var _flash: Array = [0.0, 0.0, 0.0, 0.0, 0.0]

## 图标区光学中心（格顶 → 名称墨迹顶 y+46.4 的中点）
const ICO_CY := 23.2
## 图标整体缩放；图标局部坐标零改动
const ICO_S := 1.12
## 图标 bbox 中心相对本地原点的 y 偏移（蛋类的地面光晕不计入 bbox，pet_egg 的背鳍计入）。
## 摆放时 c.y = y + ICO_CY - ICON_DY[id] * ICO_S，让光学中心而不是原点对齐。
const ICON_DY := {
	"pistol": 2.5,
	"knife": -2.0,
	"rifle": 2.0,
	"shark_gun": 7.5,
	"egg": 0.0,
	"boss_egg": 0.0,
	"pet_egg": -4.0,
	"fried": 0.0,
	"cage": -0.35,
}


func setup(p_font: Font, p_name_font: Font = null) -> void:
	font = p_font
	name_font = p_name_font if p_name_font != null else p_font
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
	var need := false
	for i in SLOTS:
		if float(_flash[i]) > 0.0:
			_flash[i] = maxf(0.0, float(_flash[i]) - delta * 2.6)
			need = true
	# 选中格不再有呼吸光：只有 flash 衰减期间才重画
	if need:
		queue_redraw()


func _draw() -> void:
	for i in SLOTS:
		_draw_slot(i)


func _draw_slot(i: int) -> void:
	var x := float(i) * (SLOT + GAP)
	var y := 0.0
	var on: bool = (i == sel)
	var bg := Rect2(x, y, SLOT, SLOT)
	var f: float = clampf(float(_flash[i]), 0.0, 1.0) if motion_enabled else 0.0
	var id := String(items[i]) if i < items.size() else ""

	# ---- 底：半透明深色 + 顶部一线高光，方角（和体素美术一致）
	draw_rect(bg, Color("#0D0F14", 0.76))
	draw_rect(Rect2(x + 1.0, y + 1.0, SLOT - 2.0, 1.0), Color(1, 1, 1, 0.07))

	# ---- 刚买到/捡到：整格泛一下暖光
	if f > 0.0:
		draw_rect(bg, Color(1.0, 0.86, 0.42, 0.16 * f))

	# ---- 边框：未选中 2px 石板灰；选中 3px 铜金 + 四角 L 括号 + 上方箭头
	if on:
		draw_rect(bg, Color("#FFCC5C", 0.90), false, 3.0)
		_draw_brackets(x, y)
		var cx: float = x + SLOT * 0.5
		draw_colored_polygon(PackedVector2Array([
			Vector2(cx - 9.0, y - 13.0), Vector2(cx + 9.0, y - 13.0), Vector2(cx, y - 4.0),
		]), Color("#FFCC5C", 0.95))
	else:
		draw_rect(bg, Color("#8C99AD", 0.42), false, 2.0)

	# ---- 内容
	if id == "":
		# 空格：图标区中心一个淡淡的点，别用「×」显得像坏掉了
		draw_circle(Vector2(x + SLOT * 0.5, y + ICO_CY), 1.8, Color(1, 1, 1, 0.22))
	else:
		_draw_icon(id, Vector2(x + SLOT * 0.5, y + ICO_CY - float(ICON_DY.get(id, 0.0)) * ICO_S))
		# ---- 名字（贴格底，12/500 + 3px 墨蓝硬描边）
		var nm := String(NAMES.get(id, id))
		draw_string_outline(name_font, Vector2(x, y + 57.0), nm,
			HORIZONTAL_ALIGNMENT_CENTER, SLOT, 12, 3, Color("#0B0E13", 0.85))
		draw_string(name_font, Vector2(x, y + 57.0), nm,
			HORIZONTAL_ALIGNMENT_CENTER, SLOT, 12, Color("#E8ECF4", 0.92))
		# ---- 数量角标（右上角，>1 才画；15/700 铜金 + 3px 墨蓝硬描边）
		var n: int = int(counts[i]) if i < counts.size() else 0
		if n > 1:
			var txt := "×%d" % n
			draw_string_outline(font, Vector2(x, y + 18.0), txt,
				HORIZONTAL_ALIGNMENT_RIGHT, SLOT - 6.0, 15, 3, Color("#0B0E13", 0.85))
			draw_string(font, Vector2(x, y + 18.0), txt,
				HORIZONTAL_ALIGNMENT_RIGHT, SLOT - 6.0, 15, Color("#FFCC5C"))
		# ---- 低弹红点：选中且手持枪械剩弹 ≤25%（换弹中不亮）
		if on and low_ammo:
			draw_rect(Rect2(x + SLOT - 9.0, y + SLOT - 9.0, 5.0, 5.0), Color("#CF3B2F"))

	# ---- 编号键帽：必须画在图标之后，否则枪身/蛋壳会盖住数字
	_key_number(i, x, y, on, id != "")


## 选中格四角 L 括号：外扩 3px、臂 10px、粗 3px（替代原来的整圈柔光框）。
func _draw_brackets(x: float, y: float) -> void:
	var o: float = 3.0
	var arm: float = 10.0
	var th: float = 3.0
	var col := Color("#FFCC5C", 0.95)
	# 左上
	draw_rect(Rect2(x - o, y - o, arm, th), col)
	draw_rect(Rect2(x - o, y - o, th, arm), col)
	# 右上
	draw_rect(Rect2(x + SLOT + o - arm, y - o, arm, th), col)
	draw_rect(Rect2(x + SLOT + o - th, y - o, th, arm), col)
	# 左下
	draw_rect(Rect2(x - o, y + SLOT + o - th, arm, th), col)
	draw_rect(Rect2(x - o, y + SLOT + o - arm, th, arm), col)
	# 右下
	draw_rect(Rect2(x + SLOT + o - arm, y + SLOT + o - th, arm, th), col)
	draw_rect(Rect2(x + SLOT + o - th, y + SLOT + o - arm, th, arm), col)


## 编号迷你键帽：13×12 面 + 3px 墨蓝底边 + 13×15 铜金细框，数字 11/700 居中。
func _key_number(i: int, x: float, y: float, on: bool, has: bool) -> void:
	var kx: float = x + 2.0
	var ky: float = y + 2.0
	var face: Color = Color("#FFCC5C") if on else Color("#2C3540")
	face.a = 1.0 if (on or has) else 0.35
	draw_rect(Rect2(kx, ky, 13.0, 12.0), face)
	draw_rect(Rect2(kx, ky + 12.0, 13.0, 3.0), Color("#0B0E13", 0.90))
	draw_rect(Rect2(kx, ky, 13.0, 15.0), Color("#FFCC5C", 0.95 if on else 0.55), false, 1.0)
	var col: Color = Color("#0B0E13") if on else Color("#E8ECF4")
	col.a = 1.0 if on else (0.85 if has else 0.45)
	draw_string(font, Vector2(kx, ky + 10.0), str(i + 1),
		HORIZONTAL_ALIGNMENT_CENTER, 13.0, 11, col)


# ---------------------------------------------------------------- 图标
func _draw_icon(id: String, c: Vector2) -> void:
	var tint: Color = TINT.get(id, Color.WHITE)
	# 蛋类自己管变换（扁蛋壳要 0.80×1.0），所以不套外层缩放，直接给真实坐标
	if id == "egg" or id == "boss_egg" or id == "pet_egg":
		if id == "pet_egg":
			_ico_pet_egg(c, tint)
		else:
			_ico_egg(c, tint)
		if id == "egg":
			# 生鸡蛋点几个灰斑：和 Boss 蛋的纯色壳一眼分开
			draw_circle(c + Vector2(-6, 4) * ICO_S, 2.0 * ICO_S, Color(0.74, 0.68, 0.56, 0.85))
			draw_circle(c + Vector2(5, -2) * ICO_S, 1.6 * ICO_S, Color(0.74, 0.68, 0.56, 0.85))
		return
	# 其余图标：外层统一缩放，_ico_* 一律传 Vector2.ZERO 当作变换空间里的局部坐标
	draw_set_transform(c, 0.0, Vector2(ICO_S, ICO_S))
	match id:
		"pistol":
			_ico_pistol(Vector2.ZERO, tint)
		"knife":
			_ico_knife(Vector2.ZERO, tint)
		"rifle":
			_ico_rifle(Vector2.ZERO, tint)
		"shark_gun":
			_ico_shark_gun(Vector2.ZERO, tint)
		"fried":
			_ico_fried(Vector2.ZERO, tint)
		"cage":
			_ico_cage(Vector2.ZERO, tint)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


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
	draw_circle(c + Vector2(0, 6) * ICO_S, 19.0 * ICO_S, Color(tint.r, tint.g, tint.b, 0.13))
	# draw_set_transform 是「替换」不是「叠加」：扁蛋壳的 0.80×1.0 要乘上 ICO_S，
	# 原点也必须重新给 c，否则蛋壳会被甩到控件原点（踩过）。
	draw_set_transform(c, 0.0, Vector2(0.80 * ICO_S, ICO_S))
	draw_circle(Vector2.ZERO, 15.0, tint)
	draw_circle(Vector2(-5, -6), 4.0, tint.lightened(0.50))                # 高光
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)


## 宝宝蛋：青绿壳 + 小背鳍 + 两只眼睛，和敌对的纯色 Boss 蛋一眼分开
func _ico_pet_egg(c: Vector2, tint: Color) -> void:
	_ico_egg(c, tint)
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(-1, -13) * ICO_S, c + Vector2(7, -13) * ICO_S, c + Vector2(3, -23) * ICO_S,
	]), tint.darkened(0.28))
	draw_circle(c + Vector2(2, 1) * ICO_S, 1.7 * ICO_S, Color(0.05, 0.16, 0.15, 0.85))
	draw_circle(c + Vector2(7, 1) * ICO_S, 1.7 * ICO_S, Color(0.05, 0.16, 0.15, 0.85))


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
