extends SceneTree
## UI 采景：截主菜单 / HUD / 设置页 / Boss 血条 / 结算页，用于人工核对版式。
## 用法：godot --path . --write-movie "shot_ui/u.png" --fixed-fps 30 --quit-after 55 --script res://tools/ui_shot.gd

var _frames := 0
var _game: Node


func _initialize() -> void:
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	_frames += 1
	if _frames == 1:
		print("[SHOT] 0 主菜单")
	elif _frames == 10:
		_game._start_game()
		_game._bag_set(2, _game.ITEM_EGG, 5)
		_game._bag_set(3, _game.ITEM_BOSS_EGG, 2)
		_game._bag_set(4, _game.ITEM_CAGE, 1)
		_game.score = 128
		_game.coins = 75
		_game.day = 3
		_game.player.hp = 100
		_game.switch_cd = 0.0
		_game._switch_slot(3)
		_game._score_pop(12, Color(1, 0.86, 0.35))
		_game._score_pop(6, Color(1, 1, 1))
		print("[SHOT] 1 HUD")
	elif _frames == 20:
		_game._open_settings()
		print("[SHOT] 2 设置页 · 手感")
	elif _frames == 24:
		_game.settings_menu._tabs.current_tab = 1
		print("[SHOT] 2b 设置页 · 操作")
	elif _frames == 28:
		_game.settings_menu._tabs.current_tab = 3
		print("[SHOT] 2c 设置页 · 画面")
	elif _frames == 33:
		_game.settings_menu.close()
		_game._clear_all()
		_game._spawn_shark(_game.player.global_position + Vector3(0, 0, -6.0))
		_game.sharks[0].hp = 2100
		_game.mode = "frozen"
		_game._update_hud()
		print("[SHOT] 3 Boss 血条")
	elif _frames == 42:
		_game._clear_all()
		_game.mode = "playing"          # _on_player_died 只在 playing 下触发
		_game.player.hp = 0
		_game._on_player_died()
		print("[SHOT] 4 结算页")
