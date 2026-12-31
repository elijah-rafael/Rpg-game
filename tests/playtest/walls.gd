extends "res://tests/players.gd"
## Nobody walks through a wall: every edge of every wall of the city and of all rooms is walked against, at several
## places, directions and frame rates. A step may never go further than it is long, or come out on the other side.
##   godot --headless --path . res://tests/playtest/walls.tscn

var fails := 0
var tried := 0

func _ready() -> void:
	set_process(false)
	G.testing = true
	M = load("res://main.tscn").instantiate()
	add_child(M)
	M.set_meta("look", true)
	Content.read()
	G.reset()
	G.step = 61
	G.map = "city"
	G.pos = Vector2(1338, 5290)
	G.flags["walked"] = true
	M.begin(true)
	for i in 30: await get_tree().process_frame
	M.set_process(false)
	M.world.set_process(false)
	# the engine takes this spot for inside, though it is 60 units away (demo tester 229)
	var odd := PackedVector2Array([Vector2(960, 3926), Vector2(1214, 3912), Vector2(1226, 4060), Vector2(950, 4066)])
	print("the engine alone says ", Geometry2D.is_point_in_polygon(Vector2(898.542847, 3888), odd))
	if World.inside(Vector2(898.542847, 3888), odd) or not World.inside(Vector2(1000, 4000), odd): fails += 1
	_step(M.world, Vector2(1094.949, 12776.62), Vector2(2.088, 1.83).normalized(), 90)      # playtest 10236 went through here
	_check(M.world, 3)
	var city := fails
	print("city: %d of %d" % [fails, tried])
	for id in Content.rooms:
		await M._swap(id, "@")
		M.world.set_process(false)
		_check(M.world, 1)
		await get_tree().process_frame
	print("rooms: %d problems" % (fails - city))
	print("WALLS TEST %s, %d steps" % ["ok" if fails == 0 else "%d problems" % fails, tried])
	get_tree().quit(1 if fails else 0)

func _check(w, times: int) -> void:
	seed(5)
	for poly: PackedVector2Array in w.solids:
		for i in poly.size():
			var a := poly[i]
			var b := poly[(i + 1) % poly.size()]
			if a.distance_to(b) < 2: continue
			var n := (b - a).orthogonal().normalized()
			for k in times * maxi(1, int(a.distance_to(b) / 160)):
				var q := a.lerp(b, randf())
				for side in [-1, 1]: _step(w, q + n * side * randf_range(16.5, 21), -n * side)
			# round the corners, where two walls push at once
			for k in times * 4:
				var c := a + Vector2.from_angle(randf() * TAU) * randf_range(16.5, 40)
				_step(w, c, (a - c).normalized())

func _step(w, from: Vector2, at: Vector2, fps := 0) -> void:
	# only where the game itself lets somebody stand
	if not w.walkable(from, 12) or w.ents.any(func(e): return e.visible and e.wide > 0 and e.position.distance_to(from) < maxf(e.wide + 17, 60 if e.d.t == "gate" else 0)): return
	w.player.position = from
	w.move = at if fps > 0 else at.rotated(randf_range(-1.6, 1.6))
	var dt: float = 1.0 / (fps if fps > 0 else [30, 60, 90, 120][randi() % 4])
	w._walk(dt)
	tried += 1
	var to: Vector2 = w.player.position
	if from.distance_to(to) > World.SPEED * dt + 14 or _through(w, from, to):
		fails += 1
		if fails <= 12: print("  %s: from %s to %s (%.0f) at %.0f frames, move %s" % [w.id, from, to, from.distance_to(to), 1 / dt, w.move])

func _through(w, from: Vector2, to: Vector2) -> bool:
	for k in w.grid.get(Vector2i((from / 200).floor()), []):
		var poly: PackedVector2Array = w.solids[k]
		for i in poly.size():
			if Geometry2D.segment_intersects_segment(from, to, poly[i], poly[(i + 1) % poly.size()]) != null: return true
	return false
