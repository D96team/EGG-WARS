extends Node3D
## 鲨鱼榴弹的弹体：一颗会在地上弹跳的小鲨鱼。
##
## 行为：
##   1. 出膛后抛物线飞出，落地反弹（水平速度保留，垂直速度衰减）；
##   2. 落地后自己找最近的鸡，一蹦一蹦地扑过去；
##   3. 咬中后原地停住，叼着鸡做 3 秒咀嚼动作，然后缩小消失；
##   4. 一直没咬到就 18 秒后自行消失，不会永久占场。
##
## 伤害结算走 main._chicken_hit，所以金币 / 分数 / 顿帧 / 尸体都沿用玩家击杀那一套。

const GRAVITY := 26.0
const GROUND_Y := 0.30
const BOUNCE := 0.42             # 垂直速度保留比例
const HOP_V := 3.1               # 落地后每次小跳的初速度
const HOP_CD := 0.55             # 两次小跳的间隔
const RUN_SPEED := 8.5           # 贴地追鸡的速度
const SEEK_RANGE := 22.0
const BITE_RANGE := 1.05
const BITE_DY := 1.6
const CHEW_TIME := 3.0
const LIFETIME := 18.0

var world: Node3D
var main: Node
var dmg := 120
var vel := Vector3.ZERO
var chewing := false

var _age := 0.0
var _hop_t := 0.0
var _chew_t := 0.0
var _spin := 0.0
var _model: Node3D
var _body: Node3D
var _jaw: Node3D
var _tail: Node3D
var _prey: Node3D
var _light: OmniLight3D


func setup(p_world: Node3D, p_main: Node) -> void:
	world = p_world
	main = p_main
	_build_model()


func launch(v: Vector3, p_dmg: int) -> void:
	vel = v
	dmg = p_dmg
	_age = 0.0
	_hop_t = 0.0


## 出膛 / 飞行 / 弹跳 / 追鸡
func _physics_process(delta: float) -> void:
	var dt: float = clampf(delta, 0.0005, 0.05)
	if chewing:
		_tick_chew(dt)
		return

	_age += dt
	if _age > LIFETIME:
		_poof()
		return

	vel.y -= GRAVITY * dt
	# 水平位移统一放在下面的撞墙检测里做，这里只落垂直分量（否则一帧会走两次）
	position.y += vel.y * dt
	_spin += dt * (5.0 if absf(vel.y) > 1.0 else 2.0)
	if _model != null:
		_model.rotation.z = sin(_spin) * 0.10
		_model.rotation.x = clampf(-vel.y * 0.03, -0.25, 0.25)
	if _tail != null:
		_tail.rotation.y = sin(_age * 12.0) * 0.45

	# 落地：垂直速度反弹并衰减，水平速度保留一点摩擦
	if position.y <= GROUND_Y:
		position.y = GROUND_Y
		if vel.y < 0.0:
			vel.y = -vel.y * BOUNCE
			if vel.y < 1.4:
				vel.y = HOP_V
			vel.x *= 0.86
			vel.z *= 0.86

	# 贴地阶段：朝最近的鸡加速；到跟前就咬
	if position.y <= GROUND_Y + 0.06:
		_hop_t -= dt
		var prey = _nearest_chicken()
		if prey != null:
			var to := Vector3(prey.global_position.x - position.x, 0.0,
				prey.global_position.z - position.z)
			var dist := to.length()
			if dist < BITE_RANGE:
				_bite(prey)
				return
			var dir := to / maxf(dist, 0.001)
			vel.x = lerpf(vel.x, dir.x * RUN_SPEED, 1.0 - exp(-dt * 8.0))
			vel.z = lerpf(vel.z, dir.z * RUN_SPEED, 1.0 - exp(-dt * 8.0))
			_model.rotation.y = atan2(dir.x, dir.z) + PI
		if _hop_t <= 0.0 and vel.y <= 0.1:
			_hop_t = HOP_CD
			vel.y = HOP_V
	else:
		# 空中也朝目标偏一点，别一炮打出去就完全不管
		var prey2 = _nearest_chicken()
		if prey2 != null:
			var to2 := Vector3(prey2.global_position.x - position.x, 0.0,
				prey2.global_position.z - position.z)
			var d2 := to2.length()
			if d2 > 1.5:
				vel.x = lerpf(vel.x, to2.x / d2 * RUN_SPEED, 1.0 - exp(-dt * 1.6))
				vel.z = lerpf(vel.z, to2.z / d2 * RUN_SPEED, 1.0 - exp(-dt * 1.6))

	# 撞墙：按格子坐标分别试探 X / Z，撞到就反弹（别穿进墙里）
	var px: float = position.x
	var pz: float = position.z
	var nx := px + vel.x * dt
	if not _solid(nx, pz):
		position.x = nx
	else:
		vel.x = -vel.x * 0.55
	var nz := pz + vel.z * dt
	if not _solid(position.x, nz):
		position.z = nz
	else:
		vel.z = -vel.z * 0.55

	if _light != null:
		_light.light_energy = 1.25 + sin(_age * 9.0) * 0.25


func _solid(x: float, z: float) -> bool:
	if world == null or not world.has_method("point_solid"):
		return false
	return world.point_solid(Vector3(x, 0.5, z))


func _nearest_chicken() -> Node3D:
	if main == null or not is_instance_valid(main):
		return null
	var best: Node3D = null
	var best_d := SEEK_RANGE * SEEK_RANGE
	for c in main.chickens:
		if not is_instance_valid(c) or not c.alive:
			continue
		var dx: float = c.global_position.x - position.x
		var dz: float = c.global_position.z - position.z
		var d2: float = dx * dx + dz * dz
		if d2 < best_d:
			best_d = d2
			best = c
	return best


func _bite(prey: Node3D) -> void:
	chewing = true
	_chew_t = 0.0
	vel = Vector3.ZERO
	# 先按咬之前的相对位置定朝向，再贴到鸡身上（贴上去之后方向就成 0 了）
	var to_prey: Vector3 = prey.global_position - global_position
	var yaw: float = atan2(to_prey.x, to_prey.z) + PI
	position = Vector3(prey.global_position.x, GROUND_Y, prey.global_position.z)
	if _model != null:
		_model.rotation.y = yaw
	_make_prey()
	if main != null and main.has_method("_chicken_hit"):
		main._chicken_hit(prey, dmg, Vector3.ZERO, false, false, true)
	if main != null and main.audio != null:
		main.audio.play("bone_break", 0.55, 1.35)
		main.audio.play("hit", 0.40, 1.6)
	# 咬中后不再有灯光呼吸，改成血色闪烁
	if _light != null:
		_light.light_color = Color(1.0, 0.42, 0.34)


## 咀嚼 3 秒：下颌反复开合，身体前后蹭，最后缩小消失
func _tick_chew(dt: float) -> void:
	_chew_t += dt
	if _chew_t >= CHEW_TIME:
		_poof()
		return
	var t := _chew_t
	if _jaw != null:
		_jaw.rotation.x = 0.22 + absf(sin(t * 11.0)) * 0.55
	if _body != null:
		_body.position.y = sin(t * 11.0) * 0.025
		_body.rotation.z = sin(t * 5.5) * 0.06
	if _prey != null:
		_prey.rotation.z = sin(t * 11.0) * 0.22
	if _light != null:
		_light.light_energy = 0.9 + absf(sin(t * 11.0)) * 0.9


func _poof() -> void:
	set_physics_process(false)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(self, "scale", Vector3.ONE * 0.05, 0.28)
	if _light != null:
		tw.tween_property(_light, "light_energy", 0.0, 0.28)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(self):
			queue_free())


# ---------------------------------------------------------------- 模型
func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.82
	return m


func _box(size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _build_model() -> void:
	var hide := _mat(Color("#64859b"))
	var belly := _mat(Color("#dde6ec"))
	var dark := _mat(Color("#13171c"))
	var tooth := _mat(Color("#f2ecdc"))
	var gum := _mat(Color("#7c2230"))

	_model = Node3D.new()
	add_child(_model)
	_body = Node3D.new()
	_model.add_child(_body)

	_body.add_child(_box(Vector3(0.36, 0.30, 0.64), Vector3.ZERO, hide))
	_body.add_child(_box(Vector3(0.30, 0.10, 0.54), Vector3(0, -0.15, 0.01), belly))
	_body.add_child(_box(Vector3(0.05, 0.26, 0.26), Vector3(0, 0.26, 0.0), hide))       # 背鳍
	_body.add_child(_box(Vector3(0.28, 0.04, 0.18), Vector3(-0.23, -0.05, 0.02), hide,
		Vector3(0, 0, 0.30)))                                                          # 左胸鳍
	_body.add_child(_box(Vector3(0.28, 0.04, 0.18), Vector3(0.23, -0.05, 0.02), hide,
		Vector3(0, 0, -0.30)))
	_body.add_child(_box(Vector3(0.05, 0.05, 0.05), Vector3(-0.13, 0.10, -0.29), dark)) # 眼
	_body.add_child(_box(Vector3(0.05, 0.05, 0.05), Vector3(0.13, 0.10, -0.29), dark))
	_body.add_child(_box(Vector3(0.30, 0.09, 0.30), Vector3(0, 0.06, -0.34), hide))     # 上颌
	_body.add_child(_box(Vector3(0.24, 0.05, 0.05), Vector3(0, -0.01, -0.47), gum))     # 口腔

	# 下颌：单独一个枢轴，咀嚼时只转它
	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.06, -0.24)
	_body.add_child(_jaw)
	_jaw.add_child(_box(Vector3(0.28, 0.09, 0.26), Vector3(0, -0.03, -0.13), hide))
	_jaw.add_child(_box(Vector3(0.22, 0.04, 0.04), Vector3(0, 0.02, -0.24), gum))
	for i in 3:
		var tx: float = -0.09 + i * 0.09
		_body.add_child(_box(Vector3(0.035, 0.06, 0.04), Vector3(tx, -0.02, -0.46), tooth))
		_jaw.add_child(_box(Vector3(0.035, 0.06, 0.04), Vector3(tx, 0.05, -0.22), tooth))

	# 尾鳍
	_tail = Node3D.new()
	_tail.position = Vector3(0, 0.02, 0.32)
	_body.add_child(_tail)
	_tail.add_child(_box(Vector3(0.05, 0.26, 0.20), Vector3(0, 0.06, 0.10), hide))
	_tail.add_child(_box(Vector3(0.05, 0.14, 0.16), Vector3(0, -0.06, 0.10), hide))

	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.35, -0.15)
	_light.light_color = Color(0.45, 0.90, 1.0)
	_light.light_energy = 1.25
	_light.omni_range = 3.6
	_light.shadow_enabled = false
	add_child(_light)


## 咬中后叼在嘴里的鸡（只是个小道具，不代表实体鸡）
func _make_prey() -> void:
	var white := _mat(Color("#f3efe2"))
	var red := _mat(Color("#c8402f"))
	var orange := _mat(Color("#e59a35"))
	_prey = Node3D.new()
	_prey.position = Vector3(0, -0.02, -0.47)
	_body.add_child(_prey)
	_prey.add_child(_box(Vector3(0.15, 0.13, 0.20), Vector3(0, 0, 0), white))
	_prey.add_child(_box(Vector3(0.09, 0.09, 0.09), Vector3(0, 0.09, -0.09), white))
	_prey.add_child(_box(Vector3(0.04, 0.05, 0.06), Vector3(0, 0.15, -0.09), red))     # 鸡冠
	_prey.add_child(_box(Vector3(0.04, 0.03, 0.06), Vector3(0, 0.08, -0.16), orange))  # 喙
	_prey.add_child(_box(Vector3(0.02, 0.07, 0.02), Vector3(-0.04, -0.09, 0.02), orange))
	_prey.add_child(_box(Vector3(0.02, 0.07, 0.02), Vector3(0.04, -0.09, 0.02), orange))
