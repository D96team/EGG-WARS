extends CharacterBody3D
## 第一人称玩家：WASD 移动、Shift 冲刺、空格跳、左键射击

const EYE := 1.68
const SPEED := 5.15
const SPRINT_SPEED := 7.3
const GRAVITY := 22.0
const JUMP_V := 6.5
const MOUSE_SENS := 0.0022      # 默认值，实际用 mouse_sens（设置页可改）

# ---- 弹道散布（弧度）。按《三角洲行动》那套：静止最准、跑起来散、空中基本随缘
const SPREAD_IDLE := 0.0035      # 站立静止：几乎是一条线
const SPREAD_WALK := 0.018       # 走满速时额外
const SPREAD_SPRINT := 0.038     # 冲刺时补齐到这么多
const SPREAD_AIR := 0.055        # 离地额外（跳起来打基本靠运气）
const SPREAD_FIRE_STEP := 0.0075 # 每发累积
const SPREAD_FIRE_MAX := 0.028   # 累积上限
const SPREAD_RECOVER := 0.075    # 停火后每秒回缩

## 瞬时上抬 = 单发垂直幅度 * 该比例。脉冲会自行衰减掉，所以它只改变
## 「这一枪的冲击形状」，不改变长期净累积（长期仍由 recoil 决定）。
## 取 0.8：连射时每枪都有肉眼可见的上跳（约 0.6° 手枪 / 2.5° 鲨鱼枪）。
const PULSE_RATIO := 0.8

## 画面朝向的俯仰范围：向下沿用原来的 -1.5，向上留 ~1° 余量到 89°，
## 超过就翻过天顶、视线转到背后，必须挡住。这只限制"渲染朝向"，
## recoil 累积本身不封顶；超出部分只是不再继续抬高画面，压枪时仍按累积值等量抵扣。
const PITCH_DOWN_LIMIT := -1.5
const VIEW_PITCH_MAX := 1.5533

var spread := SPREAD_IDLE        # 当前总散布，HUD 准星直接读它
var spread_extra := 0.0          # 连射累积的那部分

var camera: Camera3D
var yaw := 0.0
var pitch := 0.0
var recoil := 0.0          # 累积上抬：无上限、不自动回正，只被玩家主动下压（压枪）消耗
var recoil_yaw := 0.0
## 每枪瞬时上抬脉冲：快速衰减，和 kick/shake 同性质，是「每枪咚一下」的冲击反馈。
## 独立于累积 recoil：脉冲只决定单发冲击形状，长期上抬由 recoil 持续累加。
var recoil_pulse := 0.0
var pulse_rate := 18.0     # 脉冲衰减速率（1/s），约 0.15 秒衰减干净
var kick := 0.0          # 相机往后退的幅度，配合视角上跳做出「后座感」
var bob := 0.0
var bob_amp := 0.0
var hp := 100
var max_hp := 100
var speed_mult := 1.0      # 基因药剂加成（1 = 基础移速），main 在换药剂时写入
var hurt_cd := 0.0
var alive := true
var test_lock := false      # 仅自动测试用：headless 下没有真窗口，绕过捕获检查

# ---- 设置页可调项
var mouse_sens := MOUSE_SENS
var invert_y := false
var fov := 76.0

# ---- 代码级后坐力参数（不进设置页、不写 settings.cfg）
var recoil_scale := 1.0     # 后坐力总强度（0 = 完全没有，1.5 = 夸张）

# ---- 后坐力运行时状态：只作用于视觉相机，绝不写 yaw/pitch
var shake_amp := 0.0        # 镜头抖动幅度（弧度）
var shake_t := 0.0          # 抖动相位：确定性三角函数，不用逐帧 randf
var recoil_rate := 3.0      # 水平 recoil_yaw 回正速率（1/s）；垂直 recoil 不回正
var kick_rate := 11.0       # 相机后推回位速率（1/s）
var shake_rate := 16.0      # 抖动衰减速率（1/s）
var view_lean := 0.0        # 行走侧倾（相机 roll）

## 挥刀视角反馈：由 weapon_view 每帧写入。只允许 roll 与 z 位移 ——
## 两者都不改变 -camera.basis.z 与 aim_dir()，所以不参与任何判定。
var fx_roll := 0.0
var fx_push := 0.0

## 每把枪只覆盖差异项，缺的字段一律用这里兜底；调试时改这里即可
const RECOIL_DEFAULTS := {
	"yaw_ratio": 0.09,      # 水平随机偏摆 = 垂直幅度 * yaw_ratio * randf(-1,1)
	"recover": 3.0,         # 水平 recoil_yaw 回正速率（1/s）；垂直 recoil 不回正，靠玩家手动压枪
	"yaw_max": 0.06,        # 水平偏摆累积上限（弧度）
	"shake_ratio": 0.22,    # 抖动幅度 = 垂直幅度 * shake_ratio
	"shake_decay": 16.0,    # 抖动衰减速率（1/s）
	"kick_ratio": 1.8,      # 相机后推 = 垂直幅度 * kick_ratio
	"kick_recover": 11.0,   # 后推回位速率（1/s）
	"kick_max": 0.062,      # 后推上限（米）
}

## 代码级调试参数，不对玩家暴露（设置页没有这一项，也不写 settings.cfg）。
## 命中判定吃多少后坐力：1 = 子弹完全跟枪口（垂直 recoil + 水平 recoil_yaw 都跟随）；
## 0 = 纯视觉（判定最稳，但枪口抬、子弹不抬）。默认 1 = 硬核压枪。
## 垂直 recoil 不自动回正：停火后枪口保持抬起，玩家下压鼠标改 pitch 是唯一归位路径；
## 水平 recoil_yaw 仍按 recover 回正，抖动/bob 不进判定。
@export_range(0.0, 1.0, 0.01) var aim_recoil_factor := 1.0

# ---- 行走惯性：只读暴露给挂在相机下的武器视图
var move_strafe := 0.0      # -1..1，A/D 平滑后
var move_forward := 0.0     # -1..1，W/S 平滑后
var move_speed01 := 0.0     # 水平速度 / 冲刺速度
var turn_rate := 0.0        # 平滑后的偏航角速度（rad/s）
var _last_yaw := 0.0


func set_fov(v: float) -> void:
	fov = clampf(v, 60.0, 110.0)
	if camera != null:
		camera.fov = fov


## 重开一局时清掉所有视觉偏移。竖直 recoil 不自动回正，死了又没清的话
## 新局开局视角会是歪的、还在抖 —— 必须显式归零。
func reset_view_state() -> void:
	recoil = 0.0
	recoil_yaw = 0.0
	recoil_pulse = 0.0
	kick = 0.0
	shake_amp = 0.0
	shake_t = 0.0
	bob = 0.0
	bob_amp = 0.0
	view_lean = 0.0
	fx_roll = 0.0
	fx_push = 0.0
	spread = SPREAD_IDLE
	spread_extra = 0.0
	move_speed01 = 0.0
	move_strafe = 0.0
	move_forward = 0.0
	turn_rate = 0.0
	_last_yaw = yaw
	hurt_cd = 0.0
	if camera != null:
		camera.rotation = Vector3.ZERO
		camera.position = Vector3(0, EYE, 0)

signal shot_fired(from: Vector3, dir: Vector3)
signal player_died
signal hurt_taken(from: Vector3)   # 附带攻击者世界坐标，HUD 用它算受伤红闪的方向


func _ready() -> void:
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.8
	shape.shape = cap
	shape.position = Vector3(0, 0.9, 0)
	add_child(shape)
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 0.3

	camera = Camera3D.new()
	camera.position = Vector3(0, EYE, 0)
	camera.fov = fov
	camera.near = 0.05
	# 地图 260 米见方，远裁剪从 200 放宽到 320（边长 + 余量）：长走廊、广场对角都不会再
	# 在远处被硬切掉一块。天空球半径必须小于这个值（见 main.gd SKY_SPHERE_RADIUS）。
	camera.far = 320.0
	add_child(camera)
	_last_yaw = yaw


func _input(event: InputEvent) -> void:
	# 放在 _input（而不是 _unhandled_input）：HUD 上的 ColorRect 会先吃掉鼠标事件，
	# 捕获模式下指针固定在屏幕中心，正好压在准星上，_unhandled_input 永远收不到。
	if not (event is InputEventMouseMotion):
		return
	if not alive:
		return
	if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and not test_lock:
		return
	var dx: float = event.relative.x
	var dy: float = event.relative.y
	if dx == 0.0 and dy == 0.0:
		return
	yaw -= dx * mouse_sens
	var dy_signed: float = dy if not invert_y else -dy
	apply_look_drop(dy_signed * mouse_sens)


## 玩家主动上下看：drop>0 为下压（压枪）。
## 下压优先抵扣累积后坐力；画面朝向 = min(pitch + recoil, 89°)，
## 所以即使顶到 89°，压枪也会立刻把画面放下来。抽出来便于自动测试直接调用。
func apply_look_drop(drop: float) -> void:
	if drop > 0.0 and recoil > 0.0:
		var absorbed: float = minf(recoil, drop)
		recoil -= absorbed
		drop -= absorbed
	# 手动抬头同样不能翻过天顶，钳在画面上限内。
	pitch = clampf(pitch - drop, PITCH_DOWN_LIMIT, VIEW_PITCH_MAX)


func look_at_point(p: Vector3) -> void:
	## 调试用：把视线直接对准某个点
	var d: Vector3 = p - camera.global_position
	yaw = atan2(-d.x, -d.z)
	pitch = atan2(d.y, Vector2(d.x, d.z).length())


func _physics_process(delta: float) -> void:
	if not alive:
		return

	var fw := 0.0
	var rt := 0.0
	if Input.is_physical_key_pressed(KEY_W):
		fw += 1.0
	if Input.is_physical_key_pressed(KEY_S):
		fw -= 1.0
	if Input.is_physical_key_pressed(KEY_D):
		rt += 1.0
	if Input.is_physical_key_pressed(KEY_A):
		rt -= 1.0
	var l := sqrt(fw * fw + rt * rt)
	if l > 0.0:
		fw /= l
		rt /= l

	var sprinting := Input.is_physical_key_pressed(KEY_SHIFT)
	var speed := (SPRINT_SPEED if sprinting else SPEED) * speed_mult
	var sy := sin(yaw)
	var cy := cos(yaw)
	var dir := Vector3(-sy * fw + cy * rt, 0.0, -cy * fw - sy * rt)

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	velocity.y -= GRAVITY * delta
	if is_on_floor() and Input.is_physical_key_pressed(KEY_SPACE):
		velocity.y = JUMP_V
	move_and_slide()

	# 走路的轻微晃动
	var hv := Vector2(velocity.x, velocity.z).length()
	bob_amp = lerpf(bob_amp, 1.0 if hv > 0.5 else 0.0, delta * 6.0)
	bob += delta * hv * 1.6

	# 行走惯性状态：速度/方向/转向全部平滑过渡，武器视图只读这些量
	var target_speed01: float = clampf(hv / maxf(SPRINT_SPEED * speed_mult, 0.1), 0.0, 1.0)
	var k_move: float = 1.0 - exp(-delta * 7.0)
	move_speed01 = lerpf(move_speed01, target_speed01, k_move)
	move_strafe = lerpf(move_strafe, rt, k_move)
	move_forward = lerpf(move_forward, fw, k_move)
	var raw_turn: float = (yaw - _last_yaw) / maxf(delta, 0.0001)
	_last_yaw = yaw
	# 跨 ±PI 时不要瞬间爆表
	if raw_turn > PI:
		raw_turn -= TAU
	elif raw_turn < -PI:
		raw_turn += TAU
	turn_rate = lerpf(turn_rate, clampf(raw_turn, -8.0, 8.0), 1.0 - exp(-delta * 9.0))

	_update_spread(delta)
	hurt_cd = maxf(0.0, hurt_cd - delta)
	# 后坐力：垂直 recoil 不回正（停火后枪口保持抬起，玩家必须手动下压鼠标压回）；
	# 水平 recoil_yaw 仍按 recover 指数回正，帧率无关。kick/shake 各自独立回正。
	var kd: float = exp(-delta * recoil_rate)
	recoil_yaw *= kd
	if absf(recoil_yaw) < 0.00001: recoil_yaw = 0.0
	# 瞬时脉冲按指数衰减；累积 recoil 一行都不碰，保持「不回正」
	recoil_pulse *= exp(-delta * pulse_rate)
	if recoil_pulse < 0.00001: recoil_pulse = 0.0
	kick *= exp(-delta * kick_rate)
	if absf(kick) < 0.00001: kick = 0.0
	shake_amp *= exp(-delta * shake_rate)
	# 相位按固定步长推进：同样的帧序列得到同样的抖动，采景帧可复现
	shake_t += delta * 37.0
	if shake_amp < 0.00001: shake_amp = 0.0
	# 行走侧倾：只加很小的 roll，不重复 bob 的上下位移
	view_lean = lerpf(view_lean, move_strafe * 0.010, 1.0 - exp(-delta * 5.0))

	rotation.y = yaw                     # 身体（也就是整个世界朝向）跟着视角转
	camera.position.y = EYE + sin(bob) * 0.035 * bob_amp
	camera.position.z = kick + fx_push    # 开火时相机往后一顿，再慢慢推回
	# 抖动用三个不同频率的正弦，避免上下/左右同步摆动
	var shx: float = shake_amp * sin(shake_t * 1.7)
	var shy: float = shake_amp * sin(shake_t * 2.3 + 1.1) * 0.6
	var shz: float = shake_amp * sin(shake_t * 1.3 + 2.2) * 0.5
	# recoil 无上限，但渲染朝向最多到 89°；minf 是无状态的，帧间自动跟随压枪。
	var view_pitch: float = minf(pitch + recoil + recoil_pulse, VIEW_PITCH_MAX)
	camera.rotation.x = clampf(view_pitch + shx, PITCH_DOWN_LIMIT, VIEW_PITCH_MAX)
	camera.rotation.y = recoil_yaw + shy
	camera.rotation.z = sin(bob * 0.5) * 0.006 * bob_amp + view_lean + shz + fx_roll


## 每帧算一次散布：基础 + 移动 + 空中 + 连射累积
func _update_spread(delta: float) -> void:
	var hs := Vector2(velocity.x, velocity.z).length()
	var walk_speed: float = SPEED * speed_mult
	var sprint_speed: float = SPRINT_SPEED * speed_mult
	var s := SPREAD_IDLE
	if hs <= walk_speed:
		s += SPREAD_WALK * clampf(hs / walk_speed, 0.0, 1.0)
	else:
		s += SPREAD_WALK
		s += (SPREAD_SPRINT - SPREAD_WALK) * clampf((hs - walk_speed) / maxf(sprint_speed - walk_speed, 0.1), 0.0, 1.0)
	if not is_on_floor():
		s += SPREAD_AIR
	spread_extra = maxf(0.0, spread_extra - SPREAD_RECOVER * delta)
	spread = s + spread_extra


## 带散布的瞄准方向：yaw/pitch 加上按 aim_recoil_factor 缩放的垂直/水平后坐力，
## 但不认镜头抖动与 bob —— 子弹跟着枪口走（硬核压枪），随机抖动不影响命中判定。
## recoil_pulse 也算进枪口朝向，这样连射时每发子弹仍跟着当发的冲击走。
func aim_dir() -> Vector3:
	var aim_yaw: float = yaw + recoil_yaw * aim_recoil_factor
	var aim_pitch: float = minf(pitch + (recoil + recoil_pulse) * aim_recoil_factor, VIEW_PITCH_MAX)
	aim_pitch = maxf(PITCH_DOWN_LIMIT, aim_pitch)
	# 与 camera.rotation 的默认 YXZ 欧拉序一致：R = Ry(aim_yaw) * Rx(aim_pitch)
	var b: Basis = Basis(Vector3.UP, aim_yaw) * Basis(Vector3.RIGHT, aim_pitch)
	var d: Vector3 = -b.z
	if spread <= 0.0002:
		return d
	var ang: float = randf() * TAU
	var r: float = sqrt(randf()) * spread      # sqrt 让落点在圆盘内均匀分布
	return (d + b.x * cos(ang) * r + b.y * sin(ang) * r).normalized()


## 只改视觉状态，绝不写 yaw/pitch（诊断脚本注入的角度不能被后坐力污染）
func apply_recoil(amount: float, cfg: Dictionary = {}) -> void:
	var r: Dictionary = RECOIL_DEFAULTS.duplicate(true)
	r.merge(cfg, true)
	var vert: float = amount * recoil_scale
	if vert <= 0.0:
		return
	# 垂直固定往上、无累积上限、不自动回正（只靠玩家手动压枪）；水平左右随机并受 yaw_max 约束
	recoil = maxf(0.0, recoil + vert * randf_range(0.82, 1.18))
	# 瞬时脉冲每枪「重新触发」而不是累加——累加到上限会饱和，照样变成没后坐力。
	# 直接赋值保证每枪都把脉冲顶回基准（残留部分正常情况下已衰减到很低）；
	# 随机因子让每枪力度略有差别。
	recoil_pulse = vert * PULSE_RATIO * randf_range(0.85, 1.15)
	recoil_yaw = clampf(recoil_yaw + randf_range(-1.0, 1.0) * vert * float(r.get("yaw_ratio", 0.09)),
		-float(r.get("yaw_max", 0.06)), float(r.get("yaw_max", 0.06)))
	kick = minf(kick + vert * float(r.get("kick_ratio", 1.8)), float(r.get("kick_max", 0.062)))
	shake_amp = maxf(shake_amp, vert * float(r.get("shake_ratio", 0.22)))
	recoil_rate = maxf(0.1, float(r.get("recover", 3.0)))
	shake_rate = maxf(0.1, float(r.get("shake_decay", 16.0)))
	kick_rate = maxf(0.1, float(r.get("kick_recover", 11.0)))


## 兼容旧调用 fire(0.016) / fire(w["kick"])；新调用 fire(w["kick"], w.get("recoil", {}))。
## amount 仍是垂直上跳幅度，cfg 只覆盖方向/回正/抖动等差异项。
## 返回本发的实际射击方向：调用方必须把它传给命中判定，不能事后再调 aim_dir()
## —— 那时 recoil 已经加上本发的量，会导致弹着点高于准星、且散布被采样两次。
func fire(amount: float = 0.016, recoil_cfg: Dictionary = {}) -> Vector3:
	if not alive:
		return Vector3.FORWARD
	spread_extra = minf(SPREAD_FIRE_MAX, spread_extra + SPREAD_FIRE_STEP)   # 连射越来越散
	var from: Vector3 = camera.global_position
	var dir: Vector3 = aim_dir()      # 必须在 apply_recoil 之前：本发判定不受本发后坐力影响
	shot_fired.emit(from, dir)
	apply_recoil(amount, recoil_cfg)
	return dir


func hurt(amount: int, from_pos := Vector3.ZERO) -> void:
	if hurt_cd > 0.0 or not alive:
		return
	hurt_cd = 0.42
	hp = maxi(0, hp - amount)
	hurt_taken.emit(from_pos)
	if hp <= 0:
		alive = false
		player_died.emit()
