extends SceneTree
## Orthographic reference fixtures versus the actual WeaponView node hierarchy.
const W := preload("res://scripts/weapon_view.gd")
const AUDIT := preload("res://tools/knife_pose_audit.gd")
const OUT := "res://.workbuddy/art/knife_euler_comparison.png"

func _initialize() -> void:
	call_deferred("_run")

func _label(parent: Node3D, caption: String, at: Vector3) -> void:
	var label := Label3D.new()
	label.text = caption
	label.font_size = 40
	label.pixel_size = 0.0008
	label.no_depth_test = true
	label.position = at
	parent.add_child(label)

func _run() -> void:
	var stage := Node3D.new()
	root.add_child(stage)
	var environment := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.15,0.16,0.18)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color.WHITE
	env.ambient_light_energy = 0.9
	environment.environment = env
	stage.add_child(environment)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-25,-25,0)
	stage.add_child(light)
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 1.9
	camera.position = Vector3(0,0,3)
	stage.add_child(camera)
	camera.current = true
	var cases := [[0,1.0,0,"idle -20 / 35 / -25"],[1,0.40,7,"slash 0 / 15 / 34"],[0,W.SWING_WINDUP,1,"start -135 / 10 / 120"]]
	for row in cases.size():
		var c: Array = cases[row]
		var y := 0.53 - row*0.57
		var reference_center := Vector3(-0.40,y,0)
		var runtime_center := Vector3(0.40,y,0)
		var reference_basis: Basis = AUDIT.FIXTURES[c[2]]["basis"]
		var reference := Node3D.new()
		reference.transform = Transform3D(reference_basis*Basis.from_scale(Vector3.ONE*W.KNIFE_SCALE),reference_center-reference_basis*(W.KNIFE_GRIP_MODEL*W.KNIFE_SCALE))
		stage.add_child(reference)
		reference.add_child(load("res://assets/dungeon_props/knife.glb").instantiate())
		for node in reference.find_children("*","MeshInstance3D",true,false):
			for surface in node.mesh.get_surface_count():
				var mat: StandardMaterial3D = node.mesh.surface_get_material(surface).duplicate()
				mat.vertex_color_use_as_albedo = true
				mat.vertex_color_is_srgb = false
				node.set_surface_override_material(surface,mat)
		var hand := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.074,0.260,0.078)
		hand.mesh = box
		hand.position = Vector3(0.270,-0.220,-0.338)
		hand.material_override = W._knife_skin()
		reference.add_child(hand)
		var actual := W.new()
		stage.add_child(actual)
		actual.show_weapon("knife")
		actual._equip_tween.kill()
		actual.set_process(false)
		actual.slash_kind=c[0]
		actual.swing=c[1]
		actual._process(0.0)
		actual.view_root.transform=Transform3D.IDENTITY
		actual.position=runtime_center-W.knife_point(W.swing_xform(c[1],c[0]),W.KNIFE_GRIP_MODEL)
		_label(stage,"REFERENCE  "+c[3],Vector3(-0.40,y+0.30,0.1))
		_label(stage,"RUNTIME  "+c[3],Vector3(0.40,y+0.30,0.1))
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(OUT)
	print("[EULER] saved ",OUT)
	stage.queue_free()
	await process_frame
	await process_frame
	quit(0)
