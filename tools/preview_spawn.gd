extends SceneTree
## 采景：复活点（确认脚下的紫色光圈已经删掉）
## 用法：godot --path . --write-movie "shot_s/s.png" --fixed-fps 30 --quit-after 200 --script res://tools/preview_spawn.gd

var _frames := 0
var _cam: Camera3D
var _world: Node3D


func _initialize() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.26, 0.44, 0.66)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.50, 0.53, 0.58)
	env.ambient_light_energy = 0.95
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.92
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.84, 0.86)
	env.fog_density = 0.0024
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.85, -0.55, 0)
	sun.light_energy = 0.95
	sun.light_color = Color(0.82, 0.86, 1.0)
	root.add_child(sun)

	_cam = Camera3D.new()
	_cam.fov = 76.0
	_cam.near = 0.05
	_cam.far = 2000.0
	root.add_child(_cam)

	var scr: GDScript = load("res://scripts/world.gd")
	_world = scr.new()
	root.add_child(_world)
	_world.build(20261126)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	_frames += 1
	var sp: Vector3 = _world.spawn_point()
	match _frames:
		2:
			# 站在复活点上往下看脚边：这里原来有三层紫色光环 + 一道光柱
			_cam.global_position = sp + Vector3(0.0, 1.75, 0.0)
			_cam.look_at(sp + Vector3(0.0, 0.0, -4.0), Vector3.UP)
			print("[SHOT] 复活点平视 %s" % str(sp))
		30:
			# 稍微低头看脚下
			_cam.global_position = sp + Vector3(0.0, 1.75, 0.0)
			_cam.look_at(sp + Vector3(0.0, -1.2, -3.0), Vector3.UP)
		60:
			# 俯视整间复活房间
			_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			_cam.size = 42.0
			_cam.global_position = sp + Vector3(0.0, 40.0, 0.01)
			_cam.look_at(sp, Vector3.UP)
		100:
			print("[SHOT] 完成")
			quit()
