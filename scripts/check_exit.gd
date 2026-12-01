extends RefCounted
## Stop playback before scripted tests exit. The audio mixer runs on real time
## even when --fixed-fps advances the game clock as fast as possible.

static func finish(tree: SceneTree, game, code: int) -> void:
	tree.paused = true
	game.audio.set_muted(true)
	for voice in game.audio.get_children():
		if voice is AudioStreamPlayer:
			voice.stop()
			voice.stream = null
	var end_ms := Time.get_ticks_msec() + 250
	while Time.get_ticks_msec() < end_ms:
		await tree.process_frame
	tree.quit(code)
