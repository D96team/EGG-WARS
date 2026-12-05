extends SceneTree

var failures := PackedStringArray()


func _initialize() -> void:
	run.call_deferred()


func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)
		push_error(label)


func run() -> void:
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	for resolution in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900)]:
		root.size = resolution
		await process_frame
		var viewport: Rect2 = root.get_visible_rect()
		var bar: Rect2 = game.hotbar.get_global_rect()
		var boss_bar: Rect2 = game._boss_box.get_global_rect()
		check(absf(bar.get_center().x - viewport.get_center().x) < 1.0, "hotbar centered at " + str(resolution))
		check(absf(viewport.end.y - bar.end.y - 14.0) < 1.0, "hotbar bottom margin")
		check(viewport.encloses(boss_bar) and not bar.intersects(boss_bar), "boss bar fits")
	game._start_game()
	var world = game.world
	# Advance one physics frame so the interaction ray sees the level colliders.
	await physics_frame
	var door0: Dictionary = world.doors[0]
	var c: Vector3 = door0.center
	var normal := Vector3.UP.cross(door0.axis)
	game.player.position = c + normal * 2.0
	world.compute_flow(game.player.position)
	var far_cell: Vector2i = world.world_to_cell(c - normal * world.CELL)
	check(world.dist[world._idx(far_cell.x, far_cell.y)] < 0, "closed door splits the flow field")
	var wall_cases := 0
	for door in world.doors:
		var axis: Vector3 = door.axis
		var across := Vector3.UP.cross(axis)
		for sign_x in [-1, 1]:
			for sign_z in [-1, 1]:
				var edge: Vector3 = door.center + axis * sign_x * (door.width * 0.5 + 1.0)
				var stand: Vector3 = edge + across * sign_z * 3.5
				if world.point_solid(stand) or not world.point_solid(edge):
					continue
				if not world._can_reach_door(stand, Vector3(door.center) + axis * sign_x * door.width * 0.5, door):
					game.player.position = stand
					game.score = 3
					check(not game._try_door() and game.score == 3, "no payment through a wall")
					wall_cases += 1
	check(wall_cases > 0, "covered an obstructed doorway")
	game.player.position = c + normal * 2.0
	var boss = game.SharkScript.new()
	game.add_child(boss)
	boss.setup(world, game.player, game)
	boss.position = c - normal * 2.0
	boss._charge_t = 0.45
	boss._dash_dir = normal
	for tick in 60:
		boss.tick(1.0 / 60.0)
	check((boss.position - c).dot(normal) < 0 and game.player.hp == 100, "charge blocked without damage")
	boss.queue_free()
	for door in world.doors:
		var center: Vector3 = door.center
		var offset := Vector3.UP.cross(door.axis) * 2.0
		check(world.point_solid(center), "closed door collision")
		check(not world.visible_from(center - offset, center + offset), "closed door sight")
		for side in [-1, 1]:
			game.player.position = center + offset * side
			check(is_same(world.nearest_door(game.player.position, game.DOOR_RANGE, true), door), "door interaction")
		game.score = 1
		check(game._try_door() and game.score == 0 and door.opened, "one payment per door")
		check(not world.point_solid(center) and world.visible_from(center - offset, center + offset), "open passage")

	world.compute_flow(c + normal * 2.0)
	check(world.dist[world._idx(far_cell.x, far_cell.y)] >= 0, "opening reconnects the flow field")
	game._bag_set(2, game.ITEM_EGG, 2)
	game.slot = 2                          # E 只吃手上那格
	game._hand_refresh(false)
	var key := InputEventKey.new()
	key.keycode = KEY_E
	key.pressed = true
	game._input(key)
	key.echo = true
	game._input(key)
	check(game._bag_count(game.ITEM_EGG) == 1, "holding E consumes once")
	game._bag_set(2, game.ITEM_BOSS_EGG, 4)
	game.slot = 2                          # E 只放手上那颗 Boss 蛋
	game._hand_refresh(false)
	check(game._place_boss_egg() and not game._place_boss_egg(), "one incubating boss egg")
	check(game._bag_count(game.ITEM_BOSS_EGG) == 3, "rejected boss egg retained")
	# 宝宝蛋才是升级材料：在基因提取站消耗，两只封顶，第三只被拦
	game._bag_add(game.ITEM_PET_EGG, 3)
	game.slot = game._bag_find(game.ITEM_PET_EGG)   # 兑换只认手持那格
	game._hand_refresh(false)
	game._station_pet()
	game._station_pet()
	game._station_pet()
	check(game.pets.size() == 2 and game._bag_count(game.ITEM_PET_EGG) == 1, "two pets max via gene station")
	# 地上那颗蛋打碎破壳 → 敌对 Boss 出现
	for egg in game.incubators:
		egg.damage(9999.0)
	game._update_incubators(0.05)
	check(game.sharks.size() == 1 and game.pets.size() == 2, "incubating egg hatches a boss")
	game._start_game()
	game._bag_set(2, game.ITEM_BOSS_EGG, 1)
	game.slot = 2
	game._hand_refresh(false)
	game._place_boss_egg()
	game._start_game()
	check(game.incubators.is_empty() and game.sharks.is_empty() and game.pets.is_empty(), "restart with incubating egg")
	game._bag_set(2, game.ITEM_BOSS_EGG, 1)
	game.slot = 2
	game._hand_refresh(false)
	check(game._place_boss_egg(), "incubation slot released")
	print("[DOORS-EGGS] ", "PASS" if failures.is_empty() else str(failures))
	preload("res://scripts/check_exit.gd").finish(self, game, 0 if failures.is_empty() else 1)
