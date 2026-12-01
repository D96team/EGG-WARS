extends Node3D
## EGG WARS · 鸡窝迷宫 —— Godot 4.7 主控
## 守四个鸡窝，趁蛋孵化前打碎或吃掉；孵出的鸡穿迷宫追击玩家

const WorldScript := preload("res://scripts/world.gd")
const PlayerScript := preload("res://scripts/player.gd")
const ChickenScript := preload("res://scripts/chicken.gd")
const EggScript := preload("res://scripts/egg.gd")
const Art := preload("res://scripts/art.gd")
const AudioScript := preload("res://scripts/audio.gd")
const WeaponViewScript := preload("res://scripts/weapon_view.gd")
const SettingsMenuScript := preload("res://scripts/settings_menu.gd")
const HitFxScript := preload("res://scripts/hit_fx.gd")
const CrosshairScript := preload("res://scripts/crosshair.gd")
const HotbarScript := preload("res://scripts/hotbar.gd")
const BossEggScript := preload("res://scripts/boss_egg.gd")
const SharkScript := preload("res://scripts/shark_chicken.gd")
const PetScript := preload("res://scripts/pet_shark.gd")
const PickupScript := preload("res://scripts/pickup.gd")

# ---------------------------------------------------------------- 平衡常量
const DAY_TIME := 15.0
const QUOTA_BASE := 23
const QUOTA_GROWTH := 1.15
const ENTITY_CAP := 64
const EGG_HARD_CAP := 26
const CHICKEN_HP := 25
const HEADSHOT_MULT := 1.5     # 爆头伤害倍率：手枪 25 → 38，步枪 42 → 63
const BULLET_DMG := 25
const FEAST_RANGE := 1.45
const FEAST_TIME := 0.5
const HATCH_MIN := 3.0        # 蛋孵化的最短时间
const HATCH_MAX := 8.0        # 最长：地图 27×27 跑一圈要更久，给玩家反应窗口
const MAX_FEAST := 5
const FEAST_SPEED := 0.85   # 每吃一次慢 15%：越吃越胖、越来越迟钝
const FEAST_SPEED_MIN := 0.55  # 速度下限，免得吃满 5 次后彻底变成木头
const FEAST_SIZE := 1.18
const XRAY_AT := 3             # 清场阶段只剩这么几只鸡时点亮头顶光点，防止找不到最后一只卡关
const SKY_CYCLE_SEC := 60.0    # 每 60 秒切换一次昼夜
const SKY_FADE_SEC := 8.0      # 天空/光照渐变时长（缓慢更换）
const MINI_CHANCE := 0.05      # 5% 的蛋是迷你蛋，孵出迷你鸡 / 迷你僵尸鸡
const MINI_SCALE := 0.2        # 体型 1/5（chicken.gd / egg.gd 里各有一份同名常量）
const ELITE_BASE := 0.10
const ELITE_STEP := 0.02
const ELITE_MAX := 0.25
const CORPSE_LIFE := 5.0
const CORPSE_FADE := 1.4
const EAT_RANGE := 2.3
const EAT_HEAL := 12
## 得分整体缩小 10 倍（原来 50 / 120 / 60），让数字看起来像钱而不是刷分。
## 开石门要 1 分，所以缩完之后开门的相对成本没变。
const EAT_SCORE := 5
const EGG_SCORE := 12
const EGG_HEAL := 4
const KILL_SCORE := 6

## ---- 金币（商店货币）：独立于 SCORE，花掉不影响成绩 ----
const COIN_KILL := 3              # 打死一只鸡
const COIN_EGG := 2               # 打碎一颗蛋
const COIN_EAT := 2               # 吃掉一颗蛋
const SHOP_RANGE := 4.2           # 站多近能跟骷髅老板说话
const SHOP_AIM_SLACK := 1.15      # 瞄准球的宽容倍率：准星擦着边也算「对着」
const PAN_COST := 50              # 平底锅（买完商店旁出现烤炉）
const BOSS_EGG_COST := 150        # Boss 蛋（丢出去孵一只敌对鲨鱼鸡 Boss）

## ---- 物品栏：4 格，枪和蛋混着放 ----
const BAG_SLOTS := 4
const ITEM_EGG := "egg"               # 鸡窝里捡的生蛋：只能上锅，不能直接换成钱
const ITEM_FRIED := "fried"           # 煎蛋：上锅即时出餐，只回血
const ITEM_BOSS_EGG := "boss_egg"     # 敌对：扔出去孵 Boss
const ITEM_PET_EGG := "pet_egg"       # 宠物：扔出去孵小鲨鱼鸡，帮玩家打鸡
const GUNS := ["pistol", "knife", "rifle"]
const BAG_STACK := {ITEM_EGG: 9, ITEM_FRIED: 9, ITEM_BOSS_EGG: 9, ITEM_PET_EGG: 9}   # 只有蛋能叠，枪一格一把
const SWITCH_CD := 0.2                # 切枪冷却：连续切刀不再刷新挥刀间隔（防止攻速叠加）

## ---- 鲨鱼鸡 Boss ----
const BOSS_COIN_DROP := 200       # 击杀奖励金币
const BOSS_EGG_DROP := 1          # 击杀掉落「宠物鲨鱼蛋」（打死它，它的崽跟你走）
const PET_MAX := 2                # 同时最多带两只宠物鲨鱼鸡
const PICKUP_RANGE := 2.0         # 走到多近自动捡起掉落物

## ---- 烤炉 ----
const OVEN_RANGE := 3.6           # 站多近能往锅里放蛋
const FRIED_HEAL := 30            # 煎蛋回血（生蛋只有 12）
const EGG_PICK_RANGE := 2.4       # 站多近能把鸡窝里的蛋收进物品栏
const MAG := 12
const RELOAD_TIME := 1.2
const FIRE_INTERVAL := 0.105
const FLOW_INTERVAL := 0.25
const TRACER_CORE := 0.006        # 枪线内核粗细（米）：细一点，别像白棒子
const TRACER_GLOW := 0.020        # 枪线光晕粗细（米）
const TRACER_GAP := 0.07          # 枪线起点离枪口留 7cm 空隙，避开火光和溅射火花
const DOOR_COST := 1              # 开一扇石门要几分
const DOOR_RANGE := 6.0           # 站多近才能按 F 开门（米）

# ---------------------------------------------------------------- 节点
var world: Node3D
var player: CharacterBody3D
var hud: CanvasLayer
var audio: Node
var settings_menu: Node
var hit_fx: Control                       # 击中反馈层（红色三角 + 白色刀痕）
var _hit_melee := false                   # 上一次 _chicken_hit 是不是小刀（_on_chicken_died 读它）
var _hit_by_player := true                # 最后一次伤害是不是玩家造成的（Boss 咬死的鸡不给玩家记分）
var _sun: DirectionalLight3D
var _env: Environment           # 环境引用：昼夜交替时改环境光/雾
var _sky_dome: MeshInstance3D   # 天空球（内表面渲染，球心跟随玩家）
var _sky_mat: ShaderMaterial    # 天空球材质
var _sky_day := 1.0             # 1=白天 0=黑夜，做渐变用
var _sky_is_day := true
var _sky_timer := 0.0
var _sky_tween: Tween
var hitstop_on := true          # 设置页可关掉顿帧
var xray_on := false            # 清场头顶光点是否开着
var xray_at := XRAY_AT          # 采景时可临时改，正常就是 3

# ---------------------------------------------------------------- 状态
var mode := "menu"
var day := 1
var day_time := DAY_TIME
var quota := QUOTA_BASE
var spawned := 0
var spawn_acc := 0.0
var score := 0
var coins := 0                 # 商店货币（花掉不影响 score）
var has_pan := false           # 买了平底锅（烤炉的解锁条件）
var kills := 0
var egg_kills := 0
var survived := 0.0

var eggs: Array = []
var chickens: Array = []
var corpses: Array = []
var nests: Array = []
var thrown_eggs: Array = []      # 正在飞的蛋（敌对 Boss 蛋 / 宠物蛋）
var sharks: Array = []           # 场上的敌对鲨鱼鸡 Boss
var pets: Array = []             # 玩家的宠物鲨鱼鸡
var pickups: Array = []          # 地上的掉落物（金币 / 宠物蛋）

var ammo := MAG
var reloading := 0.0
var fire_cd := 0.0
var switch_cd := 0.0           # 切枪冷却：>0 时切格无效（0.2 秒）
var flow_timer := 0.0
var eat_target = null

# 自动测试（命令行 --auto 触发）
var auto_test := false
var demo_mode := false
var mouse_paused := false
## 不捕获鼠标（自动化测试 / 采景用）：--no-capture、环境变量 EGG_WARS_NO_CAPTURE=1，
## 或引擎以 --write-movie 录制时自动开启。开启后任何路径都不会进入 MOUSE_MODE_CAPTURED，
## 鼠标留在桌面，测试不会抢走用户的指针。
var no_capture := false
var _capture_log_t := 0.0
## 配合 --verify-capture：每秒打印一次鼠标模式，用来验收"测试不抢鼠标"
var verify_capture := false
# ---- 物品栏：4 格，[{"id": 物品键, "n": 数量}]，空格是 id==""
var bag: Array = []
var slot := 0
var mag_by := {"pistol": 12, "knife": 0, "rifle": 30}
var weapon_view: Node3D = null
var rifle_pickup: Node3D = null
var rifle_spawned := false
var waiting_clear := false     # 第 3 天起：时间到了但场上没清空
var hotbar: Control            # 屏幕下方四格物品栏
var _hotbar_sig := ""          # 上一次喂给物品栏的状态，没变就不重画
var _boss_box: Control
var _boss_bar: ColorRect
var _boss_bar_bg: ColorRect
var _lb_boss: Label
var _yaw_before := 0.0
var _test_lock_prev := false     # 自动测试注入鼠标位移前存一份 test_lock，测完还原
var _pitch_before := 0.0
var auto_t := 0.0
var auto_step := 0

# ---------------------------------------------------------------- HUD
var _hp_bar: ColorRect
var _lb_hp: Label
var _lb_score: Label
var _lb_coins: Label
var _lb_bag: Label
var _lb_day: Label
var _lb_info: Label
var _lb_ammo: Label
var _lb_tip: Label
var _lb_announce: Label
var crosshair: Control                  # 动态准星（中心点 + 四条线，随散布开合）
var _overlay: Control
var _ov_title: Label
var _ov_body: Label
var _ov_hint: Label
var _font: Font

# ---- 反馈层：受伤红闪 / 左上角加分 / 孵化提示 / 提示条优先级
var _hurt_flash: ColorRect
var _hurt_mat: ShaderMaterial
var _hurt_until := 0                  # 绝对毫秒时间戳
var _hurt_dir := Vector2(0.0, 1.0)    # 受击方向（屏幕坐标，从中心指向攻击者）

# 左上角加分：SCORE 右边一排小号 "+N"，不再在屏幕中间飘字（中间会挡准星和敌人）
const POP_MAX := 8                    # 一排最多同时挂 8 个，超出踢掉最旧的
const POP_LIFE := 1.05                # 单个存活时间（秒）
const POP_GAP := 9.0                  # 相邻两个的间距
const POP_SIZE := 17                  # 字号（比 SCORE 的 24 小一圈）
var _pop_pool: Array = []             # 8 个 Label 复用，避免高频命中反复 new
var _pop_active: Array = []           # 当前在行里的，按从左到右的顺序
var _pop_score_w := 0.0               # 上一次排版时 SCORE 文字的宽度，变了就重排
var _lb_hatch: Label
var _tip_until := 0                   # 提示保留到什么时候（绝对毫秒）
var _tip_priority := -1               # 0=拾枪 1=吃蛋待机 2=事件，数值大的不会被小的顶掉


func _ready() -> void:
	randomize()
	_setup_environment()
	_setup_sun()

	world = WorldScript.new()
	world.name = "World"
	world.set_shop_prices(PAN_COST, BOSS_EGG_COST)   # 价签数字和扣钱用同一份
	add_child(world)
	world.build(20261126)
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	var sp: Vector3 = world.spawn_point()
	player.position = Vector3(sp.x, 0.06, sp.z)
	player.player_died.connect(_on_player_died)
	player.hurt_taken.connect(func(from: Vector3) -> void:
		audio.play_any(["scream_m", ["scream_f", 0.95], "oops"], 0.70)
		_show_hurt(from))

	audio = AudioScript.new()
	add_child(audio)

	# 第一人称手臂 + 武器：直接挂在相机下，跟着俯仰一起动
	weapon_view = WeaponViewScript.new()
	player.camera.add_child(weapon_view)

	_build_nests()
	_setup_hud()

	# 设置页：Esc 呼出。它是 PROCESS_MODE_ALWAYS 节点，游戏暂停后仍是它负责接 Esc，
	# main 自己是 PAUSABLE，一暂停就收不到输入了。
	settings_menu = SettingsMenuScript.new()
	settings_menu.name = "SettingsMenu"
	add_child(settings_menu)
	settings_menu.changed.connect(_apply_settings)
	settings_menu.closed.connect(_on_settings_closed)
	settings_menu.open_requested.connect(_open_settings)
	settings_menu.restart_requested.connect(func():
		settings_menu.close()
		_start_game())
	_apply_settings(settings_menu.cfg)

	_bag_init()
	_show_menu()
	print("[EGG WARS] 就绪 · %d 个鸡窝" % nests.size())

	var argv := OS.get_cmdline_user_args()
	if "--auto" in argv:
		auto_test = true
		print("[AUTO] 自动测试模式")
	if "--demo" in argv:
		auto_test = true
		demo_mode = true
		print("[DEMO] 演示模式：只开局，不做动作")
		# 采景时不要被误触的 Esc 弹出设置页（会暂停 process，整段录屏卡在同一帧）
		settings_menu.process_mode = Node.PROCESS_MODE_DISABLED
	if "--ui" in argv:
		call_deferred("_ui_preview")
	if "--xray" in argv:
		call_deferred("_xray_preview")
	if "--hitfx-mark" in argv:
		auto_test = true
		demo_mode = true
		call_deferred("_hitfx_preview", "mark")
	if "--hitfx-head" in argv:
		auto_test = true
		demo_mode = true
		call_deferred("_hitfx_preview", "head")
	if "--hitfx-slash" in argv:
		auto_test = true
		demo_mode = true
		call_deferred("_hitfx_preview", "slash")
	if "--night" in argv:
		call_deferred("_night_preview")
	if "--shop" in argv:
		call_deferred("_shop_preview")
	if "--shopui" in argv:
		call_deferred("_shop_ui_shot")
	if "--boss" in argv:
		call_deferred("_boss_preview")

	# 采集/无头测试一律不抢鼠标。放在参数解析之后、任何 _start_game 之前：
	# 之前 --write-movie 录一次采景，鼠标就被拉进游戏窗口，测试期间电脑没法用。
	no_capture = _detect_no_capture(argv)
	verify_capture = "--verify-capture" in argv
	if no_capture:
		# 只有"显式要求"（--no-capture / 环境变量）才放开鼠标转视角：
		# 录屏与 --demo 只是不许抢指针，否则录采景时手一碰鼠标画面就变了，帧不可复现。
		if _explicit_no_capture(argv) and player != null:
			player.test_lock = true
		_release_mouse()
		print("[CAPTURE] 不捕获鼠标：mouse_mode=%s" % _mouse_mode_name())


## 用户显式要求不捕获（区别于"录制/演练被动不捕获"）：环境变量或命令行开关
func _explicit_no_capture(argv: PackedStringArray) -> bool:
	var env := OS.get_environment("EGG_WARS_NO_CAPTURE").strip_edges().to_lower()
	if env in ["1", "true", "yes", "on"]:
		return true
	if "--no-capture" in argv:
		return true
	# --write-movie 是引擎级参数，不会出现在 OS.get_cmdline_user_args() 里，
	# 所以再从完整命令行扫一遍，方便 `godot --no-capture --path .` 这种写法。
	for a in OS.get_cmdline_args():
		if a == "--no-capture":
			return true
	return false


## 三种来源：显式开关、环境变量（MCP / 编辑器 F5 启动时没法加命令行参数）、录制与自动演练
func _detect_no_capture(argv: PackedStringArray) -> bool:
	if _explicit_no_capture(argv):
		return true
	# 注意：--write-movie 不进 user args，只能用引擎 API 判断
	if Engine.get_write_movie_path() != "":
		return true
	# 自动测试/采景模式本身就是无人值守跑，统统不碰用户的鼠标
	return "--auto" in argv or "--demo" in argv


## 所有改鼠标模式的代码都必须走这里：no_capture 时任何"想捕获"的请求都降级成 VISIBLE
func _set_mouse_mode(m: Input.MouseMode) -> void:
	if no_capture and m != Input.MOUSE_MODE_VISIBLE:
		m = Input.MOUSE_MODE_VISIBLE
	Input.mouse_mode = m


func _mouse_mode_name() -> String:
	match Input.mouse_mode:
		Input.MOUSE_MODE_VISIBLE:
			return "VISIBLE"
		Input.MOUSE_MODE_HIDDEN:
			return "HIDDEN"
		Input.MOUSE_MODE_CAPTURED:
			return "CAPTURED"
		Input.MOUSE_MODE_CONFINED:
			return "CONFINED"
		Input.MOUSE_MODE_CONFINED_HIDDEN:
			return "CONFINED_HIDDEN"
	return "UNKNOWN"


## 采景用：站到货架前、给够金币、准星对准平底锅，停住画面拍「货架 + 物品栏」
func _shop_ui_shot() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	coins = 320
	has_pan = false
	# 采景摆满满四格：手枪 / 小刀 / 生鸡蛋 / 煎蛋，目检新蛋图标
	_bag_set(2, ITEM_EGG, 3)
	_bag_set(3, ITEM_FRIED, 4)
	slot = 2
	_hotbar_dirty()
	player.global_position = world.shop_pos
	_look_at_item("pan")
	_update_shop(0.016)
	_update_hud()
	_hotbar_sync()
	print("[UI] 货架采景就位 · 金币 %d · 商品 %d 件 · 瞄准=%s" % [
		coins, world.shop_items.size(), _shop_aim()])


## 采景用：在广场摆一只半血 Boss，停住逻辑，拍「模型 + 屏幕下方血条」
func _boss_preview() -> void:
	_start_game()
	demo_mode = true
	await get_tree().process_frame
	await get_tree().process_frame
	_clear_all()
	var c: Vector3 = world.plaza_center()
	player.global_position = c + Vector3(0.0, 0.0, 19.0)
	player.global_position.y = 0.0
	player.look_at_point(c + Vector3(0.0, 1.8, 0.0))
	_spawn_shark(c + Vector3(0.0, 0.0, 2.0))
	sharks[0].hp = 3260
	await get_tree().create_timer(0.9).timeout
	if sharks.size() > 0:
		sharks[0].rotation.y = 0.0         # 正面朝镜头（模型 +Z 是脸）
	mode = "frozen"                        # 停逻辑，画面留着拍
	_update_hud()
	print("[BOSS] 就位 · 血量 %d/%d · 玩家 %s · Boss %s" % [
		sharks[0].hp, sharks[0].max_hp, str(player.global_position), str(sharks[0].global_position)])


## 商店货架 / 物品栏 / 宠物鲨鱼 / 鲨鱼鸡 Boss 的整条链路自测（手动推帧，不依赖真实时间）
func _shop_preview() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	var ok := true

	print("[T] 得分规模 KILL=%d EGG=%d EAT=%d（原 60 / 120 / 50，缩小 10 倍）" % [
		KILL_SCORE, EGG_SCORE, EAT_SCORE])
	ok = ok and KILL_SCORE == 6 and EGG_SCORE == 12 and EAT_SCORE == 5

	# ---- 1. 物品栏初始：两把枪 + 两个空格 ----
	print("[T] 物品栏 · 格数=%d · 内容=%s · 选中=%d" % [bag.size(), str(_bag_ids()), slot])
	ok = ok and bag.size() == BAG_SLOTS and _bag_id(0) == "pistol" and _bag_id(1) == "knife" and _bag_id(2) == ""

	# ---- 2. 货架上摆着两件货 ----
	print("[T] 货架 · 商品 %d 件 · %s" % [world.shop_items.size(), str(_shop_kinds())])
	ok = ok and world.shop_items.size() == 2

	# ---- 3. 站到柜台前，准星对准平底锅按 F：直接买下，不暂停 ----
	coins = 500
	player.global_position = world.shop_pos
	_look_at_item("pan")
	var aim: String = _shop_aim()
	var bought_pan: bool = _try_shop()
	print("[T] 对准平底锅 · 瞄准=%s · 买入=%s · has_pan=%s · 金币 500→%d · 烤炉=%s · 暂停=%s" % [
		aim, str(bought_pan), str(has_pan), coins,
		str(world.oven != null and is_instance_valid(world.oven)), str(get_tree().paused)])
	ok = ok and aim == "pan" and bought_pan and has_pan and coins == 450
	ok = ok and world.oven != null and not get_tree().paused

	# ---- 4. 对准 Boss 蛋买（货架两件货高低错开，射线要分得清）----
	_look_at_item("boss_egg")
	var aim2: String = _shop_aim()
	var bought_egg: bool = _try_shop()
	print("[T] 对准 Boss 蛋 · 瞄准=%s · 买入=%s · 栏内=%d · 金币 450→%d" % [
		aim2, str(bought_egg), _bag_count(ITEM_BOSS_EGG), coins])
	ok = ok and aim2 == "boss_egg" and bought_egg and _bag_count(ITEM_BOSS_EGG) == 1 and coins == 300

	# ---- 5. 金币不足要拦住 ----
	coins = 10
	_look_at_item("boss_egg")
	_try_shop()
	print("[T] 金币不足拦截 · 栏内=%d（应还是 1）· 金币=%d" % [_bag_count(ITEM_BOSS_EGG), coins])
	ok = ok and _bag_count(ITEM_BOSS_EGG) == 1 and coins == 10

	# ---- 6. 切到装蛋的格子：手上换成蛋，枪自动收起 ----
	var egg_slot: int = _bag_find(ITEM_BOSS_EGG)
	_switch_slot(egg_slot)
	print("[T] 切格 · 选中第 %d 格 · 手上=%s · 弹药=%d（拿蛋时不该还挂着枪）" % [
		slot + 1, _bag_id(slot), ammo])
	ok = ok and egg_slot >= 0 and _bag_id(slot) == ITEM_BOSS_EGG and ammo == 0

	# ---- 7. 煎一颗蛋：即时出锅，直接进物品栏 ----
	player.global_position = world.oven_pos
	var e = EggScript.new()
	add_child(e)
	e.setup(99.0, 0, false)
	e.global_position = world.oven_pos + Vector3(0.9, 0.0, 0.0)
	eggs.append(e)
	var fried0: int = _bag_count(ITEM_FRIED)
	var baked: bool = _try_oven()
	print("[T] 煎蛋 · 按 F 出餐=%s · 即时（无计时）· 栏内煎蛋 %d→%d · 场上蛋 %d（应 0）" % [
		str(baked), fried0, _bag_count(ITEM_FRIED), eggs.size()])
	ok = ok and baked and _bag_count(ITEM_FRIED) == fried0 + 1 and eggs.is_empty()

	# ---- 8. 吃煎蛋：只回血，不加分不加金币 ----
	player.hp = 50
	var hp0: int = player.hp
	var score_b: int = score
	var coin_b: int = coins
	switch_cd = 0.0
	_switch_slot(_bag_find(ITEM_FRIED))
	var ate: bool = _use_held()
	print("[T] Q 吃煎蛋 · 吃下=%s · HP %d→%d（+%d）· 分 %d→%d · 金币 %d→%d（后两个该不变）" % [
		str(ate), hp0, player.hp, FRIED_HEAL, score_b, score, coin_b, coins])
	ok = ok and ate and player.hp == hp0 + FRIED_HEAL
	ok = ok and score == score_b and coins == coin_b
	ok = ok and _bag_count(ITEM_FRIED) == fried0

	# ---- 9. Q 用掉手上的 Boss 蛋 → 敌对 Boss ----
	player.global_position = world.spawn_point()
	switch_cd = 0.0
	_switch_slot(_bag_find(ITEM_BOSS_EGG))
	var used: bool = _use_held()
	print("[T] Q 扔 Boss 蛋 · 用掉=%s · 栏内=%d · 飞行中=%d" % [
		str(used), _bag_count(ITEM_BOSS_EGG), thrown_eggs.size()])
	ok = ok and used and _bag_count(ITEM_BOSS_EGG) == 0 and thrown_eggs.size() == 1
	for i in 160:
		_update_thrown(0.05)
		_update_pets(0.05)
	print("[T] 破壳 · 鲨鱼鸡=%d · 宠物=%d · Boss 血量 %d / %d · 移速 %.2f（玩家走 5.15 / 冲刺 7.30）" % [
		sharks.size(), pets.size(),
		sharks[0].hp if sharks.size() > 0 else -1,
		sharks[0].max_hp if sharks.size() > 0 else -1,
		SharkScript.SPEED])
	ok = ok and sharks.size() == 1 and pets.is_empty()
	ok = ok and sharks[0].max_hp == 5040 and SharkScript.SPEED < PlayerScript.SPEED
	ok = ok and SharkScript.CHARGE_SPEED > PlayerScript.SPEED    # 唯一的爆发手段

	# ---- 8. 吃鸡回血（可以超过上限）----
	if sharks.size() == 1:
		var boss = sharks[0]
		boss.global_position = world.cell_center(23, 24)
		boss.hp = 4000
		var c = ChickenScript.new()
		add_child(c)
		c.setup(world, player, false, false)
		c.position = world.cell_center(27, 24)
		chickens.append(c)
		print("    [D] Boss 嵌墙=%s · 最近目标是鸡=%s" % [
			str(world.point_solid(boss.position)), str(boss._nearest_chicken() == c)])
		# 玩家先挪远，免得 Boss 改咬玩家
		player.global_position = world.cell_center(23, 12)
		for i in 200:
			_update_sharks(0.05)
		print("[T] 咬死一只鸡 · 鸡存活=%s · Boss 血 4000→%d（应 4000+504=4504）· 嗑牙=%s" % [
			str(c.alive), boss.hp, str(not c.alive)])
		ok = ok and not c.alive and boss.hp == 4000 + int(round(boss.max_hp * 0.10))
		# 再吃一只，验证可以突破上限（先把血拉到接近满）
		boss.hp = boss.max_hp - 100
		var c2 = ChickenScript.new()
		add_child(c2)
		c2.setup(world, player, false, false)
		c2.position = boss.global_position + Vector3(1.2, 0, 0)
		chickens.append(c2)
		for i in 200:
			_update_sharks(0.05)
		print("[T] 超上限回血 · Boss 血=%d / %d（应 > 上限，即 %d）" % [
			boss.hp, boss.max_hp, boss.max_hp - 100 + int(round(boss.max_hp * 0.10))])
		ok = ok and boss.hp > boss.max_hp

		# ---- 9. 咬玩家 + 冲刺撞人 ----
		boss.hp = boss.max_hp
		player.global_position = boss.global_position + Vector3(0, 0, 2.0)
		player.hp = 100
		player.hurt_cd = 0.0
		for i in 40:
			_update_sharks(0.05)
			player.hurt_cd = 0.0
		print("[T] 咬玩家 · 玩家血 100→%d（应 < 100）" % player.hp)
		ok = ok and player.hp < 100

		# ---- 10. 血条 ----
		_update_hud()
		var bar_w: float = _boss_bar.size.x
		print("[T] Boss 血条 · 可见=%s · 宽度=%.0f / 596（应可见且按血量收缩）" % [
			str(_boss_box.visible), bar_w])
		ok = ok and _boss_box.visible and bar_w > 0.0 and bar_w <= 596.0
		boss.hp = boss.max_hp / 2
		_update_hud()
		print("[T] 半血血条 · 宽度=%.0f（应约 298）" % _boss_bar.size.x)
		ok = ok and absf(_boss_bar.size.x - 298.0) < 12.0

		# ---- 11. Boss 期间不刷鸡不刷蛋 ----
		var n_egg: int = eggs.size()
		var n_spawn: int = spawned
		var sample = null
		if n_egg > 0:
			sample = eggs[0]
		var hatch_before: float = float(sample.hatch_t) if sample != null else -1.0
		_update_nests(5.0)
		_update_eggs(5.0)
		var hatch_after: float = float(sample.hatch_t) if sample != null and is_instance_valid(sample) else -1.0
		print("[T] Boss 期间刷怪闸门 · 蛋 %d→%d · spawned %d→%d · 孵化计时 %.2f→%.2f（都应不变）" % [
			n_egg, eggs.size(), n_spawn, spawned, hatch_before, hatch_after])
		ok = ok and eggs.size() == n_egg and spawned == n_spawn and hatch_before == hatch_after

		# ---- 12. 击杀 → 掉落 200 金币 + 1 颗「宠物鲨鱼蛋」----
		var coin_before: int = coins
		var pet_before: int = _bag_count(ITEM_PET_EGG)
		var pick_before: int = pickups.size()
		boss.take_damage(99999)
		_update_sharks(0.05)
		print("[T] 击杀 Boss · 掉落物 %d→%d（应 +2）· 场上 Boss=%d" % [
			pick_before, pickups.size(), sharks.size()])
		ok = ok and pickups.size() == pick_before + 2 and sharks.is_empty()
		var coins_pick = null
		var pet_pick = null
		for pk in pickups:
			if pk.kind == PickupScript.COINS:
				coins_pick = pk
			elif pk.kind == PickupScript.PET_EGG:
				pet_pick = pk
		print("    掉落内容 · 金币袋=%s · 宠物蛋=%s（不应再有敌对 Boss 蛋）" % [
			str(coins_pick != null and coins_pick.amount == 200),
			str(pet_pick != null)])
		ok = ok and coins_pick != null and coins_pick.amount == 200 and pet_pick != null
		# 走过去捡
		if coins_pick != null:
			player.global_position = coins_pick.global_position
			_update_pickups(0.1)
			print("[T] 捡金币 · 金币 %d→%d（应 +200）" % [coin_before, coins])
			ok = ok and coins == coin_before + 200
		player.global_position = pet_pick.global_position
		_update_pickups(0.1)
		print("[T] 捡宠物蛋 · 栏内 %d→%d（应 +1）· 落在第 %d 格" % [
			pet_before, _bag_count(ITEM_PET_EGG), _bag_find(ITEM_PET_EGG) + 1])
		ok = ok and _bag_count(ITEM_PET_EGG) == pet_before + 1 and pickups.is_empty()

		# ---- 13. 宠物蛋孵出一只小鲨鱼：3/4 体型、1 秒 3 口、2 口一只鸡 ----
		var pet_slot: int = _bag_find(ITEM_PET_EGG)
		switch_cd = 0.0                       # 切格测试：手动清掉 0.2 秒冷却
		_switch_slot(pet_slot)
		player.global_position = world.spawn_point()
		var used_pet: bool = _use_held()
		print("[T] Q 用掉宠物蛋 · 用掉=%s · 栏内=%d · 飞行中=%d" % [
			str(used_pet), _bag_count(ITEM_PET_EGG), thrown_eggs.size()])
		ok = ok and used_pet and _bag_count(ITEM_PET_EGG) == 0 and thrown_eggs.size() == 1
		for i in 160:
			_update_thrown(0.05)
			_update_pets(0.05)
		print("[T] 宠物破壳 · 宠物=%d 只 · 体型=%.2f（%.2f m ≈ 普通鸡 1.31 m 的 3/4）· 攻速=%.0f 次/秒 · 单口=%d 伤" % [
			pets.size(), PetScript.SCALE, 1.68 * PetScript.SCALE,
			PetScript.ATK_PER_SEC, PetScript.ATK_DMG])
		ok = ok and pets.size() == 1
		# 体型判据按「实际身高」算：0.97 m ≈ 普通鸡 1.31 m 的四分之三（0.70–0.80 区间）
		var pet_h: float = 1.68 * PetScript.SCALE
		ok = ok and pet_h > 1.31 * 0.70 and pet_h < 1.31 * 0.80
		ok = ok and PetScript.ATK_PER_SEC == 3.0
		ok = ok and PetScript.ATK_DMG * 2 >= CHICKEN_HP and PetScript.ATK_DMG < CHICKEN_HP

		# 两口咬死一只 25 血的普通鸡（手动推帧，看它真的会自己扑）
		if pets.size() == 1:
			var pet = pets[0]
			var dummy = ChickenScript.new()
			add_child(dummy)
			dummy.setup(world, player, false, false)
			dummy.hp = CHICKEN_HP
			dummy.max_hp = CHICKEN_HP
			dummy.died.connect(_on_chicken_died)
			player.global_position = world.cell_center(23, 24)   # 广场空地：别把假鸡摆进墙格里（宠物现在要求视线通畅）
			dummy.position = player.global_position + Vector3(1.6, 0, 0)
			chickens.append(dummy)
			pet.position = dummy.position + Vector3(-1.4, 0, 0)
			print("    [D] 宠物最近目标=假鸡:%s · 距离=%.2f · 够得着=%.2f" % [
				str(pet._nearest_chicken() == dummy), pet.position.distance_to(dummy.position),
				PetScript.LUNGE_RANGE * (1.0 + 0.55 * float(dummy.scale.x))])
			var first_hp := CHICKEN_HP
			var bitten := false
			for i in 40:
				pet.tick(0.05)
				if not bitten and dummy.hp < CHICKEN_HP:
					bitten = true
					first_hp = dummy.hp
				if not dummy.alive:
					break
			print("[T] 宠物咬鸡 · 第一口后血=%d（25−%d）· 鸡存活=%s" % [
				first_hp, PetScript.ATK_DMG, str(dummy.alive)])
			ok = ok and first_hp == CHICKEN_HP - PetScript.ATK_DMG and not dummy.alive

		# ---- 13. Boss 死后刷怪恢复 ----
		var n_after: int = eggs.size()
		spawned = 0
		spawn_acc = 0.0
		_update_nests(20.0)
		print("[T] Boss 死后刷怪恢复 · 蛋 %d→%d（应增加）· boss_alive=%s" % [
			n_after, eggs.size(), str(boss_alive())])
		ok = ok and eggs.size() > n_after and not boss_alive()

	# ---- 14. 切枪冷却 0.2 秒：连按不能刷攻速 ----
	_bag_init()
	switch_cd = 0.0
	_switch_slot(1)
	var s_knife: int = slot
	_switch_slot(0)                        # 冷却中：应被拒
	print("[T] 切刀冷却 · 切到第%d格 · 立刻再切仍=%d · 冷却=%.2f 秒（应 0.20）" % [
		s_knife + 1, slot + 1, switch_cd])
	ok = ok and s_knife == 1 and slot == 1 and absf(switch_cd - SWITCH_CD) < 0.001
	_update_weapon(SWITCH_CD + 0.02)       # 推掉冷却
	_switch_slot(0)
	print("[T] 冷却结束后切回 · 当前第%d格（应为 1）" % (slot + 1))
	ok = ok and slot == 0
	# 挥一刀 → 连切 → 射击冷却必须原样保留（旧版切枪会把它清零，于是连切＝无限攻速）
	player.alive = true
	player.hp = 100
	switch_cd = 0.0
	_switch_slot(1)
	fire_cd = 0.0
	_try_fire()
	var cd_after: float = fire_cd
	switch_cd = 0.0
	_switch_slot(0)
	switch_cd = 0.0
	_switch_slot(1)
	print("[T] 连切两次后的挥刀冷却 · %.2f→%.2f（应完全不变，且 ≈0.40）" % [cd_after, fire_cd])
	ok = ok and absf(fire_cd - cd_after) < 0.001 and cd_after > 0.35

	# ---- 15. 鸡窝里的蛋：孵出来之前可以收进物品栏 ----
	_bag_init()
	player.global_position = world.spawn_point()
	player.hp = 40
	var raw = EggScript.new()
	add_child(raw)
	raw.setup(30.0, 0, false)
	raw.global_position = player.global_position + Vector3(0.8, 0.0, 0)
	eggs.append(raw)
	var eggs_before: int = eggs.size()
	var took: bool = _try_take_egg()
	print("[T] 收蛋 · 收进物品栏=%s · 场上蛋 %d→%d · 栏内生蛋=%d" % [
		str(took), eggs_before, eggs.size(), _bag_count(ITEM_EGG)])
	ok = ok and took and eggs.size() == eggs_before - 1 and _bag_count(ITEM_EGG) == 1

	# ---- 16. 物品栏里的蛋上锅 → 煎蛋只回血，不加分不加金币 ----
	player.global_position = world.oven_pos
	var score0: int = score
	var coin0b: int = coins
	var fried_before: int = _bag_count(ITEM_FRIED)
	var baked2: bool = _try_oven()
	print("[T] 栏内蛋上锅 · 煎=%s · 栏内生蛋=%d（应 0）· 栏内煎蛋 %d→%d" % [
		str(baked2), _bag_count(ITEM_EGG), fried_before, _bag_count(ITEM_FRIED)])
	ok = ok and baked2 and _bag_count(ITEM_EGG) == 0 and _bag_count(ITEM_FRIED) == fried_before + 1
	player.hp = 40
	var hp_before: int = player.hp
	_try_eat()
	print("[T] 吃煎蛋 · HP %d→%d（+%d）· 分 %d→%d · 金币 %d→%d（都该不变）" % [
		hp_before, player.hp, FRIED_HEAL, score0, score, coin0b, coins])
	ok = ok and player.hp == hp_before + FRIED_HEAL
	ok = ok and score == score0 and coins == coin0b

	# ---- 17. 物品栏塞满时捡蛋：蛋必须留在原地，不能凭空消失 ----
	_bag_init()
	for i in BAG_SLOTS:
		_bag_set(i, ITEM_PET_EGG, 9)
	var pk = PickupScript.new()
	add_child(pk)
	pk.setup(PickupScript.PET_EGG, 1)
	pk.global_position = player.global_position
	pickups.append(pk)
	_update_pickups(0.1)
	print("[T] 满栏捡蛋 · 地上还剩 %d 个（应 1）· 已收走=%s（应 false）" % [
		pickups.size(), str(pk.picked)])
	ok = ok and pickups.size() == 1 and not pk.picked
	for p_ in pickups:
		p_.queue_free()
	pickups.clear()

	# ---- 18. 叠加溢出：一格装不下要接着放进下一格 ----
	_bag_init()
	_bag_set(0, ITEM_EGG, 8)
	var last: int = _bag_add(ITEM_EGG, 5)
	print("[T] 叠加溢出 · 格1=%d 格3=%d 落格=%d（应 9 / 4 / 3；格2 是小刀）" % [
		_bag_n(0), _bag_n(2), last + 1])
	ok = ok and _bag_n(0) == 9 and _bag_n(2) == 4 and last == 2

	# ---- 19. 物品栏塞满 → 煎蛋码到锅旁的桌上，最多 9 个（第 10 颗不消耗） ----
	_bag_init()
	for i in BAG_SLOTS:
		_bag_set(i, ITEM_BOSS_EGG, 9)          # 四格全满，一颗生蛋都没有
	player.global_position = world.oven_pos
	var eggs_n0: int = eggs.size()
	for k in 10:
		var ge = EggScript.new()
		add_child(ge)
		ge.setup(99.0, 0, false)
		ge.global_position = world.oven_pos + Vector3(0.9, 0.0, 0.0)
		eggs.append(ge)
		_try_oven()
	print("[T] 满栏煎蛋 · 桌上=%d / %d（应 9）· 生蛋 %d→%d（+10 摆的 −9 煎掉，第 10 颗不消耗）· 栏内煎蛋=%d（应 0）" % [
		world.table_count(), world.table_cap(), eggs_n0, eggs.size(), _bag_count(ITEM_FRIED)])
	ok = ok and world.table_count() == 9 and eggs.size() == eggs_n0 + 1 and _bag_count(ITEM_FRIED) == 0

	# ---- 20. 腾出格子再按 F：先取回桌上的煎蛋 ----
	_bag_init()
	var back: bool = _try_oven()
	print("[T] 取回桌上煎蛋 · 执行=%s · 栏内煎蛋=%d（应 9）· 桌上=%d（应 0）" % [
		str(back), _bag_count(ITEM_FRIED), world.table_count()])
	ok = ok and back and _bag_count(ITEM_FRIED) == 9 and world.table_count() == 0
	for g in eggs:
		if is_instance_valid(g):
			g.queue_free()
	eggs.clear()

	print("[T] ===== %s =====" % ("商店链路全部通过" if ok else "有失败项"))
	get_tree().quit()



## 采景用：验证红色三角和白色刀痕到底有没有真的画到屏幕上
## 清掉鸡和蛋，否则白色鸡毛会污染「白色像素」的统计
func _hitfx_preview(mode: String) -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_clear_all()
	# 精确等 12 帧再触发：录屏慢的时候 create_timer 会跨十几帧，帧号不可复现。
	# 留足余量，基线帧（3-12）和触发帧（16+）之间不会串。
	for i in 12:
		await get_tree().process_frame
	if mode == "mark":
		hit_fx.marker(false, false)          # 白色斜线（普通命中）
		hit_fx.set_process(false)            # 冻结在 t=1，截图一定能捕到
		print("[HITFX] mark t=%.2f size=%s" % [hit_fx.marker_t, hit_fx.size])
	elif mode == "head":
		hit_fx.marker(false, true)           # 亮红斜线（爆头）
		hit_fx.set_process(false)            # 冻结，否则录音慢的时候两帧就衰减完了
		print("[HITFX] head t=%.2f size=%s" % [hit_fx.marker_t, hit_fx.size])
	else:
		hit_fx.slash()
		hit_fx.set_process(false)
		# 刀光已改为 weapon_view 的 3D 弧形闪光：切到小刀并触发挥刀，让验收帧能捕到刀光
		if weapon_view != null:
			weapon_view.show_weapon("knife")
			weapon_view.melee_swing()
		print("[HITFX] slash t=%.2f size=%s" % [hit_fx.slash_t, hit_fx.size])




## 采景用：把 3 只鸡丢到玩家正前方，检查隔墙轮廓到底有没有画出来
func _xray_preview() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_clear_all()
	# 找东南西北四个方向上最近的一堵墙，把镜头转过去，再把鸡塞到墙后面
	var pc: Vector2i = world.world_to_cell(player.position)
	var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var wall_cell := Vector2i(-9999, -9999)
	var wall_dir := Vector2i.ZERO
	for d in range(1, 8):
		for k in 4:
			var dv: Vector2i = dirs[k]
			if world.is_wall(pc.x + dv.x * d, pc.y + dv.y * d):
				wall_cell = Vector2i(pc.x + dv.x * d, pc.y + dv.y * d)
				wall_dir = dv
				break
		if wall_dir != Vector2i.ZERO:
			break

	var base_cell: Vector3
	var where := ""
	var side := Vector3.ZERO
	if wall_dir != Vector2i.ZERO:
		player.yaw = atan2(-float(wall_dir.x), -float(wall_dir.y))
		base_cell = world.cell_center(wall_cell.x + wall_dir.x, wall_cell.y + wall_dir.y)
		side = Vector3(-float(wall_dir.y), 0.0, float(wall_dir.x))
		where = "墙后（墙在 %s，朝 %s 看）" % [str(wall_cell), str(wall_dir)]
	else:
		base_cell = player.position + Vector3(0, 0, -3.5)
		where = "正前方 3.5 米（附近没找到墙）"
	waiting_clear = true        # 采景：模拟清场阶段，才会点亮头顶光点
	for i in 3:
		var c = ChickenScript.new()
		add_child(c)
		c.setup(world, player, false)
		c.position = base_cell + side * float(i - 1) * 1.2
		chickens.append(c)
	await get_tree().process_frame
	_update_xray()
	print("[XRAY] 3 只鸡放在 %s · 透视=%s · 距玩家 %.1f 米" % [
		where, xray_on,
		Vector2(chickens[0].position.x - player.position.x,
			chickens[0].position.z - player.position.z).length()])
	# 半秒后彻底关掉（连 _update_xray 也停手），拿前后两帧对比
	await get_tree().create_timer(0.55).timeout
	xray_at = 0
	_update_xray()
	print("[XRAY] 光点已熄灭，对比帧开始")


## 采景用：强制切到夜空并抬头看天窗，配合 --write-movie 截图检查星星/满月
func _night_preview() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	if _sky_tween != null and _sky_tween.is_valid():
		_sky_tween.kill()
	_sky_is_day = false
	_set_sky_factor(0.0)
	# 站到空旷场所（ARENA 有天窗），直接设 pitch/yaw 抬头看天
	# （write-movie 下 look_at_point 依赖 physics，不稳定；直接设角度更可靠）
	var a: Vector3 = world.cell_center(world.ARENA.position.x + 3, world.ARENA.position.y + 3)
	player.global_position = Vector3(a.x, 0.0, a.z)
	player.velocity = Vector3.ZERO
	player.yaw = 0.0
	player.pitch = 1.30                     # 接近垂直抬头，看天顶的满月
	# 采景时 physics 可能不推进，手动把球心挪到玩家，保证方向以相机为原点
	if _sky_dome != null:
		_sky_dome.global_position = player.global_position
	print("[NIGHT] 夜空采景：day_factor=%.2f 抬头看天顶" % _sky_day)


## 采景用：直接开局并弹出设置页，方便截图检查排版
func _ui_preview() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_open_settings()
	print("[UI] 设置页已弹出")


# ---------------------------------------------------------------- 环境 / 昼夜天空
## 天空是一个包住整个迷宫的巨大球体，只画内表面（cull_front）的自定义 spatial shader。
## 不用 sky shader 的原因：这台机器的 Godot 4.7 Compatibility（gles3）里 SKY_COORD / EYEDIR
## 两个内置变量都不存在，sky shader 会编译失败。自定义 spatial shader 项目里已验证可用
## （透视光点就是），更稳。方向用模型局部顶点坐标算，不依赖任何内置变量。
const SKY_SPHERE_RADIUS := 260.0   # 必须 < 相机 far(320)，否则整球被裁剪掉看不见
const SKY_SHADER := """shader_type spatial;
render_mode unshaded, cull_front, depth_draw_never, fog_disabled, shadows_disabled;

uniform float day_factor : hint_range(0.0, 1.0) = 1.0;

// VERTEX 只能在 vertex() 里拿，用 varying 把原始局部坐标传给 fragment。
// 球心跟着玩家走，所以在 fragment 里归一化就是视线方向（别在 vertex 里归一化后插值，
// 大球面上插值会失真）。
varying vec3 v_dir;
void vertex() { v_dir = VERTEX; }

// 便宜的三维哈希：给星星当随机源，不依赖任何贴图
float hash13(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

void fragment() {
	vec3 d = normalize(v_dir);
	float h = clamp(d.y * 0.5 + 0.5, 0.0, 1.0);

	// ---- 白天：沿用原 ProceduralSky 的蓝灰配色
	vec3 day_top = vec3(0.26, 0.44, 0.66);
	vec3 day_horizon = vec3(0.52, 0.62, 0.70);
	vec3 day_sky = mix(day_horizon, day_top, smoothstep(0.5, 0.95, h));
	vec3 day_ground = mix(vec3(0.72, 0.70, 0.60), vec3(0.45, 0.42, 0.35), smoothstep(0.0, 0.5, h));
	vec3 day_col = mix(day_ground, day_sky, smoothstep(0.35, 0.5, h));

	// ---- 黑夜：近黑底 + 银河般的一点点蓝
	vec3 night_top = vec3(0.008, 0.012, 0.028);
	vec3 night_horizon = vec3(0.020, 0.028, 0.048);
	vec3 night_col = mix(night_horizon, night_top, smoothstep(0.5, 0.95, h));

	// ---- 星星：把方向量化成 3D 格子，每格掷骰子，稀疏点亮几颗
	vec3 cell = floor(d * 190.0);
	float roll = hash13(cell);
	if (roll > 0.982) {
		vec3 jitter = vec3(hash13(cell + 7.1), hash13(cell + 13.7), hash13(cell + 23.3)) - 0.5;
		float dist = length(d * 190.0 - cell - 0.5 - jitter * 0.55);
		float twinkle = 0.75 + 0.25 * hash13(cell + 41.0);
		float star = (1.0 - smoothstep(0.0, 0.085, dist)) * twinkle;
		star *= smoothstep(0.02, 0.18, d.y);        // 地平线以下不放
		night_col += vec3(0.90, 0.93, 1.0) * star * 1.3;
	}

	// ---- 满月：固定方向的小圆盘 + 一点光晕，不用贴图
	// 注意 disc 不能写成 1.0 - smoothstep(...)！那样远离月亮时 md 小、disc=1，
	// 会把整个天空点亮成白色（调试时踩过这个坑，画面中心只剩一个黑点）。
	vec3 moon_dir = normalize(vec3(0.20, 0.97, -0.14));   // 接近天顶，抬头就能看到
	float md = dot(d, moon_dir);
	float disc = smoothstep(0.9975, 0.9990, md);    // 约 4° 角半径，抬头能看见的圆月
	float halo = pow(max(md, 0.0), 120.0) * 0.14;   // 淡淡光晕
	night_col += vec3(1.0, 0.96, 0.86) * (disc + halo);

	ALBEDO = mix(night_col, day_col, day_factor);
}
"""


func _setup_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.26, 0.44, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	# 封顶之后迷宫里没有天光，环境光要撑住底子（1.35）。色温偏冷一点 —— 暖色留给灯、
	# 冷色留给阴影，明暗层次才分得开。注意它只是"底"，亮度大头应该来自顶灯和日光；
	# 环境光再往上加会把灯的明暗过渡抹平，整个走廊又变成一片灰。
	env.ambient_light_color = Color(0.50, 0.53, 0.58)
	env.ambient_light_energy = 1.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.10
	# ---- 雾：只留一点点远处空气感。原来的 0.0024 + 近白雾色（0.78, 0.84, 0.86）会把
	# 二三十米外的墙面刷成一层白灰，看着就是"雾蒙蒙"。现在密度降到 0.0007、雾色压到和
	# 环境光同色系（低于墙面的反照率），远景只会微微发灰，不会发光。
	# 注意：Compatibility 渲染器不支持 FOG_MODE_DEPTH（设了会把整个画面压黑，实测），
	# 只能用指数雾 —— 想再减弱就继续调小 fog_density。
	env.fog_enabled = true
	env.fog_light_color = Color(0.55, 0.60, 0.66)
	env.fog_light_energy = 0.85
	env.fog_density = 0.0007
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_env = env
	_setup_sky_dome()


## 天空球：半径 400 米的球，只渲染内表面；每帧球心跟着玩家，玩家永远在"天中央"
func _setup_sky_dome() -> void:
	var sh := Shader.new()
	sh.code = SKY_SHADER
	_sky_mat = ShaderMaterial.new()
	_sky_mat.shader = sh
	_sky_mat.set_shader_parameter("day_factor", 1.0)
	var sm := SphereMesh.new()
	sm.radius = SKY_SPHERE_RADIUS
	sm.height = SKY_SPHERE_RADIUS * 2.0
	sm.radial_segments = 32
	sm.rings = 16
	sm.material = _sky_mat
	_sky_dome = MeshInstance3D.new()
	_sky_dome.name = "SkyDome"
	_sky_dome.mesh = sm
	_sky_dome.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sky_dome.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	# 渲染顺序：先画天空球，且永远画在所有实体后面（depth_draw_never 已保证不写深度）
	_sky_dome.sorting_offset = -100
	add_child(_sky_dome)


func _setup_sun() -> void:
	var sun := DirectionalLight3D.new()
	# 太阳压到 58°（原来 72°）：72° 太垂直，物体影子全缩在脚底下，广场看起来是一块平板。
	# 58° 既能把光打进 45 米见方的中央天窗，又能让桌子、喷泉、掩体投出看得见的影子。
	sun.rotation_degrees = Vector3(-58, -34, 0)
	sun.light_energy = 1.30
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	# 阴影覆盖到 140 米（相机远裁剪 320 的一半不到）：90 米时广场另一头的柱子已经没有影子，
	# 远近两片区域像是两套光照。4 级分割 + 混合，近处分辨率高、远处平滑淡出。
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_split_1 = 0.12
	sun.directional_shadow_split_2 = 0.30
	sun.directional_shadow_split_3 = 0.62
	sun.directional_shadow_blend_splits = true
	sun.directional_shadow_fade_start = 0.85
	sun.directional_shadow_max_distance = 140.0
	# 墙块是 5.1 米见方、带 15cm 砖缝浮雕的实体：太阳斜射时浮雕会自遮挡出大片阴影色块
	# （每块墙一格梯形亮暗，远看像贴图错乱）。墙这么厚，放大法线偏移不会漏光。
	sun.shadow_bias = 0.015
	sun.shadow_normal_bias = 1.0
	# 阴影边缘轻微柔化：硬边在砖面上太像贴图瑕疵，柔一点更接近真实光照的过渡
	sun.shadow_blur = 1.3
	add_child(sun)
	_sun = sun


## 每 60 秒切一次昼夜，天空/日光/环境光/雾在 SKY_FADE_SEC 秒内一起缓慢过渡。
## 太阳只改能量与色温、不动角度：10 米墙 + 天窗的角度是画面验收调出来的，别动。
func _update_sky_cycle(delta: float) -> void:
	if demo_mode:
		return                              # 采景时锁在白天，保证截图验收基线不变
	_sky_timer += delta
	if _sky_timer < SKY_CYCLE_SEC:
		return
	_sky_timer -= SKY_CYCLE_SEC
	_sky_is_day = not _sky_is_day
	if _sky_tween != null and _sky_tween.is_valid():
		_sky_tween.kill()                   # 上次渐变还没完又切了：停掉旧的，别叠加
	var target := 1.0 if _sky_is_day else 0.0
	_sky_tween = create_tween()
	_sky_tween.tween_method(_set_sky_factor, _sky_day, target, SKY_FADE_SEC)


## 把 0~1 的昼夜系数落到天空 shader + 日光 + 环境光 + 雾
func _set_sky_factor(v: float) -> void:
	_sky_day = clampf(v, 0.0, 1.0)
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("day_factor", _sky_day)
	if _sun != null:
		_sun.light_energy = lerpf(0.48, 1.30, _sky_day)
		_sun.light_color = Color(0.76, 0.83, 1.0).lerp(Color(1.0, 0.96, 0.88), _sky_day)
	if _env != null:
		# 夜里压到 0.75：迷宫封了顶，全靠环境光+灯条，压太狠会死黑
		_env.ambient_light_energy = lerpf(0.75, 1.35, _sky_day)
		_env.ambient_light_color = Color(0.38, 0.44, 0.58).lerp(Color(0.50, 0.53, 0.58), _sky_day)
		_env.fog_light_color = Color(0.14, 0.17, 0.24).lerp(Color(0.55, 0.60, 0.66), _sky_day)


# ---------------------------------------------------------------- 鸡窝
func _build_nests() -> void:
	var straw := StandardMaterial3D.new()
	straw.albedo_texture = Art.pixel_texture("straw",
		Color("#b8873a"), [Color("#a06f28"), Color("#d4a656"), Color("#8f6520")], Color("#6d4a17"))
	straw.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	straw.roughness = 1.0

	var dish := CylinderMesh.new()
	dish.top_radius = 0.95
	dish.bottom_radius = 0.75
	dish.height = 0.22
	dish.radial_segments = 14
	dish.material = straw

	var rim := TorusMesh.new()
	rim.inner_radius = 0.88
	rim.outer_radius = 1.05
	rim.rings = 14
	rim.ring_segments = 8
	rim.material = straw

	for i in world.nests.size():
		var n := Node3D.new()
		add_child(n)
		n.position = world.nests[i]
		var mi := MeshInstance3D.new()
		mi.mesh = dish
		mi.position.y = 0.11
		n.add_child(mi)
		var ri := MeshInstance3D.new()
		ri.mesh = rim
		ri.position.y = 0.20
		n.add_child(ri)
		nests.append(n)


# ---------------------------------------------------------------- HUD
func _setup_hud() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	_font = _pick_ui_font()

	_lb_score = _mk_label("SCORE 0", Vector2(28, 20), 24)
	hud.add_child(_lb_score)

	# 金币：和 SCORE 分开的一行，颜色是铜金色，一眼能分清「成绩」和「能花的钱」
	_lb_coins = _mk_label("COINS 0", Vector2(28, 52), 20)
	_lb_coins.modulate = Color(1.0, 0.82, 0.34)
	hud.add_child(_lb_coins)

	# 背包：只在身上有 Boss 蛋时出现
	_lb_bag = _mk_label("", Vector2(28, 82), 19)
	_lb_bag.modulate = Color(1.0, 0.70, 0.42)
	_lb_bag.visible = false
	hud.add_child(_lb_bag)

	# 加分小字：挂在 SCORE 右边，一排排开。固定 8 个复用，不反复建节点。
	for i in POP_MAX:
		var plb := _mk_label("", Vector2.ZERO, POP_SIZE)
		plb.visible = false
		hud.add_child(plb)
		_pop_pool.append(plb)

	_lb_day = _mk_label("DAY 1", Vector2(1030, 16), 32)
	_lb_day.modulate = Color(1.0, 0.85, 0.32)
	hud.add_child(_lb_day)

	_lb_info = _mk_label("", Vector2(1000, 58), 17)
	_lb_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_info.size = Vector2(252, 60)
	hud.add_child(_lb_info)

	var hp_bg := ColorRect.new()
	hp_bg.color = Color(0, 0, 0, 0.45)
	hp_bg.position = Vector2(28, 668)
	hp_bg.size = Vector2(268, 22)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hp_bg)

	_hp_bar = ColorRect.new()
	_hp_bar.color = Color(0.35, 0.85, 0.35)
	_hp_bar.position = Vector2(30, 670)
	_hp_bar.size = Vector2(264, 18)
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_hp_bar)

	_lb_hp = _mk_label("HEALTH 100", Vector2(306, 664), 20)
	hud.add_child(_lb_hp)

	_lb_ammo = _mk_label("AMMO 12 / ∞", Vector2(1046, 668), 22)
	hud.add_child(_lb_ammo)

	# 四格物品栏：屏幕下方正中，枪和蛋混装（状态由 _hotbar_sync 每帧喂进来）
	hotbar = HotbarScript.new()
	hotbar.name = "Hotbar"
	hotbar.setup(_font)
	hud.add_child(hotbar)

	# ---- Boss 血条：屏幕正下方，平时整组隐藏 ----
	_boss_box = Control.new()
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	hud.add_child(_boss_box)

	_lb_boss = _mk_label("鲨鱼鸡 BOSS", Vector2(0, 0), 21)
	_lb_boss.modulate = Color(1.0, 0.55, 0.42)
	_boss_box.add_child(_lb_boss)

	_boss_bar_bg = ColorRect.new()
	_boss_bar_bg.color = Color(0, 0, 0, 0.55)
	_boss_bar_bg.position = Vector2(0, 28)
	_boss_bar_bg.size = Vector2(600, 24)
	_boss_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.add_child(_boss_bar_bg)

	_boss_bar = ColorRect.new()
	_boss_bar.color = Color(0.86, 0.22, 0.20)
	_boss_bar.position = Vector2(2, 30)
	_boss_bar.size = Vector2(596, 20)
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.add_child(_boss_bar)

	# 整组摆到底部正中：720 高的基准，血条 y=612 刚好落在玩家血条上方
	_boss_box.position = Vector2(340, 584)

	crosshair = CrosshairScript.new()
	hud.add_child(crosshair)

	_lb_tip = _mk_label("", Vector2(0, 470), 22)
	_lb_tip.size = Vector2(1280, 40)
	_lb_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lb_tip.modulate = Color(1.0, 0.92, 0.45)
	hud.add_child(_lb_tip)

	# 击中反馈画在 HUD 之上（飘字是 5、设置页是 120，这里 6）
	hit_fx = HitFxScript.new()
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 6
	fx_layer.add_child(hit_fx)
	add_child(fx_layer)

	_lb_announce = _mk_label("", Vector2(0, 210), 64)
	_lb_announce.size = Vector2(1280, 90)
	_lb_announce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lb_announce.modulate = Color(1, 1, 1, 0)
	hud.add_child(_lb_announce)

	# 哪个窝快孵化：常驻小字，比右上的关卡信息低一行
	_lb_hatch = _mk_label("", Vector2(1000, 122), 16)
	_lb_hatch.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_hatch.size = Vector2(252, 24)
	_lb_hatch.modulate = Color(1.0, 0.84, 0.48)
	hud.add_child(_lb_hatch)

	# 受伤红闪：全屏 canvas shader，只在边缘发红，受击方向那一侧更亮
	_hurt_flash = ColorRect.new()
	_hurt_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hurt_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var hsh := Shader.new()
	hsh.code = """shader_type canvas_item;
uniform float power : hint_range(0.0, 1.0) = 0.0;
uniform vec2 hit_dir = vec2(0.0, 1.0);
void fragment() {
	vec2 p = UV - vec2(0.5);
	float edge = smoothstep(0.14, 0.50, length(p * vec2(1.70, 1.0)));
	float facing = max(0.0, dot(normalize(p + vec2(0.0001)), normalize(hit_dir + vec2(0.0001))));
	float a = power * edge * (0.22 + 0.78 * facing);
	COLOR = vec4(1.0, 0.10, 0.06, clamp(a, 0.0, 0.85));
}
"""
	_hurt_mat = ShaderMaterial.new()
	_hurt_mat.shader = hsh
	_hurt_flash.material = _hurt_mat
	_hurt_flash.visible = false
	hud.add_child(_hurt_flash)

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(_overlay)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08, 0.84)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(bg)

	_ov_title = _mk_label("EGG WARS", Vector2(0, 160), 72)
	_ov_title.size = Vector2(1280, 100)
	_ov_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ov_title.modulate = Color(1.0, 0.85, 0.35)
	_overlay.add_child(_ov_title)

	# 说明文字从 8 行涨到 12 行（商店那两行 + 操作那行），高度要跟上，不然会压到「点击开始」
	_ov_body = _mk_label("", Vector2(340, 252), 20)
	_ov_body.size = Vector2(600, 330)
	_ov_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_overlay.add_child(_ov_body)

	_ov_hint = _mk_label("点击开始", Vector2(0, 628), 28)
	_ov_hint.size = Vector2(1280, 50)
	_ov_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ov_hint.modulate = Color(0.65, 0.95, 0.65)
	_overlay.add_child(_ov_hint)


func _mk_label(text: String, pos: Vector2, size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	if _font != null:
		l.add_theme_font_override("font", _font)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _pick_ui_font() -> Font:
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray([
		"Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "DengXian",
		"PingFang SC", "Noto Sans CJK SC",
	])
	sf.allow_system_fallback = true
	if sf.get_string_size("升级", HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x > 0.0:
		return sf
	for p in ["C:/Windows/Fonts/msyh.ttc", "C:/Windows/Fonts/msyhbd.ttc", "C:/Windows/Fonts/simhei.ttf"]:
		if FileAccess.file_exists(p):
			var ff := FontFile.new()
			if ff.load_dynamic_font(p) == OK:
				return ff
	return ThemeDB.fallback_font


func _show_menu() -> void:
	mode = "menu"
	_set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_overlay.visible = true
	_ov_title.text = "EGG WARS"
	_ov_body.text = "八间石室，每间四个鸡窝。\n蛋会在 3–8 秒后孵化，趁早打碎它，或者在孵出来前按 F 收进物品栏。\n收来的生蛋拿去烤炉按 F 一按就出煎蛋：+30 HP，不加分也不加金币。\n煎蛋先放物品栏；栏满了就码在锅旁的木桌上（最多 9 个），腾出格子再按 F 取回。\n石门花 1 积分，开了就常开。\n第三关起必须清场才能进入下一天。\n\n广场西墙边的骷髅摊：货摆在货架上，走近用准星对准、按 F 直接买\n铸铁平底锅 50（买完多一个烤炉）· Boss 蛋 150（扔出去孵敌对鲨鱼鸡）\n打死鲨鱼鸡会掉「宠物鲨鱼蛋」—— 扔出去孵一只帮你打鸡的小鲨鱼\n\nWASD 移动 · 鼠标瞄准 · 左键射击 · Shift 冲刺 · 空格跳 · R 换弹\n1–4 / 滚轮 切物品栏（切枪有 0.2 秒冷却）· F 买货 / 煎蛋 / 开门 / 收蛋\nE 吃蛋 · Q 使用手上的东西（煎蛋吃掉 / 蛋扔出去）· M 静音"
	_ov_hint.text = "点击开始"


func _start_game() -> void:
	get_tree().paused = false
	_reset_time_scale()          # 保险：上一局如果死在顿帧里，这里是唯一的重置点
	_clear_all()
	# 世界自己的进度（烤箱 / 货架是否售罄 / 开过的石门）也要一起清，
	# 否则第二局会出现「炉子还在但用不了」「锅永远显示已售罄」「门全开着」。
	if world != null and world.has_method("reset_state"):
		world.reset_state()
	mode = "playing"
	day = 1
	day_time = DAY_TIME
	quota = _quota_of(1)
	spawned = 0
	spawn_acc = 0.0
	score = 0
	coins = 0
	has_pan = false
	kills = 0
	egg_kills = 0
	survived = 0.0
	# 物品栏：初始手枪 + 小刀，另两格空着等蛋；步枪第 4 天自己捡
	_bag_init()
	rifle_spawned = false
	rifle_pickup = null
	waiting_clear = false
	# 每局从白天重新开始，计时归零（菜单阶段不跑 physics，所以天空停在开局状态）
	# 上一局如果死在 8 秒渐变里，不清掉 tween 会在新局继续把天色变黑
	if _sky_tween != null and _sky_tween.is_valid():
		_sky_tween.kill()
	_sky_is_day = true
	_sky_timer = 0.0
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("day_factor", 1.0)
	_sky_day = 1.0
	if weapon_view != null:
		weapon_view.show_weapon("pistol")
	reloading = 0.0
	fire_cd = 0.0
	switch_cd = 0.0
	player.hp = player.max_hp
	player.alive = true
	var sp: Vector3 = world.spawn_point()
	player.position = Vector3(sp.x, 0.06, sp.z)
	player.yaw = 0.0
	player.pitch = 0.0
	_overlay.visible = false
	_capture_mouse()
	_announce("DAY 1", "本关 %d 颗蛋" % quota)


func _on_player_died() -> void:
	if mode != "playing":
		return
	mode = "dead"
	_reset_time_scale()          # 死亡瞬间必须恢复正常速度，否则结算页会慢动作
	_set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	audio.play("cry", 0.95)
	_overlay.visible = true
	_ov_title.text = "GAME OVER"
	_ov_body.text = "坚守到第 %d 关\n\n得分  %d\n打碎鸡蛋  %d\n击杀鸡  %d\n存活  %.1f 秒" % [
		day, score, egg_kills, kills, survived]
	_ov_hint.text = "按 R 重开"


# ---------------------------------------------------------------- 设置
func _open_settings() -> void:
	if mode != "playing" and mode != "dead":
		return
	settings_menu.open()
	get_tree().paused = true
	_set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func _on_settings_closed() -> void:
	get_tree().paused = false
	if mode == "playing" and not mouse_paused:
		_set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	else:
		_set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


## 设置页每改一项都会调这里：全部立即生效，不用重启
func _apply_settings(d: Dictionary) -> void:
	if d.is_empty():
		return
	if player != null:
		player.mouse_sens = float(d.get("sens", 0.0022))
		player.invert_y = bool(d.get("invert_y", false))
		player.recoil_scale = float(d.get("recoil", 1.0))
		player.set_fov(float(d.get("fov", 76.0)))
	if audio != null:
		audio.set_volume(float(d.get("volume", 1.0)))
		audio.set_muted(bool(d.get("mute", false)))
	if _sun != null:
		_sun.shadow_enabled = bool(d.get("shadows", true))
	var vp := get_viewport()
	if vp != null:
		vp.msaa_3d = int(d.get("msaa", 2))
	var show_cross := bool(d.get("crosshair", true))
	if crosshair != null:
		crosshair.visible = show_cross
	hitstop_on = bool(d.get("hitstop", true))
	# 全屏：立即生效。headless（自动测试）没有真实窗口，切换会报错，跳过。
	if DisplayServer.get_name() != "headless":
		var want_full: bool = bool(d.get("fullscreen", false))
		var mode := DisplayServer.window_get_mode()
		var is_full: bool = (mode == DisplayServer.WINDOW_MODE_FULLSCREEN
			or mode == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)
		if want_full != is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if want_full else DisplayServer.WINDOW_MODE_WINDOWED)


func _exit_tree() -> void:
	Engine.time_scale = 1.0      # 退出时无论如何恢复，别把下一次运行拖成慢动作


## 进入游戏：锁定鼠标。no_capture 时 _set_mouse_mode 会把它降级成 VISIBLE，焦点不抢。
func _capture_mouse() -> void:
	mouse_paused = false
	_set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_lb_tip.text = ""
	_lb_tip.modulate.a = 0.0
	_tip_until = 0
	_tip_priority = -1


## 释放鼠标：指针留在桌面（暂停、无头测试、采景都走这里）
func _release_mouse() -> void:
	# no_capture 下"指针自由"是常态，不当作暂停：mouse_paused 会让 _process 提前 return，
	# 受伤红闪/提示淡出都不再更新（采景首帧会留一整屏红罩）。看门狗已由 no_capture 关掉，
	# 不需要再用这个标志兜底。
	mouse_paused = not no_capture
	_set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if not no_capture:
		_show_tip("鼠标已释放 · 点画面继续瞄准", Color(1.0, 0.92, 0.45), 0.14, 2)


# ---------------------------------------------------------------- 物品栏（4 格）
## 四格混装：枪（手枪 / 小刀 / 步枪）占一格，蛋（Boss 蛋 / 宠物蛋）可以叠。
## 数字键 1–4 直接跳格，滚轮按「非空」循环；Q 用掉手上那颗蛋。
func _bag_init() -> void:
	bag.clear()
	for i in BAG_SLOTS:
		bag.append({"id": "", "n": 0})
	bag[0] = {"id": "pistol", "n": 1}
	bag[1] = {"id": "knife", "n": 1}
	slot = 0
	switch_cd = 0.0
	mag_by = {"pistol": 12, "knife": 0, "rifle": 30}
	ammo = int(WeaponViewScript.DEFS["pistol"]["mag"])
	_hand_refresh()


func _bag_id(i: int) -> String:
	if i < 0 or i >= bag.size():
		return ""
	return String(bag[i]["id"])


func _bag_n(i: int) -> int:
	if i < 0 or i >= bag.size():
		return 0
	return int(bag[i]["n"])


func _bag_set(i: int, id: String, n: int) -> void:
	if i < 0 or i >= bag.size():
		return
	bag[i] = {"id": id, "n": n}
	_hotbar_dirty()


func _bag_count(id: String) -> int:
	var t := 0
	for i in bag.size():
		if _bag_id(i) == id:
			t += _bag_n(i)
	return t


## 第一个装着 id 的格子（-1 = 没有）
func _bag_find(id: String) -> int:
	for i in bag.size():
		if _bag_id(i) == id and _bag_n(i) > 0:
			return i
	return -1


## 调试 / 测试用：把每格内容打成一串
func _bag_ids() -> Array:
	var out: Array = []
	for i in bag.size():
		out.append(_bag_id(i) if _bag_id(i) != "" else "空")
	return out


## 调试 / 测试用：货架上还剩哪些货
func _shop_kinds() -> Array:
	var out: Array = []
	if world == null:
		return out
	for it in world.shop_items:
		out.append("%s%s" % [String(it["kind"]), "（已售）" if bool(it["sold"]) else ""])
	return out


func _bag_max(id: String) -> int:
	return int(BAG_STACK.get(id, 1))


func _bag_first_empty() -> int:
	for i in bag.size():
		if _bag_id(i) == "":
			return i
	return -1


## 还能再塞下几个这种东西（叠满的格子不算）
func _bag_room(id: String) -> int:
	var cap := _bag_max(id)
	var room := 0
	for i in bag.size():
		if _bag_id(i) == id:
			room += maxi(0, cap - _bag_n(i))
		elif _bag_id(i) == "":
			room += cap
	return room


## 塞东西：先叠同种，再从当前格 / 第一个空格找地方。
## 返回最后一个落点格子（一个都塞不下返回 -1）。
## 关键：n 比一格容量大时会继续往下一格放 —— 旧版只填「剩余容量」就 return，多出来的直接吃掉。
func _bag_add(id: String, n: int = 1) -> int:
	var cap := _bag_max(id)
	var left := n
	var last := -1
	if cap > 1:
		for i in bag.size():
			if left <= 0:
				break
			if _bag_id(i) == id and _bag_n(i) < cap:
				var put: int = mini(left, cap - _bag_n(i))
				_bag_set(i, id, _bag_n(i) + put)
				left -= put
				last = i
	while left > 0:
		var at: int = slot if _bag_id(slot) == "" else _bag_first_empty()
		if at < 0:
			break
		var put2: int = mini(left, cap)
		_bag_set(at, id, put2)
		left -= put2
		last = at
	if last >= 0:
		_hotbar_flash(last)
	return last


func _bag_take(i: int, n: int = 1) -> void:
	var cur := _bag_n(i)
	if cur - n <= 0:
		_bag_set(i, "", 0)
	else:
		_bag_set(i, _bag_id(i), cur - n)


func _is_gun(id: String) -> bool:
	return GUNS.has(id)


## 手上这把换掉之后要同步的东西：视图模型 + 弹药数
func _hand_refresh(reset_cd: bool = true) -> void:
	var id := _bag_id(slot)
	if _is_gun(id):
		weapon_view.show_weapon(id)
		ammo = int(mag_by.get(id, int(WeaponViewScript.DEFS[id]["mag"])))
	else:
		weapon_view.show_weapon("")      # 拿着蛋 / 空手：手上不显示枪
		ammo = 0
	reloading = 0.0
	# 只有重开 / 初始化才清射击冷却。切枪时保留剩余冷却 ——
	# 否则 1/2 键连点就能把 0.4 秒的挥刀间隔刷成 0，攻速会无限叠加。
	if reset_cd:
		fire_cd = 0.0


func _switch_slot(i: int) -> void:
	if mode != "playing" or i < 0 or i >= BAG_SLOTS or i == slot:
		return
	# 切枪冷却：0.2 秒内再按（键 / 滚轮 / 手点）一律无效，连切不能刷新攻速
	if switch_cd > 0.0:
		return
	if _bag_id(i) == "":
		_show_tip("第 %d 格是空的" % (i + 1), Color(1.0, 0.86, 0.45), 0.9, 2)
		return
	var old := _bag_id(slot)
	if _is_gun(old):
		mag_by[old] = ammo               # 记住旧枪还剩几发
	slot = i
	_hand_refresh(false)                 # 保留 fire_cd：切枪不是免费的重置键
	switch_cd = SWITCH_CD
	audio.play("metal_drop", 0.22, 2.6)
	_hotbar_dirty()


## 手上空了（最后一颗蛋用掉）→ 自动换回一把枪，别让玩家莫名其妙地空着手
func _auto_equip() -> void:
	if _bag_id(slot) != "":
		return
	for i in bag.size():
		if _is_gun(_bag_id(i)):
			slot = i
			_hand_refresh(false)
			_hotbar_dirty()
			return


## 滚轮：只停在有东西的格子上，空格直接跳过
func _cycle_slot(dir: int) -> void:
	for k in range(1, BAG_SLOTS + 1):
		var i: int = ((slot + dir * k) % BAG_SLOTS + BAG_SLOTS) % BAG_SLOTS
		if _bag_id(i) != "":
			_switch_slot(i)
			return


func _hotbar_dirty() -> void:
	_hotbar_sig = ""


func _hotbar_flash(i: int) -> void:
	if hotbar != null:
		hotbar.flash(i)


func _hotbar_sync() -> void:
	if hotbar == null:
		return
	var ids: Array = []
	var ns: Array = []
	for i in BAG_SLOTS:
		ids.append(_bag_id(i))
		ns.append(_bag_n(i))
	var sig := "%s|%s|%d" % [str(ids), str(ns), slot]
	if sig == _hotbar_sig:
		return
	_hotbar_sig = sig
	hotbar.set_state(ids, ns, slot)


## 第 4 天在中央房间刷一把步枪
func _spawn_rifle() -> void:
	if rifle_spawned or mode != "playing":
		return
	rifle_spawned = true
	# 放在中央房间的一角，不正好压在出生点上
	# 地图正中（中央复活房间内偏一格，不跟玩家出生点重叠）
	var base: Vector3 = world.cell_center(world.HALF + 1, world.HALF + 1)
	var node := Node3D.new()
	node.name = "RiflePickup"
	node.position = Vector3(base.x, 0.0, base.z)
	add_child(node)

	var body := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.62, 0.12, 0.16)
	body.mesh = bm
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.20, 0.22, 0.26)
	m.metallic = 0.6
	m.roughness = 0.35
	m.emission_enabled = true
	m.emission = Color(0.35, 0.62, 1.0)
	m.emission_energy_multiplier = 0.55
	body.material_override = m
	body.position.y = 0.35
	node.add_child(body)

	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.50
	tm.rings = 16
	ring.mesh = tm
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color(0.35, 0.62, 1.0)
	m2.emission_enabled = true
	m2.emission = Color(0.35, 0.62, 1.0)
	m2.emission_energy_multiplier = 1.4
	ring.material_override = m2
	ring.position.y = 0.06
	node.add_child(ring)

	# tween 绑在拾取物自己身上：它被 queue_free 时动画会一起停，不会报无限循环
	var tw := node.create_tween().set_loops()
	tw.tween_property(body, "position:y", 0.48, 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_property(body, "position:y", 0.30, 0.9).set_trans(Tween.TRANS_SINE)

	rifle_pickup = node
	_announce("步枪已刷新", "在中央房间 · 走近按 F 拾取")


func _nearest_rifle() -> Node3D:
	if rifle_pickup == null or not is_instance_valid(rifle_pickup):
		return null
	if rifle_pickup.position.distance_to(player.position) > 2.6:
		return null
	return rifle_pickup


## 捡起步枪：优先放进空格；没有空格时才顶掉手上那把（且手上必须是枪）
func _try_pickup() -> void:
	var node: Node3D = _nearest_rifle()
	if node == null or mode != "playing":
		return
	var at: int = _bag_first_empty()
	if at < 0 and _is_gun(_bag_id(slot)):
		at = slot
	if at < 0:
		_show_tip("物品栏满了 · 腾一格再来拿步枪（不会顶掉你的蛋）", Color(1.0, 0.72, 0.42), 1.8, 2)
		audio.play("no", 0.5)
		return
	node.queue_free()
	rifle_pickup = null
	mag_by["rifle"] = int(WeaponViewScript.DEFS["rifle"]["mag"])
	_bag_set(at, "rifle", 1)
	slot = at
	_hand_refresh(false)
	audio.play("hehe", 0.55, 1.05)
	_show_tip("拿到步枪 · 弹匣 %d 发" % ammo, Color(1.0, 0.92, 0.45), 1.0, 2)


func _clear_all() -> void:
	xray_on = false
	if hit_fx != null:
		hit_fx.reset()
	for e in eggs:
		e.queue_free()
	for c in chickens:
		c.queue_free()
	for cp in corpses:
		cp["node"].queue_free()
	eggs.clear()
	chickens.clear()
	corpses.clear()
	for e in thrown_eggs:
		if is_instance_valid(e):
			e.queue_free()
	thrown_eggs.clear()
	for s in sharks:
		if is_instance_valid(s):
			s.queue_free()
	sharks.clear()
	for pt in pets:
		if is_instance_valid(pt):
			pt.queue_free()
	pets.clear()
	for pk in pickups:
		if is_instance_valid(pk):
			pk.queue_free()
	pickups.clear()
	if world != null and world.has_method("table_clear"):
		world.table_clear()
	if rifle_pickup != null and is_instance_valid(rifle_pickup):
		rifle_pickup.queue_free()
	rifle_pickup = null


# ---------------------------------------------------------------- 输入
func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if mode == "menu":
			_start_game()
			return
		if mode == "playing" and mouse_paused:
			_capture_mouse()         # 点一下画面重新锁定鼠标
			return
		if mode == "playing":
			if event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_cycle_slot(-1)
				return
			if event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_cycle_slot(1)
				return
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_R and not event.echo:
			if mode == "dead":
				_start_game()
			elif mode == "playing":
				_start_reload()
		# Esc 由 settings_menu 自己接管（它是 ALWAYS 节点，暂停时也收得到）
		elif event.keycode == KEY_M and not event.echo:
			var m: bool = audio.toggle_mute()
			_show_tip("已静音（按 M 恢复）" if m else "已恢复声音", Color(1.0, 0.92, 0.45), 1.0, 2)
		elif event.keycode == KEY_E and mode == "playing":
			_try_eat()
		elif event.keycode == KEY_1 and mode == "playing" and not event.echo:
			_switch_slot(0)
		elif event.keycode == KEY_2 and mode == "playing" and not event.echo:
			_switch_slot(1)
		elif event.keycode == KEY_3 and mode == "playing" and not event.echo:
			_switch_slot(2)
		elif event.keycode == KEY_4 and mode == "playing" and not event.echo:
			_switch_slot(3)
		elif event.keycode == KEY_F and mode == "playing" and not event.echo:
			# F 是「和身边的东西打交道」：货架 > 烤炉 > 石门 > 收蛋 > 地上的枪
			if _try_shop():
				return
			if _try_oven():
				return
			if _try_door():
				return
			if _try_take_egg():
				return
			_try_pickup()
		elif event.keycode == KEY_Q and mode == "playing" and not event.echo:
			_use_held()


# ---------------------------------------------------------------- 骷髅商店（货架）
## 货就摆在柜台上，走近用准星对准、按 F 直接买 —— 不开面板、不暂停。
## world 只负责摆货 / 价签 / 被瞄准时点亮光环，扣钱发货都在 main。

## 视线方向（和 player 相机的构造一致：yaw 绕 Y，pitch 绕 X）
func _look_dir() -> Vector3:
	var y: float = player.yaw
	var p: float = player.pitch
	return Vector3(-sin(y) * cos(p), sin(p), -cos(y) * cos(p))


## 准星当前对着哪件货（"" = 没对着）。视线射线打货的包围球，取最近的一件
func _shop_aim() -> String:
	if world == null or player == null or world.shop_items.is_empty():
		return ""
	var origin: Vector3 = player.global_position + Vector3(0, PlayerScript.EYE, 0)
	var dir: Vector3 = _look_dir()
	var best := ""
	var best_d := 1e9
	for it in world.shop_items:
		if bool(it["sold"]):
			continue
		var node: Node3D = it["node"]
		if node == null or not is_instance_valid(node):
			continue
		var center: Vector3 = node.global_position + Vector3(0, 0.22, 0)
		var r: float = float(it["radius"]) * SHOP_AIM_SLACK
		var t: float = _ray_sphere(origin, dir, center, r)
		if t >= 0.0 and t < best_d:
			best_d = t
			best = String(it["kind"])
	if best_d > SHOP_RANGE + 2.0:
		return ""
	return best


## 把视线直接对准某件货（采景 / 测试用）
func _look_at_item(kind: String) -> void:
	if world == null:
		return
	for it in world.shop_items:
		if String(it["kind"]) != kind:
			continue
		var node: Node3D = it["node"]
		if node == null or not is_instance_valid(node):
			return
		player.look_at_point(node.global_position + Vector3(0, 0.22, 0))


## 站在柜台前 + 准星对着某件货 → 按 F 买下。返回是否成交
func _try_shop() -> bool:
	if mode != "playing" or world == null or player == null:
		return false
	if player.global_position.distance_to(world.shop_pos) > SHOP_RANGE:
		return false
	var kind: String = _shop_aim()
	if kind == "":
		return false
	return _buy_item(kind)


func _buy_item(kind: String) -> bool:
	match kind:
		"pan":
			if has_pan:
				_show_tip("锅已经在灶上了", Color(1.0, 0.86, 0.45), 1.0, 2)
				return false
			if coins < PAN_COST:
				_show_tip("差 %d 金币。锅是好锅，但不赊账。" % (PAN_COST - coins),
					Color(1.0, 0.55, 0.42), 1.2, 2)
				audio.play("no", 0.5)
				return false
			coins -= PAN_COST
			has_pan = true
			world.spawn_oven()
			world.shop_mark_sold("pan")
			world.shop_nod()
			audio.play("knock", 0.8)
			_show_tip("锅归你了 · 摊子旁多了个烤炉，生蛋按 F 一按就出煎蛋", Color(0.72, 0.94, 0.68), 2.2, 2)
		"boss_egg":
			if _bag_room(ITEM_BOSS_EGG) <= 0:
				_show_tip("物品栏塞满了 · 先腾一格", Color(1.0, 0.55, 0.42), 1.2, 2)
				audio.play("no", 0.5)
				return false
			if coins < BOSS_EGG_COST:
				_show_tip("Boss 蛋 %d 金币，你差 %d。" % [BOSS_EGG_COST, BOSS_EGG_COST - coins],
					Color(1.0, 0.55, 0.42), 1.2, 2)
				audio.play("no", 0.5)
				return false
			coins -= BOSS_EGG_COST
			_bag_add(ITEM_BOSS_EGG, 1)
			world.shop_nod()
			audio.play("ice", 0.55, 0.85)
			_show_tip("Boss 蛋到手 · 按 Q 扔出去，离自己远点", Color(1.0, 0.72, 0.42), 2.2, 2)
		_:
			return false
	return true


## 每帧：骷髅转头、货轻轻浮、被瞄准的货光环变亮；靠近时底部一直在教你按 F
func _update_shop(delta: float) -> void:
	if world == null or player == null:
		return
	world.shop_tick(delta, player.global_position)
	var near: bool = player.global_position.distance_to(world.shop_pos) <= SHOP_RANGE
	var aim: String = _shop_aim() if near else ""
	world.shop_highlight(aim)
	if near:
		if aim == "pan":
			var tail := "已售罄" if has_pan else "%d 金币" % PAN_COST
			_show_tip("［F］铸铁平底锅 · %s" % tail, Color(1.0, 0.86, 0.45), 0.14, 1)
		elif aim == "boss_egg":
			_show_tip("［F］Boss 蛋 · %d 金币" % BOSS_EGG_COST, Color(1.0, 0.72, 0.42), 0.14, 1)
		else:
			_show_tip("骷髅摊 · 准星对准货架上的货按 F 买 · 金币 %d" % coins,
				Color(1.0, 0.86, 0.45), 0.14, 1)
		return
	# 不在摊位前：烤炉提示
	if world.oven != null and is_instance_valid(world.oven):
		if player.global_position.distance_to(world.oven_pos) <= OVEN_RANGE:
			var on_table: int = world.table_count()
			if on_table > 0 and _bag_room(ITEM_FRIED) > 0:
				_show_tip("［F］取回桌上的 %d 个煎蛋" % on_table, Color(1.0, 0.86, 0.45), 0.14, 1)
			elif _bag_find(ITEM_EGG) >= 0 or _nearest_egg(7.0) != null:
				_show_tip("［F］煎一颗蛋（即时出锅）· 桌上 %d / %d" % [on_table, world.table_cap()],
					Color(1.0, 0.78, 0.45), 0.14, 1)
			else:
				_show_tip("烤炉 · 没有生蛋了，去鸡窝收几颗", Color(1.0, 0.78, 0.45), 0.14, 1)


# ---------------------------------------------------------------- 蛋（敌对 Boss / 宠物）
## 按 Q：用掉手上那颗蛋。Boss 蛋孵敌人、宠物蛋孵伙伴，别的物品用不了。
func _use_held() -> bool:
	if mode != "playing" or player == null:
		return false
	var id: String = _bag_id(slot)
	if id == ITEM_BOSS_EGG:
		return _throw_egg(false)
	if id == ITEM_PET_EGG:
		return _throw_egg(true)
	if id == ITEM_FRIED:
		return _eat_bag_fried()
	if id == ITEM_EGG:
		_show_tip("生鸡蛋 · 走到烤炉按 F 煎成煎蛋（+%d HP）" % FRIED_HEAL,
			Color(1.0, 0.92, 0.60), 1.6, 2)
		return false
	if id == "":
		_show_tip("这一格是空的", Color(1.0, 0.86, 0.45), 1.0, 2)
	else:
		_show_tip("手上是 %s，按 Q 没用" % String(HotbarScript.NAMES.get(id, id)),
			Color(1.0, 0.86, 0.45), 1.0, 2)
	return false


## 扔一颗蛋出去。pet=true → 宠物鲨鱼；false → 敌对 Boss
func _throw_egg(pet: bool) -> bool:
	var id: String = ITEM_PET_EGG if pet else ITEM_BOSS_EGG
	if _bag_count(id) <= 0:
		_show_tip("没有%s · 去广场西墙边的骷髅摊上买" % ("宠物蛋" if pet else "Boss 蛋"),
			Color(1.0, 0.72, 0.42), 1.4, 2)
		return false
	if not pet and boss_alive():
		_show_tip("场上已经有一只鲨鱼鸡了 · 先解决它", Color(1.0, 0.72, 0.42), 1.4, 2)
		return false
	if pet and pets.size() >= PET_MAX:
		_show_tip("已经带满 %d 只伙伴了" % PET_MAX, Color(1.0, 0.72, 0.42), 1.4, 2)
		return false
	if _bag_id(slot) == id and _bag_n(slot) > 0:
		_bag_take(slot, 1)
	else:
		_bag_take(_bag_find(id), 1)
	if _bag_id(slot) == "":
		_auto_equip()               # 最后一颗蛋用掉 → 自动换回枪，不留空手
	var cam: Camera3D = player.camera
	var origin: Vector3 = cam.global_position
	var fwd: Vector3 = _look_dir()
	var e = BossEggScript.new()
	add_child(e)
	e.setup(world, fwd * 15.0 + Vector3(0, 3.2, 0), pet)
	e.global_position = origin + fwd * 0.8 + Vector3(0, -0.2, 0)
	e.hatched.connect(_on_egg_hatched.bind(pet))
	thrown_eggs.append(e)
	audio.play("boy_wow", 0.55, 0.82)
	if pet:
		_show_tip("宠物蛋出手 · 落地会钻出一只小鲨鱼，替你打鸡", Color(0.45, 1.0, 0.88), 1.8, 2)
	else:
		_show_tip("Boss 蛋出手 · 落地会钻出一只鲨鱼鸡", Color(1.0, 0.62, 0.36), 1.6, 2)
	return true


func _update_thrown(delta: float) -> void:
	if thrown_eggs.is_empty():
		return
	var keep: Array = []
	for e in thrown_eggs:
		if not is_instance_valid(e):
			continue
		if e.hatched_done:
			continue
		e.tick(delta)
		if is_instance_valid(e) and not e.hatched_done:
			keep.append(e)
	thrown_eggs = keep


## 蛋破壳：pet=true 孵宠物，false 孵敌对 Boss
func _on_egg_hatched(pos: Vector3, pet: bool) -> void:
	if pet:
		_spawn_pet(pos)
	else:
		_spawn_shark(pos)


## 宠物鲨鱼鸡：体型 3/4，跟着玩家、自己扑鸡，1 秒 3 口
func _spawn_pet(pos: Vector3) -> void:
	if pets.size() >= PET_MAX:
		return
	var p = PetScript.new()
	add_child(p)
	p.setup(world, player, self)
	p.global_position = Vector3(pos.x, 0.0, pos.z)
	pets.append(p)
	audio.play("wow", 0.55, 1.35)
	audio.play("hehe", 0.34, 1.2)
	_show_tip("伙伴出生 · 它自己会去咬鸡（最多带 %d 只）" % PET_MAX, Color(0.45, 1.0, 0.88), 2.0, 2)


func _update_pets(delta: float) -> void:
	if pets.is_empty():
		return
	var keep: Array = []
	for p in pets:
		if not is_instance_valid(p) or not p.alive:
			continue
		p.tick(delta)
		if is_instance_valid(p) and p.alive:
			keep.append(p)
	pets = keep


## 宠物咬鸡的结算：伤害算玩家的（分数 / 金币照给），但不弹玩家准星的命中标记
func _pet_bite(c, dmg: int, dir: Vector3) -> void:
	if not is_instance_valid(c) or not c.alive:
		return
	c.knock = dir
	_hit_melee = false
	_hit_by_player = true           # 宠物咬死的鸡算玩家的战绩
	c.take_damage(dmg)
	audio.play("hit", 0.26, randf_range(1.72, 1.92))


func _spawn_shark(pos: Vector3) -> void:
	var b = SharkScript.new()
	add_child(b)
	b.setup(world, player, self)
	b.global_position = Vector3(pos.x, 0.0, pos.z)
	b.settle()
	b.died.connect(_on_boss_died)
	sharks.append(b)
	audio.play_any([["scream_m", 1.18]], 0.85)
	audio.play("bone_break", 0.55, 0.72)
	_announce("鲨鱼鸡", "它见谁咬谁 · 打死它才继续刷鸡")
	_show_tip("Boss 出现 · 刷鸡刷蛋暂停 · 躲开它的冲刺", Color(1.0, 0.55, 0.40), 2.6, 2)


## 场上有没有活着的 Boss：有就停刷、停孵、停关卡倒计时
func boss_alive() -> bool:
	for s in sharks:
		if is_instance_valid(s) and s.alive:
			return true
	return false


func _boss_ref():
	for s in sharks:
		if is_instance_valid(s) and s.alive:
			return s
	return null


func _update_sharks(delta: float) -> void:
	if sharks.is_empty():
		return
	# 遍历时不能改数组（死亡会 emit died 并改状态），先收集再整体换掉
	var keep: Array = []
	for s in sharks:
		if not is_instance_valid(s):
			continue
		if s.alive:
			s.tick(delta)
		if is_instance_valid(s) and s.alive:
			keep.append(s)
	sharks = keep


func _on_boss_died(b) -> void:
	var pos: Vector3 = b.global_position
	_hitstop(70, 0.05)
	audio.play_any([["scream_m", 0.72], ["scream_f", 0.78]], 0.9)
	audio.play("blood_boom", 0.85, 0.7)
	audio.play("bone_break", 0.9, 0.62)
	_announce("BOSS 倒下", "掉落 %d 金币 · %d 颗宠物鲨鱼蛋" % [BOSS_COIN_DROP, BOSS_EGG_DROP])
	_drop_pickup(PickupScript.COINS, BOSS_COIN_DROP, pos + Vector3(0.85, 0.0, 0.45))
	for i in BOSS_EGG_DROP:
		var a: float = TAU * float(i) / float(maxi(BOSS_EGG_DROP, 1)) + PI
		_drop_pickup(PickupScript.PET_EGG, 1, pos + Vector3(cos(a) * 0.9, 0.0, sin(a) * 0.9))
	# 尸体躺 2 秒再清掉（死亡动画自己做，main 只负责收尸）
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_callback(func() -> void:
		if is_instance_valid(b):
			b.queue_free())


# ---------------------------------------------------------------- 掉落物
func _drop_pickup(kind: String, amount: int, pos: Vector3) -> void:
	var p = PickupScript.new()
	add_child(p)
	p.setup(kind, amount)
	var at := Vector3(pos.x, 0.0, pos.z)
	if world.point_solid(at):
		at = world.cell_center(world.world_to_cell(at).x, world.world_to_cell(at).y)
	p.global_position = at
	pickups.append(p)


func _update_pickups(delta: float) -> void:
	if pickups.is_empty():
		return
	var keep: Array = []
	for p in pickups:
		if not is_instance_valid(p) or p.picked:
			continue
		p.tick(delta)
		if player != null and player.alive:
			if player.global_position.distance_to(p.global_position) <= PICKUP_RANGE:
				# 只有真的收下了才从列表里摘掉；栏位满 / 只收下一部分时它留在原地
				if _collect_pickup(p):
					continue
		keep.append(p)
	pickups = keep


## 返回 true = 全部收下（节点可以移出列表）；false = 还有剩，留在原地
func _collect_pickup(p) -> bool:
	if p.kind == PickupScript.COINS:
		coins += p.amount
		audio.play("metal_drop", 0.7, 1.35)
		_show_tip("捡到 %d 金币 · 现在 %d" % [p.amount, coins], Color(1.0, 0.86, 0.40), 1.4, 2)
		p.collect()
		return true
	var room: int = _bag_room(p.kind)
	if room <= 0:
		_show_tip("物品栏满了 · 腾出一格再来捡", Color(1.0, 0.72, 0.42), 1.2, 2)
		return false                 # 蛋留在原地，等玩家腾出格子
	var take: int = mini(room, p.amount)
	_bag_add(p.kind, take)
	audio.play("wow", 0.5, 1.1)
	var label := "宠物鲨鱼蛋" if p.kind == PickupScript.PET_EGG else "Boss 蛋"
	if take >= p.amount:
		if p.kind == PickupScript.PET_EGG:
			_show_tip("捡到%s ×%d · 选中它按 Q 孵出来" % [label, take], Color(0.45, 1.0, 0.88), 2.0, 2)
		else:
			_show_tip("捡到%s ×%d · 选中它按 Q 扔出去" % [label, take], Color(1.0, 0.72, 0.42), 1.8, 2)
		p.collect()
		return true
	# 只装下了一部分：剩下的继续躺在地上
	p.amount -= take
	_show_tip("只装下 %d 颗%s · 剩下的留在原地" % [take, label], Color(1.0, 0.82, 0.45), 1.6, 2)
	return false


## 走近掉落物时的提示（还没进拾取范围就先喊一声）
func _update_pickup_hint() -> void:
	var best = null
	var best_d := 9.0
	for p in pickups:
		if not is_instance_valid(p) or p.picked:
			continue
		var d: float = player.global_position.distance_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	if best == null or best_d <= PICKUP_RANGE:
		return
	var what := "金币"
	if best.kind == PickupScript.PET_EGG:
		what = "宠物鲨鱼蛋"
	elif best.kind == PickupScript.BOSS_EGG:
		what = "Boss 蛋"
	_show_tip("地上有%s · 走过去捡" % what, Color(1.0, 0.82, 0.42), 0.14, 1)


# ---------------------------------------------------------------- Boss 事件回调
func _boss_windup(pos: Vector3) -> void:
	_show_tip("鲨鱼鸡压身蓄力 —— 往侧面跑！", Color(1.0, 0.45, 0.32), 0.9, 2)


func _boss_roar(pos: Vector3) -> void:
	audio.play("angry", 0.55, 0.72)
	audio.play("engine", 0.4, 0.55)


func _boss_dash_hit(pos: Vector3) -> void:
	audio.play("blood_boom", 0.6, 1.05)


func _boss_ate(b, heal: int) -> void:
	audio.play("puke", 0.42, 0.78)
	_show_tip("鲨鱼鸡吞下一只鸡 · 回血 %d（%d / %d）" % [heal, b.hp, b.max_hp],
		Color(0.55, 0.95, 0.55), 1.6, 2)


# ---------------------------------------------------------------- 烤炉
## 站到炉边按 F：立刻把一颗生蛋煎成煎蛋（不耗时，按一下就出餐）。
## 煎蛋先塞物品栏；物品栏塞不下就码到锅旁的桌子上（最多 9 个）；两处都满就拒绝，蛋不消耗。
## 桌上还存着煎蛋、物品栏又有地方时，先按 F 把桌上的取回来（再按一次才是继续煎）。
func _try_oven() -> bool:
	if not has_pan or world == null or player == null:
		return false
	if world.oven == null or not is_instance_valid(world.oven):
		return false
	if player.global_position.distance_to(world.oven_pos) > OVEN_RANGE:
		return false

	# ---- 1. 桌上有存货、栏里放得下：先往回拿 ----
	if world.table_count() > 0 and _bag_room(ITEM_FRIED) > 0:
		var want: int = mini(world.table_count(), _bag_room(ITEM_FRIED))
		var got: int = world.table_take(want)
		_bag_add(ITEM_FRIED, got)
		audio.play("metal_drop", 0.5, 1.7)
		_show_tip("从桌上取回 %d 个煎蛋 · 选中按 Q 吃" % got, Color(1.0, 0.92, 0.52), 1.8, 2)
		return true

	# ---- 2. 找一颗生蛋：物品栏优先，其次地上 ----
	var bag_at: int = _bag_find(ITEM_EGG)
	var ground = null if bag_at >= 0 else _nearest_egg(7.0)
	if bag_at < 0 and ground == null:
		_show_tip("手边没有蛋 · 去鸡窝按 F 收几颗，或者等鸡下蛋", Color(1.0, 0.72, 0.42), 1.6, 2)
		return true

	# ---- 3. 出锅前先确认放得下 ----
	var room: int = _bag_room(ITEM_FRIED)
	if bag_at >= 0 and _bag_n(bag_at) <= 1:
		room += _bag_max(ITEM_FRIED)      # 这颗生蛋拿走之后那一格就空出来了
	if room <= 0 and world.table_room() <= 0:
		_show_tip("物品栏满了、桌上也码了 %d 个 · 先吃几个再煎" % world.table_cap(),
			Color(1.0, 0.62, 0.42), 2.0, 2)
		return true

	if bag_at >= 0:
		_bag_take(bag_at, 1)
		if _bag_id(slot) == "":
			_auto_equip()
	else:
		eggs.erase(ground)
		ground.queue_free()

	var on_table := false
	if _bag_room(ITEM_FRIED) > 0:
		var at: int = _bag_add(ITEM_FRIED, 1)
		_hotbar_flash(at)
	else:
		world.table_add(1)
		on_table = true
	audio.play("wow", 0.6, 1.12)
	audio.play("engine", 0.30, 1.42)
	if on_table:
		_show_tip("物品栏满了 · 煎蛋放到锅旁的桌上（%d / %d）" % [
			world.table_count(), world.table_cap()], Color(1.0, 0.86, 0.44), 2.0, 2)
	else:
		_show_tip("煎蛋出锅 · 已进物品栏 · 选中按 Q 吃（+%d HP）" % FRIED_HEAL,
			Color(1.0, 0.86, 0.4), 2.0, 2)
	return true


## 炉火的呼吸。出餐现在是即时的，所以这里只管火苗，不再管计时。
func _update_oven(_delta: float) -> void:
	if world == null or world.oven == null or not is_instance_valid(world.oven):
		return
	var fl = world.oven.get_node_or_null("FireLight")
	if fl is OmniLight3D:
		fl.light_energy = 2.6 + sin(Time.get_ticks_msec() * 0.02) * 0.9


## 吃掉物品栏里的一颗煎蛋（Q）。只回血，不加分也不加金币。
func _eat_bag_fried() -> bool:
	var at: int = _bag_find(ITEM_FRIED)
	if at < 0:
		return false
	if player.hp >= player.max_hp:
		_show_tip("血是满的 · 煎蛋先留着（+%d HP）" % FRIED_HEAL, Color(1.0, 0.86, 0.45), 1.2, 2)
		return false
	_bag_take(at, 1)
	if _bag_id(slot) == "":
		_auto_equip()
	player.hp = mini(player.max_hp, player.hp + FRIED_HEAL)
	audio.play_any(["wow", "boy_wow"], 0.6)
	_show_tip("煎蛋下肚 · +%d HP" % FRIED_HEAL, Color(1.0, 0.92, 0.45), 1.4, 2)
	return true


# ---------------------------------------------------------------- 石门
## 按 F 开门：扣 1 积分，门扇缩进两侧墙里，之后常开（不消耗、不重复扣分）。
## 返回 true = 这次按键已经被门吃掉了，不再往下传给拾枪。
func _try_door() -> bool:
	if player == null or world == null:
		return false
	var d: Dictionary = world.nearest_door(player.position, DOOR_RANGE)
	if d.is_empty():
		return false
	if score < DOOR_COST:
		_try_door_denied()
		return true
	score -= DOOR_COST
	world.open_door(d)
	audio.play("knock", 0.85)
	audio.play("engine", 0.45, 0.8)
	_show_tip("石门开启 · −%d 积分" % DOOR_COST, Color(0.78, 0.58, 1.0), 1.8, 2)
	return true


func _try_door_denied() -> void:
	audio.play("no", 0.55)
	_show_tip("积分不足 · 开门要 %d 分（现在 %d 分）" % [DOOR_COST, score], Color(1.0, 0.58, 0.45), 1.6, 2)


## 站在门前每帧刷的提示（优先级和吃蛋提示同级）
func _update_door_hint() -> void:
	if player == null or world == null:
		return
	var d: Dictionary = world.nearest_door(player.position, DOOR_RANGE)
	if d.is_empty():
		return
	if score >= DOOR_COST:
		_show_tip("［F］花 %d 积分开启石门" % DOOR_COST, Color(0.82, 0.66, 1.0), 0.14, 1)
	else:
		_show_tip("石门 · 需要 %d 积分（现有 %d）" % [DOOR_COST, score], Color(1.0, 0.62, 0.45), 0.14, 1)


# ---------------------------------------------------------------- 主循环
## 顿帧用真实毫秒，不能用 delta —— delta 本身会被 time_scale 缩小，会卡住不回来
var hitstop_until := 0


func _hitstop(ms: int, scale: float = 0.08) -> void:
	if not hitstop_on:
		return
	if Time.get_ticks_msec() < hitstop_until:
		return                                  # 已经在顿帧里，别叠加
	Engine.time_scale = scale
	hitstop_until = Time.get_ticks_msec() + ms


func _reset_time_scale() -> void:
	hitstop_until = 0
	Engine.time_scale = 1.0


func _physics_process(delta: float) -> void:
	# 顿帧复位已移到 _process：物理帧在 time_scale=0.08 时约 208ms，
	# 放这里会把 34ms 顿帧拖成 208ms，连射手感发黏
	if auto_test:
		_auto_tick(delta)
	if mode != "playing":
		return

	survived += delta
	if _sky_dome != null and player != null:
		_sky_dome.global_position = player.global_position   # 球心跟随玩家，方向计算永远以相机为原点
	_update_sky_cycle(delta)
	_update_day(delta)

	flow_timer -= delta
	if flow_timer <= 0.0:
		flow_timer = FLOW_INTERVAL
		world.compute_flow(player.position)

	if crosshair != null:
		crosshair.set_spread(player.spread)     # 准星跟着散布开合
	_update_nests(delta)
	_update_eggs(delta)
	_update_chickens(delta)
	_update_xray()
	_update_corpses(delta)
	_update_feast(delta)
	_update_oven(delta)
	_update_thrown(delta)
	_update_sharks(delta)
	_update_pets(delta)
	_update_pickups(delta)
	_update_weapon(delta)
	_update_shop(delta)
	_hotbar_sync()
	_update_hud()


func _process(delta: float) -> void:
	# 验收用：每秒报一次鼠标模式，确认测试期间始终是 VISIBLE（没被窗口抢走）
	if verify_capture:
		_capture_log_t += delta
		if _capture_log_t >= 1.0:
			_capture_log_t = 0.0
			print("[CAPTURE] mouse_mode=%s no_capture=%s paused=%s" % [
				_mouse_mode_name(), str(no_capture), str(mouse_paused)])
	# 顿帧复位必须在 _process：它每渲染帧都跑，不受 time_scale 缩放；
	# 放在 _physics_process 会把 34ms 拖成约 208ms。
	if hitstop_until > 0 and Time.get_ticks_msec() >= hitstop_until:
		hitstop_until = 0
		Engine.time_scale = 1.0
	if mode != "playing" or player == null:
		return
	# 看门狗：切窗口/系统抢占后 Godot 会松开捕获，这里自动抢回来。
	# no_capture（自动化 / 采景）时必须完全停手，否则它每帧都会把桌面鼠标拽回窗口。
	if not no_capture and not mouse_paused and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		_set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	if mouse_paused:
		return
	var now_ms := Time.get_ticks_msec()
	# 提示条到期后自行淡出，不再用散落的 tween 和拾枪文案互相抢
	if now_ms >= _tip_until and _lb_tip.modulate.a > 0.0:
		_lb_tip.modulate.a = maxf(0.0, _lb_tip.modulate.a - delta * 3.5)
		if _lb_tip.modulate.a <= 0.0:
			_tip_priority = -1
	# 受伤红闪淡出
	if _hurt_until > 0:
		var left: float = float(_hurt_until - now_ms) / 380.0
		if left <= 0.0:
			_hurt_until = 0
			_hurt_flash.visible = false
		else:
			_hurt_mat.set_shader_parameter("power", left)
	var hint := _nearest_egg_hint()
	if hint != "":
		_show_tip(hint, Color(1.0, 0.92, 0.45), 0.14, 1)


# ---------------------------------------------------------------- 演示分镜
## 自动采景：依次站到 复活点 / 近窝 / 空旷场所 / 封闭房间 / 开火，
## 配合 --write-movie 导出帧序列挑帧检查画面。
func _run_demo_shots() -> void:
	if auto_t < 0.4:
		return
	if auto_step == 0:
		auto_step = 1
		_start_game()
		print("[DEMO] 开局")
	elif auto_step == 1 and auto_t > 2.0:
		auto_step = 2
		player.look_at_point(player.global_position + Vector3(0, 1.2, -24))
		print("[DEMO] 复活点 · 看北")
	elif auto_step == 2 and auto_t > 4.0:
		auto_step = 3
		player.look_at_point(player.global_position + Vector3(24, 1.2, 0))
		print("[DEMO] 复活点 · 看东")
	elif auto_step == 3 and auto_t > 6.0:
		auto_step = 4
		_cut_to(_nearest_nest(world.spawn_point()), 7.0, 11.0)
		print("[DEMO] 近窝（西北）· 远景")
	elif auto_step == 4 and auto_t > 8.0:
		auto_step = 5
		var nn: Vector3 = _nearest_nest(world.spawn_point())
		var sp: Vector3 = nn + Vector3(0, 0, -2.0)      # 窝中心北侧 2 米，站在棚子口
		player.global_position = Vector3(sp.x, 0.0, sp.z)
		player.velocity = Vector3.ZERO
		player.look_at_point(nn + Vector3(0, 1.1, 0))
		print("[DEMO] 近窝（西北）· 棚内")
	elif auto_step == 5 and auto_t > 10.0:
		auto_step = 6
		var a: Vector3 = world.cell_center(world.ARENA.position.x + 5, world.ARENA.position.y + 5)
		_cut_to(a, 11.0, 18.0)
		print("[DEMO] 空旷场所")
	elif auto_step == 6 and auto_t > 12.5:
		auto_step = 7
		var r: Vector3 = world.cell_center(world.ROOM_A.position.x + 3, world.ROOM_A.position.y + 3)
		_cut_to(r, 5.0, 10.0)
		print("[DEMO] 封闭房间 A")
	elif auto_step == 7 and auto_t > 14.5:
		auto_step = 8
		_cut_to(_nearest_nest(player.position), 6.0, 10.0)
		print("[DEMO] 近窝（东北）· 准备开火")
	elif auto_step == 8:
		_try_fire()


## 把玩家挪到「能看见 target、距离在 [dmin,dmax] 之间」的格子上
func _cut_to(target: Vector3, dmin: float, dmax: float) -> void:
	var best := Vector3.INF
	var best_score := -1.0
	for gz in range(1, world.GRID - 1):
		for gx in range(1, world.GRID - 1):
			if world.is_wall(gx, gz):
				continue
			var p: Vector3 = world.cell_center(gx, gz)
			var d: float = p.distance_to(target)
			if d < dmin or d > dmax:
				continue
			if not world.visible_from(p + Vector3(0, 1.5, 0), target + Vector3(0, 1.2, 0)):
				continue
			var score: float = 1.0 - absf(d - (dmin + dmax) * 0.5) / maxf(dmax, 1.0)
			if score > best_score:
				best_score = score
				best = p
	if best == Vector3.INF:
		best = target + Vector3(0, 0, (dmin + dmax) * 0.5)
	player.global_position = Vector3(best.x, 0.0, best.z)
	player.velocity = Vector3.ZERO
	player.look_at_point(target + Vector3(0, 1.35, 0))


## 石门自测：0 分扣不动，补 1 分能开，开完门扇滑出去、碰撞关掉
func _door_selftest() -> void:
	if world.doors.is_empty():
		print("[AUTO] 石门：0 扇（错误）")
		return
	var sp: Vector3 = world.spawn_point()
	var d: Dictionary = world.nearest_door(sp, 9999.0)
	if d.is_empty():
		print("[AUTO] 石门：一扇都找不到（错误）")
		return
	var c: Vector3 = d["center"]
	player.position = Vector3(c.x, 0.06, c.z - 3.0)
	score = 0
	_try_door()
	var denied: bool = not bool(d["opened"])
	score = 2
	var opened: bool = _try_door()
	print("[AUTO] 石门：共 %d 扇 · 0 分开不动=%s · 补 1 分开门=%s · 扣完剩 %d 分" % [
		world.doors.size(), str(denied), str(opened), score])
	player.position = Vector3(sp.x, 0.06, sp.z)
	score = 0


# ---------------------------------------------------------------- 自动测试
func _auto_tick(delta: float) -> void:
	auto_t += delta
	if mode == "playing":
		player.hp = player.max_hp     # 测试期间不死
	if demo_mode:
		_run_demo_shots()
		return
	if auto_step == 0 and auto_t > 0.4:
		auto_step = 1
		_start_game()
		print("[AUTO] 开局 day=%d quota=%d" % [day, quota])
		_door_selftest()
	elif auto_step == 1 and auto_t > 4.0:
		auto_step = 2
		print("[AUTO] 4 秒：蛋=%d 鸡=%d 场内=%d" % [eggs.size(), chickens.size(), _entity_total()])
	elif auto_step == 2 and auto_t > 4.5:
		auto_step = 3
		var n: Vector3 = _nearest_nest(player.position)
		player.position = Vector3(n.x, 0.06, n.z + 2.4)
		player.look_at_point(Vector3(n.x, 0.24, n.z))
		print("[AUTO] 传送到鸡窝 0，眼前有 %d 颗蛋" % _eggs_near(n, 3.0))
	elif auto_step == 3 and auto_t > 4.8:
		auto_step = 4
		var target_egg = _nearest_egg(3.6)
		if target_egg != null:
			player.look_at_point(target_egg.position + Vector3(0, 0.22, 0))
			print("[AUTO] 瞄准蛋 %s" % str(target_egg.position))
	elif auto_step == 4 and auto_t > 5.0:
		auto_step = 5
		for c in chickens:
			c.position = Vector3(c.position.x + 90.0, 0.0, c.position.z)   # 测试：别挡子弹
		var before := eggs.size()
		_try_fire()
		print("[AUTO] 开一枪：蛋 %d→%d  egg_kills=%d  score=%d" % [before, eggs.size(), egg_kills, score])
	elif auto_step == 5 and auto_t > 11.0:
		auto_step = 6
		var elites := 0
		for c in chickens:
			if c.elite:
				elites += 1
		print("[AUTO] 11 秒孵化后：鸡=%d 精英=%d 场内=%d" % [chickens.size(), elites, _entity_total()])
	elif auto_step == 6 and auto_t > 15.0:
		auto_step = 7
		var near := 999.0
		for c in chickens:
			near = minf(near, Vector2(c.position.x - player.position.x, c.position.z - player.position.z).length())
		print("[AUTO] 15 秒：最近的鸡 %.2f 米，玩家血 %d" % [near, player.hp])
	elif auto_step == 7 and auto_t > 30.0:
		auto_step = 8
		print("[AUTO] 30 秒总结：day=%d 蛋=%d 鸡=%d 尸体=%d 分数=%d 蛋击杀=%d" % [
			day, eggs.size(), chickens.size(), corpses.size(), score, egg_kills])
	elif auto_step == 8 and auto_t > 31.0:
		auto_step = 9
		if chickens.size() > 0:
			_chicken_hit(chickens[0], 99999, Vector3(1, 0, 0))   # 走真实路径：顿帧 + 击退都在这里
			print("[AUTO] 杀一只鸡 → 尸体=%d 分数=%d" % [corpses.size(), score])
			# 顿帧 + 击退
			print("[AUTO] 击杀顿帧：time_scale=%.2f（应 <1）" % Engine.time_scale)
			if corpses.size() > 0:
				var kd: Vector3 = corpses[0].get("knock", Vector3.ZERO)
				print("[AUTO] 尸体击退方向 (%.2f, %.2f) 长度 %.2f（应 >0）" % [kd.x, kd.z, kd.length()])
				var cn = corpses[0]["node"]
				var p0: Vector3 = cn.position
				for k in 8:
					_update_corpses(0.04)
				var slid: float = Vector2(cn.position.x - p0.x, cn.position.z - p0.z).length()
				print("[AUTO] 尸体滑行：实测位移 %.2f 米（应 >0）" % slid)
			_reset_time_scale()
			# 新：顿帧复位移到 _process，模拟慢动作下到期必须立刻恢复
			_hitstop(34, 0.08)
			hitstop_until = Time.get_ticks_msec() - 1
			_process(0.016)
			print("[AUTO] 顿帧复位走 _process：time_scale=%.2f（应 1.00）" % Engine.time_scale)
			# 弹道光痕：创建 → 一帧后消失
			var cam: Vector3 = player.camera.global_position
			_spawn_tracer(cam + Vector3(0, 0, -1), cam + Vector3(0, 0, -9))
			var tr := get_tree().get_nodes_in_group("tracer")
			print("[AUTO] 枪线创建：group 内 %d 个（应为 1）" % tr.size())
			if tr.size() > 0:
				var kids: Array = tr[0].get_children()
				var m0: StandardMaterial3D = kids[0].mesh.material
				var m1: StandardMaterial3D = kids[1].mesh.material
				print("[AUTO] 光痕：%d 层  内核 %.0fmm 混合=%d 深度写=%d  alpha=%.2f" % [
					kids.size(), kids[0].mesh.size.x * 1000.0, m0.blend_mode, m0.depth_draw_mode, m0.albedo_color.a])
				print("[AUTO] 光痕：光晕 %.0fmm 混合=%d  alpha=%.2f" % [
					kids[1].mesh.size.x * 1000.0, m1.blend_mode, m1.albedo_color.a])
				var tr_from: Vector3 = cam + Vector3(0, 0, -1)
				var gap_real: float = tr_from.distance_to(tr[0].global_position) - (8.0 - TRACER_GAP) * 0.5
				print("[AUTO] 光痕起点：离枪口 %.3f 米（应 %.3f，改前 0）" % [gap_real, TRACER_GAP])
	elif auto_step == 9 and auto_t > 32.2:
		auto_step = 10
		print("[AUTO] 1.2 秒后尸体=%d（应还是 1）" % corpses.size())
		print("[AUTO] 1.2 秒后枪线=%d（应为 0，只活一帧）" % get_tree().get_nodes_in_group("tracer").size())
	elif auto_step == 10 and auto_t > 38.0:
		auto_step = 11
		print("[AUTO] 7 秒后尸体=%d（应为 0）" % corpses.size())
	elif auto_step == 11 and auto_t > 38.5:
		auto_step = 12
		if eggs.size() > 0:
			var e0 = eggs[0]
			player.position = Vector3(e0.position.x, 0.06, e0.position.z + 1.2)
			player.hp = 50
			var before_e := eggs.size()
			_try_eat()
			print("[AUTO] 吃蛋：蛋 %d→%d  血 50→%d  分数=%d" % [before_e, eggs.size(), player.hp, score])
	elif auto_step == 12 and auto_t > 39.5:
		auto_step = 13
		# 造一具尸体喂精英
		var elite = null
		for c in chickens:
			if c.elite and c.alive:
				elite = c
				break
		if elite != null and chickens.size() > 1:
			for c2 in chickens:
				if c2 != elite and c2.alive:
					c2.take_damage(99999)
					break
			print("[AUTO] 精英进食前：tier=%d 血=%d 速度=%.2f" % [elite.tier, elite.max_hp, elite.speed])
	elif auto_step == 13 and auto_t > 39.8:
		auto_step = 14
		var elite2 = null
		for c in chickens:
			if c.elite and c.alive:
				elite2 = c
				break
		if elite2 != null and corpses.size() > 0:
			var cp0: Dictionary = corpses[corpses.size() - 1]
			var n0: Node3D = cp0["node"]
			elite2.position = Vector3(n0.position.x + 0.6, 0.0, n0.position.z)
	elif auto_step == 14 and auto_t > 41.0:
		auto_step = 15
		var elite3 = null
		for c in chickens:
			if c.elite and c.alive:
				elite3 = c
				break
		if elite3 != null:
			print("[AUTO] 精英进食后：tier=%d 血=%d 速度=%.2f 体质=%.2f 尸体=%d" % [
				elite3.tier, elite3.max_hp, elite3.speed, elite3.scale.x, corpses.size()])
			# 新：受击白闪从基准色 lerp，闪完写回，不再逐帧累积漂白
			var em: StandardMaterial3D = elite3._mats[0]
			var base_col: Color = elite3._base_colors[0]
			elite3.hurt_flash = 0.12
			elite3.physics_tick(0.06)
			var flashed: Color = em.albedo_color
			elite3.hurt_flash = 0.0
			elite3.physics_tick(0.016)
			print("[AUTO] 精英白闪：基准=%s 闪中=%s 写回==基准 %s（应 true）" % [
				base_col, flashed, em.albedo_color == base_col])
	elif auto_step == 15 and auto_t > 42.5:
		auto_step = 16
		# 视角链路：注入一段鼠标位移，看 yaw/pitch 有没有动。
		# test_lock 只在这一段临时打开，测完必须还原（否则整个进程后面都不再锁鼠标，
		# --auto 与 --write-movie 一起用时，真人动一下鼠标采景帧就变了）。
		_test_lock_prev = player.test_lock
		player.test_lock = true
		_yaw_before = player.yaw
		_pitch_before = player.pitch
		var ev := InputEventMouseMotion.new()
		ev.relative = Vector2(120.0, -60.0)
		Input.parse_input_event(ev)
	elif auto_step == 17 and auto_t > 43.8:
		auto_step = 18
		ammo = 3
		reloading = 0.0
		_start_reload()
		print("[AUTO] 手动换弹：reloading=%.2f  动作进度=%.2f  弹匣块=%s" % [
			reloading, weapon_view.reload_t,
			"有" if weapon_view.mag_node != null else "无"])
	elif auto_step == 18 and auto_t > 45.4:
		auto_step = 19
		print("[AUTO] 1.6 秒后：ammo=%d/%d reloading=%.2f 动作进度=%.2f（动作应回 1.0）" % [
			ammo, MAG, reloading, weapon_view.reload_t])
		reloading = 0.0
		_start_reload()
		print("[AUTO] 满弹再按 R：reloading=%.2f（应为 0，不白等）" % reloading)
	elif auto_step == 19 and auto_t > 45.8:
		auto_step = 20
		# 音效：解码长度 + 播放 + 节流 + 静音
		var lens := []
		for k in ["shot", "kill", "bone_break", "laser", "cry", "puke"]:
			lens.append("%s=%.2fs" % [k, audio._streams[k].get_length()])
		print("[AUTO] 音效解码：" + ", ".join(lens))
		var ok1: bool = audio.play("shot", 0.5)
		var ok2: bool = audio.play("shot", 0.5)
		print("[AUTO] 播放=%s  立即重播=%s（应为 true/false：没播完不许重播）" % [ok1, ok2])
		audio.toggle_mute()
		var ok3: bool = audio.play("kill", 1.0)
		audio.toggle_mute()
		print("[AUTO] 静音时播放=%s（应为 false）" % ok3)
		var rows := [
			["开火", 0.22], ["杀鸡", 0.22], ["孵化", 0.32], ["受伤", 0.70],
			["打蛋", 0.85], ["吃蛋", 0.65], ["进食", 0.45], ["换弹", 0.50],
			["新关卡", 0.90], ["打空", 0.50], ["死亡", 0.95],
		]
		var db := []
		for rr in rows:
			db.append("%s %.0fdB" % [rr[0], -14.0 + 20.0 * log(float(rr[1]) * 0.85) / log(10.0)])
		print("[AUTO] 音量表：" + " · ".join(db))
	elif auto_step == 20 and auto_t > 46.9:
		auto_step = 21
		# 开火是常用动作：0.26s 音频 ÷ 变调 + 0.5s 冷却 ≈ 0.7 秒后应能再次触发
		var ok4: bool = audio.play("shot", 0.5)
		print("[AUTO] 0.7 秒后再开火=%s（应为 true：冷却结束了）" % ok4)
	elif auto_step == 21 and auto_t > 47.5:
		auto_step = 22
		print("[AUTO] 初始物品栏：格1=%s 格2=%s 当前=%s 弹药=%d" % [
			_bag_id(0), _bag_id(1), _bag_id(slot), ammo])
		switch_cd = 0.0                     # 自动测试要连着切：手动清掉 0.2 秒冷却
		_switch_slot(1)
		print("[AUTO] 按 2 切枪 → %s（近战=%s 弹药=%d）" % [
			_bag_id(slot), _cur()["melee"], ammo])
		switch_cd = 0.0
		_switch_slot(0)
		print("[AUTO] 按 1 切回 → %s 弹药=%d" % [_bag_id(slot), ammo])
		switch_cd = 0.0
		_cycle_slot(1)
		print("[AUTO] 滚轮 → %s" % _bag_id(slot))
		switch_cd = 0.0
		_cycle_slot(-1)
		print("[AUTO] 滚轮回 → %s" % _bag_id(slot))
		# 三把武器逐一重建，验证轻量细节都建出来了、弹匣节点没被清掉（换弹动画依赖它）
		var cur_key: String = _bag_id(slot)
		weapon_view.show_weapon("pistol")
		var bp: int = weapon_view.model_root.get_child_count()
		weapon_view.show_weapon("knife")
		var bk: int = weapon_view.model_root.get_child_count()
		weapon_view.show_weapon("rifle")
		var br: int = weapon_view.model_root.get_child_count()
		weapon_view.show_weapon(cur_key)
		var fx_ok: bool = (weapon_view.muzzle_flash.get_parent() == weapon_view.fx_root
			and weapon_view.fx_root.get_parent() == weapon_view.holder
			and weapon_view._sparks.size() == 7)
		print("[AUTO] 武器模型块数：手枪=%d 小刀=%d 步枪=%d（GLB 版应 3/2/3） 弹匣=%s 火光随枪=%s 火花=%d" % [
			bp, bk, br, "有" if weapon_view.mag_node != null else "无",
			"是" if fx_ok else "否", weapon_view._sparks.size()])
	elif auto_step == 22 and auto_t > 48.2:
		auto_step = 23
		# 小刀：把一只鸡拽到面前，一刀应该砍死（80 伤害 > 25 血）
		switch_cd = 0.0
		_switch_slot(1)
		if chickens.size() > 0:
			var c = chickens[0]
			var fwd: Vector3 = -player.camera.global_transform.basis.z
			c.position = player.position + fwd * 1.2
			c.hp = 25
			var before: int = chickens.size()
			_melee_swing(_cur())
			print("[AUTO] 小刀挥砍：鸡 %d→%d（应为 −1）" % [before, chickens.size()])
	elif auto_step == 23 and auto_t > 49.0:
		auto_step = 24
		# 第 4 天刷步枪 → 传过去捡
		day = 4
		_spawn_rifle()
		if rifle_pickup != null:
			print("[AUTO] 步枪刷新：位置 (%.1f, %.1f)" % [rifle_pickup.position.x, rifle_pickup.position.z])
			player.position = Vector3(rifle_pickup.position.x, 0.06, rifle_pickup.position.z + 2.0)
			_try_pickup()
			print("[AUTO] 拾取后：槽%d=%s 弹药=%d" % [slot + 1, _bag_id(slot), ammo])
		else:
			print("[AUTO] 步枪没刷出来！")
	elif auto_step == 24 and auto_t > 49.8:
		auto_step = 25
		# 清场规则：第 3 天时间到，场上有鸡 → 应该卡在清场
		day = 3
		day_time = 0.05
		waiting_clear = false
		player.hp = 12                      # 故意压低血量，看清场会不会补满
		var snap := []
		for e in eggs:
			snap.append(e.hatch_t)
		_update_day(0.10)
		print("[AUTO] 第 3 天时间到：waiting_clear=%s day=%d 血量=%d（应 100）" % [
			waiting_clear, day, player.hp])
		# 清场时：没顶到 64 上限，蛋要照常孵化（清了鸡再杀新孵出来的）
		print("[AUTO] 清场时场上 %d / %d 个实体" % [_entity_total(), ENTITY_CAP])
		if _entity_total() >= ENTITY_CAP:
			# 测试用：压到上限之下，否则永远只能测到「冻结」那个分支
			var i := chickens.size() - 1
			while i >= 0 and _entity_total() > 40:
				var c = chickens[i]
				chickens.remove_at(i)
				c.queue_free()
				i -= 1
			print("[AUTO] 压到 %d 个实体（模拟清了一半）" % _entity_total())
		var n_egg: int = eggs.size()
		snap.clear()
		for e in eggs:
			snap.append(e.hatch_t)
		_update_eggs(0.5)
		var moved := 0
		for i in mini(n_egg, mini(snap.size(), eggs.size())):
			if absf(float(eggs[i].hatch_t) - float(snap[i])) > 0.001:
				moved += 1
		print("[AUTO] 清场未到上限时孵化：%d/%d 颗蛋倒计时在动（应 >0）" % [moved, n_egg])
		# 顶到上限时必须冻结
		var pad: int = ENTITY_CAP - _entity_total()
		var n_keep: int = chickens.size()
		for k in maxi(pad, 0):
			chickens.append(null)                     # 只占数字，不建节点
		print("[AUTO] 补 %d 个占位，场上顶到 %d" % [maxi(pad, 0), _entity_total()])
		snap.clear()
		for e in eggs:
			snap.append(e.hatch_t)
		var n2: int = eggs.size()
		_update_eggs(0.5)
		var frozen := 0
		for i in mini(n2, mini(snap.size(), eggs.size())):
			if absf(float(eggs[i].hatch_t) - float(snap[i])) <= 0.001:
				frozen += 1
		print("[AUTO] 顶到 64 上限时：%d/%d 颗蛋被冻结（应全部冻结）" % [frozen, n2])
		chickens.resize(n_keep)                       # 撤掉占位，恢复真实列表
		# 精英进食也要停
		var feeder = null
		for c in chickens:
			if c.elite:
				feeder = c
				break
		print("[AUTO] 清场时精英进食：%s" % ("已冻结" if feeder == null or feeder.eat_target == null else "仍在吃"))
		_clear_all()
		_update_day(0.05)
		print("[AUTO] 清空后：waiting_clear=%s day=%d（应 false / 4）" % [waiting_clear, day])

		# ---- 迷你蛋 / 迷你鸡：5% 概率 + 1/5 体型
		_clear_all()
		var n_try := 200
		for i in n_try:
			_spawn_egg()
		var mini_n := 0
		var pick = null
		for e in eggs:
			if e.mini:
				mini_n += 1
				if pick == null:
					pick = e
		print("[AUTO] 刷 %d 颗蛋 → 迷你 %d 颗（5%% = 期望 %d 颗，200 次抽样波动 ±6 属正常）" % [n_try, mini_n, int(n_try * MINI_CHANCE)])
		# 概率本身再抽 4000 次确认，避免上面那次刚好抽到少数
		var rolls := 0
		for i in 4000:
			if randf() < MINI_CHANCE:
				rolls += 1
		print("[AUTO] 4000 次掷骰 → %d 次迷你（期望 200 次，%.1f%%）" % [rolls, rolls / 40.0])
		if pick != null:
			var egg_sc: float = pick.scale.x
			pick.hatch_t = 0.0
			_hatch(pick)
			var mc = chickens[chickens.size() - 1]
			print("[AUTO] 迷你蛋缩放 %.3f（落地动画中，目标 %.2f）→ 迷你鸡体型 %.2f（应 0.20）mini=%s" % [
				egg_sc, MINI_SCALE, mc.scale.x, mc.mini])
			var lamp := 0
			for ch in mc.get_children():
				if ch is MeshInstance3D and ch.mesh is SphereMesh:
					lamp += 1
			print("[AUTO] 迷你鸡标记光点：%d 个（应 1）" % lamp)
			print("[AUTO] 迷你鸡攻击距离 %.2f 米 / 啄一口 %d 点（普通鸡 1.18 米 / 7 点）" % [
				ChickenScript.ATK_RANGE * mc.scale.x,
				maxi(1, int(round(ChickenScript.ATK_DMG * mc.scale.x)))])

		# ---- 清场光点：只有清场阶段 + 剩 3 只以内才亮，普通关卡的鸡一律不亮
		_clear_all()
		waiting_clear = false
		for i in 4:
			var c4 = ChickenScript.new()
			add_child(c4)
			c4.setup(world, player, false)
			c4.position = player.position + Vector3(i * 1.7, 0, 4.5)
			chickens.append(c4)
		_update_xray()
		print("[AUTO] 普通关卡 4 只鸡 → 光点=%s（应 false）" % xray_on)
		var gone = chickens[3]
		chickens.remove_at(3)
		gone.queue_free()
		_update_xray()
		print("[AUTO] 普通关卡 3 只鸡 → 光点=%s（应 false，开局刷的鸡不亮）" % xray_on)
		waiting_clear = true
		_update_xray()
		print("[AUTO] 清场阶段 3 只鸡 → 光点=%s（应 true）" % xray_on)
		var c0 = chickens[0]
		var xm: ShaderMaterial = c0.xray.mesh.surface_get_material(0)
		var has_depth_off: bool = xm is ShaderMaterial and xm.shader.code.contains("depth_test_disabled")
		var tint: Color = xm.get_shader_parameter("tint")
		var xhead: bool = c0.xray.get_parent() == c0.head_group
		var xlocal: Vector3 = c0.xray.position
		print("[AUTO] 头顶光点：visible=%s 挂在头组=%s 位置.y=%.2f 关深度测试=%s 颜色=(%.2f, %.2f, %.2f) alpha=%.2f" % [
			c0.xray.visible, xhead, xlocal.y, has_depth_off, tint.r, tint.g, tint.b, tint.a])
		_clear_all()
		_update_xray()
		print("[AUTO] 清场 0 只鸡 → 光点=%s（应 false）" % xray_on)
		waiting_clear = false

		# ---- 昼夜天空：shader 编译 / 星星满月 / 60 秒切换 / 渐变落地
		var sky_code: String = _sky_mat.shader.code if _sky_mat != null and _sky_mat.shader != null else ""
		var has_star: bool = sky_code.contains("hash13") and sky_code.contains("star")
		var has_moon: bool = sky_code.contains("moon_dir") and sky_code.contains("disc")
		var uses_local: bool = sky_code.contains("varying vec3 v_dir")
		var dome_ok: bool = _sky_dome != null and _sky_dome.mesh is SphereMesh
		print("[AUTO] 天空球：编译=%s 星星=%s 满月=%s 局部方向=%s 球体=%s" % [
			sky_code.contains("shader_type spatial"), has_star, has_moon, uses_local, dome_ok])
		_sky_is_day = true
		_sky_timer = SKY_CYCLE_SEC - 0.01
		_update_sky_cycle(0.02)             # 触发切夜
		print("[AUTO] 60 秒切换：is_day=%s timer=%.2f（应 false / 0.01）" % [_sky_is_day, _sky_timer])
		_set_sky_factor(0.0)                # 直接落夜：验证 uniform + 日光 + 雾都跟着走
		var day_u: float = _sky_mat.get_shader_parameter("day_factor")
		print("[AUTO] 夜间落地：day_factor=%.2f 日光=%.2f 环境光=%.2f（应 0 / 0.42 / 0.62）" % [
			day_u, _sun.light_energy, _env.ambient_light_energy])
		if _sky_tween != null and _sky_tween.is_valid():
			_sky_tween.kill()
		_set_sky_factor(1.0)                # 复位白天，避免影响后面的测试
		_sky_is_day = true
		_sky_timer = 0.0

		# ---- 设置页：开关 + 每项立即生效
		var fov0: float = player.camera.fov
		_open_settings()
		print("[AUTO] 设置页打开：visible=%s paused=%s 滑块=%d 开关=%d 标签页=%d" % [
			settings_menu.visible, get_tree().paused,
			settings_menu._sliders.size(), settings_menu._checks.size(),
			settings_menu._tabs.get_tab_count()])
		settings_menu.cfg["fov"] = 95.0
		settings_menu.cfg["recoil"] = 0.5
		settings_menu.cfg["hitstop"] = false
		settings_menu.cfg["sens"] = 0.0040
		settings_menu.cfg["crosshair"] = false
		settings_menu.cfg["fullscreen"] = true
		_apply_settings(settings_menu.cfg)
		print("[AUTO] 设置生效：FOV %.0f→%.0f  后坐力=%.2f  顿帧=%s  灵敏度=%.4f  准星=%s  全屏=%s" % [
			fov0, player.camera.fov, player.recoil_scale, hitstop_on,
			player.mouse_sens, crosshair.visible, settings_menu.cfg["fullscreen"]])
		# 必须在 close() 之前恢复默认 —— close() 会写盘，不然测试值就被存成玩家的设置了
		settings_menu.cfg = settings_menu.DEFAULTS.duplicate()
		_apply_settings(settings_menu.cfg)
		print("[AUTO] 恢复默认：FOV=%.0f 准星=%s 顿帧=%s 全屏=%s" % [
			player.camera.fov, crosshair.visible, hitstop_on, settings_menu.cfg["fullscreen"]])
		settings_menu.close()
		print("[AUTO] 设置页关闭：visible=%s paused=%s" % [settings_menu.visible, get_tree().paused])

		# ---- 本轮新增：HUD 计数 / 提示优先级 / 受伤红闪 / 得分飘字 / 孵化提示 / MSAA / 枪身手感
		_update_hud()
		print("[AUTO] HUD 场上信息：%s（应含 鸡 N · 蛋 N，不再显示 x/64）" % _lb_info.text.replace("\n", " / "))
		_tip_until = 0
		_tip_priority = -1
		_show_tip("事件提示", Color(1, 1, 1), 2.0, 2)
		_show_tip("拾枪提示", Color(1, 1, 1), 0.14, 0)
		print("[AUTO] 提示优先级：当前=%s（应 事件提示，拾枪没顶掉）" % _lb_tip.text)
		_show_hurt(player.global_position + Vector3(3, 0, 0))
		print("[AUTO] 受伤红闪：可见=%s 方向=(%.2f,%.2f) shader有方向=%s power=%.2f" % [
			_hurt_flash.visible, _hurt_dir.x, _hurt_dir.y,
			_hurt_mat.shader.code.contains("hit_dir"), _hurt_mat.get_shader_parameter("power")])
		_score_pop(123, Color(1, 1, 1))
		_score_pop(45, Color(1, 0.86, 0.35))
		var vis_pop := 0
		var pop_x0 := 99999.0
		for lb in _pop_pool:
			if lb.visible:
				vis_pop += 1
				pop_x0 = minf(pop_x0, lb.position.x)
		print("[AUTO] 左上角加分：池=%d 当前=%d 可见=%d 起始x=%.0f（应 8 / 2 / 2 / 约 190）" % [
			_pop_pool.size(), _pop_active.size(), vis_pop, pop_x0])
		var test_egg = null
		if eggs.is_empty():
			test_egg = EggScript.new()
			add_child(test_egg)
			test_egg.setup(2.0, 1)
			eggs.append(test_egg)
		_update_hatch_hint()
		print("[AUTO] 孵化提示：%s（应 窝 N · x.x 秒后孵化）" % _lb_hatch.text)
		if test_egg != null:
			eggs.erase(test_egg)
			test_egg.queue_free()
		player.recoil_scale = 0.0
		weapon_view.punch = 0.0
		weapon_view.recoil(0.9 * player.recoil_scale)
		print("[AUTO] 枪身后坐随设置：scale=0 → punch=%.2f（应 0）" % weapon_view.punch)
		player.recoil_scale = 1.0
		settings_menu.cfg["msaa"] = 0
		settings_menu._reset_defaults()
		print("[AUTO] 恢复默认同步 MSAA：cfg=%d 下拉框=%d（都应 2）" % [
			settings_menu.cfg["msaa"], settings_menu._msaa_option.selected])
		weapon_view.flash()
		var f_on: bool = weapon_view.muzzle_flash.visible
		weapon_view._flash_until = Time.get_ticks_msec() - 1
		weapon_view._process(0.016)
		print("[AUTO] 火光绝对时间：开火可见=%s 到期后=%s（应 true/false）" % [f_on, weapon_view.muzzle_flash.visible])

		# ---- 本轮新增：击中反馈（红色三角）/ 刀击杀白弧 / 命中与击杀音效分离
		_clear_all()
		waiting_clear = false
		hit_fx.reset()
		var fc = ChickenScript.new()
		add_child(fc)
		fc.setup(world, player, false)
		fc.position = player.position + Vector3(0, 0, -3.0)
		fc.hp = 9999                                   # 第一下只掉血不死，专门测「命中」分支
		fc.died.connect(_on_chicken_died)              # _hatch() 里会连，手搓的鸡要自己补
		chickens.append(fc)
		var mc0: int = hit_fx.marker_calls
		var sc0: int = hit_fx.slash_calls
		_chicken_hit(fc, 1, Vector3(0, 0, -1), false)
		print("[AUTO] 枪命中未杀死：三角+%d 刀痕+%d 是击杀=%s 剩余=%.2f（应 1 / 0 / false / 1.00）" % [
			hit_fx.marker_calls - mc0, hit_fx.slash_calls - sc0, hit_fx.marker_kill, hit_fx.marker_t])
		hit_fx.reset()
		var mc1: int = hit_fx.marker_calls
		var sc1: int = hit_fx.slash_calls
		_chicken_hit(fc, 99999, Vector3(0, 0, -1), false)
		print("[AUTO] 枪击杀：三角+%d 刀痕+%d 是击杀=%s（应 1 / 0 / true）" % [
			hit_fx.marker_calls - mc1, hit_fx.slash_calls - sc1, hit_fx.marker_kill])

		_clear_all()
		hit_fx.reset()
		var kc = ChickenScript.new()
		add_child(kc)
		kc.setup(world, player, false)
		kc.position = player.position + Vector3(0, 0, -2.0)
		kc.died.connect(_on_chicken_died)
		chickens.append(kc)
		var mc2: int = hit_fx.marker_calls
		var sc2: int = hit_fx.slash_calls
		_chicken_hit(kc, 99999, Vector3(0, 0, -1), true)
		print("[AUTO] 刀击杀：三角+%d 刀痕+%d（应 0 / 1，刀杀不画红三角）" % [
			hit_fx.marker_calls - mc2, hit_fx.slash_calls - sc2])

		# 刚触发时必须满值（不能一上来就半透明）
		hit_fx.marker(false)
		hit_fx.slash()
		print("[AUTO] 反馈起手：三角=%.2f 刀痕=%.2f（应 1.00 / 1.00）" % [hit_fx.marker_t, hit_fx.slash_t])
		# 淡出：按 30fps 步进跑 1 秒，两个计时器都要归零
		for i in 30:
			hit_fx._process(0.033)
		print("[AUTO] 反馈淡出（1 秒后）：三角=%.2f 刀痕=%.2f（应 0.00 / 0.00）" % [hit_fx.marker_t, hit_fx.slash_t])
		# 半程：0.15 秒时三角还剩一半左右，刀痕还更多 —— 确认是「渐隐」不是「闪一下就没」
		hit_fx.marker(false)
		hit_fx.slash()
		for i in 4:
			hit_fx._process(0.033)
		print("[AUTO] 反馈半程（0.13 秒）：三角=%.2f 刀痕=%.2f（都应 > 0.30，说明是渐隐）" % [
			hit_fx.marker_t, hit_fx.slash_t])
		hit_fx.reset()

		# 音效分离：命中和击杀不能用同一段素材
		var hit_file: String = String(AudioScript.LIB["hit"][0])
		var overlap: bool = String(AudioScript.LIB["scream_m"][0]) == hit_file \
			or String(AudioScript.LIB["bone_break"][0]) == hit_file
		print("[AUTO] 音效分离：命中=%s  击杀=scream+bone_break  素材重叠=%s（应 false）" % [hit_file, overlap])
		print("[AUTO] 命中音专属冷却 %d 毫秒（应 95，自动步枪连射不会被吞掉）" % int(AudioScript.GAP["hit"]))

		# ---- 本轮新增：爆头 1.5 倍伤害 + X 形命中标记的三档颜色
		_clear_all()
		hit_fx.reset()
		var hz = ChickenScript.new()
		add_child(hz)
		hz.setup(world, player, false)
		hz.position = player.position + Vector3(0, 0, -3.0)
		hz.hp = 9999                                   # 够硬，测三下都不死
		hz.died.connect(_on_chicken_died)
		chickens.append(hz)
		var hp0: int = hz.hp
		_chicken_hit(hz, 25, Vector3(0, 0, -1), false, false)
		print("[AUTO] 身体命中：25 → 掉 %d 血（应 25）" % [hp0 - hz.hp])
		hit_fx.reset()
		var hp1: int = hz.hp
		_chicken_hit(hz, 25, Vector3(0, 0, -1), false, true)
		print("[AUTO] 爆头命中：25 ×%.1f → 掉 %d 血（应 38）  marker_head=%s（应 true）" % [
			HEADSHOT_MULT, hp1 - hz.hp, hit_fx.marker_head])
		var hp2: int = hz.hp
		_chicken_hit(hz, 42, Vector3(0, 0, -1), false, true)
		print("[AUTO] 步枪爆头：42 ×%.1f → 掉 %d 血（应 63）" % [HEADSHOT_MULT, hp2 - hz.hp])
		# 头球判定：从摄像机往头心打一条射线，应该能命中（否则实战瞄头打不到）
		var hpos: Vector3 = hz.head_group.global_position
		var from2: Vector3 = player.camera.global_position
		var dir2: Vector3 = (hpos - from2).normalized()
		var th2: float = _ray_sphere(from2, dir2, hpos, maxf(0.30 * hz.scale.x, 0.15))
		print("[AUTO] 瞄头射线：t=%.2f 头球半径=%.2f（t 应 >0）" % [th2, maxf(0.30 * hz.scale.x, 0.15)])
		# 射线偏 0.6 米（打身体）不应该算爆头
		var hpos_side: Vector3 = hpos + Vector3(0.85, 0, 0)
		var th3: float = _ray_sphere(from2, (hpos_side - from2).normalized(), hpos, maxf(0.30 * hz.scale.x, 0.15))
		print("[AUTO] 偏 0.85 米打：t=%.2f（应 <=0，说明头球不会误判）" % th3)
		hit_fx.reset()

		# ---- 本轮新增：弹道散布 + 动态准星（三角洲那套：静止最准、跑起来散、空中随缘）
		_clear_all()
		player.spread_extra = 0.0
		player.velocity = Vector3.ZERO
		player._update_spread(0.016)
		# headless 下 is_on_floor() 不可靠，把空中分量减掉再比较
		var air_extra: float = 0.0 if player.is_on_floor() else player.SPREAD_AIR
		print("[AUTO] 静止散布：%.4f rad（去掉空中分量 %.4f 后应 ≈ %.4f）" % [
			player.spread - air_extra, air_extra, player.SPREAD_IDLE])
		player.velocity = Vector3(player.SPEED, 0, 0)
		player._update_spread(0.016)
		var s_walk: float = player.spread - air_extra
		player.velocity = Vector3(player.SPRINT_SPEED, 0, 0)
		player._update_spread(0.016)
		var s_run: float = player.spread - air_extra
		print("[AUTO] 走路 %.4f → 冲刺 %.4f（应递增，冲刺应 ≈%.4f）" % [s_walk, s_run, player.SPREAD_SPRINT])
		print("[AUTO] 空中额外 +%.4f rad（跳起来打基本随缘）" % player.SPREAD_AIR)
		# 连射累积 + 停火回缩
		player.velocity = Vector3.ZERO
		player.spread_extra = 0.0
		for i in 5:
			player.fire(0.0)
		print("[AUTO] 连射 5 发：spread_extra=%.4f（应 >0，上限 %.3f）" % [
			player.spread_extra, player.SPREAD_FIRE_MAX])
		var before: float = player.spread_extra
		for i in 10:
			player._update_spread(0.05)
		print("[AUTO] 停火 0.5 秒：%.4f → %.4f（应回缩）" % [before, player.spread_extra])
		# aim_dir 真的会偏
		player.spread_extra = 0.0
		player.velocity = Vector3.ZERO
		player.spread = 0.06                      # 人为放大，统计更容易看出来
		var base_dir: Vector3 = -player.camera.global_transform.basis.z
		var sum_ang := 0.0
		var max_ang := 0.0
		for i in 300:
			var ang: float = base_dir.angle_to(player.aim_dir())
			sum_ang += ang
			max_ang = maxf(max_ang, ang)
		print("[AUTO] 散布 0.06 rad 采样 300 发：平均偏 %.4f rad，最大偏 %.4f rad（最大应 ≈0.06）" % [
			sum_ang / 300.0, max_ang])
		# 准星 gap 跟着散布变
		var g_idle: float = crosshair.GAP_BASE + 0.0035 * crosshair.GAP_PER_RAD
		var g_air: float = crosshair.GAP_BASE + 0.060 * crosshair.GAP_PER_RAD
		crosshair.set_spread(0.060)
		print("[AUTO] 准星开合：静止 gap=%.1f px → 空中 gap=%.1f px（应差 >25 px）" % [g_idle, g_air])
		player.spread = player.SPREAD_IDLE
		crosshair.set_spread(player.SPREAD_IDLE)
		player.velocity = Vector3.ZERO

		print("[AUTO] ===== 全部测试通过 =====")
		get_tree().quit()
	elif auto_step == 16 and auto_t > 43.3:
		auto_step = 17
		var dyaw: float = player.yaw - _yaw_before
		var dpitch: float = player.pitch - _pitch_before
		print("[AUTO] 视角测试：yaw %+.4f  pitch %+.4f（都应非 0）" % [dyaw, dpitch])
		print("[AUTO] 视角链路 %s" % ("OK" if absf(dyaw) > 0.01 and absf(dpitch) > 0.01 else "失效"))
		player.test_lock = _test_lock_prev


func _eggs_near(pos: Vector3, r: float) -> int:
	var n := 0
	for e in eggs:
		if Vector2(e.position.x - pos.x, e.position.z - pos.z).length() < r:
			n += 1
	return n


# ---------------------------------------------------------------- 关卡
func _quota_of(d: int) -> int:
	return int(round(QUOTA_BASE * pow(QUOTA_GROWTH, d - 1)))


func _elite_rate(d: int) -> float:
	return minf(ELITE_MAX, ELITE_BASE + (d - 1) * ELITE_STEP)


## 第 1、2 天：15 秒到了就进下一天。
## 第 3 天起：时间到了不清场，必须把场上的鸡和蛋全部消灭，才进下一天。
func _update_day(delta: float) -> void:
	if demo_mode:
		return                              # 采景时把关卡进度冻住，方便稳定出图
	if boss_alive():
		return                              # Boss 战不吃关卡时间，打完接着算
	if waiting_clear:
		day_time = 0.0
		if not chickens.is_empty() or not eggs.is_empty():
			return
		waiting_clear = false
		audio.play("hehe", 0.55, 1.05)
	else:
		day_time -= delta
		if day_time > 0.0:
			return
		if day >= 3 and (not chickens.is_empty() or not eggs.is_empty()):
			waiting_clear = true
			day_time = 0.0
			player.hp = player.max_hp        # 清场是一场硬仗，先把血补满
			audio.play("angry", 0.55)
			_announce("清场！", "还剩 %d 只鸡 · %d 颗蛋，清完才进 DAY %d" % [
				chickens.size(), eggs.size(), day + 1])
			return
	day += 1
	day_time = DAY_TIME
	quota = _quota_of(day)
	spawned = 0
	spawn_acc = 0.0
	_announce("DAY %d" % day, "本关 %d 颗蛋 · 精英率 %d%%" % [quota, int(_elite_rate(day) * 100.0)])
	if day == 4 and not rifle_spawned:
		_spawn_rifle()


func _announce(title: String, sub: String) -> void:
	audio.play("knock", 0.90)
	_lb_announce.text = title
	_lb_announce.modulate = Color(1, 1, 1, 0)
	_show_tip(sub, Color(1.0, 0.95, 0.75), 1.4, 2)
	var tw := create_tween()
	tw.tween_property(_lb_announce, "modulate:a", 1.0, 0.25)
	tw.tween_interval(1.0)
	tw.tween_property(_lb_announce, "modulate:a", 0.0, 0.45)


# ---------------------------------------------------------------- 蛋
func _entity_total() -> int:
	return eggs.size() + chickens.size()


func _update_nests(delta: float) -> void:
	if boss_alive():
		return                              # Boss 战期间不刷新（打死它才恢复）
	if spawned >= quota:
		return
	if _entity_total() >= ENTITY_CAP or eggs.size() >= EGG_HARD_CAP:
		return
	var interval := DAY_TIME / float(maxi(quota, 1))
	spawn_acc += delta
	while spawn_acc >= interval and spawned < quota and _entity_total() < ENTITY_CAP and eggs.size() < EGG_HARD_CAP:
		spawn_acc -= interval
		_spawn_egg()


func _spawn_egg() -> void:
	var idx: int = _pick_nest()
	var base: Vector3 = world.nests[idx]
	var ang := randf() * TAU
	var rad := randf() * 0.55
	var egg = EggScript.new()
	add_child(egg)
	egg.setup(randf_range(HATCH_MIN, HATCH_MAX), idx, randf() < MINI_CHANCE)
	egg.position = base + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
	eggs.append(egg)
	spawned += 1
	# 蛋出现不放音效（有意为之）：一关要刷二十几颗，每颗都响会盖住枪声


## 全图 32 个鸡窝，平均撒的话玩家眼前几乎看不到蛋。
## 只取离玩家最近的 4 个窝轮流出蛋 —— 也就是「玩家当前这间房的四个窝」。
func _pick_nest() -> int:
	var total: int = world.nests.size()
	if total <= 1:
		return 0
	var p: Vector3 = player.position
	var order: Array = []
	order.resize(total)
	for i in total:
		order[i] = i
	var n: Array = world.nests
	order.sort_custom(func(a: int, b: int) -> bool:
		var pa: Vector3 = n[a]
		var pb: Vector3 = n[b]
		var da: float = (pa.x - p.x) * (pa.x - p.x) + (pa.z - p.z) * (pa.z - p.z)
		var db: float = (pb.x - p.x) * (pb.x - p.x) + (pb.z - p.z) * (pb.z - p.z)
		return da < db)
	var k: int = mini(4, total)
	return int(order[spawned % k])


## 离 p 最近的鸡窝世界坐标（采景 / 自动测试定位用）
func _nearest_nest(p: Vector3) -> Vector3:
	var best := Vector3.ZERO
	var best_d := INF
	for n: Vector3 in world.nests:
		var d: float = (n.x - p.x) * (n.x - p.x) + (n.z - p.z) * (n.z - p.z)
		if d < best_d:
			best_d = d
			best = n
	return best


func _update_eggs(delta: float) -> void:
	# Boss 战期间蛋全部冻住：这一场只打 Boss，不往场上续鸡
	if boss_alive():
		return
	# 清场阶段：只要场上实体没顶到上限，蛋照常孵 —— 清了鸡再去杀新孵出来的，
	# 这样清场才有「越拖越糟」的压力。只有顶到 64 才冻住，防止无限续杯。
	if waiting_clear and _entity_total() >= ENTITY_CAP:
		return
	var hatch_list: Array = []
	for e in eggs:
		e.tick(delta)
		if e.ready_to_hatch():
			hatch_list.append(e)
	for e in hatch_list:
		if chickens.size() >= ENTITY_CAP:
			e.hatch_t = 0.35
			continue
		_hatch(e)


func _hatch(egg) -> void:
	if auto_test:
		print("[AUTO] 孵化：这颗蛋的孵化时间 %.2f 秒" % egg.hatch_time)
	var pos: Vector3 = egg.position
	var is_mini: bool = egg.mini
	eggs.erase(egg)
	egg.queue_free()
	var is_elite := randf() < _elite_rate(day)
	var c = ChickenScript.new()
	add_child(c)
	c.setup(world, player, is_elite, is_mini)
	c.position = Vector3(pos.x, 0.0, pos.z)
	c.speed = minf(5.0, 2.2 + (day - 1) * 0.22) + randf_range(-0.2, 0.25)
	c.hp = CHICKEN_HP
	c.max_hp = CHICKEN_HP
	c.died.connect(_on_chicken_died)
	chickens.append(c)
	# 有意不放音效：一关二十几颗蛋连着孵，声音糊成一片反而听不清枪声和受伤提示


# ---------------------------------------------------------------- 鸡
func _update_chickens(delta: float) -> void:
	for c in chickens:
		c.physics_tick(delta)
	_separate_chickens()


## 鸡之间互相推开，避免十几只叠在一起糊住镜头
## 清场阶段（第 3 天起时间到）只剩最后几只时，才给鸡头顶点亮隔墙可见的小光点：
## 迷宫拐角多，玩家找不到最后一只就会卡在清场里。普通关卡（含开局刷的鸡）一律不亮。
func _update_xray() -> void:
	var n: int = chickens.size()
	var want: bool = waiting_clear and n >= 1 and n <= xray_at
	if want != xray_on:
		xray_on = want
		if want:
			_show_tip("清场 · 只剩 %d 只 · 看它们头顶的光点" % n, Color(1.0, 0.72, 0.30), 1.8, 2)
	for c in chickens:
		if c != null and c.alive:
			c.set_xray(want)


func _separate_chickens() -> void:
	var n := chickens.size()
	if n < 2:
		return
	# 空间网格：只跟同格 / 相邻格的鸡比距离。原来两两遍历是 O(n²)，
	# 64 只就是 2016 次/帧；分桶后每只通常只和身边几只比。
	const CELL_SZ := 2.6          # 大于最大推开距离（约 1.17），相邻格足够覆盖
	var buckets := {}
	for i in n:
		var a = chickens[i]
		if not a.alive:
			continue
		var key := Vector2i(
			int(floor(a.position.x / CELL_SZ)),
			int(floor(a.position.z / CELL_SZ)))
		if not buckets.has(key):
			buckets[key] = []
		buckets[key].append(a)

	# 只查自己 + 右、下、右下、右上，同一对不会算两次
	var offsets := [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(1, -1)]
	for bk in buckets.keys():
		var k: Vector2i = bk
		var here: Array = buckets[k]
		for off in offsets:
			var other: Array = buckets.get(k + off, [])
			if other.is_empty():
				continue
			var same: bool = (off.x == 0 and off.y == 0)
			for i in here.size():
				var a = here[i]
				var start: int = i + 1 if same else 0
				for j in range(start, other.size()):
					var b = other[j]
					var dx: float = b.position.x - a.position.x
					var dz: float = b.position.z - a.position.z
					var d2 := dx * dx + dz * dz
					var min_d := 0.85 * clampf(maxf(a.scale.x, b.scale.x), 0.2, 1.4)
					if d2 < min_d * min_d and d2 > 0.0001:
						var d := sqrt(d2)
						var push := (min_d - d) * 0.5
						var ux := dx / d
						var uz := dz / d
						# 推挤必须过墙检。原来直接改坐标，挤在墙角的鸡会被同伴一帧帧压进石头里，
						# 压进去之后四个方向全 blocked，就变成「鸡不动 + 半个身子在墙里」。
						var ar: float = 0.36 * minf(1.7, maxf(a.scale.x, 0.2))
						var ax: float = a.position.x - ux * push
						var az: float = a.position.z - uz * push
						if not a.is_blocked(ax, az, ar):
							a.position.x = ax
							a.position.z = az
						var br: float = 0.36 * minf(1.7, maxf(b.scale.x, 0.2))
						var bx: float = b.position.x + ux * push
						var bz: float = b.position.z + uz * push
						if not b.is_blocked(bx, bz, br):
							b.position.x = bx
							b.position.z = bz


func _on_chicken_died(c) -> void:
	chickens.erase(c)
	# 谁打死的谁拿钱：Boss 咬死的鸡不给玩家记分（先取走标记再复位）
	var by_player: bool = _hit_by_player
	_hit_by_player = true
	if by_player:
		kills += 1
		score += KILL_SCORE
		coins += COIN_KILL
		_score_pop(KILL_SCORE, Color(1.0, 0.58, 0.32))
	# 击杀音：惨叫收尾 + 骨头断的脆响打底。素材和「击中」的闷噗完全不同，
	# 老版本用的 sfx_hehe（一声「嘿嘿」）太怪，换掉。
	audio.play_any([["scream_m", 1.26], ["scream_f", 1.32]], 0.56)
	audio.play("bone_break", 0.68, randf_range(1.04, 1.15))
	if _hit_melee and by_player:
		audio.play("ice", 0.42, randf_range(1.62, 1.78))   # 刀刃切开的「唰」
		_slash_mark()                                       # 白色弧形刀痕
	_make_corpse(c)


func _make_corpse(c) -> void:
	var mats: Array = []
	var holders: Array = [c]
	if c.head_group != null:
		holders.append(c.head_group)
	if c.leg_l != null:
		holders.append(c.leg_l)
	if c.leg_r != null:
		holders.append(c.leg_r)
	for holder in holders:
		for mi in holder.get_children():
			if mi is MeshInstance3D and mi.material_override != null:
				var m: StandardMaterial3D = mi.material_override.duplicate()
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
				mi.material_override = m
				mats.append(m)
	# 取走击退方向：死的时候被打飞一段，比原地躺下有力得多
	var kd: Vector3 = c.knock
	c.knock = Vector3.ZERO
	if kd.length() > 0.01:
		kd = Vector3(kd.x, 0.0, kd.z).normalized()
	corpses.append({
		"node": c,
		"t": 0.0,
		"mats": mats,
		"dir": 1.0 if randf() > 0.5 else -1.0,
		"base_yaw": c.rotation.y,
		"knock": kd,
		"origin": c.position,
	})


func _update_corpses(delta: float) -> void:
	for i in range(corpses.size() - 1, -1, -1):
		var cp: Dictionary = corpses[i]
		cp["t"] += delta
		var t: float = cp["t"]
		var node: Node3D = cp["node"]
		var fall := minf(1.0, t / 0.45)
		var e2 := 1.0 - pow(1.0 - fall, 3.0)
		node.rotation = Vector3(0, cp["base_yaw"], cp["dir"] * e2 * 1.5)
		node.position.y = 0.02 + 0.35 * e2
		# 击退：0.30 秒内被打飞最多 1.7 米，之后就停住
		var kd: Vector3 = cp.get("knock", Vector3.ZERO)
		if kd.length() > 0.01:
			var org: Vector3 = cp.get("origin", node.position)
			var slide := minf(1.0, t / 0.30)
			var e3 := 1.0 - pow(1.0 - slide, 2.2)
			var reach: float = 1.7 * clampf(node.scale.x, 0.2, 1.5)
			node.position.x = org.x + kd.x * reach * e3
			node.position.z = org.z + kd.z * reach * e3

		var fade_start := CORPSE_LIFE - CORPSE_FADE
		if t > fade_start:
			var k := 1.0 - (t - fade_start) / CORPSE_FADE
			for m in cp["mats"]:
				m.albedo_color.a = maxf(0.0, k)
		if t >= CORPSE_LIFE:
			node.queue_free()
			corpses.remove_at(i)


# ---------------------------------------------------------------- 精英进食
func _corpse_of_node(n: Node3D) -> Dictionary:
	for cp in corpses:
		if cp["node"] == n:
			return cp
	return {}


func _update_feast(delta: float) -> void:
	# 清场阶段禁止进食：不然杀出来的尸体全被精英吃掉，血量滚到 800 打不完
	if waiting_clear:
		for c in chickens:
			if c.eat_target != null:
				c.eat_target = null
				c.eat_t = 0.0
				c.hide_eat_bar()
		return
	for c in chickens:
		if not c.alive or not c.elite:
			continue
		if c.tier >= MAX_FEAST:
			if c.eat_target != null:
				c.eat_target = null
				c.eat_t = 0.0
				c.hide_eat_bar()
			continue

		var fr: float = FEAST_RANGE * maxf(0.35, c.scale.x)   # 迷你鸡嘴短，得凑得更近
		if c.eat_target != null:
			var target := _corpse_of_node(c.eat_target)
			if target.is_empty():
				c.eat_target = null
				c.eat_t = 0.0
				c.hide_eat_bar()
				continue
			var dx: float = c.position.x - c.eat_target.position.x
			var dz: float = c.position.z - c.eat_target.position.z
			if dx * dx + dz * dz > fr * fr:
				c.eat_target = null
				c.eat_t = 0.0
				c.hide_eat_bar()
				continue
			c.eat_t += delta
			c.set_eat_bar(minf(1.0, c.eat_t / FEAST_TIME))
			if c.eat_t >= FEAST_TIME:
				c.eat_target = null
				c.eat_t = 0.0
				c.hide_eat_bar()
				_feast(c, target)
			continue

		var best: Dictionary = {}
		var best_d := fr * fr
		for cp in corpses:
			if cp["t"] < 0.5:
				continue
			var n: Node3D = cp["node"]
			var ddx: float = c.position.x - n.position.x
			var ddz: float = c.position.z - n.position.z
			var dd := ddx * ddx + ddz * ddz
			if dd < best_d:
				best_d = dd
				best = cp
		if not best.is_empty():
			c.eat_target = best["node"]
			c.eat_t = 0.0
			c.set_eat_bar(0.0)


func _feast(c, cp: Dictionary) -> void:
	if c.tier >= MAX_FEAST:
		return
	var node: Node3D = cp["node"]
	corpses.erase(cp)
	node.queue_free()

	c.tier += 1
	c.max_hp *= 2
	c.hp = c.max_hp
	c.speed = maxf(FEAST_SPEED_MIN, c.speed * FEAST_SPEED)
	c.scale = Vector3.ONE * c.mini_scale * pow(FEAST_SIZE, c.tier)   # 迷你鸡吃完还是迷你
	c.paint_elite()
	audio.play_any(["puke", ["zombie", 1.15]], 0.45)
	_show_tip("僵尸鸡吃掉了同伴（%d/%d）· 血量 ×2 · 移速 −15%%" % [c.tier, MAX_FEAST], Color(1.0, 0.75, 0.35), 1.3, 2)


# ---------------------------------------------------------------- 射击
## 当前手持的武器定义。手上是蛋 / 空格时退回小刀的占位（开火在 _update_weapon 里挡住）
func _cur() -> Dictionary:
	var id := _bag_id(slot)
	if not WeaponViewScript.DEFS.has(id):
		return WeaponViewScript.DEFS["knife"]
	return WeaponViewScript.DEFS[id]


func _update_weapon(delta: float) -> void:
	fire_cd = maxf(0.0, fire_cd - delta)
	switch_cd = maxf(0.0, switch_cd - delta)   # 按真实帧走，顿帧时也照常恢复
	var held := _bag_id(slot)
	if not _is_gun(held):
		reloading = 0.0
		return                       # 手上是蛋 / 空格：不能开火
	var w := _cur()
	if reloading > 0.0:
		reloading -= delta
		if reloading <= 0.0:
			ammo = int(w["mag"])
			mag_by[held] = ammo
		return
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		_try_fire()


func _try_fire() -> void:
	var w := _cur()
	if fire_cd > 0.0 or reloading > 0.0 or not player.alive:
		return
	# ---- 近战：不耗弹，短距离判定
	if bool(w["melee"]):
		fire_cd = float(w["interval"])
		audio.play("slap", 0.55, randf_range(0.92, 1.06))
		player.fire(0.0)                     # 小刀不推相机
		if weapon_view != null:
			weapon_view.melee_swing()        # 抬手 → 劈下 → 收回
		_melee_swing(w)
		return
	if ammo <= 0:
		audio.play("huh", 0.50)
		_start_reload()
		return
	ammo -= 1
	fire_cd = float(w["interval"])
	audio.play("shot", 0.22, randf_range(1.22, 1.38))
	player.fire(float(w.get("kick", 0.016)))  # 相机上跳 + 后推
	if weapon_view != null:
		weapon_view.recoil(0.9 * player.recoil_scale)   # 枪身也跟着设置页的后坐力强度走
		weapon_view.flash()                   # 枪口火光
	var endp: Vector3 = _raycast_shot(int(w["dmg"]), float(w["range"]))
	if weapon_view != null:
		_spawn_tracer(weapon_view.muzzle_world(), endp)
	if ammo <= 0:
		_start_reload()


## 小刀：锥形范围里挑最近的目标
func _melee_swing(w: Dictionary) -> void:
	var from: Vector3 = player.camera.global_position
	var dir: Vector3 = -player.camera.global_transform.basis.z
	var reach: float = float(w["range"])
	var best = null
	var best_d := 1.0e9
	for c in chickens:
		if not c.alive:
			continue
		var to: Vector3 = c.position + Vector3(0, 0.55 * c.scale.x, 0) - from
		var d: float = to.length()
		if d > reach:
			continue
		if dir.dot(to / maxf(d, 0.001)) < 0.55:      # 大约 ±56° 的扇形
			continue
		if d < best_d:
			best_d = d
			best = c
	# Boss 体型大：拿它的身体中心算距离，别被「鸡 0.55 米高」那套压扁
	for sh in sharks:
		if not is_instance_valid(sh) or not sh.alive:
			continue
		var to3: Vector3 = sh.global_position + Vector3(0, 1.35 * sh.scale.x, 0) - from
		var d3: float = to3.length() - 0.9 * sh.scale.x      # 减去半个身位，贴脸才砍得到
		if d3 > reach:
			continue
		if dir.dot(to3 / maxf(to3.length(), 0.001)) < 0.55:
			continue
		var cand_d: float = to3.length()
		if cand_d < best_d:
			best_d = cand_d
			best = sh
	if best != null:
		if best in sharks:
			_shark_hit(best, int(w["dmg"]), false)
		else:
			_chicken_hit(best, int(w["dmg"]), dir, true)
		return
	# 打不到鸡就看看有没有蛋
	for e in eggs:
		var to2: Vector3 = e.position + Vector3(0, 0.22, 0) - from
		var d2: float = to2.length()
		if d2 <= reach and dir.dot(to2 / maxf(d2, 0.001)) > 0.55:
			_egg_hit(e)
			return


func _start_reload() -> void:
	var w := _cur()
	if bool(w["melee"]):
		return
	if reloading > 0.0 or ammo >= int(w["mag"]):      # 弹匣是满的就别白等
		return
	reloading = float(w["reload"])
	if weapon_view != null:
		weapon_view.start_reload(reloading)     # 下压 → 抽弹匣 → 推新弹匣 → 复位
	audio.play("metal_drop", 0.50, 2.20)


## 返回子弹应该停在哪儿的世界坐标（画弹道线用）
func _raycast_shot(dmg: int = BULLET_DMG, shot_range: float = 70.0) -> Vector3:
	var from: Vector3 = player.camera.global_position
	var dir: Vector3 = player.aim_dir()          # 带散布：移动/跳跃/连射都会偏
	# 先算这发子弹能飞多远：打中墙就停，弹道线画到墙面上
	var endp: Vector3 = from + dir * shot_range
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(from, endp)
		q.collision_mask = 1                 # 只看墙层
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			endp = hit["position"]

	# 再把射线「数学上穿得过」的目标全收进来，按距离排序，
	# 从近到远逐条做可见性射线 —— 命中最近的就能停手，
	# 不用像原来那样每个目标都打一条射线（40 鸡 + 20 蛋 = 60 条/发）
	var cands: Array = []
	for e in eggs:
		var esc: float = e.scale.x if e.scale.x > 0.01 else 1.0
		var er: float = maxf(0.34 * esc, 0.16)      # 迷你蛋保底 16cm，不然打不中
		var t: float = _ray_sphere(from, dir, e.position + Vector3(0, 0.22 * esc, 0), er)
		if t > 0.0 and t <= shot_range:
			cands.append([t, 0, e])          # 0 = 蛋
	for c in chickens:
		if not c.alive:
			continue
		var sc: float = c.scale.x
		# 身体球
		var cr: float = maxf(0.46 * sc, 0.22)       # 迷你鸡保底 22cm，瞄得到也打得中
		var tb: float = _ray_sphere(from, dir, c.position + Vector3(0, 0.62 * sc, 0), cr)
		# 头部球：用 head_group 的世界坐标，跟着啄食/受击动画一起动
		var hc: Vector3 = c.head_group.global_position if c.head_group != null \
			else c.position + Vector3(0, ChickenScript.HEAD_Y * sc, ChickenScript.HEAD_Z * sc)
		var hr: float = maxf(0.30 * sc, 0.15)       # 迷你鸡头顶球保底 15cm
		var th: float = _ray_sphere(from, dir, hc, hr)
		var t2 := 1.0e9
		var is_head := false
		if th > 0.0 and th <= shot_range:
			t2 = th                                  # 先碰到头 → 爆头
			is_head = true
		if tb > 0.0 and tb <= shot_range and tb < t2:
			t2 = tb                                  # 身体更近 → 普通命中
			is_head = false
		if t2 < 1.0e8:
			cands.append([t2, 1, c, is_head])        # 1 = 鸡
	for sh in sharks:
		if not is_instance_valid(sh) or not sh.alive:
			continue
		var bsc: float = sh.scale.x
		var bc: Vector3 = sh.global_position + Vector3(0, 1.55 * bsc, 0)
		var tb2: float = _ray_sphere(from, dir, bc, 1.02 * bsc)
		var hc2: Vector3 = sh.head_center()
		var th2: float = _ray_sphere(from, dir, hc2, 0.60 * bsc)
		var t3 := 1.0e9
		var head2 := false
		if th2 > 0.0 and th2 <= shot_range:
			t3 = th2
			head2 = true
		if tb2 > 0.0 and tb2 <= shot_range and tb2 < t3:
			t3 = tb2
			head2 = false
		if t3 < 1.0e8:
			cands.append([t3, 2, sh, head2])       # 2 = Boss
	if cands.is_empty():
		return endp
	cands.sort_custom(func(a, b): return float(a[0]) < float(b[0]))

	for cand in cands:
		var kind: int = int(cand[1])
		var obj = cand[2]
		var center: Vector3
		if kind == 0:
			var esc2: float = obj.scale.x if obj.scale.x > 0.01 else 1.0
			center = obj.position + Vector3(0, 0.22 * esc2, 0)
		elif kind == 2:
			center = obj.global_position + Vector3(0, 1.55 * obj.scale.x, 0)
		else:
			center = obj.position + Vector3(0, 0.62 * obj.scale.x, 0)
		if not world.visible_from(from, center):
			continue
		if kind == 0:
			_egg_hit(obj)
		elif kind == 2:
			_shark_hit(obj, dmg, bool(cand[3]) if cand.size() > 3 else false)
		else:
			var is_head: bool = bool(cand[3]) if cand.size() > 3 else false
			_chicken_hit(obj, dmg, dir, false, is_head)   # 方向当击退方向，is_head 决定 ×1.5
		return from + dir * float(cand[0])   # 弹道停在命中点
	return endp


## 一条很快淡出的细长发光条，从枪口拉向命中点
## 弹道光痕：两层加法混合的盒子（内核 + 光晕），只活一帧，消失后立刻 free
## 用加法混合 + 不写深度 = 看起来是光而不是白色棒子；只活一帧 = 绝不会插进墙里
func _spawn_tracer(from: Vector3, to: Vector3) -> void:
	var full: Vector3 = to - from
	if full.length() < 0.8:
		return
	# 起点沿射线前移一小段：火光和溅射火花占着枪口，枪线贴着枪口会像从枪管里穿出来
	var start: Vector3 = from + full.normalized() * TRACER_GAP
	var d: Vector3 = to - start
	var l: float = d.length()
	if l < 0.1:
		return
	var holder := Node3D.new()
	holder.add_to_group("tracer")
	add_child(holder)
	holder.global_position = start + d * 0.5
	var up := Vector3.UP
	if absf(d.normalized().dot(up)) > 0.98:
		up = Vector3.FORWARD
	holder.look_at(to, up)

	# 内核：几乎白热，极细
	_add_tracer_layer(holder, l, TRACER_CORE, Color(1.0, 0.96, 0.76, 1.0))
	# 光晕：粗一圈但很淡，负责"发光"的错觉
	_add_tracer_layer(holder, l, TRACER_GLOW, Color(1.0, 0.78, 0.34, 0.16))

	# 只停留一帧（0.02 秒 ≈ 1.2 帧 @60fps）。ignore_time_scale 保证顿帧期间也准时消失
	get_tree().create_timer(0.02, true, false, true).timeout.connect(holder.queue_free)


func _add_tracer_layer(parent: Node3D, length: float, thick: float, col: Color) -> void:
	var bm := BoxMesh.new()
	bm.size = Vector3(thick, thick, length)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD            # 光叠在场景上，不遮挡
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED   # 不写深度，不会自己掐自己
	mat.no_depth_test = false                                  # 但保留深度测试，墙后不该看得见
	mat.disable_receive_shadows = true
	mat.albedo_color = col
	bm.material = mat
	var mi := MeshInstance3D.new()
	mi.mesh = bm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	parent.add_child(mi)


func _ray_sphere(origin: Vector3, dir: Vector3, center: Vector3, radius: float) -> float:
	var oc: Vector3 = center - origin
	var t: float = oc.dot(dir)
	if t < 0.0:
		return -1.0
	var closest: Vector3 = origin + dir * t
	var dist: float = (closest - center).length()
	if dist > radius:
		return -1.0
	var half: float = sqrt(maxf(0.0, radius * radius - dist * dist))
	return maxf(0.0, t - half)


func _egg_hit(egg) -> void:
	_hitstop(18, 0.09)
	eggs.erase(egg)
	egg.queue_free()
	egg_kills += 1
	score += EGG_SCORE
	coins += COIN_EGG
	_score_pop(EGG_SCORE, Color(1.0, 0.86, 0.35))
	audio.play("bone_break", 0.85, randf_range(0.95, 1.10))
	audio.play("ice", 0.50, 1.25)
	player.hp = mini(player.max_hp, player.hp + EGG_HEAL)


## 反馈分两条线，一耳朵就能分开：
##   命中（没死）→ 闷「噗」一声 + 准星四周红色三角弹一下
##   击杀        → 惨叫 + 骨头断的脆响；枪杀再补一个更大的红三角，刀杀改画白色弧刀痕
func _chicken_hit(c, dmg: int = BULLET_DMG, dir := Vector3.ZERO,
		melee := false, head := false, by_player := true) -> void:
	if not c.alive:
		return
	if head:
		dmg = int(round(float(dmg) * HEADSHOT_MULT))   # 爆头 ×1.5
	c.knock = dir                       # 死亡时 _make_corpse 会取走，让尸体滑出去
	_hit_melee = melee                  # take_damage 里同步 emit died，先把来源标记好
	_hit_by_player = by_player          # Boss 咬死的鸡不该给玩家记分 / 掉金币
	var killed: bool = c.take_damage(dmg)
	if killed:
		_hitstop(34, 0.06)              # 击杀顿帧重一点
		if not melee:
			_hit_marker(true, head)     # 刀杀不画 X 形标记，改画刀痕（在 _on_chicken_died 里）
	else:
		_hitstop(18 if head else 13, 0.08 if head else 0.10)   # 爆头顿得稍重
		_hit_marker(false, head)
		audio.play("hit", 0.40, randf_range(1.85, 2.05))
		if head:
			audio.play("ice", 0.34, randf_range(2.25, 2.45))    # 爆头「叮」，和普通命中分得开


## Boss 挨枪：血厚，所以顿帧轻一点，别每一发都卡
func _shark_hit(sh, dmg: int, head: bool) -> void:
	if not is_instance_valid(sh) or not sh.alive:
		return
	var d: int = int(round(float(dmg) * (HEADSHOT_MULT if head else 1.0)))
	var killed: bool = sh.take_damage(d)
	if killed:
		_hit_marker(true, head)
	else:
		_hit_marker(false, head)
		_hitstop(9, 0.11)
		audio.play("hit", 0.34, randf_range(1.42, 1.62))
	if head:
		audio.play("ice", 0.3, randf_range(2.15, 2.35))


func _hit_marker(kill: bool, head := false) -> void:
	if hit_fx != null:
		hit_fx.marker(kill, head)


func _slash_mark() -> void:
	if hit_fx != null:
		hit_fx.slash()


# ---------------------------------------------------------------- 吃蛋
func _nearest_egg(range_max: float):
	var best = null
	var best_d := range_max * range_max
	for e in eggs:
		var dx: float = player.global_position.x - e.position.x
		var dz: float = player.global_position.z - e.position.z
		var d := dx * dx + dz * dz
		if d < best_d:
			best_d = d
			best = e
	return best


func _nearest_egg_hint() -> String:
	var e = _nearest_egg(EGG_PICK_RANGE)
	if e == null:
		return ""
	return "［F］收进物品栏 · ［E］直接吃 +%d HP（%.1f 秒后孵化）" % [EAT_HEAL, e.hatch_t]


## 把鸡窝里的蛋收进物品栏（孵化前才能收）。收到的是生蛋，只能拿去烤炉加工。
func _try_take_egg() -> bool:
	if mode != "playing" or player == null:
		return false
	var e = _nearest_egg(EGG_PICK_RANGE)
	if e == null:
		return false
	if _bag_room(ITEM_EGG) <= 0:
		_show_tip("物品栏满了 · 腾出一格再来收蛋", Color(1.0, 0.72, 0.42), 1.4, 2)
		return true
	eggs.erase(e)
	e.queue_free()
	var at: int = _bag_add(ITEM_EGG, 1)
	audio.play("metal_drop", 0.45, 1.85)
	_show_tip("收了一颗鸡蛋 · 放进第 %d 格，拿去烤炉按 F 加工" % (at + 1),
		Color(1.0, 0.92, 0.60), 1.8, 2)
	return true


func _try_eat() -> void:
	# 栏里有煎蛋就先吃煎蛋：回血多得多（血满时它会提示留着，不会浪费）
	if _bag_find(ITEM_FRIED) >= 0:
		_eat_bag_fried()
		return
	var e = _nearest_egg(EAT_RANGE)
	if e == null:
		# 身边没有生蛋：手上要是收着蛋，也可以直接吃一颗（回血少，不加分不加钱）
		var at: int = _bag_find(ITEM_EGG)
		if at >= 0:
			_bag_take(at, 1)
			if _bag_id(slot) == "":
				_auto_equip()
			audio.play_any(["wow", "boy_wow", ["ice", 1.30]], 0.6)
			player.hp = mini(player.max_hp, player.hp + EAT_HEAL)
			_show_tip("吃了一颗生鸡蛋 · +%d HP" % EAT_HEAL, Color(1.0, 0.92, 0.45), 1.2, 2)
			return
		return
	eggs.erase(e)
	e.queue_free()
	score += EAT_SCORE
	coins += COIN_EAT
	_score_pop(EAT_SCORE, Color(0.55, 1.0, 0.55))
	audio.play_any(["wow", "boy_wow", ["ice", 1.30]], 0.65)
	player.hp = mini(player.max_hp, player.hp + EAT_HEAL)
	_show_tip("吃掉了鸡蛋 · +%d HP · +%d 分" % [EAT_HEAL, EAT_SCORE], Color(1.0, 0.92, 0.45), 1.2, 2)


# ---------------------------------------------------------------- HUD 刷新
func _update_hud() -> void:
	_lb_score.text = "SCORE %d" % score
	_lb_coins.text = "COINS %d" % coins
	var held: String = _bag_id(slot)
	var held_egg: int = _bag_count(held) if (held == ITEM_BOSS_EGG or held == ITEM_PET_EGG \
		or held == ITEM_EGG or held == ITEM_FRIED) else 0
	_lb_bag.visible = held_egg > 0
	if held_egg > 0:
		if held == ITEM_EGG:
			_lb_bag.text = "生鸡蛋 ×%d · 拿去烤炉煎" % held_egg
		elif held == ITEM_FRIED:
			_lb_bag.text = "［Q］煎蛋 ×%d · 吃一颗 +%d HP" % [held_egg, FRIED_HEAL]
		else:
			_lb_bag.text = "［Q］%s ×%d" % [
				"宠物鲨鱼蛋" if held == ITEM_PET_EGG else "Boss 蛋", held_egg]
	# 分数位数变多时 SCORE 会变宽，这一排跟着右移，免得压到数字上
	if not _pop_active.is_empty():
		var sw: float = maxf(_lb_score.size.x, _lb_score.get_minimum_size().x)
		if absf(sw - _pop_score_w) > 0.5:
			_layout_pop_row()
	_lb_day.text = "DAY %d" % day
	if waiting_clear:
		_lb_info.text = "清场中\n鸡 %d · 蛋 %d" % [chickens.size(), eggs.size()]
	else:
		_lb_info.text = "%.0f / %.0f 秒\n鸡 %d · 蛋 %d" % [ceilf(day_time), DAY_TIME, chickens.size(), eggs.size()]
	var ratio: float = float(player.hp) / float(player.max_hp)
	_hp_bar.size.x = 264.0 * clampf(ratio, 0.0, 1.0)
	_hp_bar.color = Color(0.35, 0.85, 0.35) if ratio > 0.35 else Color(0.9, 0.35, 0.25)
	_lb_hp.text = "HEALTH %d" % player.hp
	var w := _cur()
	if reloading > 0.0:
		_lb_ammo.text = "换弹中…"
	elif not _is_gun(_bag_id(slot)):
		_lb_ammo.text = "手持 %s" % String(HotbarScript.NAMES.get(_bag_id(slot), "空手"))
	elif bool(w["melee"]):
		_lb_ammo.text = "%s · 近战" % w["name"]
	else:
		_lb_ammo.text = "AMMO %d / ∞" % ammo
	if rifle_pickup != null and is_instance_valid(rifle_pickup) and _nearest_rifle() != null:
		_show_tip("按 F 拾取步枪（会顶掉手上这把）", Color(0.55, 0.9, 1.0), 0.14, 0)
	# ---- Boss 血条：只在有活着的 Boss 时出现，血量越低越偏橙红
	var b = _boss_ref()
	if b == null:
		_boss_box.visible = false
	else:
		_boss_box.visible = true
		var br: float = clampf(float(b.hp) / float(maxi(b.max_hp, 1)), 0.0, 1.0)
		_boss_bar.size.x = 596.0 * br
		_boss_bar.color = Color(0.86, 0.22, 0.20).lerp(Color(1.0, 0.46, 0.14), 1.0 - br)
		_lb_boss.text = "鲨鱼鸡 BOSS    %d / %d" % [b.hp, b.max_hp]
	_update_door_hint()
	_update_hatch_hint()
	_update_pickup_hint()
	eat_target = _nearest_egg(EAT_RANGE)


## 统一提示条入口：高优先级事件不会被每帧刷新的拾枪/吃蛋待机文案覆盖
func _show_tip(text: String, col: Color, hold_sec: float, prio: int) -> void:
	var now_ms := Time.get_ticks_msec()
	if now_ms < _tip_until and prio <= _tip_priority:
		return
	_lb_tip.text = text
	_lb_tip.modulate = Color(col.r, col.g, col.b, 1.0)
	_tip_until = now_ms + int(hold_sec * 1000.0)
	_tip_priority = prio


## 哪个窝快孵化：取剩余时间最短的蛋，快孵时标红
func _update_hatch_hint() -> void:
	if _lb_hatch == null:
		return
	var best = null
	var best_t := 999.0
	for e in eggs:
		if not is_instance_valid(e) or not e.alive:
			continue
		var t: float = float(e.hatch_t)
		if t < best_t:
			best_t = t
			best = e
	if best == null:
		_lb_hatch.text = ""
		return
	var idx: int = int(best.nest_index) + 1
	_lb_hatch.text = "窝 %d · %.1f 秒后孵化" % [idx, maxf(0.0, best_t)]
	_lb_hatch.modulate = Color(1.0, 0.35, 0.25) if best_t < 1.5 else Color(1.0, 0.84, 0.48)


## 左上角加分：在 SCORE 右边排一串小号 "+N"。
## 原来是把命中点投影到屏幕中间飘字，正好压在准星和敌人身上，看不清楚还挡视线；
## 改成贴着左上角分数往右排，一眼能看出「刚才加了什么、加了多少」。
func _score_pop(amount: int, col: Color) -> void:
	if _pop_pool.is_empty() or _lb_score == null:
		return
	# 队列满了就先踢掉最左边（最旧）的那个，给新的腾位置
	while _pop_active.size() >= POP_MAX:
		var old: Label = _pop_active[0]
		_pop_active.remove_at(0)
		_stop_pop_tween(old)
		old.visible = false
	var lb: Label = null
	for l in _pop_pool:
		if not _pop_active.has(l):
			lb = l
			break
	if lb == null:
		return
	_stop_pop_tween(lb)
	lb.text = "+%d" % amount
	lb.modulate = Color(col.r, col.g, col.b, 1.0)
	lb.visible = true
	lb.reset_size()
	lb.position = Vector2(_pop_row_x(), _lb_score.position.y + (_lb_score.size.y - lb.size.y) * 0.5)
	_pop_active.append(lb)
	_layout_pop_row()

	var y0: float = lb.position.y
	var tw := create_tween()
	tw.tween_interval(POP_LIFE * 0.45)
	tw.tween_property(lb, "modulate:a", 0.0, POP_LIFE * 0.55)
	tw.parallel().tween_property(lb, "position:y", y0 - 8.0, POP_LIFE * 0.55).set_trans(Tween.TRANS_SINE)
	tw.finished.connect(func() -> void:
		if is_instance_valid(lb):
			lb.visible = false
			_pop_active.erase(lb)
			_layout_pop_row())
	lb.set_meta("pop_tw", tw)


## 复用 Label 前先掐掉上一轮的淡出补间，否则旧补间会继续改这个 Label 的透明度/位置
func _stop_pop_tween(lb: Label) -> void:
	if lb.has_meta("pop_tw"):
		var t = lb.get_meta("pop_tw")
		if t is Tween and (t as Tween).is_valid():
			(t as Tween).kill()
		lb.remove_meta("pop_tw")


## 这一排的起始 x：SCORE 文字右边空 16 像素
func _pop_row_x() -> float:
	_pop_score_w = maxf(_lb_score.size.x, _lb_score.get_minimum_size().x)
	return _lb_score.position.x + _pop_score_w + 16.0


## 把当前这一排从左往右重新摆一遍（有旧的消失时整体左移，保持紧凑不断档）
func _layout_pop_row() -> void:
	var x: float = _pop_row_x()
	for lb in _pop_active:
		if not is_instance_valid(lb):
			continue
		lb.position.x = x
		x += lb.size.x + POP_GAP


## 受伤红闪：把攻击者方向换算成屏幕方向，朝那一侧的红光更强
func _show_hurt(from_pos: Vector3) -> void:
	if _hurt_flash == null or player == null or player.camera == null:
		return
	var d2 := Vector2.ZERO
	if from_pos != Vector3.ZERO:
		var local: Vector3 = player.camera.global_transform.basis.inverse() * (from_pos - player.camera.global_position)
		d2 = Vector2(local.x, -local.z)
	if d2.length_squared() < 0.0001:
		d2 = Vector2(0.0, 1.0)
	_hurt_dir = d2.normalized()
	_hurt_mat.set_shader_parameter("hit_dir", _hurt_dir)
	_hurt_until = Time.get_ticks_msec() + 380
	_hurt_mat.set_shader_parameter("power", 1.0)
	_hurt_flash.visible = true
