extends RefCounted
## 美术工具：像素贴图、材质、体素方块合并成 ArrayMesh

static var _tex_cache := {}


# ---------------------------------------------------------------- 像素贴图
static func pixel_texture(key: String, base: Color, specks: Array, edge: Color, size: int = 16) -> ImageTexture:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	img.fill(base)
	var rng := RandomNumberGenerator.new()
	rng.seed = key.hash()
	rng.randi()
	for i in 34:
		var x := rng.randi() % size
		var y := rng.randi() % size
		img.set_pixel(x, y, specks[rng.randi() % specks.size()])
	# 底边、右边描边，放大后有像素画的分界线
	for i in size:
		img.set_pixel(i, size - 1, edge)
		img.set_pixel(size - 1, i, edge)
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


static func mat(tex: Texture2D = null, color: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if tex != null:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.albedo_color = color
	m.roughness = 0.92
	m.metallic = 0.0
	m.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return m


# ---------------------------------------------------------------- 体素方块
const _FACES := [
	# 每个面 4 个顶点（逆时针从外部看）
	[Vector3(-1, -1, 1), Vector3(1, -1, 1), Vector3(1, 1, 1), Vector3(-1, 1, 1)],      # +Z
	[Vector3(1, -1, -1), Vector3(-1, -1, -1), Vector3(-1, 1, -1), Vector3(1, 1, -1)],  # -Z
	[Vector3(1, -1, 1), Vector3(1, -1, -1), Vector3(1, 1, -1), Vector3(1, 1, 1)],      # +X
	[Vector3(-1, -1, -1), Vector3(-1, -1, 1), Vector3(-1, 1, 1), Vector3(-1, 1, -1)],  # -X
	[Vector3(-1, 1, 1), Vector3(1, 1, 1), Vector3(1, 1, -1), Vector3(-1, 1, -1)],      # +Y
	[Vector3(-1, -1, -1), Vector3(1, -1, -1), Vector3(1, -1, 1), Vector3(-1, -1, 1)],  # -Y
]
const _FACE_UV := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]


static func _add_box(st: SurfaceTool, center: Vector3, size: Vector3, uv_scale: float = 1.0, rot: Vector3 = Vector3.ZERO) -> void:
	var h := size * 0.5
	var basis := Basis.from_euler(rot)
	for face in _FACES:
		var quad: Array = []
		for i in 4:
			var v: Vector3 = face[i]
			quad.append(center + basis * Vector3(v.x * h.x, v.y * h.y, v.z * h.z))
		# 三角 0-2-1 / 0-3-2
		# 注意：Godot 的正面是「从外面看顺时针」，也就是三个顶点的叉积要指向**内侧**
		# （和内置 BoxMesh 一致：+Z 面的叉积是 -Z、法线是 +Z）。
		# 之前写成 0-1-2 / 0-2-3 叉积朝外，整个模型就成了「里朝外」：
		# 近侧的面被背面剔除吃掉，看到的是远侧内壁 —— 所以方块看起来像空心的。
		for tri in [[0, 2, 1], [0, 3, 2]]:
			for k in tri:
				var p: Vector3 = quad[k]
				st.set_uv(_FACE_UV[k] * uv_scale)
				st.add_vertex(p)


## parts: Array[Dictionary]，每项 {c: Vector3, s: Vector3, m: Material}
## 返回带多个 surface 的 ArrayMesh（同材质的方块合并到一个 surface）
static func build_voxel_mesh(parts: Array) -> ArrayMesh:
	var groups := {}          # material -> Array[Array]
	var order: Array = []
	for part in parts:
		var m: Material = part["m"]
		if not groups.has(m):
			groups[m] = []
			order.append(m)
		groups[m].append(part)

	var mesh := ArrayMesh.new()
	for m in order:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for part in groups[m]:
			_add_box(st, part["c"], part["s"], part.get("uv", 1.0), part.get("rot", Vector3.ZERO))
		st.generate_normals()
		st.set_material(m)
		st.commit(mesh)
	return mesh


## 单方块网格（蛋、尸体等简单物件）
static func box_mesh(size: Vector3, material: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_box(st, Vector3.ZERO, size)
	st.generate_normals()
	st.set_material(material)
	var mesh := ArrayMesh.new()
	st.commit(mesh)
	return mesh
