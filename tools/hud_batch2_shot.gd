extends SceneTree
## 第二批 HUD 验收采景：逐状态复刻设计稿（hud-design/hud.js）里的每个第二批元素。
## 用法：godot --path . --write-movie "shot_b2/b.png" --fixed-fps 30 --quit-after 144 --script res://tools/hud_batch2_shot.gd
## 每 8 帧切一个状态；mode="frozen" 后所有数值只在切状态时手动喂一次，不被游戏循环改写。

var _frames := 0
var _game: Node


func _initialize() -> void:
	_game = load("res://main.tscn").instantiate()
	root.add_child(_game)
	process_frame.connect(_on_frame)


## 每个状态结束时统一：清掉自动提示 + 刷新 HUD / 物品栏
func _settle() -> void:
	_game._update_hud()
	_game._hotbar_sync()
	_game._lb_tip.text = ""
	_game._lb_tip.modulate.a = 0.0
	_game._lb_announce.modulate.a = 0.0


func _hold(id: String) -> void:
	_game.slot = _game._bag_find(id)
	_game._hand_refresh(false)
	_game._hotbar_dirty()


func _on_frame() -> void:
	_frames += 1
	if _frames == 4:
		_game._start_game()
		_game._clear_all()
		_game.mode = "frozen"
		_game.demo_mode = true
		_game.score = 128
		_game.coins = 75
		_game.day = 1
		_game.day_time = 15.0
		_game.player.hp = 100
		_game._bag_set(2, _game.ITEM_EGG, 5)
		_hold("pistol")
		_settle()
		print("[B2] normal")
	elif _frames == 12:
		# 手持蛋：左上卡片 80 → 108，键帽行出现
		_hold(_game.ITEM_EGG)
		_settle()
		print("[B2] held-egg")
	elif _frames == 20:
		# 换弹 62%：格点按进度点亮
		_hold("pistol")
		_game.ammo = 3
		_game.reloading = float(_game._cur()["reload"]) * 0.38
		_settle()
		print("[B2] reload-62")
	elif _frames == 28:
		# 打空：红闪提示条 + 全空格点
		_game.reloading = 0.0
		_game.ammo = 0
		_settle()
		print("[B2] empty")
	elif _frames == 36:
		# 低弹：数值转红 + 物品栏红点
		_game.ammo = 2
		_settle()
		print("[B2] low-ammo")
	elif _frames == 44:
		# 步枪 30 发：30 格点
		_game._bag_set(3, "rifle", 1)
		_hold("rifle")
		_settle()
		print("[B2] rifle-30")
	elif _frames == 52:
		# 鲨鱼枪 4 发：4 格点（宽缝）
		_game._bag_set(4, _game.ITEM_SHARK_GUN, 1)
		_hold(_game.ITEM_SHARK_GUN)
		_settle()
		print("[B2] shark-4")
	elif _frames == 60:
		# 近战：格点退化成一条细横线
		_hold("knife")
		_settle()
		print("[B2] melee")
	elif _frames == 68:
		# 连击 ×3
		_hold("pistol")
		_game._combo_count = 3
		_game._combo_until = Time.get_ticks_msec() + int(3000 * 0.62)
		_settle()
		print("[B2] combo-x3")
	elif _frames == 76:
		# 连击 ×12（最大字号档）
		_game._combo_count = 12
		_game._combo_until = Time.get_ticks_msec() + 3000
		_settle()
		print("[B2] combo-x12")
	elif _frames == 84:
		# 临近入夜（最后 28%）：月亮 + 计时条转红
		_game._combo_until = 0
		_game._combo_count = 0
		_game.day_time = _game.DAY_TIME * 0.15
		_settle()
		print("[B2] night")
	elif _frames == 92:
		# 清场中：左半转铜金、计时条常满
		_game.waiting_clear = true
		_settle()
		print("[B2] clear")
	elif _frames == 100:
		# 低血 + 动效开：暗角脉冲
		_game.waiting_clear = false
		_game.day_time = _game.DAY_TIME
		_game.settings_menu.cfg["motion"] = 0
		_game._apply_settings(_game.settings_menu.cfg)
		_game.player.hp = 25
		_settle()
		print("[B2] lowhp-motion")
	elif _frames == 108:
		# 低血 + 动效关：暗角静态
		_game.settings_menu.cfg["motion"] = 2
		_game._apply_settings(_game.settings_menu.cfg)
		_settle()
		print("[B2] lowhp-static")
	elif _frames == 116:
		# Boss：左侧强调条 + 无 ghost 的固定红条
		_game.settings_menu.cfg["motion"] = 0
		_game._apply_settings(_game.settings_menu.cfg)
		_game.player.hp = 100
		_game._clear_all()
		_game._spawn_shark(_game.player.global_position + Vector3(0, 0, -6.0))
		_game.sharks[0].hp = 2100
		_game.sharks[0].max_hp = 5040
		_settle()
		print("[B2] boss")
	elif _frames == 124:
		# ui_scale 1.15
		_game.settings_menu.cfg["ui_scale"] = 1
		_game._apply_settings(_game.settings_menu.cfg)
		_settle()
		print("[B2] scale-1")
	elif _frames == 132:
		# ui_scale 1.30
		_game.settings_menu.cfg["ui_scale"] = 2
		_game._apply_settings(_game.settings_menu.cfg)
		_settle()
		print("[B2] scale-2")
