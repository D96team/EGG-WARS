extends "res://scripts/main.gd"
## 自动验收和采景共用正式游戏逻辑。

var _yaw_before := 0.0
var knife_mode := false            # 小刀自测/采景：只要 demo_mode 的锁天锁关，不要它的运镜脚本
var _test_lock_prev := false     # 自动测试注入鼠标位移前存一份 test_lock，测完还原
var _pitch_before := 0.0
var auto_t := 0.0
var auto_step := 0
var auto_failures := PackedStringArray()

func _ready() -> void:
	super()
	var argv := OS.get_cmdline_user_args()
	if "--benchmark" in argv:
		no_capture = true
		var bench = preload("res://scripts/frame_benchmark.gd").new()
		add_child(bench)
		bench.run.call_deferred(self)
	if "--auto" in argv:
		auto_test = true
		print("[AUTO] 自动测试模式")
	if "--demo" in argv:
		auto_test = true
		demo_mode = true
		print("[DEMO] 演示模式：只开局，不做动作")
		# 采景时不要被误触的 Esc 弹出设置页（会暂停 process，整段录屏卡在同一帧）
		settings_menu.process_mode = Node.PROCESS_MODE_DISABLED
	if "--ui" in argv:
		call_deferred("_ui_preview")
	if "--hud-rect" in argv:
		call_deferred("_hud_rect_preview")
	if "--recoil-probe" in argv:
		call_deferred("_recoil_probe")
	if "--ui-tab" in argv:
		# 采景用：--ui-tab N 打开设置页并切到第 N 个页签（0=手感 1=操作 2=音频 3=画面）
		var ti: int = 0
		var idx: int = argv.find("--ui-tab")
		if idx >= 0 and idx + 1 < argv.size():
			ti = int(argv[idx + 1])
		call_deferred("_ui_tab_preview", ti)
	if "--xray" in argv:
		call_deferred("_xray_preview")
	if "--hitfx-mark" in argv:
		auto_test = true
		demo_mode = true
		call_deferred("_hitfx_preview", "mark")
	if "--hitfx-head" in argv:
		auto_test = true
		demo_mode = true
		call_deferred("_hitfx_preview", "head")
	if "--hitfx-slash" in argv:
		auto_test = true
		demo_mode = true
		call_deferred("_hitfx_preview", "slash")
	if "--knife-check" in argv:
		auto_test = true
		demo_mode = true
		knife_mode = true
		call_deferred("_knife_check")
	if "--knife-swing" in argv:
		auto_test = true
		demo_mode = true
		knife_mode = true
		call_deferred("_knife_swing_capture")
	if "--night" in argv:
		call_deferred("_night_preview")
	if "--shop" in argv:
		call_deferred("_shop_preview")
	if "--shopui" in argv:
		call_deferred("_shop_ui_shot")
	if "--boss" in argv:
		call_deferred("_boss_preview")


func _physics_process(delta: float) -> void:
	if auto_test and not knife_mode:
		_auto_tick(delta)
	super(delta)


## 采景用：站到货架前、给够金币、准星对准平底锅，停住画面拍「货架 + 物品栏」
func _shop_ui_shot() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	coins = 320
	has_pan = false
	# 采景摆上几格：手枪 / 小刀 / 生鸡蛋 / 煎蛋，目检新蛋图标
	_bag_set(2, ITEM_EGG, 3)
	_bag_set(3, ITEM_FRIED, 4)
	slot = 2
	_hotbar_dirty()
	player.global_position = world.shop_pos
	_look_at_item("pan")
	_update_shop(0.016)
	_update_hud()
	_hotbar_sync()
	print("[UI] 货架采景就位 · 金币 %d · 商品 %d 件 · 瞄准=%s" % [
		coins, world.shop_items.size(), _shop_aim()])


## 采景用：在广场摆一只半血 Boss，停住逻辑，拍「模型 + 屏幕下方血条」
func _boss_preview() -> void:
	_start_game()
	demo_mode = true
	await get_tree().process_frame
	await get_tree().process_frame
	_clear_all()
	var c: Vector3 = world.plaza_center()
	player.global_position = c + Vector3(0.0, 0.0, 19.0)
	player.global_position.y = 0.0
	player.look_at_point(c + Vector3(0.0, 1.8, 0.0))
	_spawn_shark(c + Vector3(0.0, 0.0, 2.0))
	sharks[0].hp = 3260
	await get_tree().create_timer(0.9).timeout
	if sharks.size() > 0:
		sharks[0].rotation.y = 0.0         # 正面朝镜头（模型 +Z 是脸）
	mode = "frozen"                        # 停逻辑，画面留着拍
	_update_hud()
	print("[BOSS] 就位 · 血量 %d/%d · 玩家 %s · Boss %s" % [
		sharks[0].hp, sharks[0].max_hp, str(player.global_position), str(sharks[0].global_position)])


## 商店货架 / 物品栏 / 宠物鲨鱼 / 鲨鱼鸡 Boss 的整条链路自测（手动推帧，不依赖真实时间）
func _shop_preview() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	var ok := true

	print("[T] 得分规模 KILL=%d EGG=%d EAT=%d（原 60 / 120 / 50，缩小 10 倍）" % [
		KILL_SCORE, EGG_SCORE, EAT_SCORE])
	ok = ok and KILL_SCORE == 6 and EGG_SCORE == 12 and EAT_SCORE == 5

	# ---- 1. 物品栏初始：两把枪 + 三个空格 ----
	print("[T] 物品栏 · 格数=%d · 内容=%s · 选中=%d" % [bag.size(), str(_bag_ids()), slot])
	ok = ok and bag.size() == BAG_SLOTS and _bag_id(0) == "pistol" and _bag_id(1) == "knife" and _bag_id(2) == ""
	# 新增的第 5 格能正常切过去（数字键 5 / 滚轮都要能到）
	_bag_set(4, ITEM_EGG, 1)
	switch_cd = 0.0
	_switch_slot(4)
	print("    第 5 格 · 切到=%d（应 4）· 手上=%s" % [slot, _bag_id(slot)])
	ok = ok and BAG_SLOTS == 5 and slot == 4 and _bag_id(slot) == ITEM_EGG
	_bag_init()

	# ---- 2. 货架上摆着三件货 ----
	print("[T] 货架 · 商品 %d 件 · %s" % [world.shop_items.size(), str(_shop_kinds())])
	ok = ok and world.shop_items.size() == 3

	# ---- 3. 站到柜台前，准星对准平底锅按 F：直接买下，不暂停 ----
	coins = 500
	player.global_position = world.shop_pos
	_look_at_item("pan")
	var aim: String = _shop_aim()
	var bought_pan: bool = _try_shop()
	print("[T] 对准平底锅 · 瞄准=%s · 买入=%s · has_pan=%s · 金币 500→%d · 烤炉=%s · 暂停=%s" % [
		aim, str(bought_pan), str(has_pan), coins,
		str(world.oven != null and is_instance_valid(world.oven)), str(get_tree().paused)])
	ok = ok and aim == "pan" and bought_pan and has_pan and coins == 450
	ok = ok and world.oven != null and not get_tree().paused

	# ---- 4. 对准 Boss 蛋买（货架两件货高低错开，射线要分得清）----
	_look_at_item("boss_egg")
	var aim2: String = _shop_aim()
	var bought_egg: bool = _try_shop()
	print("[T] 对准 Boss 蛋 · 瞄准=%s · 买入=%s · 栏内=%d · 金币 450→%d" % [
		aim2, str(bought_egg), _bag_count(ITEM_BOSS_EGG), coins])
	ok = ok and aim2 == "boss_egg" and bought_egg and _bag_count(ITEM_BOSS_EGG) == 1 and coins == 300

	# ---- 4b. 鸡笼：120 金币买下 → 手持按 F 丢出 → 扣住最近的鸡 → 走近按 F 收回 ----
	_look_at_item("cage")
	var aim3: String = _shop_aim()
	var coins_before_cage: int = coins
	var bought_cage: bool = _try_shop()
	print("[T] 对准鸡笼 · 瞄准=%s · 买入=%s · 栏内=%d · 金币 %d→%d（应 -%d）" % [
		aim3, str(bought_cage), _bag_count(ITEM_CAGE), coins_before_cage, coins, CAGE_COST])
	ok = ok and aim3 == "cage" and bought_cage and _bag_count(ITEM_CAGE) == 1
	ok = ok and coins == coins_before_cage - CAGE_COST
	# 唯一物品：再买一次要被拦住，货也不下架（笼子可以反复回收，不是一次性消耗品）
	_try_shop()
	var cage_still_on_shelf := false
	for it in world.shop_items:
		if String(it["kind"]) == "cage" and not bool(it["sold"]):
			cage_still_on_shelf = true
	print("    重复购买 · 栏内=%d（应 1）· 金币=%d（不该再扣）· 货架仍在售=%s" % [
		_bag_count(ITEM_CAGE), coins, str(cage_still_on_shelf)])
	ok = ok and _bag_count(ITEM_CAGE) == 1 and coins == coins_before_cage - CAGE_COST
	ok = ok and cage_still_on_shelf

	# 摆一只鸡在正前方 3 米，切到鸡笼丢过去
	var cage_chicken = ChickenScript.new()
	add_child(cage_chicken)
	cage_chicken.setup(world, player, false, false)
	player.global_position = world.spawn_point()
	player.yaw = 0.0
	player.pitch = 0.0
	player.rotation.y = 0.0
	player.camera.rotation.x = 0.0
	cage_chicken.position = player.global_position + Vector3(0, 0, -3.0)
	chickens.append(cage_chicken)
	switch_cd = 0.0
	_switch_slot(_bag_find(ITEM_CAGE))
	var cages_before: int = cages.size()
	var thrown: bool = _try_cage_action()
	print("[T] F 丢鸡笼 · 丢出=%s · 栏内=%d（应 0）· 场上笼子 %d→%d" % [
		str(thrown), _bag_count(ITEM_CAGE), cages_before, cages.size()])
	ok = ok and thrown and _bag_count(ITEM_CAGE) == 0 and cages.size() == cages_before + 1
	for i in 120:
		_update_cages(0.05)
	var cage = cages[0] if cages.size() > 0 else null
	print("[T] 鸡笼落地 · 已落地=%s · 扣住=%s · 鸡 caged=%s · 落点距鸡 %.2f 米" % [
		str(cage != null and cage.is_deployed()),
		str(cage != null and cage.tenant == cage_chicken), str(cage_chicken.caged),
		cage.global_position.distance_to(cage_chicken.global_position) if cage != null else -1.0])
	if cage == null:
		ok = false
		print("    [D] 笼子没有生成，跳过扣鸡 / 收回验证")
	else:
		ok = ok and cage.is_deployed() and cage.tenant == cage_chicken and cage_chicken.caged
		# 被扣住之后推 3 秒：鸡不能挪窝，也不能啄玩家
		var cage_pos: Vector3 = cage_chicken.position
		var hp_before_cage: int = player.hp
		for i in 60:
			_update_chickens(0.05)
		print("[T] 扣住后 3 秒 · 鸡位移=%.3f（应 0）· 玩家 HP %d→%d（应不变）" % [
			cage_chicken.position.distance_to(cage_pos), hp_before_cage, player.hp])
		ok = ok and cage_chicken.position.distance_to(cage_pos) < 0.01
		ok = ok and player.hp == hp_before_cage
		# 走近收回：笼子回栏，鸡恢复自由
		player.global_position = cage.global_position + Vector3(0, 0, 2.0)
		var got_cage_back: bool = _try_cage_action()
		print("[T] F 收回鸡笼 · 收回=%s · 栏内=%d（应 1）· 场上=%d（应 0）· 鸡自由=%s" % [
			str(got_cage_back), _bag_count(ITEM_CAGE), cages.size(), str(not cage_chicken.caged)])
		ok = ok and got_cage_back and _bag_count(ITEM_CAGE) == 1 and cages.is_empty()
		ok = ok and not cage_chicken.caged
	cage_chicken.queue_free()
	chickens.erase(cage_chicken)

	# ---- 5. 金币不足要拦住 ----
	coins = 10
	_look_at_item("boss_egg")
	_try_shop()
	print("[T] 金币不足拦截 · 栏内=%d（应还是 1）· 金币=%d" % [_bag_count(ITEM_BOSS_EGG), coins])
	ok = ok and _bag_count(ITEM_BOSS_EGG) == 1 and coins == 10

	# ---- 6. 切到装蛋的格子：手上换成蛋，枪自动收起 ----
	var egg_slot: int = _bag_find(ITEM_BOSS_EGG)
	switch_cd = 0.0                       # 上面刚切过鸡笼，清掉 0.2 秒切格冷却
	_switch_slot(egg_slot)
	print("[T] 切格 · 选中第 %d 格 · 手上=%s · 弹药=%d（拿蛋时不该还挂着枪）" % [
		slot + 1, _bag_id(slot), ammo])
	ok = ok and egg_slot >= 0 and _bag_id(slot) == ITEM_BOSS_EGG and ammo == 0

	# ---- 7. 煎一颗蛋：即时出锅，直接进物品栏 ----
	player.global_position = world.oven_pos
	var e = EggScript.new()
	add_child(e)
	e.setup(99.0, 0, false)
	e.global_position = world.oven_pos + Vector3(0.9, 0.0, 0.0)
	eggs.append(e)
	var fried0: int = _bag_count(ITEM_FRIED)
	var baked: bool = _try_oven()
	print("[T] 煎蛋 · 按 F 出餐=%s · 即时（无计时）· 栏内煎蛋 %d→%d · 场上蛋 %d（应 0）" % [
		str(baked), fried0, _bag_count(ITEM_FRIED), eggs.size()])
	ok = ok and baked and _bag_count(ITEM_FRIED) == fried0 + 1 and eggs.is_empty()

	# ---- 8. 吃煎蛋：只回血，不加分不加金币 ----
	player.hp = 50
	var hp0: int = player.hp
	var score_b: int = score
	var coin_b: int = coins
	switch_cd = 0.0
	_switch_slot(_bag_find(ITEM_FRIED))
	var ate: bool = _eat_bag_fried()
	print("[T] E 吃煎蛋 · 吃下=%s · HP %d→%d（+%d）· 分 %d→%d · 金币 %d→%d（后两个该不变）" % [
		str(ate), hp0, player.hp, FRIED_HEAL, score_b, score, coin_b, coins])
	ok = ok and ate and player.hp == hp0 + FRIED_HEAL
	ok = ok and score == score_b and coins == coin_b
	ok = ok and _bag_count(ITEM_FRIED) == fried0

	# ---- 9. E 把 Boss 蛋放地上 → 3 分钟倒计时 → 打蛋加速 → 破壳出 Boss ----
	player.global_position = world.spawn_point()
	switch_cd = 0.0
	_switch_slot(_bag_find(ITEM_BOSS_EGG))
	_try_e_action()
	var placed = _incubating_egg()
	var used: bool = placed != null
	print("[T] E 放 Boss 蛋 · 放下=%s · 栏内=%d · 地上蛋=%d · 倒计时=%.1f 秒（应 %.0f）" % [
		str(used), _bag_count(ITEM_BOSS_EGG), incubators.size(),
		placed.left if placed != null else -1.0, BossIncubatorScript.HATCH_TIME])
	ok = ok and used and _bag_count(ITEM_BOSS_EGG) == 0 and incubators.size() == 1
	ok = ok and placed != null and absf(placed.left - BossIncubatorScript.HATCH_TIME) < 0.01
	# 准星真的能打中地上的蛋（走 _raycast_shot，不是直接调 damage）
	player.look_at_point(placed.global_position + Vector3(0, BossIncubatorScript.CENTER_DY, 0))
	player.rotation.y = player.yaw              # headless 没跑物理帧：手动把视角同步到相机
	player.camera.rotation.x = player.pitch
	var ray_before: float = placed.left
	_raycast_shot(int(WeaponViewScript.DEFS["rifle"]["dmg"]), 70.0)
	print("[T] 步枪射线打蛋 · 孵化 %.1f→%.1f 秒（应 -5.0）" % [ray_before, placed.left])
	ok = ok and absf((ray_before - placed.left) - 5.0) < 0.2
	# 自然走 1 秒：倒计时要真的在动
	var tick_before: float = placed.left
	_update_incubators(1.0)
	print("    自然计时 · 剩余 %.2f 秒（应 %.2f）" % [placed.left, tick_before - 1.0])
	ok = ok and absf(placed.left - (tick_before - 1.0)) < 0.05
	# 按伤害加速：步枪 42 伤 = 5 秒；手枪 25 伤按比例 ≈ 2.98 秒
	var before_hit: float = placed.left
	var cut_rifle: float = placed.damage(float(WeaponViewScript.DEFS["rifle"]["dmg"]))
	var cut_pistol: float = placed.damage(float(WeaponViewScript.DEFS["pistol"]["dmg"]))
	print("[T] 打蛋加速 · 步枪 %.0f 伤 → -%.2f 秒（应 5.00）· 手枪 %.0f 伤 → -%.2f 秒（应 %.2f）" % [
		float(WeaponViewScript.DEFS["rifle"]["dmg"]), cut_rifle,
		float(WeaponViewScript.DEFS["pistol"]["dmg"]), cut_pistol,
		float(WeaponViewScript.DEFS["pistol"]["dmg"]) * 5.0 / float(WeaponViewScript.DEFS["rifle"]["dmg"])])
	ok = ok and BossIncubatorScript.RIFLE_DMG == float(WeaponViewScript.DEFS["rifle"]["dmg"])
	ok = ok and absf(cut_rifle - 5.0) < 0.01
	ok = ok and absf(cut_pistol - float(WeaponViewScript.DEFS["pistol"]["dmg"]) * 5.0
		/ float(WeaponViewScript.DEFS["rifle"]["dmg"])) < 0.01
	ok = ok and placed.left < before_hit
	# 把剩下的时间打光 → 破壳
	var guard := 0
	while not placed.done and guard < 400:
		placed.damage(120.0)
		guard += 1
	_update_incubators(0.05)
	print("[T] 破壳 · 鲨鱼鸡=%d · 宠物=%d · Boss 血量 %d / %d · 移速 %.2f（玩家走 5.15 / 冲刺 7.30）" % [
		sharks.size(), pets.size(),
		sharks[0].hp if sharks.size() > 0 else -1,
		sharks[0].max_hp if sharks.size() > 0 else -1,
		SharkScript.SPEED])
	ok = ok and sharks.size() == 1 and pets.is_empty() and incubators.is_empty()
	ok = ok and sharks[0].max_hp == 5040 and SharkScript.SPEED < PlayerScript.SPEED
	ok = ok and SharkScript.CHARGE_SPEED > PlayerScript.SPEED    # 唯一的爆发手段

	# ---- 8. 吃鸡回血（可以超过上限）----
	if sharks.size() == 1:
		var boss = sharks[0]
		boss.global_position = world.cell_center(23, 24)
		boss.hp = 4000
		var c = ChickenScript.new()
		add_child(c)
		c.setup(world, player, false, false)
		c.position = world.cell_center(27, 24)
		chickens.append(c)
		print("    [D] Boss 嵌墙=%s · 最近目标是鸡=%s" % [
			str(world.point_solid(boss.position)), str(boss._nearest_chicken() == c)])
		# 玩家先挪远，免得 Boss 改咬玩家
		player.global_position = world.cell_center(23, 12)
		for i in 200:
			_update_sharks(0.05)
		print("[T] 咬死一只鸡 · 鸡存活=%s · Boss 血 4000→%d（应 4000+504=4504）· 嗑牙=%s" % [
			str(c.alive), boss.hp, str(not c.alive)])
		ok = ok and not c.alive and boss.hp == 4000 + int(round(boss.max_hp * 0.10))
		# 再吃一只，验证可以突破上限（先把血拉到接近满）
		boss.hp = boss.max_hp - 100
		var c2 = ChickenScript.new()
		add_child(c2)
		c2.setup(world, player, false, false)
		c2.position = boss.global_position + Vector3(1.2, 0, 0)
		chickens.append(c2)
		for i in 200:
			_update_sharks(0.05)
		print("[T] 超上限回血 · Boss 血=%d / %d（应 > 上限，即 %d）" % [
			boss.hp, boss.max_hp, boss.max_hp - 100 + int(round(boss.max_hp * 0.10))])
		ok = ok and boss.hp > boss.max_hp

		# ---- 9. 咬玩家 + 冲刺撞人 ----
		boss.hp = boss.max_hp
		player.global_position = boss.global_position + Vector3(0, 0, 2.0)
		player.hp = 100
		player.hurt_cd = 0.0
		for i in 40:
			_update_sharks(0.05)
			player.hurt_cd = 0.0
		print("[T] 咬玩家 · 玩家血 100→%d（应 < 100）" % player.hp)
		ok = ok and player.hp < 100

		# ---- 10. 血条 ----
		_update_hud()
		var bar_w: float = _boss_bar.size.x
		print("[T] Boss 血条 · 可见=%s · 宽度=%.0f / 580（应可见且按血量收缩）" % [
			str(_boss_box.visible), bar_w])
		ok = ok and _boss_box.visible and bar_w > 0.0 and bar_w <= 580.0
		boss.hp = boss.max_hp / 2
		_update_hud()
		print("[T] 半血血条 · 宽度=%.0f（应约 290）" % _boss_bar.size.x)
		ok = ok and absf(_boss_bar.size.x - 290.0) < 12.0

		# ---- 11. Boss 期间不刷鸡不刷蛋 ----
		var n_egg: int = eggs.size()
		var n_spawn: int = spawned
		var sample = null
		if n_egg > 0:
			sample = eggs[0]
		var hatch_before: float = float(sample.hatch_t) if sample != null else -1.0
		_update_nests(5.0)
		_update_eggs(5.0)
		var hatch_after: float = float(sample.hatch_t) if sample != null and is_instance_valid(sample) else -1.0
		print("[T] Boss 期间刷怪闸门 · 蛋 %d→%d · spawned %d→%d · 孵化计时 %.2f→%.2f（都应不变）" % [
			n_egg, eggs.size(), n_spawn, spawned, hatch_before, hatch_after])
		ok = ok and eggs.size() == n_egg and spawned == n_spawn and hatch_before == hatch_after

		# ---- 12. 击杀 → 掉落 75 金币（蛋价的一半）+ 1 颗鲨鱼鸡宝宝蛋 ----
		var coin_before: int = coins
		var baby_before: int = _bag_count(ITEM_PET_EGG)
		var pick_before: int = pickups.size()
		boss.take_damage(99999)
		_update_sharks(0.05)
		print("[T] 击杀 Boss · 掉落物 %d→%d（应 +2）· 场上 Boss=%d" % [
			pick_before, pickups.size(), sharks.size()])
		ok = ok and pickups.size() == pick_before + 2 and sharks.is_empty()
		var coins_pick = null
		var egg_pick = null
		for pk in pickups:
			if pk.kind == PickupScript.COINS:
				coins_pick = pk
			elif pk.kind == PickupScript.PET_EGG:
				egg_pick = pk
		print("    掉落内容 · 金币袋=%s（应 75）· 鲨鱼鸡宝宝蛋=%s（不应再掉 Boss 蛋）" % [
			str(coins_pick != null and coins_pick.amount == 75), str(egg_pick != null)])
		ok = ok and coins_pick != null and coins_pick.amount == 75 and egg_pick != null
		# 走过去捡
		if coins_pick != null:
			player.global_position = coins_pick.global_position
			_update_pickups(0.1)
			print("[T] 捡金币 · 金币 %d→%d（应 +75）" % [coin_before, coins])
			ok = ok and coins == coin_before + 75
		player.global_position = egg_pick.global_position
		_update_pickups(0.1)
		print("[T] 捡宝宝蛋 · 栏内 %d→%d（应 +1）· 落在第 %d 格" % [
			baby_before, _bag_count(ITEM_PET_EGG), _bag_find(ITEM_PET_EGG) + 1])
		ok = ok and _bag_count(ITEM_PET_EGG) == baby_before + 1 and pickups.is_empty()

		# ---- 12b. 首杀才掉宝宝蛋：同一种 Boss 再杀只掉金币 ----
		var pet_n0 := 0
		for pk2 in pickups:
			if pk2.kind == PickupScript.PET_EGG:
				pet_n0 += 1
		var pick_n0b: int = pickups.size()
		_spawn_shark(player.global_position + Vector3(3.0, 0.0, 0.0))
		sharks[0].take_damage(99999)
		_update_sharks(0.05)
		var pet_n1 := 0
		for pk3 in pickups:
			if pk3.kind == PickupScript.PET_EGG:
				pet_n1 += 1
		print("[T] 二次击杀同一只 Boss · 掉落物 %d→%d（应 +1 只给金币）· 宝宝蛋 %d→%d（应不变）" % [
			pick_n0b, pickups.size(), pet_n0, pet_n1])
		ok = ok and pickups.size() == pick_n0b + 1 and pet_n1 == pet_n0
		for pk4 in pickups:
			pk4.queue_free()
		pickups.clear()

		# ---- 13. 基因提取站：1 颗宝宝蛋孵出一只宠物 ----
		var egg_pet_before: int = _bag_count(ITEM_PET_EGG)
		_hold(ITEM_PET_EGG)                    # 兑换只认手持那格
		player.global_position = world.gene_pos
		_look_at_station("gene_pet")
		var aim_pet: String = _station_aim()
		var hatched_pet: bool = _try_station()
		print("[T] 基因站孵宠物 · 瞄准=%s · 按F=%s · 栏内宝宝蛋 %d→%d · 宠物=%d" % [
			aim_pet, str(hatched_pet), egg_pet_before, _bag_count(ITEM_PET_EGG), pets.size()])
		ok = ok and aim_pet == "gene_pet" and hatched_pet
		ok = ok and _bag_count(ITEM_PET_EGG) == egg_pet_before - 1 and pets.size() == 1

		print("[T] 宠物出生 · 宠物=%d 只 · 体型=%.2f（%.2f m ≈ 普通鸡 1.31 m 的 3/4）· 攻速=%.0f 次/秒 · 单口=%d 伤" % [
			pets.size(), PetScript.SCALE, 1.68 * PetScript.SCALE,
			PetScript.ATK_PER_SEC, PetScript.ATK_DMG])
		ok = ok and pets.size() == 1
		# 体型判据按「实际身高」算：0.97 m ≈ 普通鸡 1.31 m 的四分之三（0.70–0.80 区间）
		var pet_h: float = 1.68 * PetScript.SCALE
		ok = ok and pet_h > 1.31 * 0.70 and pet_h < 1.31 * 0.80
		ok = ok and PetScript.ATK_PER_SEC == 3.0
		ok = ok and PetScript.ATK_DMG * 2 >= CHICKEN_HP and PetScript.ATK_DMG < CHICKEN_HP

		# ---- 13b. 基因药剂：+10% 生命上限 / +7% 伤害 / +8% 移速 ----
		_bag_add(ITEM_PET_EGG, 1)
		_hold(ITEM_PET_EGG)
		player.global_position = world.gene_pos
		_look_at_station("gene_serum")
		var aim_serum: String = _station_aim()
		var used_serum: bool = _try_station()
		print("[T] 基因药剂 · 瞄准=%s · 注射=%s · 生命上限 %d（应 110）· 伤害倍率 %.2f（应 1.07）· 移速倍率 %.2f（应 1.08）" % [
			aim_serum, str(used_serum), player.max_hp, _dmg_mult(), player.speed_mult])
		ok = ok and aim_serum == "gene_serum" and used_serum and player.max_hp == 110
		ok = ok and absf(_dmg_mult() - 1.07) < 0.001 and absf(player.speed_mult - 1.08) < 0.001

		# ---- 13c. 装备兑换站：1 颗宝宝蛋换鲨鱼榴弹 ----
		_bag_add(ITEM_PET_EGG, 1)
		_hold(ITEM_PET_EGG)
		player.global_position = world.gear_pos
		_look_at_station("gear_shark")
		var aim_gun: String = _station_aim()
		var got_gun: bool = _try_station()
		print("[T] 装备兑换 · 瞄准=%s · 兑换=%s · 栏内鲨鱼榴弹=%d · 弹匣=%d" % [
			aim_gun, str(got_gun), _bag_count(ITEM_SHARK_GUN),
			int(mag_by.get(ITEM_SHARK_GUN, -1))])
		ok = ok and aim_gun == "gear_shark" and got_gun and _bag_count(ITEM_SHARK_GUN) == 1

		# ---- 13d. 鲨鱼榴弹：弹体咬鸡 → 咀嚼 3 秒 → 自行消失 ----
		var dummy2 = ChickenScript.new()
		add_child(dummy2)
		dummy2.setup(world, player, false, false)
		dummy2.global_position = world.cell_center(23, 24)
		chickens.append(dummy2)
		var gren = SharkGrenadeScript.new()
		add_child(gren)
		gren.setup(world, self)
		gren.global_position = dummy2.global_position + Vector3(1.8, 0.30, 0)
		gren.launch(Vector3.ZERO, 120)
		for i in 24:
			gren._physics_process(0.05)
		print("[T] 鲨鱼榴弹 · 鸡存活=%s（应 false）· 咀嚼中=%s · 咀嚼计时 %.2f 秒" % [
			str(dummy2.alive), str(gren.chewing), gren._chew_t])
		ok = ok and not dummy2.alive and gren.chewing
		for i in 70:
			gren._physics_process(0.05)
		print("[T] 咀嚼结束 · 还在跑物理=%s（应 false，3 秒后收掉）" % str(gren.is_physics_processing()))
		ok = ok and not gren.is_physics_processing()

		# ---- 13e. 鲨鱼榴弹开火：从武器定义走到弹体生成，扣 1 发 ----
		var gun_slot: int = _bag_find(ITEM_SHARK_GUN)
		slot = gun_slot
		_hand_refresh(false)
		ammo = 4
		fire_cd = 0.0
		var ammo_before: int = ammo
		_try_fire()
		var fired_body = null
		for ch in get_children():
			var sc = ch.get_script()
			if sc != null and String(sc.resource_path).ends_with("shark_grenade.gd"):
				fired_body = ch
		print("[T] 鲨鱼榴弹开火 · 弹体=%s · 弹药 %d→%d（应 −1）" % [
			str(fired_body != null), ammo_before, ammo])
		ok = ok and fired_body != null and ammo == ammo_before - 1
		if fired_body != null:
			fired_body.queue_free()

		# 两口咬死一只 25 血的普通鸡（手动推帧，看它真的会自己扑）
		if pets.size() == 1:
			var pet = pets[0]
			var dummy = ChickenScript.new()
			add_child(dummy)
			dummy.setup(world, player, false, false)
			dummy.hp = CHICKEN_HP
			dummy.max_hp = CHICKEN_HP
			dummy.died.connect(_on_chicken_died)
			player.global_position = world.cell_center(23, 24)   # 广场空地：别把假鸡摆进墙格里（宠物现在要求视线通畅）
			dummy.position = player.global_position + Vector3(1.6, 0, 0)
			chickens.append(dummy)
			pet.position = dummy.position + Vector3(-1.4, 0, 0)
			print("    [D] 宠物最近目标=假鸡:%s · 距离=%.2f · 够得着=%.2f" % [
				str(pet._nearest_chicken() == dummy), pet.position.distance_to(dummy.position),
				PetScript.LUNGE_RANGE * (1.0 + 0.55 * float(dummy.scale.x))])
			var first_hp := CHICKEN_HP
			var bitten := false
			for i in 40:
				pet.tick(0.05)
				if not bitten and dummy.hp < CHICKEN_HP:
					bitten = true
					first_hp = dummy.hp
				if not dummy.alive:
					break
			print("[T] 宠物咬鸡 · 第一口后血=%d（25−%d）· 鸡存活=%s" % [
				first_hp, PetScript.ATK_DMG, str(dummy.alive)])
			ok = ok and first_hp == CHICKEN_HP - PetScript.ATK_DMG and not dummy.alive

		# ---- 13. Boss 死后刷怪恢复 ----
		var n_after: int = eggs.size()
		spawned = 0
		spawn_acc = 0.0
		_update_nests(20.0)
		print("[T] Boss 死后刷怪恢复 · 蛋 %d→%d（应增加）· boss_alive=%s" % [
			n_after, eggs.size(), str(boss_alive())])
		ok = ok and eggs.size() > n_after and not boss_alive()

	# ---- 14. 切枪冷却 0.2 秒：连按不能刷攻速 ----
	_bag_init()
	switch_cd = 0.0
	_switch_slot(1)
	var s_knife: int = slot
	_switch_slot(0)                        # 冷却中：应被拒
	print("[T] 切刀冷却 · 切到第%d格 · 立刻再切仍=%d · 冷却=%.2f 秒（应 0.20）" % [
		s_knife + 1, slot + 1, switch_cd])
	ok = ok and s_knife == 1 and slot == 1 and absf(switch_cd - SWITCH_CD) < 0.001
	_update_weapon(SWITCH_CD + 0.02)       # 推掉冷却
	_switch_slot(0)
	print("[T] 冷却结束后切回 · 当前第%d格（应为 1）" % (slot + 1))
	ok = ok and slot == 0
	# 挥一刀 → 连切 → 射击冷却必须原样保留（旧版切枪会把它清零，于是连切＝无限攻速）
	player.alive = true
	player.hp = 100
	switch_cd = 0.0
	_switch_slot(1)
	fire_cd = 0.0
	_try_fire()
	var cd_after: float = fire_cd
	switch_cd = 0.0
	_switch_slot(0)
	switch_cd = 0.0
	_switch_slot(1)
	print("[T] 连切两次后的挥刀冷却 · %.2f→%.2f（应完全不变，且 ≈0.40）" % [cd_after, fire_cd])
	ok = ok and absf(fire_cd - cd_after) < 0.001 and cd_after > 0.35

	# ---- 15. 鸡窝里的蛋：孵出来之前可以收进物品栏 ----
	_bag_init()
	player.global_position = world.spawn_point()
	player.hp = 40
	var raw = EggScript.new()
	add_child(raw)
	raw.setup(30.0, 0, false)
	raw.global_position = player.global_position + Vector3(0.8, 0.0, 0)
	eggs.append(raw)
	var eggs_before: int = eggs.size()
	var took: bool = _try_take_egg()
	print("[T] 收蛋 · 收进物品栏=%s · 场上蛋 %d→%d · 栏内生蛋=%d" % [
		str(took), eggs_before, eggs.size(), _bag_count(ITEM_EGG)])
	ok = ok and took and eggs.size() == eggs_before - 1 and _bag_count(ITEM_EGG) == 1

	# ---- 16. 物品栏里的蛋上锅 → 煎蛋只回血，不加分不加金币 ----
	player.global_position = world.oven_pos
	var score0: int = score
	var coin0b: int = coins
	var fried_before: int = _bag_count(ITEM_FRIED)
	_hold(ITEM_EGG)                        # 煎蛋只吃手上那格的生蛋
	var baked2: bool = _try_oven()
	print("[T] 栏内蛋上锅 · 煎=%s · 栏内生蛋=%d（应 0）· 栏内煎蛋 %d→%d" % [
		str(baked2), _bag_count(ITEM_EGG), fried_before, _bag_count(ITEM_FRIED)])
	ok = ok and baked2 and _bag_count(ITEM_EGG) == 0 and _bag_count(ITEM_FRIED) == fried_before + 1
	player.hp = 40
	var hp_before: int = player.hp
	_hold(ITEM_FRIED)
	_try_eat()
	print("[T] 吃煎蛋 · HP %d→%d（+%d）· 分 %d→%d · 金币 %d→%d（都该不变）" % [
		hp_before, player.hp, FRIED_HEAL, score0, score, coin0b, coins])
	ok = ok and player.hp == hp_before + FRIED_HEAL
	ok = ok and score == score0 and coins == coin0b

	# ---- 17. 物品栏塞满时捡蛋：蛋必须留在原地，不能凭空消失 ----
	_bag_init()
	for i in BAG_SLOTS:
		_bag_set(i, ITEM_BOSS_EGG, 9)
	var pk = PickupScript.new()
	add_child(pk)
	pk.setup(PickupScript.BOSS_EGG, 1)
	pk.global_position = player.global_position
	pickups.append(pk)
	_update_pickups(0.1)
	print("[T] 满栏捡蛋 · 地上还剩 %d 个（应 1）· 已收走=%s（应 false）" % [
		pickups.size(), str(pk.picked)])
	ok = ok and pickups.size() == 1 and not pk.picked
	for p_ in pickups:
		p_.queue_free()
	pickups.clear()

	# ---- 18. 叠加溢出：一格装不下要接着放进下一格 ----
	_bag_init()
	_bag_set(0, ITEM_EGG, 8)
	var last: int = _bag_add(ITEM_EGG, 5)
	print("[T] 叠加溢出 · 格1=%d 格3=%d 落格=%d（应 9 / 4 / 3；格2 是小刀）" % [
		_bag_n(0), _bag_n(2), last + 1])
	ok = ok and _bag_n(0) == 9 and _bag_n(2) == 4 and last == 2

	# ---- 19. 物品栏塞满 → 煎蛋码到锅旁的桌上，最多 9 个（第 10 颗不消耗） ----
	_bag_init()
	for i in BAG_SLOTS:
		_bag_set(i, ITEM_BOSS_EGG, 9)          # 五格全满，一颗生蛋都没有
	player.global_position = world.oven_pos
	var eggs_n0: int = eggs.size()
	for k in 10:
		var ge = EggScript.new()
		add_child(ge)
		ge.setup(99.0, 0, false)
		ge.global_position = world.oven_pos + Vector3(0.9, 0.0, 0.0)
		eggs.append(ge)
		_try_oven()
	print("[T] 满栏煎蛋 · 桌上=%d / %d（应 9）· 生蛋 %d→%d（+10 摆的 −9 煎掉，第 10 颗不消耗）· 栏内煎蛋=%d（应 0）" % [
		world.table_count(), world.table_cap(), eggs_n0, eggs.size(), _bag_count(ITEM_FRIED)])
	ok = ok and world.table_count() == 9 and eggs.size() == eggs_n0 + 1 and _bag_count(ITEM_FRIED) == 0

	# ---- 20. 腾出格子再按 F：先取回桌上的煎蛋 ----
	_bag_init()
	var back: bool = _try_oven()
	print("[T] 取回桌上煎蛋 · 执行=%s · 栏内煎蛋=%d（应 9）· 桌上=%d（应 0）" % [
		str(back), _bag_count(ITEM_FRIED), world.table_count()])
	ok = ok and back and _bag_count(ITEM_FRIED) == 9 and world.table_count() == 0
	for g in eggs:
		if is_instance_valid(g):
			g.queue_free()
	eggs.clear()

	# ---- 21. Q 丢东西：一次丢 1 个，落在脚前，冷却内不自动捡回 ----
	_bag_init()
	_bag_set(2, ITEM_FRIED, 3)
	_hold(ITEM_FRIED)
	var pick_q0: int = pickups.size()
	var dropped: bool = _drop_held()
	print("[T] Q 丢东西 · 丢出=%s · 手上煎蛋 %d（应 2）· 地上 %d→%d · 种类=%s" % [
		str(dropped), _bag_n(slot), pick_q0, pickups.size(),
		pickups[pickups.size() - 1].kind if not pickups.is_empty() else "-"])
	ok = ok and dropped and _bag_n(slot) == 2 and pickups.size() == pick_q0 + 1
	ok = ok and not pickups.is_empty() and pickups[pickups.size() - 1].kind == ITEM_FRIED
	ok = ok and pickups[pickups.size() - 1].pick_delay > 0.0
	player.global_position = pickups[pickups.size() - 1].global_position
	_update_pickups(0.1)
	print("    冷却内不自动捡 · 手上煎蛋=%d（应还是 2）" % _bag_n(slot))
	ok = ok and _bag_n(slot) == 2
	for i in 22:
		_update_pickups(0.1)
	print("    冷却过去再捡 · 手上煎蛋=%d（应 3）· 地上=%d（应 0）" % [_bag_n(slot), pickups.size()])
	ok = ok and _bag_n(slot) == 3 and pickups.is_empty()

	# ---- 22. 兑换发货不顶掉手里那格：宠物蛋在手上，新枪要落到别的空格 ----
	_bag_init()
	_bag_set(2, ITEM_PET_EGG, 1)
	_hold(ITEM_PET_EGG)
	var gun_at: int = _bag_add(ITEM_SHARK_GUN, 1, false)
	print("[T] 兑换落点 · 手上第 %d 格=宝宝蛋 · 新枪落在第 %d 格（应 4，不能顶掉蛋）" % [
		slot + 1, gun_at + 1])
	ok = ok and gun_at == 3 and _bag_id(2) == ITEM_PET_EGG

	# ---- 23. 开智鸡：普通鸡里 18% 出；靠近玩家时冲刺（+20% 移速）+ S 形走位 ----
	seed(20261204)                        # 固定随机源，出现率这一条可复现
	var chicken_before: int = chickens.size()
	for i in 40:
		var he = EggScript.new()
		add_child(he)
		he.setup(60.0, 0, false)
		he.global_position = player.global_position + Vector3(2.0, 0.0, 0.0)
		eggs.append(he)
		_hatch(he)
	var smart_n := 0
	for i in range(chicken_before, chickens.size()):
		if chickens[i].smart:
			smart_n += 1
	var hatched_n: int = chickens.size() - chicken_before
	print("[T] 开智鸡出现率 · 孵 %d 只普通鸡 · 开智 %d 只（18%% 应约 7 只，判 3–16）" % [hatched_n, smart_n])
	ok = ok and hatched_n == 40 and smart_n >= 3 and smart_n <= 16

	# 行为：强制冲刺 1 秒，路径长度应 ×1.2，且横向左右摆出 S 形
	var ch = ChickenScript.new()
	add_child(ch)
	ch.setup(world, player, false, false)
	ch.speed = 2.0
	var home: Vector3 = world.cell_center(21, 21)
	player.global_position = home + Vector3(0.0, 0.0, 6.0)
	ch.global_position = home
	ch.smart = true
	ch._dash_t = 99.0                     # 钉住冲刺状态，别让 50% 掷骰干扰测量
	var path_dash := 0.0
	var prev: Vector3 = ch.global_position
	var lat_sign := 0.0
	var max_lat := 0.0
	var flips := 0
	for i in 30:
		ch.physics_tick(0.05)
		path_dash += prev.distance_to(ch.global_position)
		prev = ch.global_position
		var lat: float = ch.global_position.x - home.x
		max_lat = maxf(max_lat, absf(lat))
		if absf(lat) > 0.08:                     # 只看有明显偏移的帧，避免过零点抖成噪声
			var sg := signf(lat)
			if lat_sign != 0.0 and sg != lat_sign:
				flips += 1
			lat_sign = sg
	ch.global_position = home
	ch.smart = false
	ch._dash_t = 0.0
	ch._dashing = false
	ch._stuck_t = 0.0
	prev = home
	var path_norm := 0.0
	for i in 30:
		ch.physics_tick(0.05)
		path_norm += prev.distance_to(ch.global_position)
		prev = ch.global_position
	var ratio: float = path_dash / maxf(path_norm, 0.001)
	print("[T] 开智鸡冲刺 · 1.5 秒路程 %.2f m / 常态 %.2f m = ×%.2f（应 1.20）· 横向最远 %.2f m（应 >0.2）· 左右翻面 %d 次（应 ≥1）" % [
		path_dash, path_norm, ratio, max_lat, flips])
	ok = ok and ratio > 1.10 and ratio < 1.30
	ok = ok and max_lat > 0.20 and flips >= 1
	ch.queue_free()
	chickens.erase(ch)
	for i in range(chicken_before, chickens.size()):
		if is_instance_valid(chickens[i]):
			chickens[i].queue_free()
	chickens.resize(chicken_before)

	print("[T] ===== %s =====" % ("商店链路全部通过" if ok else "有失败项"))
	preload("res://scripts/check_exit.gd").finish(get_tree(), self, 0 if ok else 1)



## 采景用：验证红色三角和白色刀痕到底有没有真的画到屏幕上
## 清掉鸡和蛋，否则白色鸡毛会污染「白色像素」的统计
## 把手上的那格切到某个物品（测试用：直改 slot，绕过 0.2 秒切格冷却与 mode 判断）
func _hold(id: String) -> void:
	var at: int = _bag_find(id)
	if at < 0:
		return
	slot = at
	_hand_refresh(false)
	_hotbar_dirty()


func _hitfx_preview(mode: String) -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_clear_all()
	# 精确等 20 帧再触发：刀光要到劈砍段（约 96 ms 后）才出，12 帧太早。
	# 留足余量，基线帧（3-12）和触发帧（16+）之间不会串。
	for i in 20:
		await get_tree().process_frame
	if mode == "mark":
		hit_fx.marker(false, false)          # 白色斜线（普通命中）
		hit_fx.set_process(false)            # 冻结在 t=1，截图一定能捕到
		print("[HITFX] mark t=%.2f size=%s" % [hit_fx.marker_t, hit_fx.size])
	elif mode == "head":
		hit_fx.marker(false, true)           # 亮红斜线（爆头）
		hit_fx.set_process(false)            # 冻结，否则录音慢的时候两帧就衰减完了
		print("[HITFX] head t=%.2f size=%s" % [hit_fx.marker_t, hit_fx.size])
	else:
		hit_fx.slash()
		hit_fx.set_process(false)
		# 刀光已改为 weapon_view 的 3D 弧形闪光：切到小刀并触发挥刀，让验收帧能捕到刀光
		if weapon_view != null:
			weapon_view.show_weapon("knife")
			weapon_view.melee_swing()
		print("[HITFX] slash t=%.2f size=%s" % [hit_fx.slash_t, hit_fx.size])




var _k_strike := -1
var _k_hit := -1


## --knife-check：headless 断言。姿态收势 / 信号时机 / 拖尾样本数 / 刀光留在世界空间 / 命中帧结算。
func _knife_check() -> void:
	_start_game()
	for i in 4:
		await get_tree().process_frame
	_clear_all()
	var fails := PackedStringArray()
	var wv = weapon_view
	if wv == null:
		print("[KNIFE] ===== weapon_view 为空")
		get_tree().quit(1)
		return
	wv.show_weapon("knife")
	await get_tree().process_frame
	wv.swing_strike.connect(func(k: int) -> void: _k_strike = k)
	wv.swing_hit.connect(func(k: int) -> void: _k_hit = k)

	var surfaces := 0
	var triangles := 0
	var visible_meshes: Array[Node] = wv.model_root.find_children("*", "MeshInstance3D", true, false)

	for node in visible_meshes:
		var mesh: Mesh = node.mesh
		if mesh == null:
			continue
		surfaces += mesh.get_surface_count()
		for surface in mesh.get_surface_count():
			var arrays := mesh.surface_get_arrays(surface)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			triangles += indices.size() / 3
	print("[KNIFE] 武器+手套+手臂：%d 三角面 / %d surfaces（旧版 8）" % [triangles, surfaces])
	if surfaces > 9 or triangles > 500:
		fails.append("第一人称模型超出三角面/draw call预算")

	# 正握构图与肤色不能随美术调参退回深色托刀。
	var idle_transform: Transform3D = wv.idle_xform()
	var document: Dictionary = wv.motion_document()
	var idle_frame: Dictionary = document["clips"]["idle"]["frames"][0]
	if not idle_transform.basis.is_equal_approx(wv.design_basis(Vector3(idle_frame["angles_deg"][0],idle_frame["angles_deg"][1],idle_frame["angles_deg"][2]))):
		fails.append("待机未使用用户导出的欧拉角")
	if wv.arm_root.visible:
		fails.append("v5 一体手臂仍叠加旧 IK 手臂")
	var hand: MeshInstance3D = wv.model_root.get_node_or_null("KnifeHand")
	if hand == null or hand.material_override != wv._knife_skin():
		fails.append("小刀裸手未使用原肤色材质")

	# Authored attack endpoints can differ from idle (notably the thrust's start roll).
	# Completion must display the separate idle clip instead of a stale attack end.
	for kind in 3:
		wv.slash_kind=kind;wv.swing=1.0;wv._process(0.0)
		var actual: Transform3D=wv.arm_motion.transform*wv.wrist.transform*wv.holder.transform
		var expected:=idle_transform
		expected.basis=expected.basis*Basis.from_scale(Vector3.ONE*wv.KNIFE_SCALE)
		if not actual.is_equal_approx(expected):fails.append("kind %d：攻击结束未显示用户待机"%kind)

	# 2) 每招按 60fps 推完整刀：信号时机 + 拖尾样本数
	for kind in 3:
		wv.slash_kind = (kind + 2) % 3          # melee_swing 会 +1
		_k_strike = -1
		_k_hit = -1
		wv.melee_swing()
		if wv.slash_kind != kind:
			fails.append("招式循环错位：期望 %d 实得 %d" % [kind, wv.slash_kind])
		var peak := 0
		var frames := 0
		while wv.swing < 1.0 and frames < 200:
			wv._process(1.0 / 60.0)
			peak = maxi(peak, wv._t_count)
			frames += 1
		if _k_strike != kind:
			fails.append("kind %d：没收到 swing_strike" % kind)
		if _k_hit != kind:
			fails.append("kind %d：没收到 swing_hit" % kind)
		if peak < 8 or peak > wv.TRAIL_CAP:
			fails.append("kind %d：拖尾样本数 %d 不在 [8, %d]" % [kind, peak, wv.TRAIL_CAP])
		print("[KNIFE] kind %d：%d 帧推完，拖尾峰值 %d 样本" % [kind, frames, peak])

	# 3) 刀光必须留在世界空间：转视角不能把它带走
	if not wv.slash_fx.top_level:
		fails.append("slash_fx 不是 top_level，刀光会跟着相机转")
	wv.slash_kind = 2
	wv.melee_swing()
	while wv.swing < wv.TRAIL_EMIT1:
		wv._process(1.0 / 60.0)
	if wv._t_count < 2:
		fails.append("劈砍段没采到拖尾样本")
	else:
		var head: int = (wv._t_head + wv._t_count - 1) % wv.TRAIL_CAP
		var world_before: Vector3 = wv._t_out[head]
		var cam_local_before: Vector3 = wv.global_transform.affine_inverse() * world_before
		player.yaw += PI * 0.5
		player.rotation.y = player.yaw
		await get_tree().process_frame
		var cam_local_after: Vector3 = wv.global_transform.affine_inverse() * world_before
		var local_shift := cam_local_before.distance_to(cam_local_after)
		var world_shift := world_before.distance_to(wv._t_out[head])
		print("[KNIFE] 转身 90°：样本世界位移 %.4f m，相机空间位移 %.3f m" % [world_shift, local_shift])
		if world_shift > 0.001:
			fails.append("转身把刀光的世界坐标改了：%.4f m" % world_shift)
		if local_shift < 0.30:
			fails.append("刀光没留在世界里：转身后相机空间位移只有 %.3f m" % local_shift)
		if not wv.slash_fx.global_transform.is_equal_approx(Transform3D.IDENTITY):
			fails.append("slash_fx 的 global_transform 不是单位阵")

	# 连招缓存只能在最后 0.18s 开启，并且切枪会清理。
	wv.swing = 0.1
	wv.queue_melee()
	if wv.take_melee_buffer():
		fails.append("起手阶段错误接受连招缓存")
	wv.swing = 0.6
	wv.queue_melee()
	if not wv.take_melee_buffer() or wv.take_melee_buffer():
		fails.append("连招缓存丢失或重复消费")
	wv.queue_melee()
	wv.show_weapon("pistol")
	if wv.take_melee_buffer() or not wv.wrist.transform.is_equal_approx(Transform3D.IDENTITY):
		fails.append("切枪未清理小刀分层变换/缓存")
	wv.show_weapon("knife")
	for kind in 3:
		var hit_ms: float = wv.swing_hit_s(kind) * wv.SWING_SEC * 1000.0
		if hit_ms < 70.0 or hit_ms > 90.0:
			fails.append("命中帧超出 70–90ms")
	wv.melee_swing()
	wv._process(0.08)
	var chain: Transform3D = wv.arm_motion.transform * wv.wrist.transform * wv.holder.transform
	var expected: Transform3D = wv.swing_xform(wv.swing, wv.slash_kind)
	if chain.origin.distance_to(expected.origin) > 0.001:
		fails.append("手腕/前臂分层后握柄支点偏离")

	var live_hand := wv.model_root.get_node("KnifeHand") as MeshInstance3D
	var grip_camera: Vector3 = wv.to_local(wv.holder.to_global(wv.KNIFE_GRIP_MODEL))
	var hand_grip: Vector3 = wv.to_local(live_hand.to_global(wv.knife_hand_grip_local()))
	var forearm_end: Vector3 = wv.to_local(live_hand.to_global(Vector3(0.0, wv.KNIFE_HAND_SIZE.y * 0.5, 0.0)))
	if grip_camera.distance_to(hand_grip) > 0.001:
		fails.append("手臂握持端未连接刀柄")
	if not live_hand.transform.is_equal_approx(Transform3D(Basis.IDENTITY, wv.KNIFE_HAND_CENTER)):
		fails.append("手臂未与刀共用查看器装配关系")

	# 4) 伤害必须在命中帧才结算：点击瞬间不结算，推到命中帧才结算
	_clear_all()
	_switch_slot(1)
	wv.show_weapon("knife")
	await get_tree().process_frame
	var tc = ChickenScript.new()
	add_child(tc)
	tc.setup(world, player, false, false)
	tc.position = Vector3(player.position.x, 0.0, player.position.z) \
		- player.camera.global_transform.basis.z * 1.2
	tc.hp = 25
	tc.max_hp = 25
	tc.died.connect(_on_chicken_died)
	chickens.append(tc)
	if chickens.is_empty():
		fails.append("没能生成测试鸡")
	else:
		var c = chickens[0]
		c.hp = 25
		fire_cd = 0.0
		_try_fire()
		if not _melee_pending:
			fails.append("点击后没有挂起近战结算")
		if not c.alive:
			fails.append("伤害在点击瞬间就结算了（应该在劈砍命中帧）")
		var guard := 0
		while _melee_pending and guard < 200:
			wv._process(1.0 / 60.0)
			guard += 1
		if c.alive:
			fails.append("推到命中帧后鸡还没死")
		print("[KNIFE] 命中帧结算：点击后 %d 帧击杀" % guard)

	if fails.is_empty():
		print("[KNIFE] ===== 全部通过")
	else:
		for f in fails:
			print("[KNIFE] 失败：", f)
		print("[KNIFE] ===== %d 项失败" % fails.size())
	preload("res://scripts/check_exit.gd").finish(get_tree(), self, 0 if fails.is_empty() else 1)


## --knife-swing：采景用。三招依次触发并打印拖尾样本数；第四刀挥到一半转身 90°，
## 让录屏里能直接看到刀光留在原地而不是跟着视角走。
func _knife_swing_capture() -> void:
	_start_game()
	for i in 4:
		await get_tree().process_frame
	_clear_all()
	_switch_slot(1)
	await get_tree().process_frame
	await get_tree().process_frame
	weapon_view.show_weapon("knife")
	await get_tree().process_frame
	# 先留 0.75 秒待机，再以真实 0.40 秒间隔录五连击。
	for f in 45:
		await get_tree().process_frame
	for i in 5:
		weapon_view.melee_swing()
		var peak := 0
		for f in 24:
			await get_tree().process_frame
			peak = maxi(peak, weapon_view._t_count)
		print("[KNIFE] 第 %d 刀 kind=%d 拖尾峰值 %d 样本" % [i + 1, weapon_view.slash_kind, peak])
	# 第四刀：挥到劈砍段中段再转身，刀光应该留在原地
	weapon_view.melee_swing()
	for f in 10:
		await get_tree().process_frame
	var head: int = (weapon_view._t_head + weapon_view._t_count - 1) % weapon_view.TRAIL_CAP
	var before: Vector3 = weapon_view._t_out[head]
	player.yaw += PI * 0.5
	player.rotation.y = player.yaw
	for f in 30:
		await get_tree().process_frame
	print("[KNIFE] 第 4 刀 kind=%d 转身 90°：头部样本世界位移 %.4f m" % [
		weapon_view.slash_kind, before.distance_to(weapon_view._t_out[head])])


## 采景用：把 3 只鸡丢到玩家正前方，检查隔墙轮廓到底有没有画出来
func _xray_preview() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_clear_all()
	# 找东南西北四个方向上最近的一堵墙，把镜头转过去，再把鸡塞到墙后面
	var pc: Vector2i = world.world_to_cell(player.position)
	var dirs := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
	var wall_cell := Vector2i(-9999, -9999)
	var wall_dir := Vector2i.ZERO
	for d in range(1, 8):
		for k in 4:
			var dv: Vector2i = dirs[k]
			if world.is_wall(pc.x + dv.x * d, pc.y + dv.y * d):
				wall_cell = Vector2i(pc.x + dv.x * d, pc.y + dv.y * d)
				wall_dir = dv
				break
		if wall_dir != Vector2i.ZERO:
			break

	var base_cell: Vector3
	var where := ""
	var side := Vector3.ZERO
	if wall_dir != Vector2i.ZERO:
		player.yaw = atan2(-float(wall_dir.x), -float(wall_dir.y))
		base_cell = world.cell_center(wall_cell.x + wall_dir.x, wall_cell.y + wall_dir.y)
		side = Vector3(-float(wall_dir.y), 0.0, float(wall_dir.x))
		where = "墙后（墙在 %s，朝 %s 看）" % [str(wall_cell), str(wall_dir)]
	else:
		base_cell = player.position + Vector3(0, 0, -3.5)
		where = "正前方 3.5 米（附近没找到墙）"
	waiting_clear = true        # 采景：模拟清场阶段，才会点亮头顶光点
	for i in 3:
		var c = ChickenScript.new()
		add_child(c)
		c.setup(world, player, false)
		c.position = base_cell + side * float(i - 1) * 1.2
		chickens.append(c)
	await get_tree().process_frame
	_update_xray()
	print("[XRAY] 3 只鸡放在 %s · 透视=%s · 距玩家 %.1f 米" % [
		where, xray_on,
		Vector2(chickens[0].position.x - player.position.x,
			chickens[0].position.z - player.position.z).length()])
	# 半秒后彻底关掉（连 _update_xray 也停手），拿前后两帧对比
	await get_tree().create_timer(0.55).timeout
	xray_at = 0
	_update_xray()
	print("[XRAY] 光点已熄灭，对比帧开始")


## 采景用：强制切到夜空并抬头看天窗，配合 --write-movie 截图检查星星/满月
func _night_preview() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	if _sky_tween != null and _sky_tween.is_valid():
		_sky_tween.kill()
	_sky_is_day = false
	_set_sky_factor(0.0)
	# 站到空旷场所（ARENA 有天窗），直接设 pitch/yaw 抬头看天
	# （write-movie 下 look_at_point 依赖 physics，不稳定；直接设角度更可靠）
	var a: Vector3 = world.cell_center(world.ARENA.position.x + 3, world.ARENA.position.y + 3)
	player.global_position = Vector3(a.x, 0.0, a.z)
	player.velocity = Vector3.ZERO
	player.yaw = 0.0
	player.pitch = 1.30                     # 接近垂直抬头，看天顶的满月
	# 采景时 physics 可能不推进，手动把球心挪到玩家，保证方向以相机为原点
	if _sky_dome != null:
		_sky_dome.global_position = player.global_position
	print("[NIGHT] 夜空采景：day_factor=%.2f 抬头看天顶" % _sky_day)


## 采景用：直接开局并弹出设置页，方便截图检查排版
func _ui_preview() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_open_settings()
	print("[UI] 设置页已弹出")


## 采景用：打开设置页并切到指定页签，逐个页签截图查排版（--ui-tab N）
func _ui_tab_preview(ti: int) -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_open_settings()
	await get_tree().process_frame
	var tabs: TabContainer = settings_menu.get("_tabs")
	if tabs != null:
		tabs.current_tab = clampi(ti, 0, tabs.get_tab_count() - 1)
		print("[UI] 设置页 · 页签 %d/%d · 名称=%s" % [
			tabs.current_tab, tabs.get_tab_count(), tabs.get_tab_title(tabs.current_tab)])
	else:
		print("[UI] 未取到 _tabs，仍在默认页签")


## 采景/排障用：打印 HUD 各控件的实际屏幕矩形，用来核对多分辨率下是否互相压住
func _hud_rect_preview() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	_update_hud()
	await get_tree().process_frame
	print("[RECT] 视口=%s" % str(get_viewport().get_visible_rect().size))
	var named := {
		"卡片_左": _card_score, "卡片_右": _card_right, "卡片_血": _card_hp, "卡片_弹": _card_ammo,
		"SCORE": _lb_score, "COINS": _lb_coins, "DAY": _lb_day, "INFO": _lb_info,
		"HATCH": _lb_hatch, "HP文字": _lb_hp, "AMMO": _lb_ammo, "血条": _hp_bar,
	}
	for k in named:
		var c: Control = named[k]
		if c == null:
			continue
		print("[RECT] %-8s pos=(%6.1f,%6.1f) size=(%6.1f,%6.1f) right=%6.1f bottom=%6.1f" % [
			k, c.position.x, c.position.y, c.size.x, c.size.y,
			c.position.x + c.size.x, c.position.y + c.size.y])
	if hotbar != null:
		print("[RECT] %-8s pos=(%6.1f,%6.1f) size=(%6.1f,%6.1f) right=%6.1f" % [
			"物品栏", hotbar.position.x, hotbar.position.y, hotbar.size.x, hotbar.size.y,
			hotbar.position.x + hotbar.size.x])


## 排障用：连射时打印垂直累积后坐力，定位「射一会就没后坐力」
func _recoil_probe() -> void:
	_start_game()
	await get_tree().process_frame
	await get_tree().process_frame
	var guns := ["pistol", "rifle", "shark_gun"]
	for gun in guns:
		var def: Dictionary = WeaponViewScript.DEFS[gun]
		var cfg: Dictionary = def.get("recoil", {})
		var amount: float = float(def.get("kick", 0.0))
		var interval: float = float(def.get("interval", 0.1))
		var line := "[-PROBE] %-10s 间隔=%.3fs 每枪累积朝向(pitch+recoil+pulse，渲染钳在 %.3f)：" % [
			gun, interval, player.VIEW_PITCH_MAX]
		var always_grows: bool = true
		var prev_recoil: float = 0.0
		player.recoil = 0.0
		player.recoil_pulse = 0.0
		player.pitch = 0.0
		for i in 30:
			# 模拟两枪之间的真实时间流逝：脉冲衰减，累积 recoil 不动
			player.recoil_pulse *= exp(-interval * player.pulse_rate)
			if player.recoil_pulse < 0.00001: player.recoil_pulse = 0.0
			var before_view: float = player.pitch + player.recoil + player.recoil_pulse
			player.apply_recoil(amount, cfg)
			var after_view: float = player.pitch + player.recoil + player.recoil_pulse
			if player.recoil <= prev_recoil:
				always_grows = false
			prev_recoil = player.recoil
			if i < 4 or i in [14, 15, 29]:
				line += "%.4f(+%.4f) " % [after_view, after_view - before_view]
		print(line)
		print("[-PROBE]   30 发后累积=%.4f rad（无上限，持续增长=%s）" % [
			player.recoil, str(always_grows)])

	# 压枪抵扣：下压视角必须能把累积值放掉，给后续射击腾空间
	player.recoil = 0.20
	player.recoil_pulse = 0.0
	player.pitch = 0.0
	var view_before: float = player.pitch + player.recoil
	player.apply_look_drop(0.08)
	var view_after: float = player.pitch + player.recoil
	# 画面 = pitch + recoil：玩家下压 0.08，画面就该精确下降 0.08（不多不少）
	var expect_view: float = view_before - 0.08
	print("[-PROBE] 压枪抵扣：recoil 0.20→%.3f pitch 0→%.3f；画面朝向 %.3f→%.3f（应=%.3f）" % [
		player.recoil, player.pitch, view_before, view_after, expect_view])
	var before_fire: float = player.recoil
	player.apply_recoil(0.014, WeaponViewScript.DEFS["pistol"]["recoil"])
	print("[-PROBE] 压枪后再开一枪：recoil %.3f→%.3f（应 >%.3f，证明后坐力复活）" % [
		before_fire, player.recoil, before_fire])
	player.recoil = 0.0
	player.recoil_pulse = 0.0
	player.pitch = 0.0


# ---------------------------------------------------------------- 演示分镜
## 自动采景：依次站到 复活点 / 近窝 / 空旷场所 / 封闭房间 / 开火，
## 配合 --write-movie 导出帧序列挑帧检查画面。
func _run_demo_shots() -> void:
	if auto_t < 0.4:
		return
	if auto_step == 0:
		auto_step = 1
		_start_game()
		print("[DEMO] 开局")
	elif auto_step == 1 and auto_t > 2.0:
		auto_step = 2
		player.look_at_point(player.global_position + Vector3(0, 1.2, -24))
		print("[DEMO] 复活点 · 看北")
	elif auto_step == 2 and auto_t > 4.0:
		auto_step = 3
		player.look_at_point(player.global_position + Vector3(24, 1.2, 0))
		print("[DEMO] 复活点 · 看东")
	elif auto_step == 3 and auto_t > 6.0:
		auto_step = 4
		_cut_to(_nearest_nest(world.spawn_point()), 7.0, 11.0)
		print("[DEMO] 近窝（西北）· 远景")
	elif auto_step == 4 and auto_t > 8.0:
		auto_step = 5
		var nn: Vector3 = _nearest_nest(world.spawn_point())
		var sp: Vector3 = nn + Vector3(0, 0, -2.0)      # 窝中心北侧 2 米，站在棚子口
		player.global_position = Vector3(sp.x, 0.0, sp.z)
		player.velocity = Vector3.ZERO
		player.look_at_point(nn + Vector3(0, 1.1, 0))
		print("[DEMO] 近窝（西北）· 棚内")
	elif auto_step == 5 and auto_t > 10.0:
		auto_step = 6
		var a: Vector3 = world.cell_center(world.ARENA.position.x + 5, world.ARENA.position.y + 5)
		_cut_to(a, 11.0, 18.0)
		print("[DEMO] 空旷场所")
	elif auto_step == 6 and auto_t > 12.5:
		auto_step = 7
		var r: Vector3 = world.cell_center(world.ROOM_A.position.x + 3, world.ROOM_A.position.y + 3)
		_cut_to(r, 5.0, 10.0)
		print("[DEMO] 封闭房间 A")
	elif auto_step == 7 and auto_t > 14.5:
		auto_step = 8
		_cut_to(_nearest_nest(player.position), 6.0, 10.0)
		print("[DEMO] 近窝（东北）· 准备开火")
	elif auto_step == 8:
		_try_fire()


## 把玩家挪到「能看见 target、距离在 [dmin,dmax] 之间」的格子上
func _cut_to(target: Vector3, dmin: float, dmax: float) -> void:
	var best := Vector3.INF
	var best_score := -1.0
	for gz in range(1, world.GRID - 1):
		for gx in range(1, world.GRID - 1):
			if world.is_wall(gx, gz):
				continue
			var p: Vector3 = world.cell_center(gx, gz)
			var d: float = p.distance_to(target)
			if d < dmin or d > dmax:
				continue
			if not world.visible_from(p + Vector3(0, 1.5, 0), target + Vector3(0, 1.2, 0)):
				continue
			var score: float = 1.0 - absf(d - (dmin + dmax) * 0.5) / maxf(dmax, 1.0)
			if score > best_score:
				best_score = score
				best = p
	if best == Vector3.INF:
		best = target + Vector3(0, 0, (dmin + dmax) * 0.5)
	player.global_position = Vector3(best.x, 0.0, best.z)
	player.velocity = Vector3.ZERO
	player.look_at_point(target + Vector3(0, 1.35, 0))


## 石门自测：0 分扣不动，补 1 分能开，开完门扇滑出去、碰撞关掉
func _check(ok: bool, label: String) -> void:
	if not ok:
		auto_failures.append(label)
		push_error(label)


func _door_selftest() -> void:
	if world.doors.is_empty():
		_check(false, "地图缺少石门")
		return
	var sp: Vector3 = world.spawn_point()
	var d: Dictionary = world.nearest_door(sp, 9999.0)
	if d.is_empty():
		_check(false, "找不到测试石门")
		return
	var c: Vector3 = d["center"]
	player.position = c + Vector3.UP * 0.06 + Vector3.UP.cross(d.axis) * 3.0
	score = 0
	_try_door()
	var denied: bool = not bool(d["opened"])
	score = 2
	var opened: bool = _try_door()
	print("[AUTO] 石门：共 %d 扇 · 0 分开不动=%s · 补 1 分开门=%s · 扣完剩 %d 分" % [
		world.doors.size(), str(denied), str(opened), score])
	_check(denied and opened and d.opened and score == 1, "开门扣分与门状态")
	player.position = Vector3(sp.x, 0.06, sp.z)
	score = 0


# ---------------------------------------------------------------- 自动测试
func _auto_tick(delta: float) -> void:
	auto_t += delta
	if mode == "playing":
		player.hp = player.max_hp     # 测试期间不死
	if demo_mode:
		_run_demo_shots()
		return
	if auto_step == 0 and auto_t > 0.4:
		auto_step = 1
		_start_game()
		print("[AUTO] 开局 day=%d quota=%d" % [day, quota])
		_door_selftest()
	elif auto_step == 1 and auto_t > 4.0:
		auto_step = 2
		print("[AUTO] 4 秒：蛋=%d 鸡=%d 场内=%d" % [eggs.size(), chickens.size(), _entity_total()])
	elif auto_step == 2 and auto_t > 4.5:
		auto_step = 3
		var n: Vector3 = _nearest_nest(player.position)
		player.position = Vector3(n.x, 0.06, n.z + 2.4)
		player.look_at_point(Vector3(n.x, 0.24, n.z))
		print("[AUTO] 传送到鸡窝 0，眼前有 %d 颗蛋" % _eggs_near(n, 3.0))
	elif auto_step == 3 and auto_t > 4.8:
		auto_step = 4
		var target_egg = _nearest_egg(3.6)
		if target_egg != null:
			player.look_at_point(target_egg.position + Vector3(0, 0.22, 0))
			print("[AUTO] 瞄准蛋 %s" % str(target_egg.position))
	elif auto_step == 4 and auto_t > 5.0:
		auto_step = 5
		for c in chickens:
			c.position = Vector3(c.position.x + 90.0, 0.0, c.position.z)   # 测试：别挡子弹
		var before := eggs.size()
		_try_fire()
		print("[AUTO] 开一枪：蛋 %d→%d  egg_kills=%d  score=%d" % [before, eggs.size(), egg_kills, score])
	elif auto_step == 5 and auto_t > 11.0:
		auto_step = 6
		var elites := 0
		for c in chickens:
			if c.elite:
				elites += 1
		print("[AUTO] 11 秒孵化后：鸡=%d 精英=%d 场内=%d" % [chickens.size(), elites, _entity_total()])
	elif auto_step == 6 and auto_t > 15.0:
		auto_step = 7
		var near := 999.0
		for c in chickens:
			near = minf(near, Vector2(c.position.x - player.position.x, c.position.z - player.position.z).length())
		print("[AUTO] 15 秒：最近的鸡 %.2f 米，玩家血 %d" % [near, player.hp])
	elif auto_step == 7 and auto_t > 30.0:
		auto_step = 8
		print("[AUTO] 30 秒总结：day=%d 蛋=%d 鸡=%d 尸体=%d 分数=%d 蛋击杀=%d" % [
			day, eggs.size(), chickens.size(), corpses.size(), score, egg_kills])
	elif auto_step == 8 and auto_t > 31.0:
		auto_step = 9
		if chickens.size() > 0:
			_chicken_hit(chickens[0], 99999, Vector3(1, 0, 0))   # 走真实路径：顿帧 + 击退都在这里
			print("[AUTO] 杀一只鸡 → 尸体=%d 分数=%d" % [corpses.size(), score])
			# 顿帧 + 击退
			print("[AUTO] 击杀顿帧：time_scale=%.2f（应 <1）" % Engine.time_scale)
			if corpses.size() > 0:
				var kd: Vector3 = corpses[0].get("knock", Vector3.ZERO)
				print("[AUTO] 尸体击退方向 (%.2f, %.2f) 长度 %.2f（应 >0）" % [kd.x, kd.z, kd.length()])
				var cn = corpses[0]["node"]
				var p0: Vector3 = cn.position
				for k in 8:
					_update_corpses(0.04)
				var slid: float = Vector2(cn.position.x - p0.x, cn.position.z - p0.z).length()
				print("[AUTO] 尸体滑行：实测位移 %.2f 米（应 >0）" % slid)
			_reset_time_scale()
			# 新：顿帧复位移到 _process，模拟慢动作下到期必须立刻恢复
			_hitstop(34, 0.08)
			hitstop_until = Time.get_ticks_msec() - 1
			_process(0.016)
			print("[AUTO] 顿帧复位走 _process：time_scale=%.2f（应 1.00）" % Engine.time_scale)
			# 弹道光痕：创建 → 一帧后消失
			var cam: Vector3 = player.camera.global_position
			_spawn_tracer(cam + Vector3(0, 0, -1), cam + Vector3(0, 0, -9))
			var tr := get_tree().get_nodes_in_group("tracer")
			print("[AUTO] 枪线创建：group 内 %d 个（应为 1）" % tr.size())
			if tr.size() > 0:
				var kids: Array = tr[0].get_children()
				var m0: StandardMaterial3D = kids[0].mesh.material
				var m1: StandardMaterial3D = kids[1].mesh.material
				print("[AUTO] 光痕：%d 层  内核 %.0fmm 混合=%d 深度写=%d  alpha=%.2f" % [
					kids.size(), kids[0].mesh.size.x * 1000.0, m0.blend_mode, m0.depth_draw_mode, m0.albedo_color.a])
				print("[AUTO] 光痕：光晕 %.0fmm 混合=%d  alpha=%.2f" % [
					kids[1].mesh.size.x * 1000.0, m1.blend_mode, m1.albedo_color.a])
				var tr_from: Vector3 = cam + Vector3(0, 0, -1)
				var gap_real: float = tr_from.distance_to(tr[0].global_position) - (8.0 - TRACER_GAP) * 0.5
				print("[AUTO] 光痕起点：离枪口 %.3f 米（应 %.3f，改前 0）" % [gap_real, TRACER_GAP])
	elif auto_step == 9 and auto_t > 32.2:
		auto_step = 10
		print("[AUTO] 1.2 秒后尸体=%d（应还是 1）" % corpses.size())
		print("[AUTO] 1.2 秒后枪线=%d（应为 0，只活一帧）" % get_tree().get_nodes_in_group("tracer").size())
	elif auto_step == 10 and auto_t > 38.0:
		auto_step = 11
		print("[AUTO] 7 秒后尸体=%d（应为 0）" % corpses.size())
	elif auto_step == 11 and auto_t > 38.5:
		auto_step = 12
		if eggs.size() > 0:
			var e0 = eggs[0]
			player.position = Vector3(e0.position.x, 0.06, e0.position.z + 1.2)
			player.hp = 50
			var before_e := eggs.size()
			_try_eat()
			print("[AUTO] 吃蛋：蛋 %d→%d  血 50→%d  分数=%d" % [before_e, eggs.size(), player.hp, score])
	elif auto_step == 12 and auto_t > 39.5:
		auto_step = 13
		# 造一具尸体喂精英
		var elite = null
		for c in chickens:
			if c.elite and c.alive:
				elite = c
				break
		if elite != null and chickens.size() > 1:
			for c2 in chickens:
				if c2 != elite and c2.alive:
					c2.take_damage(99999)
					break
			print("[AUTO] 精英进食前：tier=%d 血=%d 速度=%.2f" % [elite.tier, elite.max_hp, elite.speed])
	elif auto_step == 13 and auto_t > 39.8:
		auto_step = 14
		var elite2 = null
		for c in chickens:
			if c.elite and c.alive:
				elite2 = c
				break
		if elite2 != null and corpses.size() > 0:
			var cp0: Dictionary = corpses[corpses.size() - 1]
			var n0: Node3D = cp0["node"]
			elite2.position = Vector3(n0.position.x + 0.6, 0.0, n0.position.z)
	elif auto_step == 14 and auto_t > 41.0:
		auto_step = 15
		var elite3 = null
		for c in chickens:
			if c.elite and c.alive:
				elite3 = c
				break
		if elite3 != null:
			print("[AUTO] 精英进食后：tier=%d 血=%d 速度=%.2f 体质=%.2f 尸体=%d" % [
				elite3.tier, elite3.max_hp, elite3.speed, elite3.scale.x, corpses.size()])
			# 新：受击白闪从基准色 lerp，闪完写回，不再逐帧累积漂白
			var em: StandardMaterial3D = elite3._mats[0]
			var base_col: Color = elite3._base_colors[0]
			elite3.hurt_flash = 0.12
			elite3.physics_tick(0.06)
			var flashed: Color = em.albedo_color
			elite3.hurt_flash = 0.0
			elite3.physics_tick(0.016)
			print("[AUTO] 精英白闪：基准=%s 闪中=%s 写回==基准 %s（应 true）" % [
				base_col, flashed, em.albedo_color == base_col])
	elif auto_step == 15 and auto_t > 42.5:
		auto_step = 16
		# 视角链路：注入一段鼠标位移，看 yaw/pitch 有没有动。
		# test_lock 只在这一段临时打开，测完必须还原（否则整个进程后面都不再锁鼠标，
		# --auto 与 --write-movie 一起用时，真人动一下鼠标采景帧就变了）。
		_test_lock_prev = player.test_lock
		player.test_lock = true
		_yaw_before = player.yaw
		_pitch_before = player.pitch
		var ev := InputEventMouseMotion.new()
		ev.relative = Vector2(120.0, -60.0)
		Input.parse_input_event(ev)
	elif auto_step == 17 and auto_t > 43.8:
		auto_step = 18
		ammo = 3
		reloading = 0.0
		_start_reload()
		print("[AUTO] 手动换弹：reloading=%.2f  动作进度=%.2f  弹匣块=%s" % [
			reloading, weapon_view.reload_t,
			"有" if weapon_view.mag_node != null else "无"])
	elif auto_step == 18 and auto_t > 45.4:
		auto_step = 19
		print("[AUTO] 1.6 秒后：ammo=%d/%d reloading=%.2f 动作进度=%.2f（动作应回 1.0）" % [
			ammo, MAG, reloading, weapon_view.reload_t])
		reloading = 0.0
		_start_reload()
		print("[AUTO] 满弹再按 R：reloading=%.2f（应为 0，不白等）" % reloading)
	elif auto_step == 19 and auto_t > 45.8:
		auto_step = 20
		# 音效：解码长度 + 播放 + 节流 + 静音
		var lens := []
		for k in ["shot", "kill", "bone_break", "laser", "cry", "puke"]:
			lens.append("%s=%.2fs" % [k, audio._streams[k].get_length()])
		print("[AUTO] 音效解码：" + ", ".join(lens))
		var ok1: bool = audio.play("shot", 0.5)
		var ok2: bool = audio.play("shot", 0.5)
		print("[AUTO] 播放=%s  立即重播=%s（应为 true/false：没播完不许重播）" % [ok1, ok2])
		audio.toggle_mute()
		var ok3: bool = audio.play("kill", 1.0)
		audio.toggle_mute()
		print("[AUTO] 静音时播放=%s（应为 false）" % ok3)
		var rows := [
			["开火", 0.22], ["杀鸡", 0.22], ["孵化", 0.32], ["受伤", 0.70],
			["打蛋", 0.85], ["吃蛋", 0.65], ["进食", 0.45], ["换弹", 0.50],
			["新关卡", 0.90], ["打空", 0.50], ["死亡", 0.95],
		]
		var db := []
		for rr in rows:
			db.append("%s %.0fdB" % [rr[0], -14.0 + 20.0 * log(float(rr[1]) * 0.85) / log(10.0)])
		print("[AUTO] 音量表：" + " · ".join(db))
	elif auto_step == 20 and auto_t > 46.9:
		auto_step = 21
		# 开火是常用动作：0.26s 音频 ÷ 变调 + 0.5s 冷却 ≈ 0.7 秒后应能再次触发
		var ok4: bool = audio.play("shot", 0.5)
		print("[AUTO] 0.7 秒后再开火=%s（应为 true：冷却结束了）" % ok4)
	elif auto_step == 21 and auto_t > 47.5:
		auto_step = 22
		print("[AUTO] 初始物品栏：格1=%s 格2=%s 当前=%s 弹药=%d" % [
			_bag_id(0), _bag_id(1), _bag_id(slot), ammo])
		switch_cd = 0.0                     # 自动测试要连着切：手动清掉 0.2 秒冷却
		_switch_slot(1)
		print("[AUTO] 按 2 切枪 → %s（近战=%s 弹药=%d）" % [
			_bag_id(slot), _cur()["melee"], ammo])
		switch_cd = 0.0
		_switch_slot(0)
		print("[AUTO] 按 1 切回 → %s 弹药=%d" % [_bag_id(slot), ammo])
		switch_cd = 0.0
		_cycle_slot(1)
		print("[AUTO] 滚轮 → %s" % _bag_id(slot))
		switch_cd = 0.0
		_cycle_slot(-1)
		print("[AUTO] 滚轮回 → %s" % _bag_id(slot))
		# 三把武器逐一重建，验证轻量细节都建出来了、弹匣节点没被清掉（换弹动画依赖它）
		var cur_key: String = _bag_id(slot)
		weapon_view.show_weapon("pistol")
		var bp: int = weapon_view.model_root.get_child_count()
		weapon_view.show_weapon("knife")
		var bk: int = weapon_view.model_root.get_child_count()
		weapon_view.show_weapon("rifle")
		var br: int = weapon_view.model_root.get_child_count()
		weapon_view.show_weapon(cur_key)
		var fx_ok: bool = (weapon_view.muzzle_flash.get_parent() == weapon_view.fx_root
			and weapon_view.fx_root.get_parent() == weapon_view.holder
			and weapon_view._sparks.size() == 7)
		print("[AUTO] 武器模型块数：手枪=%d 小刀=%d 步枪=%d（GLB 版应 3/2/3） 弹匣=%s 火光随枪=%s 火花=%d" % [
			bp, bk, br, "有" if weapon_view.mag_node != null else "无",
			"是" if fx_ok else "否", weapon_view._sparks.size()])
	elif auto_step == 22 and auto_t > 48.2:
		auto_step = 23
		# 小刀：把一只鸡拽到面前，一刀应该砍死（80 伤害 > 25 血）
		switch_cd = 0.0
		_switch_slot(1)
		if chickens.size() > 0:
			var c = chickens[0]
			var fwd: Vector3 = -player.camera.global_transform.basis.z
			c.position = player.position + fwd * 1.2
			c.hp = 25
			var before: int = chickens.size()
			_melee_swing(_cur())
			print("[AUTO] 小刀挥砍：鸡 %d→%d（应为 −1）" % [before, chickens.size()])
	elif auto_step == 23 and auto_t > 49.0:
		auto_step = 24
		# 第 4 天刷步枪 → 传过去捡
		day = 4
		_spawn_rifle()
		if rifle_pickup != null:
			print("[AUTO] 步枪刷新：位置 (%.1f, %.1f)" % [rifle_pickup.position.x, rifle_pickup.position.z])
			player.position = Vector3(rifle_pickup.position.x, 0.06, rifle_pickup.position.z + 2.0)
			_try_pickup()
			print("[AUTO] 拾取后：槽%d=%s 弹药=%d" % [slot + 1, _bag_id(slot), ammo])
		else:
			print("[AUTO] 步枪没刷出来！")
	elif auto_step == 24 and auto_t > 49.8:
		auto_step = 25
		# 清场规则：第 3 天时间到，场上有鸡 → 应该卡在清场
		day = 3
		day_time = 0.05
		waiting_clear = false
		player.hp = 12                      # 故意压低血量，看清场会不会补满
		var snap := []
		for e in eggs:
			snap.append(e.hatch_t)
		_update_day(0.10)
		print("[AUTO] 第 3 天时间到：waiting_clear=%s day=%d 血量=%d（应 100）" % [
			waiting_clear, day, player.hp])
		# 清场时：没顶到 64 上限，蛋要照常孵化（清了鸡再杀新孵出来的）
		print("[AUTO] 清场时场上 %d / %d 个实体" % [_entity_total(), ENTITY_CAP])
		if _entity_total() >= ENTITY_CAP:
			# 测试用：压到上限之下，否则永远只能测到「冻结」那个分支
			var i := chickens.size() - 1
			while i >= 0 and _entity_total() > 40:
				var c = chickens[i]
				chickens.remove_at(i)
				c.queue_free()
				i -= 1
			print("[AUTO] 压到 %d 个实体（模拟清了一半）" % _entity_total())
		var n_egg: int = eggs.size()
		snap.clear()
		for e in eggs:
			snap.append(e.hatch_t)
		_update_eggs(0.5)
		var moved := 0
		for i in mini(n_egg, mini(snap.size(), eggs.size())):
			if absf(float(eggs[i].hatch_t) - float(snap[i])) > 0.001:
				moved += 1
		print("[AUTO] 清场未到上限时孵化：%d/%d 颗蛋倒计时在动（应 >0）" % [moved, n_egg])
		# 顶到上限时必须冻结
		var pad: int = ENTITY_CAP - _entity_total()
		var n_keep: int = chickens.size()
		for k in maxi(pad, 0):
			chickens.append(null)                     # 只占数字，不建节点
		print("[AUTO] 补 %d 个占位，场上顶到 %d" % [maxi(pad, 0), _entity_total()])
		snap.clear()
		for e in eggs:
			snap.append(e.hatch_t)
		var n2: int = eggs.size()
		_update_eggs(0.5)
		var frozen := 0
		for i in mini(n2, mini(snap.size(), eggs.size())):
			if absf(float(eggs[i].hatch_t) - float(snap[i])) <= 0.001:
				frozen += 1
		_check(n2 > 0 and frozen == n2, "实体上限冻结孵化")
		print("[AUTO] 顶到 64 上限时：%d/%d 颗蛋被冻结（应全部冻结）" % [frozen, n2])
		chickens.resize(n_keep)                       # 撤掉占位，恢复真实列表
		# 精英进食也要停
		var feeder = null
		for c in chickens:
			if c.elite:
				feeder = c
				break
		print("[AUTO] 清场时精英进食：%s" % ("已冻结" if feeder == null or feeder.eat_target == null else "仍在吃"))
		_clear_all()
		_update_day(0.05)
		_check(not waiting_clear and day == 4, "清场后进入第 4 天")
		print("[AUTO] 清空后：waiting_clear=%s day=%d（应 false / 4）" % [waiting_clear, day])

		# ---- 迷你蛋 / 迷你鸡：5% 概率 + 1/5 体型
		_clear_all()
		var n_try := 200
		for i in n_try:
			_spawn_egg()
		var mini_n := 0
		var pick = null
		for e in eggs:
			if e.mini:
				mini_n += 1
				if pick == null:
					pick = e
		print("[AUTO] 刷 %d 颗蛋 → 迷你 %d 颗（5%% = 期望 %d 颗，200 次抽样波动 ±6 属正常）" % [n_try, mini_n, int(n_try * MINI_CHANCE)])
		# 概率本身再抽 4000 次确认，避免上面那次刚好抽到少数
		var rolls := 0
		for i in 4000:
			if randf() < MINI_CHANCE:
				rolls += 1
		print("[AUTO] 4000 次掷骰 → %d 次迷你（期望 200 次，%.1f%%）" % [rolls, rolls / 40.0])
		if pick != null:
			var egg_sc: float = pick.scale.x
			pick.hatch_t = 0.0
			_hatch(pick)
			var mc = chickens[chickens.size() - 1]
			print("[AUTO] 迷你蛋缩放 %.3f（落地动画中，目标 %.2f）→ 迷你鸡体型 %.2f（应 0.20）mini=%s" % [
				egg_sc, MINI_SCALE, mc.scale.x, mc.mini])
			var lamp := 0
			for ch in mc.get_children():
				if ch is MeshInstance3D and ch.mesh is SphereMesh:
					lamp += 1
			print("[AUTO] 迷你鸡标记光点：%d 个（应 1）" % lamp)
			print("[AUTO] 迷你鸡攻击距离 %.2f 米 / 啄一口 %d 点（普通鸡 1.18 米 / 7 点）" % [
				ChickenScript.ATK_RANGE * mc.scale.x,
				maxi(1, int(round(ChickenScript.ATK_DMG * mc.scale.x)))])

		# ---- 清场光点：只有清场阶段 + 剩 3 只以内才亮，普通关卡的鸡一律不亮
		_clear_all()
		waiting_clear = false
		for i in 4:
			var c4 = ChickenScript.new()
			add_child(c4)
			c4.setup(world, player, false)
			c4.position = player.position + Vector3(i * 1.7, 0, 4.5)
			chickens.append(c4)
		_update_xray()
		print("[AUTO] 普通关卡 4 只鸡 → 光点=%s（应 false）" % xray_on)
		var gone = chickens[3]
		chickens.remove_at(3)
		gone.queue_free()
		_update_xray()
		print("[AUTO] 普通关卡 3 只鸡 → 光点=%s（应 false，开局刷的鸡不亮）" % xray_on)
		waiting_clear = true
		_update_xray()
		print("[AUTO] 清场阶段 3 只鸡 → 光点=%s（应 true）" % xray_on)
		var c0 = chickens[0]
		var xm: ShaderMaterial = c0.xray.mesh.surface_get_material(0)
		var has_depth_off: bool = xm is ShaderMaterial and xm.shader.code.contains("depth_test_disabled")
		var tint: Color = xm.get_shader_parameter("tint")
		var xhead: bool = c0.xray.get_parent() == c0.head_group
		var xlocal: Vector3 = c0.xray.position
		print("[AUTO] 头顶光点：visible=%s 挂在头组=%s 位置.y=%.2f 关深度测试=%s 颜色=(%.2f, %.2f, %.2f) alpha=%.2f" % [
			c0.xray.visible, xhead, xlocal.y, has_depth_off, tint.r, tint.g, tint.b, tint.a])
		_clear_all()
		_update_xray()
		print("[AUTO] 清场 0 只鸡 → 光点=%s（应 false）" % xray_on)
		waiting_clear = false

		# ---- 昼夜天空：shader 编译 / 星星满月 / 60 秒切换 / 渐变落地
		var sky_code: String = _sky_mat.shader.code if _sky_mat != null and _sky_mat.shader != null else ""
		var has_star: bool = sky_code.contains("hash13") and sky_code.contains("star")
		var has_moon: bool = sky_code.contains("moon_dir") and sky_code.contains("disc")
		var uses_local: bool = sky_code.contains("varying vec3 v_dir")
		var dome_ok: bool = _sky_dome != null and _sky_dome.mesh is SphereMesh
		print("[AUTO] 天空球：编译=%s 星星=%s 满月=%s 局部方向=%s 球体=%s" % [
			sky_code.contains("shader_type spatial"), has_star, has_moon, uses_local, dome_ok])
		_sky_is_day = true
		_sky_timer = SKY_CYCLE_SEC - 0.01
		_update_sky_cycle(0.02)             # 触发切夜
		print("[AUTO] 60 秒切换：is_day=%s timer=%.2f（应 false / 0.01）" % [_sky_is_day, _sky_timer])
		_set_sky_factor(0.0)                # 直接落夜：验证 uniform + 日光 + 雾都跟着走
		var day_u: float = _sky_mat.get_shader_parameter("day_factor")
		print("[AUTO] 夜间落地：day_factor=%.2f 日光=%.2f 环境光=%.2f（应 0 / 0.42 / 0.62）" % [
			day_u, _sun.light_energy, _env.ambient_light_energy])
		if _sky_tween != null and _sky_tween.is_valid():
			_sky_tween.kill()
		_set_sky_factor(1.0)                # 复位白天，避免影响后面的测试
		_sky_is_day = true
		_sky_timer = 0.0

		# ---- 设置页：开关 + 每项立即生效
		var fov0: float = player.camera.fov
		_open_settings()
		print("[AUTO] 设置页打开：visible=%s paused=%s 滑块=%d 开关=%d 标签页=%d" % [
			settings_menu.visible, get_tree().paused,
			settings_menu._sliders.size(), settings_menu._checks.size(),
			settings_menu._tabs.get_tab_count()])
		settings_menu.cfg["fov"] = 95.0
		settings_menu.cfg["hitstop"] = false
		settings_menu.cfg["sens"] = 0.0040
		settings_menu.cfg["crosshair"] = false
		settings_menu.cfg["fullscreen"] = true
		_apply_settings(settings_menu.cfg)
		print("[AUTO] 设置生效：FOV %.0f→%.0f  顿帧=%s  灵敏度=%.4f  准星=%s  全屏=%s" % [
			fov0, player.camera.fov, hitstop_on,
			player.mouse_sens, crosshair.visible, settings_menu.cfg["fullscreen"]])
		# 必须在 close() 之前恢复默认 —— close() 会写盘，不然测试值就被存成玩家的设置了
		settings_menu.cfg = settings_menu.DEFAULTS.duplicate()
		_apply_settings(settings_menu.cfg)
		print("[AUTO] 恢复默认：FOV=%.0f 准星=%s 顿帧=%s 全屏=%s" % [
			player.camera.fov, crosshair.visible, hitstop_on, settings_menu.cfg["fullscreen"]])
		settings_menu.close()
		print("[AUTO] 设置页关闭：visible=%s paused=%s" % [settings_menu.visible, get_tree().paused])

		# ---- 旧档残留的后坐力键不得被读回（设置页已移除这两项）
		var mig := ConfigFile.new()
		mig.set_value("game", "recoil", 0.0)
		mig.set_value("game", "aim_recoil", 0.0)
		mig.set_value("game", "fov", 88.0)            # 玩家自己调过的要保住
		mig.save(settings_menu.PATH)
		settings_menu.load_cfg()
		print("[AUTO] 旧档后坐力键忽略：recoil=%s aim_recoil=%s（都应 false） fov=%.0f（应 88）" % [
			settings_menu.cfg.has("recoil"), settings_menu.cfg.has("aim_recoil"),
			float(settings_menu.cfg.get("fov", 0.0))])
		settings_menu.cfg = settings_menu.DEFAULTS.duplicate()
		_apply_settings(settings_menu.cfg)
		settings_menu.save_cfg()                      # 整体覆盖，顺手清掉旧档残留键
		settings_menu.load_cfg()
		var chk := ConfigFile.new()
		chk.load(settings_menu.PATH)
		print("[AUTO] 存档已清洗：recoil=%s aim_recoil=%s（都应 false）" % [
			chk.has_section_key("game", "recoil"), chk.has_section_key("game", "aim_recoil")])

		# ---- 本轮新增：HUD 计数 / 提示优先级 / 受伤红闪 / 得分飘字 / 孵化提示 / MSAA / 枪身手感
		_update_hud()
		print("[AUTO] HUD 场上信息：%s（应含 鸡 N · 蛋 N，不再显示 x/64）" % _lb_info.text.replace("\n", " / "))
		_tip_until = 0
		_tip_priority = -1
		_show_tip("事件提示", Color(1, 1, 1), 2.0, 2)
		_show_tip("拾枪提示", Color(1, 1, 1), 0.14, 0)
		print("[AUTO] 提示优先级：当前=%s（应 事件提示，拾枪没顶掉）" % _lb_tip.text)
		_show_hurt(player.global_position + Vector3(3, 0, 0))
		print("[AUTO] 受伤红闪：可见=%s 方向=(%.2f,%.2f) shader有方向=%s power=%.2f" % [
			_hurt_flash.visible, _hurt_dir.x, _hurt_dir.y,
			_hurt_mat.shader.code.contains("hit_dir"), _hurt_mat.get_shader_parameter("power")])
		_score_pop(123, Color(1, 1, 1))
		_score_pop(45, Color(1, 0.86, 0.35))
		var vis_pop := 0
		var pop_x0 := 99999.0
		for lb in _pop_pool:
			if lb.visible:
				vis_pop += 1
				pop_x0 = minf(pop_x0, lb.position.x)
		print("[AUTO] 左上角加分：池=%d 当前=%d 可见=%d 起始x=%.0f（应 8 / 2 / 2 / 约 218）" % [
			_pop_pool.size(), _pop_active.size(), vis_pop, pop_x0])
		var test_egg = null
		if eggs.is_empty():
			test_egg = EggScript.new()
			add_child(test_egg)
			test_egg.setup(2.0, 1)
			eggs.append(test_egg)
		_update_hatch_hint()
		print("[AUTO] 孵化提示：%s（应 窝 N · x.x 秒后孵化）" % _lb_hatch.text)
		if test_egg != null:
			eggs.erase(test_egg)
			test_egg.queue_free()
		player.recoil_scale = 0.0
		weapon_view.punch = 0.0
		weapon_view.recoil(0.9 * player.recoil_scale)
		print("[AUTO] 枪身后坐随设置：scale=0 → punch=%.2f（应 0）" % weapon_view.punch)
		player.recoil_scale = 1.0

		# ---- 连续射击后坐力持续累积、没有上限；瞬时脉冲与压枪抵扣照旧
		var pc: Dictionary = WeaponViewScript.DEFS["pistol"]["recoil"]
		var pamount: float = float(WeaponViewScript.DEFS["pistol"]["kick"])
		player.recoil = 0.0
		player.recoil_pulse = 0.0
		for i in 30:
			player.recoil_pulse *= exp(-0.105 * player.pulse_rate)   # 模拟手枪射速间隔
			player.apply_recoil(pamount, pc)
		var accum: float = player.recoil
		player.recoil_pulse *= exp(-0.105 * player.pulse_rate)   # 等这一枪的间隔
		var pulse_before: float = player.recoil_pulse
		player.apply_recoil(pamount, pc)
		var pulse_lift: float = player.recoil_pulse - pulse_before
		var step: float = player.recoil - accum
		print("[AUTO] 后坐力无上限：30 发累积=%.4f rad（旧上限 0.20，应超出）再发一枪 +%.4f rad，脉冲抬升=%.4f（都应 >0）" % [
			accum, step, pulse_lift])
		_check(accum > 0.20 and step > 0.0 and pulse_lift > 0.0, "后坐力上抬被截断")

		var view0: float = player.pitch + player.recoil
		player.apply_look_drop(0.08)
		var view1: float = player.pitch + player.recoil
		var freed_before: float = player.recoil
		player.apply_recoil(pamount, pc)
		print("[AUTO] 压枪后可继续累积：画面 %.3f→%.3f（应降 0.08）  recoil %.3f→%.3f（应回升）" % [
			view0, view1, freed_before, player.recoil])
		player.recoil = 0.0
		player.recoil_pulse = 0.0

		# ---- 一发子弹只采样一次方向：命中判定必须复用 fire() 的返回值
		# 若事后重新 aim_dir()，本发已加的 recoil 会把弹着点抬到准星上方。
		var spread_save: float = player.spread
		var extra_save: float = player.spread_extra
		var alive_save: bool = player.alive
		var pitch_save: float = player.pitch
		var yaw_save: float = player.yaw
		player.alive = true                 # 前面的死亡测试可能把玩家打死了
		player.pitch = 0.0                  # 之前的测试可能把 pitch 推高，归零只比后坐力差异
		player.yaw = 0.0
		player.spread = 0.0                 # 关掉随机散布，只比后坐力造成的偏差
		player.spread_extra = 0.0
		var fired_dir: Vector3 = player.fire(0.05, pc)
		var after_dir: Vector3 = player.aim_dir()   # fire() 已累加本发后坐力
		var drift_deg: float = rad_to_deg(fired_dir.angle_to(after_dir))
		print("[AUTO] 本发弹道不被本发后坐力污染：fire 与事后 aim_dir 差 %.2f°（应 >0；命中判定必须复用 fire 返回值）" % drift_deg)
		player.spread = spread_save
		player.spread_extra = extra_save
		player.alive = alive_save
		player.pitch = pitch_save
		player.yaw = yaw_save
		player.recoil = 0.0
		player.recoil_pulse = 0.0

		# ---- 重开必须清后坐力：竖直 recoil 不回正，死在连射里会带进新局
		player.recoil = 0.35
		player.recoil_yaw = 0.04
		player.recoil_pulse = 0.05
		player.shake_amp = 0.03
		player.kick = 0.05
		_start_game()
		print("[AUTO] 重开清后坐力：recoil=%.3f yaw=%.3f pulse=%.3f shake=%.3f（都应 0）" % [
			player.recoil, player.recoil_yaw, player.recoil_pulse, player.shake_amp])

		# ---- 累积不封顶，但画面朝向挡在 89° 内，不能翻过天顶
		player.recoil = 0.0
		player.recoil_pulse = 0.0
		player.pitch = 0.0
		player.recoil_scale = 1.0
		var shark_cfg: Dictionary = WeaponViewScript.DEFS["shark_gun"]["recoil"]
		for i in 60:
			player.apply_recoil(0.055, shark_cfg)
		var high_recoil: float = player.recoil
		var raw_view: float = player.pitch + player.recoil + player.recoil_pulse
		var raw_aim: float = player.pitch + (player.recoil + player.recoil_pulse) * player.aim_recoil_factor
		var shown_view: float = minf(raw_view, player.VIEW_PITCH_MAX)
		var shown_aim: float = maxf(player.PITCH_DOWN_LIMIT, minf(raw_aim, player.VIEW_PITCH_MAX))
		print("[AUTO] 累积不封顶/画面不翻面：60 发 recoil=%.3f rad 原始朝向=%.3f 渲染朝向=%.3f（应 <=%.3f）" % [
			high_recoil, raw_view, shown_view, player.VIEW_PITCH_MAX])
		_check(high_recoil > 1.5 and shown_view > 1.0 and shown_aim > 1.0, "后坐力累积被截断")
		_check(shown_view <= player.VIEW_PITCH_MAX + 0.00001 and shown_aim <= player.VIEW_PITCH_MAX + 0.00001,
			"上抬翻过垂直")
		# 顶到上限后压枪仍要等量抵扣累积值（画面在降回上限以下时随之下降）
		var before_drop: float = player.recoil
		player.apply_look_drop(0.1)
		var after_drop: float = player.recoil
		print("[AUTO] 顶到上限后压枪：recoil %.3f→%.3f（应降 0.10）" % [before_drop, after_drop])
		_check(absf((before_drop - after_drop) - 0.1) < 0.001, "顶到上限后压枪无效")
		# 手动抬头也不能翻过天顶
		player.apply_look_drop(-10.0)
		print("[AUTO] 手动抬头不翻面：pitch=%.3f rad（应 <=%.3f）" % [player.pitch, player.VIEW_PITCH_MAX])
		_check(player.pitch <= player.VIEW_PITCH_MAX + 0.00001, "手动抬头翻过垂直")
		player.recoil = 0.0
		player.recoil_pulse = 0.0
		player.pitch = 0.0

		settings_menu.cfg["msaa"] = 0
		settings_menu._reset_defaults()
		print("[AUTO] 恢复默认同步 MSAA：cfg=%d 下拉框=%d（都应 2）" % [
			settings_menu.cfg["msaa"], settings_menu._msaa_option.selected])
		weapon_view.flash()
		var f_on: bool = weapon_view.muzzle_flash.visible
		weapon_view._flash_until = Time.get_ticks_msec() - 1
		weapon_view._process(0.016)
		print("[AUTO] 火光绝对时间：开火可见=%s 到期后=%s（应 true/false）" % [f_on, weapon_view.muzzle_flash.visible])

		# ---- 本轮新增：击中反馈（红色三角）/ 刀击杀白弧 / 命中与击杀音效分离
		_clear_all()
		waiting_clear = false
		hit_fx.reset()
		var fc = ChickenScript.new()
		add_child(fc)
		fc.setup(world, player, false)
		fc.position = player.position + Vector3(0, 0, -3.0)
		fc.hp = 9999                                   # 第一下只掉血不死，专门测「命中」分支
		fc.died.connect(_on_chicken_died)              # _hatch() 里会连，手搓的鸡要自己补
		chickens.append(fc)
		var mc0: int = hit_fx.marker_calls
		var sc0: int = hit_fx.slash_calls
		_chicken_hit(fc, 1, Vector3(0, 0, -1), false)
		print("[AUTO] 枪命中未杀死：三角+%d 刀痕+%d 是击杀=%s 剩余=%.2f（应 1 / 0 / false / 1.00）" % [
			hit_fx.marker_calls - mc0, hit_fx.slash_calls - sc0, hit_fx.marker_kill, hit_fx.marker_t])
		hit_fx.reset()
		var mc1: int = hit_fx.marker_calls
		var sc1: int = hit_fx.slash_calls
		_chicken_hit(fc, 99999, Vector3(0, 0, -1), false)
		print("[AUTO] 枪击杀：三角+%d 刀痕+%d 是击杀=%s（应 1 / 0 / true）" % [
			hit_fx.marker_calls - mc1, hit_fx.slash_calls - sc1, hit_fx.marker_kill])

		_clear_all()
		hit_fx.reset()
		var kc = ChickenScript.new()
		add_child(kc)
		kc.setup(world, player, false)
		kc.position = player.position + Vector3(0, 0, -2.0)
		kc.died.connect(_on_chicken_died)
		chickens.append(kc)
		var mc2: int = hit_fx.marker_calls
		var sc2: int = hit_fx.slash_calls
		_chicken_hit(kc, 99999, Vector3(0, 0, -1), true)
		print("[AUTO] 刀击杀：三角+%d 刀痕+%d（应 0 / 1，刀杀不画红三角）" % [
			hit_fx.marker_calls - mc2, hit_fx.slash_calls - sc2])

		# 刚触发时必须满值（不能一上来就半透明）
		hit_fx.marker(false)
		hit_fx.slash()
		print("[AUTO] 反馈起手：三角=%.2f 刀痕=%.2f（应 1.00 / 1.00）" % [hit_fx.marker_t, hit_fx.slash_t])
		# 淡出：按 30fps 步进跑 1 秒，两个计时器都要归零
		for i in 30:
			hit_fx._process(0.033)
		print("[AUTO] 反馈淡出（1 秒后）：三角=%.2f 刀痕=%.2f（应 0.00 / 0.00）" % [hit_fx.marker_t, hit_fx.slash_t])
		# 半程：0.15 秒时三角还剩一半左右，刀痕还更多 —— 确认是「渐隐」不是「闪一下就没」
		hit_fx.marker(false)
		hit_fx.slash()
		for i in 4:
			hit_fx._process(0.033)
		print("[AUTO] 反馈半程（0.13 秒）：三角=%.2f 刀痕=%.2f（都应 > 0.30，说明是渐隐）" % [
			hit_fx.marker_t, hit_fx.slash_t])
		hit_fx.reset()

		# 音效分离：命中和击杀不能用同一段素材
		var hit_file: String = String(AudioScript.LIB["hit"][0])
		var overlap: bool = String(AudioScript.LIB["scream_m"][0]) == hit_file \
			or String(AudioScript.LIB["bone_break"][0]) == hit_file
		print("[AUTO] 音效分离：命中=%s  击杀=scream+bone_break  素材重叠=%s（应 false）" % [hit_file, overlap])
		print("[AUTO] 命中音专属冷却 %d 毫秒（应 95，自动步枪连射不会被吞掉）" % int(AudioScript.GAP["hit"]))

		# ---- 本轮新增：爆头 1.5 倍伤害 + X 形命中标记的三档颜色
		_clear_all()
		hit_fx.reset()
		var hz = ChickenScript.new()
		add_child(hz)
		hz.setup(world, player, false)
		hz.position = player.position + Vector3(0, 0, -3.0)
		hz.hp = 9999                                   # 够硬，测三下都不死
		hz.died.connect(_on_chicken_died)
		chickens.append(hz)
		var hp0: int = hz.hp
		_chicken_hit(hz, 25, Vector3(0, 0, -1), false, false)
		print("[AUTO] 身体命中：25 → 掉 %d 血（应 25）" % [hp0 - hz.hp])
		hit_fx.reset()
		var hp1: int = hz.hp
		_chicken_hit(hz, 25, Vector3(0, 0, -1), false, true)
		print("[AUTO] 爆头命中：25 ×%.1f → 掉 %d 血（应 38）  marker_head=%s（应 true）" % [
			HEADSHOT_MULT, hp1 - hz.hp, hit_fx.marker_head])
		var hp2: int = hz.hp
		_chicken_hit(hz, 42, Vector3(0, 0, -1), false, true)
		print("[AUTO] 步枪爆头：42 ×%.1f → 掉 %d 血（应 63）" % [HEADSHOT_MULT, hp2 - hz.hp])
		# 头球判定：从摄像机往头心打一条射线，应该能命中（否则实战瞄头打不到）
		var hpos: Vector3 = hz.head_group.global_position
		var from2: Vector3 = player.camera.global_position
		var dir2: Vector3 = (hpos - from2).normalized()
		var th2: float = _ray_sphere(from2, dir2, hpos, maxf(0.30 * hz.scale.x, 0.15))
		print("[AUTO] 瞄头射线：t=%.2f 头球半径=%.2f（t 应 >0）" % [th2, maxf(0.30 * hz.scale.x, 0.15)])
		# 射线偏 0.6 米（打身体）不应该算爆头
		var hpos_side: Vector3 = hpos + Vector3(0.85, 0, 0)
		var th3: float = _ray_sphere(from2, (hpos_side - from2).normalized(), hpos, maxf(0.30 * hz.scale.x, 0.15))
		print("[AUTO] 偏 0.85 米打：t=%.2f（应 <=0，说明头球不会误判）" % th3)
		hit_fx.reset()

		# ---- 本轮新增：弹道散布 + 动态准星（三角洲那套：静止最准、跑起来散、空中随缘）
		_clear_all()
		player.spread_extra = 0.0
		player.velocity = Vector3.ZERO
		player._update_spread(0.016)
		# headless 下 is_on_floor() 不可靠，把空中分量减掉再比较
		var air_extra: float = 0.0 if player.is_on_floor() else player.SPREAD_AIR
		print("[AUTO] 静止散布：%.4f rad（去掉空中分量 %.4f 后应 ≈ %.4f）" % [
			player.spread - air_extra, air_extra, player.SPREAD_IDLE])
		player.velocity = Vector3(player.SPEED, 0, 0)
		player._update_spread(0.016)
		var s_walk: float = player.spread - air_extra
		player.velocity = Vector3(player.SPRINT_SPEED, 0, 0)
		player._update_spread(0.016)
		var s_run: float = player.spread - air_extra
		print("[AUTO] 走路 %.4f → 冲刺 %.4f（应递增，冲刺应 ≈%.4f）" % [s_walk, s_run, player.SPREAD_SPRINT])
		print("[AUTO] 空中额外 +%.4f rad（跳起来打基本随缘）" % player.SPREAD_AIR)
		# 连射累积 + 停火回缩
		player.velocity = Vector3.ZERO
		player.spread_extra = 0.0
		for i in 5:
			player.fire(0.0)
		print("[AUTO] 连射 5 发：spread_extra=%.4f（应 >0，上限 %.3f）" % [
			player.spread_extra, player.SPREAD_FIRE_MAX])
		var before: float = player.spread_extra
		for i in 10:
			player._update_spread(0.05)
		print("[AUTO] 停火 0.5 秒：%.4f → %.4f（应回缩）" % [before, player.spread_extra])
		# aim_dir 真的会偏
		player.spread_extra = 0.0
		player.velocity = Vector3.ZERO
		player.spread = 0.06                      # 人为放大，统计更容易看出来
		var base_dir: Vector3 = -player.camera.global_transform.basis.z
		var sum_ang := 0.0
		var max_ang := 0.0
		for i in 300:
			var ang: float = base_dir.angle_to(player.aim_dir())
			sum_ang += ang
			max_ang = maxf(max_ang, ang)
		print("[AUTO] 散布 0.06 rad 采样 300 发：平均偏 %.4f rad，最大偏 %.4f rad（最大应 ≈0.06）" % [
			sum_ang / 300.0, max_ang])
		# 准星 gap 跟着散布变
		var g_idle: float = crosshair.GAP_BASE + 0.0035 * crosshair.GAP_PER_RAD
		var g_air: float = crosshair.GAP_BASE + 0.060 * crosshair.GAP_PER_RAD
		crosshair.set_spread(0.060)
		print("[AUTO] 准星开合：静止 gap=%.1f px → 空中 gap=%.1f px（应差 >25 px）" % [g_idle, g_air])
		player.spread = player.SPREAD_IDLE
		crosshair.set_spread(player.SPREAD_IDLE)
		player.velocity = Vector3.ZERO

		print("[AUTO] ===== 全部测试通过 =====" if auto_failures.is_empty() else str(auto_failures))
		preload("res://scripts/check_exit.gd").finish(get_tree(), self, 0 if auto_failures.is_empty() else 1)
	elif auto_step == 16 and auto_t > 43.3:
		auto_step = 17
		var dyaw: float = player.yaw - _yaw_before
		var dpitch: float = player.pitch - _pitch_before
		print("[AUTO] 视角测试：yaw %+.4f  pitch %+.4f（都应非 0）" % [dyaw, dpitch])
		_check(absf(dyaw) > 0.01 and absf(dpitch) > 0.01, "视角输入链路")
		print("[AUTO] 视角链路 %s" % ("OK" if absf(dyaw) > 0.01 and absf(dpitch) > 0.01 else "失效"))
		player.test_lock = _test_lock_prev


func _eggs_near(pos: Vector3, r: float) -> int:
	var n := 0
	for e in eggs:
		if Vector2(e.position.x - pos.x, e.position.z - pos.z).length() < r:
			n += 1
	return n
