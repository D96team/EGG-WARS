extends Node3D
## 第一人称手臂 + 武器视图模型（一律方块拼，占位美术）
## 挂在 Camera3D 下面，局部坐标原点就是眼睛。
## 负责三件表现：开火后坐、挥刀动作、枪口火光。

## 武器数据表
const DEFS := {
	"pistol": {
		"name": "手枪", "dmg": 25, "mag": 12, "reload": 1.20,
		"interval": 0.105, "melee": false, "range": 70.0, "kick": 0.014,
		# 垂直上跳不设上限、不回正（靠压枪）；水平偏摆按 recover 快回正
		"recoil": {"yaw_ratio": 0.30, "recover": 11.0,
			"shake_ratio": 0.50, "shake_decay": 18.0,
			"kick_ratio": 0.55, "kick_recover": 13.0},
		"view": {"view_recover": 9.0, "view_kick_scale": 1.0},
	},
	"knife": {
		"name": "小刀", "dmg": 80, "mag": 0, "reload": 0.0,
		"interval": 0.40, "melee": true, "range": 3.6, "kick": 0.0,
	},
	"rifle": {
		"name": "步枪", "dmg": 42, "mag": 30, "reload": 1.80,
		"interval": 0.075, "melee": false, "range": 90.0, "kick": 0.010,
		# 高射速：垂直累积不设上限，停火后枪口保持抬起、子弹跟枪口，必须手动压枪；
		# 水平偏摆仍按 recover 快回正，抖动/枪身 punch 各自独立回正。
		"recoil": {"yaw_ratio": 0.28, "recover": 15.0,
			"shake_ratio": 0.40, "shake_decay": 22.0,
			"kick_ratio": 0.50, "kick_recover": 16.0},
		"view": {"view_recover": 12.0, "view_kick_scale": 0.8},
	},
	"shark_gun": {
		"name": "鲨鱼榴弹", "dmg": 0, "mag": 4, "reload": 2.10,
		"interval": 0.85, "melee": false, "range": 60.0, "kick": 0.055,
		"projectile": "shark",
		# 单发间隔长：垂直累积不设上限，沉重感靠大抖幅（1.60）和强后推
		"recoil": {"yaw_ratio": 0.45, "recover": 4.8,
			"shake_ratio": 1.60, "shake_decay": 9.0,
			"kick_ratio": 1.40, "kick_recover": 6.5, "kick_max": 0.095},
		"view": {"view_recover": 4.5, "view_kick_scale": 1.4},
	},
}

## 给 main.gd 传给 player.fire() 的后坐力参数；未配置的枪返回 {}，由 player 侧兜底
static func recoil_cfg(key: String) -> Dictionary:
	return DEFS.get(key, {}).get("recoil", {})


## 给 main.gd 传给 weapon_view.recoil() 的枪身表现参数
static func view_cfg(key: String) -> Dictionary:
	return DEFS.get(key, {}).get("view", {})

## 每把武器的整体缩放与偏移：模型拼好后再统一收一档，避免枪大得像块钢板
const XFORM := {
	"pistol": {"scale": 0.80, "pos": Vector3(0.045, -0.035, -0.01)},
	"knife": {"scale": 0.78, "pos": Vector3(0.050, -0.030, -0.01)},
	"rifle": {"scale": 0.86, "pos": Vector3(0.040, -0.025, 0.03)},
	"shark_gun": {"scale": 0.82, "pos": Vector3(0.040, -0.030, 0.02)},
	"cage": {"scale": 0.62, "pos": Vector3(0.020, -0.020, 0.00)},
}

## 枪口在 holder 局部空间里的位置。Z 放在枪口前端再往前一点：
## 火光和弹道线都从这里出发，缩在枪管里面的话线会从枪身里穿出来
const MUZZLE := {
	"pistol": Vector3(0.21, -0.158, -0.590),
	"knife": Vector3(0.256, -0.093, -0.730),  # v3 刀尖（整体 11° 旋转后）
	"rifle": Vector3(0.19, -0.145, -1.175),
	"shark_gun": Vector3(0.22, -0.135, -1.060),
}

## 新模型：带贴图的 GLB 武器本体，手臂仍由代码拼，枪口/弹匣锚点保持原样
const MODEL_PATH := {
	"pistol": "res://assets/dungeon_props/pistol.glb",
	"knife": "res://assets/dungeon_props/knife.glb",
	"rifle": "res://assets/dungeon_props/rifle.glb",
}

## 火花参数：每发溅出几根小亮条，飞出去一小段就消失
const SPARK_COUNT := 7
const SPARK_LIFE := 0.16

## 3D 刀光：挂在相机前方的弧形闪光，每次挥刀扫出一道
const SLASH_FX_SEC := 0.34             # 刀光总时长（含起手等待 + 扫出 + 渐隐）
const SLASH_FX_DELAY := 0.22           # 起手蓄力期间不出光，等刀真正劈出去
const SLASH_SWEEP_PART := 0.26         # 扫出段占比，与挥刀的劈砍段对齐

## 挥刀时间轴（占整刀时长的比例）：蓄力 → 劈砍 → 命中定格 → 收势
const SWING_SEC := 0.30
const SWING_WINDUP := 0.24
const SWING_STRIKE := 0.26
const SWING_HOLD := 0.14
## 挥刀旋转支点 = 握柄中心（模型自身坐标）。绕手转刀，刀身才会在画面里横扫，
## 绕相机原点转的话整把刀会被甩出画面。实际使用时要乘上 XFORM 的缩放，
## 因为 holder 的缩放作用在子节点上，位置补偿是在 holder 的父空间里做的。
const KNIFE_PIVOT_MODEL := Vector3(0.286, -0.147, -0.350)

var holder: Node3D
var model_root: Node3D      # 武器模型容器：切枪时只清它
var fx_root: Node3D         # 枪口特效容器：挂在 holder 下，随枪口后坐/换弹一起动，切枪不清
var muzzle_flash: MeshInstance3D
var _sparks: Array[MeshInstance3D] = []
var _spark_dirs: Array[Vector3] = []
var _spark_speeds: Array[float] = []
var _spark_scales: Array[float] = []
var _spark_age := -1.0      # <0 表示当前没有火花在飞
var _muzzle_local := Vector3.ZERO

## 3D 刀光：相机前方的弧形发光带，沿挥刀方向扫出
var slash_fx: MeshInstance3D = null
var slash_mat: StandardMaterial3D = null
var slash_t := 0.0                  # 1 → 0，>0 表示刀光正在播放
var slash_dir: int = 1              # +1 从左到右劈，-1 镜像（挥刀方向感）
## 招式循环：0 左→右横砍，1 右→左横砍，2 前刺（CF 式左右连斩 + 突刺收尾）
var slash_kind: int = 0

var _base_pos := Vector3.ZERO
var _base_scale := Vector3.ONE
var _is_melee := false

## 后坐：0 → 1 → 0，驱动枪身往后退 + 上跳
var punch := 0.0

# ---- 枪身手感：由 DEFS.view 覆盖，默认与改造前一致
const PlayerScript := preload("res://scripts/player.gd")
var _player: PlayerScript = null
var _recoil_decay := 7.0        # 枪身后坐回正速率（1/s）
var _view_kick_scale := 1.0     # 枪身后坐幅度倍率
# ---- 行走惯性：相机已有 bob，这里只做相对相机的滞后，不复制上下位移
var _speed_lag := 0.0
var _strafe_lag := 0.0
var _turn_lag := 0.0
var _bob_lag := 0.0
var _last_yaw := 0.0
## 挥刀进度：0（起手）→ 1（收完）
var swing := 1.0
## 枪口火光/火花用绝对毫秒时间戳：顿帧压低 time_scale 时，40ms 仍然是 40ms，
## 用 delta 会被拖成几百毫秒，火光会冻结在枪口、火花停在半空
var _flash_until := 0
var _spark_start := -1
## 换弹进度：0（刚开始）→ 1（换完）。1 = 没在换弹
var reload_t := 1.0
var reload_dur := 1.2
## 弹匣单独一块，换弹时要掉出去再插回来
var mag_node: MeshInstance3D = null
var _mag_base := Vector3.ZERO

static var _m_skin: StandardMaterial3D
static var _m_metal: StandardMaterial3D
static var _m_dark: StandardMaterial3D
static var _m_grip: StandardMaterial3D
static var _m_edge: StandardMaterial3D   # 亮一档的金属：刀刃/准星/卡榫的小高光
static var _m_shark: StandardMaterial3D  # 鲨鱼榴弹的蓝灰炮身
static var _m_wicker: StandardMaterial3D # 鸡笼的藤条
static var _m_wicker_d: StandardMaterial3D


static func ensure_mats() -> void:
	if _m_skin != null:
		return
	_m_skin = _plain(Color(0.80, 0.60, 0.46))
	_m_metal = _plain(Color(0.30, 0.32, 0.36))
	_m_dark = _plain(Color(0.15, 0.16, 0.19))
	_m_grip = _plain(Color(0.42, 0.28, 0.17))
	_m_edge = _plain(Color(0.58, 0.62, 0.68))
	_m_shark = _plain(Color(0.32, 0.53, 0.63))
	_m_wicker = _plain(Color(0.66, 0.46, 0.24))
	_m_wicker_d = _plain(Color(0.46, 0.31, 0.16))


static func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	m.metallic = 0.0
	return m


func _ready() -> void:
	ensure_mats()
	name = "WeaponView"
	holder = Node3D.new()
	add_child(holder)
	model_root = Node3D.new()          # 模型与特效分开：切枪不会把火光一起清掉
	holder.add_child(model_root)
	fx_root = Node3D.new()
	holder.add_child(fx_root)
	_make_flash()
	_make_slash()
	# 挂载链路：WeaponView → Camera3D → Player；取不到就静默关闭惯性，不影响其他表现
	var cam := get_parent() as Camera3D
	if cam != null:
		_player = cam.get_parent() as PlayerScript
		if _player != null:
			_last_yaw = _player.yaw


## 3D 刀光：一条弯月形发光带，挂在 fx_root 下（跟随相机/后坐，不随换弹翻转）。
## 用 ImmediateMesh 每帧按挥刀进度重画弧形，加色混合做出「唰」的刀光轨迹。
func _make_slash() -> void:
	slash_mat = StandardMaterial3D.new()
	slash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	slash_mat.albedo_color = Color(0.92, 0.98, 1.0, 0.0)
	slash_mat.emission_enabled = true
	slash_mat.emission = Color(0.80, 0.93, 1.0)
	slash_mat.emission_energy_multiplier = 1.6
	slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	slash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	slash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	slash_mat.disable_receive_shadows = true
	slash_mat.no_depth_test = true     # 永远画在前景，不被墙遮住
	slash_fx = MeshInstance3D.new()
	slash_fx.name = "SlashArc"
	slash_fx.mesh = ImmediateMesh.new()
	slash_fx.material_override = slash_mat
	slash_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slash_fx.visible = false
	fx_root.add_child(slash_fx)


## 每帧推进刀光：前 SLASH_SWEEP_PART 段把弧从起点扫到终点，之后整条弧渐隐。
## 弧挂在 fx_root 局部空间（相机前方），随镜头/后坐走，但不跟换弹翻转。
func _process_slash(delta: float) -> void:
	if slash_fx == null or slash_t <= 0.0:
		return
	slash_t = maxf(0.0, slash_t - delta / SLASH_FX_SEC)
	if slash_t <= 0.0:
		slash_fx.visible = false
		return
	var prog: float = 1.0 - slash_t                       # 0 → 1
	var sweep: float = clampf((prog - SLASH_FX_DELAY) / SLASH_SWEEP_PART, 0.0, 1.0)
	var tail_start: float = SLASH_FX_DELAY + SLASH_SWEEP_PART
	var tail: float = clampf((prog - tail_start) / (1.0 - tail_start), 0.0, 1.0)
	# 扫出时立刻亮起，扫完后二次方收尾，尾巴短促
	var alpha: float = minf(1.0, sweep * 6.0) * pow(1.0 - tail, 1.6)
	slash_mat.albedo_color = Color(0.92, 0.98, 1.0, alpha)
	slash_mat.emission_energy_multiplier = 1.4 + alpha * 0.9
	_rebuild_slash_arc(sweep)


## 用 ImmediateMesh 画一条弯月弧带：中心在前方偏下，两端细、中间宽。
## sweep=0 只有起点一小段，sweep=1 整条弧到位——形成沿挥刀方向扫出的轨迹。
func _rebuild_slash_arc(sweep: float) -> void:
	var im: ImmediateMesh = slash_fx.mesh as ImmediateMesh
	if im == null:
		return
	im.clear_surfaces()
	if sweep <= 0.0:
		return
	if slash_kind == 2:
		_rebuild_thrust_streak(im, sweep)
		return
	# 相机前方：fx_root 局部，z 为负即前方。弧更大更靠前，配合 3.6 m 的挥砍范围
	var center := Vector3(0.06 * slash_dir, -0.08, -0.82)
	var radius: float = 0.44
	# 起手在挥刀侧上方，扫向对侧下方；dir 镜像出左右两道轨迹
	var a0: float = deg_to_rad(160.0)
	var a1: float = deg_to_rad(-20.0)
	if slash_dir < 0:
		a0 = PI - a0
		a1 = PI - a1
	var span: float = (a1 - a0) * sweep
	var n: int = 26
	var z: float = center.z
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n + 1:
		var f: float = float(i) / float(n)
		var ang: float = a0 + span * f
		# 两端收细、中段最宽，并在扫出末端整体变细，做出刀刃划过的锥度
		var taper: float = sin(f * PI)
		var width: float = (0.026 + 0.115 * taper) * (0.55 + 0.45 * sweep)
		var d := Vector2(cos(ang), sin(ang))
		var perp := Vector2(-d.y, d.x)
		var mid := Vector2(center.x, center.y) + d * radius
		var p_out: Vector2 = mid + perp * width
		var p_in: Vector2 = mid - perp * width
		im.surface_add_vertex(Vector3(p_out.x, p_out.y, z))
		im.surface_add_vertex(Vector3(p_in.x, p_in.y, z))
	im.surface_end()


## 前刺的刀光：一条从近到远、头粗尾细的直条，sweep 决定它刺出去多长
func _rebuild_thrust_streak(im: ImmediateMesh, sweep: float) -> void:
	var n: int = 10
	var z_near: float = -0.42
	var z_far: float = lerpf(z_near, -1.16, sweep)
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n + 1:
		var f: float = float(i) / float(n)
		var z: float = lerpf(z_near, z_far, f)
		# 起点略细、中段最粗、末端收尖：像被刀尖拉出来的一道气浪
		var width: float = 0.014 + 0.052 * sin(clampf(f * 1.15, 0.0, 1.0) * PI)
		var x: float = lerpf(0.050, 0.012, f)
		var y: float = lerpf(-0.085, -0.055, f)
		im.surface_add_vertex(Vector3(x + width, y, z))
		im.surface_add_vertex(Vector3(x - width, y, z))
	im.surface_end()


## 枪口中心火球 + 几根溅射火花，都挂在 fx_root（holder 的子节点）下
func _make_flash() -> void:
	var fm := StandardMaterial3D.new()
	fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fm.albedo_color = Color(1.0, 0.88, 0.56)
	fm.emission_enabled = true
	fm.emission = Color(1.0, 0.72, 0.26)
	fm.emission_energy_multiplier = 2.2
	fm.disable_receive_shadows = true

	muzzle_flash = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.030
	sm.height = 0.060
	sm.radial_segments = 6
	sm.rings = 3
	sm.material = fm
	muzzle_flash.mesh = sm
	muzzle_flash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	muzzle_flash.visible = false
	fx_root.add_child(muzzle_flash)

	# 火花共用一份更橙的材料，细长条沿飞行方向拉长
	var spm := StandardMaterial3D.new()
	spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spm.albedo_color = Color(1.0, 0.76, 0.30)
	spm.emission_enabled = true
	spm.emission = Color(1.0, 0.52, 0.16)
	spm.emission_energy_multiplier = 1.8
	spm.disable_receive_shadows = true
	for i in SPARK_COUNT:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.008, 0.008, 0.034)
		bm.material = spm
		mi.mesh = bm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		fx_root.add_child(mi)
		_sparks.append(mi)
		_spark_dirs.append(Vector3.ZERO)
		_spark_speeds.append(0.0)
		_spark_scales.append(1.0)


func show_weapon(key: String) -> void:
	for c in model_root.get_children():
		model_root.remove_child(c)   # 立即摘掉：同帧连续切枪时旧模型不会还挂在树上
		c.queue_free()
	mag_node = null              # 必须在重建之前清，否则会把 _build_* 里建好的引用抹掉
	slash_t = 0.0                # 切枪时熄掉上一把刀残留的刀光
	if slash_fx != null:
		slash_fx.visible = false
	match key:
		"pistol":
			_build_pistol()
		"knife":
			_build_knife()
		"rifle":
			_build_rifle()
		"shark_gun":
			_build_shark_gun()
		"cage":
			_build_cage()
	var xf: Dictionary = XFORM.get(key, {"scale": 1.0, "pos": Vector3.ZERO})
	_base_scale = Vector3.ONE * float(xf["scale"])
	_base_pos = xf["pos"]
	holder.scale = _base_scale
	holder.position = _base_pos
	holder.rotation = Vector3.ZERO
	_is_melee = bool(DEFS.get(key, {}).get("melee", false))
	punch = 0.0
	# 切枪时清掉上一把的惯性残余，避免新枪带着旧枪的侧倾出场
	_speed_lag = 0.0
	_strafe_lag = 0.0
	_turn_lag = 0.0
	_bob_lag = 0.0
	_recoil_decay = 7.0
	_view_kick_scale = 1.0
	if _player != null:
		_last_yaw = _player.yaw
	swing = 1.0
	_flash_until = 0
	reload_t = 1.0
	# 火光/火花是 holder 的子节点，直接用局部枪口坐标，holder 的偏移和缩放会自动带上
	_muzzle_local = MUZZLE.get(key, Vector3(0.2, -0.15, -0.6))
	muzzle_flash.position = _muzzle_local
	muzzle_flash.visible = false
	for s in _sparks:
		s.position = _muzzle_local
		s.visible = false
	_spark_start = -1
	# 出场时往下带一下，像刚掏出来
	position.y = -0.12
	var tw := create_tween()
	tw.tween_property(self, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- 表现驱动
func _process(delta: float) -> void:
	if holder == null or holder.get_child_count() == 0:
		return

	# 3D 刀光：delta 累加计时，录屏掉帧时慢放而不是瞬移
	_process_slash(clampf(delta, 0.0005, 0.05))

	# 后坐：回正速率与幅度由当前武器的 view 配置决定，默认等价于改造前的 7.0 / 1.0
	punch = maxf(0.0, punch - delta * _recoil_decay)
	var p := punch * punch              # 前段猛、尾段软，手感更像真枪
	holder.position = _base_pos + Vector3(
		0.0,
		p * 0.018 * _view_kick_scale,
		p * 0.056 * _view_kick_scale)
	holder.rotation.x = p * 0.16 * _view_kick_scale
	holder.rotation.z = 0.0
	holder.rotation.y = 0.0

	# 挥刀：蓄力 → 劈砍 → 命中定格 → 收势。
	# 关键是要有「穿过画面」的轨迹：起手把刀拉向一侧，劈砍时横扫到另一侧并前送，
	# 定格一小会儿再收回待机；抬手后直接落回原位看着只会像点头。
	if _is_melee:
		swing = minf(swing + delta / SWING_SEC, 1.0)
		var s: float = swing
		var w_pos: Vector3
		var w_rot: Vector3
		var s_pos: Vector3
		var s_rot: Vector3
		if slash_kind == 2:
			w_pos = Vector3(0.010, 0.030, 0.030)      # 前刺：略收后拉
			w_rot = Vector3(0.14, -0.04, 0.22)
			s_pos = Vector3(0.010, -0.015, -0.320)     # 再整刀送出去
			s_rot = Vector3(-0.06, 0.06, 0.05)
		else:
			# 刀光弧在 slash_dir=+1 时从左扫到右，所以起手侧取反，
			# 保证「手往哪边挥」和「刀光往哪边扫」是同一个方向。
			# 横砍以 yaw 为主：俯仰只留一点点，竖向起伏小才像横扫
			var sgn: float = -float(slash_dir)
			if sgn < 0.0:
				# 起手在左侧：横着拉到画面左侧，刀尖约在屏幕 30% 处，仍完整可见
				w_pos = Vector3(-0.200, 0.035, 0.010)
				w_rot = Vector3(0.18, 1.10, -0.90)
			else:
				# 起手在右侧：刀本来就贴着右边，靠 yaw 转向而不是继续外推
				w_pos = Vector3(0.020, 0.060, -0.020)
				w_rot = Vector3(0.22, -0.80 * sgn, 0.85 * sgn)
			if sgn < 0.0:
				# 终点横扫到右侧，刀尖约 87%，整把刀仍在画面内
				s_pos = Vector3(-0.040, -0.020, -0.060)
				s_rot = Vector3(-0.12, -0.95, 0.65)
			else:
				s_pos = Vector3(-0.140, -0.020, -0.060)
				s_rot = Vector3(-0.12, 1.05 * sgn, -0.65 * sgn)
		var t_strike: float = SWING_WINDUP + SWING_STRIKE
		var t_hold: float = t_strike + SWING_HOLD
		var pos := Vector3.ZERO
		var rot := Vector3.ZERO
		if s < SWING_WINDUP:
			var k: float = s / SWING_WINDUP
			k = 1.0 - (1.0 - k) * (1.0 - k) * (1.0 - k)   # 起手快到位，才显得有备而来
			pos = w_pos * k
			rot = w_rot * k
		elif s < t_strike:
			var k2: float = (s - SWING_WINDUP) / SWING_STRIKE
			k2 = k2 * k2 * (3.0 - 2.0 * k2)                # 劈砍中段最快，两端略收
			pos = w_pos.lerp(s_pos, k2)
			rot = w_rot.lerp(s_rot, k2)
		elif s < t_hold:
			var hk: float = (s - t_strike) / SWING_HOLD
			var settle: float = 1.0 - 0.12 * hk             # 定格期间略微回弹，砍实了的顿感
			pos = s_pos * settle
			rot = s_rot * settle
		else:
			var rk: float = (s - t_hold) / maxf(1.0 - t_hold, 0.001)
			rk = rk * rk * (3.0 - 2.0 * rk)
			pos = (s_pos * 0.88).lerp(Vector3.ZERO, rk)
			rot = (s_rot * 0.88).lerp(Vector3.ZERO, rk)
		# 绕握柄支点转：位置补上 pivot - R*pivot，手始终留在右下角，刀身横扫画面
		var pivot: Vector3 = KNIFE_PIVOT_MODEL * float(XFORM["knife"]["scale"])
		var b := Basis.from_euler(rot)
		holder.position += pos + (pivot - b * pivot)
		holder.rotation += rot

	# 换弹：整枪往下压、侧翻一点，弹匣掉出去再从下面插回来
	if reload_t < 1.0:
		reload_t = minf(reload_t + delta / reload_dur, 1.0)
		var r := reload_t
		var dip := 0.0
		if r < 0.22:
			dip = smoothstep(0.0, 1.0, r / 0.22)
		elif r < 0.74:
			dip = 1.0
		else:
			dip = 1.0 - smoothstep(0.0, 1.0, (r - 0.74) / 0.26)
		holder.position += Vector3(-0.018 * dip, -0.150 * dip, 0.020 * dip)
		holder.rotation.x += -0.52 * dip
		holder.rotation.z += 0.34 * dip
		if mag_node != null and is_instance_valid(mag_node):
			var drop := 0.0
			if r > 0.20 and r < 0.52:
				drop = -0.36 * smoothstep(0.0, 1.0, (r - 0.20) / 0.32)      # 旧弹匣掉出去
			elif r >= 0.52 and r < 0.90:
				drop = -0.36 * (1.0 - smoothstep(0.0, 1.0, (r - 0.52) / 0.38))  # 新弹匣推上来
			mag_node.position = _mag_base + Vector3(0, drop, 0)
	elif mag_node != null and is_instance_valid(mag_node):
		mag_node.position = _mag_base

	# ---- 行走惯性：枪挂在相机下，相机已有 bob；这里只加相对相机的滞后，避免上下双倍叠加。
	# 放在挥刀/换弹之后，防止那两段的 = 赋值把惯性冲掉。
	if _player != null:
		var dt: float = clampf(delta, 0.0005, 0.05)
		var hv: float = clampf(_player.move_speed01, 0.0, 1.0)
		var k_slow: float = 1.0 - exp(-dt * 5.0)
		var k_fast: float = 1.0 - exp(-dt * 9.0)
		_speed_lag = lerpf(_speed_lag, hv, k_slow)
		_strafe_lag = lerpf(_strafe_lag, _player.move_strafe, k_slow)
		_turn_lag = lerpf(_turn_lag, clampf(_player.turn_rate, -6.0, 6.0), k_fast)
		# 起步/急停：目标速度与滞后速度之差驱动枪身后仰/前送
		var accel: float = hv - _speed_lag
		# 与相机 bob 同相位取滞后量：稳态只剩很小的相位差，不会把 bob 放大一倍
		var bob_now: float = sin(_player.bob) * _player.bob_amp
		_bob_lag = lerpf(_bob_lag, bob_now, k_slow)
		var bob_residual: float = bob_now - _bob_lag
		holder.position += Vector3(
			_strafe_lag * 0.012 + _turn_lag * 0.002,
			bob_residual * 0.014 - accel * 0.012,
			accel * 0.045
		)
		holder.rotation.y += -_turn_lag * 0.010
		holder.rotation.z += _strafe_lag * 0.030 + accel * 0.020
		holder.rotation.x += -accel * 0.055
		_last_yaw = _player.yaw

	# 中心火光：绝对时间戳，顿帧也不会被冻结拉长
	var now_ms := Time.get_ticks_msec()
	if _flash_until > 0 and now_ms >= _flash_until:
		_flash_until = 0
		muzzle_flash.visible = false

	# 溅射火花：从枪口向外飞，边飞边缩小；位置是 holder 局部坐标，所以跟着枪口走
	if _spark_start >= 0:
		var age: float = float(now_ms - _spark_start) / 1000.0
		var t: float = clampf(age / SPARK_LIFE, 0.0, 1.0)
		if t >= 1.0:
			for s in _sparks:
				s.visible = false
			_spark_start = -1
		else:
			for i in _sparks.size():
				var s: MeshInstance3D = _sparks[i]
				s.position = _muzzle_local + _spark_dirs[i] * (_spark_speeds[i] * age)
				var k: float = _spark_scales[i] * (1.0 - t)
				s.scale = Vector3(k, k, k * 1.7)   # 沿飞行方向拉长成拖尾


## punch 语义不变：0 → 1 → 0，自动化测试直接读它。
## strength 由调用方算好（main 传 0.9 * recoil_scale），这里绝不重复乘 recoil_scale。
func recoil(strength: float = 1.0, cfg: Dictionary = {}) -> void:
	if strength <= 0.0:
		return
	punch = minf(punch + strength, 1.0)
	_recoil_decay = maxf(0.5, float(cfg.get("view_recover", 7.0)))
	_view_kick_scale = float(cfg.get("view_kick_scale", 1.0))


func melee_swing() -> void:
	swing = 0.0
	# 招式循环：左→右横砍 → 右→左横砍 → 前刺，左右连斩里夹一刀突刺
	slash_kind = (slash_kind + 1) % 3
	slash_dir = 1 if slash_kind == 0 else -1
	slash_t = 1.0
	if slash_fx != null:
		slash_fx.visible = true
		slash_mat.albedo_color.a = 0.0


## 开始换弹动作，dur 等于这把枪的换弹时间
func start_reload(dur: float) -> void:
	if _is_melee:
		return
	reload_dur = maxf(dur, 0.20)
	reload_t = 0.0


func flash() -> void:
	if muzzle_flash == null:
		return
	_flash_until = Time.get_ticks_msec() + 40
	muzzle_flash.visible = true
	muzzle_flash.rotation.z = randf() * TAU
	muzzle_flash.scale = Vector3.ONE * randf_range(0.85, 1.4)

	# 溅射：几根亮条朝枪口前方散开，每发方向/速度/长短都随机
	_spark_start = Time.get_ticks_msec()
	for i in _sparks.size():
		var d := Vector3(randf_range(-0.9, 0.9), randf_range(-0.7, 0.8), -randf_range(0.7, 1.8)).normalized()
		_spark_dirs[i] = d
		_spark_speeds[i] = randf_range(1.6, 3.4)
		_spark_scales[i] = randf_range(0.7, 1.4)
		var s: MeshInstance3D = _sparks[i]
		s.visible = true
		s.position = _muzzle_local
		s.rotation = Vector3(asin(clampf(d.y, -1.0, 1.0)), atan2(d.x, -d.z), 0.0)
		s.scale = Vector3.ONE


## 枪口的世界坐标（画弹道线用）
func muzzle_world() -> Vector3:
	return muzzle_flash.global_position


# ---------------------------------------------------------------- 几何
func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model_root.add_child(mi)


## 弹匣单独建一个节点，换弹时整块往下掉
func _mag(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> void:
	mag_node = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mag_node.mesh = bm
	mag_node.material_override = mat
	mag_node.position = pos
	mag_node.rotation = rot
	mag_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model_root.add_child(mag_node)
	_mag_base = pos


## 实例化 GLB 武器本体，并把里面的弹匣节点接给换弹动画
func _spawn_model(key: String) -> bool:
	var path: String = String(MODEL_PATH.get(key, ""))
	if path.is_empty():
		return false
	var sc := load(path) as PackedScene
	if sc == null:
		return false
	var inst: Node = sc.instantiate()
	model_root.add_child(inst)
	if key != "knife":
		var m: Node = inst.find_child("Magazine", true, false)
		if m is MeshInstance3D:
			mag_node = m
			_mag_base = mag_node.position
	return true


## 右手：从右下角伸进来
func _right_arm(to: Vector3) -> void:
	_box(Vector3(0.072, 0.072, 0.64), to + Vector3(0.055, -0.135, 0.34), _m_skin,
		Vector3(-0.34, 0.12, -0.10))


func _build_pistol() -> void:
	if _spawn_model("pistol"):
		var p0 := Vector3(0.21, -0.17, -0.40)
		_right_arm(p0 + Vector3(0, -0.10, 0.06))
		_box(Vector3(0.080, 0.080, 0.24), p0 + Vector3(-0.085, -0.135, 0.16), _m_skin,
			Vector3(-0.45, 0.35, 0.15))
		return
	var p := Vector3(0.21, -0.17, -0.40)
	_box(Vector3(0.070, 0.095, 0.26), p, _m_metal)                      # 套筒/机身
	_box(Vector3(0.050, 0.050, 0.05), p + Vector3(0, 0.012, -0.15), _m_dark)   # 枪口
	_box(Vector3(0.036, 0.036, 0.008), p + Vector3(0, 0.012, -0.177), _m_dark) # 枪口内壁：一小块黑孔，枪口不再是个实心方块
	_box(Vector3(0.030, 0.006, 0.085), p + Vector3(0.008, 0.051, -0.010), _m_dark) # 套筒顶抛壳口
	_box(Vector3(0.012, 0.016, 0.014), p + Vector3(0, 0.058, -0.125), _m_edge) # 前准星
	_box(Vector3(0.052, 0.012, 0.016), p + Vector3(0, 0.055, 0.100), _m_dark)  # 后照门
	_box(Vector3(0.072, 0.170, 0.085), p + Vector3(0, -0.115, 0.045), _m_grip,
		Vector3(-0.22, 0, 0))                                            # 握把
	_box(Vector3(0.014, 0.014, 0.085), p + Vector3(0, -0.072, -0.040), _m_metal) # 扳机护圈下沿
	_box(Vector3(0.030, 0.030, 0.06), p + Vector3(0, 0.062, 0.09), _m_dark)    # 击锤
	_mag(Vector3(0.050, 0.135, 0.056), p + Vector3(0, -0.112, 0.045), _m_dark,
		Vector3(-0.22, 0, 0))                                           # 弹匣（藏在握把里）
	_right_arm(p + Vector3(0, -0.10, 0.06))
	# 左手上来托住握把
	_box(Vector3(0.080, 0.080, 0.24), p + Vector3(-0.085, -0.135, 0.16), _m_skin,
		Vector3(-0.45, 0.35, 0.15))


## 方块兜底：按 v3 设计图把部件沿 11° 轴线错位摆好，和 GLB 的形体一致
func _knife_fallback_part(size: Vector3, pos: Vector3, mat: Material) -> void:
	var t := (pos.z + 0.5035) / 0.2585   # -1 刀尖 → +1 柄尾
	var slanted := pos + Vector3(0.052 * t, -0.091 * t, 0.0)
	_box(size, slanted, mat)


func _build_knife() -> void:
	if _spawn_model("knife"):
		_right_arm(Vector3(0.275, -0.165, -0.20))
		return
	# 单刃楔形刀身：深炭黑主板 + 冷灰刃面 + 3 mm 亮刃口 + 2 mm 刀脊
	_knife_fallback_part(Vector3(0.020, 0.058, 0.317), Vector3(0.270, -0.1195, -0.6035), _m_dark)
	_knife_fallback_part(Vector3(0.004, 0.004, 0.317), Vector3(0.270, -0.1550, -0.6035), _m_edge)
	_knife_fallback_part(Vector3(0.004, 0.004, 0.317), Vector3(0.270, -0.0840, -0.6035), _m_edge)
	# 上下对称护手 + 顶部亮线 + 20 mm 套环
	_knife_fallback_part(Vector3(0.166, 0.102, 0.030), Vector3(0.270, -0.1195, -0.4300), _m_dark)
	_knife_fallback_part(Vector3(0.150, 0.005, 0.026), Vector3(0.270, -0.0660, -0.4300), _m_edge)
	_knife_fallback_part(Vector3(0.060, 0.062, 0.020), Vector3(0.270, -0.1200, -0.4050), _m_metal)
	# 八边形柄芯 + 中段掌托（方块兜底用叠层近似）
	_knife_fallback_part(Vector3(0.056, 0.058, 0.120), Vector3(0.270, -0.1200, -0.3350), _m_dark)
	_knife_fallback_part(Vector3(0.060, 0.062, 0.060), Vector3(0.270, -0.1200, -0.3350), _m_metal)
	for zc in [-0.385, -0.363, -0.341, -0.319, -0.297]:
		_knife_fallback_part(Vector3(0.062, 0.064, 0.006), Vector3(0.270, -0.1200, zc), _m_dark)
	# 同轴外扩柄尾
	_knife_fallback_part(Vector3(0.064, 0.066, 0.030), Vector3(0.270, -0.1200, -0.2600), _m_dark)
	_right_arm(Vector3(0.275, -0.165, -0.20))


func _build_rifle() -> void:
	if _spawn_model("rifle"):
		var p0 := Vector3(0.19, -0.16, -0.50)
		_right_arm(p0 + Vector3(0, -0.075, 0.14))
		_box(Vector3(0.080, 0.080, 0.26), p0 + Vector3(-0.095, -0.115, -0.22), _m_skin,
			Vector3(-0.35, 0.45, 0.10))
		return
	var p := Vector3(0.19, -0.16, -0.50)
	_box(Vector3(0.080, 0.100, 0.56), p, _m_metal)                       # 机匣
	_box(Vector3(0.052, 0.014, 0.46), p + Vector3(0, 0.058, -0.16), _m_dark)   # 顶部导轨：给一大片平顶加层次
	_box(Vector3(0.040, 0.040, 0.34), p + Vector3(0, 0.015, -0.44), _m_dark)   # 枪管
	_box(Vector3(0.050, 0.050, 0.040), p + Vector3(0, 0.015, -0.30), _m_dark)  # 导气箍
	_box(Vector3(0.074, 0.055, 0.30), p + Vector3(0, -0.045, -0.39), _m_grip)  # 护木：枪管不再是悬空的一根细杆
	_box(Vector3(0.060, 0.060, 0.06), p + Vector3(0, 0.015, -0.63), _m_dark)   # 枪口制退器
	_box(Vector3(0.062, 0.010, 0.062), p + Vector3(0, 0.015, -0.63), _m_edge)  # 制退器顶部一道高光
	_mag(Vector3(0.062, 0.170, 0.095), p + Vector3(0, -0.125, -0.05), _m_dark,
		Vector3(0.18, 0, 0))                                             # 弹匣
	_box(Vector3(0.075, 0.095, 0.24), p + Vector3(0, -0.010, 0.38), _m_grip,
		Vector3(0.05, 0, 0))                                             # 枪托
	_box(Vector3(0.058, 0.022, 0.18), p + Vector3(0, 0.048, 0.36), _m_grip)    # 托腮板
	_box(Vector3(0.014, 0.014, 0.085), p + Vector3(0, -0.075, 0.02), _m_metal) # 扳机护圈下沿
	_box(Vector3(0.020, 0.055, 0.020), p + Vector3(0, 0.075, -0.40), _m_dark)  # 准星
	_box(Vector3(0.055, 0.045, 0.030), p + Vector3(0, 0.072, 0.14), _m_dark)   # 照门
	_box(Vector3(0.045, 0.085, 0.11), p + Vector3(0, -0.095, 0.12), _m_grip,
		Vector3(-0.20, 0, 0))                                            # 握把
	_right_arm(p + Vector3(0, -0.075, 0.14))
	# 左手前握
	_box(Vector3(0.080, 0.080, 0.26), p + Vector3(-0.095, -0.115, -0.22), _m_skin,
		Vector3(-0.35, 0.45, 0.10))


## 鲨鱼榴弹：短粗炮管 + 弹鼓 + 鲨鱼牙。没有 GLB，纯方块拼，和另外三把的材质体系一致。
func _build_shark_gun() -> void:
	var p := Vector3(0.22, -0.16, -0.50)
	_box(Vector3(0.170, 0.200, 0.48), p, _m_metal)                              # 机匣
	_box(Vector3(0.185, 0.185, 0.50), p + Vector3(0, 0.018, -0.45), _m_shark)   # 粗炮管
	_box(Vector3(0.230, 0.230, 0.07), p + Vector3(0, 0.018, -0.72), _m_metal)   # 炮口箍
	_box(Vector3(0.145, 0.105, 0.03), p + Vector3(0, 0.018, -0.755), _m_dark)   # 鲨鱼嘴（黑）
	_box(Vector3(0.036, 0.070, 0.05), p + Vector3(-0.055, -0.010, -0.760), _m_edge)  # 牙
	_box(Vector3(0.036, 0.070, 0.05), p + Vector3(0.000, -0.010, -0.760), _m_edge)
	_box(Vector3(0.036, 0.070, 0.05), p + Vector3(0.055, -0.010, -0.760), _m_edge)
	_box(Vector3(0.045, 0.040, 0.03), p + Vector3(0, 0.080, -0.735), _m_shark)  # 上颌
	_mag(Vector3(0.260, 0.260, 0.210), p + Vector3(0, -0.175, -0.010), _m_dark,
		Vector3.ZERO)                                                          # 弹鼓（换弹时掉出去）
	_box(Vector3(0.095, 0.220, 0.110), p + Vector3(0, -0.185, 0.135), _m_grip,
		Vector3(-0.24, 0, 0))                                                  # 握把
	_box(Vector3(0.140, 0.160, 0.300), p + Vector3(0, 0.005, 0.380), _m_grip)  # 枪托
	_box(Vector3(0.050, 0.040, 0.340), p + Vector3(0, 0.135, -0.140), _m_metal) # 顶部导轨
	_box(Vector3(0.030, 0.055, 0.030), p + Vector3(0, 0.175, 0.000), _m_dark)  # 照门
	_right_arm(p + Vector3(0, -0.105, 0.180))
	# 左手托住弹鼓前沿
	_box(Vector3(0.080, 0.080, 0.24), p + Vector3(-0.130, -0.150, -0.230), _m_skin,
		Vector3(-0.30, 0.52, 0.12))


## 鸡笼：右手拎着的藤篮。口沿朝上，能看见里面的编织底 ——
## 丢出去之后它会翻个跟头倒扣下去（世界里的 chicken_cage.gd 负责）。
func _build_cage() -> void:
	var p := Vector3(0.46, -0.44, -1.40)
	# 篮底：实心的一块，下面再垫一圈深色，防止从缝里透光看穿
	_box(Vector3(0.30, 0.055, 0.30), p + Vector3(0, -0.115, 0), _m_wicker)
	_box(Vector3(0.25, 0.045, 0.25), p + Vector3(0, -0.155, 0), _m_wicker_d)
	# 四根竖肋：微微向外张，篮口比篮底宽一圈
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			_box(Vector3(0.034, 0.31, 0.034), p + Vector3(sx * 0.14, 0.05, sz * 0.14),
				_m_wicker_d, Vector3(sz * 0.06, 0, -sx * 0.06))
	# 三层横藤：口大底小，条与条之间留缝，近处看得出是编织的
	for row in [[-0.045, 0.315], [0.055, 0.335], [0.155, 0.355]]:
		var y: float = row[0]
		var w: float = row[1]
		var hw := w * 0.5
		_box(Vector3(w, 0.042, 0.036), p + Vector3(0, y, hw), _m_wicker)
		_box(Vector3(w, 0.042, 0.036), p + Vector3(0, y, -hw), _m_wicker)
		_box(Vector3(0.036, 0.042, w), p + Vector3(hw, y, 0), _m_wicker)
		_box(Vector3(0.036, 0.042, w), p + Vector3(-hw, y, 0), _m_wicker)
	# 口沿加厚：拎着的那一圈
	_box(Vector3(0.40, 0.05, 0.05), p + Vector3(0, 0.20, 0.175), _m_wicker_d)
	_box(Vector3(0.40, 0.05, 0.05), p + Vector3(0, 0.20, -0.175), _m_wicker_d)
	_box(Vector3(0.05, 0.05, 0.40), p + Vector3(0.175, 0.20, 0), _m_wicker_d)
	_box(Vector3(0.05, 0.05, 0.40), p + Vector3(-0.175, 0.20, 0), _m_wicker_d)
	# 右手从右下伸上来，扣住近侧口沿
	_box(Vector3(0.10, 0.10, 0.15), p + Vector3(0.12, 0.17, 0.19), _m_skin,
		Vector3(0.30, 0.20, 0.10))
	# 小臂往下斜插出画面：篮子提得远，别用 _right_arm（那条手臂几乎正对镜头，
	# 会摊成一大块白板）
	_box(Vector3(0.080, 0.080, 0.55), p + Vector3(0.115, -0.105, 0.30), _m_skin,
		Vector3(0.95, 0.08, 0.05))
