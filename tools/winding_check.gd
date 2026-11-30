extends SceneTree
## 诊断：对比 Art._add_box 生成的盒子与 Godot 内置 BoxMesh 的绕序/法线是否一致

const Art := preload("res://scripts/art.gd")


func _initialize() -> void:
	var m := StandardMaterial3D.new()
	var ours := Art.build_voxel_mesh([{"c": Vector3.ZERO, "s": Vector3.ONE, "m": m}])
	var box := BoxMesh.new()
	box.size = Vector3.ONE
	var arr_ours := ours.surface_get_arrays(0)
	var arr_box := box.get_mesh_arrays()

	_report("OURS", arr_ours)
	_report("BOXMESH", arr_box)
	quit()


func _report(tag: String, arr: Array) -> void:
	var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	print("=== %s  verts=%d idx=%d" % [tag, v.size(), idx.size()])
	var i := 0
	while i < idx.size():
		var a := v[idx[i]]
		var b := v[idx[i + 1]]
		var c := v[idx[i + 2]]
		var geo := (b - a).cross(c - a)
		var vn := Vector3.ZERO
		if n.size() > 0:
			vn = (n[idx[i]] + n[idx[i + 1]] + n[idx[i + 2]]) / 3.0
		print("  tri%d a=%s b=%s c=%s | crossN=%s | storedN=%s" % [i / 3, str(a.round()), str(b.round()), str(c.round()), str(geo.normalized().round()), str(vn.normalized().round())])
		i += 3
