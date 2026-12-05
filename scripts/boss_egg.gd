extends Node3D
## 蛋的模型与材质仓库（蛋壳网格 / 金 Boss 蛋材质 / 青绿宝宝蛋材质）。
## 现在没有「扔蛋」流程了：Boss 蛋按 E 放在地上，孵化交给 boss_incubator.gd；
## 这里只剩 ensure_assets() 与 _mesh / _mat / _mat_pet，给掉落物和站点展示复用。

signal hatched(pos: Vector3)

const Art := preload("res://scripts/art.gd")
const GRAVITY := 20.0
const FUSE := 1.05          # 落地到破壳的时间（秒）
const RADIUS := 0.34

var vel := Vector3.ZERO
var world: Node3D
var landed := false
var fuse := FUSE
var hatched_done := false      # queue_free 要到帧末才生效，不加这个标记同一颗蛋会反复「破壳」
var pet := false               # true = 宠物鲨鱼蛋（青绿），false = 敌对 Boss 蛋（金）
var _spin := 0.0
var _light: OmniLight3D
var _shell: MeshInstance3D
var _mat_use: StandardMaterial3D

static var _built := false
static var _mesh: ArrayMesh
static var _mat: StandardMaterial3D       # 敌对 Boss 蛋：金
static var _mat_pet: StandardMaterial3D   # 宠物鲨鱼蛋：青绿


static func ensure_assets() -> void:
	if _built:
		return
	_built = true
	_mat = StandardMaterial3D.new()
	var tex := Art.pixel_texture("boss_egg",
		Color("#e8bf58"), [Color("#f0cf74"), Color("#d2a33e"), Color("#c08f2e"), Color("#f7dd93")],
		Color("#8f6a1c"))
	_mat.albedo_texture = tex
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat.roughness = 0.55
	_mat.emission_enabled = true
	_mat.emission = Color(0.55, 0.34, 0.06)
	_mat.emission_energy_multiplier = 0.8

	# 宠物蛋：同一套像素噪声，换成青绿，自发光偏冷 —— 和敌人掉的蛋绝不会认错
	_mat_pet = StandardMaterial3D.new()
	var tex2 := Art.pixel_texture("pet_egg",
		Color("#3fbfae"), [Color("#4fd3c0"), Color("#33a496"), Color("#63e2cf"), Color("#2b8e83")],
		Color("#1c5f58"))
	_mat_pet.albedo_texture = tex2
	_mat_pet.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	_mat_pet.roughness = 0.5
	_mat_pet.emission_enabled = true
	_mat_pet.emission = Color(0.08, 0.42, 0.36)
	_mat_pet.emission_energy_multiplier = 0.9

	var sphere := SphereMesh.new()
	sphere.radius = RADIUS
	sphere.height = RADIUS * 2.5
	sphere.radial_segments = 14
	sphere.rings = 9
	_mesh = ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(sphere, 0, Transform3D.IDENTITY)
	st.generate_normals()
	st.set_material(_mat)
	st.commit(_mesh)


func setup(p_world: Node3D, p_vel: Vector3, p_pet: bool = false) -> void:
	ensure_assets()
	world = p_world
	vel = p_vel
	pet = p_pet
	_mat_use = _mat_pet if pet else _mat
	_shell = MeshInstance3D.new()
	_shell.mesh = _mesh
	_shell.material_override = _mat_use
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_shell)

	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.1, 0)
	_light.light_color = Color(0.42, 1.0, 0.88) if pet else Color(1.0, 0.78, 0.30)
	_light.light_energy = 1.1
	_light.omni_range = 4.5
	_light.shadow_enabled = false
	add_child(_light)


func tick(delta: float) -> void:
	_spin += delta * 7.0
	_shell.rotation = Vector3(_spin * 0.6, _spin, _spin * 0.35)

	if not landed:
		vel.y -= GRAVITY * delta
		var np := position + vel * delta
		if np.y <= RADIUS:
			np.y = RADIUS
			_land()
		elif world != null and world.point_solid(Vector3(np.x, 0.0, np.z)):
			_land()                      # 砸墙也算落地，别穿进去
		else:
			position = np
		return

	fuse -= delta
	# 越接近破壳抖得越厉害
	var k: float = 1.0 - clampf(fuse / FUSE, 0.0, 1.0)
	position.x += sin(fuse * 46.0) * 0.006 * k
	position.z += cos(fuse * 41.0) * 0.006 * k
	_shell.scale = Vector3.ONE * (1.0 + k * 0.12)
	if _light != null:
		_light.light_energy = 1.1 + k * 2.4

	if fuse <= 0.0 and not hatched_done:
		_hatch()


func _land() -> void:
	if landed:
		return
	landed = true
	vel = Vector3.ZERO
	var tw := create_tween()
	tw.tween_property(_shell, "scale", Vector3(1.18, 0.78, 1.18), 0.09)
	tw.tween_property(_shell, "scale", Vector3.ONE, 0.20).set_trans(Tween.TRANS_BACK)


func _hatch() -> void:
	if hatched_done:
		return
	hatched_done = true
	var p := position
	# 壳炸开：六片碎片朝外飞（宠物蛋是青绿碎片，跟壳一个颜色）。
	# 碎片不能挂在自己身上 —— 这颗蛋下面马上 queue_free，子节点会跟着一帧消失，
	# 玩家只会看到蛋「凭空没了」。所以临时挂到世界（或当前场景）根下，飞完自己清掉。
	var parent: Node = world if (world != null and is_instance_valid(world)) else get_tree().current_scene
	if parent == null:
		parent = self
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = global_position
	for i in 6:
		var shard := MeshInstance3D.new()
		shard.mesh = Art.box_mesh(Vector3(0.16, 0.16, 0.05), _mat_use)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(shard)
		var a: float = TAU * float(i) / 6.0
		var out := Vector3(cos(a) * 1.6, 2.0 + randf() * 1.4, sin(a) * 1.6)
		var tw := holder.create_tween()
		tw.set_parallel(true)
		tw.tween_property(shard, "position", shard.position + out, 0.55)
		tw.tween_property(shard, "rotation", Vector3(randf() * 8.0, randf() * 8.0, 0), 0.55)
		tw.tween_property(shard, "scale", Vector3.ZERO, 0.55).set_delay(0.18)
	var life := holder.create_tween()
	life.tween_interval(0.9)
	life.tween_callback(holder.queue_free)
	hatched.emit(Vector3(p.x, 0.0, p.z))
	queue_free()
