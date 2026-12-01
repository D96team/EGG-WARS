extends Node
## Wall-clock frame intervals in the release renderer. Keep the load fixed across trials.

func run(game) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("The benchmark requires a graphical display.")
		get_tree().quit(1)
		return
	print("[BENCH] GPU ", RenderingServer.get_video_adapter_name(), " viewport ", get_viewport().size)
	for scenario in ["plaza", "flock", "boss-pets"]:
		var p95s: Array[float] = []
		for trial in range(1, 4):
			game._start_game()
			seed(20261126)
			game.day_time = 600.0
			game.quota = 0
			var center: Vector3 = game.world.plaza_center()
			game.player.position = center + Vector3(0, 0.1, 12)
			game.player.look_at_point(center)
			game.player.hurt_cd = 600.0
			if scenario == "boss-pets":
				game._spawn_shark(center + Vector3(0, 0, -8))
				game._spawn_pet(center + Vector3(4, 0, 8))
				game._spawn_pet(center + Vector3(-4, 0, 8))
			if scenario == "flock":
				for i in game.ENTITY_CAP:
					game._spawn_egg()
					var egg = game.eggs.back()
					egg.position = center + Vector3((i % 8) - 3.5, 0, -6 - floori(i / 8.0))
					game._hatch(egg)
			await get_tree().create_timer(3.0).timeout
			var times: Array[float] = []
			var start := Time.get_ticks_usec()
			var prev := start
			while prev - start < 60000000:
				await get_tree().process_frame
				var now := Time.get_ticks_usec()
				times.append(float(now - prev) / 1000.0)
				prev = now
			times.sort()
			var p95 := times[ceili(times.size() * 0.95) - 1]
			p95s.append(p95)
			print("[BENCH] %s run=%d median_ms=%.2f p95_ms=%.2f draws=%d nodes=%d" % [
				scenario, trial, times[times.size() >> 1], p95,
				Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
				Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
		p95s.sort()
		print("[BENCH] %s median_p95_ms=%.2f" % [scenario, p95s[1]])
	get_tree().quit()
