extends Node
# Checks that every person, door and pickup can be walked to: godot --headless --path . res://tests/reach.tscn
const S := 24.0
func _ready() -> void:
	G.testing = true
	G.stage = 9
	var bad := 0
	for id in ["city"] + Maps.ALL.keys():
		var w := World.new()
		add_child(w)
		w.build(id)
		var start: Vector2 = Vector2(430, 1960) if id == "city" else w.default_spawn()
		var seen := {}
		var q := [Vector2i((start / S).round())]
		if not w.walkable(Vector2(q[0]) * S, 17):
			print("BAD spawn blocked in ", id)
			bad += 1
		seen[q[0]] = true
		var i := 0
		while i < q.size():
			var c: Vector2i = q[i]
			i += 1
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = c + d
				if not seen.has(n) and w.walkable(Vector2(n) * S, 17):
					seen[n] = true
					q.append(n)
		if id == "city":
			# the outermost buildings close the city off, so nobody can slip round the outside
			for c in seen:
				var p := Vector2(c) * S
				# and from anywhere inside, the view has to end in city or sea, on a tall phone and on a wide one
				for v in [Vector2(400, 934), Vector2(854, 712)]:
					var eye := Rect2(w.cam_clamp(p) - v, v * 2)
					if not City.OUTER.encloses(eye):
						var over := eye.position.x < City.OUTER.position.x or eye.position.y < City.OUTER.position.y or eye.end.x > City.OUTER.end.x
						if over or eye.position.x < 2000 and eye.end.y > City.OUTER.end.y:
							print("BAD view of nothing from ", p)
							bad += 1
				if not City.BOUNDS.grow(-40).has_point(p):
					print("BAD walkable edge at ", p)
					bad += 1
		for e in w.ents:
			var near := 40.0 if e.d.t in ["bit", "enemy"] else 88.0
			var ok := false
			var r := int(near / S) + 1
			var c := Vector2i((e.position / S).round())
			for x in range(-r, r + 1):
				for y in range(-r, r + 1):
					var n := c + Vector2i(x, y)
					if seen.has(n) and (Vector2(n) * S).distance_to(e.position) < near:
						ok = true
			if not ok:
				bad += 1
				print("BAD unreachable ", id, " ", e.d.id, " ", e.position)
			if e.d.id != "duck" and e.d.t in ["npc", "obj", "bus"] and id == "city" and not w.walkable(e.position, 4):
				print("BAD inside something: ", e.d.id, " ", e.position)
				bad += 1
			if e.d.t == "enemy" and not w.walkable(e.position, 18):
				print("BAD enemy stuck: ", id, e.d.id, " ", e.position)
				bad += 1
		for e in w.ents:
			if e.d.t == "door" and e.d.at is Vector2 and id == "city" and not w.walkable(e.d.at, 17):
				print("BAD arrival ", e.d.id)
		print(id, " cells ", seen.size())
		remove_child(w)
		w.free()
	var town := World.new()
	add_child(town)
	town.build("city")
	for b in City.BAD:
		# a hole must lie in the open street, where you can see it, and with nobody standing in it
		var open := 0
		for i in 200:
			if town.walkable(b[0] + Vector2.from_angle(i * 2.4) * b[1] * sqrt(i / 200.0), 2):
				open += 1
		if open < 180:
			print("BAD hole under something ", b, " ", open / 2, "% open")
			bad += 1
		for e in town.ents:
			if e.d.t in ["npc", "obj", "bus", "door"] and e.position.distance_to(b[0]) < b[1] + 14:
				print("BAD hole under ", e.d.id, " ", b)
				bad += 1
	remove_child(town)
	town.free()
	var bits := Data.entities().filter(func(e): return e.t == "bit").size()
	if bits != G.BITS:
		print("BAD there are ", bits, " bits")
		bad += 1
	print("RESULT ", bad, " problems")
	get_tree().quit()
