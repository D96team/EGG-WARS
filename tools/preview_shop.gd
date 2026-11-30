extends SceneTree
## 采景：骷髅商店货架 / 烤炉 / 鲨鱼鸡 / 宠物鲨鱼鸡
## 用法：godot --path . --write-movie "shot_shop/s.png" --fixed-fps 30 --quit-after 200 --script res://tools/preview_shop.gd

var _frames := 0
var _cam: Camera3D
var _world: Node3D
var _host: Node3D
var _shark: Node3D
var _pet: Node3D


func _initialize() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.20, 0.34, 0.52)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.48, 0.52, 0.58)
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96
	env.fog_enabled = true
	env.fog_light_color = Color(0.72, 0.80, 0.86)
	env.fog_density = 0.0022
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

	_host = Node3D.new()
	root.add_child(_host)

	var scr: GDScript = load("res://scripts/world.gd")
	_world = scr.new()
	root.add_child(_world)
	_world.build(20261126)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	_frames += 1
	var home: Vector3 = _world.shop_pos
	match _frames:
		2:
			# 摊位全景：摊位背贴广场西墙，从广场这边（+X）看过去
			var base: Vector3 = _world.shop.global_position
			_cam.global_position = base + Vector3(7.2, 2.6, 1.6)
			_cam.look_at(base + Vector3(0.0, 1.35, 0.0), Vector3.UP)
			print("[SHOT] 摊位全景 · 摊位 %s · 交互点 %s" % [str(base), str(home)])
		20:
			# 货架特写：两件货高低错开 + 价签 + 光环
			var b1: Vector3 = _world.shop.global_position
			_cam.global_position = home + Vector3(0.0, 1.70, 0.0)
			_cam.look_at(b1 + Vector3(0.0, 1.42, 0.0), Vector3.UP)
			print("[SHOT] 货架特写（玩家视角）· 商品 %d 件" % _world.shop_items.size())
		40:
			# 平底锅近景
			var pan_at: Vector3 = _world.shop.to_global(Vector3(-0.98, 1.30, 0.02))
			_cam.global_position = pan_at + Vector3(1.3, 0.42, 0.9)
			_cam.look_at(pan_at, Vector3.UP)
			print("[SHOT] 平底锅 · %s" % str(pan_at))
		58:
			# Boss 蛋近景（右边高板）
			var egg_at: Vector3 = _world.shop.to_global(Vector3(0.98, 1.66, 0.02))
			_cam.global_position = egg_at + Vector3(1.3, 0.36, 0.9)
			_cam.look_at(egg_at, Vector3.UP)
			print("[SHOT] Boss 蛋 · %s" % str(egg_at))
		76:
			_world.spawn_oven()
			var op: Vector3 = _world.oven_pos
			_cam.global_position = op + Vector3(-1.5, 1.85, -1.2)
			_cam.look_at(Vector3(op.x + 1.35, 0.95, op.z + 1.35), Vector3.UP)
			print("[SHOT] 烤炉 · %s" % str(op))
		92:
			# 锅旁的煎蛋桌：摆满 9 个，目检码放与不穿模
			_world.table_add(9)
			var tp: Vector3 = _world.oven_table.global_position
			_cam.global_position = tp + Vector3(1.45, 1.42, 0.55)
			_cam.look_at(tp + Vector3(-0.05, 0.86, -0.02), Vector3.UP)
			print("[SHOT] 煎蛋桌 · %s · 桌上 %d / %d" % [
				str(tp), _world.table_count(), _world.table_cap()])
		110:
			# 鲨鱼鸡：放在广场空地，让它朝镜头走过来
			var scr: GDScript = load("res://scripts/shark_chicken.gd")
			_shark = scr.new()
			root.add_child(_shark)
			var base: Vector3 = _world.cell_center(23, 26)
			_shark.setup(_world, _host, null)
			_shark.global_position = base
			_shark.settle()
			# 让它朝 -Z 走一段，正面就冲着镜头
			_host.global_position = base + Vector3(0.0, 0.0, -14.0)
			for i in 22:
				_shark.tick(0.033)
			var sp: Vector3 = _shark.global_position
			_cam.global_position = sp + Vector3(-1.2, 1.75, -5.0)
			_cam.look_at(sp + Vector3(0.0, 1.25, 0.0), Vector3.UP)
			print("[SHOT] 鲨鱼鸡 · %s" % str(_shark.global_position))
		140:
			# 宠物鲨鱼鸡：和 Boss 同框对比体型（3/4 普通鸡）
			var scr2: GDScript = load("res://scripts/pet_shark.gd")
			_pet = scr2.new()
			root.add_child(_pet)
			var pb: Vector3 = _world.cell_center(26, 26)
			_host.global_position = pb + Vector3(0.0, 0.0, 7.0)
			_pet.setup(_world, _host, null)
			_pet.global_position = pb
			for i in 24:
				_pet.tick(0.033)
			var pp: Vector3 = _pet.global_position
			_cam.global_position = pp + Vector3(-0.8, 0.95, 2.2)
			_cam.look_at(pp + Vector3(0.0, 0.55, 0.0), Vector3.UP)
			print("[SHOT] 宠物鲨鱼鸡 · %s · 身高 %.2f m（Boss %.2f m）" % [
				str(pp), 1.68 * scr2.SCALE, 1.68 * load("res://scripts/shark_chicken.gd").SCALE])
		170:
			# 俯视：摊位 + 货架 + 后墙的关系
			var b3: Vector3 = _world.shop.global_position
			_cam.projection = Camera3D.PROJECTION_ORTHOGONAL
			_cam.size = 14.0
			_cam.global_position = b3 + Vector3(2.0, 20.0, 2.0)
			_cam.look_at(b3 + Vector3(2.0, 0.0, 2.0), Vector3.UP)
			print("[SHOT] 俯视摊位 %s" % str(b3))
		195:
			print("[SHOT] 完成")
			quit()
