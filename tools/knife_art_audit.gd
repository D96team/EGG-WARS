extends SceneTree
## 从真实实例读取手、手臂和刀网格；不再硬编码球体数量或用近似尺寸冒充屏幕投影。
const W := preload("res://scripts/weapon_view.gd")

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var wv := W.new()
	root.add_child(wv)
	wv.show_weapon("knife")
	wv._process(0.0)
	var materials_ok := true
	var total := 0
	var surfaces := 0
	var meshes := wv.model_root.find_children("*", "MeshInstance3D", true, false)

	for node in meshes:
		var mesh: Mesh = node.mesh
		var triangles := 0
		for surface in mesh.get_surface_count():
			if node.name == "Blade":
				var material: StandardMaterial3D = node.get_active_material(surface)
				materials_ok = materials_ok and material.vertex_color_use_as_albedo
			var a := mesh.surface_get_arrays(surface)
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			triangles += idx.size() / 3
		total += triangles
		surfaces += mesh.get_surface_count()
		print("[ART] ", node.name, " triangles=", triangles)
	print("[ART] total=", total, " surfaces=", surfaces)
	var ok := materials_ok and total <= 500 and surfaces <= 8 and wv.model_root.get_node("KnifeHand").mesh is BoxMesh
	# v5 明确指定独立的浅肤色一体手臂，不再使用旧版的双色手腕规则。
	ok = ok and not wv.arm_root.visible
	var hand := wv.model_root.get_node("KnifeHand") as MeshInstance3D
	var box := hand.mesh as BoxMesh
	ok = ok and box.size.is_equal_approx(Vector3(0.074, 0.260, 0.078))
	var grasp := wv.to_local(hand.to_global(wv.knife_hand_grip_local()))
	var anchor := wv.to_local(wv.holder.to_global(wv.KNIFE_GRIP_MODEL))
	ok = ok and grasp.distance_to(anchor) < 0.001
	var end := wv.to_local(hand.to_global(Vector3(0.0, box.size.y * 0.5, 0.0)))
	ok = ok and hand.transform.is_equal_approx(Transform3D(Basis.IDENTITY, Vector3(0.270,-0.220,-0.338)))
	print("[ART] v5 continuous hand/forearm=", box.size)
	wv.queue_free()
	await process_frame
	await process_frame
	print("[ART] ", "PASS" if ok else "FAIL")
	quit(0 if ok else 1)
