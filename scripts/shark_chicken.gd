extends Node3D
## 鲨鱼鸡 —— 敌对 Boss（Boss 蛋掷出后孵化）
##
## 鸡的身子、鲨鱼的头。它不帮玩家，见谁咬谁：
##   · 目标选择：玩家 + 场上所有普通鸡，永远先咬最近的那个
##   · 移速 3.55 —— 玩家走路 5.15、冲刺 7.3，正常跑是甩得掉的
##   · 唯一的爆发是冲刺（0.45 秒前摇 → 0.45 秒 7.8 m/s 冲刺），前摇有嘶吼和压身预警
##   · 咬死一只鸡会就地吃掉：回 10% 上限血，且可以超过上限
##
## 血量 5040：步枪 30 发 × 42 伤 × 4 个弹夹（爆头 63 的话会快一点）。
## 死亡由 main 接手：掉落 200 金币 + 1 颗 Boss 蛋。

signal died(boss)
signal expired()               # 旧接口：现在不会到期消失，留着免得别处断掉

const Art := preload("res://scripts/art.gd")

# ---------------------------------------------------------------- 数值
const MAX_HP := 5040           # 步枪 4 个弹夹
const SPEED := 3.55            # 严格小于玩家走路 5.15
const CHARGE_SPEED := 7.8
const CHARGE_WINDUP := 0.45    # 前摇：原地压身 + 嘶吼
const CHARGE_TIME := 0.45
const CHARGE_CD := 5.5
const CHARGE_MIN := 3.6        # 太近不冲（直接咬更划算）
const CHARGE_MAX := 11.0
const CHARGE_HIT := 28         # 冲刺撞到玩家的伤害（和咬分开算）
const BITE_RANGE := 2.9
const BITE_CD := 1.0
const BITE_PLAYER := 20
const BITE_CHICKEN := 40       # 普通鸡 25 血，一口一个
const EAT_HEAL_PCT := 0.10     # 吃一只鸡回 10% 上限，可超上限
const CHEW_TIME := 0.95
const SCALE := 1.7
const JAW_REST := 0.34         # 下颚默认微张：闭合时牙齿全被吻部包住，看着就是一块平板
const HURT_FLASH := 0.10

var world: Node3D
var player: Node3D
var host: Node                 # main.gd（要读 chickens，还要借它的受击流程）

var hp := MAX_HP
var max_hp := MAX_HP
var alive := true
var dying := false
## Boss 种类标记：main 按它判断「这一种是不是已经被打死过」（宝宝蛋只掉首杀）
var boss_kind := "shark"

var _bite_cd := 0.0
var _charge_cd := 2.5
var _charge_t := 0.0
var _windup := 0.0
var _phase := 0.0
var _target = null
var _stuck := 0.0
var _slide := 1.0
var _hurt := 0.0
var _chew := 0.0
var _dash_dir := Vector3.ZERO
var _dash_hit := false

var _leg_l: Node3D
var _leg_r: Node3D
var _jaw: Node3D
var _fin: Node3D
var _body: Node3D
var _mats: Array = []          # 自己的材质（受击闪白要改 albedo）
var _base_cols: Array = []

static var _built := false
static var _mesh := {}          # 部件名 -> ArrayMesh
static var _mat := {}


static func ensure_assets() -> void:
	if _built:
		return
	_built = true
	var skin := Art.mat(Art.pixel_texture("shark_skin",
		Color("#5c7c8f"), [Color("#68899c"), Color("#51707f"), Color("#7595a6")], Color("#3e5866")))
	var belly := Art.mat(null, Color("#dfe9ee"))
	var tooth := Art.mat(null, Color("#f7f5ea"))
	var mouth := Art.mat(null, Color("#5b2530"))
	var eye := Art.mat(null, Color("#101318"))
	var feather := Art.mat(Art.pixel_texture("shark_feather",
		Color("#f6f1e4"), [Color("#e9e1cc"), Color("#fffdf7"), Color("#dcd3ba")], Color("#cbc2aa")))
	var leg := Art.mat(null, Color("#d8862c"))
	var comb := Art.mat(null, Color("#cf3b2f"))

	_mat = {"skin": skin, "belly": belly, "tooth": tooth, "mouth": mouth,
		"eye": eye, "feather": feather, "leg": leg, "comb": comb}

	# 鲨鱼头（组原点在脖子处，+Z 是正前方）
	_mesh["head"] = Art.build_voxel_mesh([
		{"c": Vector3(0, 0.16, 0.06), "s": Vector3(0.74, 0.60, 0.68), "m": skin},
		{"c": Vector3(0, 0.00, 0.62), "s": Vector3(0.54, 0.38, 0.58), "m": skin},   # 吻部
		{"c": Vector3(0, -0.20, 0.64), "s": Vector3(0.44, 0.10, 0.54), "m": belly}, # 下巴白
		{"c": Vector3(0, 0.28, -0.28), "s": Vector3(0.60, 0.34, 0.24), "m": skin},  # 后脑
		# 眼睛：压在吻部两侧的上方，正面就能看见
		{"c": Vector3(-0.29, 0.13, 0.50), "s": Vector3(0.11, 0.12, 0.09), "m": eye},
		{"c": Vector3(0.29, 0.13, 0.50), "s": Vector3(0.11, 0.12, 0.09), "m": eye},
		# 鳃裂：三道深色细缝，鲨鱼的身份证明
		{"c": Vector3(-0.37, 0.02, 0.30), "s": Vector3(0.02, 0.22, 0.04), "m": eye},
		{"c": Vector3(-0.37, 0.02, 0.20), "s": Vector3(0.02, 0.22, 0.04), "m": eye},
		{"c": Vector3(-0.37, 0.02, 0.10), "s": Vector3(0.02, 0.22, 0.04), "m": eye},
		{"c": Vector3(0.37, 0.02, 0.30), "s": Vector3(0.02, 0.22, 0.04), "m": eye},
		{"c": Vector3(0.37, 0.02, 0.20), "s": Vector3(0.02, 0.22, 0.04), "m": eye},
		{"c": Vector3(0.37, 0.02, 0.10), "s": Vector3(0.02, 0.22, 0.04), "m": eye},
		# 上排牙：挂在下巴下沿（下巴底 -0.25），张嘴就能看见
		{"c": Vector3(-0.17, -0.275, 0.80), "s": Vector3(0.07, 0.07, 0.07), "m": tooth},
		{"c": Vector3(0.00, -0.275, 0.82), "s": Vector3(0.07, 0.07, 0.07), "m": tooth},
		{"c": Vector3(0.17, -0.275, 0.80), "s": Vector3(0.07, 0.07, 0.07), "m": tooth},
	])

	# 可开合的下颚（单独一个节点，咬的时候张一下）
	_mesh["jaw"] = Art.build_voxel_mesh([
		{"c": Vector3(0, -0.02, 0.28), "s": Vector3(0.50, 0.10, 0.60), "m": belly},
		{"c": Vector3(0, 0.05, 0.10), "s": Vector3(0.42, 0.04, 0.44), "m": mouth},
		{"c": Vector3(-0.15, 0.06, 0.50), "s": Vector3(0.06, 0.05, 0.06), "m": tooth},
		{"c": Vector3(0.00, 0.06, 0.52), "s": Vector3(0.06, 0.05, 0.06), "m": tooth},
		{"c": Vector3(0.15, 0.06, 0.50), "s": Vector3(0.06, 0.05, 0.06), "m": tooth},
	])

	# 身子（鸡）：白羽，带翅膀
	_mesh["body"] = Art.build_voxel_mesh([
		{"c": Vector3(0, 0.92, -0.30), "s": Vector3(0.92, 0.72, 1.12), "m": feather},
		{"c": Vector3(-0.52, 0.96, -0.32), "s": Vector3(0.14, 0.56, 0.72), "m": feather},
		{"c": Vector3(0.52, 0.96, -0.32), "s": Vector3(0.14, 0.56, 0.72), "m": feather},
		{"c": Vector3(0, 1.06, -0.92), "s": Vector3(0.34, 0.52, 0.24), "m": feather, "rot": Vector3(-0.5, 0, 0)},
		# 小鸡冠：明确告诉你这玩意儿还是只鸡
		{"c": Vector3(0, 1.34, -0.10), "s": Vector3(0.10, 0.12, 0.24), "m": comb},
	])

	# 鲨鱼鳍：背鳍 + 尾鳍
	_mesh["fin"] = Art.build_voxel_mesh([
		{"c": Vector3(0, 0.30, 0.02), "s": Vector3(0.10, 0.52, 0.46), "m": skin, "rot": Vector3(0.30, 0, 0)},
	])
	_mesh["tail"] = Art.build_voxel_mesh([
		{"c": Vector3(0, 0, 0), "s": Vector3(0.10, 0.72, 0.40), "m": skin, "rot": Vector3(0, 0, 0)},
	])

	_mesh["leg"] = Art.build_voxel_mesh([
		{"c": Vector3(0, -0.20, 0), "s": Vector3(0.10, 0.40, 0.10), "m": leg},
		{"c": Vector3(0, -0.38, 0.06), "s": Vector3(0.18, 0.05, 0.24), "m": leg},
	])


func setup(p_world: Node3D, p_player: Node3D, p_host: Node) -> void:
	ensure_assets()
	world = p_world
	player = p_player
	host = p_host
	scale = Vector3.ONE * SCALE
	hp = MAX_HP
	max_hp = MAX_HP

	_body = Node3D.new()
	add_child(_body)

	var bm := MeshInstance3D.new()
	bm.mesh = _mesh["body"]
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_body.add_child(bm)

	var head := Node3D.new()
	head.name = "Head"
	head.position = Vector3(0, 1.22, 0.40)
	_body.add_child(head)

	var hm := MeshInstance3D.new()
	hm.mesh = _mesh["head"]
	hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	head.add_child(hm)

	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.30, 0.24)
	_jaw.rotation.x = JAW_REST
	head.add_child(_jaw)
	var jm := MeshInstance3D.new()
	jm.mesh = _mesh["jaw"]
	jm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_jaw.add_child(jm)

	_fin = Node3D.new()
	_fin.position = Vector3(0, 1.24, -0.16)
	_body.add_child(_fin)
	var fm := MeshInstance3D.new()
	fm.mesh = _mesh["fin"]
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_fin.add_child(fm)

	var tail := Node3D.new()
	tail.position = Vector3(0, 1.06, -1.02)
	_body.add_child(tail)
	var tm := MeshInstance3D.new()
	tm.mesh = _mesh["tail"]
	tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	tail.add_child(tm)

	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.22, 0.56, -0.18)
	add_child(_leg_l)
	var lm := MeshInstance3D.new()
	lm.mesh = _mesh["leg"]
	_leg_l.add_child(lm)

	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.22, 0.56, -0.18)
	add_child(_leg_r)
	var rm := MeshInstance3D.new()
	rm.mesh = _mesh["leg"]
	_leg_r.add_child(rm)

	# 出场：从蛋里蹦出来，砸一下地
	_body.scale = Vector3(0.2, 0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_own_materials()


## 位置由 main 摆好之后再调：落点如果在石头缝里，先挪出来
func settle() -> void:
	_settle_spawn()


# ---------------------------------------------------------------- 材质
## 材质是静态共用的：不复制一份的话，给这只调透明度会把场上所有鲨鱼鸡一起弄透明
func _own_materials() -> void:
	_mats.clear()
	_base_cols.clear()
	for n in _collect_meshes(self):
		var mi := n as MeshInstance3D
		if mi != null and mi.material_override is StandardMaterial3D:
			var m: StandardMaterial3D = mi.material_override.duplicate()
			mi.material_override = m
			_mats.append(m)
			_base_cols.append(m.albedo_color)


func _collect_meshes(n: Node) -> Array:
	var out: Array = []
	for c in n.get_children():
		if c is MeshInstance3D:
			out.append(c)
		out.append_array(_collect_meshes(c))
	return out


# ---------------------------------------------------------------- 目标
## 玩家 + 场上所有活鸡，取最近的一个（「优先攻击最近的生物」）
func _pick_target():
	var best = null
	var best_d := 1.0e9
	if player != null and player.get("alive") != false:
		best = player
		best_d = position.distance_squared_to(player.global_position)
	var list: Array = []
	if host != null and host.get("chickens") != null:
		list = host.chickens
	for c in list:
		if not is_instance_valid(c) or not c.alive:
			continue
		var d: float = position.distance_squared_to(c.position)
		if d < best_d:
			best_d = d
			best = c
	return best


func _nearest_chicken():
	var best = null
	var best_d := 1e9
	var list: Array = []
	if host != null and host.get("chickens") != null:
		list = host.chickens
	for c in list:
		if not is_instance_valid(c) or not c.alive:
			continue
		var d: float = position.distance_squared_to(c.position)
		if d < best_d:
			best_d = d
			best = c
	return best


# ---------------------------------------------------------------- 碰撞
func _blocked(x: float, z: float) -> bool:
	var r := 0.46 * SCALE
	for ox: float in [-r, 0.0, r]:
		for oz: float in [-r, 0.0, r]:
			if ox == 0.0 and oz == 0.0:
				continue
			if world.point_solid(Vector3(x + ox, 0.0, z + oz)):
				return true
	# 喷泉是个圆柱，grid 上却是空地 —— 不拦一下它会直接从水里走过去
	if world.has_method("plaza_center"):
		var c: Vector3 = world.plaza_center()
		var dx: float = x - c.x
		var dz: float = z - c.z
		if dx * dx + dz * dz < 2.85 * 2.85:
			return true
	return false


## 蛋落在柱子缝里、墙角里的时候，这只 1.7 倍体型的 Boss 会一步都动不了。
## 出生先把自己挪到最近的干净格心，卡死太久再救一次。
func _settle_spawn() -> void:
	if world == null or not _blocked(position.x, position.z):
		return
	_reposition()


func _reposition() -> void:
	var c: Vector2i = world.world_to_cell(position)
	var best := position
	var best_d := INF
	for dz in range(-3, 4):
		for dx in range(-3, 4):
			var p: Vector3 = world.cell_center(c.x + dx, c.y + dz)
			if _blocked(p.x, p.z):
				continue
			var d: float = position.distance_squared_to(p)
			if d < best_d:
				best_d = d
				best = p
	if best_d < INF:
		position = best


# ---------------------------------------------------------------- 受伤 / 死亡
func take_damage(amount: int) -> bool:
	if not alive:
		return false
	hp -= maxi(1, amount)
	_hurt = HURT_FLASH
	if hp <= 0:
		hp = 0
		alive = false
		_die()
		return true
	return false


## 爆头判定用的头部球心（世界坐标）
func head_center() -> Vector3:
	var ang := rotation.y
	var local := Vector3(0, 1.22 * scale.x, 0.40 * scale.x)
	return global_position + Vector3(
		local.x * cos(ang) + local.z * sin(ang),
		local.y,
		-local.x * sin(ang) + local.z * cos(ang))


func _die() -> void:
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(_body, "rotation:z", 1.35, 0.7).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_body, "position:y", -0.45, 0.7).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(self, "position:y", -0.35, 1.1).set_delay(0.6)
	died.emit(self)


func _apply_alpha(a: float) -> void:
	for i in _mats.size():
		var m: StandardMaterial3D = _mats[i]
		var c: Color = _base_cols[i]
		c.a = a
		m.albedo_color = c
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


# ---------------------------------------------------------------- 每帧
func tick(delta: float) -> void:
	if not alive:
		return
	_bite_cd = maxf(0.0, _bite_cd - delta)
	_charge_cd = maxf(0.0, _charge_cd - delta)
	_hurt = maxf(0.0, _hurt - delta)

	# 受击闪白：只改 albedo，不改结构
	if _hurt > 0.0:
		var k: float = _hurt / HURT_FLASH
		for i in _mats.size():
			_mats[i].albedo_color = _base_cols[i].lerp(Color.WHITE, 0.7 * k)
	elif _mats.size() > 0:
		for i in _mats.size():
			_mats[i].albedo_color = _base_cols[i]

	# 进食：站定嚼一会儿，期间不动也不咬
	if _chew > 0.0:
		_chew -= delta
		_jaw.rotation.x = JAW_REST + absf(sin(_chew * 26.0)) * 0.22
		_body.position.y = absf(sin(_chew * 12.0)) * 0.05
		return

	_target = _pick_target()
	var dir := Vector3.ZERO
	var speed := SPEED
	var tx := 0.0
	var tz := 0.0
	var d := 999.0
	if _target != null:
		var tp: Vector3 = _target.global_position if _target is Node3D else _target.position
		tx = tp.x - position.x
		tz = tp.z - position.z
		d = sqrt(tx * tx + tz * tz)
		if d > 0.01:
			dir = Vector3(tx / d, 0, tz / d)

	# ---- 冲刺三段：前摇 → 冲 → 冷却
	if _windup > 0.0:
		_windup -= delta
		dir = Vector3.ZERO                      # 前摇期间原地压身
		var k: float = 1.0 - maxf(_windup, 0.0) / CHARGE_WINDUP
		_body.scale = Vector3(1.0 + 0.10 * k, 1.0 - 0.22 * k, 1.0 + 0.16 * k)
		_body.rotation.x = -0.16 * k            # 低头
		if _windup <= 0.0:
			_charge_t = CHARGE_TIME
			_dash_hit = false
			_body.rotation.x = 0.0
			if host != null and host.has_method("_boss_roar"):
				host._boss_roar(global_position)
	elif _charge_t > 0.0:
		_charge_t -= delta
		dir = _dash_dir
		speed = CHARGE_SPEED
		_body.scale = _body.scale.lerp(Vector3(1.02, 0.97, 1.12), minf(1.0, delta * 14.0))
		# 冲刺撞击：撞到玩家额外一下，不占咬的冷却
		if not _dash_hit and player != null and player.get("alive") != false:
			if global_position.distance_to(player.global_position) < 2.3 and world.visible_from(position, player.global_position):
				_dash_hit = true
				player.hurt(CHARGE_HIT, global_position)
				if host != null and host.has_method("_boss_dash_hit"):
					host._boss_dash_hit(global_position)
	elif _target != null and _charge_cd <= 0.0 and d > CHARGE_MIN and d < CHARGE_MAX:
		if world.visible_from(position, _target.global_position if _target is Node3D else _target.position):
			_windup = CHARGE_WINDUP
			_charge_cd = CHARGE_CD
			_dash_dir = dir
			if host != null and host.has_method("_boss_windup"):
				host._boss_windup(global_position)

	# 喷泉是圆柱，直冲会被顶住：改成沿切线绕过去
	if _target != null and _windup <= 0.0 and _charge_t <= 0.0:
		var tp2: Vector3 = _target.global_position if _target is Node3D else _target.position
		dir = _avoid_fountain(dir, tp2)

	# ---- 走位：玩家跑远了走流场，不然直冲会顶在墙上
	if _windup <= 0.0 and _chew <= 0.0:
		if _target == player and d > 6.0 and not world.visible_from(position, player.global_position):
			var fd: Vector3 = world.flow_dir(position)
			if fd.length() > 0.01:
				dir = fd

	if dir.length() > 0.01:
		var moved := false
		# 分轴移动时必须确认这个轴真的有分量：正对着墙走时 dir.z 是 0，
		# 原来照样测一次「原地不动」并判定为 moved，于是 _stuck 永远不涨、侧滑永远不触发。
		if absf(dir.x) > 0.001:
			var nx := position.x + dir.x * speed * delta
			if not _blocked(nx, position.z):
				position.x = nx
				moved = true
		if absf(dir.z) > 0.001:
			var nz := position.z + dir.z * speed * delta
			if not _blocked(position.x, nz):
				position.z = nz
				moved = true
		_stuck = maxf(0.0, _stuck - delta) if moved else _stuck + delta
		# 卡住就侧着蹭，90° 墙角直冲是出不来的
		if _stuck > 0.35:
			var side := Vector3(-dir.z, 0, dir.x) * _slide
			var sx := position.x + side.x * speed * delta
			if not _blocked(sx, position.z):
				position.x = sx
			var sz := position.z + side.z * speed * delta
			if not _blocked(position.x, sz):
				position.z = sz
			if _stuck > 1.1:
				_slide = -_slide
				_stuck = 0.2
			if _stuck > 2.4:
				_reposition()
				_stuck = 0.0

		var yaw := atan2(dir.x, dir.z)
		var diff := yaw - rotation.y
		while diff > PI:
			diff -= TAU
		while diff < -PI:
			diff += TAU
		rotation.y += diff * minf(1.0, delta * 7.0)

	# ---- 咬：玩家扣血；鸡直接打，打死了就地吃掉回血
	if _target != null and _bite_cd <= 0.0 and d <= BITE_RANGE and world.visible_from(position, _target.global_position):
		_bite_cd = BITE_CD
		_bite(_target, dir)

	# ---- 走路摆动 + 尾巴/鳍
	_phase += delta * (3.0 + speed)
	var swing := sin(_phase * 2.0) * 0.42
	_leg_l.rotation.x = swing
	_leg_r.rotation.x = -swing
	_body.position.y = absf(sin(_phase * 2.0)) * 0.06
	_body.rotation.z = sin(_phase) * 0.05
	_fin.rotation.z = sin(_phase * 1.6) * 0.12
	if _charge_t <= 0.0 and _windup <= 0.0:
		_body.scale = _body.scale.lerp(Vector3.ONE, minf(1.0, delta * 6.0))
		_body.rotation.x = lerpf(_body.rotation.x, 0.0, minf(1.0, delta * 8.0))


## 绕开喷泉圆柱：直线路径切到圆里时，给一个沿切线方向的转向分量。
## 单纯靠「撞住了再侧滑」是绕不过圆柱的 —— 曲面上每一步步长都还会撞，
## 侧滑又会左右反复抵消，最后就顶在喷泉边上一动不动。
func _avoid_fountain(dir: Vector3, target: Vector3) -> Vector3:
	if world == null or not world.has_method("plaza_center"):
		return dir
	var c: Vector3 = world.plaza_center()
	var R: float = 2.85 + 0.46 * SCALE + 0.30
	var px: float = position.x - c.x
	var pz: float = position.z - c.z
	var pd: float = sqrt(px * px + pz * pz)
	if pd < R:
		# 已经在圈里了（被打飞进来 / 出生在里面）：先径向往外推
		var out := Vector3(px, 0.0, pz) / maxf(pd, 0.001)
		return (out * 1.3 + dir * 0.3).normalized()
	var to := Vector3(target.x - position.x, 0.0, target.z - position.z)
	var L := to.length()
	if L < 0.05:
		return dir
	var u := to / L
	var rel := Vector3(c.x - position.x, 0.0, c.z - position.z)
	var proj: float = rel.dot(u)
	if proj <= 0.0 or proj > L + R:
		return dir                        # 圆不在前进方向上
	var perp: Vector3 = rel - u * maxf(proj, 0.0)
	var perp_len := perp.length()
	if perp_len > R:
		return dir                        # 直线不会撞
	var side: Vector3 = u.cross(Vector3.UP)
	if side.dot(perp) > 0.0:
		side = -side                      # 指向远离圆心的一侧
	var k: float = clampf(1.0 - perp_len / R, 0.0, 1.0)
	return (u * (1.0 - 0.7 * k) + side * (1.4 * k)).normalized()


func _bite(t, dir: Vector3) -> void:
	# 张嘴 + 往前一顿
	var tw := create_tween()
	tw.tween_property(_jaw, "rotation:x", 0.62, 0.07)
	tw.tween_property(_jaw, "rotation:x", JAW_REST, 0.18)
	var forward := position + dir * 0.30
	if not _blocked(forward.x, forward.z):
		position = forward

	if t == player:
		player.hurt(BITE_PLAYER, global_position)
		return
	if t == null or not is_instance_valid(t):
		return
	var was_alive: bool = t.alive
	if host != null and host.has_method("_chicken_hit"):
		# 最后一个参数 by_player=false：Boss 咬死的鸡不算玩家的击杀，不给分也不掉金币
		host._chicken_hit(t, BITE_CHICKEN, dir, true, false, false)
	if was_alive and not t.alive:
		_eat(dir)


## 吃掉刚咬死的鸡：回 10% 上限血，可以超过上限
func _eat(dir: Vector3) -> void:
	var heal: int = int(round(max_hp * EAT_HEAL_PCT))
	hp += heal
	_chew = CHEW_TIME
	_body.position.y = 0.02
	var forward := position + dir * 0.12
	if not _blocked(forward.x, forward.z):
		position = forward
	if host != null and host.has_method("_boss_ate"):
		host._boss_ate(self, heal)
