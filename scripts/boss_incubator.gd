extends Node3D
## 摆在地上的 Boss 蛋：3 分钟自然孵化，用枪打它按伤害缩短时间。
##
## 加速基准写成「步枪一发 42 伤 = 5 秒」，其余枪械按伤害比例折算：
##   手枪 25 伤 → 25 / 42 × 5 ≈ 2.98 秒
## 只负责计时 / 蛋壳表现 / 头顶倒计时；到点把位置报给 main，由 main 生成 Boss。

signal hatched(pos: Vector3)

const Art := preload("res://scripts/art.gd")
const BossEgg := preload("res://scripts/boss_egg.gd")

const HATCH_TIME := 180.0                 # 自然孵化：3 分钟
const RIFLE_DMG := 42.0                   # 必须与 weapon_view.DEFS["rifle"]["dmg"] 一致
const RIFLE_ACCEL := 5.0                  # 步枪一发加速 5 秒
const ACCEL_PER_DMG := RIFLE_ACCEL / RIFLE_DMG
const HIT_RADIUS := 0.52                  # 射线判定球（比壳大一点，好打中）
const CENTER_DY := 0.42

var world: Node3D
var left := HATCH_TIME
var done := false

var _shell: MeshInstance3D
var _mat: StandardMaterial3D
var _light: OmniLight3D
var _label: Label3D
var _warned := false
var _t := 0.0
var _flash := 0.0          # 被打中时壳亮一下
var _shake := 0.0          # 被打中时晃一下


func setup(p_world: Node3D, font: Font) -> void:
	world = p_world
	BossEgg.ensure_assets()
	# 每颗蛋复制一份材质：被打亮只影响这一颗，不会连累背包图标和其它蛋
	_mat = BossEgg._mat.duplicate()
	_mat.emission_energy_multiplier = 0.55

	_shell = MeshInstance3D.new()
	_shell.mesh = BossEgg._mesh
	_shell.material_override = _mat
	_shell.scale = Vector3(1.18, 1.30, 1.18)
	_shell.position = Vector3(0, 0.40, 0)
	_shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_shell)

	_light = OmniLight3D.new()
	_light.position = Vector3(0, 0.45, 0)
	_light.light_color = Color(1.0, 0.72, 0.28)
	_light.light_energy = 1.4
	_light.omni_range = 5.5
	_light.shadow_enabled = false
	add_child(_light)

	_label = Label3D.new()
	_label.text = "孵化 3:00"
	if font != null:
		_label.font = font
	_label.font_size = 48
	_label.pixel_size = 0.0042
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.double_sided = true
	_label.outline_size = 6
	_label.outline_modulate = Color(0.06, 0.04, 0.02, 0.95)
	_label.modulate = Color(1.0, 0.88, 0.55)
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.position = Vector3(0, 1.38, 0)
	_label.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_label)


func tick(delta: float) -> void:
	if done:
		return
	var main := get_tree().current_scene
	var motion: int = int(main.get("_motion_mode")) if main != null and "_motion_mode" in main else 0
	_t += delta if motion == 0 else 0.0
	if left < 3.0 and not _warned:
		_warned = true
		if main != null and main.has_method("_show_tip") and main._captions_enabled:
			main._show_tip("孵化预警 · 鲨鱼鸡即将破壳", Color("#ff6b4a"), 2.5, 3)
	left = maxf(0.0, left - delta)
	_flash = maxf(0.0, _flash - delta * 4.0)
	_shake = maxf(0.0, _shake - delta * 3.2)

	# 越接近破壳抖得越快、越亮：远处也能一眼看出这颗蛋快炸了
	var k: float = 1.0 - clampf(left / HATCH_TIME, 0.0, 1.0)
	var breathe: float = 1.0 + sin(_t * PI) * (0.010 + k * 0.022)
	_shell.scale = Vector3(1.18, 1.30, 1.18) * breathe * (1.0 + _shake * 0.06)
	_shell.position.x = sin(_t * 46.0) * 0.014 * _shake
	_shell.position.z = cos(_t * 39.0) * 0.014 * _shake
	_shell.rotation.z = sin(_t * 33.0) * 0.05 * _shake
	_mat.emission_energy_multiplier = 0.55 + k * 0.45 + _flash * 1.8
	_light.light_energy = 1.0 + k * 1.2 + _flash * 1.6

	if _label != null:
		var sec: int = int(ceil(left))
		_label.text = "孵化 %d:%02d" % [sec / 60, sec % 60]
		_label.modulate = Color(1.0, 0.88, 0.55).lerp(Color(1.0, 0.42, 0.26), k)

	if left <= 0.0:
		_hatch()


## 被枪打中：按伤害折算秒数，返回实际扣掉的秒数（main 用它做提示）
func damage(dmg: float) -> float:
	if done or dmg <= 0.0:
		return 0.0
	var cut: float = minf(dmg * ACCEL_PER_DMG, left)
	left -= cut
	_flash = 1.0
	_shake = 1.0
	if left <= 0.01:
		_hatch()
	return cut


func seconds_text() -> String:
	var sec: int = int(ceil(left))
	return "%d:%02d" % [sec / 60, sec % 60]


func _hatch() -> void:
	if done:
		return
	done = true
	var at := global_position
	var parent: Node = world if (world != null and is_instance_valid(world)) else get_tree().current_scene
	if parent == null:
		parent = self
	# 壳炸开：碎片挂到世界根下再飞，蛋本体这一帧就 free，免得碎片跟着一帧消失
	var holder := Node3D.new()
	parent.add_child(holder)
	holder.global_position = at
	for i in 8:
		var shard := MeshInstance3D.new()
		shard.mesh = Art.box_mesh(Vector3(0.18, 0.18, 0.06), _mat)
		shard.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(shard)
		var a: float = TAU * float(i) / 8.0
		var out := Vector3(cos(a) * 1.9, 2.2 + randf() * 1.5, sin(a) * 1.9)
		var tw := holder.create_tween()
		tw.set_parallel(true)
		tw.tween_property(shard, "position", shard.position + out, 0.6)
		tw.tween_property(shard, "rotation", Vector3(randf() * 9.0, randf() * 9.0, 0), 0.6)
		tw.tween_property(shard, "scale", Vector3.ZERO, 0.6).set_delay(0.2)
	var life := holder.create_tween()
	life.tween_interval(1.0)
	life.tween_callback(holder.queue_free)
	hatched.emit(Vector3(at.x, 0.0, at.z))
	queue_free()
