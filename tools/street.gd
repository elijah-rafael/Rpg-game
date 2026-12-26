extends Node
## Run after tools/bake.tscn, and again when people or doors in the city have moved. Works out where you can walk,
## then finds places for the people of data/folk.txt, so that wherever you are in the streets there is somebody to
## talk to on the screen, and for the trouble in data/foes.txt (@wild), spread evenly. Writes data/street.dat.
## godot --headless --path . res://tools/street.tscn

const VIEW := Vector2(375, 600)       # half of what a phone shows, less what lies under the buttons
var reach := PackedByteArray()
var open: Array = []                  # every place you can stand, coarse
var fixed: Array = []                 # who is always there anyway
var taken: Array = []                 # where anybody or anything stands at some point in the story
var things: Array = []                # what people collect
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
		if e.get("col", "") != "":
			things.append(e.p)
		elif e.t != "door":
			taken.append(e.p)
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

## Walks into everything there is to walk into, in steps half as long as the bitmap keeps, because the slanted alleys of
## /tmp are hardly wider than the hero.
func _flood() -> void:
	reach.resize(City.WIDE * 480 / 8)
	const H := City.STEP / 2
	var wide := City.WIDE * 2
	var q := PackedInt32Array()
	var seen := PackedByteArray()
	seen.resize(wide * 960)
	for p in [Vector2(1338, 5290), City.ISLE + Vector2(0, 700)]:
		var c := Vector2i((p / H).round())
		q.append(c.y * wide + c.x)
		seen[q[-1]] = 1
	var i := 0
	while i < q.size():
		var c := Vector2i(q[i] % wide, q[i] / wide)
		i += 1
		var o := Vector2i((Vector2(c) / 2).round())
		var k := o.y * City.WIDE + o.x
		reach[k >> 3] |= 1 << (k & 7)
		if c.x % 6 == 0 and c.y % 6 == 0:
			open.append(Vector2(c) * H)
		for d in [1, -1, wide, -wide]:
			var n: int = q[i - 1] + d
			if n > wide and n < seen.size() - wide and not seen[n]:
				seen[n] = 1
				if City.roomy(Vector2(n % wide, n / wide) * H, 17.5):
					q.append(n)
	print("%d places to stand" % q.size())
	_closed(seen, wide, H)
	_narrow(seen, wide, H)

const EASY := 26.0            # half of a way that nobody thinks about twice

## Says where you can go but would have to look for the gap: every way has to be wide enough for the hero and as much again.
func _narrow(seen: PackedByteArray, wide: int, H: float) -> void:
	var easy := {}
	for k in seen.size():
		if seen[k] and City.roomy(Vector2(k % wide, k / wide) * H, EASY):
			easy[k] = true
	var isles := []
	var todo := easy.duplicate()
	while not todo.is_empty():
		var q := [todo.keys()[0]]
		todo.erase(q[0])
		var i := 0
		while i < q.size():
			for d in [1, -1, wide, -wide]:
				if todo.erase(q[i] + d):
					q.append(q[i] + d)
			i += 1
		if q.size() > 12:
			isles.append(q)
	isles.sort_custom(func(a, b): return a.size() > b.size())
	for q in isles.slice(1):
		print("  narrow way to %d cells at %s" % [q.size(), Vector2(q[0] % wide, q[0] / wide) * H])
	# what is left when everything within reach of an easy place is taken away
	var near := PackedByteArray()
	near.resize(seen.size())
	var n := int(ceil(EASY * 1.35 / H))
	for k in easy:
		for y in range(-n, n + 1):
			for x in range(-n, n + 1):
				if Vector2(x, y).length() <= EASY * 1.35 / H:
					near[k + y * wide + x] = 1
	var left := {}
	for k in seen.size():
		if seen[k] and not near[k] and City.roomy(Vector2(k % wide, k / wide) * H, 17.5):
			left[k] = true
	var many := 0
	while not left.is_empty():
		var q := [left.keys()[0]]
		left.erase(q[0])
		var i := 0
		while i < q.size():
			for d in [1, -1, wide, -wide]:
				if left.erase(q[i] + d):
					q.append(q[i] + d)
			i += 1
		if q.size() >= 3:
			many += 1
			print("  narrow: %d cells at %s" % [q.size(), Vector2(q[q.size() / 2] % wide, q[q.size() / 2] / wide) * H])
	print("%d narrow places, %d parts of the city behind one" % [many, isles.size() - 1])

## Says where there is open ground that looks as if you could walk there, and you can't.
func _closed(seen: PackedByteArray, wide: int, H: float) -> void:
	var walked := {}
	for k in seen.size():
		if seen[k] and City.roomy(Vector2(k % wide, k / wide) * H, 17.5):
			walked[k] = true
	var left := {}
	for y in range(int(110 / H), int(13090 / H)):
		for x in range(int(110 / H), int(16100 / H)):
			var k := y * wide + x
			if walked.has(k) or not City.roomy(Vector2(x, y) * H, 11):
				continue
			var by := false
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					by = by or walked.has(k + dx + dy * wide)
			if not by:
				left[k] = true
	var n := 0
	while not left.is_empty():
		var q := [left.keys()[0]]
		left.erase(q[0])
		var i := 0
		var r := Rect2(Vector2(q[0] % wide, q[0] / wide) * H, Vector2.ZERO)
		while i < q.size():
			for d in [1, -1, wide, -wide]:
				if left.erase(q[i] + d):
					q.append(q[i] + d)
					r = r.expand(Vector2((q[i] + d) % wide, (q[i] + d) / wide) * H)
			i += 1
		if q.size() >= 6:
			n += 1
			print("  closed off: %d cells at %s, %s" % [q.size(), r.position, r.size])
	print("%d places look open and are closed off" % n)

func _far(p: Vector2, a: Array, d: float) -> bool:
	return a.all(func(q): return q.distance_squared_to(p) > d * d)

func _hole(p: Vector2, r: float) -> bool:
	return City.d.bad.any(func(b): return b[0].distance_to(p) < b[1] + r)

## Places at the edge of the pavement with a wall behind them, or out in the open: never in the mouth of an alley.
func _spots() -> Array:
	var out := []
	for r in City.d.roads + City.d.walks.map(func(w): return ["", w[0], 10.0]):
		var l := Crowd._len(r[1])
		var s := 90.0
		while s < l - 80:
			var a := Crowd.at(r[1], s)
			for k in [-1.0, 1.0]:
				var n: Vector2 = a[1].orthogonal() * k
				var p: Vector2 = a[0] + n * (r[2] / 2 + 12)
				if City.BOUNDS.grow(-150).has_point(p) and City.roomy(p, 21) and [45, 75].all(func(x): return City.roomy(p - n * x, 20)) and not City.shut(p) and not World.QUIET.grow(30).has_point(p) and _far(p, doors, 135) and _far(p, stops, 230) and not _hole(p, 130):
					var wall := [-60, -30, 0, 30, 60].all(func(x): return not City.roomy(p + n * 34 + a[1] * x, 6))
					if wall or City.roomy(p, 85):
						out.append(p)
			s += 60
	return out

func _folk() -> void:
	var spots := _spots().filter(func(p): return _far(p, taken, 80) and _far(p, things, 60))
	var here: Array = fixed.duplicate()
	# every place you can stand that has nobody on its screen yet
	var alone := {}
	var cell := 200.0
	for p in open:
		if City.sector(p) in ["5", "6"] or World.QUIET.grow(30).has_point(p):
			continue
		if not here.any(func(q): return absf(q.x - p.x) < VIEW.x and absf(q.y - p.y) < VIEW.y):
			var k := Vector2i((p / cell).floor())
			if not alone.has(k):
				alone[k] = []
			alone[k].append(p)
	for k in alone:
		for p in alone[k]:
			if City.BOUNDS.grow(-50).has_point(p) and City.roomy(p, 34) and _far(p, taken, 80) and _far(p, things, 60) and _far(p, doors, 110) and _far(p, stops, 230) and not _hole(p, 60):
				spots.append(p)
				break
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
## d is how far each is from what is there already.
func _spread(can: Array, d: Array, n: int, least := 130.0) -> Array:
	var out: Array = []
	while out.size() < n and not can.is_empty():
		var b := 0
		for i in can.size():
			if d[i] > d[b]:
				b = i
		if d[b] < least:
			break
		out.append(can[b])
		for i in can.size():
			d[i] = minf(d[i], can[i].distance_to(out[-1]))
	return out

const BITS := 10            # parity bits to a sector

## Parity bits lie in the alleys, and where a sector hasn't enough of those, in quiet corners of its streets: never where
## there is something else to find. Trouble keeps off all of them.
func _wild() -> void:
	City.street.bits = {}
	for s in Data.WILD:
		var alleys: Array = City.d.alleys.filter(func(a): return City.sector(a) == s and not World.QUIET.grow(30).has_point(a))
		var can := alleys.duplicate()
		var edge := []
		for r in City.d.roads:
			for d in range(60, int(Crowd._len(r[1])) - 60, 75):
				var a := Crowd.at(r[1], d)
				if City.sector(a[0]) == s:
					can.append(a[0] + a[1].orthogonal() * r[2] * (.3 if d % 2 else -.3))
					edge.append(a[0] + a[1].orthogonal() * r[2] * (.42 if d % 2 else -.42))
		var fine := func(p): return City.BOUNDS.grow(-160).has_point(p) and City.roomy(p, 26) and not City.shut(p) and _far(p, stops, 330) and not _hole(p, 45)
		alleys = alleys.filter(func(p): return fine.call(p) and City.roomy(p, 28) and _far(p, doors, 120) and _far(p, taken, 95))
		edge = edge.filter(func(p): return fine.call(p) and _far(p, doors, 190) and _far(p, taken, 95) and _far(p, fixed, 95) and not World.QUIET.grow(30).has_point(p))
		can = can.filter(func(p): return fine.call(p) and _far(p, doors, 190) and _far(p, taken, 95) and _far(p, fixed, 95) and not World.QUIET.grow(30).has_point(p))
		var want := 0
		for q in Data.WILD[s]:
			want += q[1]
		var clear := func(p, a: Array): return a.map(func(q): return p.distance_to(q)).min()
		var bits := _spread(alleys, alleys.map(func(p): return minf(p.distance_to(City.stop(s)), clear.call(p, things))), BITS, 450)
		if bits.size() < BITS:
			bits += _spread(edge, edge.map(func(p): return minf(p.distance_to(City.stop(s)), clear.call(p, things + bits))), BITS - bits.size(), 300)
		if bits.size() < BITS:
			print("  no room for more than %d of %d parity bits in sector %s" % [bits.size(), BITS, s])
		City.street.bits[s] = bits
		City.street.wild[s] = _spread(can, can.map(func(p): return minf(p.distance_to(City.stop(s)) * .5, clear.call(p, things + bits))), want)
		if City.street.wild[s].size() < want:
			print("  no room for more than %d of %d wild ones in sector %s" % [City.street.wild[s].size(), want, s])
