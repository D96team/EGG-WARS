extends SceneTree
## 复检 2：三处细节逻辑
##   1) 物品栏叠加上限：一次捡到多个蛋，超出叠加上限的部分会不会凭空消失
##   2) 垃圾掉落：栏位塞满时捡蛋，蛋会不会变成「看得见但捡不起来」
##   3) Boss 咬死鸡：玩家是否白拿金币/分数
## 用法：godot --headless --path . --script res://tools/review_probe2.gd

var m


func _initialize() -> void:
	var ps: PackedScene = load("res://main.tscn")
	m = ps.instantiate()
	root.add_child(m)
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func _run() -> void:
	m._start_game()
	await process_frame

	# ---- 1. 叠加溢出 ----
	m._bag_init()
	m._bag_set(2, "boss_egg", 8)          # 一格 8/9
	var before: int = m._bag_count("boss_egg")
	var at: int = m._bag_add("boss_egg", 3)   # 想塞 3 个
	var after: int = m._bag_count("boss_egg")
	print("[R2] 叠加上限 · 已有 %d，塞 3 个 → 实际 %d（应 9 上限 + 剩 2 进空格 = 11）· 落在第 %d 格" % [
		before, after, at])

	# ---- 2. 栏位塞满时捡蛋 ----
	m._bag_init()
	m._bag_set(0, "pistol", 1)
	m._bag_set(1, "knife", 1)
	m._bag_set(2, "boss_egg", 9)
	m._bag_set(3, "boss_egg", 9)
	m._bag_set(4, "boss_egg", 9)
	var p = load("res://scripts/pickup.gd").new()
	m.add_child(p)
	p.setup("boss_egg", 1)
	p.global_position = m.player.global_position
	m.pickups.append(p)
	m._update_pickups(0.016)
	var still_listed: bool = m.pickups.has(p)
	var still_in_tree: bool = is_instance_valid(p) and p.is_inside_tree()
	print("[R2] 满栏捡蛋 · 是否还在 pickups=%s · 节点还在场景里=%s · 还能过 tick 再捡=%s" % [
		str(still_listed), str(still_in_tree), str(not p.picked)])
	var ok := after == 11 and still_listed and still_in_tree and not bool(p.picked)
	p.queue_free()

	# ---- 3. Boss 咬死鸡，玩家的账 ----
	m._clear_all()
	var chicken = load("res://scripts/chicken.gd").new()
	m.add_child(chicken)
	chicken.setup(m.world, m.player, false, false)
	chicken.position = m.world.spawn_point()
	chicken.hp = 25
	chicken.max_hp = 25
	chicken.died.connect(m._on_chicken_died)
	m.chickens.append(chicken)
	var coin0: int = m.coins
	var score0: int = m.score
	var boss = load("res://scripts/shark_chicken.gd").new()
	m.add_child(boss)
	boss.setup(m.world, m.player, m)
	boss.position = chicken.position + Vector3(1.0, 0, 0)
	boss._bite(chicken, Vector3(1, 0, 0))
	print("[R2] Boss 咬死鸡 · 鸡活=%s · 玩家金币 %d→%d · 分数 %d→%d（Boss 吃鸡不该给玩家记分）" % [
		str(chicken.alive), coin0, m.coins, score0, m.score])

	ok = ok and not chicken.alive and m.score == score0 and m.coins == coin0
	m._clear_all()
	print("[R2] ", "PASS" if ok else "FAIL")
	preload("res://scripts/check_exit.gd").finish(self, m, 0 if ok else 1)
