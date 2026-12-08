extends RefCounted
const W := preload("res://scripts/weapon_view.gd")
const M := preload("res://scripts/knife_pose_math.gd")
const IDS := ["idle","left_right","right_left","thrust"]
const MIN_GAP := 0.0001
const MODES := ["linear","smooth","windup","strike","hold"]

static func v(a: Array) -> Vector3:
	return Vector3(float(a[0]),float(a[1]),float(a[2]))

static func a(value: Vector3) -> Array:
	return [value.x,value.y,value.z]

static func defaults() -> Dictionary:
	return W.motion_document().duplicate(true)

static func frame_pose(frame: Dictionary) -> Dictionary:
	return {"position":v(frame["position_mm"])*0.001,"basis":M.design_basis(v(frame["angles_deg"]))}

static func sample(data: Dictionary,clip: String,time: float) -> Transform3D:
	return M.sample_motion(data,clip,time,W.KNIFE_GRIP_MODEL)

static func hand_transform(data: Dictionary) -> Transform3D:
	return Transform3D(M.euler_basis(v(data["hand"]["angles_deg"])),v(data["hand"]["position_mm"])*0.001)

static func vector_ok(value: Variant,positive:=false) -> bool:
	if not value is Array or value.size()!=3: return false
	for n in value:
		if not (n is float or n is int) or not is_finite(float(n)): return false
		if positive and float(n)<=0.0: return false
	return true

static func validate(data: Variant) -> String:
	if not data is Dictionary: return "文件内容必须是 JSON 对象。"
	if data.get("schema_version")!=1: return "不支持的文件版本。"
	if data.get("units")!=defaults()["units"] or data.get("coordinates")!=defaults()["coordinates"]: return "文件单位或坐标定义不一致。"
	if data.get("rotation_order")!=defaults()["rotation_order"]: return "坐标或旋转顺序与本编辑器不一致。"
	var preview: Variant=data.get("preview")
	var hand: Variant=data.get("hand")
	if not preview is Dictionary or not vector_ok(preview.get("offset_mm")): return "整体位置数据缺失或无效。"
	if not (preview.get("scale") is float or preview.get("scale") is int) or absf(float(preview["scale"])-W.KNIFE_SCALE)>0.00001: return "模型缩放必须保持 0.78。"
	if not (preview.get("fov") is float or preview.get("fov") is int) or absf(float(preview["fov"])-76)>0.001: return "预览视角必须保持游戏的 76°。"
	if not (preview.get("aspect") is float or preview.get("aspect") is int) or absf(float(preview["aspect"])-16.0/9.0)>0.00001: return "第一人称预览比例必须保持 16:9。"
	if not hand is Dictionary or not vector_ok(hand.get("position_mm")) or not vector_ok(hand.get("angles_deg")) or not vector_ok(hand.get("size_mm"),true): return "手臂装配数据缺失或无效。"
	if hand.get("rotation_order")!="Rz(roll)*Rx(pitch)*Ry(yaw)": return "手臂局部旋转顺序不一致。"
	var clips: Variant=data.get("clips")
	if not clips is Dictionary: return "缺少动作数据。"
	for id in IDS:
		var clip: Variant=clips.get(id)
		if not clip is Dictionary: return "缺少动作："+id
		var idle: bool=id=="idle"
		if not (clip.get("duration") is float or clip.get("duration") is int): return "动作时长无效。"
		if absf(float(clip["duration"])-(0.0 if idle else 0.4))>0.00001: return "攻击总时长固定为 0.40 秒。"
		var expected: float=-1.0 if idle else [0.08096,0.08096,0.08768][IDS.find(id)-1]
		if not (clip.get("hit_time") is float or clip.get("hit_time") is int) or absf(float(clip["hit_time"])-expected)>0.00001: return "命中时刻已改变。"
		var frames: Variant=clip.get("frames")
		if not frames is Array or frames.size()<(1 if idle else 2) or frames.size()>256: return "关键帧数量无效。"
		if idle and frames.size()!=1: return "待机仅包含一个静态姿态。"
		var previous: float=-1.0
		for f in frames:
			if not f is Dictionary or not (f.get("time") is float or f.get("time") is int): return "关键帧时间无效。"
			var t:=float(f["time"])
			if not is_finite(t) or t<0 or t>float(clip["duration"])+0.00001 or (previous>=0.0 and t-previous<MIN_GAP-0.000001): return "关键帧时间必须递增且位于动作范围内。"
			previous=t
			if not vector_ok(f.get("position_mm")) or not vector_ok(f.get("angles_deg")): return "关键帧位置或角度无效。"
			if not f.get("easing") in MODES: return "不支持的过渡曲线。"
		if absf(float(frames[0]["time"]))>0.00001 or absf(float(frames[-1]["time"])-float(clip["duration"]))>0.00001: return "动作必须保留起始和结束关键帧。"
	return ""

static func read_file(path: String) -> Dictionary:
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null: return {"error":"无法打开文件："+error_string(FileAccess.get_open_error())}
	var parser:=JSON.new()
	if parser.parse(file.get_as_text())!=OK: return {"error":"JSON 格式错误，第 %d 行：%s"%[parser.get_error_line(),parser.get_error_message()]}
	var message:=validate(parser.data)
	if not message.is_empty(): return {"error":message}
	return {"data":parser.data}

static func write_file(path: String,data: Dictionary) -> String:
	var message:=validate(data)
	if not message.is_empty(): return message
	var temp:=path+".tmp"
	var file:=FileAccess.open(temp,FileAccess.WRITE)
	if file==null: return "无法保存："+error_string(FileAccess.get_open_error())
	file.store_string(JSON.stringify(data,"\t"));file.flush();file.close()
	var result:=DirAccess.rename_absolute(temp,path)
	return "" if result==OK else "无法替换文件："+error_string(result)
