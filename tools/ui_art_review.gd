extends SceneTree
## 显示层验收：截图与几何断言；结果落入已忽略的 build/ui-review。
var game: Node
var out := "res://build/ui-review/"
var failures := 0
var original_cfg: Dictionary

func _initialize() -> void:
	_run.call_deferred()

func shot(label: String) -> void:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png(out + label + ".png")
	print("[UI-ART] screenshot ", label)

func check(ok: bool, message: String) -> void:
	if not ok:
		failures += 1
		push_error(message)

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--review-dir="):
			out = "res://build/" + arg.trim_prefix("--review-dir=") + "/"
	var resolution := Vector2i(1280, 720)
	if "1440" in out:
		resolution = Vector2i(1440, 900)
	elif "1920" in out:
		resolution = Vector2i(1920, 1080)
	root.size = resolution
	DirAccess.make_dir_recursive_absolute(out)
	game = load("res://main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	game.no_capture = true
	original_cfg = game.settings_menu.cfg.duplicate(true)
	game.settings_menu.cfg = game.settings_menu.DEFAULTS.duplicate(true)
	game._apply_settings(game.settings_menu.cfg)
	await shot("01-menu")
	game._start_game()
	game._clear_all()
	game.demo_mode = true
	game.mode = "frozen"
	game.score = 128
	game.coins = 75
	game._bag_set(2, game.ITEM_EGG, 5)
	game._update_hud()
	game._hotbar_sync()
	game._lb_tip.text = ""
	game._lb_tip.modulate.a = 0.0
	game._lb_announce.modulate.a = 0.0
	for i in 3:
		game.settings_menu.cfg["ui_scale"] = i
		game._apply_settings(game.settings_menu.cfg)
		await shot("02-hud-scale-" + str(i))
		check(game._ico_hp.get_global_rect().end.x <= game._card_hp.get_global_rect().position.x + 40.0 * game._hud_scale, "heart icon not in left column")
		check(game._lb_hp.get_global_rect().position.x >= game._hp_bar.get_global_rect().end.x, "HEALTH value overlaps HP bar")
		check(game._card_hp.get_global_rect().end.x <= 450.0 * game._hud_scale + 0.5, "HP card exceeds 450")
		check(game._hp_bar.segments == 10 and game._boss_bar.segments == 20, "segment count")
		check(not game._card_hp.get_global_rect().intersects(game.hotbar.get_global_rect()), "HP overlaps hotbar")
		check(not game._card_ammo.get_global_rect().intersects(game.hotbar.get_global_rect()), "AMMO overlaps hotbar")
		check(game._lb_ammo.get_minimum_size().x <= game._lb_ammo.size.x, "AMMO overflows")
		check(game._card_score.size.x <= 190.5, "SCORE card exceeds 190")
		check(game._lb_day_info.get_minimum_size().x <= 120.0, "DAY info overflows")
		check(game._combo.visible == false, "Combo visible without kills")
		check(game._ammo_pips.count == 12, "Ammo pips count")
	game.settings_menu.cfg["ui_scale"] = 0
	game._apply_settings(game.settings_menu.cfg)
	game.mode = "playing"
	game._open_settings()
	for i in 5:
		game.settings_menu._tabs.current_tab = i
		game.settings_menu._layout_panel()
		await shot("03-settings-" + str(i))
		var panel: Control = game.settings_menu._tabs.get_parent().get_parent().get_parent()
		check(panel.get_global_rect().position.y >= 0 and panel.get_global_rect().end.y <= root.size.y, "Settings overflow")
	for scale_index in [1, 2]:
		game.settings_menu.cfg["ui_scale"] = scale_index
		game.settings_menu._options["ui_scale"].select(scale_index)
		game.settings_menu._layout_panel()
		await shot("03-settings-large-" + str(scale_index))
		var rect: Rect2 = game.settings_menu._panel.get_global_rect()
		check(rect.position.y >= 0 and rect.end.y <= game.settings_menu._root.size.y, "Scaled settings overflow")
	game.settings_menu.cfg["ui_scale"] = 0
	game.settings_menu._layout_panel()
	game.settings_menu.visible = false
	game._on_settings_closed()
	game._spawn_shark(game.player.global_position + Vector3(0, 0, -6))
	game.sharks[0].hp = 2100
	game.mode = "frozen"
	game._update_hud()
	game._lb_tip.modulate.a = 0.0
	await shot("04-boss")
	for i in [1, 2]:
		game.settings_menu.cfg["ui_scale"] = i
		game._apply_settings(game.settings_menu.cfg)
		await shot("04-boss-scale-" + str(i))
		check(game._boss_box.get_global_rect().end.y < game._hud_play.size.y * 0.5 - 120, "Boss overlaps aiming safe area")
	game.settings_menu.cfg["ui_scale"] = 0
	game._apply_settings(game.settings_menu.cfg)
	check(game._lb_tip.get_global_rect().position.y >= game._hud_play.size.y * 0.5 + 120, "Tip overlaps aiming safe area")
	game._clear_all()
	var center: Vector3 = game.world.plaza_center()
	game.player.position = center + Vector3(0, 0.1, 10)
	game.player.look_at_point(center + Vector3(0, 0.5, 5))
	for i in 3:
		game._spawn_egg()
		var egg = game.eggs.back()
		egg.position = center + Vector3(float(i - 1) * 0.8, 0, 7)
		egg.scale = Vector3.ONE
	game._set_sky_factor(0.0)
	game._lb_tip.modulate.a = 0.0
	game._update_hud()
	await shot("06-night-eggs")
	game._clear_all()
	var spawn: Vector3 = game.world.spawn_point()
	game.player.position = spawn + Vector3(0, 0.1, 0)
	game.player.look_at_point(spawn + Vector3(0, 0.22, -3))
	for i in 3:
		game._spawn_egg()
		var egg = game.eggs.back()
		egg.position = spawn + Vector3(float(i - 1) * 0.6, 0, -3)
		egg.scale = Vector3.ONE
	game._update_hud()
	await shot("06-night-corridor-eggs")
	game.settings_menu.cfg["motion"] = 2
	game.settings_menu.cfg["cross_color"] = 2
	game.settings_menu.cfg["cross_thick"] = true
	game.settings_menu.cfg["color_aid"] = true
	game._apply_settings(game.settings_menu.cfg)
	game.player.hp = 25
	game._update_hud()
	await create_timer(0.6).timeout
	await shot("07-static-a")
	var before := root.get_texture().get_image().get_region(Rect2i(16, 654, 434, 56)).get_data()
	await create_timer(5.0).timeout
	await shot("07-static-b")
	var after := root.get_texture().get_image().get_region(Rect2i(16, 654, 434, 56)).get_data()
	check(before == after, "Static HP panel changed over 5 seconds")
	print("[UI-ART] static panel unchanged for 5 seconds")
	check(not game.hotbar.motion_enabled and not game._hp_bar.flicker_enabled, "Motion still enabled")
	check(not game.hitstop_on and game.crosshair.bar_w > 2.0, "Accessibility settings not applied")
	game.settings_menu._reset_defaults()
	check(game.settings_menu.cfg == game.settings_menu.DEFAULTS, "Reset failed")
	game._clear_all()
	game.mode = "playing"
	game.player.hp = 0
	game._on_player_died()
	await shot("05-results")
	game.settings_menu.cfg = original_cfg
	game._apply_settings(original_cfg)
	print("[UI-ART] failures=", failures)
	quit(1 if failures else 0)
