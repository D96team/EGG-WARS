extends SceneTree
## 导出小刀挥砍姿态给 tools/preview_knife_swing.py 用。
## 直接调 WeaponView 的纯函数，preview 不再手抄一份 pose 数学。
## 用法：godot --headless --path . --script tools/dump_knife_swing.gd

const WeaponView := preload("res://scripts/weapon_view.gd")
const S_STEP := 0.025
const OUT := "res://.workbuddy/knife_swing.json"


func _init() -> void:
	var out := {
		"s_step": S_STEP,
		"hand_size": _v3(WeaponView.KNIFE_HAND_SIZE),
		"hand_center": _v3(WeaponView.knife_hand_center_model()),
		"continuous_arm": true,
		"model_basis": _basis(WeaponView.knife_model_basis()),
		"swing_sec": WeaponView.SWING_SEC,
		"windup": WeaponView.SWING_WINDUP,
		"strike": WeaponView.SWING_STRIKE,
		"hold": WeaponView.SWING_HOLD,
		"hit_s": [],
		"scale": WeaponView.KNIFE_SCALE,
		"base_pos": _v3(WeaponView.XFORM["knife"]["pos"]),
		"points": {
			"tip": _v3(WeaponView.KNIFE_TIP_MODEL),
			"tip_edge": _v3(WeaponView.KNIFE_TIP_EDGE_MODEL),
			"tip_spine": _v3(WeaponView.KNIFE_TIP_SPINE_MODEL),
			"base": _v3(WeaponView.KNIFE_BASE_MODEL),
			"base_edge": _v3(WeaponView.KNIFE_BASE_EDGE_MODEL),
			"base_spine": _v3(WeaponView.KNIFE_BASE_SPINE_MODEL),
			"grip": _v3(WeaponView.KNIFE_GRIP_MODEL),
			"wrist": _v3(WeaponView.knife_wrist_model()),
			"trail_inner": _v3(WeaponView.KNIFE_TRAIL_INNER_MODEL),
		},
		"arm": {
			"shoulder": _v3(WeaponView.ARM_SHOULDER),
			"elbow": _v3(WeaponView.ARM_ELBOW),
			"elbow_off": _v3(WeaponView.ARM_ELBOW_OFF),
			"thick": WeaponView.ARM_THICK,
		},
		"trail": {
			"emit0": WeaponView.TRAIL_EMIT0,
			"emit1": WeaponView.TRAIL_EMIT1,
			"emit1_thrust": WeaponView.TRAIL_EMIT1_THRUST,
			"s_step": WeaponView.TRAIL_S_STEP,
			"max_sub": WeaponView.TRAIL_MAX_SUB,
			"life": WeaponView.TRAIL_LIFE,
			"drift": WeaponView.TRAIL_DRIFT,
			"spread": WeaponView.TRAIL_SPREAD,
		},
		"kinds": [],
	}
	var n := int(round(1.0 / S_STEP)) + 1
	for kind in 3:
		var frames: Array = []
		for i in n:
			var s: float = minf(float(i) * S_STEP, 1.0)
			var xf: Transform3D = WeaponView.swing_xform(s, kind)
			frames.append({
				"s": s,
				"basis": _basis(xf.basis),
				"origin": _v3(xf.origin),
				"elbow": _v3(WeaponView.knife_elbow(WeaponView.knife_point(xf, WeaponView.knife_wrist_model()), xf.basis)),
				"hand_basis": _basis(WeaponView.knife_hand_xform(xf).basis),
				"hand_origin": _v3(WeaponView.knife_hand_xform(xf).origin),
			})
		out["kinds"].append(frames)
		out["hit_s"].append(WeaponView.swing_hit_s(kind))
	var f := FileAccess.open(OUT, FileAccess.WRITE)
	if f == null:
		push_error("写不了 %s" % OUT)
		quit(1)
		return
	f.store_string(JSON.stringify(out))
	f.close()
	print("[DUMP] wrote ", OUT)
	quit(0)


func _v3(v: Vector3) -> Array:
	return [v.x, v.y, v.z]


## 按列输出：x / y / z 三个基向量
func _basis(b: Basis) -> Array:
	return [_v3(b.x), _v3(b.y), _v3(b.z)]
