extends RefCounted
## Shared math for the runtime and authoring tool. All position arguments are metres.
static func euler_basis(angles: Vector3) -> Basis:
	var d := angles * PI / 180.0
	return Basis(Vector3.BACK,d.z)*Basis(Vector3.RIGHT,d.y)*Basis(Vector3.UP,d.x)

static func stand_basis() -> Basis:
	return Basis(Vector3.UP,-PI/2.0)*Basis(Vector3.RIGHT,PI/2.0)

static func design_basis(angles: Vector3) -> Basis:
	return euler_basis(angles)*stand_basis()

static func design_angles(rotation_basis: Basis) -> Vector3:
	var e := (rotation_basis*stand_basis().inverse()).get_euler(EULER_ORDER_ZXY)*180.0/PI
	return Vector3(e.y,e.x,e.z)

static func interpolate_rotation(a: Basis,b: Basis,u: float) -> Basis:
	return Basis(a.get_rotation_quaternion().slerp(b.get_rotation_quaternion(),u))

static func compose(rotation_basis: Basis,grip: Vector3,base: Vector3,pivot: Vector3) -> Transform3D:
	return Transform3D(rotation_basis,base+grip+(pivot-rotation_basis*pivot))

static func vector(value: Array) -> Vector3:
	return Vector3(float(value[0]),float(value[1]),float(value[2]))

## Editor and runtime sample the same arbitrary keyframe times and outgoing curves.
static func sample_params(data: Dictionary,clip: String,time: float) -> Dictionary:
	var frames: Array=data["clips"][clip]["frames"]
	var left: Dictionary=frames[0]
	var right: Dictionary=frames[-1]
	if time<=float(left["time"]):right=left
	elif time>=float(right["time"]):left=right
	else:
		for i in frames.size()-1:
			if time<=float(frames[i+1]["time"]):
				left=frames[i];right=frames[i+1];break
	var u:=0.0
	if left!=right:
		u=ease_curve(left["easing"],(time-float(left["time"]))/maxf(0.00001,float(right["time"])-float(left["time"])))
	return {"rot":interpolate_rotation(design_basis(vector(left["angles_deg"])),design_basis(vector(right["angles_deg"])),u),
		"grip":vector(left["position_mm"]).lerp(vector(right["position_mm"]),u)*0.001}

static func sample_motion(data: Dictionary,clip: String,time: float,model_pivot: Vector3) -> Transform3D:
	var pose:=sample_params(data,clip,time)
	return compose(pose["rot"],pose["grip"],vector(data["preview"]["offset_mm"])*0.001,model_pivot*float(data["preview"]["scale"]))

static func ease_curve(mode: String,u: float) -> float:
	u=clampf(u,0.0,1.0)
	match mode:
		"smooth": return u*u*(3.0-2.0*u)
		"windup": return 1.0-pow(1.0-u,3.0)
		"strike": return lerpf(u*u*(3.0-2.0*u),1.0-pow(1.0-u,2.4),0.45)
		"hold": return 1.0-(1.0-u)*(1.0-u)
	return u
