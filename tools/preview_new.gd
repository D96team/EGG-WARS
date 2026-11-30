extends SceneTree
## 采景：复活点（紫光圈 / 星空顶）、石门关/开、四窝房间。
## 用法：godot --path . --write-movie "shot_new/s.png" --fixed-fps 30 --script res://tools/preview_new.gd

var _frames := 0
var _cam: Camera3D
var _world: Node3D
var _door: Dictionary = {}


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
			_cam.global_position = sp + Vector3(0.0, 1.65, 1.0)
			_cam.look_at(sp + Vector3(0.0, 1.3, -12.0), Vector3.UP)
		55:
			# 抬头：星空顶 + 四角紫光
			_cam.global_position = sp + Vector3(0.0, 1.65, 4.0)
			_cam.look_at(sp + Vector3(0.0, 9.4, -2.0), Vector3.UP)
		110:
			# 石门（关）：站在房间内侧 8 米处看
			var d: Dictionary = _world.nearest_door(sp, 9999.0)
			_door = d
			var c: Vector3 = d["center"]
			_cam.global_position = Vector3(c.x, 1.7, c.z - 9.0)
			_cam.look_at(Vector3(c.x, 2.9, c.z), Vector3.UP)
		165:
			_world.open_door(_door)
		225:
			# 石门（开）：同一机位再看
			var c2: Vector3 = _door["center"]
			_cam.global_position = Vector3(c2.x, 1.7, c2.z - 9.0)
			_cam.look_at(Vector3(c2.x, 2.9, c2.z), Vector3.UP)
		280:
			# 四窝房间：北 · 静默中庭
			var a: Vector3 = _world.cell_center(23, 11)
			_cam.global_position = Vector3(a.x, 2.6, a.z)
			var t: Vector3 = _world.cell_center(25, 14)
			_cam.look_at(Vector3(t.x, 0.6, t.z), Vector3.UP)
		330:
			quit()
