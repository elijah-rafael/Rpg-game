class_name Stack
## Decides which building is drawn over which.
## Buildings lean away from the camera, so whichever of two stands nearer to it has to be drawn later.
## Any two that don't overlap have a straight line between them, and the camera's side of that line says which
## is nearer. When the camera crosses the line neither of them covers the other, so the swap can't be seen.

var nodes: Array = []
var shapes: Array = []           # per building: outline, how high it reaches, roof sign
var rows: Array = []             # who can hide whom: [a, b, normal, offset]; past the line, b is the nearer one
var rows_was := PackedByteArray()
var low := 10                    # z of the farthest building
var step := 2                    # leaves room for a sign on each roof
var most := 1900
var only: PackedInt32Array = []     # the city sorts just the buildings that are loaded
var live: Array = []
var part := false

func add(n: Node2D, outline: PackedVector2Array, high: float, sign_ = null) -> void:
	nodes.append(n)
	shapes.append([outline, high, sign_])

func find_rows() -> void:
	var boxes := []
	for s in shapes:
		var bb := Rect2(s[0][0], Vector2.ZERO)
		for q in s[0]:
			bb = bb.expand(q)
		boxes.append(bb)
	for i in shapes.size():
		for j in range(i + 1, shapes.size()):
			# further apart than the taller one can lean on any screen
			var reach := 1.1 * maxf(shapes[i][1], shapes[j][1])
			if not boxes[i].grow(reach).intersects(boxes[j]):
				continue
			var best := -INF
			var row := []
			for side in 2:
				var p: PackedVector2Array = shapes[i if side == 0 else j][0]
				var o: PackedVector2Array = shapes[j if side == 0 else i][0]
				var mid := Vector2.ZERO
				for q in p:
					mid += q / p.size()
				for k in p.size():
					var a := p[k]
					var b := p[(k + 1) % p.size()]
					if a.distance_squared_to(b) < 1:
						continue
					var n := (b - a).orthogonal().normalized()
					if n.dot(mid - a) > 0:
						n = -n
					var gap := INF
					for q in o:
						gap = minf(gap, n.dot(q - a))
					if gap > best:
						best = gap
						row = [i, j, n, n.dot(a) + maxf(0, gap) / 2] if side == 0 else [j, i, n, n.dot(a) + maxf(0, gap) / 2]
			if best < reach:
				rows.append(row)
	rows_was.resize(rows.size())
	rows_was.fill(2)

## Sort only these from now on. The rows between them were worked out by the baker.
func use(ids: PackedInt32Array, rows_: Array) -> void:
	only = ids
	live = rows_
	part = true
	rows_was.resize(live.size())
	rows_was.fill(2)

func sort(c: Vector2) -> void:
	if not part:
		if rows.is_empty():
			if shapes.size() < 2:
				return
			find_rows()
		live = rows
	var same := true
	for i in live.size():
		var r: Array = live[i]
		var s := 1 if r[2].dot(c) > r[3] else 0
		if s != rows_was[i]:
			rows_was[i] = s
			same = false
	if same:
		return
	# layers, from the far ones up
	var all: PackedInt32Array = only if part else PackedInt32Array(range(shapes.size()))
	var n := all.size()
	var over := {}
	var waits := {}
	var under := {}
	var layer := {}
	for i in all:
		over[i] = []
		waits[i] = 0
		layer[i] = 0
	for i in live.size():
		var r: Array = live[i]
		var far: int = r[0] if rows_was[i] == 1 else r[1]
		var by: int = r[1] if rows_was[i] == 1 else r[0]
		over[far].append(by)
		waits[by] += 1
	var todo := []
	for i in all:
		if waits[i] == 0:
			todo.append(i)
	var left := n
	var k := 0
	while left > 0:
		if k == todo.size():
			# a ring of buildings, each in front of the next. Follow what lies under what until it comes round,
			# then start with the farthest one of the ring: anybody else would be put in the wrong place for nothing
			if under.is_empty():
				for i in live.size():
					var r: Array = live[i]
					var by: int = r[1] if rows_was[i] == 1 else r[0]
					if not under.has(by):
						under[by] = []
					under[by].append(r[0] if rows_was[i] == 1 else r[1])
			var at := -1
			for i in all:
				if waits[i] > 0:
					at = i
					break
			var way := []
			while not at in way:
				way.append(at)
				for i in under[at]:
					if waits[i] > 0:
						at = i
						break
			way = way.slice(way.find(at))
			# two of the ring that don't touch on the screen may as well be the other way round
			var loose := false
			for i in way.size():
				var up: int = way[i]
				var down: int = way[(i + 1) % way.size()]
				if up != down and not _meet(up, down, c):
					over[down].erase(up)
					under[up].erase(down)
					waits[up] -= 1
					if waits[up] == 0:
						todo.append(up)
					loose = true
					break
			if loose:
				continue
			var pick := -1
			var bd := -1.0
			for i in way:
				if nodes[i].position.distance_squared_to(c) > bd:
					bd = nodes[i].position.distance_squared_to(c)
					pick = i
			waits[pick] = 0
			todo.append(pick)
		var a: int = todo[k]
		k += 1
		left -= 1
		waits[a] = -1
		for b in over[a]:
			if waits[b] < 0:
				continue
			layer[b] = maxi(layer[b], layer[a] + 1)
			waits[b] -= 1
			if waits[b] == 0:
				todo.append(b)
	for i in all:
		nodes[i].z_index = low + mini(layer[i], most) * step
		if shapes[i][2] and not part:
			shapes[i][2].z_index = nodes[i].z_index + 1

## Does one of these two cover any of the other on the screen?
func _meet(a: int, b: int, c: Vector2) -> bool:
	var x := _seen(a, c)
	var y := _seen(b, c)
	for q in Geometry2D.intersect_polygons(x, y):
		var s := 0.0
		for i in q.size():
			s += q[i].cross(q[(i + 1) % q.size()])
		if absf(s) > 120:
			return true
	return false

## What a building takes up on the screen, from the street to the top.
func _seen(i: int, c: Vector2) -> PackedVector2Array:
	var p := PackedVector2Array(shapes[i][0])
	for q in shapes[i][0]:
		p.append(c + (q - c) * (1 + shapes[i][1] * .00105))
	return Geometry2D.convex_hull(p)
