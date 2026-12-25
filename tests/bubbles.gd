extends Node
# Walks up to every street door in the city from three sides. The bubble has to point at the door it opens, and may not
# cover the name of a house. godot --headless --path . res://tests/bubbles.tscn
func _ready() -> void:
	G.testing = true
	G.reset()
	var M = load("res://main.tscn").instantiate()
	add_child(M)
	G.step = 30
	G.flags["alley_clear"] = true
	M._swap("city", City.stop("4"))
	await get_tree().process_frame
	var w = M.world
	w.set_process(false)
	w.view.set_process(false)
	w.zoom = .9
	var doors := 0
	var bad := 0
	var far := 0.0
	var names := 0
	for e: Ent in w.ents:
		if not e.on_roof():
			continue
		doors += 1
		var out: Vector2 = e.d.out
		var wrong := false
		for q in [out * 75, out * 60 + out.orthogonal() * 80, out * 60 - out.orthogonal() * 80]:
			var c: Vector2 = e.position + q
			w.cam.position = c
			w.cam.offset = Vector2.ZERO
			w.player.position = c
			w.view.update(4000, true)
			w.view.follow(c)
			var at: Array = M.hud.bubble_at(w, e)
			var p: Vector2 = at[0]
			var tip: Vector2 = p + (Vector2(0, 40) if at[1].y > 0 else at[1] * 58)
			# the doorway and its picture: a strip from the wall to the end of the picture
			var a: Vector2 = w.to_screen(e.position)
			var b: Vector2 = w.to_screen(e.position + out * 44)
			var d := tip.distance_to(Geometry2D.get_closest_point_to_segment(tip, a, b))
			far = maxf(far, d)
			if d > 24:
				wrong = true
				print("BAD ", e.d.to, " points ", snappedf(d, 1), " beside its door")
			for i in w.view.roofs:
				var l: RoofSign = w.view.roofs[i]
				var m: Vector2 = RoofSign.room(l.lines, l.sz) * l.scale.x * w.zoom
				if l.visible and Rect2(w.to_screen(l.position) - m / 2, m).intersects(Rect2(p - Vector2(46, 34), Vector2(92, 62))):
					names += 1
					wrong = true
					print("BAD ", e.d.to, " covers ", l.lines, " out ", out)
		if wrong:
			bad += 1
	print("BUBBLE TEST ", "ok" if bad == 0 else "%d bad" % bad, ": ", doors, " doors, at most ", snappedf(far, 1), " from the door, ", names, " names covered")
	get_tree().quit(bad)
