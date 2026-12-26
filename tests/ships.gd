extends Node
# Two hours at sea: no ship may run into land, a pier or another ship, and there are always two or more at the Docks.
# godot --headless --path . res://tests/ships.tscn
const DT := .1

func hull(p: Vector2, a: float, h: Vector2) -> PackedVector2Array:
	return Transform2D(a, p) * PackedVector2Array([Vector2(-h.x, -h.y), Vector2(h.x - 58, -h.y), Vector2(h.x, 0), Vector2(h.x - 58, h.y), Vector2(-h.x, h.y)])

func small(p: Vector2, a: float) -> PackedVector2Array:
	return Transform2D(a, p) * Build.rect(-26, -11, 52, 22)

func _ready() -> void:
	City.read()
	Port.start()
	Boats.start()
	var bad := {}
	var least := 9
	var most := 0
	var sum := 0.0
	var visits := [0, 0, 0, 0]
	var was := ["", "", "", ""]
	var idle := 0.0
	var moves := 0
	var n := 0
	for k in int(7200 / DT):
		Port.step(DT)
		Boats.step(DT)
		var tied := Port.berths.filter(Port.moored).size()
		least = mini(least, tied)
		most = maxi(most, tied)
		sum += tied
		for i in 4:
			var b: Dictionary = Port.berths[i]
			if b.phase != was[i]:
				if b.phase == "work": visits[i] += 1
				was[i] = b.phase
			if b.job.is_empty() and b.phase != "work": idle += DT / 4
			if not b.job.is_empty() and b.job.a == "yard" and b.job.z == "yard" and b.job.step == 0: moves += 1
		n += 1
		if k % 4: continue
		var all := []
		for b in Port.berths:
			if b.phase != "away":
				var q := Port.pose(b)
				all.append(["berth %d %s" % [b.i, b.phase], hull(q[0], q[1], Port.half("cargo")), q[0]])
		for p in Port.passing:
			var q := Port.on(Port.paths[p.path], p.s)
			all.append([p.path, small(q[0], q[1]) if p.kind == "boat" else hull(q[0], q[1], Port.half(p.kind)), q[0]])
		for q in Boats.hulls():
			all.append(["party", Transform2D(0, q[0]) * Art.poly(8, q[1] * .45), q[0]])
		for i in all.size():
			if all[i][0] != "party":
				for l in City.d.land:
					if Geometry2D.intersect_polygons(all[i][1], l).size():
						bad[all[i][0] + " on land"] = [bad.get(all[i][0] + " on land", [0])[0] + 1, all[i][2]]
			for j in range(i + 1, all.size()):
				if all[i][2].distance_to(all[j][2]) < 480 and not (all[i][0] == all[j][0]) and Geometry2D.intersect_polygons(all[i][1], all[j][1]).size():
					var w: String = all[i][0] + " hits " + all[j][0]
					bad[w] = [bad.get(w, [0])[0] + 1, all[i][2]]
	for w in bad:
		print("BAD ", w, " ", bad[w])
	if least < 2: bad.few = 1
	print("SHIP TEST ", "ok" if bad.is_empty() else "%d problems" % bad.size(), ": at the docks at least ", least, ", at most ", most, ", on average ", snappedf(sum / n, .01), ", visits ", visits, ", cranes idle ", int(idle / 72), "%")
	get_tree().quit(bad.size())
