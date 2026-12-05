extends SceneTree
## 采景：基因提取站 / 装备兑换站
## 用法：godot --path . --write-movie "shot_station/s.png" --fixed-fps 30 --quit-after 90 --script res://tools/preview_stations.gd

var _frames := 0
var _cam: Camera3D
var _world: Node3D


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
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	_frames += 1
	match _frames:
		2:
			var g: Vector3 = _world.gene_station.global_position
			_cam.global_position = g + Vector3(8.4, 3.6, -4.6)
			_cam.look_at(g + Vector3(0.0, 1.25, 0.0), Vector3.UP)
			print("[SHOT] 基因站全景 · %s" % str(g))
		10:
			var a: Vector3 = _world.gene_station.global_position
			var b: Vector3 = _world.gear_station.global_position
			var mid: Vector3 = (a + b) * 0.5
			_cam.global_position = mid + Vector3(12.0, 4.0, 6.4)
			_cam.look_at(mid + Vector3(0.0, 1.5, 0.0), Vector3.UP)
			print("[SHOT] 两站与骷髅摊 · 基因 %s · 装备 %s" % [str(a), str(b)])
		30:
			var g2: Vector3 = _world.gene_station.global_position
			_cam.global_position = _world.gene_pos + Vector3(0.2, 1.55, 1.9)
			_cam.look_at(g2 + Vector3(0.0, 1.35, 0.0), Vector3.UP)
			print("[SHOT] 基因站玩家视角 · 站位 %s" % str(_world.gene_pos))
		50:
			var b2: Vector3 = _world.gear_station.global_position
			_cam.global_position = _world.gear_pos + Vector3(0.2, 1.55, 1.9)
			_cam.look_at(b2 + Vector3(0.0, 1.75, 0.0), Vector3.UP)
			print("[SHOT] 装备站玩家视角 · 站位 %s" % str(_world.gear_pos))
		70:
			var g3: Vector3 = _world.gene_station.global_position
			_cam.global_position = g3 + Vector3(2.9, 1.9, 2.6)
			_cam.look_at(g3 + Vector3(0.0, 1.0, 0.4), Vector3.UP)
			print("[SHOT] 基因站侧面 · 交互点 %d 个" % _world.station_items.size())
