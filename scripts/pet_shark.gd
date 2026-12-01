extends Node3D
## 宠物鲨鱼鸡 —— 从「宠物鲨鱼蛋」里孵出来的小家伙，替玩家打鸡。
##
## 和敌对 Boss 是同一套模型（shark_chicken.gd 的网格），但：
##   · 体型 0.58：满高 1.68 m × 0.58 ≈ 0.97 m，正好是普通鸡（1.31 m）的四分之三
##   · 站玩家这边：自动扑最近的鸡，一口 13 伤 —— 25 血的普通鸡两口一只
##   · 一秒三下（ATK_INTERVAL = 1/3 秒），比玩家的刀快得多，但只打鸡不打别的
##   · 不会受伤、不会被 Boss 当目标（它是玩家的召唤兽，玩家还得护着它，太累）
## 脖子上一圈青色项圈 + 脚下一圈青光，和敌人一眼分得清。

signal dismissed(pet)

const Shark := preload("res://scripts/shark_chicken.gd")

# ---------------------------------------------------------------- 数值
const SCALE := 0.58            # ≈ 普通鸡的四分之三
const SPEED := 5.35            # 略高于玩家走路 5.15：跟得上，又不至于冲在前面
const AGGRO := 15.0            # 多远之内主动扑鸡
const LUNGE_RANGE := 2.05      # 够得着的距离（乘以体型）
const ATK_PER_SEC := 3.0       # 一秒三下
const ATK_INTERVAL := 1.0 / 3.0
const ATK_DMG := 13            # 25 血普通鸡：两口（13 + 13）刚好打死
const FOLLOW_STOP := 2.4       # 离玩家这么近就不再挤过去
const FOLLOW_RUN := 6.0        # 超过这个距离开始小跑（视觉上更急）
const TELEPORT_AT := 34.0      # 掉队太远（被门卡住/玩家跑太快）直接瞬移回玩家身后

var world: Node3D
var player: Node3D
var host: Node                # main.gd：借它的 _pet_bite() 结算伤害

var alive := true
var _bite_cd := 0.0
var _phase := 0.0
var _yaw_target := 0.0
var _stuck := 0.0
var _slide := 1.0
var _chew := 0.0
var _target = null
var _snap := 0.0

var _body: Node3D
var _jaw: Node3D
var _fin: Node3D
var _tail: Node3D
var _leg_l: Node3D
var _leg_r: Node3D
var _ring: MeshInstance3D


func setup(p_world: Node3D, p_player: Node3D, p_host: Node) -> void:
	Shark.ensure_assets()
	world = p_world
	player = p_player
	host = p_host
	scale = Vector3.ONE * SCALE

	_body = Node3D.new()
	add_child(_body)

	var bm := MeshInstance3D.new()
	bm.mesh = Shark._mesh["body"]
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_body.add_child(bm)

	var head := Node3D.new()
	head.position = Vector3(0, 1.22, 0.40)
	_body.add_child(head)
	var hm := MeshInstance3D.new()
	hm.mesh = Shark._mesh["head"]
	hm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	head.add_child(hm)

	_jaw = Node3D.new()
	_jaw.position = Vector3(0, -0.30, 0.24)
	_jaw.rotation.x = Shark.JAW_REST
	head.add_child(_jaw)
	var jm := MeshInstance3D.new()
	jm.mesh = Shark._mesh["jaw"]
	jm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_jaw.add_child(jm)

	_fin = Node3D.new()
	_fin.position = Vector3(0, 1.24, -0.16)
	_body.add_child(_fin)
	var fm := MeshInstance3D.new()
	fm.mesh = Shark._mesh["fin"]
	fm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_fin.add_child(fm)

	_tail = Node3D.new()
	_tail.position = Vector3(0, 1.06, -1.02)
	_body.add_child(_tail)
	var tm := MeshInstance3D.new()
	tm.mesh = Shark._mesh["tail"]
	tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_tail.add_child(tm)

	_leg_l = Node3D.new()
	_leg_l.position = Vector3(-0.22, 0.56, -0.18)
	add_child(_leg_l)
	var lm := MeshInstance3D.new()
	lm.mesh = Shark._mesh["leg"]
	_leg_l.add_child(lm)

	_leg_r = Node3D.new()
	_leg_r.position = Vector3(0.22, 0.56, -0.18)
	add_child(_leg_r)
	var rm := MeshInstance3D.new()
	rm.mesh = Shark._mesh["leg"]
	_leg_r.add_child(rm)

	_add_collar(head)
	_add_ground_ring()

	# 出场：从蛋里蹦出来，弹一下
	_body.scale = Vector3(0.2, 0.2, 0.2)
	var tw := create_tween()
	tw.tween_property(_body, "scale", Vector3.ONE, 0.42).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## 青色项圈：套在脖子上，一眼看出「这只是自己人」
func _add_collar(head: Node3D) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.30, 0.92, 0.82)
	m.emission_enabled = true
	m.emission = Color(0.10, 0.55, 0.48)
	m.emission_energy_multiplier = 0.7
	var mi := MeshInstance3D.new()
	mi.mesh = Shark.Art.build_voxel_mesh([
		{"c": Vector3(0, -0.30, -0.02), "s": Vector3(0.50, 0.10, 0.50), "m": m},
	])
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head.add_child(mi)


## 脚下的一圈青光：宠物在鸡群里也能被一眼认出来
func _add_ground_ring() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	m.disable_receive_shadows = true
	m.albedo_color = Color(0.30, 0.95, 0.85, 0.34)
	var tm := TorusMesh.new()
	tm.inner_radius = 0.42
	tm.outer_radius = 0.56
	tm.rings = 18
	tm.ring_segments = 8
	_ring = MeshInstance3D.new()
	_ring.mesh = tm
	_ring.material_override = m
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
	_ring.scale = Vector3.ONE / SCALE          # 抵掉整体缩放，地面上还是 0.5 米左右一圈
	_ring.position = Vector3(0.0, 0.03 / SCALE, 0.0)
	add_child(_ring)


# ---------------------------------------------------------------- 碰撞
func _blocked(x: float, z: float) -> bool:
	var r := 0.34 * SCALE
	for ox: float in [-r, 0.0, r]:
		for oz: float in [-r, 0.0, r]:
			if ox == 0.0 and oz == 0.0:
				continue
			if world.point_solid(Vector3(x + ox, 0.0, z + oz)):
				return true
	# 喷泉是圆柱，网格上是空地 —— 不拦一下会直接蹚水
	if world.has_method("plaza_center"):
		var c: Vector3 = world.plaza_center()
		var dx: float = x - c.x
		var dz: float = z - c.z
		var R: float = 2.85 + r
		if dx * dx + dz * dz < R * R:
			return true
	return false


func _reposition_near_player() -> void:
	# 玩家身后 1.6 米（basis.z 是背后方向）
	var back: Vector3 = player.global_position + player.global_transform.basis.z * 1.6
	position = Vector3(back.x, 0.0, back.z)
	if _blocked(position.x, position.z):
		var c: Vector2i = world.world_to_cell(position)
		for dz in range(-2, 3):
			for dx in range(-2, 3):
				var p: Vector3 = world.cell_center(c.x + dx, c.y + dz)
				if not _blocked(p.x, p.z):
					position = Vector3(p.x, 0.0, p.z)
					return


# ---------------------------------------------------------------- 目标
func _nearest_chicken():
	var best = null
	var best_d := AGGRO * AGGRO
	var list: Array = []
	if host != null:
		var got = host.get("chickens")
		if got is Array:
			list = got
	for c in list:
		if not is_instance_valid(c) or not c.alive:
			continue
		var d: float = position.distance_squared_to(c.position)
		if d < best_d:
			best_d = d
			best = c
	return best


# ---------------------------------------------------------------- 每帧
func tick(delta: float) -> void:
	if not alive:
		return
	_bite_cd = maxf(0.0, _bite_cd - delta)
	_snap = maxf(0.0, _snap - delta)
	_jaw.rotation.x = Shark.JAW_REST + (0.0 if _snap <= 0.0 else sin(_snap * 58.0) * 0.42)

	# 待机时下颚轻轻开合，像在喘气
	if _snap <= 0.0:
		_jaw.rotation.x = Shark.JAW_REST + sin(_phase * 2.4) * 0.05

	if _chew > 0.0:
		_chew -= delta
		_body.position.y = absf(sin(_chew * 14.0)) * 0.04

	_target = _nearest_chicken()

	var ppos: Vector3 = player.global_position
	var to_p := Vector3(ppos.x - position.x, 0.0, ppos.z - position.z)
	var d_p := to_p.length()
	if d_p > TELEPORT_AT:
		_reposition_near_player()
		d_p = 1.0

	var dir := Vector3.ZERO
	var speed := SPEED
	var chasing := false

	if _target != null:
		var tp: Vector3 = _target.position
		var to := Vector3(tp.x - position.x, 0.0, tp.z - position.z)
		var dt := to.length()
		var reach: float = LUNGE_RANGE * (1.0 + 0.55 * float(_target.scale.x))
		if dt > 0.01:
			dir = to / dt
		chasing = true
		# 太远看不见就走流场，不然会顶在暗巷拐角的墙上
		if dt > 7.0 and not world.visible_from(position, tp):
			var fd: Vector3 = world.flow_dir(position)
			if fd.length() > 0.01:
				dir = fd
		if dt <= reach and _bite_cd <= 0.0 and world.visible_from(position, tp):
			# 够得着 + 中间没隔墙才下口：否则隔着石墙也能咬死隔壁房的鸡
			_bite(_target, dir)
			dir = Vector3.ZERO
	else:
		# 没鸡可打就跟着玩家，别挡在正前方
		if d_p > FOLLOW_STOP:
			dir = to_p / maxf(d_p, 0.001)
			if d_p > FOLLOW_RUN:
				speed = SPEED * 1.12

	var moved := false
	if dir.length() > 0.01:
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
		if _stuck > 0.4:
			# 卡住了：沿墙侧着蹭，横向绕出去
			var side := Vector3(-dir.z, 0.0, dir.x) * _slide
			var sx := position.x + side.x * speed * delta
			if not _blocked(sx, position.z):
				position.x = sx
			var sz := position.z + side.z * speed * delta
			if not _blocked(position.x, sz):
				position.z = sz
			if _stuck > 1.2:
				_slide = -_slide
				_stuck = 0.2
			if _stuck > 2.6:
				_reposition_near_player()
				_stuck = 0.0

		_yaw_target = atan2(dir.x, dir.z)
	elif _target != null:
		var tp2: Vector3 = _target.position
		var t2 := Vector2(tp2.x - position.x, tp2.z - position.z)
		if t2.length() > 0.05:
			_yaw_target = atan2(t2.x, t2.y)

	# 朝向平滑
	var diff := _yaw_target - rotation.y
	while diff > PI:
		diff -= TAU
	while diff < -PI:
		diff += TAU
	rotation.y += diff * minf(1.0, delta * 9.0)

	# 走路摆动 / 鳍尾
	_phase += delta * (3.0 + (speed if moved else 0.0))
	var swing := sin(_phase * 2.0) * 0.45
	_leg_l.rotation.x = swing
	_leg_r.rotation.x = -swing
	if _chew <= 0.0:
		_body.position.y = absf(sin(_phase * 2.0)) * 0.05 if moved else lerpf(_body.position.y, 0.0, delta * 8.0)
	_body.rotation.z = sin(_phase) * 0.06
	_fin.rotation.z = sin(_phase * 1.7) * 0.16
	_tail.rotation.y = sin(_phase * 1.3) * 0.28
	if _ring != null:
		_ring.rotation.y += delta * 1.4


## 咬一口：伤害交给 main 结算（击杀算玩家的分和金币），这里只管表现
func _bite(c, dir: Vector3) -> void:
	_bite_cd = ATK_INTERVAL
	_snap = 0.16
	var forward := position + dir * 0.16
	if not _blocked(forward.x, forward.z):
		position = forward
	if host != null and host.has_method("_pet_bite"):
		host._pet_bite(c, ATK_DMG, dir)
