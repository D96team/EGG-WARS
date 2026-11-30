extends SceneTree
## 采景：近距离环绕看一只鸡（查「正面看不到 / 像空心」的渲染问题）
## 用法：godot --path . --write-movie "shot_c/c.png" --fixed-fps 30 --quit-after 260 --script res://tools/preview_chicken.gd

var _frames := 0
var _cam: Camera3D
var _world: Node3D
var _chicken: Node3D
var _c := Vector3.ZERO


func _initialize() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.26, 0.44, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.53, 0.58)
	env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, -0.55, 0)
	sun.light_energy = 0.95
	sun.light_color = Color(0.82, 0.86, 1.0)
	root.add_child(sun)

	_cam = Camera3D.new()
	_cam.fov = 60.0
	_cam.near = 0.03
	_cam.far = 500.0
	root.add_child(_cam)

	var scr: GDScript = load("res://scripts/world.gd")
	_world = scr.new()
	root.add_child(_world)
	_world.build(20261126)

	var dummy := Node3D.new()
	root.add_child(dummy)
	dummy.global_position = Vector3(0, 0, 0)

	var cscr: GDScript = load("res://scripts/chicken.gd")
	_chicken = cscr.new()
	root.add_child(_chicken)
	var sp: Vector3 = _world.spawn_point()
	_c = sp + Vector3(1.0, 0, 0)
	_chicken.global_position = _c
	_chicken.setup(_world, dummy)
	# 让鸡正对 -Z（正面朝 -Z），相机从 -Z 方向看它 => 应该看到脸
	_chicken.rotation.y = 0.0
	# 关掉 AI 移动，让它站住
	_chicken.set_physics_process(false)

	process_frame.connect(_on_frame)


func _on_frame() -> void:
	_frames += 1
	var eye := _c + Vector3(0, 0.9, 0)
	match _frames:
		2:
			# 正面（鸡的 +Z 是脸，所以相机站 +Z 侧）
			_cam.global_position = _c + Vector3(0, 1.0, 3.0)
			_cam.look_at(eye, Vector3.UP)
			print("[SHOT] front  cam=%s" % str(_cam.global_position))
		40:
			_cam.global_position = _c + Vector3(3.0, 1.0, 0.0)
			_cam.look_at(eye, Vector3.UP)
			print("[SHOT] side")
		80:
			_cam.global_position = _c + Vector3(0, 1.0, -3.0)
			_cam.look_at(eye, Vector3.UP)
			print("[SHOT] back")
		120:
			_cam.global_position = _c + Vector3(1.6, 2.2, 1.6)
			_cam.look_at(eye, Vector3.UP)
			print("[SHOT] 3quarter")
		160:
			_cam.global_position = _c + Vector3(0.35, 1.02, 0.55)
			_cam.look_at(eye, Vector3.UP)
			print("[SHOT] veryclose")
		200:
			print("[SHOT] done")
			quit()
