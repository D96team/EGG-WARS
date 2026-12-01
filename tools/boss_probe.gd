extends SceneTree
## 诊断：Boss 会不会穿过喷泉、能不能正常追上玩家
## 用法：godot --headless --path . --script res://tools/boss_probe.gd

var _world: Node3D
var _boss: Node3D
var _player: Node3D
var _t := 0.0
var _min_fountain := 999.0
var _entered := false


func _initialize() -> void:
	_setup.call_deferred()


func _setup() -> void:
	var wscr: GDScript = load("res://scripts/world.gd")
	_world = wscr.new()
	root.add_child(_world)
	_world.build(20261126)

	var pscr: GDScript = load("res://scripts/player.gd")
	_player = pscr.new()
	root.add_child(_player)

	var c: Vector3 = _world.plaza_center()
	_player.global_position = c + Vector3(0, 0, 9)
	_player.look_at_point(c)

	var sscr: GDScript = load("res://scripts/shark_chicken.gd")
	_boss = sscr.new()
	root.add_child(_boss)
	_boss.setup(_world, _player, null)
	_boss.global_position = c + Vector3(0, 0, -9)
	_boss.settle()

	# 等一帧：节点要先进树，global_position 才算得出来
	process_frame.connect(_on_first_frame, CONNECT_ONE_SHOT)


func _on_first_frame() -> void:
	print("[P] 起始 · Boss %s · 玩家 %s · 血 %d" % [
		str(_boss.global_position.round()), str(_player.global_position.round()), _boss.hp])
	_run()


func _run() -> void:
	# 20 秒 × 60 帧
	for i in 1200:
		_player.hurt_cd = 0.0
		_boss.tick(1.0 / 60.0)
		_t += 1.0 / 60.0
		var c: Vector3 = _world.plaza_center()
		var d: float = Vector2(_boss.global_position.x - c.x, _boss.global_position.z - c.z).length()
		_min_fountain = minf(_min_fountain, d)
		if d < 2.4:
			_entered = true
		if i % 120 == 0:
			print("  t=%.1fs  Boss(%.1f, %.1f) 距喷泉 %.2f  m  距玩家 %.2f m  血 %d" % [
				_t, _boss.global_position.x, _boss.global_position.z, d,
				_boss.global_position.distance_to(_player.global_position), _boss.hp])

	var near: float = _boss.global_position.distance_to(_player.global_position)
	print("[P] 20 秒后 · 距玩家 %.2f m（应 < 4，说明追得上）· 距喷泉最近 %.2f m（应 > 2.4）" % [near, _min_fountain])
	print("[P] 是否穿过喷泉：%s" % ("是（有问题）" if _entered else "否"))
	print("[P] 玩家血量 %d（应 < 100，说明会咬人）" % _player.hp)
	print("[P] 结论：%s" % ("通过" if (not _entered and near < 4.0 and _player.hp < 100) else "有问题"))
	quit(0 if not _entered and near < 4.0 and _player.hp < 100 else 1)
