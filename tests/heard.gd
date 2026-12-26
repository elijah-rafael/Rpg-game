extends Node
## Listens. Walks the streets of the whole city and stands about in a few hundred places, and counts how often
## somebody on the screen says something, how long it is quiet, and whether anything is heard twice.
## xvfb-run godot --path . --resolution 720x1600 res://tests/heard.tscn
const DT := .1

func _ready() -> void:
	G.testing = true
	seed(7)
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	G.reset()
	G.step = 20
	G.flags["alley_clear"] = true
	main._swap("city", City.stop("4"))
	var w = main.world
	w.set_process(false)
	w.crowd.set_process(false)
	w.boats.set_process(false)
	var heard := {}              # line -> when
	var twice := 0
	var soonest := INF
	var total := 0
	var clock := 0.0
	var by := {}
	var quiet := []
	# standing: a grid of screens over everything one can walk on
	var spots := []
	for r in City.d.roads:
		var l := Crowd._len(r[1])
		for s in range(200, int(l), 700):
			var p: Vector2 = Crowd.at(r[1], s)[0]
			if not spots.any(func(q): return absf(q.x - p.x) < 620 and absf(q.y - p.y) < 900):
				spots.append(p)
	for p in spots:
		w.player.position = p
		w.cam.position = p
		w.crowd.reset()
		w.crowd.say_cd = 1.5
		var first := -1.0
		var k := 0.0
		while k < 20:
			k += DT
			clock += DT
			var was: Dictionary = w.crowd.saying
			w.crowd._process(DT)
			w.boats._process(DT)
			if not w.crowd.saying.is_empty() and w.crowd.saying != was and was.is_empty():
				var s: String = " ".join(w.crowd.saying.l)
				total += 1
				if first < 0: first = k
				if heard.has(s):
					twice += 1
					soonest = minf(soonest, clock - heard[s])
				heard[s] = clock
		var sec := City.sector(p)
		if not by.has(sec): by[sec] = [0, 0]
		by[sec][0] += 1
		if first < 0:
			by[sec][1] += 1
			quiet.append(p.round())
	print("%d screens, 20 s each: %d lines, %d of them different, %d heard again, the soonest after %.0f s" % [spots.size(), total, heard.size(), twice, soonest])
	print("screens and how many stayed silent, by sector: ", by)
	print("silent: ", quiet)
	# on foot
	total = 0
	clock = 0.0
	var longest := 0.0
	var gap := 0.0
	for r in City.d.roads:
		var l := Crowd._len(r[1])
		if l < 1800:
			continue
		w.player.position = r[1][0]
		w.cam.position = r[1][0]
		w.crowd.reset()
		gap = 0.0
		var s := 0.0
		while s < l:
			s += w.SPEED * DT
			clock += DT
			gap += DT
			w.player.position = Crowd.at(r[1], s)[0]
			w.cam.position = w.player.position
			var was: Dictionary = w.crowd.saying
			w.crowd._process(DT)
			if not w.crowd.saying.is_empty():
				gap = 0.0
				if was.is_empty(): total += 1
			longest = maxf(longest, gap)
	print("on foot for %.0f s: %d lines, one every %.0f s, longest silence %.0f s" % [clock, total, clock / total, longest])
	get_tree().quit()
