extends SceneTree
## 实际场景的持刀采景；手动按 60fps 推武器，避免 PNG 编码耗时改变连招。
const DIR := "res://.workbuddy/art/knife_upright"
var game: Node3D
var wv: Node3D

func _initialize() -> void:
	call_deferred("_capture")

func _capture() -> void:
	DirAccess.make_dir_recursive_absolute(DIR)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.demo_mode = true
	game.no_capture = true
	game._start_game()
	for i in 4:
		await process_frame
	game._clear_all()
	game._switch_slot(1)
	wv = game.weapon_view
	wv.show_weapon("knife")
	for i in 20:
		await process_frame
	game.set_process(false)
	game.set_physics_process(false)
	game.player.set_physics_process(false)
	wv.set_process(false)
	wv.position = Vector3.ZERO
	wv._equip_tween.kill()
	wv._idle_clock = 0.0
	wv._process(0.0)
	await _save("idle")
	await _material_masks()
	wv.view_root.rotation.y = deg_to_rad(20.0)
	wv._update_arm(wv.to_local(wv.holder.to_global(wv.knife_wrist_model())))
	await _save("grip_side")
	wv.view_root.rotation.y = 0.0
	var serial := 0
	for kind in 5:
		wv.melee_swing()
		print("[GRIP] swing ", kind, " kind=", wv.slash_kind)
		for frame in 24:
			wv._process(1.0 / 60.0)
			if frame % 2 == 0:
				await _save("frame%04d" % serial, true)
				serial += 1
	wv.swing = 1.0
	wv._process(0.0)
	await _save("recovered")
	preload("res://scripts/check_exit.gd").finish(self, game, 0)

func _save(label: String, small := false) -> void:
	await process_frame
	await RenderingServer.frame_post_draw
	var picture := root.get_texture().get_image()
	if small:
		picture.resize(640, 360, Image.INTERPOLATE_LANCZOS)
	picture.save_png(DIR + "/" + label + ".png")


## ID 通道只用于取样；还原全部 override 后才继续录动画。
func _material_masks() -> void:
	wv.visible = false
	await _save("background")
	wv.visible = true
	var saved: Array = []
	var palette := {"main": Color.GREEN, "bevel": Color.BLUE, "wood": Color.MAGENTA,
		"bright": Color.RED, "stone": Color.YELLOW}
	for node in wv.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		if mi.mesh == null or mi == wv.slash_fx:
			continue
		for surface in mi.mesh.get_surface_count():
			var old: Material = mi.get_surface_override_material(surface)
			saved.append([mi, surface, old, mi.material_override])
			var source: Material = mi.mesh.surface_get_material(surface)
			var key := source.resource_name if source != null else ""
			var tint: Color = palette.get(key, Color.WHITE)
			if mi.name == "KnifeHand":
				tint = Color.CYAN
			var mask := StandardMaterial3D.new()
			mask.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mask.disable_fog = true
			mask.albedo_color = tint
			mi.material_override = null
			mi.set_surface_override_material(surface, mask)
	await _save("material_mask")
	for item in saved:
		item[0].set_surface_override_material(item[1], item[2])
		item[0].material_override = item[3]
