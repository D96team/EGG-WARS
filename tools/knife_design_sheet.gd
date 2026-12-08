extends SceneTree
## 渲染小刀美术设计稿 PNG。用法：
##   godot --path . --script res://tools/knife_design_sheet.gd
const W := 2560
const H := 1600
const OUT := "res://.workbuddy/art/knife_design_sheet_v5.png"


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.transparent_bg = false
	root.add_child(vp)
	var sheet: Control = preload("res://tools/knife_sheet_view.gd").new()
	sheet.set_anchors_preset(Control.PRESET_TOP_LEFT)
	sheet.size = Vector2(W, H)
	vp.add_child(sheet)
	for i in 4:
		await process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	if img == null or img.is_empty():
		push_error("[SHEET] 取不到图像")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://.workbuddy/art"))
	var err := img.save_png(ProjectSettings.globalize_path(OUT))
	print("[SHEET] save=", err, " size=", img.get_size())
	quit(0)
