extends SceneTree
## 采景：第一人称「鲨鱼榴弹」模型（没有 GLB，纯方块拼）
## 用法：godot --path . --write-movie "shot_gun/s.png" --fixed-fps 30 --quit-after 12 --script res://tools/preview_shark_gun.gd

var _frames := 0
var _wv: Node3D


func _initialize() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.18, 0.22, 0.28)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.60, 0.64, 0.70)
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	root.add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.55, -0.75, 0)
	sun.light_energy = 1.3
	root.add_child(sun)

	var cam := Camera3D.new()
	cam.fov = 76.0
	cam.near = 0.05
	cam.far = 50.0
	cam.position = Vector3(0, 1.65, 0)
	root.add_child(cam)

	var wv = load("res://scripts/weapon_view.gd").new()
	cam.add_child(wv)
	_wv = wv
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	_frames += 1
	if _frames == 2:
		_wv.show_weapon("shark_gun")
		print("[SHOT] 鲨鱼榴弹第一人称模型")
	elif _frames == 8:
		_wv.show_weapon("rifle")
		print("[SHOT] 步枪对照")
