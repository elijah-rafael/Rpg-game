extends Node
# How much work a frame is while walking through each part of the city.
# xvfb-run godot --path . --resolution 720x1600 res://tests/perf.tscn

func _ready() -> void:
	G.testing = true
	var t0 := Time.get_ticks_msec()
	var M = load("res://main.tscn").instantiate()
	add_child(M)
	G.reset()
	G.step = 30
	G.flags["alley_clear"] = true
	M._swap("city", City.stop("4"))
	M.fader.color.a = 0
	print("city ready after ", Time.get_ticks_msec() - t0, " ms")
	for s in City.stops():
		var w = M.world
		w.place(City.stop(s) + Vector2(0, 90))
		w.cam.position = w.player.position
		var calls := 0.0
		var cpu := 0.0
		var worst := 0.0
		var prims := 0.0
		for i in 150:
			w.busy = false
			w.move = Vector2.RIGHT
			w.safe_t = 9          # no fights here
			var a := Time.get_ticks_usec()
			await get_tree().process_frame
			if i > 20:
				var p := (Time.get_ticks_usec() - a) / 1000.0
				cpu += p
				worst = maxf(worst, p)
				calls += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
				prims += Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
		if OS.get_cmdline_user_args(): get_viewport().get_texture().get_image().save_png("/tmp/pf_%s.png" % s)
		print("sector %s: %4d draw calls, %6d triangles, %.1f ms a frame, worst %.1f" % [s, calls / 129, prims / 129, cpu / 129, worst])
	print("memory %d MB, video %d MB" % [Performance.get_monitor(Performance.MEMORY_STATIC) / 1048576, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576])
	get_tree().quit()
