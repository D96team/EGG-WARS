extends Node3D
## 地面掉落物：Boss 死后掉的金币袋 / 鲨鱼鸡宝宝蛋。
## 只负责「躺在那里发光 + 上下浮」，捡起来是 main 的事（走到 2 米内自动收）。

const Art := preload("res://scripts/art.gd")
const BossEgg := preload("res://scripts/boss_egg.gd")
const ChickenCage := preload("res://scripts/chicken_cage.gd")

const COINS := "coins"
const BOSS_EGG := "boss_egg"
const PET_EGG := "pet_egg"
const EGG := "egg"
const FRIED := "fried"

## 非蛋类掉落物（枪 / 鸡笼，玩家按 Q 丢出来的）用一个小方块占位，按种类上色
const KIND_TINT := {
	"pistol": Color(0.62, 0.68, 0.78),
	"knife": Color(0.80, 0.84, 0.92),
	"rifle": Color(0.44, 0.62, 0.86),
	"shark_gun": Color(0.42, 0.74, 0.84),
	"cage": Color(0.78, 0.58, 0.30),
}

var kind := COINS
var amount := 200
var picked := false
## 玩家自己丢出来的东西：这段时间内不自动捡回，免得刚丢又贴回手上
var pick_delay := 0.0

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


## 蛋类掉落物的壳色：Boss 蛋 / 宝宝蛋直接用 BossEgg 的材质（橙 / 青绿），
## 鸡蛋和煎蛋另外配一份（奶白 / 蛋黄），不然丢在地上的煎蛋看不出是什么
static var _egg_mats := {}


## 枪类掉落物的小体素剪影（躺在地上，枪口朝 -Z），比一个方块好认
static var _gun_meshes := {}


static func _flat_mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.5
	m.roughness = 0.38
	m.emission_enabled = true
	m.emission = c * 0.30
	m.emission_energy_multiplier = 0.6
	return m


static func _gun_mesh(p_kind: String) -> ArrayMesh:
	if _gun_meshes.has(p_kind):
		return _gun_meshes[p_kind]
	var m := _flat_mat(KIND_TINT.get(p_kind, Color(0.72, 0.76, 0.84)))
	var parts: Array = []
	match p_kind:
		"pistol":
			parts = [
				{"c": Vector3(0, 0.07, -0.06), "s": Vector3(0.11, 0.09, 0.34), "m": m},
				{"c": Vector3(0, 0.10, 0.12), "s": Vector3(0.09, 0.17, 0.11), "m": m},
			]
		"rifle":
			parts = [
				{"c": Vector3(0, 0.07, -0.12), "s": Vector3(0.11, 0.09, 0.80), "m": m},
				{"c": Vector3(0, 0.10, 0.38), "s": Vector3(0.10, 0.17, 0.14), "m": m},
				{"c": Vector3(0, 0.10, 0.02), "s": Vector3(0.09, 0.12, 0.26), "m": m},
			]
		"shark_gun":
			parts = [
				{"c": Vector3(0, 0.09, -0.02), "s": Vector3(0.17, 0.14, 0.42), "m": m},
				{"c": Vector3(0, 0.09, 0.28), "s": Vector3(0.11, 0.12, 0.18), "m": m},
				{"c": Vector3(0, 0.20, -0.02), "s": Vector3(0.13, 0.08, 0.30), "m": m},
			]
		"knife":
			parts = [
				{"c": Vector3(0, 0.055, -0.11), "s": Vector3(0.018, 0.050, 0.32), "m": m},
				{"c": Vector3(0, 0.060, 0.064), "s": Vector3(0.166, 0.070, 0.030), "m": m},
				{"c": Vector3(0, 0.060, 0.164), "s": Vector3(0.060, 0.062, 0.170), "m": m},
			]
		_:
			parts = [{"c": Vector3(0, 0.08, 0), "s": Vector3(0.40, 0.16, 0.30), "m": m}]
	var mesh: ArrayMesh = Art.build_voxel_mesh(parts)
	_gun_meshes[p_kind] = mesh
	return mesh


static func _egg_mat(p_kind: String) -> Material:
	if p_kind == BOSS_EGG:
		return BossEgg._mat
	if p_kind == PET_EGG:
		return BossEgg._mat_pet
	if _egg_mats.has(p_kind):
		return _egg_mats[p_kind]
	var m := StandardMaterial3D.new()
	if p_kind == FRIED:
		m.albedo_color = Color(1.0, 0.90, 0.52)
		m.emission = Color(1.0, 0.72, 0.22)
	else:
		m.albedo_color = Color(0.97, 0.95, 0.88)
		m.emission = Color(0.85, 0.80, 0.62)
	m.emission_enabled = true
	m.emission_energy_multiplier = 0.45
	m.roughness = 0.55
	_egg_mats[p_kind] = m
	return m


func setup(p_kind: String, p_amount: int = 200) -> void:
	ensure_assets()
	kind = p_kind
	amount = p_amount

	_holder = Node3D.new()
	add_child(_holder)

	var is_egg: bool = kind in [BOSS_EGG, PET_EGG, EGG, FRIED]
	var mi := MeshInstance3D.new()
	if kind == COINS:
		mi.mesh = _coin_mesh
	elif is_egg:
		mi.mesh = _egg_mesh
		# 鸡蛋 / 煎蛋是普通鸡蛋大小，Boss 蛋 / 宝宝蛋才是那个大壳
		var es: float = 0.42 if kind in [EGG, FRIED] else 0.85
		mi.scale = Vector3.ONE * es
		mi.position.y = 0.425 * es       # 蛋底正好贴地
		mi.material_override = _egg_mat(kind)
	else:
		# 枪：摆一个扁平的小体素剪影（比一个方块能看出是什么）；鸡笼：直接复用世界里的篮子
		if kind == "cage":
			ChickenCage.ensure_assets()
			mi.mesh = ChickenCage._mesh
			mi.scale = Vector3.ONE * 0.78      # 收小一点：地上的「一件东西」，不是已经摆开的笼子
		elif KIND_TINT.has(kind):
			mi.mesh = _gun_mesh(kind)
		else:
			var bm := BoxMesh.new()
			bm.size = Vector3(0.44, 0.34, 0.44)
			mi.mesh = bm
			mi.material_override = _flat_mat(KIND_TINT.get(kind, Color(0.82, 0.78, 0.62)))
			mi.position.y = 0.18
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holder.add_child(mi)

	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.4, 0)
	if kind == COINS:
		_light.light_color = Color(1.0, 0.74, 0.26)
	elif kind == PET_EGG:
		_light.light_color = Color(0.40, 1.0, 0.88)
	elif kind == FRIED:
		_light.light_color = Color(1.0, 0.86, 0.40)
	elif kind == EGG:
		_light.light_color = Color(0.95, 0.92, 0.78)
	elif KIND_TINT.has(kind):
		_light.light_color = KIND_TINT[kind]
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
	if pick_delay > 0.0:
		pick_delay = maxf(0.0, pick_delay - delta)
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
