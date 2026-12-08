extends Node3D
## 鸡蛋：白色蛋形 + 像素斑点，孵化倒计时到了就蹦出小鸡

const Art := preload("res://scripts/art.gd")
const MINI_SCALE := 0.2        # 和 chicken.gd / main.gd 保持一致

var mini := false              # 迷你蛋：整个蛋缩到 1/5，孵出来的鸡也是迷你体型
var hatch_time := 3.0
var hatch_t := 0.0
var alive := true
var nest_index := 0
var glow := 0.0

static var _mesh: ArrayMesh
static var _mat: StandardMaterial3D
static var _built := false


static func ensure_assets() -> void:
	if _built:
		return
	_built = true
	_mat = StandardMaterial3D.new()
	var tex := Art.pixel_texture("egg",
		Color("#f7f3e8"), [Color("#ffffff"), Color("#ece5d4"), Color("#ddd5c0")], Color("#cfc7b2"))
	_mat.albedo_texture = tex
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	Art.organic(_mat, 0.12)
	# 蛋形：球体在 Y 轴拉长
	var sphere := SphereMesh.new()
	sphere.radius = 0.19
	sphere.height = 0.46
	sphere.radial_segments = 12
	sphere.rings = 8
	_mat.albedo_color = Color.WHITE
	_mesh = ArrayMesh.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.append_from(sphere, 0, Transform3D.IDENTITY)
	st.generate_normals()
	st.set_material(_mat)
	st.commit(_mesh)


func setup(p_hatch: float, p_nest: int, p_mini: bool = false) -> void:
	ensure_assets()
	hatch_time = p_hatch
	hatch_t = p_hatch
	nest_index = p_nest
	mini = p_mini
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.position = Vector3(0, 0.22, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mi)
	var contact := MeshInstance3D.new()
	var disk := CylinderMesh.new()
	disk.top_radius = 0.16
	disk.bottom_radius = 0.16
	disk.height = 0.001
	disk.radial_segments = 12
	contact.mesh = disk
	contact.material_override = Art.contact_shadow()
	contact.position.y = 0.006
	contact.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(contact)
	# 蛋一落地就轻微弹一下（迷你蛋从头到尾都是 1/5 大小）
	var full := Vector3.ONE * (MINI_SCALE if mini else 1.0)
	scale = full * 0.2
	var tw := create_tween()
	tw.tween_property(self, "scale", full, 0.2).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func tick(delta: float) -> void:
	if not alive:
		return
	hatch_t -= delta
	# 快孵化时微微抖动
	if hatch_t < 1.0:
		rotation.z = sin(hatch_t * 38.0) * 0.06 * (1.0 - hatch_t)
	position.y = sin(hatch_t * 3.0) * 0.01


func ready_to_hatch() -> bool:
	return hatch_t <= 0.0
