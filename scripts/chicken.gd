extends Node3D
## 体素小鸡：方块拼装的模型 + 追击 AI + 受击/精英染色
## 尺寸完全对齐网页版的体素版（身体 0.54×0.44×0.62，总高约 1.27）

signal died(chicken)

## 被打死瞬间的击退方向（_make_corpse 会取走并清零），用来让尸体滑出去
var knock := Vector3.ZERO

const BODY_Y := 0.58
const HEAD_Y := 1.12
const HEAD_Z := 0.24
const ATK_RANGE := 1.18
const ATK_CD := 1.4
const ATK_DMG := 7
const GREEN := Color(0.16, 0.62, 0.27)
const MINI_SCALE := 0.2        # 迷你鸡：五分之一体型

## ---- 开智鸡（smart）----
## 模样和普通鸡一模一样，只在行为上偷偷变聪明：靠近玩家时每 1.6 秒掷一次 50%，
## 中了就「冲刺」一段 —— 移速 ×1.2，同时沿正弦横向摆动走 S 形，很难直线瞄。
const SMART_DASH_CHANCE := 0.5     # 靠近玩家时每次判定的概率
const SMART_DASH_SPEED := 1.2      # 冲刺期间移速倍率（+20%）
const SMART_DASH_TIME := 1.3       # 一次冲刺持续多久
const SMART_DASH_CD := 1.6         # 两次判定的间隔
const SMART_NEAR := 12.0           # 多近算「靠近角色」（比 10 米的追击视野稍宽）
const SMART_WEAVE_AMP := 0.62      # S 形摆幅（横向分量 / 前进分量 ≈ 0.62 → 约 32°）
const SMART_WEAVE_FREQ := 4.6      # 摆动角频率（弧度/秒），一个来回约 1.4 秒

const Art := preload("res://scripts/art.gd")

# ---- 静态资源（所有鸡共用一份顶点数据）
static var _mesh_body: ArrayMesh
static var _mesh_head: ArrayMesh
static var _mesh_comb: ArrayMesh
static var _mesh_beak: ArrayMesh
static var _mesh_eye: ArrayMesh
static var _mesh_leg: ArrayMesh
static var _mat_feather: StandardMaterial3D
static var _mat_head: StandardMaterial3D
static var _mat_comb: StandardMaterial3D
static var _mat_beak: StandardMaterial3D
static var _mat_eye: StandardMaterial3D
static var _mat_leg: StandardMaterial3D
static var _mesh_xray: Mesh          # 头顶透视光点（SphereMesh）
static var _mat_xray: ShaderMaterial
static var _built := false


var hp := 25
var max_hp := 25
var speed := 2.64              # 2.2 × 1.2：全体鸡移速上调 20%（难度）
var elite := false
var _dash_visual_on := false
var smart := false             # 开智鸡：靠近时会冲刺 + S 形走位
var caged := false             # 被鸡笼扣住：停 AI、不追不啄，但还能被打死
var tier := 0
var mini := false              # 迷你鸡（1/5 体型）
var mini_scale := 1.0
var alive := true
var atk_cd := 0.0
var phase := 0.0
var peck := 0.0
var hurt_flash := 0.0
var eat_target = null          # 正在进食的尸体节点
var eat_t := 0.0
var eat_bar: MeshInstance3D
var world: Node3D
var player: Node3D

var xray: MeshInstance3D        # 隔墙轮廓（只剩最后几只时才亮）
var xray_on := false

var _stuck_t := 0.0            # 顶着墙走不动的累计时间（用来触发绕行/侧滑）
var _slide_side := 1.0         # 沿墙侧滑的方向，卡久了翻面

var _dash_t := 0.0             # 开智鸡：本次冲刺剩余时间
var _dash_cd := 0.0            # 开智鸡：下一次掷骰的冷却
var _weave := 0.0              # 开智鸡：S 形走位的相位
var _dashing := false          # 本帧是否在冲刺（腿部动画 / 前倾用）

var body: MeshInstance3D
var head_group: Node3D
var leg_l: Node3D
var leg_r: Node3D
var _mats: Array = []          # 这只鸡自己的材质（精英才独立）
var _base_colors: Array = []   # 材质基准色：受击白闪必须从这里 lerp，不能用当前色累积（会永久漂白）


static func ensure_assets() -> void:
	if _built:
		return
	_built = true
	var feather_tex := Art.pixel_texture("feather",
		Color("#f8f3e6"), [Color("#eae2cd"), Color("#fffdf6"), Color("#dbd2ba"), Color("#f1ead8")], Color("#cdc4ac"))
	var head_tex := Art.pixel_texture("head",
		Color("#fdfaf0"), [Color("#f2ebd9"), Color("#ffffff"), Color("#e6ddc8")], Color("#d9d0ba"))
	_mat_feather = Art.mat(feather_tex)
	_mat_head = Art.mat(head_tex)
	Art.organic(_mat_feather)
	Art.organic(_mat_head)
	_mat_comb = Art.mat(null, Color("#cf3b2f"))
	_mat_beak = Art.mat(null, Color("#e89a34"))
	_mat_eye = Art.mat(null, Color("#191919"))
	_mat_leg = Art.mat(null, Color("#d8862c"))

	# 身体 + 翅膀 + 尾巴（羽毛）
	_mesh_body = Art.build_voxel_mesh([
		{"c": Vector3(0, BODY_Y, 0), "s": Vector3(0.54, 0.44, 0.62), "m": _mat_feather},
		{"c": Vector3(-0.305, BODY_Y + 0.02, -0.02), "s": Vector3(0.09, 0.36, 0.46), "m": _mat_feather},
		{"c": Vector3(0.305, BODY_Y + 0.02, -0.02), "s": Vector3(0.09, 0.36, 0.46), "m": _mat_feather},
		{"c": Vector3(0, BODY_Y + 0.16, -0.35), "s": Vector3(0.26, 0.40, 0.18), "m": _mat_feather, "rot": Vector3(-0.6, 0, 0)},
	])
	# 脖子 + 头（相对头组原点）
	_mesh_head = Art.build_voxel_mesh([
		{"c": Vector3(0, -0.24, -0.06), "s": Vector3(0.16, 0.24, 0.16), "m": _mat_head},
		{"c": Vector3.ZERO, "s": Vector3(0.30, 0.30, 0.30), "m": _mat_head},
	])
	# 鸡冠 + 肉垂
	var comb: Array = []
	for i in 3:
		comb.append({"c": Vector3(0, 0.19 + (0.03 if i == 1 else 0.0), -0.07 + i * 0.07), "s": Vector3(0.05, 0.09, 0.05), "m": _mat_comb})
	comb.append({"c": Vector3(0, -0.18, 0.15), "s": Vector3(0.07, 0.12, 0.06), "m": _mat_comb})
	_mesh_comb = Art.build_voxel_mesh(comb)
	# 喙
	_mesh_beak = Art.build_voxel_mesh([
		{"c": Vector3(0, -0.01, 0.21), "s": Vector3(0.10, 0.07, 0.14), "m": _mat_beak},
	])
	# 眼睛
	_mesh_eye = Art.build_voxel_mesh([
		{"c": Vector3(-0.078, 0.05, 0.151), "s": Vector3(0.065, 0.065, 0.03), "m": _mat_eye},
		{"c": Vector3(0.078, 0.05, 0.151), "s": Vector3(0.065, 0.065, 0.03), "m": _mat_eye},
	])
	# 清场最后几只鸡的透视光点：挂在头顶的一个小发光球。
	# 用自定义 shader 而不是 StandardMaterial3D —— Compatibility 渲染器会忽略
	# no_depth_test 这个属性，但认 render_mode 里的 depth_test_disabled。
	# 用户明确要求「不是整只鸡的轮廓，而是头上的小光点」，所以这里只放一个球。
	var xsh := Shader.new()
	xsh.code = """shader_type spatial;
render_mode unshaded, depth_draw_never, depth_test_disabled, blend_add, cull_disabled, fog_disabled;

uniform vec4 tint : source_color = vec4(1.0, 0.80, 0.30, 0.85);

void fragment() {
	ALBEDO = tint.rgb;
	ALPHA = tint.a;
}
"""
	_mat_xray = ShaderMaterial.new()
	_mat_xray.shader = xsh
	_mat_xray.set_shader_parameter("tint", Color(1.0, 0.80, 0.30, 0.85))
	var xsm := SphereMesh.new()
	xsm.radius = 0.085
	xsm.height = 0.17
	xsm.radial_segments = 10
	xsm.rings = 6
	xsm.material = _mat_xray
	_mesh_xray = xsm

	# 腿 + 脚（相对腿根）
	_mesh_leg = Art.build_voxel_mesh([
		{"c": Vector3(0, -0.18, 0), "s": Vector3(0.075, 0.36, 0.075), "m": _mat_leg},
		{"c": Vector3(0, -0.345, 0.04), "s": Vector3(0.14, 0.035, 0.18), "m": _mat_leg},
	])


func setup(p_world: Node3D, p_player: Node3D, is_elite: bool = false, p_mini: bool = false) -> void:
	ensure_assets()
	world = p_world
	player = p_player
	elite = is_elite
	mini = p_mini
	mini_scale = MINI_SCALE if p_mini else 1.0

	var feather := _mat_feather
	var head := _mat_head
	if elite:
		feather = feather.duplicate()
		head = head.duplicate()
		_mats = [feather, head]

	body = MeshInstance3D.new()
	body.mesh = _mesh_body
	body.material_override = feather
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(body)

	head_group = Node3D.new()
	head_group.position = Vector3(0, HEAD_Y, HEAD_Z)
	add_child(head_group)
	_attach(head_group, _mesh_head, head)
	_attach(head_group, _mesh_comb, _mat_comb)
	_attach(head_group, _mesh_beak, _mat_beak)
	_attach(head_group, _mesh_eye, _mat_eye)

	leg_l = Node3D.new()
	leg_l.position = Vector3(-0.12, 0.36, 0.06)
	add_child(leg_l)
	_attach(leg_l, _mesh_leg, _mat_leg)

	leg_r = Node3D.new()
	leg_r.position = Vector3(0.12, 0.36, 0.06)
	add_child(leg_r)
	_attach(leg_r, _mesh_leg, _mat_leg)

	# 光点挂在头组上：鸡低头啄食 / 吃尸体时它也跟着头动，像顶着一颗小灯
	xray = MeshInstance3D.new()
	xray.mesh = _mesh_xray
	xray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	xray.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	xray.visible = false
	head_group.add_child(xray)
	xray.position = Vector3(0, 0.30, 0)     # 头顶上方 0.30 米（头组原点在 HEAD_Y）

	if elite:
		paint_elite()
		var crest := MeshInstance3D.new()
		crest.mesh = Art.box_mesh(Vector3(0.10, 0.10, 0.10), Art.metal(null, Color("#d3ab62")))
		crest.position = Vector3(0, 0.4, 0)
		head_group.add_child(crest)
	if mini:
		scale = Vector3.ONE * mini_scale
		_add_mini_glow()


## 迷你鸡只有普通鸡 1/5 高，远处几乎看不见 —— 脚边挂一团暖光当标记
func _add_mini_glow() -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.5
	sm.height = 2.4
	sm.radial_segments = 8
	sm.rings = 4
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	m.albedo_color = Color(1.0, 0.85, 0.45, 0.30)
	sm.material = m
	mi.mesh = sm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	mi.position = Vector3(0, 0.8, 0)     # 局部坐标，会被 0.2 缩放成 0.16 米高
	add_child(mi)


func _attach(parent: Node3D, mesh: ArrayMesh, material: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


## 精英染色：只染羽毛和头，冠/喙/腿保持原色
func paint_elite() -> void:
	if _mats.size() < 2:
		return
	var k: float = minf(0.9, 0.62 + tier * 0.1)
	var c := Color.WHITE.lerp(GREEN, k)
	_mats[0].albedo_color = c
	_mats[1].albedo_color = c
	_base_colors = [c, c]              # 每次进阶重染色后同步基准，白闪结束后要写回这里
	_mats[0].emission_enabled = tier > 0
	_mats[1].emission_enabled = tier > 0
	_mats[0].emission = GREEN * (0.05 * tier)
	_mats[1].emission = GREEN * (0.05 * tier)


## 头顶透视光点开关（只在清场阶段剩最后几只鸡时由 main 打开，防卡关）
func set_xray(on: bool) -> void:
	if xray == null or xray_on == on:
		return
	xray_on = on
	xray.visible = on


func take_damage(amount: int) -> bool:
	if not alive:
		return false
	hp -= amount
	hurt_flash = 0.12
	if hp <= 0:
		hp = 0
		alive = false
		died.emit(self)
		return true
	return false


func is_blocked(x: float, z: float, r: float) -> bool:
	return world.footprint_blocked(x, z, r)


## 被同伴推进墙里之后必须能自己出来：一旦陷在石头里，四个方向全都是 blocked，
## 表现出来就是「鸡站着不动、半个身子在墙里」。
## 这里每帧朝最近的一个干净格心做一次很短的位置修正（不经过 blocked 判定，否则出不来）。
func _push_out(delta: float, r: float) -> bool:
	if not is_blocked(position.x, position.z, r):
		return false
	var c: Vector2i = world.world_to_cell(position)
	var best := Vector3.ZERO
	var best_d := INF
	for dz in range(-2, 3):
		for dx in range(-2, 3):
			var nc: Vector2i = c + Vector2i(dx, dz)
			if world.is_wall(nc.x, nc.y):
				continue
			var p: Vector3 = world.cell_center(nc.x, nc.y)
			if world.point_solid(p) or is_blocked(p.x, p.z, r):
				continue                     # 太窄的落点（暗巷内芯边上）不当目标
			var dd: float = (p.x - position.x) * (p.x - position.x) + (p.z - position.z) * (p.z - position.z)
			if dd < best_d:
				best_d = dd
				best = p
	if best_d == INF:
		return false
	var to := Vector3(best.x - position.x, 0.0, best.z - position.z)
	var dist := to.length()
	if dist < 0.03:
		return false
	position += (to / dist) * minf(dist, 6.0 * delta)
	return true


func physics_tick(delta: float, eating_speed_zero: bool = false) -> void:
	if not alive:
		return
	atk_cd = maxf(0.0, atk_cd - delta)
	hurt_flash = maxf(0.0, hurt_flash - delta)
	if hurt_flash > 0.0:
		var f := hurt_flash / 0.12
		for i in _mats.size():
			if i < _base_colors.size():
				_mats[i].albedo_color = _base_colors[i].lerp(Color.WHITE, 0.55 * f)
	elif _base_colors.size() > 0:
		# 闪完必须写回基准色，否则每帧 lerp 的累积会让精英永久停在偏白状态
		for i in _mats.size():
			if i < _base_colors.size():
				_mats[i].albedo_color = _base_colors[i]

	var ppos: Vector3 = player.global_position
	var dx: float = ppos.x - position.x
	var dz: float = ppos.z - position.z
	var d: float = sqrt(dx * dx + dz * dz)
	if d < 0.0001:
		d = 0.0001

	# 被鸡笼扣住：原地蹲下缩头，不追人、不啄人、不吃尸体。
	# 依然留在 chickens 里（清场要算它），也依然能被准星打中 —— 笼子只是表现。
	if caged:
		var k0 := minf(1.0, delta * 9.0)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, k0)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, k0)
		body.position.y = lerpf(body.position.y, -0.10, k0)
		head_group.position = head_group.position.lerp(
			Vector3(0, HEAD_Y - 0.26, HEAD_Z - 0.05), k0)
		head_group.rotation.x = lerpf(head_group.rotation.x, 0.28, k0)
		# 关在篮子里会小幅度挣扎：头左右摆一点，不是完全静止的木头
		head_group.rotation.y = sin(phase * 2.6) * 0.16
		phase += delta * 2.4
		peck = 0.0
		atk_cd = maxf(atk_cd, 0.35)
		return

	var dir := Vector3.ZERO
	if eat_target != null:
		# 进食时站定，转身对着尸体
		var ep: Vector3 = eat_target.global_position
		var ex: float = ep.x - position.x
		var ez: float = ep.z - position.z
		if absf(ex) + absf(ez) > 0.001:
			dir = Vector3(ex, 0, ez).normalized()
	elif d < 10.0 and world.visible_from(position, ppos):
		dir = Vector3(dx / d, 0, dz / d)
	else:
		dir = world.flow_dir(position)
		if dir == Vector3.ZERO:
			# 不可达就原地晃动
			phase += delta * 0.6
			dir = Vector3(sin(phase * 1.7), 0, cos(phase * 1.3)).normalized()

	var sc: float = scale.x if scale.x > 0.01 else 1.0
	var r := 0.36 * minf(1.7, sc)
	# 陷进石头里就先爬出来，这一帧不再做正常移动
	if _push_out(delta, r):
		dir = Vector3.ZERO

	# ---- 开智鸡：靠近玩家时掷 50%，中了就冲一段（+20% 移速 + S 形走位）----
	_dashing = false
	if smart and eat_target == null and dir.length() > 0.01 and d < SMART_NEAR \
			and world.visible_from(position, ppos):
		_dash_cd = maxf(0.0, _dash_cd - delta)
		if _dash_t > 0.0:
			_dash_t = maxf(0.0, _dash_t - delta)
			_dashing = true
		elif _dash_cd <= 0.0:
			_dash_cd = SMART_DASH_CD
			if randf() < SMART_DASH_CHANCE:
				_dash_t = SMART_DASH_TIME
				_weave = 0.0
				_dashing = true
		if _dashing:
			# 沿正弦左右摆：dir 上叠一个垂直分量，轨迹就是 S 形
			_weave += delta * SMART_WEAVE_FREQ
			var side := Vector3(-dir.z, 0.0, dir.x)
			dir = (dir + side * sin(_weave) * SMART_WEAVE_AMP).normalized()

	if smart and _dashing != _dash_visual_on:
		_dash_visual_on = _dashing
		if _mats.is_empty():
			var feather: StandardMaterial3D = body.material_override.duplicate()
			var head: StandardMaterial3D = head_group.get_child(0).material_override.duplicate()
			body.material_override = feather
			head_group.get_child(0).material_override = head
			_mats = [feather, head]
		for material in _mats:
			material.rim_enabled = _dashing
			material.rim = 0.55
			material.rim_tint = 0.0
	var moving := false
	var want_move: bool = not eating_speed_zero \
		and not (eat_target == null and d < 1.10 * sc) \
		and dir.length() > 0.01
	if want_move:
		var spd: float = speed * (SMART_DASH_SPEED if _dashing else 1.0) \
			* (0.15 if peck > 0.0 else 1.0)
		var nx := position.x + dir.x * spd * delta
		if not is_blocked(nx, position.z, r):
			position.x = nx
			moving = true
		var nz := position.z + dir.z * spd * delta
		if not is_blocked(position.x, nz, r):
			position.z = nz
			moving = true

		_stuck_t = maxf(0.0, _stuck_t - delta * 0.8) if moving else _stuck_t + delta

		# 顶着墙角不动：先改走流场（它会绕开墙），光直冲会被墙黏住
		if _stuck_t > 0.18:
			var fd: Vector3 = world.flow_dir(position)
			if fd.length() > 0.01:
				var fx := position.x + fd.x * spd * delta
				if not is_blocked(fx, position.z, r):
					position.x = fx
					moving = true
				var fz := position.z + fd.z * spd * delta
				if not is_blocked(position.x, fz, r):
					position.z = fz
					moving = true
				if moving:
					dir = fd

		# 还不动就沿墙侧滑：贴 90° 内角时两个轴向都被挡，只有斜着蹭才能出来
		if not moving and _stuck_t > 0.5:
			var side := Vector3(-dir.z, 0.0, dir.x) * _slide_side
			var sx := position.x + side.x * spd * delta
			if not is_blocked(sx, position.z, r):
				position.x = sx
				moving = true
			var sz := position.z + side.z * spd * delta
			if not is_blocked(position.x, sz, r):
				position.z = sz
				moving = true
			if _stuck_t > 1.4:
				_slide_side = -_slide_side
				_stuck_t = 0.3
	else:
		_stuck_t = 0.0

	# 朝向平滑
	if dir.length() > 0.01:
		var target_yaw := atan2(dir.x, dir.z)
		var diff := target_yaw - rotation.y
		while diff > PI:
			diff -= TAU
		while diff < -PI:
			diff += TAU
		rotation.y += diff * minf(1.0, delta * 9.0)

	# 走路摆动（冲刺时腿倒得更快，跑起来像在扑腾）
	phase += delta * (1.2 + speed * 3.4 * (SMART_DASH_SPEED if _dashing else 1.0))
	var swing := sin(phase * 2.0) * 0.35
	if moving:
		leg_l.rotation.x = swing
		leg_r.rotation.x = -swing
		body.position.y = sin(phase * 2.0) * 0.012
	else:
		var k := minf(1.0, delta * 8.0)
		leg_l.rotation.x = lerpf(leg_l.rotation.x, 0.0, k)
		leg_r.rotation.x = lerpf(leg_r.rotation.x, 0.0, k)
		body.position.y = lerpf(body.position.y, 0.0, k)

	# 头部：啄食 / 进食低头 / 回正
	if peck > 0.0:
		peck -= delta
		var k2 := sin(clampf(1.0 - peck / 0.45, 0.0, 1.0) * PI)
		head_group.position = Vector3(0, HEAD_Y - k2 * 0.22, HEAD_Z + k2 * 0.17)
		head_group.rotation.x = k2 * 0.8
	elif eat_target != null:
		var k3 := minf(1.0, delta * 12.0)
		head_group.position = head_group.position.lerp(Vector3(0, HEAD_Y - 0.34, HEAD_Z + 0.10), k3)
		head_group.rotation.x = lerpf(head_group.rotation.x, 0.75, k3)
	else:
		var k4 := minf(1.0, delta * 10.0)
		head_group.position = head_group.position.lerp(Vector3(0, HEAD_Y, HEAD_Z), k4)
		head_group.rotation.x = lerpf(head_group.rotation.x, 0.0, k4)
		head_group.rotation.y = lerpf(head_group.rotation.y, 0.0, k4)

	# 头顶光点：远处适当放大（几十米外只有几个像素会看不见），但保持"小光点"不膨胀成光球；
	# 再叠一点呼吸感。迷你鸡整只缩小到 0.2，这里按体型倒数补回来，光点大小才和普通鸡一致。
	if xray_on and xray != null:
		var dd: float = position.distance_to(player.global_position)
		var boost: float = clampf(dd / 20.0, 1.0, 2.6)
		var inv_sc: float = 1.0 / sc
		xray.scale = Vector3.ONE * (boost + sin(phase * 3.4) * 0.06) * inv_sc

	# 攻击玩家：迷你鸡够得着的距离和造成的伤害都按体型缩，不然一只 25 厘米的小鸡
	# 隔着 1.18 米啄你 7 点血，看着很荒谬
	if d < ATK_RANGE * sc and atk_cd <= 0.0 and eat_target == null and world.visible_from(position, ppos):
		atk_cd = ATK_CD
		peck = 0.45
		player.hurt(maxi(1, int(round(ATK_DMG * sc))), global_position)


func set_eat_bar(k: float) -> void:
	if eat_bar == null:
		eat_bar = MeshInstance3D.new()
		var m := StandardMaterial3D.new()
		m.albedo_color = Color("#ffd93b")
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		eat_bar.mesh = Art.box_mesh(Vector3(1, 0.085, 0.05), m)
		eat_bar.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(eat_bar)
	var s := scale.x if scale.x > 0.01 else 1.0
	var w := 0.62 * maxf(0.08, k)
	eat_bar.visible = true
	eat_bar.scale = Vector3(w / s, 1.0 / s, 1.0 / s)
	eat_bar.position = Vector3((-0.62 + w) * 0.5 / s, (HEAD_Y + 0.34) / s, 0)


func hide_eat_bar() -> void:
	if eat_bar != null:
		eat_bar.visible = false
