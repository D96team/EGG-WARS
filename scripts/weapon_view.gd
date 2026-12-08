extends Node3D
## 第一人称手臂 + 武器视图模型（一律方块拼，占位美术）
## 挂在 Camera3D 下面，局部坐标原点就是眼睛。
## 负责三件表现：开火后坐、挥刀动作、枪口火光。

signal swing_strike(kind: int)   # 劈砍段开始 → 挥出音效
signal swing_hit(kind: int)      # 命中帧 → 结算伤害
signal swing_cancelled           # 切枪打断，这一刀作废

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
	"knife": {"scale": 0.78, "pos": Vector3(0.140, -0.055, -0.01)},
	"rifle": {"scale": 0.86, "pos": Vector3(0.040, -0.025, 0.03)},
	"shark_gun": {"scale": 0.82, "pos": Vector3(0.040, -0.030, 0.02)},
	"cage": {"scale": 0.62, "pos": Vector3(0.020, -0.020, 0.00)},
}

## 枪口在 holder 局部空间里的位置。Z 放在枪口前端再往前一点：
## 火光和弹道线都从这里出发，缩在枪管里面的话线会从枪身里穿出来
const MUZZLE := {
	"pistol": Vector3(0.21, -0.158, -0.590),
	"knife": Vector3(0.2441, -0.0736, -0.7565),  # v3 刀尖中心（整体 11° 旋转后）
	"rifle": Vector3(0.19, -0.145, -1.175),
	"shark_gun": Vector3(0.22, -0.135, -1.060),
}

## 新模型：带贴图的 GLB 武器本体，手臂仍由代码拼，枪口/弹匣锚点保持原样
const MODEL_PATH := {
	"pistol": "res://assets/dungeon_props/pistol_art.glb",
	"knife": "res://assets/dungeon_props/knife.glb",
	"rifle": "res://assets/dungeon_props/rifle_art.glb",
}

## 火花参数：每发溅出几根小亮条，飞出去一小段就消失
const SPARK_COUNT := 7
const SPARK_LIFE := 0.16

## 3D 刀光：世界空间拖尾。样本取自刀身真实轨迹，生成后沿视线向前飘散，
## 转视角时留在原地（不再跟着镜头走）
const TRAIL_CAP := 64                 # 环形缓冲容量
const TRAIL_LIFE := 0.14              # 样本寿命（秒，按 delta 累加的时钟）
const TRAIL_S_STEP := 0.010           # 子步：每 0.010 的 s 采一次，劈砍段约 32 个样本
const TRAIL_MAX_SUB := 8              # 单帧最多子步数
const TRAIL_EMIT0 := 0.06             # 起手末段就开始出光，尾部能接上刀
const TRAIL_EMIT1 := 0.43             # 劈砍结束 + 随势前 40%
const TRAIL_EMIT1_THRUST := 0.45      # 前刺刺到最远
const TRAIL_DRIFT := 0.25             # 沿视线向前飘散的基础速度 (m/s)
const TRAIL_SPREAD := 0.24            # 沿刃口方向（也就是运动方向）的侧向飘散 (m/s)
const TRAIL_JITTER := 0.06            # 每样本随机抖动 (m/s)，做出「散开」
const TRAIL_GROW := 0.015             # 老化时外沿向外扩的量 (m)

## 挥刀时间轴（占整刀时长的比例）：蓄力 → 劈砍 → 随势 → 收势
const SWING_SEC := 0.40               # = DEFS["knife"]["interval"]，挥砍刚好填满冷却
const SWING_WINDUP := 0.08            # 32 ms 起手
const SWING_STRIKE := 0.24            # 96 ms 劈砍
const SWING_HOLD := 0.14              # 56 ms 随势
const SWING_FOLLOW := 6.0             # 随势段刀身继续走完的余势（度）
## 命中帧：劈砍段内的归一化位置。横砍取刀身扫过准星轴的时刻，前刺取接近完全送出
const SWING_HIT_AT := [0.51, 0.51, 0.58]

## 挥刀视角反馈（很轻；只动 roll 与 z 位移，不改瞄准方向）
const VIEW_ROLL_MAX := 0.016
const VIEW_PUSH_MAX := 0.022
const VIEW_HIT_ROLL := 0.010
const VIEW_HIT_PUSH := 0.018

## 刀身几何（模型空间，米）。由 tools/generate_knife.py 的 v3 常量 + 整体 11° 旋转算出；
## 改了模型必须同步这里，tools/preview_knife_swing.py 会用 GLB 顶点反算并断言
const KNIFE_TIP_MODEL := Vector3(0.2441, -0.0736, -0.7565)
const KNIFE_TIP_EDGE_MODEL := Vector3(0.2441, -0.0823, -0.7580)
const KNIFE_TIP_SPINE_MODEL := Vector3(0.2441, -0.0650, -0.7550)
const KNIFE_BASE_MODEL := Vector3(0.2759, -0.1295, -0.4461)
const KNIFE_BASE_EDGE_MODEL := Vector3(0.2759, -0.1660, -0.4525)
const KNIFE_BASE_SPINE_MODEL := Vector3(0.2759, -0.0931, -0.4397)
const KNIFE_GRIP_MODEL := Vector3(0.2869, -0.1491, -0.3384)
## 刀光内沿：刀尖刃口往护手方向 65% 处的刃口点
const KNIFE_TRAIL_INNER_MODEL := Vector3(0.2648, -0.1367, -0.5594)
const KNIFE_SCALE := 0.78

## 手臂：两段假 IK。肩在相机后方（z>0 必然出画），肘跟着手走一点。
## 待机时前臂方向与改造前的 _right_arm 一致：从右下角斜插进画面。
const ARM_SHOULDER := Vector3(0.34, -0.55, 0.45)
const ARM_ELBOW := Vector3(0.33, -0.28, 0.07)
const ARM_ELBOW_OFF := Vector3(0.055, -0.135, 0.34)   # 握柄 → 肘的偏移方向
const ARM_THICK := 0.048
# 刀柄坐标系 X=刀轴、Y=刃口径向、Z=厚度；长边横穿刀柄。
const KNIFE_HAND_SIZE := Vector3(0.074, 0.260, 0.078)
const KNIFE_HAND_CENTER := Vector3(0.270, -0.220, -0.338)
const MOTION_PATH := "res://assets/knife_motion.json"
const MOTION_CLIPS := ["left_right","right_left","thrust"]

const PoseMath := preload("res://scripts/knife_pose_math.gd")
const KnifeAnim := preload("res://scripts/knife_anim.gd")
var view_root: Node3D
var arm_motion: Node3D
var wrist: Node3D
var _idle_clock := 0.0
var _hurt_imp := 0.0
var _combo_until := 0.0
var _queued_swing := false
var _equip_tween: Tween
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

## 3D 刀光：世界空间拖尾，样本来自刀身真实轨迹
var slash_fx: MeshInstance3D = null
var slash_mat: StandardMaterial3D = null
var slash_dir: int = 1              # +1 从左到右劈，-1 镜像（挥刀方向感 / 视角侧倾方向）
## 招式循环：0 左→右横砍，1 右→左横砍，2 前刺（CF 式左右连斩 + 突刺收尾）
var slash_kind: int = 2
var _t_out := PackedVector3Array()  # 外沿点（世界）
var _t_in := PackedVector3Array()   # 内沿点（世界）
var _t_vel := PackedVector3Array()  # 飘散速度（世界）
var _t_time := PackedFloat32Array() # 采样时刻（_trail_clock）
var _t_head := 0
var _t_count := 0
var _t_serial := 0
var _trail_clock := 0.0             # 用 delta 累加：顿帧/掉帧时变慢而不是瞬移
var _last_delta := 0.016
var _self_xf_prev := Transform3D.IDENTITY
var _hit_imp := 0.0                 # 命中脉冲，指数衰减
var _strike_pending := false
var _hit_pending := false
## 手臂：不随刀转的两段方块，挂在 WeaponView 下（不在 holder 里）
var arm_root: Node3D
var _arm_fore: MeshInstance3D
var _arm_upper: MeshInstance3D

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
static var _motion_data: Dictionary = {} # Authored document, loaded once from the bundled JSON.
static var _have_basis := false
static var _model_basis := Basis.IDENTITY


static func ensure_mats() -> void:
	if _m_skin != null:
		return
	_m_skin = _plain(Color(0.58, 0.36, 0.22))
	_m_skin.metallic_specular = 0.10
	_m_metal = _plain(Color(0.30, 0.32, 0.36))
	_m_dark = _plain(Color(0.15, 0.16, 0.19))
	_m_grip = _plain(Color(0.42, 0.28, 0.17))
	_m_edge = _plain(Color(0.58, 0.62, 0.68))
	_m_shark = _plain(Color(0.32, 0.53, 0.63))
	_m_wicker = _plain(Color(0.66, 0.46, 0.24))
	_m_wicker_d = _plain(Color(0.46, 0.31, 0.16))
	for metal in [_m_metal, _m_dark, _m_edge, _m_shark]:
		metal.roughness = 0.44
		metal.metallic = 0.65


static func _plain(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	m.metallic = 0.0
	return m


func _ready() -> void:
	ensure_mats()
	name = "WeaponView"
	view_root = Node3D.new()
	view_root.name = "ViewRoot"
	add_child(view_root)
	arm_motion = Node3D.new()
	arm_motion.name = "ArmRoot"
	view_root.add_child(arm_motion)
	wrist = Node3D.new()
	wrist.name = "Wrist"
	arm_motion.add_child(wrist)
	holder = Node3D.new()
	holder.name = "Weapon"
	wrist.add_child(holder)
	model_root = Node3D.new()          # 模型与特效分开：切枪不会把火光一起清掉
	holder.add_child(model_root)
	fx_root = Node3D.new()
	holder.add_child(fx_root)
	_make_arm()
	_make_flash()
	_make_slash()
	# 挂载链路：WeaponView → Camera3D → Player；取不到就静默关闭惯性，不影响其他表现
	var cam := get_parent() as Camera3D
	if cam != null:
		_player = cam.get_parent() as PlayerScript
		if _player != null:
			_last_yaw = _player.yaw


## 手臂：两段肤色锥形低模（前臂 + 上臂），挂在 WeaponView 下而不是 holder 里 ——
## 手臂在 model_root 里的话会跟着 holder 绕握柄转，挥刀时整条胳膊被甩飞。
func _make_arm() -> void:
	arm_root = Node3D.new()
	arm_root.name = "Arm"
	arm_root.visible = false
	add_child(arm_root)
	var bm := BoxMesh.new()
	bm.size = Vector3.ONE
	_arm_fore = MeshInstance3D.new()
	_arm_fore.mesh = _knife_forearm_mesh()
	_arm_fore.material_override = _knife_arm_skin()
	_arm_fore.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_root.add_child(_arm_fore)
	_arm_upper = MeshInstance3D.new()
	_arm_upper.mesh = bm
	_arm_upper.material_override = _knife_arm_skin()
	_arm_upper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	arm_root.add_child(_arm_upper)


## 袖口与前臂合在一个 surface，保持原绘制预算。
static func _knife_forearm_mesh() -> ArrayMesh:
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var arrays := box.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in 2:
		var size := Vector3.ONE if part == 0 else Vector3(1.12, 0.16, 1.12)
		var center := Vector3.ZERO if part == 0 else Vector3(0.0, 0.42, 0.0)
		for index in indices:
			st.set_color(Color.WHITE if part == 0 else Color(0.68, 0.61, 0.50))
			st.set_normal(normals[index])
			st.add_vertex(vertices[index] * size + center)
	st.index()
	return st.commit()


## 每帧摆一次两段假 IK：肘跟着手走一点，前臂长度基本不变，上臂微微摆动。
## wrist_cam 是掌根锚点在 WeaponView 局部空间的位置。
func _update_arm(wrist_cam: Vector3) -> void:
	arm_root.visible = false
	var hand := model_root.get_node_or_null("KnifeHand") as MeshInstance3D
	if hand == null:
		return
	# 与查看器一样：手、刀共用装配旋转，手不再锁定镜头方向。
	hand.transform = knife_hand_local_xform()



## 肘部只部分跟随手腕转向；保持在右下方，不让前臂横穿画面。
static func knife_elbow(wrist_cam: Vector3, rotation_basis: Basis) -> Vector3:
	var b := rotation_basis * knife_model_basis().x
	var follow := Basis(Vector3.UP, clampf(atan2(b.x, -b.z), -1.0, 1.0) * 0.35)
	var target := wrist_cam + follow * ARM_ELBOW_OFF
	return ARM_ELBOW.lerp(target, 0.65)


## 把单位高度的 Y 轴锥形网格摆成 a→b 的一段骨骼。本地缩放必须乘列向量：Basis.scaled() 是父空间缩放。
static func _place_bone(mi: MeshInstance3D, a: Vector3, b: Vector3, thick: float) -> void:
	var d := b - a
	var len := maxf(d.length(), 0.001)
	var z := d / len
	var x := Vector3.UP.cross(z)
	if x.length_squared() < 1e-6:
		x = Vector3.RIGHT.cross(z)
	x = x.normalized()
	var y := z.cross(x)
	mi.transform = Transform3D(x * thick, z * len, -y * thick, (a + b) * 0.5)


## 3D 刀光：世界空间拖尾。节点用 top_level 脱离相机，顶点直接写世界坐标 ——
## 挥出去的刀光留在原地，转视角不会把它带走。
## 亮度全靠逐顶点颜色（外沿亮青白、内沿深蓝近乎透明，头亮尾暗）；
## UNSHADED 下 emission 是空操作，别再指望它。
func _make_slash() -> void:
	slash_mat = StandardMaterial3D.new()
	slash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	slash_mat.vertex_color_use_as_albedo = true
	slash_mat.vertex_color_is_srgb = false
	slash_mat.albedo_color = Color(1, 1, 1, 1)
	slash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	slash_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	slash_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	slash_mat.disable_receive_shadows = true
	slash_mat.no_depth_test = false    # 世界空间刀光该被墙裁掉，也会被刀/手正确遮挡
	slash_fx = MeshInstance3D.new()
	slash_fx.name = "SlashTrail"
	slash_fx.mesh = ImmediateMesh.new()
	slash_fx.material_override = slash_mat
	slash_fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	slash_fx.extra_cull_margin = 8.0   # 每帧清空重建，AABB 兜底防剔除
	slash_fx.visible = false
	fx_root.add_child(slash_fx)        # 仍挂在 fx_root 下：继承 visible，诊断断言也不变
	slash_fx.top_level = true          # 脱离 holder/fx_root 的变换
	slash_fx.global_transform = Transform3D.IDENTITY
	_t_out.resize(TRAIL_CAP)
	_t_in.resize(TRAIL_CAP)
	_t_vel.resize(TRAIL_CAP)
	_t_time.resize(TRAIL_CAP)


func _clear_trail() -> void:
	_t_head = 0
	_t_count = 0
	if slash_fx != null:
		(slash_fx.mesh as ImmediateMesh).clear_surfaces()
		slash_fx.visible = false


## 采样：姿态是 s 的纯函数，所以子步不需要插值节点变换，直接对 s 求值即可。
## 劈砍段只有约 130 ms，按帧采样会断成折线，必须做子步。
func _sample_trail(s0: float, s1: float) -> void:
	var emit1: float = TRAIL_EMIT1_THRUST if slash_kind == 2 else TRAIL_EMIT1
	var a: float = maxf(s0, TRAIL_EMIT0)
	var b: float = minf(s1, emit1)
	if b <= a:
		return
	var cam1 := global_transform
	var actual := global_transform.affine_inverse() * holder.global_transform
	actual.basis = actual.basis.orthonormalized()
	var correction := actual * swing_xform(swing, slash_kind).affine_inverse()
	var n := clampi(int(ceil((b - a) / TRAIL_S_STEP)), 1, TRAIL_MAX_SUB)
	var fwd := -cam1.basis.z.normalized()
	for i in n:
		var f: float = float(i + 1) / float(n)
		var s: float = lerpf(a, b, f)
		var cam := _self_xf_prev.interpolate_with(cam1, f)   # 帧内相机运动补偿
		var xf := correction * swing_xform(s, slash_kind)
		var out := cam * knife_point(xf, KNIFE_TIP_EDGE_MODEL)
		var inn := cam * knife_point(xf, KNIFE_TRAIL_INNER_MODEL)
		# 刃口指向就是运动方向：沿它侧向散开，再叠一点随机抖动
		var tang := (xf.basis * _knife_edge_model()).normalized()
		var vel := fwd * TRAIL_DRIFT + tang * TRAIL_SPREAD + _hash_vec3(_t_serial) * TRAIL_JITTER
		_push_sample(out, inn, vel, _trail_clock - (1.0 - f) * _last_delta)


func _push_sample(out: Vector3, inn: Vector3, vel: Vector3, t: float) -> void:
	var k := (_t_head + _t_count) % TRAIL_CAP
	if _t_count == TRAIL_CAP:
		_t_head = (_t_head + 1) % TRAIL_CAP      # 满了就顶掉最旧的
	else:
		_t_count += 1
	_t_out[k] = out
	_t_in[k] = inn
	_t_vel[k] = vel
	_t_time[k] = t
	_t_serial += 1


## 每帧按样本年龄重建条带：向前飘散（减速）、外沿向外扩、头亮尾暗。
## 三条带（外沿亮芯 / 中段 / 内沿）让亮度从刃口往刀身方向快速衰减 ——
## 单条带整片同一个亮度会糊成一张灰纸，读不出「光」。
func _rebuild_trail() -> void:
	if slash_fx == null:
		return
	var im := slash_fx.mesh as ImmediateMesh
	if im == null:
		return
	while _t_count > 0 and _trail_clock - _t_time[_t_head] > TRAIL_LIFE:
		_t_head = (_t_head + 1) % TRAIL_CAP
		_t_count -= 1
	if _t_count < 2:
		if slash_fx.visible:
			im.clear_surfaces()
			slash_fx.visible = false
		return
	im.clear_surfaces()
	slash_fx.visible = true
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var prev_o := Vector3.ZERO
	var prev_m := Vector3.ZERO
	var prev_i := Vector3.ZERO
	var prev_a := 0.0
	for i in _t_count:
		var k := (_t_head + i) % TRAIL_CAP              # 从最旧（尾）到最新（头）
		var age: float = _trail_clock - _t_time[k]
		var life: float = clampf(1.0 - age / TRAIL_LIFE, 0.0, 1.0)
		var f: float = float(i) / float(_t_count - 1)
		var disp := _t_vel[k] * (age * (1.0 - 0.35 * age / TRAIL_LIFE))
		var po := _t_out[k] + disp
		var pi := _t_in[k] + disp
		var g := po - pi
		if g.length_squared() > 1e-10:
			po += g.normalized() * (TRAIL_GROW * (1.0 - life))   # 老化时外沿向外扩，刀光散开
		var pm := po.lerp(pi, 0.20)
		var a: float = pow(life, 1.4) * (0.30 + 0.70 * f) * (1.0 + 0.6 * smoothstep(0.82, 1.0, f))
		a = minf(a, 1.0)
		if i > 0:
			_quad(im, prev_o, prev_m, prev_i, prev_a, po, pm, pi, a)
		prev_o = po
		prev_m = pm
		prev_i = pi
		prev_a = a
	im.surface_end()


## 一段刀光 = 外沿→中段、中段→内沿两个四边形。顶点色必须先于 surface_add_vertex 设置。
func _quad(im: ImmediateMesh, o0: Vector3, m0: Vector3, i0: Vector3, a0: float,
		o1: Vector3, m1: Vector3, i1: Vector3, a1: float) -> void:
	var co0 := Color(1.00, 0.957, 0.878, 0.0)
	var cm0 := Color(1.0, 0.957, 0.878, a0 * 0.30)
	var ci0 := Color(0.60, 0.43, 0.20, 0.0)
	var co1 := Color(1.00, 0.957, 0.878, 0.0)
	var cm1 := Color(1.0, 0.957, 0.878, a1 * 0.30)
	var ci1 := Color(0.60, 0.43, 0.20, 0.0)
	_tri(im, o0, co0, m0, cm0, o1, co1)
	_tri(im, m0, cm0, m1, cm1, o1, co1)
	_tri(im, m0, cm0, i0, ci0, m1, cm1)
	_tri(im, i0, ci0, i1, ci1, m1, cm1)


func _tri(im: ImmediateMesh, p0: Vector3, c0: Color, p1: Vector3, c1: Color, p2: Vector3, c2: Color) -> void:
	im.surface_set_color(c0)
	im.surface_add_vertex(p0)
	im.surface_set_color(c1)
	im.surface_add_vertex(p1)
	im.surface_set_color(c2)
	im.surface_add_vertex(p2)


## 每样本一个确定性伪随机单位向量：同样的挥刀序列得到同样的刀光，采景帧可复现
static func _hash_vec3(n: int) -> Vector3:
	var x := float(((n + 1) * 374761393) & 0xffff) / 65535.0 * 2.0 - 1.0
	var y := float(((n + 1) * 668265263) & 0xffff) / 65535.0 * 2.0 - 1.0
	var z := float(((n + 1) * 2246822519) & 0xffff) / 65535.0 * 2.0 - 1.0
	var v := Vector3(x, y, z)
	return v.normalized() if v.length_squared() > 1e-6 else Vector3.UP


# ---------------------------------------------------------------- 挥刀姿态（纯函数）
## 查看器原始模型先 Ry(-90)Rx(90) 摆正，再 Rz(roll)Rx(pitch)Ry(yaw)。
static func design_basis(angles: Vector3) -> Basis:
	return PoseMath.design_basis(angles)


static func _rotation_key(grip: Vector3, rotation_basis: Basis) -> Dictionary:
	return {"grip": grip, "rot": rotation_basis,
		"b": rotation_basis * knife_model_basis().x,
		"edge": rotation_basis * knife_model_basis().y}


static func motion_document() -> Dictionary:
	if _motion_data.is_empty():
		var parsed: Variant=JSON.parse_string(FileAccess.get_file_as_string(MOTION_PATH))
		assert(parsed is Dictionary,"Bundled knife motion document is missing or invalid")
		_motion_data=parsed
	return _motion_data


static func swing_params(s: float,kind: int) -> Dictionary:
	var pose:=PoseMath.sample_params(motion_document(),MOTION_CLIPS[kind],clampf(s,0.0,1.0)*SWING_SEC)
	return _rotation_key(pose["grip"],pose["rot"])


## Pure authored attack pose; idle is a separate clip, including its own exact angles.
static func swing_xform(s: float,kind: int) -> Transform3D:
	return PoseMath.sample_motion(motion_document(),MOTION_CLIPS[kind],clampf(s,0.0,1.0)*SWING_SEC,KNIFE_GRIP_MODEL)


static func idle_xform() -> Transform3D:
	return PoseMath.sample_motion(motion_document(),"idle",0.0,KNIFE_GRIP_MODEL)


static func knife_hand_local_xform() -> Transform3D:
	var hand: Dictionary=motion_document()["hand"]
	return Transform3D(PoseMath.euler_basis(PoseMath.vector(hand["angles_deg"])),PoseMath.vector(hand["position_mm"])*0.001)


static func knife_point(xf: Transform3D, model_point: Vector3) -> Vector3:
	return xf.origin + xf.basis * (model_point * KNIFE_SCALE)


## 模型空间的刀身基准系 [刀身轴, 刃口指向, 刀面法线]，首次调用时正交化并缓存
static func knife_model_basis() -> Basis:
	if not _have_basis:
		var bm := (KNIFE_TIP_MODEL - KNIFE_BASE_MODEL).normalized()
		var em := KNIFE_BASE_EDGE_MODEL - KNIFE_BASE_SPINE_MODEL
		em = (em - bm * em.dot(bm)).normalized()
		_model_basis = Basis(bm, em, bm.cross(em))
		_have_basis = true
	return _model_basis


static func _knife_edge_model() -> Vector3:
	return (KNIFE_BASE_EDGE_MODEL - KNIFE_BASE_SPINE_MODEL).normalized()


## 把「想要的刀身轴 + 刃口指向」换算成 holder 的旋转：两边都是右手正交系，乘积是纯旋转
static func _knife_basis(b_dir: Vector3, e_dir: Vector3) -> Basis:
	var b := b_dir.normalized()
	var e := e_dir - b * e_dir.dot(b)
	if e.length_squared() < 1e-8:
		e = b.cross(Vector3.UP)
	e = e.normalized()
	return Basis(b, e, b.cross(e)) * knife_model_basis().inverse()


static func _ease_windup(u: float) -> float:
	return PoseMath.ease_curve("windup",u)      # 快到位，才显得有备而来


## 劈砍：前段迅速加速（峰值速度约 u=0.45），末段仍留余速，收势交给随势段
static func _ease_strike(u: float) -> float:
	return PoseMath.ease_curve("strike",u)


static func _ease_hold(u: float) -> float:
	return PoseMath.ease_curve("hold",u)                  # 余势：先冲后停


static func _lerp_key(a: Dictionary, b: Dictionary, u: float) -> Dictionary:
	return _rotation_key((a["grip"] as Vector3).lerp(b["grip"],u),PoseMath.interpolate_rotation(a["rot"],b["rot"],u))


## 命中帧：劈砍段内的归一化位置换算成 s
static func swing_hit_s(kind: int) -> float:
	return SWING_WINDUP + SWING_STRIKE * float(SWING_HIT_AT[kind])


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
	_queued_swing = false
	_combo_until = 0
	_hurt_imp = 0.0
	view_root.transform = Transform3D.IDENTITY
	arm_motion.transform = Transform3D.IDENTITY
	wrist.transform = Transform3D.IDENTITY
	# 上一刀还没到命中帧就切枪：这一刀作废，由 main 侧清掉待结算标记
	if _strike_pending or _hit_pending:
		_strike_pending = false
		_hit_pending = false
		swing_cancelled.emit()
	for c in model_root.get_children():
		model_root.remove_child(c)   # 立即摘掉：同帧连续切枪时旧模型不会还挂在树上
		c.queue_free()
	mag_node = null              # 必须在重建之前清，否则会把 _build_* 里建好的引用抹掉
	_clear_trail()               # 切枪时熄掉上一把刀残留的刀光
	_hit_imp = 0.0
	if _player != null:
		_player.fx_roll = 0.0
		_player.fx_push = 0.0
	if arm_root != null:
		arm_root.visible = false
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
	if _equip_tween != null:
		_equip_tween.kill()
	_equip_tween = create_tween()
	_equip_tween.tween_property(self, "position:y", 0.0, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# ---------------------------------------------------------------- 表现驱动
func _process(delta: float) -> void:
	if _is_melee:
		delta /= maxf(Engine.time_scale, 0.001)
	if holder == null or holder.get_child_count() == 0:
		return

	# 刀光与挥刀时钟都用 delta 累加：录屏掉帧/命中顿帧时慢放而不是瞬移
	var dt: float = clampf(delta, 0.0005, 0.05)
	if _combo_until > 0.0:
		_combo_until -= delta
	_idle_clock += dt
	_hurt_imp *= exp(-dt * 12.0)
	_trail_clock += dt
	_last_delta = dt
	_hit_imp *= exp(-dt * 14.0)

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

	# 挥刀直接采样用户编辑的关键帧；保留分层支点、刀光和命中信号。
	if _is_melee:
		var s0 := swing
		swing = minf(swing + delta / SWING_SEC, 1.0)
		var xf := swing_xform(swing, slash_kind) if swing < 1.0 else idle_xform()
		var pivot := KNIFE_GRIP_MODEL * KNIFE_SCALE
		var arm_rot := KnifeAnim.arm_basis(swing, slash_kind)
		arm_motion.transform = Transform3D(arm_rot, xf.origin + xf.basis * pivot)
		wrist.transform = Transform3D(arm_rot.inverse() * xf.basis, Vector3.ZERO)
		holder.transform = Transform3D(Basis.from_scale(_base_scale), -pivot)
		view_root.transform = KnifeAnim.breath(_idle_clock, smoothstep(0.65, 1.0, swing))
		view_root.position += Vector3(0.008, -0.016, 0.025) * _hurt_imp
		view_root.rotation.z += _hurt_imp * 0.07
		_emit_swing_signals(s0, swing)
		_sample_trail(s0, swing)
		if _player != null:
			_player.fx_roll = _swing_roll(swing, slash_kind, slash_dir) + sin(_idle_clock * 95.0) * VIEW_HIT_ROLL * _hit_imp
			_player.fx_push = _swing_push(swing)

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

	# 手臂跟着掌根走（在惯性之后取世界锚点，避免手腕脱节）
	if _is_melee:
		_update_arm(to_local(holder.to_global(knife_wrist_model())))

	# 刀光最后重建：样本按「世界坐标」存，转视角不会把它带走
	_rebuild_trail()
	_self_xf_prev = global_transform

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


## 开一刀：只置标记，伤害与音效都由 _process 里跨越判定点时发出的信号触发。
func queue_melee() -> void:
	if _is_melee and swing >= 1.0 - KnifeAnim.COMBO_WINDOW / SWING_SEC and swing < 1.0:
		_queued_swing = true


func take_melee_buffer() -> bool:
	var buffered := _queued_swing
	_queued_swing = false
	return buffered


func on_hurt() -> void:
	if _is_melee:
		_hurt_imp = 1.0


func melee_swing() -> void:
	_queued_swing = false
	# 超过连招窗口重置为左砍；保留外部指定 kind 的诊断入口。
	if _combo_until < 0.0:
		slash_kind = 2
	_combo_until = SWING_SEC + KnifeAnim.COMBO_WINDOW
	swing = 0.0
	# 招式循环：左→右横砍 → 右→左横砍 → 前刺，左右连斩里夹一刀突刺
	slash_kind = (slash_kind + 1) % 3
	slash_dir = 1 if slash_kind == 0 else -1
	_strike_pending = true
	_hit_pending = true
	_clear_trail()      # 上一刀的老样本已经快散完，清掉避免新旧刀光串成一条
	_hit_imp = 0.0


## s0 → s1 跨越判定点时发信号。用信号而不是 Timer：swing 由渲染帧推进，Timer 会脱节。
func _emit_swing_signals(s0: float, s1: float) -> void:
	if _strike_pending and s0 < SWING_WINDUP and s1 >= SWING_WINDUP:
		_strike_pending = false
		swing_strike.emit(slash_kind)
	if _hit_pending:
		var hs := swing_hit_s(slash_kind)
		# s1 >= 1.0 兜底：超大 delta 一次跨过整个劈砍段时不能把这一刀吞掉
		if (s0 < hs and s1 >= hs) or s1 >= 1.0:
			_hit_pending = false
			swing_hit.emit(slash_kind)


## 命中反馈：击杀给满脉冲，擦到给六成。main 在结算近战伤害后调。
func on_melee_hit(killed: bool) -> void:
	_hit_imp = 1.0 if killed else 0.6


## 横砍时视角轻微侧倾：劈砍段一个钟形（峰值落在命中帧附近），随势段回正。前刺不侧倾。
static func _swing_roll(s: float, kind: int, dir: int) -> float:
	if kind == 2:
		return 0.0
	var t_strike := SWING_WINDUP + SWING_STRIKE
	if s <= SWING_WINDUP or s >= t_strike + SWING_HOLD:
		return 0.0
	var peak := swing_hit_s(kind)
	var bell: float
	if s < peak:
		bell = smoothstep(SWING_WINDUP, peak, s)
	else:
		bell = 1.0 - smoothstep(peak, t_strike + SWING_HOLD, s)
	return -float(dir) * VIEW_ROLL_MAX * bell


## 劈砍段相机往前送一点，命中瞬间往后一顿。只动 position.z，不动朝向。
func _swing_push(s: float) -> float:
	var t_strike := SWING_WINDUP + SWING_STRIKE
	var p := 0.0
	if s > SWING_WINDUP and s < t_strike + SWING_HOLD:
		p = -VIEW_PUSH_MAX * sin(clampf((s - SWING_WINDUP) / (t_strike - SWING_WINDUP), 0.0, 1.0) * PI)
	return p + VIEW_HIT_PUSH * _hit_imp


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
	if key in ["pistol", "rifle"]:
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance := node as MeshInstance3D
			for surface in mesh_instance.mesh.get_surface_count():
				var old: Material = mesh_instance.mesh.surface_get_material(surface)
				var semantic := old.resource_name.to_lower() if old != null else "steel"
				mesh_instance.set_surface_override_material(surface, preload("res://scripts/art.gd").weapon_material(semantic))
	if key == "knife":
		# 导入器会关闭均匀 COLOR_0 的材质开关；显式启用，避免分面色只存在于 GLB 中。
		for node in inst.find_children("*", "MeshInstance3D", true, false):
			var mi := node as MeshInstance3D
			for surface in mi.mesh.get_surface_count():
				var source := mi.mesh.surface_get_material(surface) as StandardMaterial3D
				if source != null:
					var material := source.duplicate() as StandardMaterial3D
					material.vertex_color_use_as_albedo = true
					material.vertex_color_is_srgb = false
					mi.set_surface_override_material(surface, material)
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
		_box(Vector3(0.095, 0.10, 0.10), p0 + Vector3(0, -0.11, 0.065), _m_skin)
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
	# 手臂改由 arm_root 的两段假 IK 负责（不随刀转）；这里只在 model_root 里补一块跟着刀转的拳头
	if _spawn_model("knife"):
		_fist()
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
	_fist()


## 与查看器相同的原始模型局部装配：刀与手完全共用旋转。
static func knife_hand_xform(knife: Transform3D) -> Transform3D:
	return Transform3D(knife.basis * Basis.from_scale(Vector3.ONE * KNIFE_SCALE),knife.origin) * knife_hand_local_xform()


static func knife_hand_grip_local() -> Vector3:
	return knife_hand_local_xform().affine_inverse() * KNIFE_GRIP_MODEL


static func knife_hand_center_model() -> Vector3:
	return knife_hand_local_xform().origin


static func knife_wrist_model() -> Vector3:
	return KNIFE_HAND_CENTER + Vector3(0,-KNIFE_HAND_SIZE.y*0.5,0)


static var _m_knife_skin: StandardMaterial3D
static var _m_knife_arm: StandardMaterial3D
static func _knife_arm_skin() -> StandardMaterial3D:
	if _m_knife_arm == null:
		ensure_mats()
		_m_knife_arm = _m_skin.duplicate() as StandardMaterial3D
		_m_knife_arm.vertex_color_use_as_albedo = true
	return _m_knife_arm


static func _knife_skin() -> StandardMaterial3D:
	if _m_knife_skin == null:
		_m_knife_skin = _knife_arm_skin().duplicate() as StandardMaterial3D
		# Reference hand/forearm is one light skin block (#CFB094), no separate glove or cuff.
		_m_knife_skin.albedo_color = Color(0.812, 0.690, 0.580)
		_m_knife_skin.roughness = 0.82
		_m_knife_skin.metallic_specular = 0.0
	return _m_knife_skin


func _fist() -> void:
	var mesh := BoxMesh.new()
	mesh.size = PoseMath.vector(motion_document()["hand"]["size_mm"])*0.001
	var hand := MeshInstance3D.new()
	hand.name = "KnifeHand"
	hand.mesh = mesh
	hand.transform = knife_hand_local_xform()
	hand.material_override = _knife_skin()
	hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model_root.add_child(hand)


func _build_rifle() -> void:
	if _spawn_model("rifle"):
		var p0 := Vector3(0.19, -0.16, -0.50)
		_box(Vector3(0.09, 0.10, 0.10), p0 + Vector3(0, -0.10, 0.12), _m_skin)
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
