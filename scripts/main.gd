extends Node3D

const UIFonts := preload("res://scripts/ui/ui_fonts.gd")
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
const HudPlateScript := preload("res://scripts/ui/hud_plate.gd")
const HpBarScript := preload("res://scripts/ui/hp_bar.gd")
const HudMeterScript := preload("res://scripts/ui/hud_meter.gd")
const HudPipsScript := preload("res://scripts/ui/hud_pips.gd")
const HudStripScript := preload("res://scripts/ui/hud_strip.gd")
const HudKeycapScript := preload("res://scripts/ui/hud_keycap.gd")
const HudTipScript := preload("res://scripts/ui/hud_tip.gd")
const HudComboScript := preload("res://scripts/ui/hud_combo.gd")
const HudLowHpScript := preload("res://scripts/ui/hud_low_hp.gd")
const BossIncubatorScript := preload("res://scripts/boss_incubator.gd")
const ChickenCageScript := preload("res://scripts/chicken_cage.gd")
const SharkGrenadeScript := preload("res://scripts/shark_grenade.gd")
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
const CHICKEN_SPEED_BOOST := 1.2   # 全体鸡移速 +20%（难度上调）
const SMART_CHICKEN_CHANCE := 0.18 # 普通鸡里有 18% 孵成「开智鸡」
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
const BOSS_EGG_COST := 150        # Boss 蛋（放地上孵 3 分钟，孵出一只敌对鲨鱼鸡 Boss）
const CAGE_COST := 120            # 鸡笼（丢出去扣住一只鸡，可以反复回收）
const CAGE_RETRIEVE_RANGE := 2.6  # 走多近能按 F 把地上的鸡笼收回来

## ---- 物品栏：5 格，枪和蛋混着放 ----
const BAG_SLOTS := 5
const ITEM_EGG := "egg"               # 鸡窝里捡的生蛋：只能上锅，不能直接换成钱
const ITEM_FRIED := "fried"           # 煎蛋：上锅即时出餐，只回血
const ITEM_BOSS_EGG := "boss_egg"     # 召唤蛋：骷髅摊 150 买，按 E 放地上孵化 3 分钟
const ITEM_PET_EGG := "pet_egg"       # 鲨鱼鸡宝宝蛋：打死 Boss 掉落，基因站 / 装备站的兑换材料
const ITEM_SHARK_GUN := "shark_gun"   # 装备兑换站换的鲨鱼榴弹
const ITEM_CAGE := "cage"             # 鸡笼：骷髅摊 120 买，手持按 F 丢出去扣鸡
const GUNS := ["pistol", "knife", "rifle", ITEM_SHARK_GUN]
const BAG_STACK := {ITEM_EGG: 9, ITEM_FRIED: 9, ITEM_BOSS_EGG: 9, ITEM_PET_EGG: 9, ITEM_CAGE: 1}   # 蛋能叠，枪和鸡笼一格一件
const SWITCH_CD := 0.2                # 切枪冷却：连续切刀不再刷新挥刀间隔（防止攻速叠加）
const MELEE_DOT := 0.35               # 小刀命中扇形：cos(70°)，比原来的 ±56° 更宽

## ---- 鲨鱼鸡 Boss ----
## 击杀掉「鲨鱼鸡宝宝蛋」（升级材料），金币按这颗召唤蛋售价的一半返还。
## 以后加第二种 Boss 时，把这里换成 "按 boss 类型取 BOSS_EGG_COST / 2" 即可，别写死成 200。
const BOSS_COIN_DROP := BOSS_EGG_COST / 2   # 75：Boss 蛋 150 的一半
const BOSS_BABY_EGG_DROP := 1     # 击杀掉落 1 颗「鲨鱼鸡宝宝蛋」——它才是升级材料
const PET_MAX := 2                # 同时最多带两只宠物鲨鱼鸡
const PICKUP_RANGE := 2.0         # 走到多近自动捡起掉落物

## ---- 基因药剂（基因提取站）----
## 每瓶永久：生命上限 +10%、伤害 +7%、移速 +8%，单局最多 5 瓶。
const GENE_MAX := 5
const GENE_HP_STEP := 0.10
const GENE_DMG_STEP := 0.07
const GENE_SPD_STEP := 0.08

## ---- 功能站 ----
const STATION_RANGE := 3.4        # 站多近能操作基因站 / 装备站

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
var gene_level := 0             # 已注射的基因药剂瓶数（0–GENE_MAX），每局重置
## 每种 Boss 是否已经被击杀过：宝宝蛋只在「首杀」掉落（键 = boss_kind，每局重置）
var boss_first_kill := {}

var eggs: Array = []
var chickens: Array = []
var corpses: Array = []
var nests: Array = []
var incubators: Array = []       # 摆在地上正在孵的 Boss 蛋（见 boss_incubator.gd）
var cages: Array = []            # 场上的鸡笼（飞行中 / 已扣住鸡，见 chicken_cage.gd）
var sharks: Array = []           # 场上的敌对鲨鱼鸡 Boss
var pets: Array = []             # 玩家的宠物鲨鱼鸡
var pickups: Array = []          # 地上的掉落物（金币 / 鲨鱼鸡宝宝蛋）

var ammo := MAG
var reloading := 0.0
var fire_cd := 0.0
var switch_cd := 0.0           # 切枪冷却：>0 时切格无效（0.2 秒）
## 近战延迟结算：点击只起手，伤害在 weapon_view 的劈砍命中帧才结算（signal 驱动）
var _melee_pending := false
var _melee_w: Dictionary = {}
var _melee_killed := false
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
# ---- 物品栏：5 格，[{"id": 物品键, "n": 数量}]，空格是 id==""
var inventory := preload("res://scripts/inventory.gd").new(BAG_STACK)
var bag: Array:
	get:
		return inventory.bag
var slot := 0
var mag_by := {"pistol": 12, "knife": 0, "rifle": 30, ITEM_SHARK_GUN: 4}
var weapon_view: Node3D = null
var rifle_pickup: Node3D = null
var rifle_spawned := false
var waiting_clear := false     # 第 3 天起：时间到了但场上没清空
var hotbar: Control            # 屏幕下方五格物品栏
var _hotbar_needs_sync := true
var _boss_box: Control
var _boss_card: HudPlateScript
var _boss_bar: HpBarScript
var _boss_bar_bg: ColorRect
var _lb_boss: Label
var _lb_boss_pct: Label
var _lb_boss_hp: Label

# ---------------------------------------------------------------- HUD
var _hp_bar: HpBarScript               # 分段自绘血条；外部仍写 size.x / color
var _lb_hp: Label
var _lb_hp_cap: Label
var _lb_score: Label
var _lb_score_cap: Label
var _lb_coins: Label
var _lb_coin_cap: Label
var _bag_row: HudTipScript               # 手持物品的键帽行（原来是裸 Label）
var _lb_day: Label
var _lb_day_cap: Label
var _lb_day_info: Label                  # 左半：清场中 / 白天 x / y 秒
var _lb_info: Label                      # 右半：鸡 N · 蛋 N
var _lb_quota_cap: Label
var _lb_quota: Label
var _lb_ammo: Label
var _lb_ammo_cap: Label
var _lb_ammo_sub: Label                  # / ∞ 与 换弹中
var _lb_tip: HudTipScript
var _lb_announce: Label
var crosshair: Control                  # 动态准星（中心点 + 四条线，随散布开合）
## 战斗 HUD 的总容器：菜单 / 结算 / 设置页打开时整组隐藏，
## 否则 SCORE、血条、物品栏会透过遮罩叠在菜单文字上。
var _hud_play: Control
var _overlay: Control
var _ov_title: Label
var _ov_body: Label
var _ov_body2: Label                   # 主菜单右栏（商店 · 操作）；结算页留空
var _ov_head_l: Label                  # 主菜单左栏小标题
var _ov_head_r: Label                  # 主菜单右栏小标题
var _ov_hint: Label
var _motion_mode := 0
var _feedback_mode := 0
var _markers_enabled := true
var _captions_enabled := true
var _color_aid := false
var _hud_scale := 1.0
var _hud_chrome: Control
var _result_metrics: Control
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
var _lb_hatch: Label

# HUD 装饰层
var _card_score: HudPlateScript
var _card_right: HudPlateScript
var _card_hp: HudPlateScript
var _card_ammo: HudPlateScript
var _ico_score: HudPlateScript
var _ico_coin: HudPlateScript
var _ico_day: HudPlateScript
var _ico_hp: HudPlateScript
var _ico_ammo: HudPlateScript

# ---- 第二批：进度条 / 格点 / 细条 / 连击 / 低血暗角
var _timer_meter: HudMeterScript
var _quota_meter: HudMeterScript
var _ammo_pips: HudPipsScript
var _hatch_strip: HudStripScript
var _empty_strip: HudStripScript
var _combo: HudComboScript
var _low_hp: HudLowHpScript

# 连击计数：只统计玩家击杀，3 秒窗口；不改任何玩法数值
const COMBO_WINDOW_MS := 3000
var _combo_count := 0
var _combo_until := 0                 # 绝对毫秒时间戳

var _tip_until := 0                   # 提示保留到什么时候（绝对毫秒）
var _tip_priority := -1               # 0=拾枪 1=吃蛋待机 2=事件，数值大的不会被小的顶掉
var _tip_tween: Tween                 # 提示淡入补间，复用前先掐掉旧的


func _ready() -> void:
	randomize()
	_setup_environment()
	_setup_sun()

	world = WorldScript.new()
	world.name = "World"
	world.set_shop_prices(PAN_COST, BOSS_EGG_COST, CAGE_COST)   # 价签数字和扣钱用同一份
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
	# 无阴影暖白底光只跟随位置；全向灯不需要随视角旋转。
	var readability_light := OmniLight3D.new()
	readability_light.name = "ReadabilityFill"
	readability_light.position = Vector3(0, 1.5, 0)
	readability_light.light_color = Color(1.0, 0.94, 0.86)
	readability_light.light_energy = 0.12
	readability_light.omni_range = 7.0
	readability_light.omni_attenuation = 0.8
	readability_light.shadow_enabled = false
	player.add_child(readability_light)
	# Compatibility 每物体的局部灯数量有限；整张地图合并的墙/地不能只靠随身点光。
	# 无阴影的斜向漫反射补光确保远处地面也有中间调，并保留朝向对比。
	var bounce := DirectionalLight3D.new()
	bounce.name = "DungeonBounce"
	bounce.rotation_degrees = Vector3(-48, -32, 0)
	bounce.light_color = Color(0.83, 0.87, 0.95)
	bounce.light_energy = 1.75
	bounce.light_cull_mask = 2
	# 补光只照墙/地；否则室外角色、蛋壳与第一人称金属会叠光过曝。
	for node in world.find_children("*", "MeshInstance3D", true, false):
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh == null:
			continue
		var environment_surface := mesh_node.name == "Floor"
		for surface in mesh_node.mesh.get_surface_count():
			var material: Material = mesh_node.mesh.surface_get_material(surface)
			if material is StandardMaterial3D and material.albedo_texture != null:
				environment_surface = environment_surface or "wall_albedo" in material.albedo_texture.resource_path
		if environment_surface:
			mesh_node.layers = 2
	bounce.light_specular = 0.15
	bounce.shadow_enabled = false
	add_child(bounce)
	# 挥刀的三段信号：劈砍起点（挥出音效）/ 命中帧（结算伤害）/ 切枪打断（这一刀作废）
	weapon_view.swing_strike.connect(_on_melee_strike)
	weapon_view.swing_hit.connect(_on_melee_hit_frame)
	weapon_view.swing_cancelled.connect(_on_melee_cancelled)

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
	# 封顶之后迷宫里没有天光，环境光要撑住底子（1.10）。色温偏冷一点 —— 暖色留给灯、
	# 冷色留给阴影，明暗层次才分得开。注意它只是"底"，亮度大头应该来自顶灯和日光；
	# 环境光再往上加会把灯的明暗过渡抹平，整个走廊又变成一片灰。
	env.ambient_light_color = Color(0.50, 0.53, 0.58)
	env.ambient_light_energy = 1.10
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.25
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
	sun.directional_shadow_max_distance = 180.0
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
		# 夜间环境光保底 0.85：迷宫封了顶，全靠环境光+灯条，压太狠会死黑
		_env.ambient_light_energy = lerpf(1.00, 1.10, _sky_day)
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

	# 战斗 HUD 全部挂进 _hud_play：菜单 / 结算 / 设置页打开时整组隐藏。
	# 之前它们直接挂在 hud 上，遮罩只压得住 3D 场景，压不住同层的 HUD，
	# 于是 SCORE / DAY / 血条 / 物品栏会透出来叠在菜单文字上。
	_hud_play = Control.new()
	_hud_play.name = "HudPlay"
	_hud_play.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_play.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(_hud_play)

	_hud_chrome = Control.new()
	_hud_chrome.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_play.add_child(_hud_chrome)
	_hud_play.resized.connect(_layout_accessible_hud)

	# ---- 二轮美化：四角卡片 + 体素小图标 ----
	# 底板/图标都是独立 Control，且先于 Label 加入 => 绘制在文字之下；
	# 绝不改 _pop_pool 的坐标、锚点、父节点，加分飘字的固定起点 x=218 保持原样。
	_card_score = HudPlateScript.new()
	# 设计稿 190×72；有手持物品提示时底部伸到 108，把键帽行也包进底板
	_place(_card_score, Vector2.ZERO, 16.0, 8.0, 206.0, 80.0)
	_hud_chrome.add_child(_card_score)

	_card_right = HudPlateScript.new()
	# DAY 卡：236×102（设计稿 1036,8–1272,110）
	_place(_card_right, Vector2(1, 0), -244.0, 8.0, -8.0, 110.0)
	_hud_chrome.add_child(_card_right)

	# 血条卡片右缘必须留在物品栏左缘（1280 宽下 = 640 - 180 = 460）左边，
	# 否则第一格会压住 HEALTH 文字和盾牌图标。450 宽刚好留 10 px 缝。
	_card_hp = HudPlateScript.new()
	_place(_card_hp, Vector2(0, 1), 16.0, -66.0, 450.0, -10.0)   # 包住血条 + HEALTH 文字
	_hud_chrome.add_child(_card_hp)

	_card_ammo = HudPlateScript.new()
	# 设计稿 242×62（1030,652–1272,714）
	_place(_card_ammo, Vector2(1, 1), -250.0, -68.0, -8.0, -6.0)
	_hud_chrome.add_child(_card_ammo)

	# 图标挂到各自卡片内（本地坐标），随卡片一起被抬升 / 缩放
	_ico_score = _mk_icon(&"egg", 22.0, 20.0, 1.15)
	_ico_score.accent = Color("#F7F3E8")          # 设计稿：蛋图标走蛋壳白，不抢铜金
	_card_score.add_child(_ico_score)
	_ico_coin = _mk_icon(&"coin", 20.0, 56.0, 0.85)
	_card_score.add_child(_ico_coin)
	_ico_day = _mk_icon(&"sun", 18.0, 20.0, 1.10)
	_card_right.add_child(_ico_day)
	_ico_hp = _mk_icon(&"pixel_heart", 0.0, 0.0, 1.0)
	_place(_ico_hp, Vector2(0, 1), 26.0, -50.0, 50.0, -26.0)   # 屏幕 26..50 × 670..694，心形中心 (38,682)
	_hud_chrome.add_child(_ico_hp)
	_ico_ammo = _mk_icon(&"bullet", 20.0, 21.0, 1.15)
	_card_ammo.add_child(_ico_ammo)

	# SCORE 卡：图标列 + 小标 + 数值，全部挂卡片内（本地坐标）
	_lb_score_cap = _mk_label("SCORE", Vector2(38.0, _baseline_top(24.0, 12, 700)), 12, 700)
	_lb_score_cap.modulate = Color("#FFCC5C", 0.85)
	_card_score.add_child(_lb_score_cap)

	_lb_score = _mk_label("0", Vector2(84.0, _baseline_top(29.0, 26, 900)), 26, 900)
	_lb_score.modulate = Color("#E8ECF4")
	_card_score.add_child(_lb_score)

	# 分隔线：铜金 2px，卡内 8..182（屏幕 24..198）
	var score_div := ColorRect.new()
	score_div.color = Color("#FFCC5C", 0.26)
	score_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	score_div.position = Vector2(8.0, 38.0)
	score_div.size = Vector2(174.0, 2.0)
	_card_score.add_child(score_div)

	_lb_coin_cap = _mk_label("COINS", Vector2(38.0, _baseline_top(60.0, 12, 700)), 12, 700)
	_lb_coin_cap.modulate = Color("#FFCC5C", 0.85)
	_card_score.add_child(_lb_coin_cap)

	# 金币数值右对齐到卡内 182（屏幕 198）；宽度 80 容纳五位数
	_lb_coins = _mk_label("0", Vector2(102.0, _baseline_top(63.0, 20, 700)), 20, 700)
	_lb_coins.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_coins.size = Vector2(80.0, 24.0)
	_lb_coins.modulate = Color("#FFCC5C")
	_card_score.add_child(_lb_coins)

	# 手持物品行：紧凑键帽条，无条底，塞在卡片底部多出来那 28px 里
	_bag_row = HudTipScript.new()
	_bag_row.compact = true
	_bag_row.chrome = false
	_bag_row.position = Vector2(8.0, 76.0)
	_bag_row.size = Vector2(174.0, 24.0)
	_bag_row.text_col = Color("#F2C98A")
	_bag_row.visible = false
	_card_score.add_child(_bag_row)

	# 加分小字：固定起点 x=218（卡片右缘 206 再空 12），一排排开。固定 8 个复用。
	for i in POP_MAX:
		var plb := _mk_label("", Vector2.ZERO, POP_SIZE, 700)
		plb.add_theme_constant_override("outline_size", 4)
		plb.add_theme_color_override("font_outline_color", Color("#0B0E13", 0.90))
		plb.add_theme_constant_override("shadow_offset_x", 0)
		plb.add_theme_constant_override("shadow_offset_y", 0)
		plb.visible = false
		_hud_chrome.add_child(plb)
		_pop_pool.append(plb)

	# DAY 卡：太阳/月亮 + DAY 小标 + 大号天数
	_lb_day_cap = _mk_label("DAY", Vector2(36.0, _baseline_top(24.0, 12, 700)), 12, 700)
	_lb_day_cap.modulate = Color("#FFCC5C", 0.85)
	_card_right.add_child(_lb_day_cap)

	_lb_day = _mk_label("1", Vector2(146.0, _baseline_top(29.0, 26, 900)), 26, 900)
	_lb_day.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_day.size = Vector2(80.0, 26.0)
	_lb_day.modulate = Color("#E8ECF4")
	_card_right.add_child(_lb_day)

	var day_div := ColorRect.new()
	day_div.color = Color("#FFCC5C", 0.26)
	day_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	day_div.position = Vector2(8.0, 38.0)
	day_div.size = Vector2(218.0, 2.0)
	_card_right.add_child(day_div)

	# 左：清场中 / 白天 x / y 秒；右：鸡 N · 蛋 N
	_lb_day_info = _mk_label("", Vector2(8.0, _baseline_top(58.0, 15, 500)), 15, 500)
	_lb_day_info.modulate = Color("#E8ECF4", 0.85)
	_card_right.add_child(_lb_day_info)

	_lb_info = _mk_label("", Vector2(126.0, _baseline_top(58.0, 15, 500)), 15, 500)
	_lb_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_info.size = Vector2(100.0, 20.0)
	_lb_info.modulate = Color("#E8ECF4", 0.72)
	_card_right.add_child(_lb_info)

	# 计时条（清场后常满；入夜前 28% 转红）
	_timer_meter = HudMeterScript.new()
	_timer_meter.position = Vector2(8.0, 68.0)
	_timer_meter.size = Vector2(218.0, 6.0)
	_timer_meter.frame_col = Color("#FFCC5C", 0.22)
	_timer_meter.ticks = PackedFloat32Array([0.25, 0.5, 0.75])
	_card_right.add_child(_timer_meter)

	# 配额条：本关已刷蛋 / 目标
	_lb_quota_cap = _mk_label("本关蛋", Vector2(8.0, _baseline_top(95.0, 13, 500)), 13, 500)
	_lb_quota_cap.modulate = Color("#E8ECF4", 0.70)
	_card_right.add_child(_lb_quota_cap)

	_quota_meter = HudMeterScript.new()
	_quota_meter.position = Vector2(58.0, 86.0)
	_quota_meter.size = Vector2(116.0, 6.0)
	_quota_meter.frame_col = Color("#6E6A63", 0.55)
	_card_right.add_child(_quota_meter)

	_lb_quota = _mk_label("", Vector2(156.0, _baseline_top(95.0, 13, 700)), 13, 700)
	_lb_quota.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_quota.size = Vector2(70.0, 18.0)
	_lb_quota.modulate = Color("#E8ECF4")
	_card_right.add_child(_lb_quota)

	# 孵化条：单独一条墨底，快孵化时文字转梳红，无蛋时整条隐藏
	_hatch_strip = HudStripScript.new()
	_place(_hatch_strip, Vector2(1, 0), -244.0, 114.0, -8.0, 134.0)
	_hatch_strip.fill_a = 0.80
	_hatch_strip.frame_col = Color("#FFCC5C", 0.35)
	_hatch_strip.left_bar_col = Color("#FFCC5C", 0.90)
	_hud_chrome.add_child(_hatch_strip)

	_lb_hatch = _mk_label("", Vector2(26.0, _baseline_top(16.0, 14, 500)), 14, 500)
	_lb_hatch.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_hatch.size = Vector2(200.0, 18.0)
	_lb_hatch.modulate = Color("#E8ECF4", 0.80)
	_hatch_strip.add_child(_lb_hatch)

	var hp_bg := ColorRect.new()
	hp_bg.color = Color(0, 0, 0, 0.45)
	hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_chrome.add_child(hp_bg)
	_place(hp_bg, Vector2(0, 1), 56.0, -49.0, 370.0, -27.0)   # 屏幕 56..370 × 671..693

	_hp_bar = HpBarScript.new()
	_hp_bar.full_w = 310.0
	_hp_bar.segments = 10
	_hp_bar.color = Color("#46B8AD")
	_hp_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_chrome.add_child(_hp_bar)
	_place(_hp_bar, Vector2(0, 1), 58.0, -47.0, 368.0, -29.0)   # 屏幕 58..368 × 673..691

	# HEALTH 拆成「标签 + 数值」两行：310 宽血条把 x 372..440 之外的空间全占了，
	# 单行 "HEALTH 100" 塞不进去。右对齐到 440，卡片右缘 450 留 10px。
	var hp_cap_top: float = _row_label_top(660.0, 16.0, 12, 700)
	_lb_hp_cap = _mk_label("HEALTH", Vector2.ZERO, 12, 700)
	_lb_hp_cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_hp_cap.modulate = Color("#FFCC5C", 0.85)
	_hud_chrome.add_child(_lb_hp_cap)
	_place(_lb_hp_cap, Vector2(0, 1), 380.0, hp_cap_top - 720.0, 440.0, hp_cap_top + 16.0 - 720.0)

	var hp_val_top: float = _row_label_top(678.0, 26.0, 22, 900)
	_lb_hp = _mk_label("100", Vector2.ZERO, 22, 900)
	_lb_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_hp.modulate = Color("#E8ECF4")
	_hud_chrome.add_child(_lb_hp)
	_place(_lb_hp, Vector2(0, 1), 380.0, hp_val_top - 720.0, 440.0, hp_val_top + 26.0 - 720.0)

	# AMMO 卡：图标列 + 小标 + 大号数值 + 副标（/ ∞ 或 换弹中）+ 弹匣格点
	_lb_ammo_cap = _mk_label("AMMO", Vector2(38.0, _baseline_top(24.0, 12, 700)), 12, 700)
	_lb_ammo_cap.modulate = Color("#FFCC5C", 0.85)
	_card_ammo.add_child(_lb_ammo_cap)

	# 只放数值：右对齐到卡内 192（屏幕 1222），宽 150
	_lb_ammo = _mk_label("12", Vector2(42.0, _baseline_top(31.0, 30, 900)), 30, 900)
	_lb_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_ammo.size = Vector2(150.0, 36.0)
	_lb_ammo.modulate = Color("#E8ECF4")
	_card_ammo.add_child(_lb_ammo)

	# / ∞ 与 换弹中：右对齐到卡内 234（屏幕 1264），基线 38
	_lb_ammo_sub = _mk_label("", Vector2(174.0, _baseline_top(38.0, 14, 500)), 14, 500)
	_lb_ammo_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_ammo_sub.size = Vector2(60.0, 20.0)
	_lb_ammo_sub.modulate = Color("#E8ECF4", 0.50)
	_card_ammo.add_child(_lb_ammo_sub)

	_ammo_pips = HudPipsScript.new()
	_ammo_pips.position = Vector2(8.0, 38.0)
	_ammo_pips.size = Vector2(212.0, 16.0)
	_card_ammo.add_child(_ammo_pips)

	# 打空提示条：卡顶上方一条，红字闪烁提醒再点一次左键
	_empty_strip = HudStripScript.new()
	_place(_empty_strip, Vector2(1, 1), -250.0, -96.0, -8.0, -72.0)
	_empty_strip.frame_col = Color("#CF3B2F", 0.35)
	_empty_strip.left_bar_col = Color("#CF3B2F", 0.90)
	_empty_strip.flash_hz = 4.0
	_hud_chrome.add_child(_empty_strip)

	var empty_cap := HudKeycapScript.new()
	empty_cap.position = Vector2(70.0, 0.0)
	empty_cap.size = Vector2(28.0, 24.0)
	empty_cap.frame_col = Color("#CF3B2F", 0.70)
	_empty_strip.add_child(empty_cap)

	var empty_mouse := _mk_icon(&"mouse", 84.0, 12.0, 1.0)
	empty_mouse.accent = Color("#E8ECF4")
	_empty_strip.add_child(empty_mouse)

	var empty_txt := _mk_label("换弹", Vector2(106.0, _baseline_top(17.0, 14, 500)), 14, 500)
	empty_txt.modulate = Color("#CF3B2F")
	_empty_strip.add_child(empty_txt)
	_empty_strip.visible = false

	# 五格物品栏：屏幕下方正中，枪 / 蛋 / 鸡笼混装（状态由 _hotbar_sync 每帧喂进来）
	hotbar = HotbarScript.new()
	hotbar.name = "Hotbar"
	_hud_chrome.add_child(hotbar)
	hotbar.setup(UIFonts.get_font(700), UIFonts.get_font(500))

	# ---- Boss 血条：屏幕正下方，平时整组隐藏 ----
	_boss_box = Control.new()
	_boss_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.visible = false
	_hud_chrome.add_child(_boss_box)

	# 先加底板，再加文字和血条 => 绘制顺序在下层
	_boss_card = HudPlateScript.new()
	_boss_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_card.size = Vector2(600, 52)
	_boss_card.show_rivets = true          # 唯一开铆钉的卡
	_boss_card.accent_bar = true           # 左侧铜金强调条（设计稿）
	_boss_box.add_child(_boss_card)

	# 标题三段：左「鲨鱼鸡 BOSS」/ 中百分比 / 右 血量
	var boss_name_top: float = _row_label_top(4.0, 22.0, 17, 700)
	_lb_boss = _mk_label("鲨鱼鸡 BOSS", Vector2(18.0, boss_name_top), 17, 700)
	_lb_boss.size = Vector2(232.0, 26.0)
	_lb_boss.modulate = Color("#E8ECF4")
	_boss_box.add_child(_lb_boss)

	var boss_pct_top: float = _row_label_top(5.0, 20.0, 15, 700)
	_lb_boss_pct = _mk_label("", Vector2(250.0, boss_pct_top), 15, 700)
	_lb_boss_pct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lb_boss_pct.size = Vector2(100.0, 24.0)
	_lb_boss_pct.modulate = Color("#FFCC5C")
	_boss_box.add_child(_lb_boss_pct)

	_lb_boss_hp = _mk_label("", Vector2(360.0, boss_name_top), 17, 700)
	_lb_boss_hp.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_lb_boss_hp.size = Vector2(228.0, 26.0)
	_lb_boss_hp.modulate = Color("#E8ECF4")
	_boss_box.add_child(_lb_boss_hp)

	_boss_bar_bg = ColorRect.new()
	_boss_bar_bg.color = Color(0, 0, 0, 0.55)
	_boss_bar_bg.position = Vector2(10, 29)
	_boss_bar_bg.size = Vector2(580, 18)
	_boss_bar_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_box.add_child(_boss_bar_bg)

	# 和玩家血条同一套分段自绘（20 段 + 铜金卡扣 + 掉血延迟条）
	_boss_bar = HpBarScript.new()
	_boss_bar.full_w = 580.0
	_boss_bar.segments = 20
	_boss_bar.color = Color("#CF3B2F")
	_boss_bar.position = Vector2(10, 29)
	_boss_bar.size = Vector2(580, 18)
	_boss_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_bar.ghost_lock = true            # 设计稿 Boss 条没有滞后 ghost
	_boss_bar.ghost = 0.0
	_boss_box.add_child(_boss_bar)

	# 整组摆到底部正中：720 高的基准，血条 y=612 刚好落在玩家血条上方
	_boss_box.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	_boss_box.offset_left = -300
	_boss_box.offset_top = -136
	_boss_box.offset_right = 300
	_boss_box.offset_bottom = -84

	crosshair = CrosshairScript.new()
	_hud_play.add_child(crosshair)

	# 键帽提示条：控件名保持 _lb_tip（多处读写 .text / .modulate.a）
	_lb_tip = HudTipScript.new()
	_lb_tip.modulate = Color(1, 1, 1, 0)
	_hud_play.add_child(_lb_tip)
	_place(_lb_tip, Vector2(0.5, 0.5), -640.0, 130.0, 640.0, 164.0)

	# 击中反馈画在 HUD 之上（飘字是 5、设置页是 120，这里 6）
	hit_fx = HitFxScript.new()
	var fx_layer := CanvasLayer.new()
	fx_layer.layer = 6
	fx_layer.add_child(hit_fx)
	add_child(fx_layer)

	_lb_announce = _mk_label("", Vector2.ZERO, 64, 900)
	UIFonts.title_style(_lb_announce, 900, 3, Color("#0B0E13"))
	_lb_announce.add_theme_color_override("font_color", Color("#F7F3E8"))
	_lb_announce.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_lb_announce.modulate = Color(1, 1, 1, 0)
	_hud_play.add_child(_lb_announce)
	_place(_lb_announce, Vector2(0.5, 0), -640.0, 120.0, 640.0, 210.0)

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
	COLOR = vec4(1.0, 0.42, 0.29, clamp(a, 0.0, 0.85));
}
"""
	_hurt_mat = ShaderMaterial.new()
	_hurt_mat.shader = hsh
	_hurt_flash.material = _hurt_mat
	_hurt_flash.visible = false
	_hud_play.add_child(_hurt_flash)

	_overlay = Control.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	hud.add_child(_overlay)

	var bg := ColorRect.new()
	bg.color = Color(0.05, 0.06, 0.08, 0.84)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_child(bg)

	# ---- 菜单装饰：全屏四角括号 + 标题卡 + 副标题（纯追加，不改标题/正文/提示坐标） ----
	var ovc := HudPlateScript.new()
	ovc.corners_only = true
	ovc.anchor_right = 1.0
	ovc.anchor_bottom = 1.0
	ovc.offset_left = 24.0
	ovc.offset_top = 24.0
	ovc.offset_right = -24.0
	ovc.offset_bottom = -24.0
	_overlay.add_child(ovc)

	# 标题卡要整个包住 72 号标题字：之前只到 232，字的下半截露在卡外
	var ov_card := HudPlateScript.new()
	_place(ov_card, Vector2(0.5, 0), -340.0, 132.0, 340.0, 242.0)
	_overlay.add_child(ov_card)

	var ov_sub := _mk_label("体素竞技场 · 抢蛋 / 烤蛋 / 守窝", Vector2.ZERO, 18)
	ov_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ov_sub.modulate = Color(1.0, 0.84, 0.42, 0.92)
	_overlay.add_child(ov_sub)
	_place(ov_sub, Vector2(0.5, 0), -460.0, 96.0, 460.0, 128.0)

	_ov_title = _mk_label("EGG WARS", Vector2.ZERO, 72, 900)
	UIFonts.title_style(_ov_title)
	_ov_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ov_title.modulate = Color(1.0, 0.85, 0.35)
	_overlay.add_child(_ov_title)
	_place(_ov_title, Vector2(0.5, 0), -640.0, 138.0, 640.0, 240.0)

	# 说明文字 12 行塞进单栏会顶到「点击开始」上。拆成左右两栏 + 自动换行，
	# 每栏只 7 行，底部留足余量。
	_ov_head_l = _mk_label("玩 法", Vector2.ZERO, 19, 700)
	_ov_head_l.modulate = Color(1.0, 0.84, 0.42)
	_overlay.add_child(_ov_head_l)
	_ov_head_r = _mk_label("商店 · 操作", Vector2.ZERO, 19, 700)
	_ov_head_r.modulate = Color(1.0, 0.84, 0.42)
	_overlay.add_child(_ov_head_r)

	_ov_body = _mk_label("", Vector2.ZERO, 16)
	_ov_body.modulate = Color(0.96, 0.97, 1.0)
	_overlay.add_child(_ov_body)
	_ov_body2 = _mk_label("", Vector2.ZERO, 16)
	_ov_body2.modulate = Color(0.96, 0.97, 1.0)
	_overlay.add_child(_ov_body2)

	_ov_hint = _mk_label("点击开始", Vector2.ZERO, 28, 700)
	_ov_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ov_hint.modulate = Color(1.0, 0.80, 0.36)
	_overlay.add_child(_ov_hint)
	_place(_ov_hint, Vector2(0.5, 1), -640.0, -92.0, 640.0, -42.0)

	# 连击条：中心锚定（ui_scale 变化不漂），默认隐藏
	_combo = HudComboScript.new()
	_place(_combo, Vector2(0.5, 0.5), 120.0, 40.0, 360.0, 96.0)
	_hud_chrome.add_child(_combo)

	# 低血暗角：垫在 chrome 之下、整屏铺满
	_low_hp = HudLowHpScript.new()
	_low_hp.set_anchors_preset(Control.PRESET_FULL_RECT)
	_hud_play.add_child(_low_hp)
	_hud_play.move_child(_low_hp, 0)

	# 物品栏要画在 Boss 卡之上：选中格箭头（y 629..638）会压到 Boss 卡底（636）。
	# _layout_accessible_hud 按身份跳过 hotbar/_boss_box，改绘制顺序不影响它。
	_hud_chrome.move_child(hotbar, _hud_chrome.get_child_count() - 1)

	# 版式改动后必须清掉 _layout_accessible_hud 缓存的 base_top/base_bottom，
	# 否则它会用旧偏移覆盖新偏移（ui_scale > 0 时表现为「改了没生效」）。
	for c in _hud_chrome.get_children():
		if c is Control:
			c.remove_meta("base_top")
			c.remove_meta("base_bottom")


## 菜单正文版式：two_col=true 是主菜单（左右两栏 + 小标题），
## false 是结算页（单栏居中、整行不换行）。
func _ov_layout(two_col: bool) -> void:
	_ov_head_l.visible = two_col
	_ov_head_r.visible = two_col
	_ov_body2.visible = two_col
	if two_col:
		# 栏宽 520 + 16 号字：最长的两行也只折成两行，左栏约 10 行，
		# 底部留在 600 以内，不会顶到底部的「点击开始」
		_ov_head_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_place(_ov_head_l, Vector2(0.5, 0), -540.0, 254.0, -20.0, 282.0)
		_ov_head_r.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_place(_ov_head_r, Vector2(0.5, 0), 20.0, 254.0, 540.0, 282.0)
		_ov_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_ov_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_place(_ov_body, Vector2(0.5, 0), -540.0, 286.0, -20.0, 604.0)
		_ov_body2.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_ov_body2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_place(_ov_body2, Vector2(0.5, 0), 20.0, 286.0, 540.0, 604.0)
	else:
		_ov_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_ov_body.autowrap_mode = TextServer.AUTOWRAP_OFF
		_place(_ov_body, Vector2(0.5, 0), -380.0, 270.0, 380.0, 596.0)


## 战斗 HUD 整组显隐：菜单 / 结算 / 设置页打开时关掉，避免透叠。
func _set_hud_play_visible(on: bool) -> void:
	if _hud_play != null:
		_hud_play.visible = on


## 用「锚点 + 相对该锚点的矩形」定位 HUD 控件。
## anchor: Vector2(0,0)=左上 (1,0)=右上 (0,1)=左下 (1,1)=右下 (0.5,0)=顶部居中 (0.5,1)=底部居中
## left/top/right/bottom 是相对锚点的逻辑像素偏移；在 1280×720 下与旧绝对坐标像素级等价，
## 逻辑视口随 aspect=expand 变化时自动贴边/居中。
func _place(c: Control, anchor: Vector2, left: float, top: float, right: float, bottom: float) -> void:
	c.anchor_left = anchor.x
	c.anchor_top = anchor.y
	c.anchor_right = anchor.x
	c.anchor_bottom = anchor.y
	c.offset_left = left
	c.offset_top = top
	c.offset_right = right
	c.offset_bottom = bottom


## 造一个纯图标 Control：中心对齐到 (x,y)，24×24 显示区，不参与输入
func _mk_icon(kind: StringName, x: float, y: float, s: float) -> HudPlateScript:
	var ico := HudPlateScript.new()
	ico.draw_frame = false
	ico.icon_kind = kind
	ico.icon_at = Vector2(12.0, 12.0)
	ico.icon_scale = s
	ico.size = Vector2(24.0, 24.0)
	ico.position = Vector2(x - 12.0, y - 12.0)
	return ico


func _mk_label(text: String, pos: Vector2, size: int, weight: int = 400) -> Label:
	var l := Label.new()
	l.text = text
	l.position = pos
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	if _font != null:
		l.add_theme_font_override("font", UIFonts.get_font(weight))
	l.add_theme_color_override("font_color", Color("#e8ecf4"))
	l.add_theme_color_override("font_shadow_color", Color(0.02, 0.025, 0.04, 0.9))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	return l


func _pick_ui_font() -> Font:
	return UIFonts.get_font(400)


## 设计稿排版规则：文字基线 = round(top + h/2 + 0.36*fontSize)
## （Noto Sans SC 的视觉中心约在基线上方 0.36em）。
## Godot 单行 Label（VERTICAL_ALIGNMENT_TOP）基线 = rect.top + font.get_ascent(size)，
## 所以 rect.top = 基线 - ascent。走 get_ascent() 而不是硬编码 fontSize，
## 免得换字体时静默错位。
func _row_label_top(top: float, h: float, font_size: int, weight: int) -> float:
	var asc: float = UIFonts.get_font(weight).get_ascent(font_size)
	return roundf(top + h * 0.5 + 0.36 * float(font_size)) - asc


## _row_label_top 的逆运算：设计稿给的是基线，这里换成 Label 的 rect.top。
func _baseline_top(baseline: float, font_size: int, weight: int) -> float:
	return roundf(baseline) - UIFonts.get_font(weight).get_ascent(font_size)


## AMMO 数值：30/900（实弹）与 26/900（换弹 % / 近战 / —）共用同一个 Label，
## 右缘与基线按设计稿切换。宽 150 是建控件时定的，只挪 x/y 不动 size。
func _ammo_value(txt: String, font_size: int, right_edge: float, baseline: float) -> void:
	if _lb_ammo.get_theme_font_size("font_size") != font_size:
		_lb_ammo.add_theme_font_size_override("font_size", font_size)
	_lb_ammo.text = txt
	_lb_ammo.position = Vector2(right_edge - _lb_ammo.size.x,
		_baseline_top(baseline, font_size, 900))

func _show_menu() -> void:
	if _result_metrics != null:
		_result_metrics.visible = false
	_ov_body.add_theme_font_size_override("font_size", 16)
	mode = "menu"
	_set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_overlay.visible = true
	_set_hud_play_visible(false)
	_ov_layout(true)
	_ov_title.text = "EGG WARS"
	_ov_body.text = "八间石室，每间四个鸡窝。蛋 3–8 秒孵化，趁早打碎，或按 F 收进物品栏。\n生蛋拿去烤炉按 F 出煎蛋：+30 HP；栏满就码在锅旁木桌上（最多 9 个）。\n石门 1 积分，开了常开；第三关起必须清场才能进入下一天。\n\n广场西墙 · 骷髅摊：平底锅 50 · Boss 蛋 150 · 鸡笼 120\nBoss 蛋按 E 放地上，3 分钟破壳；用枪打它加速（步枪 -5 秒 / 手枪 -3 秒）\n鸡笼手持按 F 丢出，倒扣住一只鸡（无限时）；走近按 F 收回\n打死召唤的鲨鱼鸡：掉 75 金币；每种 Boss 首杀再掉 1 颗宝宝蛋"
	_ov_body2.text = "基因提取站（1 宝宝蛋）：孵宠物 / 换药剂（生命 +10%、伤害 +7%、移速 +8%）\n装备兑换站（1 宝宝蛋）：换鲨鱼榴弹（弹跳小鲨鱼，咬住鸡咀嚼 3 秒）\n\nWASD 移动 · 左键射击 · Shift 冲刺 · 空格跳 · R 换弹 · M 静音 · Esc 设置\n1–5 / 滚轮 切物品栏 · F 买货 / 兑换 / 煎蛋 / 开门 / 收蛋 / 丢收鸡笼\n只有手持那格能用 · E 吃 / 放 Boss 蛋 · Q 丢掉手上这件"
	_ov_hint.text = "点击开始"


func _start_game() -> void:
	get_tree().paused = false
	_reset_time_scale()          # 保险：上一局如果死在顿帧里，这里是唯一的重置点
	_melee_pending = false       # 上一局没砍完的那一刀不能带到新局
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
	# 基因强化是单局成长：重开一局清零，避免越死越强
	gene_level = 0
	# 每种 Boss 的「首杀」也按局算：新一局第一只还是掉宝宝蛋
	boss_first_kill.clear()
	player.max_hp = 100
	player.speed_mult = 1.0
	player.hp = player.max_hp
	player.alive = true
	var sp: Vector3 = world.spawn_point()
	player.position = Vector3(sp.x, 0.06, sp.z)
	player.yaw = 0.0
	player.pitch = 0.0
	player.reset_view_state()    # 竖直 recoil 不回正：死在连射里不清会让新局开局视角歪掉
	_overlay.visible = false
	_set_hud_play_visible(true)
	_capture_mouse()
	_announce("DAY 1", "本关 %d 颗蛋" % quota)


func _on_player_died() -> void:
	if mode != "playing":
		return
	mode = "dead"
	_melee_pending = false       # 人死了，砍到一半的那一刀作废
	_reset_time_scale()          # 死亡瞬间必须恢复正常速度，否则结算页会慢动作
	_set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	audio.play("cry", 0.95)
	_overlay.visible = true
	_set_hud_play_visible(false)
	_ov_layout(false)
	_ov_title.text = "GAME OVER"
	_ov_body.text = "坚守到第 %d 关" % day
	_ov_body.add_theme_font_size_override("font_size", 22)
	_place(_ov_body, Vector2(0.5, 0), -380.0, 266.0, 380.0, 305.0)
	_build_result_metrics()
	_ov_body2.text = ""
	_ov_hint.text = "按 R 重开"


# ---------------------------------------------------------------- 设置
func _open_settings() -> void:
	if mode != "playing" and mode != "dead":
		return
	settings_menu.open()
	get_tree().paused = true
	_set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	# 设置页有自己的遮罩，但压不住同层的 HUD；整组藏掉，面板才干净
	_set_hud_play_visible(false)
	if _overlay != null:
		_overlay.visible = false


func _on_settings_closed() -> void:
	get_tree().paused = false
	# 回到战斗就恢复 HUD；死在结算页时只把结算页放回来
	if mode == "playing":
		_set_hud_play_visible(true)
	elif mode == "dead" and _overlay != null:
		_overlay.visible = true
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
		# 后坐力不在设置页暴露：recoil_scale / aim_recoil_factor 保留代码默认值，
		# 武器的实际手感由 WEAPON_DEFS 的 recoil / view 表决定。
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
	_motion_mode = clampi(int(d.get("motion", 0)), 0, 2)
	_feedback_mode = clampi(int(d.get("feedback", 0)), 0, 2)
	_markers_enabled = bool(d.get("hit_marker", true)) and _feedback_mode < 2
	_captions_enabled = bool(d.get("captions", true))
	_color_aid = bool(d.get("color_aid", false))
	_hud_scale = [1.0, 1.15, 1.30][clampi(int(d.get("ui_scale", 0)), 0, 2)]
	_layout_accessible_hud()
	if crosshair != null:
		var colors := [Color("#e8ecf4"), Color("#ffcc5c"), Color("#46b8ad"), Color("#cf3b2f")]
		crosshair.tint = colors[clampi(int(d.get("cross_color", 0)), 0, 3)]
		crosshair.dot_color = crosshair.tint
		crosshair.bar_w = 2.4 if bool(d.get("cross_thick", false)) else 1.2
		crosshair.bar_w_out = 2.0 if bool(d.get("cross_thick", false)) else 1.0
		crosshair.show_dot = bool(d.get("cross_dot", true))
		crosshair.queue_redraw()
	if _hp_bar != null:
		_hp_bar.flicker_enabled = _motion_mode == 0
		_boss_bar.flicker_enabled = _motion_mode == 0
	if _low_hp != null:
		_low_hp.static_motion = _motion_mode > 0
	if _empty_strip != null:
		_empty_strip.static_motion = _motion_mode > 0
	if hotbar != null:
		hotbar.motion_enabled = _motion_mode == 0
		hotbar.queue_redraw()
	if hit_fx != null:
		hit_fx.visible = _markers_enabled
		hit_fx.reduced_motion = _motion_mode > 0 or _feedback_mode > 0
		hit_fx.static_motion = _motion_mode == 2
		hit_fx.reset()
	if _motion_mode > 0:
		_hurt_until = 0
		_hurt_flash.visible = false
		for lb in _pop_active:
			_stop_pop_tween(lb)
			lb.visible = false
		_pop_active.clear()
	hitstop_on = bool(d.get("hitstop", true)) and _feedback_mode == 0 and _motion_mode == 0
	if not hitstop_on:
		_reset_time_scale()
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


# ---------------------------------------------------------------- 物品栏（5 格）
## 五格混装：枪（手枪 / 小刀 / 步枪 / 鲨鱼榴弹）和鸡笼各占一格，蛋可以叠。
## 数字键 1–5 直接跳格，滚轮按「非空」循环。
## 规则：只有手上那格能被「用掉」——吃蛋 / 煎蛋 / 兑换 / 放 Boss 蛋都只扣手持那格；
## Q 把手上这件丢到地上。
func _bag_init() -> void:
	inventory.reset(BAG_SLOTS)
	_hotbar_dirty()
	slot = 0
	switch_cd = 0.0
	mag_by = {"pistol": 12, "knife": 0, "rifle": 30, ITEM_SHARK_GUN: 4}
	ammo = int(WeaponViewScript.DEFS["pistol"]["mag"])
	_hand_refresh()


func _bag_id(i: int) -> String:
	return inventory.item_id(i)


func _bag_n(i: int) -> int:
	return inventory.quantity(i)


func _bag_set(i: int, id: String, n: int) -> void:
	inventory.set_slot(i, id, n)
	_hotbar_dirty()


func _bag_count(id: String) -> int:
	return inventory.count_item(id)


## 第一个装着 id 的格子（-1 = 没有）
func _bag_find(id: String) -> int:
	return inventory.find_item(id)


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
	return inventory.stack_limit(id)


func _bag_first_empty() -> int:
	return inventory.first_empty()


## 还能再塞下几个这种东西（叠满的格子不算）
func _bag_room(id: String) -> int:
	return inventory.room(id)


## 塞东西：先叠同种，再从当前格 / 第一个空格找地方。
## 返回最后一个落点格子（一个都塞不下返回 -1）。
## 关键：n 比一格容量大时会继续往下一格放 —— 旧版只填「剩余容量」就 return，多出来的直接吃掉。
## use_slot = false：商店发货 / 站点兑换，宁可放进别的空格，也不顶掉手上那格。
func _bag_add(id: String, n: int = 1, use_slot: bool = true) -> int:
	var at := inventory.add_item(id, n, slot, use_slot)
	if at >= 0:
		_hotbar_dirty()
		_hotbar_flash(at)
	return at


func _bag_take(i: int, n: int = 1) -> void:
	inventory.take_item(i, n)
	_hotbar_dirty()


func _is_gun(id: String) -> bool:
	return GUNS.has(id)


## 手上这把换掉之后要同步的东西：视图模型 + 弹药数
func _hand_refresh(reset_cd: bool = true) -> void:
	var id := _bag_id(slot)
	if _is_gun(id):
		weapon_view.show_weapon(id)
		ammo = int(mag_by.get(id, int(WeaponViewScript.DEFS[id]["mag"])))
	elif id == ITEM_CAGE:
		weapon_view.show_weapon("cage")     # 手上拎着篮子，不是空手
		ammo = 0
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
	_hotbar_needs_sync = true


func _hotbar_flash(i: int) -> void:
	if hotbar != null:
		hotbar.flash(i)


func _hotbar_sync() -> void:
	if hotbar == null or not _hotbar_needs_sync:
		return
	var ids: Array = []
	var ns: Array = []
	for i in BAG_SLOTS:
		ids.append(_bag_id(i))
		ns.append(_bag_n(i))
	_hotbar_needs_sync = false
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
	for e in incubators:
		if is_instance_valid(e):
			e.queue_free()
	incubators.clear()
	for cg in cages:
		if is_instance_valid(cg):
			cg.release()
			cg.queue_free()
	cages.clear()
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
		elif event.keycode == KEY_E and mode == "playing" and not event.echo:
			_try_e_action()
		elif event.keycode == KEY_1 and mode == "playing" and not event.echo:
			_switch_slot(0)
		elif event.keycode == KEY_2 and mode == "playing" and not event.echo:
			_switch_slot(1)
		elif event.keycode == KEY_3 and mode == "playing" and not event.echo:
			_switch_slot(2)
		elif event.keycode == KEY_4 and mode == "playing" and not event.echo:
			_switch_slot(3)
		elif event.keycode == KEY_5 and mode == "playing" and not event.echo:
			_switch_slot(4)
		elif event.keycode == KEY_F and mode == "playing" and not event.echo:
			# F 是「和身边的东西打交道」：鸡笼 > 货架 > 功能站 > 烤炉 > 石门 > 收蛋 > 地上的枪
			if _try_cage_action():
				return
			if _try_shop():
				return
			if _try_station():
				return
			if _try_oven():
				return
			if _try_door():
				return
			if _try_take_egg():
				return
			_try_pickup()
		elif event.keycode == KEY_Q and mode == "playing" and not event.echo:
			_drop_held()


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


## 站在站点前 / 调试时：把视线直接对准某个交互点
func _look_at_station(kind: String) -> void:
	if world == null or player == null:
		return
	for it in world.station_items:
		if String(it["kind"]) != kind:
			continue
		var node: Node3D = it["node"]
		if node == null or not is_instance_valid(node):
			return
		player.look_at_point(node.global_position + Vector3(0, 0.18, 0))
		return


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
			var at_egg: int = _bag_add(ITEM_BOSS_EGG, 1, false)
			world.shop_nod()
			audio.play("ice", 0.55, 0.85)
			_show_tip("Boss 蛋到手 · 放进第 %d 格 · 选中它按 E 放地上孵化" % (at_egg + 1),
				Color(1.0, 0.72, 0.42), 2.4, 2)
		"cage":
			if _has_cage():
				_show_tip("已经有一只鸡笼了 · 用完记得按 F 收回来，别丢在半路",
					Color(1.0, 0.86, 0.45), 1.6, 2)
				audio.play("no", 0.5)
				return false
			if _bag_room(ITEM_CAGE) <= 0:
				_show_tip("物品栏塞满了 · 先腾一格", Color(1.0, 0.55, 0.42), 1.2, 2)
				audio.play("no", 0.5)
				return false
			if coins < CAGE_COST:
				_show_tip("鸡笼 %d 金币，你差 %d。" % [CAGE_COST, CAGE_COST - coins],
					Color(1.0, 0.55, 0.42), 1.2, 2)
				audio.play("no", 0.5)
				return false
			coins -= CAGE_COST
			var at_cg: int = _bag_add(ITEM_CAGE, 1, false)
			world.shop_nod()
			audio.play("knock", 0.7, 1.15)
			audio.play("metal_drop", 0.4, 1.8)
			_show_tip("鸡笼到手（第 %d 格）· 手持按 F 丢出去，走近再按 F 收回" % (at_cg + 1),
				Color(1.0, 0.84, 0.45), 2.6, 2)
		_:
			return false
	return true


## 篮子是唯一的：在栏里、已经摆在地上、或者被丢在地上没捡，都不再卖第二个
func _has_cage() -> bool:
	if _bag_count(ITEM_CAGE) > 0:
		return true
	for cg in cages:
		if is_instance_valid(cg):
			return true
	for p in pickups:
		if is_instance_valid(p) and not p.picked and p.kind == ITEM_CAGE:
			return true
	return false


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
			_show_tip("[F] 购买平底锅 · %s" % tail, Color(1.0, 0.86, 0.45), 0.14, 1)
		elif aim == "boss_egg":
			_show_tip("[F] 购买 Boss 蛋 · %d 金币" % BOSS_EGG_COST,
				Color(1.0, 0.72, 0.42), 0.14, 1)
		elif aim == "cage":
			var cage_tail := "已拥有" if _has_cage() else "%d 金币" % CAGE_COST
			_show_tip("[F] 购买鸡笼 · %s" % cage_tail,
				Color(1.0, 0.84, 0.45), 0.14, 1)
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
			elif (_bag_id(slot) == ITEM_EGG and _bag_n(slot) > 0) or _nearest_egg(7.0) != null:
				_show_tip("［F］煎一颗蛋（即时出锅）· 桌上 %d / %d" % [on_table, world.table_cap()],
					Color(1.0, 0.78, 0.45), 0.14, 1)
			elif _bag_find(ITEM_EGG) >= 0:
				_show_tip("烤炉 · 要先把生鸡蛋切到手上（1–5）才能煎", Color(1.0, 0.78, 0.45), 0.14, 1)
			else:
				_show_tip("烤炉 · 没有生蛋了，去鸡窝收几颗", Color(1.0, 0.78, 0.45), 0.14, 1)


# ---------------------------------------------------------------- 基因提取站 / 装备兑换站
## 三个交互点都消耗 1 颗「鲨鱼鸡宝宝蛋」（击杀 Boss 掉落，不是商店那颗召唤蛋）：
##   gene_pet    孵化舱 → 一只宠物鲨鱼鸡
##   gene_serum  萃取口 → 一瓶基因药剂（永久强化）
##   gear_shark  装备架 → 鲨鱼榴弹
## 判定和货架一样：站得够近 + 准星射线打中交互点的包围球。

func _station_aim() -> String:
	if world == null or player == null or world.station_items.is_empty():
		return ""
	var origin: Vector3 = player.global_position + Vector3(0, PlayerScript.EYE, 0)
	var dir: Vector3 = _look_dir()
	var best := ""
	var best_d := 1e9
	for it in world.station_items:
		var node: Node3D = it["node"]
		if node == null or not is_instance_valid(node):
			continue
		var center: Vector3 = node.global_position + Vector3(0, 0.18, 0)
		var r: float = float(it["radius"]) * SHOP_AIM_SLACK
		var t: float = _ray_sphere(origin, dir, center, r)
		if t >= 0.0 and t < best_d:
			best_d = t
			best = String(it["kind"])
	if best_d > STATION_RANGE + 2.5:
		return ""
	return best


func _station_pos(kind: String) -> Vector3:
	return world.gene_pos if kind.begins_with("gene") else world.gear_pos


func _try_station() -> bool:
	if mode != "playing" or world == null or player == null:
		return false
	var kind: String = _station_aim()
	if kind == "":
		return false
	if player.global_position.distance_to(_station_pos(kind)) > STATION_RANGE:
		return false
	match kind:
		"gene_pet":
			_station_pet()
		"gene_serum":
			_station_serum()
		"gear_shark":
			_station_weapon()
		_:
			return false
	return true


func _station_pet() -> void:
	if pets.size() >= PET_MAX:
		_show_tip("已经带满 %d 只伙伴了 · 先让它们顶一阵" % PET_MAX, Color(1.0, 0.72, 0.42), 1.6, 2)
		audio.play("no", 0.5)
		return
	if not _consume_pet_egg():
		return
	var at: Vector3 = world.gene_pos + Vector3(0.9, 0.0, 0.9)
	_spawn_pet(at)


func _station_serum() -> void:
	if gene_level >= GENE_MAX:
		_show_tip("基因已经榨到极限（%d / %d 瓶）· 再打也没地方接了" % [gene_level, GENE_MAX],
			Color(1.0, 0.72, 0.42), 1.8, 2)
		audio.play("no", 0.5)
		return
	if not _consume_pet_egg():
		return
	_apply_gene()


func _station_weapon() -> void:
	if _bag_count(ITEM_SHARK_GUN) > 0:
		_show_tip("鲨鱼榴弹已经在栏里了 · 一格只放一把", Color(1.0, 0.72, 0.42), 1.6, 2)
		audio.play("no", 0.5)
		return
	if _bag_room(ITEM_SHARK_GUN) <= 0:
		_show_tip("物品栏塞满了 · 先腾一格再来换武器", Color(1.0, 0.72, 0.42), 1.6, 2)
		audio.play("no", 0.5)
		return
	if not _consume_pet_egg():
		return
	var at_gun: int = _bag_add(ITEM_SHARK_GUN, 1, false)
	mag_by[ITEM_SHARK_GUN] = int(WeaponViewScript.DEFS[ITEM_SHARK_GUN]["mag"])
	audio.play("ice", 0.7, 0.72)
	audio.play("metal_drop", 0.55, 1.5)
	_show_tip("换到「鲨鱼榴弹」（第 %d 格）· 按 1–5 切过去 · 弹跳小鲨鱼会自己找鸡咬" % (at_gun + 1),
		Color(1.0, 0.78, 0.42), 2.4, 2)


## 扣 1 颗「鲨鱼鸡宝宝蛋」——必须是手上拿着的那一格（别的格里的蛋不会被偷偷用掉）
func _consume_pet_egg() -> bool:
	if _bag_id(slot) != ITEM_PET_EGG or _bag_n(slot) <= 0:
		if _bag_count(ITEM_PET_EGG) > 0:
			_show_tip("手上要拿着「鲨鱼鸡宝宝蛋」才能兑换 · 按 1–5 选中它",
				Color(0.45, 1.0, 0.88), 2.2, 2)
		else:
			_show_tip("需要 1 颗鲨鱼鸡宝宝蛋 · 每种 Boss 首次被击杀才会掉",
				Color(0.45, 1.0, 0.88), 2.4, 2)
		audio.play("no", 0.5)
		return false
	_bag_take(slot, 1)
	if _bag_id(slot) == "":
		_auto_equip()
	return true


## 基因药剂：生命上限 +10%、伤害 +7%、移速 +8%（每瓶，最多 GENE_MAX 瓶）
func _apply_gene() -> void:
	gene_level += 1
	var old_max: int = player.max_hp
	player.max_hp = int(round(100.0 * (1.0 + GENE_HP_STEP * float(gene_level))))
	player.hp = mini(player.max_hp, player.hp + maxi(0, player.max_hp - old_max))
	player.speed_mult = 1.0 + GENE_SPD_STEP * float(gene_level)
	audio.play("wow", 0.7, 1.28)
	audio.play("ice", 0.45, 1.1)
	_show_tip("基因药剂 %d / %d · 生命上限 %d · 伤害 +%d%% · 移速 +%d%%" % [
		gene_level, GENE_MAX, player.max_hp,
		int(round(GENE_DMG_STEP * gene_level * 100.0)),
		int(round(GENE_SPD_STEP * gene_level * 100.0))],
		Color(0.55, 1.0, 0.72), 2.6, 2)


## 当前伤害倍率（基因药剂）。手枪 / 步枪 / 小刀 / 鲨鱼榴弹统一乘这里。
func _dmg_mult() -> float:
	return 1.0 + GENE_DMG_STEP * float(gene_level)


## 每帧：交互点浮动 / 光环高亮 / 靠近时的底部提示
func _update_stations(delta: float) -> void:
	if world == null or player == null:
		return
	world.station_tick(delta)
	var aim: String = _station_aim()
	world.station_highlight(aim)
	var near_gene: bool = player.global_position.distance_to(world.gene_pos) <= STATION_RANGE
	var near_gear: bool = player.global_position.distance_to(world.gear_pos) <= STATION_RANGE
	if not near_gene and not near_gear:
		return
	# 兑换只认手上那一格：没切到宝宝蛋就先教你切
	var holding: bool = _bag_id(slot) == ITEM_PET_EGG and _bag_n(slot) > 0
	var tail := "" if holding else " · 先把宝宝蛋切到手上（1–5）"
	match aim:
		"gene_pet":
			_show_tip("［F］孵化舱 · 1 颗宝宝蛋孵一只宠物（%d / %d）%s" % [pets.size(), PET_MAX, tail],
				Color(0.45, 1.0, 0.84), 0.14, 1)
		"gene_serum":
			_show_tip("［F］基因药剂 · 1 颗宝宝蛋 · 生命 +10%% / 伤害 +7%% / 移速 +8%%（%d / %d）%s" % [
				gene_level, GENE_MAX, tail], Color(0.55, 1.0, 0.62), 0.14, 1)
		"gear_shark":
			_show_tip("［F］鲨鱼榴弹 · 1 颗宝宝蛋 · 会弹跳的小鲨鱼%s" % tail,
				Color(1.0, 0.78, 0.42), 0.14, 1)
		_:
			if near_gene:
				_show_tip("基因提取站 · 瞄准孵化舱 / 药剂口按 F · 宝宝蛋 %d" % _bag_count(ITEM_PET_EGG),
					Color(0.55, 1.0, 0.72), 0.14, 1)
			else:
				_show_tip("装备兑换站 · 瞄准武器按 F · 宝宝蛋 %d" % _bag_count(ITEM_PET_EGG),
					Color(1.0, 0.78, 0.42), 0.14, 1)


# ---------------------------------------------------------------- Boss 蛋：放置孵化
## Boss 蛋不直接孵：按 E 放在脚前地上，3 分钟自然破壳；用枪打它会按伤害缩短时间。
## 孵宠物、换药剂、换武器都要走到广场西侧的两个功能站按 F（消耗宝宝蛋），不在 E 里分流。
## 按 Q：把手上这一格的东西丢到地上（一次丢 1 个；枪 / 鸡笼整件丢），丢出去 1.5 秒内不自动捡回。
func _drop_held() -> bool:
	if mode != "playing" or player == null:
		return false
	var id: String = _bag_id(slot)
	if id == "" or _bag_n(slot) <= 0:
		_show_tip("这一格是空的 · 没东西可丢", Color(1.0, 0.86, 0.45), 1.0, 2)
		return false
	var n: int = _bag_n(slot)
	var left: int = n - 1
	if _is_gun(id):
		mag_by[id] = ammo           # 记住丢出去时还剩几发，捡回来还是这个数
	_bag_take(slot, 1)
	if _bag_id(slot) == "":
		_auto_equip()               # 丢光了就换回枪，别空着手
	# 落点：脚前 2.4 米（比 2 米的拾取半径远一点，站着不动不会又被吸回来）
	var fwd: Vector3 = _look_dir()
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var at: Vector3 = player.global_position + fwd * 2.4
	_drop_pickup(id, 1, at, true)
	audio.play("metal_drop", 0.45, 1.9)
	if left > 0:
		_show_tip("丢掉 1 个%s · 手上还剩 %d" % [_item_name(id), left], Color(1.0, 0.86, 0.45), 1.4, 2)
	else:
		_show_tip("丢掉了%s · 走过去能捡回来" % _item_name(id), Color(1.0, 0.86, 0.45), 1.4, 2)
	return true


## 物品显示名（提示条 / 地上掉落的说明共用）
func _item_name(id: String) -> String:
	return String(HotbarScript.NAMES.get(id, id))


## 按 E：手上是 Boss 蛋就放地上；宝宝蛋是材料，拦住；其余还是「吃」。
func _try_e_action() -> void:
	if mode != "playing" or player == null:
		return
	var id: String = _bag_id(slot)
	if id == ITEM_BOSS_EGG:
		_place_boss_egg()
		return
	if id == ITEM_PET_EGG:
		_show_tip("宝宝蛋是兑换材料 · 别放地上，拿去基因站 / 装备站按 F",
			Color(0.45, 1.0, 0.88), 1.8, 2)
		return
	_try_eat()


## 场上正在孵的那颗蛋（没有就 null）。同一时间只允许一颗，避免一次孵出三只 Boss。
func _incubating_egg():
	for e in incubators:
		if is_instance_valid(e) and not e.done:
			return e
	return null


## 放一颗 Boss 蛋在脚前地上。返回是否成功（成功才扣物品）
func _place_boss_egg() -> bool:
	if _bag_id(slot) != ITEM_BOSS_EGG or _bag_n(slot) <= 0:
		if _bag_count(ITEM_BOSS_EGG) > 0:
			_show_tip("手上要拿着 Boss 蛋才能放 · 按 1–5 选中它", Color(1.0, 0.72, 0.42), 1.8, 2)
		else:
			_show_tip("没有 Boss 蛋 · 去广场西墙的骷髅摊买（%d 金币）" % BOSS_EGG_COST,
				Color(1.0, 0.72, 0.42), 1.8, 2)
		return false
	if boss_alive():
		_show_tip("场上已经有一只鲨鱼鸡了 · 先解决它", Color(1.0, 0.72, 0.42), 1.6, 2)
		return false
	if _incubating_egg() != null:
		_show_tip("已经有一颗蛋在孵了 · 等它破壳再放第二颗", Color(1.0, 0.72, 0.42), 1.8, 2)
		return false
	# 落点：脚前 1.6 米；撞墙就往回收，别把蛋放进石缝里
	var fwd: Vector3 = _look_dir()
	fwd.y = 0.0
	fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
	var at: Vector3 = player.global_position + fwd * 1.6
	if world.point_solid(at):
		at = player.global_position + fwd * 0.9
	if world.point_solid(at):
		var cell: Vector2i = world.world_to_cell(player.global_position)
		at = world.cell_center(cell.x, cell.y)

	if _bag_id(slot) == ITEM_BOSS_EGG and _bag_n(slot) > 0:
		_bag_take(slot, 1)
	if _bag_id(slot) == "":
		_auto_equip()               # 最后一颗蛋放完 → 自动换回枪，不留空手
	var egg = BossIncubatorScript.new()
	add_child(egg)
	egg.setup(world, _font)
	egg.global_position = Vector3(at.x, 0.0, at.z)
	egg.hatched.connect(_on_egg_hatched)
	incubators.append(egg)
	audio.play("ice", 0.6, 0.72)
	audio.play("boy_wow", 0.4, 0.7)
	_show_tip("Boss 蛋放地上了 · 3 分钟破壳 · 用枪打它加速", Color(1.0, 0.68, 0.36), 2.6, 2)
	return true


func _update_incubators(delta: float) -> void:
	if incubators.is_empty():
		return
	var keep: Array = []
	for e in incubators:
		if not is_instance_valid(e):
			continue
		if e.done:
			continue
		e.tick(delta)
		if is_instance_valid(e) and not e.done:
			keep.append(e)
	incubators = keep


## 蛋破壳：孵出敌对 Boss
func _on_egg_hatched(pos: Vector3) -> void:
	_spawn_shark(pos)


# ---------------------------------------------------------------- 鸡笼
## 手持按 F 丢出去；走近地上的笼子按 F 收回。笼子扣住的鸡无限期定住，
## 但依然能被枪打死（清场不能因此卡死），鸡死后笼子留在原地可以回收。
func _try_cage_action() -> bool:
	if _try_throw_cage():
		return true
	return _try_retrieve_cage()


func _try_throw_cage() -> bool:
	if mode != "playing" or player == null:
		return false
	if _bag_id(slot) != ITEM_CAGE or _bag_n(slot) <= 0:
		return false
	_bag_take(slot, 1)
	if _bag_id(slot) == "":
		_auto_equip()               # 笼子丢出去 → 自动换回枪，不留空手
	var cage = ChickenCageScript.new()
	add_child(cage)
	cage.setup(world, self, _font)
	var origin: Vector3 = player.camera.global_position
	var fwd: Vector3 = _look_dir()
	var start: Vector3 = origin + fwd * 0.7 + Vector3(0, -0.3, 0)
	start.y = maxf(start.y, 0.9)
	cage.global_position = start
	cage.launch(fwd * ChickenCageScript.THROW_SPEED + Vector3(0, ChickenCageScript.THROW_UP, 0))
	cages.append(cage)
	audio.play("metal_drop", 0.5, 1.6)
	audio.play("boy_wow", 0.35, 0.78)
	_show_tip("鸡笼出手 · 落地会扣住最近的鸡", Color(1.0, 0.84, 0.45), 2.0, 2)
	return true


## 地上已经落稳的笼子里，离玩家最近的那个
func _nearest_cage(max_range: float):
	if player == null:
		return null
	var best = null
	var best_d: float = max_range * max_range
	for cg in cages:
		if not is_instance_valid(cg) or not cg.is_deployed():
			continue
		var dx: float = cg.global_position.x - player.global_position.x
		var dz: float = cg.global_position.z - player.global_position.z
		var d2: float = dx * dx + dz * dz
		if d2 < best_d:
			best_d = d2
			best = cg
	return best


func _try_retrieve_cage() -> bool:
	if mode != "playing" or player == null:
		return false
	var cg = _nearest_cage(CAGE_RETRIEVE_RANGE)
	if cg == null:
		return false
	if _bag_room(ITEM_CAGE) <= 0:
		_show_tip("物品栏塞满了 · 腾一格再收鸡笼", Color(1.0, 0.62, 0.42), 1.6, 2)
		audio.play("no", 0.5)
		return true                  # F 停在笼子上，不再传给开门 / 拾取
	var freed = cg.release()
	cages.erase(cg)
	cg.queue_free()
	_bag_add(ITEM_CAGE, 1)
	audio.play("metal_drop", 0.45, 2.0)
	audio.play("knock", 0.5, 1.3)
	if freed != null:
		_show_tip("鸡笼收回 · 那只鸡又跑出来了", Color(1.0, 0.84, 0.45), 1.8, 2)
	else:
		_show_tip("鸡笼收回", Color(1.0, 0.84, 0.45), 1.2, 2)
	return true


func _update_cages(delta: float) -> void:
	if cages.is_empty():
		return
	var keep: Array = []
	for cg in cages:
		if not is_instance_valid(cg):
			continue
		cg.tick(delta)
		if is_instance_valid(cg):
			keep.append(cg)
	cages = keep


## 靠近地上的笼子时，底部提示条教玩家按 F 收回
func _update_cage_hint() -> void:
	if mode != "playing" or player == null:
		return
	var cg = _nearest_cage(CAGE_RETRIEVE_RANGE)
	if cg == null:
		return
	if cg.has_tenant():
		_show_tip("[F] 收回鸡笼 · 放出鸡", Color(1.0, 0.84, 0.45), 0.14, 1)
	else:
		_show_tip("[F] 收回鸡笼", Color(1.0, 0.84, 0.45), 0.14, 1)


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
	if _captions_enabled:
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
	# 每种 Boss 只有首杀掉宝宝蛋：之后再打死同一只种类只给金币（升级材料不能无限刷）
	var bkind: String = "shark"
	if "boss_kind" in b:
		bkind = String(b.boss_kind)
	var first: bool = not bool(boss_first_kill.get(bkind, false))
	boss_first_kill[bkind] = true
	var egg_drop: int = BOSS_BABY_EGG_DROP if first else 0
	if first:
		_announce("BOSS 倒下 · 首杀", "掉落 %d 金币 · %d 颗鲨鱼鸡宝宝蛋" % [BOSS_COIN_DROP, egg_drop])
		_show_tip("首杀奖励 · 宝宝蛋 ×%d（只有首杀才掉）" % egg_drop, Color(0.45, 1.0, 0.88), 2.6, 2)
	else:
		_announce("BOSS 倒下", "掉落 %d 金币" % BOSS_COIN_DROP)
	_drop_pickup(PickupScript.COINS, BOSS_COIN_DROP, pos + Vector3(0.85, 0.0, 0.45))
	for i in egg_drop:
		var a: float = TAU * float(i) / float(maxi(egg_drop, 1)) + PI
		_drop_pickup(PickupScript.PET_EGG, 1, pos + Vector3(cos(a) * 0.9, 0.0, sin(a) * 0.9))
	# 尸体躺 2 秒再清掉（死亡动画自己做，main 只负责收尸）
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_callback(func() -> void:
		if is_instance_valid(b):
			b.queue_free())


# ---------------------------------------------------------------- 掉落物
## delayed = 玩家自己丢出来的：先别立刻自动捡回，给 1.5 秒走开的时间
func _drop_pickup(kind: String, amount: int, pos: Vector3, delayed: bool = false) -> void:
	var p = PickupScript.new()
	add_child(p)
	p.setup(kind, amount)
	var at := Vector3(pos.x, 0.0, pos.z)
	if world.point_solid(at):
		at = world.cell_center(world.world_to_cell(at).x, world.world_to_cell(at).y)
	p.global_position = at
	if delayed:
		p.pick_delay = 1.5
	pickups.append(p)


func _update_pickups(delta: float) -> void:
	if pickups.is_empty():
		return
	var keep: Array = []
	for p in pickups:
		if not is_instance_valid(p) or p.picked:
			continue
		p.tick(delta)
		if player != null and player.alive and p.pick_delay <= 0.0:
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
	# 枪 / 鸡笼都是一格一件，栏里已经有一件就不让捡（自己丢掉的那件除外，那说明栏里已经没了）
	if (_is_gun(p.kind) or p.kind == ITEM_CAGE) and _bag_count(p.kind) > 0:
		_show_tip("手上已经有%s了 · 一格一件" % _item_name(p.kind), Color(1.0, 0.72, 0.42), 1.2, 2)
		return false
	var room: int = _bag_room(p.kind)
	if room <= 0:
		_show_tip("物品栏满了 · 腾出一格再来捡", Color(1.0, 0.72, 0.42), 1.2, 2)
		return false                 # 蛋留在原地，等玩家腾出格子
	var take: int = mini(room, p.amount)
	_bag_add(p.kind, take)
	audio.play("wow", 0.5, 1.1)
	var label: String = _item_name(p.kind)
	if take >= p.amount:
		if p.kind == PickupScript.PET_EGG:
			_show_tip("捡到%s ×%d · 去西侧基因站 / 装备站换宠物、药剂、武器" % [label, take],
				Color(0.45, 1.0, 0.88), 2.4, 2)
		elif p.kind == PickupScript.BOSS_EGG:
			_show_tip("捡到%s ×%d · 选中它按 E 放地上孵化" % [label, take],
				Color(1.0, 0.72, 0.42), 2.2, 2)
		else:
			_show_tip("捡到%s ×%d" % [label, take], Color(0.85, 0.95, 1.0), 1.6, 2)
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
	var what: String = "金币" if best.kind == PickupScript.COINS else _item_name(best.kind)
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
		_show_tip("从桌上取回 %d 个煎蛋 · 选中按 E 吃" % got, Color(1.0, 0.92, 0.52), 1.8, 2)
		return true

	# ---- 2. 找一颗生蛋：手上那格优先，其次地上的（地上是明摆着的，不算「用串」）
	var hand_egg: bool = _bag_id(slot) == ITEM_EGG and _bag_n(slot) > 0
	var ground = null if hand_egg else _nearest_egg(7.0)
	if not hand_egg and ground == null:
		if _bag_find(ITEM_EGG) >= 0:
			_show_tip("手上要拿着生鸡蛋才能煎 · 按 1–5 选中它", Color(1.0, 0.78, 0.45), 1.8, 2)
		else:
			_show_tip("手边没有蛋 · 去鸡窝按 F 收几颗，或者等鸡下蛋", Color(1.0, 0.72, 0.42), 1.6, 2)
		return true

	# ---- 3. 出锅前先确认放得下 ----
	var room: int = _bag_room(ITEM_FRIED)
	if hand_egg and _bag_n(slot) <= 1:
		room += _bag_max(ITEM_FRIED)      # 这颗生蛋拿走之后那一格就空出来了
	if room <= 0 and world.table_room() <= 0:
		_show_tip("物品栏满了、桌上也码了 %d 个 · 先吃几个再煎" % world.table_cap(),
			Color(1.0, 0.62, 0.42), 2.0, 2)
		return true

	if hand_egg:
		_bag_take(slot, 1)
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
		_show_tip("煎蛋出锅 · 已进物品栏 · 选中按 E 吃（+%d HP）" % FRIED_HEAL,
			Color(1.0, 0.86, 0.4), 2.0, 2)
	return true


## 炉火的呼吸。出餐现在是即时的，所以这里只管火苗，不再管计时。
func _update_oven(_delta: float) -> void:
	if world == null or world.oven == null or not is_instance_valid(world.oven):
		return
	var fl = world.oven.get_node_or_null("FireLight")
	if fl is OmniLight3D:
		fl.light_energy = 2.6 + sin(Time.get_ticks_msec() * 0.02) * 0.9


## 吃掉手上那一格里的煎蛋（E）。只回血，不加分也不加金币。
## 只认手持那格：别的格里的煎蛋不会被「顺手」吃掉。
func _eat_bag_fried() -> bool:
	if _bag_id(slot) != ITEM_FRIED or _bag_n(slot) <= 0:
		return false
	if player.hp >= player.max_hp:
		_show_tip("血是满的 · 煎蛋先留着（+%d HP）" % FRIED_HEAL, Color(1.0, 0.86, 0.45), 1.2, 2)
		return false
	_bag_take(slot, 1)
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
	var d: Dictionary = world.nearest_door(player.position, DOOR_RANGE, true)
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
	var d: Dictionary = world.nearest_door(player.position, DOOR_RANGE, true)
	if d.is_empty():
		return
	if score >= DOOR_COST:
		_show_tip("[F] 开启石门 · %d 积分" % DOOR_COST, Color(0.82, 0.66, 1.0), 0.14, 1)
	else:
		_show_tip("石门 · 需要 %d 积分（现有 %d）" % [DOOR_COST, score], Color(1.0, 0.62, 0.45), 0.14, 1)


# ---------------------------------------------------------------- 主循环
## 顿帧用真实毫秒，不能用 delta —— delta 本身会被 time_scale 缩小，会卡住不回来
var hitstop_until := 0


func _hitstop(ms: int, scale: float = 0.08, extend := false) -> void:
	if not hitstop_on:
		return
	if Time.get_ticks_msec() < hitstop_until and not extend:
		return                                  # 已经在顿帧里，别叠加
	Engine.time_scale = scale
	hitstop_until = Time.get_ticks_msec() + ms


func _reset_time_scale() -> void:
	hitstop_until = 0
	Engine.time_scale = 1.0


func _physics_process(delta: float) -> void:
	# 顿帧复位已移到 _process：物理帧在 time_scale=0.08 时约 208ms，
	# 放这里会把 34ms 顿帧拖成 208ms，连射手感发黏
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
	_update_cages(delta)
	_update_chickens(delta)
	_update_xray()
	_update_corpses(delta)
	_update_feast(delta)
	_update_oven(delta)
	_update_incubators(delta)
	_update_sharks(delta)
	_update_pets(delta)
	_update_pickups(delta)
	_update_weapon(delta)
	_update_shop(delta)
	_update_stations(delta)
	_hotbar_sync()
	_update_hud()


func _process(delta: float) -> void:
	delta /= maxf(Engine.time_scale, 0.001)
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
		_lb_tip.modulate.a = 0.0 if _motion_mode == 2 else maxf(0.0, _lb_tip.modulate.a - delta * 3.5)
		if _lb_tip.modulate.a <= 0.0:
			_tip_priority = -1
	# 受伤红闪淡出
	if _hurt_until > 0:
		var left: float = float(_hurt_until - now_ms) / 380.0
		if left <= 0.0:
			_hurt_until = 0
			_hurt_flash.visible = false
		else:
			_hurt_mat.set_shader_parameter("power", left * 0.65)
	var hint := _nearest_egg_hint()
	if hint != "":
		_show_tip(hint, Color(1.0, 0.92, 0.45), 0.14, 1)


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
	_lb_announce.visible = true
	_lb_announce.text = title
	_lb_announce.modulate = Color(1, 1, 1, 0)
	_show_tip(title + " · " + sub, Color(1.0, 0.95, 0.75), 1.4, 2)
	if _motion_mode == 2:
		return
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
	c.speed = (minf(5.0, 2.2 + (day - 1) * 0.22) + randf_range(-0.2, 0.25)) * CHICKEN_SPEED_BOOST
	# 开智鸡：只从「普通鸡」里出（精英 / 迷你鸡不算），模样完全一样，只是会冲刺 + S 形走位
	c.smart = not is_elite and not is_mini and randf() < SMART_CHICKEN_CHANCE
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
		if not a.alive or a.caged:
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
					if b.caged:
						continue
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
		# 连击：3 秒窗口内连续击杀累计；只做计数显示，不改伤害 / 掉落 / 分值
		var now_ms: int = Time.get_ticks_msec()
		_combo_count = (_combo_count + 1) if now_ms < _combo_until else 1
		_combo_until = now_ms + COMBO_WINDOW_MS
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
		if not c.alive or not c.elite or c.caged:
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
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) or (held == "knife" and weapon_view != null and fire_cd <= 0.0 and weapon_view.take_melee_buffer()):
		_try_fire()


func _try_fire() -> void:
	var w := _cur()
	if fire_cd > 0.0 or reloading > 0.0 or not player.alive:
		if bool(w["melee"]) and weapon_view != null and player.alive and fire_cd > 0.0:
			weapon_view.queue_melee()
		return
	# ---- 近战：不耗弹，短距离判定。伤害不在点击瞬间结算，而是等劈砍命中帧
	if bool(w["melee"]):
		fire_cd = float(w["interval"])
		player.fire(0.0)                     # 小刀不推相机
		if weapon_view == null:
			audio.play("knife_swing", 0.40, randf_range(0.95, 1.10))
			_melee_swing(w)
			return
		# 上一刀还没到命中帧就被顶掉：立刻结算，不吞伤害
		if _melee_pending:
			_resolve_melee()
		weapon_view.melee_swing()            # 抬手 → 劈下 → 收回
		_melee_pending = true
		_melee_w = w
		return
	if ammo <= 0:
		audio.play("huh", 0.50)
		_start_reload()
		return
	ammo -= 1
	fire_cd = float(w["interval"])
	# 后坐力参数按武器区分（方向/回正/抖动各枪不同）；DEFS 里没配置的枪传空表，由 player 侧兜底
	# fire() 返回本发方向（apply_recoil 之前采样），命中判定必须复用它，
	# 否则在 apply_recoil 之后再 aim_dir() 会让子弹偏向本发上抬后的枪口。
	var shot_dir: Vector3 = player.fire(float(w.get("kick", 0.016)), w.get("recoil", {}))
	if weapon_view != null:
		weapon_view.recoil(0.9 * player.recoil_scale, w.get("view", {}))
		weapon_view.flash()                   # 枪口火光
	if String(w.get("projectile", "")) == "shark":
		audio.play("shot", 0.42, 0.76)
		audio.play("engine", 0.32, 0.92)
		_fire_shark_grenade(int(round(120.0 * _dmg_mult())), shot_dir)
	else:
		audio.play("shot", 0.22, randf_range(1.22, 1.38))
		var endp: Vector3 = _raycast_shot(int(round(float(w["dmg"]) * _dmg_mult())),
			float(w["range"]), shot_dir)
		if weapon_view != null:
			_spawn_tracer(weapon_view.muzzle_world(), endp)
	if ammo <= 0:
		_start_reload()


## 鲨鱼榴弹：把一颗会弹跳的小鲨鱼丢出去。伤害在弹体咬中时结算。
func _fire_shark_grenade(dmg: int, dir: Vector3 = Vector3.ZERO) -> void:
	# 默认参数只为兼容旧调用；正常射击必须传 fire() 返回的本发方向，
	# 否则榴弹会吃到本发刚加的后坐力，飞向准星上方。
	if dir == Vector3.ZERO:
		dir = player.aim_dir()
	var g = SharkGrenadeScript.new()
	add_child(g)
	g.setup(world, self)
	g.global_position = player.camera.global_position + dir * 0.7 + Vector3(0, -0.12, 0)
	g.launch(dir * 15.5 + Vector3(0, 2.6, 0), dmg)


## 小刀：锥形范围里挑最近的目标。返回是否砍到了东西；击杀与否记在 _melee_killed。
func _melee_swing(w: Dictionary) -> bool:
	_melee_killed = false
	var dmg: int = int(round(float(w["dmg"]) * _dmg_mult()))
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
		if dir.dot(to / maxf(d, 0.001)) < MELEE_DOT:  # 大约 ±70° 的扇形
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
		if dir.dot(to3 / maxf(to3.length(), 0.001)) < MELEE_DOT:
			continue
		var cand_d: float = to3.length()
		if cand_d < best_d:
			best_d = cand_d
			best = sh
	if best != null:
		if best in sharks:
			_shark_hit(best, dmg, false)
		else:
			_chicken_hit(best, dmg, dir, true)
		_melee_killed = not best.alive
		return true
	# 打不到鸡就看看有没有蛋
	for e in eggs:
		var to2: Vector3 = e.position + Vector3(0, 0.22, 0) - from
		var d2: float = to2.length()
		if d2 <= reach and dir.dot(to2 / maxf(d2, 0.001)) > MELEE_DOT:
			_egg_hit(e)
			_melee_killed = true
			return true
	return false


## 劈砍起点：挥出音效（比点击晚约 96 ms，和刀光出刀对齐）
func _on_melee_strike(_kind: int) -> void:
	audio.play("knife_swing", 0.40, randf_range(0.95, 1.10))


## 命中帧：结算这一刀
func _on_melee_hit_frame(_kind: int) -> void:
	_resolve_melee()


func _on_melee_cancelled() -> void:
	_melee_pending = false


func _resolve_melee() -> void:
	if not _melee_pending:
		return
	_melee_pending = false
	if not player.alive:
		return
	var hit: bool = _melee_swing(_melee_w)
	if hit:
		_hitstop(40, 0.04, true)
		audio.play("knife_finish" if _melee_killed else "knife_hit", 0.55)
		if weapon_view != null:
			weapon_view.on_melee_hit(_melee_killed)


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
func _raycast_shot(dmg: int = BULLET_DMG, shot_range: float = 70.0, shot_dir: Vector3 = Vector3.ZERO) -> Vector3:
	var from: Vector3 = player.camera.global_position
	# 正常射击传 fire() 采过样的本发方向；直接调用（诊断脚本）才自己采样。
	# 绝不能无条件 aim_dir()：fire() 之后 recoil 已经变了，会双重采样 + 弹着点偏高。
	var dir: Vector3 = player.aim_dir() if shot_dir == Vector3.ZERO else shot_dir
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
	for eg in incubators:
		if not is_instance_valid(eg) or eg.done:
			continue
		var ec: Vector3 = eg.global_position + Vector3(0, BossIncubatorScript.CENTER_DY, 0)
		var te: float = _ray_sphere(from, dir, ec, BossIncubatorScript.HIT_RADIUS)
		if te > 0.0 and te <= shot_range:
			cands.append([te, 3, eg])              # 3 = 地上正在孵的 Boss 蛋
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
		elif kind == 3:
			center = obj.global_position + Vector3(0, BossIncubatorScript.CENTER_DY, 0)
		else:
			center = obj.position + Vector3(0, 0.62 * obj.scale.x, 0)
		if not world.visible_from(from, center):
			continue
		if kind == 0:
			_egg_hit(obj)
		elif kind == 2:
			_shark_hit(obj, dmg, bool(cand[3]) if cand.size() > 3 else false)
		elif kind == 3:
			_shoot_incubator(obj, dmg)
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


## 打地上的 Boss 蛋：按伤害折算孵化时间（步枪 42 伤 = 5 秒，手枪 25 伤 ≈ 2.98 秒）
func _shoot_incubator(egg, dmg: int) -> void:
	if egg == null or not is_instance_valid(egg) or egg.done:
		return
	var cut: float = egg.damage(float(dmg))
	if cut <= 0.0:
		return
	audio.play("hit", 0.30, 1.52)
	if egg.done:
		return                       # 这一枪直接打碎了壳：破壳有自己的音效
	_show_tip("蛋壳吃了 %d 伤 · 孵化 -%.1f 秒 · 还剩 %s" % [dmg, cut, egg.seconds_text()],
		Color(1.0, 0.78, 0.42), 0.9, 1)


func _hit_marker(kill: bool, head := false) -> void:
	if hit_fx != null and _markers_enabled:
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
	# 手上是煎蛋 → 吃煎蛋（回血多得多，血满时它会提示留着，不会浪费）
	var held: String = _bag_id(slot)
	if held == ITEM_FRIED and _bag_n(slot) > 0:
		_eat_bag_fried()
		return
	# 手上是生蛋 → 直接磕了（回血少，不加分不加钱）
	if held == ITEM_EGG and _bag_n(slot) > 0:
		_bag_take(slot, 1)
		if _bag_id(slot) == "":
			_auto_equip()
		audio.play_any(["wow", "boy_wow", ["ice", 1.30]], 0.6)
		player.hp = mini(player.max_hp, player.hp + EAT_HEAL)
		_show_tip("吃了一颗生鸡蛋 · +%d HP" % EAT_HEAL, Color(1.0, 0.92, 0.45), 1.2, 2)
		return
	# 手上不是能吃的东西：脚边有地上的蛋就吃地上的（那是世界里的东西，不占物品栏）
	var e = _nearest_egg(EAT_RANGE)
	if e == null:
		if held == "":
			_show_tip("空着手 · 按 F 收蛋 / 拾枪", Color(1.0, 0.86, 0.45), 1.2, 2)
		else:
			_show_tip("手上是 %s · 要吃蛋先把蛋切到手上（1–5）" % _item_name(held),
				Color(1.0, 0.86, 0.45), 1.6, 2)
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
	_sync_enemy_outlines()
	_lb_score.text = str(score)
	_lb_coins.text = str(coins)
	var held: String = _bag_id(slot)
	var held_egg: int = _bag_count(held) if (held == ITEM_BOSS_EGG or held == ITEM_PET_EGG \
		or held == ITEM_EGG or held == ITEM_FRIED) else 0
	_bag_row.visible = held_egg > 0 or held == ITEM_CAGE
	# 左上卡片跟着伸缩：没有手持提示时 72 高，有提示时把键帽行也包进底板
	if _card_score != null:
		var want_bottom: float = 108.0 if _bag_row.visible else 80.0
		if not is_equal_approx(_card_score.offset_bottom, want_bottom):
			_card_score.offset_bottom = want_bottom
	if held == ITEM_CAGE:
		_bag_row.text = "[F] 丢出鸡笼 · [Q] 丢弃"
	elif held_egg > 0:
		if held == ITEM_EGG:
			_bag_row.text = "生蛋 ×%d · 到烤炉加工" % held_egg
		elif held == ITEM_FRIED:
			_bag_row.text = "煎蛋 ×%d · [E] 吃 +%d HP" % [held_egg, FRIED_HEAL]
		elif held == ITEM_PET_EGG:
			_bag_row.text = "宝宝蛋 ×%d · 到功能站兑换" % held_egg
		else:
			_bag_row.text = "Boss 蛋 ×%d · [E] 放置孵化" % held_egg
	_lb_day.text = str(day)
	# 白天太阳、临近入夜（最后 28% 时间）换月亮：纯装饰，只改图标与计时条颜色
	var night: bool = day_time < DAY_TIME * 0.28
	if _ico_day != null:
		var day_kind: StringName = &"moon" if night else &"sun"
		if _ico_day.icon_kind != day_kind:
			_ico_day.icon_kind = day_kind
	if waiting_clear:
		_lb_day_info.text = "清场中"
		_lb_day_info.modulate = Color("#FFCC5C")
	else:
		_lb_day_info.text = "白天 %.0f / %.0f 秒" % [ceilf(day_time), DAY_TIME]
		_lb_day_info.modulate = Color("#E8ECF4", 0.85)
	_lb_info.text = "鸡 %d · 蛋 %d" % [chickens.size(), eggs.size()]
	# 计时条：清场后常满；入夜前转梳红
	_timer_meter.ratio = 1.0 if waiting_clear else day_time / DAY_TIME
	_timer_meter.fill_col = Color("#FFCC5C", 0.95) if (waiting_clear or not night) \
		else Color("#CF3B2F", 0.95)
	# 配额条：本关已刷蛋 / 目标
	_quota_meter.ratio = clampf(float(spawned) / float(maxi(quota, 1)), 0.0, 1.0)
	var full_quota: bool = spawned >= quota
	_quota_meter.fill_col = Color("#FFCC5C", 0.70) if full_quota else Color("#F7F3E8", 0.92)
	_lb_quota.text = "%d / %d" % [spawned, quota]
	_lb_quota.modulate = Color("#FFCC5C") if full_quota else Color("#E8ECF4")
	var ratio: float = float(player.hp) / float(player.max_hp)
	var low: bool = ratio <= 0.35
	_hp_bar.size.x = 310.0 * clampf(ratio, 0.0, 1.0)
	_hp_bar.color = Color("#CF3B2F") if low else Color("#46B8AD")
	_lb_hp.text = "%d" % player.hp
	_lb_hp.modulate = Color("#CF3B2F") if low else Color("#E8ECF4")
	_ico_hp.accent = Color("#CF3B2F") if low else Color("#46B8AD")
	_card_hp.accent = Color("#CF3B2F") if low else Color("#FFCC5C")
	if _low_hp != null:
		_low_hp.ratio = ratio
	# ---- AMMO 四态：实弹 / 换弹 / 近战 / 非枪（GUNS 含 knife，必须先摘出去）
	var w := _cur()
	var is_knife: bool = _is_gun(held) and bool(w["melee"])   # 蛋/鸡笼的 _cur() 会回落到小刀定义
	var gun: bool = _is_gun(held) and not is_knife
	var mag: int = int(w["mag"])
	var low_ammo: bool = false
	_lb_ammo_sub.text = ""
	_lb_ammo_sub.modulate = Color("#E8ECF4", 0.50)
	_lb_ammo_sub.position.y = _baseline_top(38.0, 14, 500)
	_lb_ammo.modulate = Color("#E8ECF4")
	_ammo_pips.visible = true
	if reloading > 0.0:
		var prog: float = clampf(1.0 - reloading / maxf(float(w["reload"]), 0.001), 0.0, 1.0)
		_ammo_value("%d%%" % roundi(prog * 100.0), 26, 186.0, 29.4)
		_lb_ammo.modulate = Color("#FFCC5C")
		_lb_ammo_sub.text = "换弹中"
		_lb_ammo_sub.modulate = Color("#E8ECF4", 0.85)
		_lb_ammo_sub.position.y = _baseline_top(32.0, 14, 500)
		_ammo_pips.mode = 1
		_ammo_pips.count = mag
		_ammo_pips.progress = prog
		_ammo_pips.filled = 0
		_ammo_pips.low = false
	elif gun:
		low_ammo = ammo > 0 and ammo <= maxi(1, int(float(mag) * 0.25))
		_ammo_value(str(ammo), 30, 192.0, 31.0)
		_lb_ammo.modulate = Color("#CF3B2F") if (low_ammo or ammo == 0) else Color("#E8ECF4")
		_lb_ammo_sub.text = "/ ∞"
		_ammo_pips.mode = 0
		_ammo_pips.count = mag
		_ammo_pips.filled = ammo
		_ammo_pips.low = low_ammo or ammo == 0
	elif is_knife:
		_ammo_value("近战", 26, 192.0, 29.4)
		_lb_ammo.modulate = Color("#E8ECF4", 0.75)
		_ammo_pips.mode = 2
		_ammo_pips.count = mag
		_ammo_pips.low = false
	else:
		_ammo_value("—", 26, 192.0, 29.4)
		_lb_ammo.modulate = Color("#E8ECF4", 0.45)
		_ammo_pips.visible = false
	# 低弹 / 打空：卡片描边与子弹图标一起转红（设计稿的 accent 跟随）
	var ammo_accent := Color("#CF3B2F") if (gun and reloading <= 0.0 and (ammo == 0 or low_ammo)) else Color("#FFCC5C")
	_card_ammo.accent = ammo_accent
	_ico_ammo.accent = ammo_accent
	_empty_strip.visible = gun and ammo == 0 and reloading <= 0.0
	if hotbar != null:
		hotbar.low_ammo = gun and reloading <= 0.0 and low_ammo
	# ---- 连击：3 秒窗口内击杀累计，只显示不改数值
	var now_ms: int = Time.get_ticks_msec()
	if _combo != null:
		var remain: float = maxf(0.0, float(_combo_until - now_ms) / 1000.0)
		_combo.count = _combo_count if remain > 0.0 else 0
		_combo.remaining = remain
	if rifle_pickup != null and is_instance_valid(rifle_pickup) and _nearest_rifle() != null:
		_show_tip("[F] 拾取步枪 · 替换手持", Color(0.55, 0.9, 1.0), 0.14, 0)
	# ---- Boss 血条：只在有活着的 Boss 时出现，血量越低越偏橙红
	var b = _boss_ref()
	if b == null:
		_boss_box.visible = false
	else:
		_boss_box.visible = true
		var br: float = clampf(float(b.hp) / float(maxi(b.max_hp, 1)), 0.0, 1.0)
		_boss_bar.size.x = 580.0 * br
		_boss_bar.color = Color("#CF3B2F")                 # 固定梳红，不再向橙 lerp
		_lb_boss.text = "鲨鱼鸡 BOSS"
		_lb_boss_pct.text = "%d%%" % roundi(br * 100.0)
		_lb_boss_hp.text = "%d / %d" % [b.hp, b.max_hp]
		_boss_card.accent = Color("#CF3B2F") if br <= 0.25 else Color("#FFCC5C")
	_update_cage_hint()
	_update_door_hint()
	_update_hatch_hint()
	_update_pickup_hint()
	eat_target = _nearest_egg(EAT_RANGE)


## 统一提示条入口：高优先级事件不会被每帧刷新的拾枪/吃蛋待机文案覆盖
func _show_tip(text: String, col: Color, hold_sec: float, prio: int) -> void:
	var now_ms := Time.get_ticks_msec()
	if now_ms < _tip_until and prio <= _tip_priority:
		return
	if _tip_tween != null and _tip_tween.is_valid():
		_tip_tween.kill()
	_lb_tip.text = text
	_lb_tip.text_col = col          # 只改文字色，条底与键帽保持中性
	_tip_tween = create_tween()
	if _motion_mode == 2:
		_lb_tip.modulate.a = 1.0
	else:
		_tip_tween.tween_property(_lb_tip, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE)
	_lb_announce.visible = false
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
		_hatch_strip.visible = false
		return
	_hatch_strip.visible = true
	var idx: int = int(best.nest_index) + 1
	_lb_hatch.text = "窝 %d · %.1f 秒后孵化" % [idx, maxf(0.0, best_t)]
	_lb_hatch.modulate = Color("#CF3B2F") if best_t < 3.0 else Color("#E8ECF4", 0.80)


## 左上角加分：在 SCORE 右边排一串小号 "+N"。
## 原来是把命中点投影到屏幕中间飘字，正好压在准星和敌人身上，看不清楚还挡视线；
## 改成贴着左上角分数往右排，一眼能看出「刚才加了什么、加了多少」。
func _score_pop(amount: int, col: Color) -> void:
	if _feedback_mode == 2:
		return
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
	lb.position = Vector2(218.0, _baseline_top(37.0, POP_SIZE, 700))
	_pop_active.append(lb)
	_layout_pop_row()

	var y0: float = lb.position.y
	var tw := create_tween()
	if _motion_mode == 2:
		tw.tween_interval(POP_LIFE)
	else:
		tw.tween_interval(POP_LIFE * 0.45)
		tw.tween_property(lb, "modulate:a", 0.0, POP_LIFE * 0.55)
	if _motion_mode == 0:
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


## 这一排的固定起点：设计稿就是卡片右缘 206 外空 12 的 x=218
func _pop_row_x() -> float:
	return 218.0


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
	if _motion_mode > 0 or _feedback_mode == 2:
		return
	if weapon_view != null:
		weapon_view.on_hurt()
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
	_hurt_mat.set_shader_parameter("power", 0.65)
	_hurt_flash.visible = true


func _layout_accessible_hud() -> void:
	if _hud_chrome == null:
		return
	_hud_chrome.scale = Vector2.ONE * _hud_scale
	_hud_chrome.size = _hud_play.size / _hud_scale
	for child in _hud_chrome.get_children():
		if child is Control and is_equal_approx(child.anchor_top, 1.0):
			if child == hotbar or child == _boss_box:
				continue
			if not child.has_meta("base_top"):
				child.set_meta("base_top", child.offset_top)
				child.set_meta("base_bottom", child.offset_bottom)
			var lift := 82.0 if _hud_scale > 1.0 else 0.0
			child.offset_top = float(child.get_meta("base_top")) - lift
			child.offset_bottom = float(child.get_meta("base_bottom")) - lift
	if _boss_box != null:
		if _hud_scale > 1.0:
			_place(_boss_box, Vector2(0.5, 0), -300, 128, 300, 180)
		else:
			_place(_boss_box, Vector2(0.5, 1), -300, -136, 300, -84)


func _sync_enemy_outlines() -> void:
	for enemy in chickens + sharks:
		if not is_instance_valid(enemy):
			continue
		var enabled: bool = _color_aid or enemy in sharks or ("elite" in enemy and enemy.elite)
		if enemy.has_meta("outline_on") and enemy.get_meta("outline_on") == enabled:
			continue
		enemy.set_meta("outline_on", enabled)
		if enabled and enemy._mats.is_empty() and enemy is ChickenScript:
			var feather: StandardMaterial3D = enemy.body.material_override.duplicate()
			var head: StandardMaterial3D = enemy.head_group.get_child(0).material_override.duplicate()
			enemy.body.material_override = feather
			enemy.head_group.get_child(0).material_override = head
			enemy._mats = [feather, head]
		for material in enemy._mats:
			material.next_pass = Art.outline_material() if enabled else null


func _build_result_metrics() -> void:
	if _result_metrics != null:
		_result_metrics.free()
	_result_metrics = Control.new()
	_result_metrics.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_overlay.add_child(_result_metrics)
	_place(_result_metrics, Vector2(0.5, 0), -460, 318, 460, 540)
	var score_label := _mk_label("%d" % score, Vector2(0, 0), 48, 900)
	score_label.size = Vector2(920, 66)
	score_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	score_label.modulate = Color(0.94, 0.82, 0.54)
	_result_metrics.add_child(score_label)
	var caption := _mk_label("本局得分", Vector2(0, 64), 16, 500)
	caption.size.x = 920
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_metrics.add_child(caption)
	var names := ["击杀鸡", "打碎鸡蛋", "存活时间"]
	var values := [str(kills), str(egg_kills), "%.1f 秒" % survived]
	for i in 3:
		var card := HudPlateScript.new()
		card.position = Vector2(40 + i * 286, 112)
		card.size = Vector2(268, 94)
		_result_metrics.add_child(card)
		var value := _mk_label(values[i], Vector2(14, 8), 28, 700)
		if [kills, egg_kills, survived][i] == 0:
			value.modulate.a = 0.55
		card.add_child(value)
		var label := _mk_label(names[i], Vector2(14, 56), 16, 400)
		label.modulate = Color(0.78, 0.82, 0.89)
		card.add_child(label)
