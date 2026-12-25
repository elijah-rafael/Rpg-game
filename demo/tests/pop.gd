extends Node
# Looks for buildings that jump in front of each other while you walk. Every time the drawing order changes, the
# same view is drawn in the old and the new order; the two have to look the same.
# xvfb-run godot --path . --resolution 720x1280 res://tests/pop.tscn
var M

func shot() -> Image:
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	return get_viewport().get_texture().get_image()

func _ready() -> void:
	G.testing = true
	M = load("res://main.tscn").instantiate()
	add_child(M)
	G.reset()
	G.stage = 2
	M._swap("city", Vector2(1000, 1500))
	M.fader.color.a = 0
	var w = M.world
	w.set_process(false)
	w.ents_root.visible = false
	w.crowd.visible = false
	for n in w.get_children():
		if n is Traffic or n is Port or n is Decor:
			n.visible = false
	Engine.time_scale = 0
	var worst := 0
	var seen := 0
	var bad := 0
	var walks := [[Vector2(300, 1495), Vector2(5300, 1495)], [Vector2(400, 730), Vector2(2100, 730)], [Vector2(1275, 1500), Vector2(1275, 2300)], [Vector2(835, 1100), Vector2(835, 2400)],
		[Vector2(300, 2420), Vector2(5300, 2420)], [Vector2(3955, 1600), Vector2(3955, 2800)], [Vector2(300, 3215), Vector2(2150, 3230)], [Vector2(1390, 2850), Vector2(1390, 4050)], [Vector2(1893, 2420), Vector2(1893, 3600)],
		[Vector2(2800, 1200), Vector2(2800, 3300)], [Vector2(3500, 600), Vector2(4600, 600)], [Vector2(5205, 1600), Vector2(5205, 2400)], [Vector2(2250, 3330), Vector2(5300, 3330)], [Vector2(360, 929), Vector2(1950, 929)],
		[Vector2(200, 400), Vector2(2100, 400)], [Vector2(5430, 1120), Vector2(3400, 1120)], [Vector2(2150, 4050), Vector2(650, 4050)], [Vector2(5430, 2420), Vector2(5430, 3650)]]
	# the town, and the city that shows past its edge
	var every: Array = w.stack.shapes + w.outside.far.shapes
	var nodes: Array = w.stack.nodes + w.outside.far.nodes
	var order := func() -> Array: return nodes.map(func(n): return n.z_index)
	var put := func(z: Array) -> void:
		for i in z.size():
			nodes[i].z_index = z[i]
			if every[i][2]:
				every[i][2].z_index = z[i] + 1
	for k in walks:
		var p: Vector2 = k[0]
		w.cam.position = p
		w._sort_buildings()
		while p.distance_to(k[1]) > 4:
			p = p.move_toward(k[1], 4)
			var was: Array = order.call()
			w.cam.position = p
			w.bmat.set_shader_parameter("cam", p)
			for r in w.roofs:
				r.follow(p)
			w._sort_buildings()
			var now: Array = order.call()
			if was == now:
				continue
			seen += 1
			var a := await shot()
			put.call(was)
			var b := await shot()
			put.call(now)
			var diff := 0
			var da := a.get_data()
			var db := b.get_data()
			var step := a.get_format() == Image.FORMAT_RGB8
			var ch := 3 if step else 4
			for i in range(0, da.size(), ch * 7):
				if absi(da[i] - db[i]) + absi(da[i + 1] - db[i + 1]) + absi(da[i + 2] - db[i + 2]) > 60:
					diff += 7
			if diff > worst:
				worst = diff
				a.save_png("/tmp/s/pop_a.png")
				b.save_png("/tmp/s/pop_b.png")
			if diff > 900:
				bad += 1
				print("POP %d pixels at %s" % [diff, p])
	print("POP TEST %s: %d changes of order, worst %d pixels" % ["ok" if bad == 0 else "FAILED %d" % bad, seen, worst])
	get_tree().quit()
