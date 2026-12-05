extends Node3D
## 鸡笼：一个倒扣的藤篮。丢出去落地后自动扣住附近最近的一只鸡，
## 被扣住的鸡无限期定住（不追人、不啄人、不吃尸体），给玩家腾出准备时间。
##
## 设计要点：
##   1. 篮子只有一层壳，没有碰撞体 —— 被扣住的鸡仍然能被枪打中（清场不能卡死）；
##   2. 鸡死了篮子不消失，留在原地可以按 F 收回；
##   3. 收回时鸡恢复自由（是「控住」不是「处决」）；
##   4. 篮子的尺寸跟着鸡的体型走（迷你鸡 / 吃肥的精英鸡都能罩住）。
##
## 计时与飞行由 main._update_cages() 每帧推动，不用自己的 _physics_process，
## 这样验收脚本可以手动推帧，不依赖真实时间。

const Art := preload("res://scripts/art.gd")

const BASE_H := 1.12              # 篮身高（倒扣后从地面到顶）
const RIM_W := 0.88               # 篮口宽度（贴地那一圈）
const TOP_W := 0.60               # 篮底宽度（扣上后朝上的那一面）
const CAPTURE_RADIUS := 2.2       # 落地时多远内的鸡会被扣住（篮子本身 ~0.9 米宽，留点手感余量）
const GRAVITY := 22.0
const THROW_SPEED := 7.6
const THROW_UP := 3.6
const WALL_R := 0.42              # 飞行撞墙判定半径（按体型缩放）

static var _mesh: ArrayMesh
static var _mesh_rim: ArrayMesh
static var _built := false

var world: Node3D
var main: Node
var vel := Vector3.ZERO
var flying := true
var tenant = null                 # 被扣住的鸡（null = 空笼）

var _model: Node3D
var _label: Label3D
var _t := 0.0
var _land_flash := 0.0


static func ensure_assets() -> void:
	if _built:
		return
	_built = true
	var wicker := Art.mat(Art.pixel_texture("cage_wicker",
		Color("#b9854a"), [Color("#c99759"), Color("#a9743d"), Color("#d2a468")], Color("#6f4a26")))
	var wicker_dark := Art.mat(null, Color("#8a5f33"))
	var wicker_hi := Art.mat(null, Color("#d8a96b"))

	# 倒扣的篮子：口大底小。横向藤条一层层收进去，条与条之间留缝 ——
	# 缝里能看见鸡，玩家一眼知道笼子里有东西。
	var parts: Array = []
	var bands := 6
	for i in bands:
		var k: float = float(i) / float(bands)                 # 0 = 贴地，1 = 顶部
		var y: float = 0.10 + k * (BASE_H - 0.22)
		var w: float = lerpf(RIM_W, TOP_W, k)
		var th: float = 0.075
		var mat: Material = wicker if i % 2 == 0 else wicker_dark
		parts.append({"c": Vector3(0, y, w * 0.5), "s": Vector3(w, th, 0.055), "m": mat})
		parts.append({"c": Vector3(0, y, -w * 0.5), "s": Vector3(w, th, 0.055), "m": mat})
		parts.append({"c": Vector3(w * 0.5, y, 0), "s": Vector3(0.055, th, w), "m": mat})
		parts.append({"c": Vector3(-w * 0.5, y, 0), "s": Vector3(0.055, th, w), "m": mat})
	# 四根竖肋：把一层层藤条串起来，篮子才不像悬空的圈
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			parts.append({"c": Vector3(sx * RIM_W * 0.5, BASE_H * 0.5, sz * RIM_W * 0.5),
				"s": Vector3(0.07, BASE_H, 0.07), "m": wicker_dark})
	# 顶盖：篮底，扣上后是笼顶
	parts.append({"c": Vector3(0, BASE_H, 0), "s": Vector3(TOP_W + 0.10, 0.08, TOP_W + 0.10), "m": wicker})
	parts.append({"c": Vector3(0, BASE_H + 0.06, 0), "s": Vector3(TOP_W * 0.55, 0.06, TOP_W * 0.55), "m": wicker_hi})
	# 口沿加厚一圈：落地时能看清「扣住了」
	parts.append({"c": Vector3(0, 0.045, RIM_W * 0.5), "s": Vector3(RIM_W + 0.10, 0.09, 0.09), "m": wicker_hi})
	parts.append({"c": Vector3(0, 0.045, -RIM_W * 0.5), "s": Vector3(RIM_W + 0.10, 0.09, 0.09), "m": wicker_hi})
	parts.append({"c": Vector3(RIM_W * 0.5, 0.045, 0), "s": Vector3(0.09, 0.09, RIM_W), "m": wicker_hi})
	parts.append({"c": Vector3(-RIM_W * 0.5, 0.045, 0), "s": Vector3(0.09, 0.09, RIM_W), "m": wicker_hi})
	_mesh = Art.build_voxel_mesh(parts)

	# 空笼罩在地面上时的一圈淡光：远处也能看到这里有个可回收的笼子
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	ring_mat.disable_receive_shadows = true
	ring_mat.albedo_color = Color(1.0, 0.80, 0.42, 0.30)
	var tm := TorusMesh.new()
	tm.inner_radius = RIM_W * 0.56
	tm.outer_radius = RIM_W * 0.66
	tm.rings = 20
	tm.ring_segments = 6
	# 光环单独存一份网格：它不跟着篮子翻转，落地后一直躺在地上
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(tm, 0, Transform3D.IDENTITY)
	st.generate_normals()
	st.set_material(ring_mat)
	_mesh_rim = ArrayMesh.new()
	st.commit(_mesh_rim)


func setup(p_world: Node3D, p_main: Node, font: Font) -> void:
	world = p_world
	main = p_main
	ensure_assets()

	_model = Node3D.new()
	add_child(_model)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_model.add_child(mi)

	var ring := MeshInstance3D.new()
	ring.mesh = _mesh_rim
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	ring.visible = false
	add_child(ring)
	ring.name = "LandRing"

	_label = Label3D.new()
	_label.text = ""
	if font != null:
		_label.font = font
	_label.font_size = 46
	_label.pixel_size = 0.0042
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.double_sided = true
	_label.outline_size = 14
	_label.outline_modulate = Color(0.06, 0.04, 0.02, 0.95)
	_label.modulate = Color(1.0, 0.86, 0.52)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector3(0, BASE_H + 0.30, 0)
	_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_label.visible = false
	add_child(_label)


func launch(v: Vector3) -> void:
	vel = v
	flying = true


## 每帧由 main 推动：飞行 → 落地 → 扣鸡 / 空放
func tick(delta: float) -> void:
	_t += delta
	_land_flash = maxf(0.0, _land_flash - delta * 3.0)
	if flying:
		_tick_flight(delta)
		return
	_tick_idle(delta)


func _tick_flight(delta: float) -> void:
	vel.y -= GRAVITY * delta
	# 水平分量分轴过墙：撞墙那一轴停下，另一轴还能滑一点，笼子不会穿进石头里
	var nx: float = position.x + vel.x * delta
	if world != null and world.footprint_blocked(nx, position.z, WALL_R):
		vel.x = 0.0
	else:
		position.x = nx
	var nz: float = position.z + vel.z * delta
	if world != null and world.footprint_blocked(position.x, nz, WALL_R):
		vel.z = 0.0
	else:
		position.z = nz
	position.y += vel.y * delta

	# 飞行时翻个跟头：一看就知道是被「丢」出去的
	if _model != null:
		_model.rotation.x += delta * 6.5
		_model.rotation.z += delta * 4.2

	if position.y <= 0.0:
		position.y = 0.0
		_land()


func _land() -> void:
	flying = false
	vel = Vector3.ZERO
	if _model != null:
		_model.rotation = Vector3.ZERO
	var ring := get_node_or_null("LandRing")
	if ring != null:
		ring.visible = true
	_land_flash = 1.0
	var c = _nearest_chicken(CAPTURE_RADIUS)
	if c != null:
		_capture(c)
	else:
		_tick_idle(0.0)


func _tick_idle(delta: float) -> void:
	# 鸡死了 / 被清掉了：笼子变空，留在原地等回收
	if tenant != null and (not is_instance_valid(tenant) or not tenant.alive):
		tenant = null
		if _label != null:
			_label.visible = false
	if _model != null:
		if tenant != null:
			# 鸡在里面挣扎：笼子轻轻晃
			_model.rotation.z = sin(_t * 8.5) * 0.012
			_model.rotation.x = sin(_t * 6.1) * 0.008
		else:
			_model.rotation.z = lerpf(_model.rotation.z, 0.0, minf(1.0, delta * 8.0))
			_model.rotation.x = lerpf(_model.rotation.x, 0.0, minf(1.0, delta * 8.0))
	var s: float = 1.0 + _land_flash * 0.06
	_model.scale = Vector3(s, 2.0 - s, s)


func _nearest_chicken(radius: float):
	if main == null or not is_instance_valid(main):
		return null
	var best = null
	var best_d := radius * radius
	for c in main.chickens:
		if not is_instance_valid(c) or not c.alive or c.caged:
			continue
		# 隔着墙不算：笼子要真的能扣到它头上
		if world != null and not world.visible_from(global_position + Vector3(0, 0.5, 0),
				c.global_position + Vector3(0, 0.6, 0)):
			continue
		var dx: float = c.global_position.x - global_position.x
		var dz: float = c.global_position.z - global_position.z
		var d2: float = dx * dx + dz * dz
		if d2 < best_d:
			best_d = d2
			best = c
	return best


func _capture(c) -> void:
	tenant = c
	# 篮子跟着鸡的体型缩放：迷你鸡罩得住，吃肥的精英鸡也罩得住
	var s: float = clampf(c.scale.x, 0.55, 2.4) if c.scale.x > 0.01 else 1.0
	scale = Vector3.ONE * s
	global_position = Vector3(c.global_position.x, 0.0, c.global_position.z)
	c.caged = true
	c.eat_target = null
	c.eat_t = 0.0
	c.hide_eat_bar()
	c.peck = 0.0
	if _label != null:
		_label.text = "困住"
		_label.visible = true


## 收回：鸡恢复自由。返回被释放的鸡（没有就 null）
func release():
	var c = tenant
	tenant = null
	if is_instance_valid(c) and c.alive:
		c.caged = false
	if _label != null:
		_label.visible = false
	return c


func is_deployed() -> bool:
	return not flying


func has_tenant() -> bool:
	return tenant != null and is_instance_valid(tenant) and tenant.alive
