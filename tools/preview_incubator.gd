extends SceneTree
## 采景：地上正在孵的 Boss 蛋（倒计时标签 + 蛋壳）
## 用法：godot --path . --write-movie "shot_egg/s.png" --fixed-fps 30 --quit-after 60 --script res://tools/preview_incubator.gd

var _frames := 0
var _cam: Camera3D
var _world: Node3D
var _egg: Node3D


func _initialize() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.20, 0.34, 0.52)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.52, 0.58)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.80, -0.60, 0)
	sun.light_energy = 1.0
	sun.light_color = Color(0.86, 0.88, 1.0)
	root.add_child(sun)

	_cam = Camera3D.new()
	_cam.fov = 70.0
	_cam.near = 0.05
	_cam.far = 2000.0
	root.add_child(_cam)

	var scr: GDScript = load("res://scripts/world.gd")
	_world = scr.new()
	root.add_child(_world)
	_world.build(20261126)

	var font: Font = _world._shop_font()
	_egg = load("res://scripts/boss_incubator.gd").new()
	root.add_child(_egg)
	_egg.setup(_world, font)
	var at: Vector3 = _world.spawn_point()
	_egg.global_position = Vector3(at.x, 0.0, at.z)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	_frames += 1
	if _egg != null and is_instance_valid(_egg) and not _egg.done:
		_egg.tick(1.0 / 30.0)
	var at: Vector3 = _egg.global_position
	match _frames:
		2:
			_cam.global_position = at + Vector3(0.0, 1.55, 3.6)
			_cam.look_at(at + Vector3(0.0, 0.95, 0.0), Vector3.UP)
			print("[SHOT] 刚放下的 Boss 蛋 · %s" % str(at))
		20:
			# 打掉 150 秒：只剩 30 秒，壳开始急抖、标签变橙
			_egg.damage(150.0 * 42.0 / 5.0)
			_cam.global_position = at + Vector3(0.0, 1.55, 2.4)
			_cam.look_at(at + Vector3(0.0, 1.05, 0.0), Vector3.UP)
			print("[SHOT] 快破壳（剩 %s）" % _egg.seconds_text())
		40:
			_cam.global_position = at + Vector3(2.2, 2.6, 2.6)
			_cam.look_at(at + Vector3(0.0, 0.5, 0.0), Vector3.UP)
			print("[SHOT] Boss 蛋侧上方（剩 %s）" % _egg.seconds_text())
