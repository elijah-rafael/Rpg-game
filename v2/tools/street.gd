extends Node
## Run after tools/bake.tscn, and again when people or doors in the city have moved. Works out where you can walk,
## then finds places for the people of data/folk.txt, so that wherever you are in the streets there is somebody to
## talk to on the screen, and for the trouble in data/foes.txt (@wild), spread evenly. Writes data/street.dat.
## godot --headless --path . res://tools/street.tscn

const VIEW := Vector2(375, 600)       # half of what a phone shows, less what lies under the buttons
var reach := PackedByteArray()
var open: Array = []                  # every place you can stand, coarse
var fixed: Array = []                 # who is always there anyway
var doors: Array = []
var stops: Array = []

func _ready() -> void:
	City.read()
	City.street = {"folk": {}, "wild": {}}
	_flood()
	City.street.reach = reach
	Content.read()
	for e in Content.ents:
		if e.m != "city":
			continue
		if e.t == "npc" and e.c == "" and not e.get("hidden", false):
			fixed.append(e.p)
		elif e.t == "door":
			doors.append(e.p)
	for s in City.stops():
		stops.append(City.stop(s))
	_folk()
	_wild()
	var f := FileAccess.open("res://data/street.dat", FileAccess.WRITE)
	f.store_var(City.street)
	f.close()
	print("folk: ", _count(City.street.folk), "  written so far: ", Content.folk, "  wild: ", _count(City.street.wild))
	get_tree().quit()

func _count(d: Dictionary) -> Dictionary:
	var o := {}
	for k in d:
		o[k] = d[k].size()
	return o

func _flood() -> void:
	reach.resize(City.WIDE * 480 / 8)
	var q := [Vector2i((Vector2(1338, 5290) / City.STEP).round()), Vector2i((City.ISLE + Vector2(0, 700)) / City.STEP)]
	var seen := {q[0]: true, q[1]: true}
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		var k := c.y * City.WIDE + c.x
		reach[k >> 3] |= 1 << (k & 7)
		if c.x % 3 == 0 and c.y % 3 == 0:
			open.append(Vector2(c) * City.STEP)
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and n.x > 0 and n.y > 0 and n.x < City.WIDE and n.y < 479:
				seen[n] = true
				# both cells, and the way between them
				if City.roomy(Vector2(n) * City.STEP, 20) and City.roomy((Vector2(n) + Vector2(c)) / 2 * City.STEP, 20):
					q.append(n)
	print("%d places to stand" % q.size())

func _far(p: Vector2, a: Array, d: float) -> bool:
	return a.all(func(q): return q.distance_squared_to(p) > d * d)

func _hole(p: Vector2, r: float) -> bool:
	return City.d.bad.any(func(b): return b[0].distance_to(p) < b[1] + r)

## Places at the edge of the pavement with a wall behind them, or out in the open: never in the mouth of an alley.
func _spots() -> Array:
	var out := []
	for r in City.d.roads:
		var l := Crowd._len(r[1])
		var s := 90.0
		while s < l - 80:
			var a := Crowd.at(r[1], s)
			for k in [-1.0, 1.0]:
				var n: Vector2 = a[1].orthogonal() * k
				var p: Vector2 = a[0] + n * (r[2] / 2 + 12)
				if City.BOUNDS.grow(-150).has_point(p) and City.roomy(p, 21) and not City.shut(p) and not World.ALLEY.grow(300).has_point(p) and _far(p, doors, 135) and _far(p, stops, 230) and not _hole(p, 60):
					var wall := [-60, -30, 0, 30, 60].all(func(x): return not City.roomy(p + n * 34 + a[1] * x, 6))
					if wall or City.roomy(p, 85):
						out.append(p)
			s += 60
	return out

func _folk() -> void:
	var spots := _spots()
	var here: Array = fixed.duplicate()
	# every place you can stand that has nobody on its screen yet
	var alone := {}
	var cell := 200.0
	for p in open:
		if City.sector(p) in ["5", "6"] or World.ALLEY.has_point(p):
			continue
		if not here.any(func(q): return absf(q.x - p.x) < VIEW.x and absf(q.y - p.y) < VIEW.y):
			var k := Vector2i((p / cell).floor())
			if not alone.has(k):
				alone[k] = []
			alone[k].append(p)
	var gain := func(p: Vector2) -> int:
		var n := 0
		for x in range(int((p.x - VIEW.x) / cell), int((p.x + VIEW.x) / cell) + 1):
			for y in range(int((p.y - VIEW.y) / cell), int((p.y + VIEW.y) / cell) + 1):
				for q in alone.get(Vector2i(x, y), []):
					n += int(absf(q.x - p.x) < VIEW.x and absf(q.y - p.y) < VIEW.y)
		return n
	var worth := spots.map(func(p): return gain.call(p))
	while true:
		var b := 0
		for i in spots.size():
			if worth[i] > worth[b]:
				b = i
		if worth[b] < 3:
			break
		var p: Vector2 = spots[b]
		here.append(p)
		var s := City.sector(p)
		if not City.street.folk.has(s):
			City.street.folk[s] = []
		City.street.folk[s].append(p)
		for k in alone:
			alone[k] = alone[k].filter(func(q): return absf(q.x - p.x) >= VIEW.x or absf(q.y - p.y) >= VIEW.y)
		for i in spots.size():
			if worth[i] > 0 and absf(spots[i].x - p.x) < VIEW.x * 2 and absf(spots[i].y - p.y) < VIEW.y * 2:
				worth[i] = gain.call(spots[i])
	var left := 0
	for k in alone:
		left += alone[k].size()
		if alone[k].size() > 3:
			print("  nobody near ", Vector2(k) * cell)
	# more people written than needed: they go wherever it is emptiest
	for s in Content.folk:
		var some: Array = City.street.folk.get(s, [])
		var can := spots.filter(func(p): return City.sector(p) == s)
		var d := can.map(func(p): return here.map(func(q): return p.distance_to(q)).min())
		while some.size() < Content.folk[s]:
			var b := 0
			for i in can.size():
				if d[i] > d[b]:
					b = i
			some.append(can[b])
			here.append(can[b])
			for i in can.size():
				d[i] = minf(d[i], can[i].distance_to(can[b]))
		if some.size() > Content.folk[s]:
			print("  sector %s needs %d more people in data/folk.txt" % [s, some.size() - Content.folk[s]])
	fixed = here
	print("%d of %d places see nobody" % [left, open.size()])

## Out of the many places in `can`, n that are as far as possible from one another: the first few already cover it all.
func _spread(can: Array, d: Array, n: int) -> Array:
	var out: Array = []
	while out.size() < n and not can.is_empty():
		var b := 0
		for i in can.size():
			if d[i] > d[b]:
				b = i
		if d[b] < 170:
			print("  no room for more than %d of %d" % [out.size(), n])
			break
		out.append(can[b])
		for i in can.size():
			d[i] = minf(d[i], can[i].distance_to(out[-1]))
	return out

func _wild() -> void:
	City.street.bits = {}
	for s in Data.WILD:
		var alleys: Array = City.d.alleys.filter(func(a): return City.sector(a) == s)
		var can := alleys.duplicate()
		for r in City.d.roads:
			for d in range(60, int(Crowd._len(r[1])) - 60, 75):
				var a := Crowd.at(r[1], d)
				if City.sector(a[0]) == s:
					can.append(a[0] + a[1].orthogonal() * r[2] * (.3 if d % 2 else -.3))
		var fine := func(p): return City.BOUNDS.grow(-160).has_point(p) and City.roomy(p, 26) and not City.shut(p) and _far(p, stops, 330) and not _hole(p, 45)
		alleys = alleys.filter(func(p): return fine.call(p) and _far(p, doors, 120))
		can = can.filter(func(p): return fine.call(p) and _far(p, doors, 190) and _far(p, fixed, 95) and not World.ALLEY.grow(420).has_point(p))
		var want := 0
		for q in Data.WILD[s]:
			want += q[1]
		City.street.wild[s] = _spread(can, can.map(func(p): return p.distance_to(City.stop(s)) * .5), want)
		City.street.bits[s] = _spread(alleys, alleys.map(func(p): return p.distance_to(City.stop(s))), 10)
