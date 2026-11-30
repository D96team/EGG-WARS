extends SceneTree
## 采景：拐角暗巷（巷口 / 巷内 / 巷底鸡窝）+ 房间俯视
## 用法：godot --path . --write-movie "shot_a/s.png" --fixed-fps 30 --quit-after 300 --script res://tools/preview_alley.gd

var _frames := 0
var _cam: Camera3D
var _world: Node3D
var _cell: Vector2i
var _s := Vector3.ZERO
var _t := Vector3.ZERO
var _cc := Vector3.ZERO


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

	# 诊断模式：把灯光临时提亮，便于看清几何
	if OS.get_cmdline_user_args().has("--bright"):
		for n in _world.get_children():
			if n is OmniLight3D:
				n.light_energy *= 4.0
				n.omni_range *= 2.0

	# 取第一条暗巷（中央广场东侧的）当主角
	for key in _world.alley_cells:
		_cell = key
		break
	_build_nest_meshes()
	var a: Dictionary = _world.alley_cells[_cell]
	var sa: Vector2i = a["s"]
	var ta: Vector2i = a["t"]
	_s = Vector3(float(sa.x), 0.0, float(sa.y))
	_t = Vector3(float(ta.x), 0.0, float(ta.y))
	_cc = _world.cell_center(_cell.x, _cell.y)
	print("[SHOT] 暗巷格 %s s=%s t=%s 中心 %s 共 %d 条" % [
		str(_cell), str(sa), str(ta), str(_cc), _world.alley_cells.size()])

	process_frame.connect(_on_frame)


func _build_nest_meshes() -> void:
	# 与 main.gd 里的鸡窝完全一致，方便确认窝确实落在巷底
	var Art: GDScript = load("res://scripts/art.gd")
	var straw := StandardMaterial3D.new()
	straw.albedo_texture = Art.pixel_texture("straw",
		Color("#b8873a"), [Color("#a06f28"), Color("#d4a656"), Color("#8f6520")], Color("#6d4a17"))
	straw.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	straw.roughness = 1.0
	var dish := CylinderMesh.new()
	dish.top_radius = 0.95
	dish.bottom_radius = 0.75
	dish.height = 0.22
	dish.radial_segments = 14
	dish.material = straw
	var rim := TorusMesh.new()
	rim.inner_radius = 0.88
	rim.outer_radius = 1.05
	rim.rings = 14
	rim.ring_segments = 8
	rim.material = straw
	for p: Vector3 in _world.nests:
		var n := Node3D.new()
		_world.add_child(n)
		n.position = p
		var mi := MeshInstance3D.new()
		mi.mesh = dish
		mi.position.y = 0.11
		n.add_child(mi)
		var ri := MeshInstance3D.new()
		ri.mesh = rim
		ri.position.y = 0.20
		n.add_child(ri)


func _on_frame() -> void:
	_frames += 1
	var half: float = _world.CELL * 0.5
	var w: float = _world.ALLEY_W
	var mouth: Vector3 = _cc + _s * half + _t * (half - w * 0.5)
	var nest: Vector3 = _cc - _s * (half - w * 0.5) - _t * (half - w * 0.5)
	match _frames:
		2:
			# 巷口外 5 米：看这道缝在墙上是什么样
			_cam.global_position = mouth + _s * 5.0 + Vector3(0, 1.7, 0)
			_cam.look_at(Vector3(mouth.x, 1.5, mouth.z), Vector3.UP)
		40:
			# 刚进巷口，沿直段往里看
			_cam.global_position = mouth - _s * 1.0 + Vector3(0, 1.65, 0)
			_cam.look_at(Vector3((mouth - _s * 9.0).x, 1.4, (mouth - _s * 9.0).z), Vector3.UP)
		90:
			# 直段尽头转向巷底：鸡窝在这里
			_cam.global_position = _cc - _s * 2.0 + _t * (half - w * 0.5) + Vector3(0, 1.6, 0)
			_cam.look_at(Vector3(nest.x, 0.4, nest.z), Vector3.UP)
		140:
			# 俯视这条暗巷本身（去掉天花板）：应该看到墙里挖出来的 L 形缺口
			for n in _world.get_children():
				if n.name == "Ceiling":
					n.visible = false
			_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			_cam.size = 13.0
			_cam.global_position = _cc + Vector3(0, 40, 0.01)
			_cam.look_at(_cc, Vector3.UP)
		200:
			# 俯视整间房（去掉天花板）：看三条巷口在墙上的分布
			_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			_cam.size = 62.0
			var r: Rect2i = _world.PLAZA
			var c: Vector3 = _world.cell_center(r.position.x + r.size.x / 2, r.position.y + r.size.y / 2)
			_cam.global_position = c + Vector3(0, 60, 0.01)
			_cam.look_at(c, Vector3.UP)
		260:
			print("[SHOT] 完成")
			quit()
