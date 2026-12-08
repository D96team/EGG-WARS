extends Control
const D := preload("res://scripts/knife_editor/document.gd")
const W := preload("res://scripts/weapon_view.gd")
const M := preload("res://scripts/knife_pose_math.gd")
const Timeline := preload("res://scripts/knife_editor/timeline.gd")
const NAMES := ["待机","左 → 右","右 → 左","前刺"]
var data: Dictionary=D.defaults()
var baseline: Dictionary=data.duplicate(true)
var clip:="idle"
var key_index:=0
var cursor:=0.0
var playing:=false
var speed:=1.0
var looped:=true
var refreshing:=false
var path:=""
var saved_fingerprint:=""
var undo_stack: Array=[]
var redo_stack: Array=[]
var last_edit:=""
var last_edit_ms:=0
var ready_for_preview:=false
var pending_operation:=""
var dialog_action:=""
var orbit_yaw:=0.0
var orbit_pitch:=0.1
var orbit_distance:=0.85
var dragging:=false
var drag_button:=0
var edit_target:=0
var game: Node3D
var weapon: Node3D
var inspect_weapon: Node3D
var inspect_camera: Camera3D
var fp_view: SubViewport
var model_view: SubViewport
var fp_image: TextureRect
var model_image: TextureRect
var status: Label
var selection_label: Label
var time_label: Label
var clip_picker: OptionButton
var target_picker: OptionButton
var key_list: ItemList
var timeline: Control
var play_button: Button
var undo_button: Button
var redo_button: Button
var delete_button: Button
var fields: Dictionary={}
var easing: OptionButton
var key_time: SpinBox
var hand_unlock: CheckBox
var file_dialog: FileDialog
var confirmation: ConfirmationDialog
var error_dialog: AcceptDialog

func _ready() -> void:
	get_tree().auto_accept_quit=false
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	DisplayServer.window_set_min_size(Vector2i(1100,760))
	var theme:=Theme.new()
	theme.default_font=preload("res://scripts/ui/ui_fonts.gd").get_font(550)
	theme.default_font_size=16
	for type in ["Label","Button","CheckBox","OptionButton","LineEdit","SpinBox","ItemList"]:
		theme.set_color("font_color",type,Color("e5eaf1"))
		theme.set_color("font_disabled_color",type,Color("7f8998"))
	for style in ["normal","hover","pressed","disabled","focus"]:
		var button_style:=StyleBoxFlat.new()
		button_style.bg_color={"normal":Color("2b3441"),"hover":Color("3e4d62"),"pressed":Color("506581"),"disabled":Color("222731"),"focus":Color(0,0,0,0)}[style]
		button_style.set_corner_radius_all(4)
		button_style.set_border_width_all(1)
		button_style.border_color=Color("c99d56") if style=="focus" else Color("465264")
		button_style.content_margin_left=10;button_style.content_margin_right=10;button_style.content_margin_top=6;button_style.content_margin_bottom=6
		for type in ["Button","OptionButton"]:theme.set_stylebox(style,type,button_style)
	var input_style:=StyleBoxFlat.new();input_style.bg_color=Color("202630");input_style.set_border_width_all(1);input_style.border_color=Color("465264");input_style.content_margin_left=6;input_style.content_margin_right=6;input_style.content_margin_top=4;input_style.content_margin_bottom=4
	theme.set_stylebox("normal","LineEdit",input_style)
	var panel:=StyleBoxFlat.new()
	panel.bg_color=Color("252a32")
	panel.content_margin_left=10;panel.content_margin_right=10;panel.content_margin_top=8;panel.content_margin_bottom=8
	theme.set_stylebox("panel","Panel",panel)
	self.theme=theme
	saved_fingerprint=_fingerprint()
	_build_ui()
	_refresh()
	await _setup_preview()
	ready_for_preview=true
	_update_preview()
	_set_status("已载入当前游戏动作。左拖移动，右拖旋转；保存 JSON 后发给我即可。")
	if "--editor-self-test" in OS.get_cmdline_user_args():
		await _self_test()
	elif "--editor-screenshot" in OS.get_cmdline_user_args():
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("res://build/knife-editor-ui.png")
		await _shutdown(0)

func _button(row: Node,text: String,action: Callable) -> Button:
	var button:=Button.new();button.text=text;button.pressed.connect(action);row.add_child(button);return button

func _label(parent: Node,text: String) -> Label:
	var label:=Label.new();label.text=text;parent.add_child(label);return label

func _section(parent: Node,text: String) -> void:
	var label:=_label(parent,text);label.add_theme_color_override("font_color",Color("e7bf78"))
	parent.add_child(HSeparator.new())

func _build_ui() -> void:
	var background:=ColorRect.new();background.color=Color("171b22");background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);add_child(background)
	var margin:=MarginContainer.new();margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,12)
	add_child(margin)
	var all:=VBoxContainer.new();all.add_theme_constant_override("separation",10);margin.add_child(all)
	var toolbar:=HBoxContainer.new();all.add_child(toolbar)
	_label(toolbar,"小刀动作编辑器")
	_button(toolbar,"打开",func():_request_operation("open"))
	_button(toolbar,"保存",_save)
	_button(toolbar,"另存 / 导出",func():_choose_file("save"))
	_button(toolbar,"截图",func():_choose_file("screenshot"))
	undo_button=_button(toolbar,"撤销",_undo)
	redo_button=_button(toolbar,"重做",_redo)
	_button(toolbar,"恢复此动作",_reset_clip)
	clip_picker=OptionButton.new()
	for name in NAMES: clip_picker.add_item(name)
	toolbar.add_child(clip_picker)
	clip_picker.item_selected.connect(_select_clip)
	var split:=HSplitContainer.new();split.size_flags_vertical=Control.SIZE_EXPAND_FILL;split.split_offset=1070;all.add_child(split)
	var left:=VBoxContainer.new();left.size_flags_horizontal=Control.SIZE_EXPAND_FILL;split.add_child(left)
	_label(left,"第一人称预览 · 与游戏共用模型、76° FOV 与姿态数学")
	fp_view=SubViewport.new();fp_view.size=Vector2i(1280,720);fp_view.own_world_3d=true;fp_view.gui_disable_input=true;fp_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(fp_view)
	fp_image=TextureRect.new();fp_image.texture=fp_view.get_texture();fp_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;fp_image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;fp_image.custom_minimum_size=Vector2(500,280);fp_image.size_flags_vertical=Control.SIZE_EXPAND_FILL;left.add_child(fp_image)
	fp_image.gui_input.connect(_fp_input)
	var playback:=HBoxContainer.new();left.add_child(playback)
	play_button=_button(playback,"播放",_toggle_play)
	_button(playback,"前一帧",func():_scrub(cursor-1.0/60.0))
	_button(playback,"后一帧",func():_scrub(cursor+1.0/60.0))
	var repeat:=CheckBox.new();repeat.text="循环";repeat.button_pressed=true;repeat.toggled.connect(func(on: bool):looped=on);playback.add_child(repeat)
	var rate:=OptionButton.new()
	for text in ["0.25×","0.5×","1×","2×"]: rate.add_item(text)
	rate.select(2);rate.item_selected.connect(func(i: int):speed=[0.25,0.5,1.0,2.0][i]);playback.add_child(rate)
	time_label=_label(playback,"")
	timeline=Timeline.new();left.add_child(timeline)
	timeline.scrubbed.connect(_scrub)
	timeline.selected.connect(_select_key)
	timeline.drag_started.connect(func():_record("timeline",true))
	timeline.moved.connect(_move_key_time)
	var bottom:=HBoxContainer.new();bottom.custom_minimum_size.y=195;left.add_child(bottom)
	var keys:=VBoxContainer.new();keys.size_flags_horizontal=Control.SIZE_EXPAND_FILL;bottom.add_child(keys)
	var actions:=HBoxContainer.new();keys.add_child(actions)
	_button(actions,"添加关键帧",_add_key)
	_button(actions,"复制关键帧",_duplicate_key)
	delete_button=_button(actions,"删除",_delete_key)
	key_list=ItemList.new();key_list.custom_minimum_size=Vector2(220,145);key_list.size_flags_vertical=Control.SIZE_EXPAND_FILL;keys.add_child(key_list);key_list.item_selected.connect(_select_key)
	var inspect_box:=VBoxContainer.new();inspect_box.custom_minimum_size.x=300;bottom.add_child(inspect_box)
	var inspect_header:=HBoxContainer.new();inspect_box.add_child(inspect_header)
	_label(inspect_header,"模型观察 · 左拖 / 滚轮")
	_button(inspect_header,"归位",_reset_orbit)
	model_view=SubViewport.new();model_view.size=Vector2i(640,400);model_view.own_world_3d=true;model_view.gui_disable_input=true;model_view.render_target_update_mode=SubViewport.UPDATE_ALWAYS;add_child(model_view)
	model_image=TextureRect.new();model_image.texture=model_view.get_texture();model_image.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;model_image.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;model_image.custom_minimum_size=Vector2(300,160);model_image.size_flags_vertical=Control.SIZE_EXPAND_FILL;inspect_box.add_child(model_image);model_image.gui_input.connect(_orbit_input)
	var scroll:=ScrollContainer.new();scroll.custom_minimum_size.x=365;split.add_child(scroll)
	var inspector:=VBoxContainer.new();inspector.size_flags_horizontal=Control.SIZE_EXPAND_FILL;inspector.custom_minimum_size.x=340;scroll.add_child(inspector)
	_section(inspector,"选中关键帧")
	selection_label=_label(inspector,"")
	key_time=_spin_row(inspector,"时间（ms）",0,400,0.1)
	key_time.value_changed.connect(func(value: float):
		if not refreshing: _record("time");_set_key_time(value/1000.0);_refresh())
	easing=OptionButton.new()
	for text in ["线性","平滑","当前起手曲线","当前劈砍曲线","当前随势曲线"]: easing.add_item(text)
	inspector.add_child(easing);easing.item_selected.connect(func(i: int):
		if not refreshing: _record("easing");_frames()[key_index]["easing"]=D.MODES[i];_changed())
	_vector_fields(inspector,"pose_pos","姿态位置（mm）",-3000,3000,0.5)
	_vector_fields(inspector,"pose_rot","姿态角度（°）",-1080,1080,0.5,["YAW","PITCH","ROLL"])
	_section(inspector,"鼠标编辑目标")
	target_picker=OptionButton.new()
	for text in ["选中关键姿态","整体构图位置","手臂局部装配"]:target_picker.add_item(text)
	inspector.add_child(target_picker);target_picker.item_selected.connect(func(i: int):edit_target=i)
	var hints:=_label(inspector,"左拖：平移　Ctrl+左拖：前后\n右拖：偏航/俯仰　Shift+右拖：滚转\n旋转走最短路径；绕大圈请添加中间帧。")
	hints.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	_section(inspector,"整套手刀构图")
	_vector_fields(inspector,"overall","全动作共用位置（mm）",-3000,3000,0.5)
	_section(inspector,"手臂相对刀的装配")
	hand_unlock=CheckBox.new();hand_unlock.text="解锁手臂独立编辑";inspector.add_child(hand_unlock);hand_unlock.toggled.connect(func(_on: bool):_refresh())
	_vector_fields(inspector,"hand_pos","局部位置（mm）",-3000,3000,0.5)
	_vector_fields(inspector,"hand_rot","局部角度（°，不含摆正）",-1080,1080,0.5,["YAW","PITCH","ROLL"])
	_vector_fields(inspector,"hand_size","长方体尺寸（mm）",1,1000,0.5)
	var fixed:=_label(inspector,"战斗时序锁定：总长 400ms\n命中：80.96 / 80.96 / 87.68ms\n观察相机不会改变动作。\nJSON 导出不会自动修改游戏。")
	fixed.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	status=_label(all,"");status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	file_dialog=FileDialog.new();file_dialog.access=FileDialog.ACCESS_FILESYSTEM;file_dialog.use_native_dialog=true;file_dialog.size=Vector2i(900,600);file_dialog.file_selected.connect(_file_selected);file_dialog.canceled.connect(func():pending_operation="");add_child(file_dialog)
	confirmation=ConfirmationDialog.new();confirmation.title="有未保存的修改";confirmation.dialog_text="是否先保存当前动作文件？";confirmation.ok_button_text="保存后继续";confirmation.cancel_button_text="取消";confirmation.add_button("不保存",false,"discard");confirmation.confirmed.connect(_save);confirmation.custom_action.connect(func(_action: String):_continue_operation());confirmation.canceled.connect(func():pending_operation="");add_child(confirmation)
	error_dialog=AcceptDialog.new();error_dialog.title="无法完成操作";add_child(error_dialog)

func _spin_row(parent: Node,caption: String,low: float,high: float,step: float) -> SpinBox:
	var row:=HBoxContainer.new();parent.add_child(row)
	var label:=_label(row,caption);label.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var spin:=SpinBox.new();spin.min_value=low;spin.max_value=high;spin.step=step;spin.allow_greater=true;spin.allow_lesser=low<0;spin.custom_minimum_size.x=135;row.add_child(spin);return spin

func _vector_fields(parent: Node,id: String,caption: String,low: float,high: float,step: float,names: Array=["X","Y","Z"]) -> void:
	_label(parent,caption)
	var controls: Array=[]
	for i in 3:
		var spin:=_spin_row(parent,names[i],low,high,step);controls.append(spin)
		spin.value_changed.connect(func(value: float):_numeric_edit(id,i,value))
	fields[id]=controls

func _setup_preview() -> void:
	seed(42)
	game=load("res://main.tscn").instantiate()
	game.no_capture=true
	fp_view.add_child(game)
	# main._ready() derives no_capture from launch arguments and overwrites the
	# pre-tree value. Restore it before yielding or starting the embedded game.
	game.no_capture=true
	game.player.test_lock=true
	game._release_mouse()
	await get_tree().process_frame
	game.demo_mode=true;game._start_game()
	for i in 4:await get_tree().process_frame
	game._clear_all()
	game.slot=1;game._hand_refresh(false);game._hotbar_dirty();game._hotbar_sync();game._update_hud()
	game._lb_announce.hide();game._lb_tip.hide()
	weapon=game.weapon_view;weapon.show_weapon("knife");weapon._equip_tween.kill();weapon.position=Vector3.ZERO
	game.audio.set_muted(true)
	game.player.camera.fov=76.0
	_freeze(game)
	var stage:=Node3D.new();model_view.add_child(stage)
	var environment:=WorldEnvironment.new();var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("353b45");env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color.WHITE;env.ambient_light_energy=0.8;environment.environment=env;stage.add_child(environment)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-35,-25,0);stage.add_child(light)
	inspect_camera=Camera3D.new();inspect_camera.fov=50;inspect_camera.near=0.01;stage.add_child(inspect_camera);inspect_camera.current=true
	inspect_weapon=W.new();stage.add_child(inspect_weapon);inspect_weapon.show_weapon("knife");inspect_weapon._equip_tween.kill();inspect_weapon.position=Vector3.ZERO;_freeze(inspect_weapon)
	_update_orbit()

func _freeze(node: Node) -> void:
	node.set_process(false);node.set_physics_process(false);node.set_process_input(false);node.set_process_unhandled_input(false);node.set_process_unhandled_key_input(false)
	for child in node.get_children():_freeze(child)

func _apply_weapon(w: Node3D,xf: Transform3D) -> void:
	w.view_root.transform=Transform3D.IDENTITY;w.arm_motion.transform=Transform3D.IDENTITY;w.wrist.transform=Transform3D.IDENTITY
	w.holder.transform=Transform3D(xf.basis*Basis.from_scale(Vector3.ONE*float(data["preview"]["scale"])),xf.origin)
	w.arm_root.visible=false
	w._clear_trail()
	var hand:=w.model_root.get_node("KnifeHand") as MeshInstance3D
	hand.transform=D.hand_transform(data)
	var mesh:=hand.mesh as BoxMesh
	mesh.size=D.v(data["hand"]["size_mm"])*0.001

func _update_preview() -> void:
	if not ready_for_preview:return
	var pose:=D.sample(data,clip,cursor)
	_apply_weapon(weapon,pose)
	var inspect_pose:=Transform3D(pose.basis,-(pose.basis*(W.KNIFE_GRIP_MODEL*W.KNIFE_SCALE)))
	_apply_weapon(inspect_weapon,inspect_pose)

func _reset_orbit() -> void:
	orbit_yaw=0.0;orbit_pitch=0.1;orbit_distance=0.85;_update_orbit()

func _update_orbit() -> void:
	if inspect_camera==null:return
	var center:=Vector3(0,0.04,0)
	inspect_camera.position=center+Vector3(sin(orbit_yaw)*cos(orbit_pitch),sin(orbit_pitch),cos(orbit_yaw)*cos(orbit_pitch))*orbit_distance
	inspect_camera.look_at(center)

func _process(delta: float) -> void:
	if playing and clip!="idle":
		cursor+=delta*speed
		if cursor>0.4:
			if looped:cursor=fmod(cursor,0.4)
			else:cursor=0.4;playing=false;play_button.text="播放"
		_update_preview()
	if timeline!=null:
		timeline.cursor=cursor;timeline.queue_redraw()
	if time_label!=null:time_label.text="预览 %.1f / 400 ms"%[cursor*1000.0] if clip!="idle" else "待机姿态"

func _frames() -> Array:return data["clips"][clip]["frames"]
func _fingerprint() -> String:return JSON.stringify(data)
func _snapshot() -> Dictionary:return {"data":data.duplicate(true),"clip":clip,"key":key_index,"time":cursor}
func _record(id: String,force:=false) -> void:
	var now:=Time.get_ticks_msec()
	if force or id!=last_edit or now-last_edit_ms>450:
		undo_stack.append(_snapshot())
		if undo_stack.size()>100:undo_stack.pop_front()
	redo_stack.clear();last_edit=id;last_edit_ms=now

func _restore(snap: Dictionary) -> void:
	data=snap["data"].duplicate(true);clip=snap["clip"];key_index=snap["key"];cursor=snap["time"];playing=false;_refresh();_update_preview()
func _undo() -> void:
	if undo_stack.is_empty():return
	redo_stack.append(_snapshot());_restore(undo_stack.pop_back());last_edit=""
func _redo() -> void:
	if redo_stack.is_empty():return
	undo_stack.append(_snapshot());_restore(redo_stack.pop_back());last_edit=""
func _changed() -> void:
	playing=false;_refresh();_update_preview()
func _set_status(message: String) -> void:
	if status!=null:status.text=message
func _error(message: String) -> void:
	error_dialog.dialog_text=message;error_dialog.popup_centered(Vector2i(600,230));_set_status(message)

func _refresh() -> void:
	if clip_picker==null:return
	refreshing=true
	key_index=clampi(key_index,0,_frames().size()-1)
	clip_picker.select(D.IDS.find(clip));key_list.clear()
	for f in _frames():key_list.add_item("%6.1f ms   %s"%[float(f["time"])*1000.0,["线性","平滑","起手曲线","劈砍曲线","随势曲线"][D.MODES.find(f["easing"])]])
	key_list.select(key_index)
	var frame: Dictionary=_frames()[key_index]
	selection_label.text="关键帧 %d / %d"%[key_index+1,_frames().size()]
	key_time.set_value_no_signal(float(frame["time"])*1000.0);key_time.editable=clip!="idle" and key_index>0 and key_index<_frames().size()-1
	easing.select(D.MODES.find(frame["easing"]))
	var values: Dictionary={"pose_pos":frame["position_mm"],"pose_rot":frame["angles_deg"],"overall":data["preview"]["offset_mm"],"hand_pos":data["hand"]["position_mm"],"hand_rot":data["hand"]["angles_deg"],"hand_size":data["hand"]["size_mm"]}
	for id in fields:
		for i in 3:
			fields[id][i].set_value_no_signal(values[id][i]);fields[id][i].editable=not id.begins_with("hand_") or hand_unlock.button_pressed
	delete_button.disabled=clip=="idle" or key_index==0 or key_index==_frames().size()-1
	play_button.disabled=clip=="idle";play_button.text="暂停" if playing else "播放"
	undo_button.disabled=undo_stack.is_empty();redo_button.disabled=redo_stack.is_empty()
	timeline.frames=_frames();timeline.active=key_index;timeline.hit=data["clips"][clip]["hit_time"];timeline.duration=0.4;timeline.queue_redraw()
	DisplayServer.window_set_title("小刀动作编辑器"+(" *" if _fingerprint()!=saved_fingerprint else "")+(" — "+path.get_file() if not path.is_empty() else ""))
	refreshing=false

func _select_clip(index: int) -> void:
	clip=D.IDS[index];key_index=0;cursor=0;playing=false;last_edit="";_refresh();_update_preview()
func _select_key(index: int) -> void:
	key_index=index;cursor=float(_frames()[index]["time"]);playing=false;last_edit="";_refresh();_update_preview()
func _scrub(time: float) -> void:
	cursor=0.0 if clip=="idle" else clampf(time,0,0.4);playing=false;play_button.text="播放";_update_preview()
func _toggle_play() -> void:
	if clip=="idle":return
	if cursor>=0.4:cursor=0.0
	playing=not playing;play_button.text="暂停" if playing else "播放"
func _set_key_time(time: float) -> void:
	if clip=="idle" or key_index==0 or key_index==_frames().size()-1:return
	var frames:=_frames()
	time=clampf(time,float(frames[key_index-1]["time"])+D.MIN_GAP,float(frames[key_index+1]["time"])-D.MIN_GAP)
	frames[key_index]["time"]=time;cursor=time;_changed()
func _move_key_time(index: int,time: float) -> void:
	key_index=index;_set_key_time(time)
func _numeric_edit(id: String,index: int,value: float) -> void:
	if refreshing:return
	if id.begins_with("hand_") and not hand_unlock.button_pressed:return
	_record(id+str(index))
	_edit_vector(id,index,value)
	if id.begins_with("pose_"):cursor=_frames()[key_index]["time"]
	_changed()
func _edit_vector(id: String,index: int,value: float) -> void:
	match id:
		"pose_pos":_frames()[key_index]["position_mm"][index]=value
		"pose_rot":_frames()[key_index]["angles_deg"][index]=value
		"overall":data["preview"]["offset_mm"][index]=value
		"hand_pos":data["hand"]["position_mm"][index]=value
		"hand_rot":data["hand"]["angles_deg"][index]=value
		"hand_size":data["hand"]["size_mm"][index]=maxf(1,value)

func _add_key() -> void:
	if clip=="idle":_set_status("待机是一个静态姿态；切换到攻击动作后添加关键帧。");return
	for i in _frames().size():
		if absf(float(_frames()[i]["time"])-cursor)<D.MIN_GAP:_select_key(i);_set_status("这里已有关键帧。");return
	if _frames().size()>=256:_set_status("每个动作最多 256 帧。");return
	_record("add",true)
	var pose:=D.sample(data,clip,cursor)
	var grip:=pose.origin-D.v(data["preview"]["offset_mm"])*0.001-(W.KNIFE_GRIP_MODEL*W.KNIFE_SCALE-(pose.basis*(W.KNIFE_GRIP_MODEL*W.KNIFE_SCALE)))
	var frame: Dictionary={"time":cursor,"position_mm":D.a(grip*1000.0),"angles_deg":D.a(M.design_angles(pose.basis)),"easing":"smooth"}
	_frames().append(frame);_frames().sort_custom(func(a: Dictionary,b: Dictionary):return float(a["time"])<float(b["time"]))
	key_index=_frames().find(frame);_changed()
func _duplicate_key() -> void:
	if clip=="idle":_set_status("待机不需要复制关键帧。");return
	if _frames().size()>=256:_set_status("每个动作最多 256 帧。");return
	var insert_after:=key_index
	var left:=float(_frames()[key_index]["time"])
	var right:=0.4
	if key_index==_frames().size()-1:
		insert_after=key_index-1;left=float(_frames()[insert_after]["time"]);right=float(_frames()[key_index]["time"])
	else:right=float(_frames()[key_index+1]["time"])
	if right-left<D.MIN_GAP*2.0:_set_status("相邻关键帧之间没有足够空间。");return
	_record("duplicate",true)
	var frame: Dictionary=_frames()[key_index].duplicate(true);frame["time"]=(left+right)*0.5
	_frames().insert(insert_after+1,frame);key_index=insert_after+1;cursor=frame["time"];_changed()

func _delete_key() -> void:
	if clip=="idle" or key_index==0 or key_index==_frames().size()-1:return
	_record("delete",true);_frames().remove_at(key_index);key_index=maxi(0,key_index-1);cursor=_frames()[key_index]["time"];_changed()
func _reset_clip() -> void:
	_record("reset",true);data["clips"][clip]=baseline["clips"][clip].duplicate(true);key_index=0;cursor=0;_changed()

func _fp_input(event: InputEvent) -> void:
	if not ready_for_preview:return
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:
		dragging=event.pressed;drag_button=event.button_index
		if dragging:
			var content:=Vector2(minf(fp_image.size.x,fp_image.size.y*16.0/9.0),minf(fp_image.size.y,fp_image.size.x*9.0/16.0))
			if not Rect2((fp_image.size-content)*0.5,content).has_point(event.position):dragging=false;return
			if edit_target==1 and drag_button==MOUSE_BUTTON_RIGHT:_set_status("整体构图只移动位置；旋转请选择“选中关键姿态”。");dragging=false;return
			if edit_target==2 and not hand_unlock.button_pressed:_set_status("先勾选“解锁手臂独立编辑”。");dragging=false;return
			_record("mouse",true);playing=false
			if edit_target==0:cursor=_frames()[key_index]["time"]
		fp_image.accept_event()
	elif event is InputEventMouseMotion and dragging:
		var position_id: String=["pose_pos","overall","hand_pos"][edit_target]
		var rotation_id: String="hand_rot" if edit_target==2 else "pose_rot"
		if drag_button==MOUSE_BUTTON_LEFT:
			var pose:=D.sample(data,clip,cursor)
			var grip:=W.knife_point(pose,W.KNIFE_GRIP_MODEL)
			var h:=minf(fp_image.size.y,fp_image.size.x*9.0/16.0)
			var step:=2.0*maxf(0.08,-grip.z)*tan(deg_to_rad(76.0)*0.5)/maxf(1,h)*1000.0
			var delta:=Vector3(event.relative.x*step,-event.relative.y*step,0)
			if event.ctrl_pressed:delta=Vector3(0,0,event.relative.y*step)
			if edit_target==2:delta=pose.basis.inverse()*delta/W.KNIFE_SCALE
			for i in 3:_edit_vector(position_id,i,float(fields[position_id][i].value)+delta[i])
		else:
			if event.shift_pressed:_edit_vector(rotation_id,2,float(fields[rotation_id][2].value)+event.relative.x*0.35)
			else:
				_edit_vector(rotation_id,0,float(fields[rotation_id][0].value)+event.relative.x*0.35)
				_edit_vector(rotation_id,1,float(fields[rotation_id][1].value)+event.relative.y*0.35)
		_changed();fp_image.accept_event()
func _orbit_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_LEFT:
		orbit_yaw-=event.relative.x*0.01;orbit_pitch=clampf(orbit_pitch+event.relative.y*0.01,-1.4,1.4);_update_orbit();model_image.accept_event()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index==MOUSE_BUTTON_WHEEL_UP:orbit_distance=maxf(0.3,orbit_distance*0.9)
		elif event.button_index==MOUSE_BUTTON_WHEEL_DOWN:orbit_distance=minf(3,orbit_distance*1.1)
		_update_orbit();model_image.accept_event()

func _choose_file(action: String) -> void:
	playing=false;dialog_action=action
	file_dialog.file_mode=FileDialog.FILE_MODE_OPEN_FILE if action=="open" else FileDialog.FILE_MODE_SAVE_FILE
	file_dialog.filters=PackedStringArray(["*.png ; PNG 截图"]) if action=="screenshot" else PackedStringArray(["*.json ; 小刀动作参数"])
	file_dialog.title={"open":"打开动作参数","save":"保存 / 导出动作参数","screenshot":"保存第一人称预览截图"}[action]
	file_dialog.current_file="小刀动作.json" if action!="screenshot" else "持刀预览.png"
	file_dialog.current_dir=path.get_base_dir() if not path.is_empty() else OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS)
	file_dialog.popup_centered(Vector2i(900,600))
func _save() -> void:
	if path.is_empty():_choose_file("save")
	else:_write(path)
func _write(target: String) -> bool:
	if target.get_extension().to_lower()!="json":target+=".json"
	var message:=D.write_file(target,data)
	if not message.is_empty():_error(message);return false
	path=target;saved_fingerprint=_fingerprint();_refresh();_set_status("已保存："+path)
	if not pending_operation.is_empty():_continue_operation()
	return true
func _file_selected(selected_path: String) -> void:
	if dialog_action=="open":
		var result:=D.read_file(selected_path)
		if result.has("error"):_error(result["error"]);return
		data=result["data"];path=selected_path;saved_fingerprint=_fingerprint();undo_stack.clear();redo_stack.clear();clip="idle";key_index=0;cursor=0;playing=false;_refresh();_update_preview();_set_status("已打开："+path)
	elif dialog_action=="save":_write(selected_path)
	else:
		if selected_path.get_extension().to_lower()!="png":selected_path+=".png"
		await RenderingServer.frame_post_draw
		var result:=fp_view.get_texture().get_image().save_png(selected_path)
		if result!=OK:_error("截图保存失败："+error_string(result))
		else:_set_status("已保存截图："+selected_path)
func _request_operation(operation: String) -> void:
	pending_operation=operation;playing=false
	if _fingerprint()!=saved_fingerprint:confirmation.popup_centered(Vector2i(500,200))
	else:_continue_operation()
func _continue_operation() -> void:
	var operation:=pending_operation;pending_operation="";confirmation.hide()
	if operation=="open":_choose_file("open")
	elif operation=="close":_shutdown(0)
func _notification(what: int) -> void:
	if what==NOTIFICATION_WM_CLOSE_REQUEST and confirmation!=null:_request_operation("close")
func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:return
	if event.ctrl_pressed:
		match event.keycode:
			KEY_S:
				if event.shift_pressed:_choose_file("save")
				else:_save()
			KEY_O:_request_operation("open")
			KEY_Z:_undo()
			KEY_Y:_redo()
	else:
		match event.keycode:
			KEY_SPACE:_toggle_play()
			KEY_LEFT:_scrub(cursor-1.0/60.0)
			KEY_RIGHT:_scrub(cursor+1.0/60.0)
			KEY_DELETE:_delete_key()

func _shutdown(code: int) -> void:
	if game!=null:game.audio.set_muted(true)
	get_tree().quit(code)

func _self_test() -> void:
	await preload("res://scripts/knife_editor/self_test.gd").run(self)
