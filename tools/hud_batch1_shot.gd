extends SceneTree
## 第一批 HUD 验收采景：严格复刻设计稿 BASE（hud-design/hud.js 的 STATES），
## 逐帧对齐 hud-design/out/hud-1280x720-{normal,lowhp,boss}.png。
## 用法：godot --path . --write-movie "shot_b1/b.png" --fixed-fps 30 --quit-after 40 --script res://tools/hud_batch1_shot.gd

var _frames := 0
var _game: Node


func _initialize() -> void:
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	_frames += 1
	if _frames == 4:
		_game._start_game()
		_game._clear_all()
		_game.mode = "frozen"
		_game.demo_mode = true
		# ---- 设计稿 BASE ----
		_game.score = 128
		_game.coins = 75
		_game.day = 1
		_game.day_time = 15.0
		_game.player.hp = 100
		_game._bag_set(2, _game.ITEM_EGG, 5)
		_game._update_hud()
		_game._hotbar_sync()
		_game._lb_tip.text = ""
		_game._lb_tip.modulate.a = 0.0
		_game._lb_announce.modulate.a = 0.0
		print("[B1] normal")
	elif _frames == 12:
		# ---- 低血：设计稿 hp 25 / hpGhost 0.40 ----
		_game.player.hp = 25
		_game._update_hud()
		_game._hp_bar.ghost = 0.40
		_game._hp_bar.ghost_lock = true
		print("[B1] lowhp")
	elif _frames == 20:
		# ---- Boss：设计稿 hp 2100 / max 5040 ----
		_game._clear_all()
		_game._spawn_shark(_game.player.global_position + Vector3(0, 0, -6.0))
		_game.sharks[0].hp = 2100
		_game.sharks[0].max_hp = 5040
		_game.player.hp = 100
		_game._update_hud()
		_game._hp_bar.ghost_lock = false
		_game._hp_bar.ghost = 1.0
		_game._lb_tip.text = ""
		_game._lb_tip.modulate.a = 0.0
		print("[B1] boss")
