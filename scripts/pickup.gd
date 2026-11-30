extends Node3D
## 地面掉落物：Boss 死后掉的金币袋 / 宠物鲨鱼蛋。
## 只负责「躺在那里发光 + 上下浮」，捡起来是 main 的事（走到 2 米内自动收）。

const Art := preload("res://scripts/art.gd")
const BossEgg := preload("res://scripts/boss_egg.gd")

const COINS := "coins"
const BOSS_EGG := "boss_egg"
const PET_EGG := "pet_egg"

var kind := COINS
var amount := 200
var picked := false

var _spin := 0.0
var _t := 0.0
var _holder: Node3D
var _light: OmniLight3D
var _base_y := 0.0

static var _built := false
static var _coin_mesh: ArrayMesh
static var _egg_mesh: Mesh


static func ensure_assets() -> void:
	if _built:
		return
	_built = true
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(1.0, 0.80, 0.30)
	gold.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold.emission_enabled = true
	gold.emission = Color(0.85, 0.58, 0.12)
	gold.emission_energy_multiplier = 0.9
	var gold_dark := StandardMaterial3D.new()
	gold_dark.albedo_color = Color(0.86, 0.62, 0.18)
	gold_dark.roughness = 0.45
	# 一小摞金币：三枚错位叠起来，从任何角度看都是「钱」
	_coin_mesh = Art.build_voxel_mesh([
		{"c": Vector3(0.00, 0.05, 0.00), "s": Vector3(0.34, 0.05, 0.34), "m": gold_dark},
		{"c": Vector3(0.03, 0.10, -0.02), "s": Vector3(0.32, 0.05, 0.32), "m": gold},
		{"c": Vector3(-0.02, 0.15, 0.03), "s": Vector3(0.30, 0.05, 0.30), "m": gold_dark},
		{"c": Vector3(0.01, 0.20, 0.00), "s": Vector3(0.28, 0.05, 0.28), "m": gold},
	])
	BossEgg.ensure_assets()
	_egg_mesh = BossEgg._mesh


func setup(p_kind: String, p_amount: int = 200) -> void:
	ensure_assets()
	kind = p_kind
	amount = p_amount

	_holder = Node3D.new()
	add_child(_holder)

	var mi := MeshInstance3D.new()
	mi.mesh = _coin_mesh if kind == COINS else _egg_mesh
	if kind != COINS:
		mi.position.y = 0.34          # 蛋是个球体，抬到离地 34cm
		if kind == PET_EGG:
			mi.material_override = BossEgg._mat_pet     # 青绿蛋壳：走到跟前就知道是宠物蛋
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holder.add_child(mi)

	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.4, 0)
	if kind == COINS:
		_light.light_color = Color(1.0, 0.74, 0.26)
	elif kind == PET_EGG:
		_light.light_color = Color(0.40, 1.0, 0.88)
	else:
		_light.light_color = Color(1.0, 0.62, 0.24)
	_light.light_energy = 1.5 if kind == COINS else 1.9
	_light.omni_range = 4.2 if kind == COINS else 5.0
	_light.shadow_enabled = false
	add_child(_light)

	# 落地弹一下：先冒出来再落回地面
	_holder.scale = Vector3(0.2, 0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(_holder, "scale", Vector3.ONE, 0.36).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_base_y = position.y


func tick(delta: float) -> void:
	if picked:
		return
	_t += delta
	_spin += delta * 1.6
	if _holder != null:
		_holder.rotation.y = _spin
		_holder.position.y = 0.10 + absf(sin(_t * 2.2)) * 0.09
	if _light != null:
		_light.light_energy = (1.5 if kind == COINS else 1.9) * (0.85 + 0.15 * sin(_t * 4.0))


## 被捡走：快速上浮 + 缩小，然后自己 free
func collect() -> void:
	if picked:
		return
	picked = true
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_holder, "position:y", 1.2, 0.28).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_holder, "scale", Vector3.ONE * 0.15, 0.28)
	if _light != null:
		tw.tween_property(_light, "light_energy", 0.0, 0.28)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(self):
			queue_free())
