extends Node
# Rides between all the stations: no two trains are ever in the same place, and the hero's never hangs.
# godot --headless --path . res://tests/trains.tscn
func _ready() -> void:
	G.testing = true
	G.reset()
	Content.read()
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	var w := World.new()
	add_child(w)
	w.build("city")
	w.set_process(false)
	await get_tree().process_frame
	var tr = w.traffic
	var bad := 0
	var met := 0
	for a in City.stops().keys():
		for b in City.stops().keys() + [""]:
			if a == b: continue
			w.clock += 37.7
			w.cam.position = City.stop(a)
			tr.gone.clear()
			var secs := 60.0
			if b != "":
				w.ride(a, b)
			for i in int(secs / .1):
				w.clock += .1
				if b != "" and w.riding: w._ride(.1)
				elif b != "": break
				var all: Array = tr.trains()
				var cars := []
				for k in all.size():
					var v: float = tr.ride.v if all[k][3] else signf(all[k][1])
					for c in tr.CARS:
						var s: float = all[k][0] - v * c * tr.STEP
						cars.append([k, s, tr.hanging(all, k, s)])
						if all[k][3] and cars[-1][2] > 0: bad += 1
				for x in cars.size():
					for y in x:
						if cars[x][0] != cars[y][0] and tr.apart(cars[x][1], cars[y][1]) < 92:
							met += 1
							if absf(cars[x][2] - cars[y][2]) < .97:
								bad += 1
								if bad < 12: print("BAD %s to %s: %s %s" % [a, b, cars[x], cars[y]])
			if b != "" and w.riding: w.rides.t += 1000; w._ride(.1)
			await get_tree().process_frame
	print("TRAIN TEST ", "ok" if bad == 0 else "%d problems" % bad, ", %d times two cars passed each other" % met)
	get_tree().quit(bad)
