extends SceneTree
## Reference fixtures independently calculated from THREE row-major rotation products.
const W := preload("res://scripts/weapon_view.gd")
const FIXTURES := [
{"angles":Vector3(-20,35,-25),"basis":Basis(Vector3(-0.537760653222,-0.343942837805,0.769751131320),Vector3(-0.768743731054,0.574925915637,-0.280166499593),Vector3(-0.346188613059,-0.742403876506,-0.573576436351))},
{"angles":Vector3(-135,10,120),"basis":Basis(Vector3(0.247216033081,-0.673766337680,-0.696364240320),Vector3(-0.459890748105,0.550978533711,-0.696364240320),Vector3(0.852868531952,0.492403876506,-0.173648177667))},
{"angles":Vector3(-135,10,6),"basis":Basis(Vector3(-0.716067996710,0.048202374328,-0.696364240320),Vector3(0.690398355797,0.196027944735,-0.696364240320),Vector3(0.102940441036,-0.979412873099,-0.173648177667))},
{"angles":Vector3(-135,10,0),"basis":Basis(Vector3(-0.707106781187,0.122787803969,-0.696364240320),Vector3(0.707106781187,0.122787803969,-0.696364240320),Vector3(0.000000000000,-0.984807753012,-0.173648177667))},
{"angles":Vector3(0,15,-29),"basis":Basis(Vector3(-0.125477962969,-0.226368237430,0.965925826289),Vector3(-0.874619707139,0.484809620246,0.000000000000),Vector3(-0.468290133029,-0.844817763307,-0.258819045103))},
{"angles":Vector3(0,15,29),"basis":Basis(Vector3(0.125477962969,-0.226368237430,0.965925826289),Vector3(-0.874619707139,-0.484809620246,0.000000000000),Vector3(0.468290133029,-0.844817763307,-0.258819045103))},
{"angles":Vector3(0,15,35),"basis":Basis(Vector3(0.148452505550,-0.212012149897,0.965925826289),Vector3(-0.819152044289,-0.573576436351,0.000000000000),Vector3(0.554032293222,-0.791240115236,-0.258819045103))},
{"angles":Vector3(0,15,34),"basis":Basis(Vector3(0.144729773304,-0.214570712883,0.965925826289),Vector3(-0.829037572555,-0.559192903471,0.000000000000),Vector3(0.540138867340,-0.800788802295,-0.258819045103))}
]
const D := preload("res://scripts/knife_editor/document.gd")
var failures:=PackedStringArray()
var worst:=0.0

func _init() -> void:
	call_deferred("_run")

## Independent vector rotations, in the reference viewer's application order.
func _reference_basis(angles: Array) -> Basis:
	var axes: Array[Vector3]=[]
	var yaw:=deg_to_rad(float(angles[0]))
	var pitch:=deg_to_rad(float(angles[1]))
	var roll:=deg_to_rad(float(angles[2]))
	for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
		var v: Vector3=axis
		v=Vector3(v.x,-v.z,v.y) # Rx(90)
		v=Vector3(-v.z,v.y,v.x) # Ry(-90)
		v=Vector3(cos(yaw)*v.x+sin(yaw)*v.z,v.y,-sin(yaw)*v.x+cos(yaw)*v.z)
		v=Vector3(v.x,cos(pitch)*v.y-sin(pitch)*v.z,sin(pitch)*v.y+cos(pitch)*v.z)
		v=Vector3(cos(roll)*v.x-sin(roll)*v.y,sin(roll)*v.x+cos(roll)*v.y,v.z)
		axes.append(v)
	return Basis(axes[0],axes[1],axes[2])

func _reference(data: Dictionary,id: String,time: float) -> Transform3D:
	var frames: Array=data["clips"][id]["frames"]
	var left: Dictionary=frames[0]
	var right: Dictionary=frames[-1]
	if time<=float(left["time"]):right=left
	elif time>=float(right["time"]):left=right
	else:
		for i in frames.size()-1:
			if time<=float(frames[i+1]["time"]):left=frames[i];right=frames[i+1];break
	var u:=0.0
	if left!=right:
		u=(time-float(left["time"]))/float(right["time"]-left["time"])
		match left["easing"]:
			"smooth":u=u*u*(3-2*u)
			"windup":u=1-pow(1-u,3)
			"strike":u=0.55*u*u*(3-2*u)+0.45*(1-pow(1-u,2.4))
			"hold":u=1-pow(1-u,2)
	var rotation:=_reference_basis(left["angles_deg"]).slerp(_reference_basis(right["angles_deg"]),u)
	var grip:=D.v(left["position_mm"]).lerp(D.v(right["position_mm"]),u)*0.001
	var pivot:=W.KNIFE_GRIP_MODEL*float(data["preview"]["scale"])
	return Transform3D(rotation,D.v(data["preview"]["offset_mm"])*0.001+grip+pivot-rotation*pivot)

func _compare(actual: Transform3D,expected: Transform3D,label: String) -> void:
	var error:=actual.origin.distance_to(expected.origin)
	for axis in 3:error=maxf(error,actual.basis[axis].distance_to(expected.basis[axis]))
	worst=maxf(worst,error)
	if error>0.00001:failures.append(label+": pose error "+str(error))

func _run() -> void:
	var data: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(W.MOTION_PATH))
	var message:=D.validate(data)
	if not message.is_empty():failures.append(message)
	if W.motion_document()!=data:failures.append("runtime did not load the authored document")
	for reference in FIXTURES:
		if not W.design_basis(reference["angles"]).is_equal_approx(reference["basis"]):
			failures.append("design rotation differs from independent THREE fixture")
	_compare(W.idle_xform(),_reference(data,"idle",0),"idle")
	var weapon:=W.new()
	root.add_child(weapon)
	weapon.show_weapon("knife");weapon._equip_tween.kill();weapon.set_process(false)
	for kind in 3:
		var id: String=W.MOTION_CLIPS[kind]
		var previous:=W.swing_xform(0,kind)
		for i in 1001:
			var s:=i/1000.0
			var xf:=W.swing_xform(s,kind)
			_compare(xf,_reference(data,id,s*0.4),"%s %.4f"%[id,s])
			var relative:=Transform3D(xf.basis*Basis.from_scale(Vector3.ONE*W.KNIFE_SCALE),xf.origin).affine_inverse()*W.knife_hand_xform(xf)
			if not relative.is_equal_approx(D.hand_transform(data)):failures.append(id+": hand assembly changed");break
			if not xf.basis.is_finite() or absf(xf.basis.determinant()-1)>0.001:failures.append(id+": invalid rotation");break
			if previous.basis.get_rotation_quaternion().angle_to(xf.basis.get_rotation_quaternion())>0.20:failures.append(id+": discontinuous rotation");break
			previous=xf
		# Every authored key, including the added 81.038961ms keys, must survive.
		for frame in data["clips"][id]["frames"]:
			_compare(W.swing_xform(float(frame["time"])/0.4,kind),_reference(data,id,float(frame["time"])),id+" key")
		for i in 61:
			weapon.slash_kind=kind;weapon.swing=i/60.0;weapon._process(0)
			var actual: Transform3D=weapon.arm_motion.transform*weapon.wrist.transform*weapon.holder.transform
			var expected:=_reference(data,id,i/60.0*0.4) if i<60 else _reference(data,"idle",0)
			expected.basis=expected.basis*Basis.from_scale(Vector3.ONE*W.KNIFE_SCALE)
			_compare(actual,expected,id+" live hierarchy")
			if not weapon.model_root.get_node("KnifeHand").transform.is_equal_approx(D.hand_transform(data)):failures.append(id+": live hand differs")
		if absf(W.swing_hit_s(kind)*W.SWING_SEC-float(data["clips"][id]["hit_time"]))>0.000001:failures.append(id+": hit timing changed")
		print("[POSE] ",id," authored keys / independent interpolation / live hierarchy / timing checked")
	weapon.queue_free()
	await process_frame
	await process_frame
	for failure in failures:push_error(failure)
	print("[POSE] maximum pose error ",worst)
	print("[POSE] ","PASS" if failures.is_empty() else "FAIL")
	quit(0 if failures.is_empty() else 1)
