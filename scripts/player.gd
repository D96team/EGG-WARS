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

var spread := SPREAD_IDLE        # 当前总散布，HUD 准星直接读它
var spread_extra := 0.0          # 连射累积的那部分

var camera: Camera3D
var yaw := 0.0
var pitch := 0.0
var recoil := 0.0
var recoil_yaw := 0.0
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
var recoil_scale := 1.0     # 后坐力总强度（0 = 完全没有，1.5 = 夸张）
var fov := 76.0


func set_fov(v: float) -> void:
	fov = clampf(v, 60.0, 110.0)
	if camera != null:
		camera.fov = fov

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
	pitch = clampf(pitch - dy_signed * mouse_sens, -1.5, 1.5)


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

	_update_spread(delta)
	hurt_cd = maxf(0.0, hurt_cd - delta)
	recoil *= exp(-delta * 3.0)
	recoil_yaw *= exp(-delta * 3.0)
	kick *= exp(-delta * 11.0)

	rotation.y = yaw                     # 身体（也就是整个世界朝向）跟着视角转
	camera.position.y = EYE + sin(bob) * 0.035 * bob_amp
	camera.position.z = kick             # 开火时相机往后一顿，再慢慢推回
	camera.rotation.y = recoil_yaw       # 相机只负责额外的东西：后坐力偏摆 + 俯仰
	camera.rotation.x = clampf(pitch + recoil, -1.5, 1.5)
	camera.rotation.z = sin(bob * 0.5) * 0.006 * bob_amp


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


## 带散布的视线方向：在视线周围一个圆锥里均匀取点
func aim_dir() -> Vector3:
	var d: Vector3 = -camera.global_transform.basis.z
	if spread <= 0.0002:
		return d
	var right: Vector3 = camera.global_transform.basis.x
	var up: Vector3 = camera.global_transform.basis.y
	var ang: float = randf() * TAU
	var r: float = sqrt(randf()) * spread      # sqrt 让落点在圆盘内均匀分布
	return (d + right * cos(ang) * r + up * sin(ang) * r).normalized()


func shake_recoil(amount: float) -> void:
	amount *= recoil_scale
	if amount <= 0.0:
		return
	# 每一枪的抖动方向都不一样：俯仰固定往上，偏摆左右随机
	recoil += amount * randf_range(0.82, 1.18)
	recoil_yaw += randf_range(-0.0015, 0.0015)
	kick = minf(kick + amount * 1.8, 0.062)


func fire(amount: float = 0.016) -> void:
	if not alive:
		return
	spread_extra = minf(SPREAD_FIRE_MAX, spread_extra + SPREAD_FIRE_STEP)   # 连射越来越散
	var from: Vector3 = camera.global_position
	var dir: Vector3 = aim_dir()
	shot_fired.emit(from, dir)
	shake_recoil(amount)


func hurt(amount: int, from_pos := Vector3.ZERO) -> void:
	if hurt_cd > 0.0 or not alive:
		return
	hurt_cd = 0.42
	hp = maxi(0, hp - amount)
	hurt_taken.emit(from_pos)
	if hp <= 0:
		alive = false
		player_died.emit()
