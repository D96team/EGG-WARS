extends RefCounted
const D := preload("res://scripts/knife_editor/document.gd")
const W := preload("res://scripts/weapon_view.gd")

static func run(editor: Control) -> void:
	var failures: Array=[]
	# Run without EGG_WARS_NO_CAPTURE to cover ordinary double-click startup.
	if Input.mouse_mode!=Input.MOUSE_MODE_VISIBLE:failures.append("startup hides or captures editor cursor")
	if not editor.game.no_capture or not editor.game.player.test_lock:
		failures.append("embedded preview did not retain its mouse isolation")
	else:
		editor.game._capture_mouse()
		if Input.mouse_mode!=Input.MOUSE_MODE_VISIBLE:failures.append("preview can recapture editor cursor")
	# Leave the pointer usable even when this regression check fails.
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	var original:=D.defaults()
	if not D.validate(original).is_empty():failures.append("default document invalid")
	var worst:=0.0
	for kind in 3:
		for i in 1001:
			var s:=i/1000.0
			var actual:=D.sample(original,D.IDS[kind+1],s*0.4)
			var expected:=W.swing_xform(s,kind)
			worst=maxf(worst,actual.origin.distance_to(expected.origin))
			for axis in 3:worst=maxf(worst,(actual.basis[axis]-expected.basis[axis]).length())
	if worst>0.00001:failures.append("default/runtime pose mismatch %.9f"%worst)
	print("[EDITOR] maximum default/runtime matrix error ",worst)
	var out:=OS.get_environment("KNIFE_EDITOR_TEST_DIR")
	if out.is_empty():out=OS.get_user_data_dir()+"/editor-test"
	DirAccess.make_dir_recursive_absolute(out)
	var target:=out.path_join("roundtrip.json")
	var message:=D.write_file(target,original)
	if not message.is_empty():failures.append(message)
	var loaded:=D.read_file(target)
	if loaded.has("error"):failures.append(loaded["error"])
	else:
		var pose:=D.sample(loaded["data"],"left_right",0.08)
		if not pose.is_equal_approx(D.sample(original,"left_right",0.08)):failures.append("roundtrip changes pose")
	# Replacing an existing file exercises the Windows atomic-save path.
	message=D.write_file(target,original)
	if not message.is_empty():failures.append("overwrite: "+message)
	var damaged:=original.duplicate(true);damaged["clips"]["thrust"]["hit_time"]=0.2
	if D.validate(damaged).is_empty():failures.append("accepted changed hit time")
	damaged=original.duplicate(true);damaged["clips"]["left_right"]["frames"][2]["time"]=0.0
	if D.validate(damaged).is_empty():failures.append("accepted duplicate frame times")
	damaged=original.duplicate(true);damaged["hand"]["size_mm"][1]=-1.0
	if D.validate(damaged).is_empty():failures.append("accepted negative hand size")
	if editor.game._bag_id(editor.game.slot)!="knife":failures.append("preview HUD is not holding knife")
	if editor.game.is_physics_processing() or editor.weapon.is_processing():failures.append("preview can execute game logic")
	var before: String=editor._fingerprint()
	editor._numeric_edit("pose_pos",0,float(editor._frames()[0]["position_mm"][0])+100.0)
	if editor._fingerprint()==before:failures.append("numeric control did not edit document")
	editor._undo()
	if editor._fingerprint()!=before:failures.append("undo did not restore state")
	editor._redo()
	if editor._fingerprint()==before:failures.append("redo did not restore edit")
	editor._undo();editor._select_clip(1);editor._scrub(0.22)
	var count: int=editor._frames().size();editor._add_key()
	if editor._frames().size()!=count+1:failures.append("add frame failed")
	editor._move_key_time(editor.key_index,0.21)
	if absf(float(editor._frames()[editor.key_index]["time"])-0.21)>0.00001:failures.append("timeline move failed")
	editor._duplicate_key()
	if editor._frames().size()!=count+2:failures.append("duplicate frame failed")
	editor._delete_key()
	if editor._frames().size()!=count+1:failures.append("delete frame failed")
	editor._reset_clip()
	if editor._frames().size()!=count:failures.append("reset clip failed")
	editor.hand_unlock.button_pressed=true;editor._numeric_edit("hand_pos",1,-240.0)
	if float(editor.data["hand"]["position_mm"][1])!=-240.0:failures.append("hand assembly edit failed")
	var fingerprint: String=editor._fingerprint()
	var motion:=InputEventMouseMotion.new();motion.relative=Vector2(15,8);motion.button_mask=MOUSE_BUTTON_MASK_LEFT
	editor._orbit_input(motion)
	if fingerprint!=editor._fingerprint():failures.append("inspection camera changed authoring data")
	editor.edit_target=1
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;press.position=editor.fp_image.size*0.5
	editor._fp_input(press);editor._fp_input(motion);press.pressed=false;editor._fp_input(press)
	if fingerprint==editor._fingerprint():failures.append("preview drag did not edit document")
	fingerprint=editor._fingerprint();press.button_index=MOUSE_BUTTON_RIGHT;press.pressed=true;editor._fp_input(press);editor._fp_input(motion);press.pressed=false;editor._fp_input(press)
	if fingerprint!=editor._fingerprint():failures.append("overall-position mode unexpectedly rotated a keyframe")
	editor._select_key(editor._frames().size()-1);count=editor._frames().size();editor._duplicate_key()
	if editor._frames().size()!=count+1:failures.append("cannot duplicate last keyframe")
	var bad_path:=out.path_join("broken.json")
	var file:=FileAccess.open(bad_path,FileAccess.WRITE);file.store_string("{ broken json");file.close()
	fingerprint=editor._fingerprint();editor.dialog_action="open";editor._file_selected(bad_path)
	if fingerprint!=editor._fingerprint():failures.append("bad import destroyed current document")
	editor.error_dialog.hide()
	# Save a clean default example and leave the visible UI at the current default pose.
	editor.data=original.duplicate(true);editor.clip="idle";editor.key_index=0;editor.cursor=0;editor.playing=false;editor.path="";editor.saved_fingerprint=editor._fingerprint();editor.undo_stack.clear();editor.redo_stack.clear();editor.hand_unlock.button_pressed=false;editor.edit_target=0;editor.target_picker.select(0);editor.orbit_yaw=0;editor.orbit_pitch=0.1;editor._update_orbit();editor._refresh();editor._update_preview()
	editor._set_status("准备好了：左拖移动，右拖旋转；选择攻击动作后编辑时间轴。")
	D.write_file(out.path_join("小刀动作示例.json"),original)
	for i in 5:await editor.get_tree().process_frame
	if Input.mouse_mode!=Input.MOUSE_MODE_VISIBLE:failures.append("cursor hidden after editor interactions")
	if DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		editor.get_viewport().get_texture().get_image().save_png(out.path_join("editor-ui.png"))
		var image: Image=editor.fp_view.get_texture().get_image()
		image.save_png(out.path_join("editor-first-person.png"))
	editor._select_clip(1);editor._select_key(2)
	if DisplayServer.get_name()!="headless":
		for i in 2:await editor.get_tree().process_frame
		await RenderingServer.frame_post_draw
		editor.get_viewport().get_texture().get_image().save_png(out.path_join("editor-timeline.png"))
	var report:={"failures":failures,"max_default_matrix_error":worst,"status":"PASS" if failures.is_empty() else "FAIL"}
	var report_file:=FileAccess.open(out.path_join("report.json"),FileAccess.WRITE);report_file.store_string(JSON.stringify(report,"\t"));report_file.close()
	for failure in failures:push_error(str(failure))
	print("[EDITOR] ",report["status"])
	await editor._shutdown(0 if failures.is_empty() else 1)
