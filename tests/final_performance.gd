extends "res://tests/artist_flow_test.gd"


func sample(label: String, seconds: float) -> void:
	var samples: Array[float] = []
	var start := Time.get_ticks_usec()
	var previous := start
	while Time.get_ticks_usec() - start < seconds * 1000000:
		await process_frame
		var now := Time.get_ticks_usec()
		samples.append(float(now - previous) / 1000.0)
		previous = now
	samples.sort()
	var rss: Array = []
	var status := OS.execute("ps", ["-o", "rss=", "-p", str(OS.get_process_id())], rss)
	print("%s frames=%d fps=%.1f p50_ms=%.2f p95_ms=%.2f max_ms=%.2f rss_kib=%s" % [
		label, samples.size(), samples.size() * 1000000.0 / float(previous - start),
		samples[int(samples.size() * 0.5)], samples[int(samples.size() * 0.95)], samples[-1],
		str(rss[0]).strip_edges() if status == 0 and not rss.is_empty() else "unavailable"])


func _run() -> void:
	state = root.get_node("GameState")
	wallet = root.get_node("WalletAdapter")
	state.settings.reduced_motion = true
	phase = "layout"
	if OS.get_environment("ZBW_TEST_DATA_DIR").is_empty():
		quit(2)
		return
	var start := Time.get_ticks_usec()
	change_scene_to_file("res://scenes/menu/main_menu.tscn")
	await scene_changed
	await RenderingServer.frame_post_draw
	print("menu_scene_to_first_draw_ms=%.2f display=%s" % [
		(Time.get_ticks_usec() - start) / 1000.0, str(root.size)])
	await sample("menu", 3.0)
	await start_chapter()
	await sample("workroom", 3.0)
	await open_pc()
	await sample("desktop", 3.0)
	await accept_at_pc("mountains")
	await open_easel("mountains")
	await sample("canvas_idle", 3.0)
	start = Time.get_ticks_usec()
	await finish_art("mountains", false)
	print("scripted_brush_sequence_ms=%.2f" % ((Time.get_ticks_usec() - start) / 1000.0))
	var frames_between: Array[int] = []
	var on_frame := func(): frames_between.append(Time.get_ticks_usec())
	process_frame.connect(on_frame)
	start = Time.get_ticks_usec()
	await wallet.refresh()
	process_frame.disconnect(on_frame)
	var largest_gap := 0.0
	for index in range(1, frames_between.size()):
		largest_gap = maxf(largest_gap, (frames_between[index] - frames_between[index - 1]) / 1000.0)
	print("rpc_refresh_ms=%.2f rpc_status=%s concurrent_frames=%d max_frame_gap_ms=%.2f" % [
		(Time.get_ticks_usec() - start) / 1000.0, wallet.status, frames_between.size(), largest_gap])
	quit(0 if failures == 0 else 1)
