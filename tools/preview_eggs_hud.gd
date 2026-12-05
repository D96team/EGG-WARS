extends SceneTree
## 采景：物品栏里的 Boss 蛋 / 鲨鱼鸡宝宝蛋 + 手持提示
## 用法：godot --path . --write-movie "shot_hud/s.png" --fixed-fps 30 --quit-after 8 --script res://tools/preview_eggs_hud.gd

var _frames := 0
var _game: Node


func _initialize() -> void:
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	process_frame.connect(_on_frame)


func _on_frame() -> void:
	_frames += 1
	if _frames == 1:
		_game._start_game()
		_game._bag_set(0, _game.ITEM_PET_EGG, 3)
		_game._bag_set(1, _game.ITEM_BOSS_EGG, 2)
	elif _frames == 3:
		_game.switch_cd = 0.0
		_game._switch_slot(0)
		print("[SHOT] 手持鲨鱼鸡宝宝蛋 ×3")
	elif _frames == 6:
		_game.switch_cd = 0.0
		_game._switch_slot(1)
		print("[SHOT] 手持 Boss 蛋 ×2")
