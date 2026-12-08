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


## 材质语义：石材保持哑光，金属恢复高光，蛋壳柔和反射。
static func metal(tex: Texture2D = null, color: Color = Color.WHITE) -> StandardMaterial3D:
	var m := mat(tex, color)
	m.roughness = 0.44
	m.metallic = 0.65
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	return m


static func organic(m: StandardMaterial3D, glow: float = 0.0) -> void:
	m.roughness = 0.62
	m.specular_mode = BaseMaterial3D.SPECULAR_SCHLICK_GGX
	m.metallic_specular = 0.25
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(1.0, 0.84, 0.57)
		m.emission_energy_multiplier = glow


static var _outline: StandardMaterial3D

static func outline_material() -> StandardMaterial3D:
	if _outline == null:
		_outline = StandardMaterial3D.new()
		_outline.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_outline.cull_mode = BaseMaterial3D.CULL_FRONT
		_outline.grow = true
		_outline.grow_amount = 0.018
		_outline.albedo_color = Color(0.68, 0.83, 0.88)
	return _outline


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


static var _weapon_mats: Dictionary = {}
static func weapon_material(kind: String) -> StandardMaterial3D:
	if not _weapon_mats.has(kind):
		var wood := kind.contains("wood")
		var brass := kind.contains("brass")
		var base := Color("#946136") if wood else (Color("#b8862f") if brass else Color("#8a9099"))
		var tex := pixel_texture("weapon_" + kind, base, [base.lightened(0.1), base.darkened(0.08)], base.lightened(0.20))
		var material := mat(tex) if wood else metal(tex)
		if not wood:
			material.metallic = 0.45
		_weapon_mats[kind] = material
	return _weapon_mats[kind]


static var _contact: StandardMaterial3D
static func contact_shadow() -> StandardMaterial3D:
	if _contact == null:
		_contact = mat()
		_contact.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_contact.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_contact.albedo_color = Color(0.025, 0.02, 0.015, 0.28)
		_contact.cull_mode = BaseMaterial3D.CULL_DISABLED
	return _contact


static func dorsal_fin(material: Material) -> ArrayMesh:
	var points := [Vector3(-0.07, 0.02, 0.25), Vector3(-0.07, 0.88, -0.22), Vector3(-0.07, 0.02, -0.55),
		Vector3(0.07, 0.02, 0.25), Vector3(0.07, 0.88, -0.22), Vector3(0.07, 0.02, -0.55)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0, 0.31, -0.17)
	for face in [[0, 1, 2], [3, 5, 4], [0, 3, 4], [0, 4, 1], [1, 4, 5], [1, 5, 2], [2, 5, 3], [2, 3, 0]]:
		var a: Vector3 = points[face[0]]
		var b: Vector3 = points[face[1]]
		var c: Vector3 = points[face[2]]
		if (b - a).cross(c - a).dot((a + b + c) / 3.0 - center) > 0:
			var swap := b
			b = c
			c = swap
		for point in [a, b, c]:
			st.set_uv(Vector2(point.z, point.y))
			st.add_vertex(point)
	st.generate_normals()
	st.set_material(material)
	return st.commit()
