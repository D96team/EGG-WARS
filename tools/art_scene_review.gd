extends SceneTree
var game: Node
var folder := "res://build/art-review/"
func _initialize() -> void:
	run.call_deferred()
func shot(name: String) -> void:
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(folder + name + ".png")
	print("[ART] ", name)
func run() -> void:
	DirAccess.make_dir_recursive_absolute(folder)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.no_capture = true
	game._start_game()
	game._clear_all()
	game.demo_mode = true
	game.mode = "frozen"
	game._lb_tip.modulate.a = 0
	game._lb_announce.modulate.a = 0
	game._hotbar_sync()
	game._update_hud()
	await shot("day-pistol")
	game.weapon_view.show_weapon("rifle")
	await shot("day-rifle")
	var wall_mats: Array = []
	for node in game.world.find_children("*", "MeshInstance3D", true, false):
		if node.mesh == null:
			continue
		for i in node.mesh.get_surface_count():
			var mat: Material = node.mesh.surface_get_material(i)
			if mat is StandardMaterial3D and mat.albedo_texture != null and "wall_albedo" in mat.albedo_texture.resource_path and not wall_mats.has(mat):
				wall_mats.append(mat)
	for mat in wall_mats:
		mat.ao_enabled = false
	await shot("ao-off")
	for mat in wall_mats:
		mat.ao_enabled = true
		mat.ao_texture = load("res://assets/dungeon_wall/wall_ao.png")
		mat.ao_light_affect = 0.15
	await shot("ao-on")
	game.world.spawn_oven()
	var center: Vector3 = game.world.plaza_center()
	game.player.position = game.world.shop_pos + Vector3(5, 0.1, 4)
	game.player.look_at_point(game.world.shop_pos + Vector3(-1, 1.4, 0))
	await shot("shop")
	game.player.position = center + Vector3(0, 0.1, 10)
	game.player.look_at_point(center + Vector3(0, 1.4, 0))
	await shot("fountain")
	game._spawn_shark(center + Vector3(0, 0, 3))
	game._set_hud_play_visible(false)
	await create_timer(0.6).timeout
	await shot("boss-without-hud")
	quit()
