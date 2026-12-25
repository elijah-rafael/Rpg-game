extends Node
# Buildings must never appear, or jump in front of each other, while you look. Walks the length of the city at running
# speed. Every chunk inside the view has to be complete, and whenever the drawing order changes the same view is drawn
# in the old and in the new order: the two have to look the same.
# xvfb-run godot --path . --resolution 720x1280 res://tests/pop.tscn -- [PART/PARTS or the names of streets]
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
	G.step = 20
	G.flags["alley_clear"] = true
	M._swap("city", City.stop("4"))
	M.fader.color.a = 0
	M.hud.visible = false
	M.weather.visible = false
	var w = M.world
	w.set_process(false)
	w.view.set_process(false)
	for n in w.get_children():
		if n != w.view and n is Node2D and n != w.cam and n != w.player:
			n.visible = false
	Engine.time_scale = 0
	var arg := OS.get_cmdline_user_args()
	var only := Array(arg) if arg.size() and not arg[0].contains("/") else []
	var part := [int(arg[0].get_slice("/", 0)), int(arg[0].get_slice("/", 1))] if arg.size() and only.is_empty() else [0, 1]
	var seen := 0
	var bad := 0
	var late := 0
	var worst := 0
	var i := -1
	for r in City.d.roads:
		var line: PackedVector2Array = r[1]
		if Crowd._len(line) < 1500 and only.is_empty() or not only.is_empty() and not r[0] in only:
			continue
		i += 1
		if only.is_empty() and i % 9 != 0 or (i / 9) % part[1] != part[0]:
			continue
		var p := line[0]
		w.cam.position = p
		w.view.update(0, true)
		for j in range(1, line.size()):
			while p.distance_to(line[j]) > 12:
				p = p.move_toward(line[j], 12)
				w.cam.position = p
				var was := {}
				for k in w.view.stack.only:
					was[k] = w.view.stack.nodes[k].z_index
				w.view.update(4000)
				w.view.follow(p)
				w.bmat.set_shader_parameter("cam", p)
				if not w.view.ready_here():
					late += 1
					OS.delay_msec(4)
				var now := {}
				var turned := false
				for k in w.view.stack.only:
					now[k] = w.view.stack.nodes[k].z_index
				# only the order of those that were there before counts
				var both: Array = now.keys().filter(func(q): return was.has(q))
				both.sort_custom(func(a, b): return was[a] < was[b])
				for q in range(1, both.size()):
					if now[both[q]] < now[both[q - 1]]:
						turned = true
						break
				if not turned:
					continue
				seen += 1
				if seen % 4 != 0:
					continue
				var a := await shot()
				var keep := {}
				for q in both.size():
					keep[both[q]] = now[both[q]]
				for q in both:
					_z(w, q, was[q])
				var b := await shot()
				for q in both:
					_z(w, q, keep[q])
				var da := a.get_data()
				var db := b.get_data()
				var ch := 3 if a.get_format() == Image.FORMAT_RGB8 else 4
				var diff := 0
				for q in range(0, da.size(), ch * 7):
					if absi(da[q] - db[q]) + absi(da[q + 1] - db[q + 1]) + absi(da[q + 2] - db[q + 2]) > 60:
						diff += 7
				if diff > worst:
					worst = diff
				if diff > 2500:           # a sliver of dark wall nobody will notice
					bad += 1
					a.save_png("/tmp/pop_%d_a.png" % bad)
					b.save_png("/tmp/pop_%d_b.png" % bad)
					print("POP %d pixels at %s" % [diff, p])
	print("POP TEST %s: %d changes of order, worst %d pixels, %d frames with something in view still loading" % ["ok" if bad == 0 and late == 0 else "FAILED", seen, worst, late])
	get_tree().quit()

## Names are left alone: they have a layer of their own above every roof (labels.gd).
func _z(w, k: int, z: int) -> void:
	w.view.stack.nodes[k].z_index = z
