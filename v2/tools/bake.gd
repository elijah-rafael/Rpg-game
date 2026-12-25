extends Node
## Turns tools/city_def.gd into data/city.dat: every building, street, lamp and shadow of the city as ready-made
## meshes, cut into chunks the game can load while you walk.
##   godot --headless --path . res://tools/bake.tscn

const D := preload("res://tools/city_def.gd")
const P := preload("res://tools/pave.gd")
const CH := Vector2(1350, 1100)          # size of a chunk
const PAVE := 34.0                       # pavement between a kerb and a wall
const OUT := 1250.0                      # how far the dressing goes on past the edge
const HALF := 76.0                       # half the motorway
const DECK := 16.0

var roads := {}                          # id -> [points, width, name]
var ids: Array = []
var land: Array = []                     # polygons you can stand on
var chunks := {}
var buildings: Array = []
var solids: Array = []
var doors := {}
var alleys: Array = []
var lamps: Array = []
var peds: Array = []
var stops := {}
var rail := PackedVector2Array()
var rng := RandomNumberGenerator.new()
var trees: Array = []
var pits: Array = []
var bad: Array = []

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	rng.seed = 2038
	roads = D.roads()
	ids = roads.keys()
	land = [D.land()]
	for q in D.PIERS:
		land.append(Build.rect(q[0], q[1], q[2], q[3]))
	land.append(D.isle())
	P.all = ids.map(func(k): return [roads[k][0], roads[k][1]]) + D.outer_roads()
	_rail()
	_ground()
	_water_edges()
	_streets()
	_zones()
	print("streets ", Time.get_ticks_msec() - t0)
	_blocks()
	print("blocks ", Time.get_ticks_msec() - t0, "  buildings ", buildings.size())
	_island()
	_motorways()
	_tunnels()
	_verify()
	_furniture()
	_holes()
	print("details ", Time.get_ticks_msec() - t0)
	_save()
	print("done ", Time.get_ticks_msec() - t0)
	get_tree().quit()

# ------------------------------------------------------------------ polygons

func poly_of(z: Array) -> PackedVector2Array:
	if z.size() == 3:
		return Art.poly(28, z[2], 0, Vector2(z[0], z[1]))
	if z.size() == 5:
		var p := PackedVector2Array()
		for i in 40:
			p.append(Vector2(z[0], z[1]) + Vector2(cos(TAU * i / 40) * z[2], sin(TAU * i / 40) * z[3]))
		return p
	return Build.rect(z[0], z[1], z[2], z[3])

static func area(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a) / 2

static func box(p: PackedVector2Array) -> Rect2:
	var b := Rect2(p[0], Vector2.ZERO)
	for q in p:
		b = b.expand(q)
	return b

static func mid(p: PackedVector2Array) -> Vector2:
	var c := Vector2.ZERO
	var a := 0.0
	for i in p.size():
		var k := p[i].cross(p[(i + 1) % p.size()])
		a += k
		c += (p[i] + p[(i + 1) % p.size()]) * k
	return c / (3 * a) if absf(a) > 1 else p[0]

## The part of p on the side of the line that n points to.
static func side_of(p: PackedVector2Array, at: Vector2, n: Vector2) -> Array:
	var d := n.orthogonal() * 40000
	var q := PackedVector2Array([at - d, at + d, at + d + n * 40000, at - d + n * 40000])
	return Geometry2D.intersect_polygons(p, q).filter(func(x): return not Geometry2D.is_polygon_clockwise(x) and area(x) > 4)

## p without c. A hole is opened by cutting the piece in two first.
static func minus(p: PackedVector2Array, c: PackedVector2Array) -> Array:
	if not box(p).intersects(box(c)):
		return [p]
	var r := Geometry2D.clip_polygons(p, c)
	var hole = null
	for x in r:
		if Geometry2D.is_polygon_clockwise(x):
			hole = x
	if hole == null:
		return r.filter(func(x): return area(x) > 30)
	var out := []
	for s in [Vector2.RIGHT, Vector2.LEFT]:
		for half in side_of(p, box(hole).get_center(), s):
			out.append_array(minus(half, c))
	return out

static func minus_all(ps: Array, c: PackedVector2Array) -> Array:
	var out := []
	for p in ps:
		out.append_array(minus(p, c))
	return out

static func band(line: PackedVector2Array, half: float) -> Array:
	return Geometry2D.offset_polyline(line, half, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)

func inside(p: Vector2) -> bool:
	return land.any(func(l): return Geometry2D.is_point_in_polygon(p, l))

# ------------------------------------------------------------------ chunks and what is drawn in them

func chunk(p: Vector2) -> Dictionary:
	var k := Vector2i((p / CH).floor())
	if not chunks.has(k):
		chunks[k] = {"v": PackedVector2Array(), "c": PackedColorArray(), "hv": PackedVector2Array(), "hu": PackedVector2Array(), "hc": PackedColorArray(),
			"text": [], "g": PackedVector2Array(), "gc": PackedColorArray(), "b": [], "low": Build.new(), "lanes": [], "live": []}
	return chunks[k]

func tri(ch: Dictionary, p: PackedVector2Array, c: Color) -> void:
	for i in Geometry2D.triangulate_polygon(p):
		ch.v.append(p[i])
		ch.c.append(c)

## A filled shape; big ones are cut along the chunks.
func fill(p: PackedVector2Array, c: Color) -> void:
	var b := box(p)
	var a := Vector2i((b.position / CH).floor())
	var z := Vector2i((b.end / CH).floor())
	if a == z:
		tri(chunk(b.get_center()), p, c)
		return
	for x in range(a.x, z.x + 1):
		for y in range(a.y, z.y + 1):
			var r := Build.rect(x * CH.x, y * CH.y, CH.x, CH.y)
			for q in Geometry2D.intersect_polygons(p, r):
				if not Geometry2D.is_polygon_clockwise(q):
					tri(chunk(box(r).get_center()), q, c)

func seg(a: Vector2, b: Vector2, c: Color, w: float) -> void:
	var l := a.distance_to(b)
	if l < .01:
		return
	if l > 700:
		seg(a, (a + b) / 2, c, w)
		seg((a + b) / 2, b, c, w)
		return
	var n := (b - a).orthogonal() / l * w / 2
	var ch := chunk((a + b) / 2)
	for q in [a - n, b - n, b + n, a - n, b + n, a + n]:
		ch.v.append(q)
		ch.c.append(c)

func line(p: PackedVector2Array, c: Color, w: float, closed := false) -> void:
	for i in p.size() - (0 if closed else 1):
		seg(p[i], p[(i + 1) % p.size()], c, w)

func ring(at: Vector2, r: float, c: Color, w: float, n := 48) -> void:
	line(Art.poly(n, r, 0, at), c, w, true)

func dot(at: Vector2, r: float, c: Color, n := 14) -> void:
	tri(chunk(at), Art.poly(n, r, 0, at), c)

func oval(at: Vector2, r: Vector2, c: Color, rot := 0.0) -> void:
	tri(chunk(at), Transform2D(rot, r, 0, at) * Art.poly(18, 1), c)

func rect(r: Rect2, c: Color, a := 0.0, at := Vector2.ZERO) -> void:
	fill(Transform2D(a, at) * Build.rect(r.position.x, r.position.y, r.size.x, r.size.y), c)

func halo(at: Vector2, r: float, c: Color) -> void:
	var ch := chunk(at)
	for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		ch.hv.append(at + q * r)
		ch.hu.append((q + Vector2.ONE) / 2)
		ch.hc.append(Color(c.r * c.a, c.g * c.a, c.b * c.a, 1))

func text(at: Vector2, s: String, size: int, c: Color, a := 0.0) -> void:
	chunk(at).text.append([at, s, size, c, a])

func tint(p: Vector2) -> Color:
	return D.sectors()[D.sector(p.clamp(Vector2(110, 110), Vector2(15990, 13090)))][2]

# ------------------------------------------------------------------ ground, coast, streets

func _ground() -> void:
	# the dressing round the outside, and the land itself
	var all := [Build.rect(-OUT, -OUT, 16000 + OUT, OUT + 101), Build.rect(-OUT, 13099, 16000 + OUT, OUT), Build.rect(-OUT, 99, OUT + 2, 13002)] + land
	for p in all:
		var b := box(p)
		for x in range(int(floor(b.position.x / 450)), int(floor(b.end.x / 450)) + 1):
			for y in range(int(floor(b.position.y / 550)), int(floor(b.end.y / 550)) + 1):
				var r := Build.rect(x * 450, y * 550, 450, 550)
				var c := Vector2(x + .5, y + .5) * Vector2(450, 550)
				for q in Geometry2D.intersect_polygons(p, r):
					if Geometry2D.is_polygon_clockwise(q):
						continue
					var ch := chunk(c)
					for i in Geometry2D.triangulate_polygon(q):
						ch.g.append(q[i])
						ch.gc.append(tint(q[i]))

func _on_edge(p: Vector2) -> bool:
	return p.x <= 101 or p.y <= 101 or p.y >= 13099

func _coast() -> Array:
	var out := []
	for l in land:
		for i in l.size():
			var a: Vector2 = l[i]
			var b: Vector2 = l[(i + 1) % l.size()]
			if (a.x <= 101 and b.x <= 101) or (a.y <= 101 and b.y <= 101) or (a.y >= 13099 and b.y >= 13099):
				continue
			var left := [PackedVector2Array([a, b])]
			for o in land:
				if o != l:
					var nx := []
					for s in left:
						nx.append_array(Geometry2D.clip_polyline_with_polygon(s, o))
					left = nx
			for s in left:
				out.append([s[0], s[-1], l])
	return out

func _water_edges() -> void:
	for s in _coast():
		var a: Vector2 = s[0]
		var b: Vector2 = s[1]
		var L := a.distance_to(b)
		if L < 2:
			continue
		var d := (b - a) / L
		var n := d.orthogonal()
		if Geometry2D.is_point_in_polygon((a + b) / 2 + n * 3, s[2]):
			n = -n
		var c := tint((a + b) / 2)
		var steps := int(L / 300) + 1
		for i in steps:
			var p := a + d * L * i / steps
			var q := a + d * L * (i + 1) / steps
			var ch := chunk((p + q) / 2)
			# the quay wall, then light on the water that fades out
			for k in [[0.0, 14.0, Color(.075, .095, .14, 1), Color(.03, .04, .065, 1)], [14.0, 120.0, Color(c.r * .3, c.g * .3, c.b * .3, .55), Color(c, 0)]]:
				var qd := [[p + n * k[0], k[2]], [q + n * k[0], k[2]], [q + n * k[1], k[3]], [p + n * k[0], k[2]], [q + n * k[1], k[3]], [p + n * k[1], k[3]]]
				for v in qd:
					ch.v.append(v[0])
					ch.c.append(v[1])
		seg(a, b, Color(c.lerp(Color.WHITE, .2), .75), 3)
		seg(a - n * 12, b - n * 12, Color(c, .18), 8)
		var x := 40.0
		while x < L - 20:
			dot(a + d * x - n * 14, 5, Color(.12, .14, .2))
			dot(a + d * x - n * 14, 2.5, Color(1, .9, .7, .8))
			x += 170

func _streets() -> void:
	var asphalt := Color(.044, .056, .088)
	for q in P.surfaces(P.KERB):
		fill(q, Color(.072, .092, .138))
	for q in P.surfaces(0):
		fill(q, asphalt)
	for o in [[-2.0, .22, 2.0], [11.0, .07, 1.0]]:
		for l in P.outline(o[0]):
			for i in l[0].size() - 1:
				seg(l[0][i], l[0][i + 1], Color(tint(l[0][i]), o[1]), o[2])
	for i in P.all.size():
		_road(P.all[i][0], P.all[i][1], i)
	for k in ids:
		_names(roads[k])

func _road(p: PackedVector2Array, w: float, ri: int) -> void:
	var outer := ri >= ids.size()
	var wide := w >= 150
	for l in P.along(ri, p):
		var n := Crowd._len(l)
		var many := int((n + 26) / 48)
		var step := (n + 26) / maxi(1, many)
		for i in many:
			var a := Crowd.at(l, i * step)
			seg(a[0], a[0] + a[1] * 22, Color(1, 1, 1, .17), 2.5)
		if w < 60:
			continue
		for e in [[l[0], l[1]], [l[-1], l[-2]]]:
			if P.open_end(p, e[0]):
				continue
			var d: Vector2 = (e[0] - e[1]).normalized()
			var bars := int((w - 14) / 11)
			for i in bars:
				var q: Vector2 = e[0] + d * 8 + d.orthogonal() * (i - (bars - 1) / 2.0) * 11
				seg(q, q + d * 15, Color(1, 1, 1, .085), 5)
	if w < 74:
		return
	var offs := [-w * .16, w * .16]
	if wide:
		offs = []
		for k in 4:
			offs.append_array([(k + 1.3) * w * .065, -(k + 1.3) * w * .065])
	for o in offs:
		for l in P.along(ri, Traffic.offset(p, o)):
			var c := D.CYAN if wide else tint(l[l.size() / 2])
			line(l, Color(.012, .018, .032), 5)
			line(l, Color(c, .16), 1.5)
			for e in [l[0], l[-1]]:
				dot(e, 3.5, Color(.012, .018, .032), 8)
				dot(e, 2, Color(c, .30), 8)
			var L := Crowd._len(l)
			if L > 150 and not outer:
				# pulses only need the middle of the line to know where they belong
				chunk(Crowd.at(l, L / 2)[0]).lanes.append([l, L, c, 1.0 if o > 0 else -1.0, rng.randf_range(150, 260), rng.randf() * 900, 620.0 if wide else 900.0])

var names: Array = []            # the same again, for src/labels.gd

func _names(rd: Array) -> void:
	if rd[2] == "":
		return
	var p: PackedVector2Array = rd[0]
	for i in p.size() - 1:
		var L := p[i].distance_to(p[i + 1])
		if L < 300:
			continue
		var d := (p[i + 1] - p[i]) / L
		var x := minf(260.0, L / 2)
		while x < L - 110:
			var a := d.angle()
			if a > PI / 2 + .01: a -= PI
			if a < -PI / 2 + .01: a += PI
			var q: Vector2 = p[i] + d * x
			var at: Vector2 = q + Vector2.from_angle(a).orthogonal() * -rd[1] * .32
			var size := int(clampf(rd[1] * .26, 20, 30))
			text(at, rd[2], size, Color(tint(q), .42), a)
			names.append([at, rd[2], size, tint(q), a])
			x += 900 if rd[1] > 125 else 640

# ------------------------------------------------------------------ open ground

func _zones() -> void:
	for z in D.ZONES:
		var p := poly_of(z[1])
		var b := box(p)
		var at := b.get_center()
		var c := tint(at)
		match z[0]:
			"plaza":
				if z[1].size() == 3:
					var R: float = z[1][2]
					fill(p, Color(.054, .068, .104))
					for r in [[R - 1, .22], [R - 24, .08], [R * .62, .2], [R * .42, .2]]:
						ring(at, r[0], Color(c, r[1]), 2, 72)
					for i in 24:
						var a := TAU * i / 24
						seg(at + Vector2.from_angle(a) * R * .62, at + Vector2.from_angle(a) * (R - 24), Color(c, .07), 2)
					halo(at, R * 1.2, Color(c, .07))
				else:
					fill(p, Color(.054, .068, .104))
					line(p, Color(c, .25), 2, true)
					for x in range(int(b.position.x) + 40, int(b.end.x), 40):
						seg(Vector2(x, b.position.y), Vector2(x, b.end.y), Color(c, .05), 1)
					for y in range(int(b.position.y) + 40, int(b.end.y), 40):
						seg(Vector2(b.position.x, y), Vector2(b.end.x, y), Color(c, .05), 1)
					var n := int(b.size.x / 190)
					for i in n:
						_tree(Vector2(b.position.x + (i + .5) * b.size.x / n, b.position.y + 46), 30, c)
			"park": _park(p, b)
			"lake", "pool":
				fill(p, Color(.012, .030, .052))
				line(p, Color(D.CYAN, .55), 3, true)
				var o := Geometry2D.offset_polygon(p, 12)
				line(o[0], Color(D.CYAN, .16), 10, true)
				solids.append(p)
				if z[0] == "lake":
					# columns of ones and noughts under the surface
					for i in 190:
						var q := at + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * Vector2(z[1][2] - 70, z[1][3] - 60)
						text(q, ["0", "1", "01", "10", "110", "0010", "{ }", "NULL", "csv", "?"][rng.randi() % 10], rng.randi_range(14, 30), Color(D.CYAN, rng.randf_range(.06, .24)))
					for i in 60:
						var q := at + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * Vector2(z[1][2] - 160, z[1][3] - 90)
						seg(q, q + Vector2(rng.randf_range(40, 130), 0), Color(D.CYAN, .10), 2)
				else:
					for i in range(1, int(b.size.y / 40)):
						seg(Vector2(b.position.x, b.position.y + i * 40), Vector2(b.end.x, b.position.y + i * 40), Color(1, 1, 1, .08), 2)
			"yard":
				fill(p, Color(.046, .050, .070))
				line(p, Color(c, .15), 2, true)
				for i in int(b.size.y / 34):
					seg(b.position + Vector2(6, i * 34 + 10), Vector2(b.end.x - 6, b.position.y + i * 34 + 14), Color(1, 1, 1, .018), 1)
				for i in int(b.get_area() / 30000):
					oval(_in(b, 40), Vector2(rng.randf_range(20, 44), rng.randf_range(10, 22)), Color(c, .09))
			"alley":
				fill(p, Color(.050, .050, .078))
				for y in range(int(b.position.y) + 20, int(b.end.y), 34):
					seg(Vector2(b.position.x, y), Vector2(b.end.x, y + 6), Color(1, 1, 1, .02), 1)
				for i in 5:
					var q := _in(b, 34)
					oval(q, Vector2(rng.randf_range(24, 40), 15), Color(D.ROSE, .10))
					oval(q + Vector2(4, 4), Vector2(18, 8), Color(D.BLUE, .10))
				halo(at + Vector2(0, -90), 190, Color(D.ROSE, .10))
				halo(at + Vector2(0, 130), 170, Color(D.CYAN, .10))
			"market":
				fill(p, Color(.062, .052, .076))
				for x in range(int(b.position.x) + 40, int(b.end.x), 40):
					seg(Vector2(x, b.position.y), Vector2(x, b.end.y), Color(c, .06), 1)
				for y in range(int(b.position.y) + 40, int(b.end.y), 40):
					seg(Vector2(b.position.x, y), Vector2(b.end.x, y), Color(c, .06), 1)
				var pal := [D.ORANGE, D.ROSE, D.GOLD, D.TEAL]
				var n := int(b.size.x / 170)
				for i in n:
					_stall(Vector2(b.position.x + (i + .5) * b.size.x / n, b.position.y + (70 if i % 2 else 150)), pal[i % 4])
			"stacks":
				fill(p, Color(.050, .056, .076))
				line(p, Color(D.GOLD, .3), 3, true)
				_containers(b)
			"blank":
				# a plot where a house used to be. Only its outline is left.
				fill(p, Color(.030, .030, .044))
				for i in 4:
					var a: Vector2 = p[i]
					var e: Vector2 = p[(i + 1) % 4]
					var L := a.distance_to(e)
					var x := 0.0
					while x < L:
						seg(a + (e - a) * x / L, a + (e - a) * minf(x + 14, L) / L, Color(1, 1, 1, .42), 2.5)
						x += 26
				text(at + Vector2(0, 8), "<optimized out>", 24, Color(1, 1, 1, .26))

func _in(b: Rect2, m: float) -> Vector2:
	return Vector2(rng.randf_range(b.position.x + m, b.end.x - m), rng.randf_range(b.position.y + m, b.end.y - m))

func _near_road(p: Vector2, m: float) -> bool:
	for k in ids:
		if P._dist(p, roads[k][0]) < roads[k][1] / 2 + m:
			return true
	return false

func _tree(at: Vector2, r: float, c: Color) -> void:
	halo(at, r * 2.2, Color(c, .16))
	dot(at, r, Color(c.r * .07, c.g * .09, c.b * .08, .9), 20)
	for i in 5:
		var a := TAU * i / 5 + at.x
		var p := at + Vector2.from_angle(a) * r * .55
		seg(at, p, Color(c, .6), 2)
		for k in [-.45, .45]:
			var q := at + Vector2.from_angle(a + k) * r * .95
			seg(p, q, Color(c, .45), 1.4)
			dot(q, 3.2, Color(c, .85), 8)
		dot(p, 3.6, Color(c, .9), 8)
	dot(at, 4.5, c, 10)
	trees.append(at)
	solids.append(Art.poly(8, 15, 0, at))

func _park(p: PackedVector2Array, b: Rect2) -> void:
	var c := D.GREEN if D.sector(b.get_center()) == "2" else tint(b.get_center()).lerp(D.GREEN, .6)
	# grass: short strokes. Paths and buildings are laid over or left out later
	var lake: Array = D.ZONES.filter(func(z): return z[0] == "lake")[0][1]
	for i in int(b.get_area() / 5200):
		var q := _in(b, 12)
		if _near_road(q, 16) or Vector2((q.x - lake[0]) / (lake[2] + 40), (q.y - lake[1]) / (lake[3] + 40)).length() < 1:
			continue
		for k in 3:
			var o := q + Vector2(k * 6 - 6, rng.randf_range(-3, 3))
			seg(o, o + Vector2(rng.randf_range(-4, 4), -9), Color(c, .20), 1.5)
	var want := int(b.get_area() / 26000)
	var got: Array = []
	for i in want * 6:
		if got.size() >= want:
			break
		var q := _in(b, 40)
		if _near_road(q, 60) or Vector2((q.x - lake[0]) / (lake[2] + 90), (q.y - lake[1]) / (lake[3] + 90)).length() < 1 or not inside(q):
			continue
		if got.any(func(o): return o.distance_to(q) < 118) or _taken(q, 60):
			continue
		got.append(q)
		_tree(q, rng.randf_range(26, 44), [c, D.TEAL, D.ACID, D.GREEN, D.ROSE][rng.randi() % 5] if rng.randf() < .4 else c)

## Is a named building going to stand here?
func _taken(p: Vector2, m: float) -> bool:
	for q in _named():
		var o := Geometry2D.offset_polygon(q.lot, m)
		if Geometry2D.is_point_in_polygon(p, o[0]):
			return true
	return false

func _stall(o: Vector2, c: Color) -> void:
	halo(o, 110, Color(c, .18))
	rect(Rect2(o + Vector2(-44, -22), Vector2(88, 40)), Color(.05, .05, .08))
	for i in 6:
		rect(Rect2(o + Vector2(-44 + i * 88 / 6.0, -26), Vector2(88 / 6.0, 20)), Color(c, .75 if i % 2 else .25))
	for i in 5:
		dot(o + Vector2(-34 + i * 17, 6), 4.5, Color(c.lerp(Color.WHITE, .3), .8), 8)
	line(Build.rect(o.x - 44, o.y - 26, 88, 44), Color(c, .7), 1.5, true)
	solids.append(Build.rect(o.x - 44, o.y - 22, 88, 40))

func _containers(b: Rect2) -> void:
	var pal := [D.ORANGE, D.TEAL, D.BLUE, D.ROSE, D.GOLD, D.VIOLET]
	var y := b.position.y + 70
	var row := 0
	while y < b.end.y - 60:
		var x := b.position.x + 70 + (row % 2) * 40
		while x < b.end.x - 230:
			if rng.randf() < .86:
				for k in 2:
					var z := 30.0 * rng.randi_range(1, 3)
					_building(Build.rect(x + k * 102, y, 98, 44), z, pal[rng.randi() % 6], {"plain": true})
			x += 204 + 78
		y += 44 + 82
		row += 1

# ------------------------------------------------------------------ buildings

var named_: Array = []

## Named buildings, set against the nearest street.
func _named() -> Array:
	if not named_.is_empty():
		return named_
	for q in D.BUILDINGS:
		var at := Vector2(q[2], q[3])
		var want: Vector2 = {"n": Vector2.UP, "s": Vector2.DOWN, "e": Vector2.RIGHT, "w": Vector2.LEFT}[q[4]]
		var bd := INF
		var f := Vector2.ZERO
		var dir := Vector2.RIGHT
		var side := want
		for k in ids:
			var p: PackedVector2Array = roads[k][0]
			for i in p.size() - 1:
				var s := (p[i + 1] - p[i]).normalized()
				if absf(s.dot(want)) > .8:
					continue
				var c := Geometry2D.get_closest_point_to_segment(at, p[i], p[i + 1])
				var d := c.distance_to(at)
				if d < bd:
					bd = d
					dir = s
					var n := s.orthogonal()
					if n.dot(want) < 0:
						n = -n
					f = c + n * (roads[k][1] / 2 + PAVE)
					side = n
		if bd > 130:
			print("  ! ", q[0], " is ", int(bd), " from a street")
		var n := side
		var al := n.orthogonal()
		var w: float = q[5]
		var dp: float = q[6]
		var lot := PackedVector2Array([f - al * w / 2, f + al * w / 2, f + al * w / 2 + n * dp, f - al * w / 2 + n * dp])
		if Geometry2D.is_polygon_clockwise(lot):
			lot.reverse()
		var c := f + n * dp / 2
		var fp: PackedVector2Array
		if q[9].begins_with("round"):
			# the front corners are missing, so the door sits on the flat of the first side
			var k := 14 if q[9] == "round" else 5
			fp = PackedVector2Array()
			var r := dp / 2 / cos(PI / k)
			for i in k:
				fp.append(c + (-n).rotated((i + .5) * TAU / k) * r)
		else:
			fp = PackedVector2Array()
			for v in Build.footprint({"w": w, "h": dp, "s": q[9]}):
				# the yard of a U is at the back, so the door has a wall to be in
				fp.append(c - al * v.x * signf(al.cross(n)) - n * v.y * (-1.0 if q[9] == "U" else 1.0))
		if Geometry2D.is_polygon_clockwise(fp):
			fp.reverse()
		named_.append({"id": q[0], "name": q[1], "lot": lot, "fp": fp, "z": float(q[7]), "c": q[8], "door": f - n * 6, "n": -n, "s": q[9], "sign": -n * dp * .2 if q[9] == "U" else Vector2.ZERO})
	return named_

## How much of p lies in any of these.
static func shared(p: PackedVector2Array, these: Array) -> float:
	var a := 0.0
	for q in these:
		for x in Geometry2D.intersect_polygons(p, q):
			a += area(x)
	return a

## A help for laying out the city: finds a place for one more building in every block that has none you can enter,
## and wherever the next door would be a long walk away. Prints lines for CityDef.BUILDINGS (FIT=1, see README).
func _fit(free: Array) -> void:
	const SIZE := {"1": [320, 280, 180], "2": [260, 200, 60], "3": [320, 240, 70], "4": [240, 210, 120], "7": [300, 230, 90], "8": [280, 220, 80], "9": [200, 170, 50]}
	var taken: Array = _named().map(func(q): return q.lot)
	var at: Array = _named().map(func(q): return q.door)
	var spots := []              # every place a door could be: [door, block, lot, line]
	for k in ids:
		var p: PackedVector2Array = roads[k][0]
		for i in p.size() - 1:
			var dir := (p[i + 1] - p[i]).normalized()
			for d in range(120, int(p[i].distance_to(p[i + 1])) - 110, 45):
				var c := p[i] + dir * d
				var s := D.sector(c)
				if not SIZE.has(s):
					continue
				for n in [dir.orthogonal(), -dir.orthogonal()]:
					var f: Vector2 = c + n * (roads[k][1] / 2 + PAVE)
					for scale in [1.15, 1.0, .85, .7, .55, .4]:
						var w: float = roundf(SIZE[s][0] * scale / 10) * 10
						var h: float = roundf(SIZE[s][1] * scale / 10) * 10
						var lot := PackedVector2Array([f - dir * w / 2, f + dir * w / 2, f + dir * w / 2 + n * h, f - dir * w / 2 + n * h])
						var b := -1
						for q in free.size():
							if Geometry2D.is_point_in_polygon(mid(lot), free[q]) and shared(lot, [free[q]]) > area(lot) * .995:
								b = q
						if b < 0:
							continue
						var side: String = ("s" if n.y > 0 else "n") if absf(n.y) > .6 else ("e" if n.x > 0 else "w")
						spots.append([f, b, lot, '["?%s", "", %d, %d, "%s", %d, %d, %d, X, ""],' % [s, c.x, c.y, side, w, h, SIZE[s][2]], scale, s])
						break
	var good := func(q): return at.all(func(x): return x.distance_to(q[0]) > 260) and taken.all(func(l): return shared(q[2], [l]) < 1)
	var put := func(q, why):
		taken.append(q[2])
		at.append(q[0])
		print("FIT %s %s" % [why, q[3]])
	var room := func(q): return minf(1100, at.map(func(x): return x.distance_to(q[0])).min()) + 500 * q[4]
	for b in free.size():
		if area(free[b]) < 40000 or _named().any(func(q): return Geometry2D.is_point_in_polygon(mid(q.lot), free[b])):
			continue
		var can := spots.filter(func(q): return q[1] == b and good.call(q))
		if can.is_empty():
			print("FIT none for ", mid(free[b]).round(), " ", area(free[b]))
			continue
		can.sort_custom(func(x, y): return room.call(x) > room.call(y))
		put.call(can[0], "block")
	while true:
		var best = null
		var far := 900.0
		for q in spots:
			var d: float = at.map(func(x): return x.distance_to(q[0])).min()
			if d > far and good.call(q):
				far = d
				best = q
		if best == null:
			break
		put.call(best, "far")

func _blocks() -> void:
	# everything that is neither street, open ground nor shore is built on
	var free: Array = [D.land()]
	var outer: Array = [Build.rect(-OUT, -OUT, 16000 + OUT, OUT + 100), Build.rect(-OUT, 13100, 16000 + OUT, OUT), Build.rect(-OUT, 100, OUT + 100, 13000)]
	for i in P.all.size():
		for q in band(P.all[i][0], P.all[i][1] / 2 + PAVE):
			free = minus_all(free, q)
			outer = minus_all(outer, q)
		for e in [P.all[i][0][0], P.all[i][0][-1]]:
			free = minus_all(free, Art.poly(12, P.all[i][1] / 2 + PAVE, PI / 12, e))
	for z in D.ZONES:
		free = minus_all(free, poly_of(z[1]))
	free = minus_all(free, Build.rect(D.STRIP[0] - 4, D.STRIP[1] - 4, D.STRIP[2] + 4, D.STRIP[3] + 8))
	for q in band(D.motorways()[0][0], 116):
		outer = minus_all(outer, q)
	print("  blocks: ", free.size())
	for s in _coast():
		if s[0].distance_to(s[1]) < 4:
			continue
		var m: float = {"9": 66.0, "8": 120.0}.get(D.sector((s[0] + s[1]) / 2), 100.0)
		var d: Vector2 = (s[1] - s[0]).normalized() * m * .6
		free = minus_all(free, band(PackedVector2Array([s[0] - d, s[1] + d]), m)[0])
	var free0 := free.duplicate()
	for q in _named():
		var a := area(q.lot)
		var got := 0.0
		for f in free:
			for x in Geometry2D.intersect_polygons(f, q.lot):
				got += area(x)
		var zone := D.ZONES.any(func(z): return z[0] == "park" and Geometry2D.is_point_in_polygon(mid(q.lot), poly_of(z[1])))
		if got < a * .97 and not zone:
			print("  ! ", q.id, " does not fit: ", int(100 * got / a), "%")
		free = minus_all(free, q.lot)
		var b := {"fp": q.fp, "z": q.z, "c": q.c, "name": q.name, "id": q.id, "s": q.s, "sign": q.sign}
		_building(q.fp, q.z, q.c, b)
		doors[q.id] = [q.door, q.n]
	if OS.has_environment("FIT"):
		_fit(free0)
	for f in free:
		if area(f) > 300:
			var s := D.sector(mid(f))
			_split(f, D.style(s), f, false)
	for f in outer:
		if area(f) > 300:
			var c := mid(f)
			_split(f, D.style(D.sector(c.clamp(Vector2(110, 110), Vector2(15990, 13090)))), f, true)

## Directions and lengths of the tightest box round p: [centre, long axis, length, width]
func _axis(p: PackedVector2Array) -> Array:
	var best := []
	var bw := INF
	var hull := Geometry2D.convex_hull(p)
	for i in hull.size() - 1:
		var d := (hull[i + 1] - hull[i])
		if d.length() < 1:
			continue
		d = d.normalized()
		var n := d.orthogonal()
		var a0 := INF; var a1 := -INF; var b0 := INF; var b1 := -INF
		for q in hull:
			a0 = minf(a0, q.dot(d)); a1 = maxf(a1, q.dot(d))
			b0 = minf(b0, q.dot(n)); b1 = maxf(b1, q.dot(n))
		if (a1 - a0) * (b1 - b0) < bw:
			bw = (a1 - a0) * (b1 - b0)
			var c := d * (a0 + a1) / 2 + n * (b0 + b1) / 2
			best = [c, d, a1 - a0, b1 - b0] if a1 - a0 >= b1 - b0 else [c, n, b1 - b0, a1 - a0]
	return best

func _split(p: PackedVector2Array, st: Dictionary, block: PackedVector2Array, far: bool) -> void:
	var x := _axis(p)
	if x.is_empty():
		return
	var lot: float = st.lot * (1.25 if far else 1.0)
	if x[2] > st.run and x[3] > 60:
		var at: Vector2 = x[0] + x[1] * x[2] * rng.randf_range(-.08, .08)
		var h: float = st.alley / 2
		for s in [-1.0, 1.0]:
			for q in side_of(p, at + x[1] * s * h, x[1] * s):
				_split(q, st, block, far)
		if not far:
			for q in side_of(p, at - x[1] * h, x[1]):
				for r in side_of(q, at + x[1] * h, -x[1]):
					alleys.append(r)
		return
	if x[2] > lot * 1.45 or area(p) > lot * lot * 1.9:
		var at: Vector2 = x[0] + x[1] * x[2] * rng.randf_range(-.12, .12)
		for s in [-1.0, 1.0]:
			for q in side_of(p, at, x[1] * s):
				_split(q, st, block, far)
		return
	for q in _convex(p, 0):
		_lot(q, st, block, far)

## Cuts at inner corners until every piece is convex, or near enough.
func _convex(p: PackedVector2Array, deep: int) -> Array:
	if deep > 5 or area(Geometry2D.convex_hull(p)) < area(p) * 1.05:
		return [p]
	var n := p.size()
	var worst := -1
	var w := 0.0
	for i in n:
		var a := (p[i] - p[(i + n - 1) % n]).normalized()
		var b := (p[(i + 1) % n] - p[i]).normalized()
		if a.cross(b) < w:
			w = a.cross(b)
			worst = i
	if worst < 0:
		return [p]
	var d := (p[worst] - p[(worst + n - 1) % n]).normalized().orthogonal()
	var out := []
	for s in [-1.0, 1.0]:
		for q in side_of(p, p[worst], d * s):
			out.append_array(_convex(q, deep + 1))
	return out

func _lot(p: PackedVector2Array, st: Dictionary, block: PackedVector2Array, far: bool) -> void:
	var x := _axis(p)
	var c: Color = st.pal[rng.randi() % st.pal.size()]
	if area(p) < 1400 or x[3] < 26:
		if not far:
			_building(p, 12.0, c.darkened(.4), {"plain": true, "bar": true})
		return
	var z := rng.randf_range(st.z0, st.z1)
	if st.k == "tower" and x[3] < 120:
		z *= .5
	# fronts don't quite line up
	var jit: float = {"shack": 22.0, "tower": 4.0, "villa": 0.0}.get(st.k, 13.0)
	if x[3] > 90 and jit > 0:
		for i in p.size():
			var a := p[i]
			var b := p[(i + 1) % p.size()]
			if a.distance_to(b) < 50 or not _on_rim((a + b) / 2, block):
				continue
			var n := (b - a).normalized().orthogonal()
			if not Geometry2D.is_point_in_polygon((a + b) / 2 + n * 3, p):
				n = -n
			var tilt := n.rotated(rng.randf_range(-.05, .05)) if st.k == "shack" else n
			var cut := side_of(p, (a + b) / 2 + n * rng.randf_range(0, jit), tilt)
			if cut.size() == 1 and area(cut[0]) > area(p) * .72:
				p = cut[0]
				break
	if st.k == "villa" and not far and x[3] > 190:
		_villa(p, x, c, z)
		return
	_building(p, z, c, {"far": far, "k": st.k})

func _on_rim(p: Vector2, block: PackedVector2Array) -> bool:
	for i in block.size():
		if Geometry2D.get_closest_point_to_segment(p, block[i], block[(i + 1) % block.size()]).distance_to(p) < 2:
			return true
	return false

## A big house behind a hedge: the whole plot is private.
func _villa(p: PackedVector2Array, x: Array, c: Color, z: float) -> void:
	solids.append(p)
	fill(p, Color(.026, .052, .048))
	var g := D.GREEN.lerp(c, .25)
	for i in p.size():
		var a := p[i]
		var b := p[(i + 1) % p.size()]
		var d := (b - a).normalized()
		var n := d.orthogonal() * 7
		if not Geometry2D.is_point_in_polygon((a + b) / 2 + n, p):
			n = -n
		var bar := PackedVector2Array([a, b, b + n * 2, a + n * 2])
		chunk((a + b) / 2).low.prism(bar, 0, 16, Color(g.r * .7, g.g * .7, g.b * .7), 4000.0, 3.0)
	var w: float = x[2] * rng.randf_range(.46, .6)
	var h: float = x[3] * rng.randf_range(.42, .54)
	var at: Vector2 = x[0] + x[1] * x[2] * rng.randf_range(-.12, .12)
	var fp := Transform2D(x[1].angle(), at) * Build.footprint({"w": w, "h": h, "s": ["rect", "L", "J", "cut", "U"][rng.randi() % 5]})
	var room := Geometry2D.offset_polygon(p, -24)
	if room.is_empty():
		return
	var parts := Geometry2D.intersect_polygons(fp, room[0])
	if parts.is_empty():
		return
	parts.sort_custom(func(a, b): return area(a) > area(b))
	fp = parts[0]
	_building(fp, z, c, {"k": "villa", "yard": true})
	# a pool or a tree in the garden
	for i in 5:
		var q: Vector2 = x[0] + x[1] * rng.randf_range(-.42, .42) * x[2] + x[1].orthogonal() * rng.randf_range(-.4, .4) * x[3]
		var off := Geometry2D.offset_polygon(p, -34)
		var keep := Geometry2D.offset_polygon(fp, 34)
		if off.is_empty() or keep.is_empty() or not Geometry2D.is_point_in_polygon(q, off[0]) or Geometry2D.is_point_in_polygon(q, keep[0]):
			continue
		if i == 0:
			oval(q, Vector2(34, 20), Color(.02, .10, .14), x[1].angle())
			line(Transform2D(x[1].angle(), Vector2(34, 20), 0, q) * Art.poly(18, 1), Color(D.CYAN, .7), 2, true)
			halo(q, 70, Color(D.CYAN, .14))
		else:
			dot(q, 15, Color(g.r * .09, g.g * .11, g.b * .1), 12)
			ring(q, 15, Color(g, .45), 1.5, 12)
			dot(q, 3, Color(g, .8), 8)

## Puts a building on the map: mesh, footprint and where it belongs in the drawing order.
func _building(fp: PackedVector2Array, z: float, c: Color, ex := {}) -> void:
	var at := box(fp).get_center()
	if Geometry2D.is_polygon_clockwise(fp):
		fp = fp.duplicate()
		fp.reverse()
	var far: bool = ex.get("far", false)
	if not far and not ex.get("yard", false):
		solids.append(fp)
	var loc := PackedVector2Array()
	for q in fp:
		loc.append(q - at)
	var g := Build.new()
	var i := buildings.size()
	if ex.get("bar", false):
		chunk(at).low.prism(fp, 0, z, Color(c.r, c.g, c.b), 4000.0, 3.0)
		return
	var high := _shape(g, loc, z, c, i, ex)
	# the glow where it meets the street
	var ff := Build.new()
	ff.outline(fp, 0.0, Color(c.r * .7, c.g * .7, c.b * .7), 9.0)
	var ch := chunk(at)
	ch.low.v.append_array(ff.v)
	ch.low.uv.append_array(ff.uv)
	ch.low.col.append_array(ff.col)
	ch.b.append(i)
	var bb := box(fp)
	buildings.append({"at": at, "hull": Geometry2D.convex_hull(fp), "high": high, "z": z, "c": c, "name": ex.get("name", ""), "s": ex.get("s", ""), "w": bb.size.x, "h": bb.size.y,
		"v": g.v, "uv": g.uv, "col": g.col, "fp": fp, "far": far, "deck": 0, "id": ex.get("id", ""), "sign": ex.get("sign", Vector2.ZERO)})

## Returns how high it reaches.
func _shape(g: Build, p: PackedVector2Array, z: float, c: Color, i: int, ex: Dictionary) -> float:
	var s := (i * 137) % 3000 + 0.0
	g.prism(p, 0, z, c, s, 7.0)
	if ex.get("plain", false):
		return z
	var k: String = ex.get("k", "block")
	var bb := box(p)
	var small := minf(bb.size.x, bb.size.y)
	var ht := z
	var top := p
	var dim := Color(c.r * .5, c.g * .5, c.b * .5)
	match k:
		"tower":
			for step in 2:
				var ins := Geometry2D.offset_polygon(top, -small * (.13 + step * .03), Geometry2D.JOIN_MITER)
				if ins.size() == 1 and area(ins[0]) > 3500:
					var h2 := ht * rng.randf_range(1.12, 1.24)
					g.prism(ins[0], ht, h2, c, s + 900 * (step + 1), 5.0)
					ht = h2
					top = ins[0]
			if rng.randf() < .4:
				var m := box(top).get_center()
				g.prism(Art.poly(6, 5, 0, m), ht, ht + 60, Color(1, .35, .35), 5.0, 2.0)
				return ht + 60
		"works":
			# saw-tooth roofs and chimneys
			var x := _axis(p)
			var n := int(x[2] / 62)
			for j in n:
				var o: Vector2 = x[0] + x[1] * (j - (n - 1) / 2.0) * 58
				var r := Transform2D(x[1].angle(), o) * Build.rect(-17, -x[3] * .36, 34, x[3] * .72)
				var ok := true
				for q in r:
					ok = ok and Geometry2D.is_point_in_polygon(q, p)
				if ok:
					g.prism(r, z, z + 15, dim, 5.0, 2.5)
			ht = z + 15
			if rng.randf() < .5 and small > 110:
				var m := bb.get_center() + Vector2(rng.randf_range(-.3, .3) * bb.size.x, rng.randf_range(-.3, .3) * bb.size.y)
				if _well_in(m, p, 26):
					g.prism(Art.poly(10, 21, 0, m), z, z + rng.randf_range(90, 150), Color(.75, .45, .35), i * 21.0, 5.0)
					return z + 150
		"shack":
			var ins := Geometry2D.offset_polygon(p, -small * .2, Geometry2D.JOIN_MITER)
			if rng.randf() < .35 and ins.size() == 1:
				ht = z * rng.randf_range(1.25, 1.6)
				g.prism(ins[0], z, ht, c.lerp(D.ORANGE, .3), s + 300, 3.0)
			else:
				var x := _axis(p)
				for j in range(-3, 4):
					var a: Vector2 = x[0] + x[1] * j * 20
					if _well_in(a, p, 18):
						var n: Vector2 = x[1].orthogonal() * x[3] * .38
						g.quad(a - n, a + n, a + n + x[1] * 3, a - n + x[1] * 3, Vector2(0, z), Vector2(0, z), Vector2(0, z), Vector2(0, z), Color(dim.r * .5, dim.g * .5, dim.b * .5, 1))
			return ht
		"villa", "low", "shed":
			var ins := Geometry2D.offset_polygon(p, -small * .24, Geometry2D.JOIN_MITER)
			if ins.size() == 1 and area(ins[0]) > 900:
				ht = z * 1.32
				g.prism(ins[0], z, ht, c, 4000.0 if k == "shed" else s + 300, 3.0)
			return ht
		_:
			if z > 125 and ex.get("s", "") != "U":
				var ins := Geometry2D.offset_polygon(p, -small * .16, Geometry2D.JOIN_MITER)
				if ins.size() == 1 and ins[0].size() >= 3 and area(ins[0]) > 2500:
					ht = z * (1.22 if ex.get("name", "") != "" else rng.randf_range(1.16, 1.42))
					g.prism(ins[0], z, ht, c, s + 900, 5.0)
					top = ins[0]
			else:
				var inn := Geometry2D.offset_polygon(p, -12.0, Geometry2D.JOIN_MITER)
				if inn.size() == 1:
					g.outline(inn[0], z, Color(c.r * .35, c.g * .35, c.b * .35), 3.0)
	# rooftop plant: vents, tanks, access huts
	bb = box(top)
	var want := int(clampf(area(top) / 11000.0, 1, 4))
	for tries in 20:
		if want <= 0:
			break
		var sz := Vector2(rng.randf_range(18, 40), rng.randf_range(16, 34))
		var o := Vector2(rng.randf_range(bb.position.x, bb.end.x - sz.x), rng.randf_range(bb.position.y, bb.end.y - sz.y))
		var r := Build.rect(o.x, o.y, sz.x, sz.y) if rng.randf() < .7 else Art.poly(8, sz.y * .55, 0, o + sz / 2)
		var ok := true
		for q in r:
			ok = ok and Geometry2D.is_point_in_polygon(q, top)
		if ok:
			g.prism(r, ht, ht + rng.randf_range(10, 28), dim, 5.0, 2.5)
			want -= 1
	return ht + 28

static func _well_in(m: Vector2, p: PackedVector2Array, r: float) -> bool:
	for i in 8:
		if not Geometry2D.is_point_in_polygon(m + Vector2.from_angle(TAU * i / 8) * r, p):
			return false
	return true

# ------------------------------------------------------------------ the island

func _island() -> void:
	var o: Vector2 = D.ISLE
	dot(o, 640, Color(.048, .062, .098), 60)
	for r in [630, 520, 400, 290]:
		ring(o, r, Color(D.ICE, .10), 2, 90)
	halo(o, 900, Color(D.ICE, .06))
	var k := Color("7fa6d8")
	# (inner radius, outer radius, from, to) with 0 = south
	for s in [[340, 386, .3, 2.2], [340, 386, 2.24, 4.04], [340, 386, 4.08, 5.98], [540, 580, .34, 1.9], [540, 580, 1.95, 3.6], [540, 580, 3.65, 5.94]]:
		var a0: float = s[2] + PI / 2
		var a1: float = s[3] + PI / 2
		var n := maxi(5, int((a1 - a0) * 6))
		for i in n:
			var p := PackedVector2Array()
			for q in [[s[0], i], [s[1], i], [s[1], i + 1], [s[0], i + 1]]:
				p.append(o + Vector2.from_angle(lerpf(a0, a1, q[1] / float(n))) * q[0])
			_building(p, 64.0 if s[0] == 340 else 42.0, k, {"plain": true})
	var tower := Art.poly(16, 215, PI / 16, o)
	_building(tower, 300.0, D.ICE, {"name": "KERNEL", "id": "kernel"})
	doors["kernel"] = [o + Vector2(0, 222), Vector2.DOWN]

# ------------------------------------------------------------------ motorways

func _motorways() -> void:
	# pillars keep clear of the streets, and of the motorway that lies on the ground
	var streets: Array = P.all + [[D.motorways()[0][0], HALF * 2]]
	_strip()
	for mi in D.motorways().size():
		var way: PackedVector2Array = D.motorways()[mi][0]
		var zs: PackedFloat32Array = D.motorways()[mi][1]
		# the soft shadow of what stands up
		for i in way.size() - 1:
			if zs[i] + zs[i + 1] > 20:
				for k in 5:
					for q in band(PackedVector2Array([way[i], way[i + 1]]), HALF + 34 - k * 9):
						fill(q, Color(0, 0, .01, .12))
		# in pieces, each of which knows what it hides
		var i := 0
		while i < way.size() - 1:
			var a := way[i]
			var b := way[i + 1]
			if zs[i] < 1 and zs[i + 1] < 1:
				var j := i + 1
				while j < way.size() - 1 and zs[j + 1] < 1:
					j += 1
				_ground_way(way.slice(i, j + 1))
				i = j
				continue
			if zs[i] != zs[i + 1]:
				var j := i + 1
				while j < way.size() - 1 and j < i + 4 and zs[j + 1] != zs[j]:
					j += 1
				_ramp(way, zs, i, j, mi)
				i = j
				continue
			var d := (b - a).normalized()
			var L := a.distance_to(b)
			var turn := func(k: int) -> bool: return k > 0 and k < way.size() - 1 and absf((way[k] - way[k - 1]).normalized().dot((way[k + 1] - way[k]).normalized())) < .3
			var x0 := HALF + 8 if turn.call(i) else 0.0
			var x1 := L - (HALF + 8 if turn.call(i + 1) else 0.0)
			var n := maxi(1, int((x1 - x0) / 620))
			for j in n:
				_deck([a + d * lerpf(x0, x1, j / float(n)), a + d * lerpf(x0, x1, (j + 1) / float(n)), ""], zs[i], mi, streets)
			if turn.call(i + 1):
				_deck([b, b, "corner", d, (way[i + 2] - b).normalized()], zs[i], mi, streets)
			i += 1

## Points beside a line, with the corners mitred.
static func _beside(l: PackedVector2Array, o: float) -> PackedVector2Array:
	return DeckCars.offset(l, o)

## A motorway that lies on the ground: just paint, and a rail on each side.
func _ground_way(way: PackedVector2Array) -> void:
	for q in band(way, HALF + 8):
		fill(q, Color(.030, .038, .060))
	for q in band(way, HALF):
		fill(q, Color(.054, .066, .097))
	for s in [-1.0, 1.0]:
		line(_beside(way, s * (HALF - 5)), Color(.19, .20, .23), 2)
		line(_beside(way, s * 3), Color(.35, .29, .18), 2)
		var l := _beside(way, s * 37.5)
		var x := 0.0
		var L := Crowd._len(l)
		while x < L - 30:
			var a := Crowd.at(l, x)
			seg(a[0], a[0] + a[1] * 26, Color(.20, .21, .24), 2.4)
			x += 74
		_rails(_beside(way, s * (HALF + 13)))
	# lights down the middle
	var x := 160.0
	while x < Crowd._len(way):
		var a := Crowd.at(way, x)
		halo(a[0], 210, Color(D.GOLD, .10))
		dot(a[0], 5, Color(.10, .12, .17), 10)
		dot(a[0], 2.5, Color(1, .93, .8), 8)
		x += 330

func _rails(l: PackedVector2Array) -> void:
	for i in l.size() - 1:
		var n := maxi(1, int(l[i].distance_to(l[i + 1]) / 400))
		for k in n:
			var a := l[i].lerp(l[i + 1], k / float(n))
			var b := l[i].lerp(l[i + 1], (k + 1) / float(n))
			var o := (b - a).orthogonal().normalized() * 3.5
			var p := PackedVector2Array([a - o, b - o, b + o, a + o])
			if Geometry2D.is_polygon_clockwise(p):
				p.reverse()
			chunk((a + b) / 2).low.prism(p, 0, 16, Color(.30, .36, .46), 4000.0, 2.0)

## Where a car has to be to belong to this stretch. At the foot of a ramp that goes a good way further, so that its
## headlights are never cut off by the ramp.
func _reach(b: Dictionary) -> PackedVector2Array:
	var p: PackedVector2Array = Geometry2D.offset_polygon(b.hull, 70)[0]
	if b.get("foot", 0.0) != 0.0:
		for q in p.duplicate():
			p.append(q + Vector2(0, b.foot * 105))
		p = Geometry2D.convex_hull(p)
		p.remove_at(p.size() - 1)
	return p

## The shut-off ground round the middle motorway, where it comes down.
func _strip() -> void:
	var r := Build.rect(D.STRIP[0], D.STRIP[1], D.STRIP[2], D.STRIP[3])
	fill(r, Color(.034, .042, .064))
	for i in int(D.STRIP[3] / 40):
		var y: float = D.STRIP[1] + 20 + i * 40
		if absf(y - 6600) > 1100:
			seg(Vector2(D.STRIP[0] + 8, y), Vector2(D.STRIP[0] + D.STRIP[2] - 8, y - 12), Color(1, 1, 1, .025), 2)
	_rails(PackedVector2Array([Vector2(5701, 4502), Vector2(5503, 4502), Vector2(5503, 8698), Vector2(5701, 8698)]))
	solids.append(r)

## A stretch that climbs and bends: a wall on each side while it is low, pillars once it is high.
func _ramp(way: PackedVector2Array, zs: PackedFloat32Array, i0: int, i1: int, mi: int) -> void:
	var at := (way[i0] + way[i1]) / 2
	var W := HALF + 8
	var g := Build.new()
	var strip := func(o: float, w: float, dz: float, c: Color) -> void:
		var l := _beside(way, o - w / 2)
		var r := _beside(way, o + w / 2)
		for i in range(i0, i1):
			g.quad(l[i] - at, l[i + 1] - at, r[i + 1] - at, r[i] - at, Vector2(0, zs[i] + dz), Vector2(0, zs[i + 1] + dz), Vector2(0, zs[i + 1] + dz), Vector2(0, zs[i] + dz), Color(c, 1))
	for s in [-1.0, 1.0]:
		var l := _beside(way, s * W)
		for i in range(i0, i1):
			var a := l[i] - at
			var b := l[i + 1] - at
			var low := [maxf(0, zs[i] - DECK), maxf(0, zs[i + 1] - DECK)]
			if zs[i] < 130 and zs[i + 1] < 130:
				low = [0.0, 0.0]
			g.quad(a, b, b, a, Vector2(0, low[0]), Vector2(0, low[1]), Vector2(0, zs[i + 1]), Vector2(0, zs[i]), Color(.075, .092, .14, 1))
			if zs[i] >= 130 and i % 4 == 2:
				var p := way[i] + (l[i] - way[i]) * .8
				if P.all.all(func(rd): return P._dist(p, rd[0]) > rd[1] / 2 + 20):
					_pillar(g, Build.rect(p.x - 12, p.y - 12, 24, 24), at, zs[i] - DECK)
	strip.call(0.0, W * 2, 0.0, Color(.030, .038, .060))
	strip.call(0.0, HALF * 2, 0.0, Color(.054, .066, .097))
	for s in [-1.0, 1.0]:
		strip.call(s * (HALF - 5), 2.0, 0.0, Color(.19, .20, .23))
		strip.call(s * 37.5, 2.4, 0.0, Color(.12, .13, .16))
		var l := _beside(way, s * (HALF + 6))
		for i in range(i0, i1):
			g.quad(l[i] - at, l[i + 1] - at, l[i + 1] - at, l[i] - at, Vector2(0, zs[i]), Vector2(0, zs[i + 1]), Vector2(0, zs[i + 1] + 9), Vector2(0, zs[i] + 9), Color(.075, .095, .145, 1))
		strip.call(s * (HALF + 6), 3.0, 9.0, Color(.36, .43, .52))
	strip.call(0.0, 2.5, 0.0, Color(.35, .29, .18))
	var pts := PackedVector2Array()
	for s in [-1.0, 1.0]:
		pts.append_array(_beside(way, s * W).slice(i0, i1 + 1))
	var hull := Geometry2D.convex_hull(pts)
	hull.remove_at(hull.size() - 1)
	if Geometry2D.is_polygon_clockwise(hull):
		hull.reverse()
	var H := maxf(zs[i0], zs[i1])
	chunk(at).b.append(buildings.size())
	buildings.append({"at": at, "hull": hull, "high": H + 9, "z": H, "c": D.GOLD, "name": "", "s": "", "w": 0.0, "h": 0.0, "v": g.v, "uv": g.uv, "col": g.col, "fp": hull, "far": false, "deck": mi + 1,
		"foot": 1.0 if zs[i1] < 1 else (-1.0 if zs[i0] < 1 else 0.0)})

## Where the motorway goes down under the ocean, at either end.
func _tunnels() -> void:
	for y in [0.0, 13200.0]:
		_building(Build.rect(15560, y - 98, 440, 196), 46.0, Color("8fa6c8"), {"plain": true, "far": true})
		for k in [15470.0, 15000.0]:
			text(Vector2(k, y - 48 if y > 0 else y + 48), "OCEAN TUNNEL", 22, Color(1, 1, 1, .3))

func _deck(q: Array, H: float, mi: int, streets: Array) -> void:
	var a: Vector2 = q[0]
	var b: Vector2 = q[1]
	var at := (a + b) / 2
	if at.x > 17600 or at.x < -1500 or at.y < -1450 or at.y > 14650:
		return
	var g := Build.new()
	var W := HALF + 8
	var hull: PackedVector2Array
	var gold := D.GOLD
	if q[2] == "corner":
		hull = Build.rect(at.x - W, at.y - W, W * 2, W * 2)
		for s in [Vector2(-56, -56), Vector2(56, -56), Vector2(56, 56), Vector2(-56, 56)]:
			_pillar(g, Build.rect(s.x - 13, s.y - 13, 26, 26), at, H - DECK)
		var into: Vector2 = q[3]
		var out: Vector2 = q[4]
		var sq := Build.rect(-W, -W, W * 2, W * 2)
		for i in 4:
			var v := sq[i]
			var w := sq[(i + 1) % 4]
			var n := ((v + w) / 2).normalized()
			if n.dot(into) > .5 or n.dot(-out) > .5:
				g.quad(v, w, w, v, Vector2(0, H - DECK), Vector2(0, H - DECK), Vector2(0, H), Vector2(0, H), Color(.085, .105, .16, 1))
		g.quad(sq[0], sq[1], sq[2], sq[3], Vector2(0, H), Vector2(0, H), Vector2(0, H), Vector2(0, H), Color(.054, .066, .097, 1))
		# the lines go round it
		var pin := (out - into) * W        # the inside corner
		for r in [[2.0, 3.0, Color(.36, .43, .52)], [W, 2.5, Color(.35, .29, .18)], [W * 2 - 2, 3.0, Color(.36, .43, .52)]]:
			var arc := PackedVector2Array()
			var f := (-out).angle()
			var sw := angle_difference(f, into.angle())
			for i in 13:
				arc.append(pin + Vector2.from_angle(f + sw * i / 12.0) * r[0])
			for i in 12:
				var n2 = (arc[i + 1] - arc[i]).orthogonal().normalized() * r[1] / 2
				g.quad(arc[i] - n2, arc[i + 1] - n2, arc[i + 1] + n2, arc[i] + n2, Vector2(0, H), Vector2(0, H), Vector2(0, H), Vector2(0, H), Color(r[2], 1))
	else:
		var d := (b - a).normalized()
		var n := d.orthogonal()
		hull = PackedVector2Array([a - n * W, b - n * W, b + n * W, a + n * W])
		var L := a.distance_to(b)
		var A := a - at
		var B := b - at
		var flat := func(o: float, w: float, h: float, c: Color) -> void:
			g.quad(A + n * (o - w / 2), B + n * (o - w / 2), B + n * (o + w / 2), A + n * (o + w / 2), Vector2(0, h), Vector2(0, h), Vector2(0, h), Vector2(0, h), Color(c, 1))
		# pillars, two and two with a beam across, clear of every street that passes below
		var x := 110.0
		while x < L - 60:
			var p := a + d * x
			if _in_the_way(p, n, streets, d):
				x += 20
				continue
			for s in [-66.0, 66.0]:
				var fp := Transform2D(d.angle(), p + n * s - at) * Build.rect(-13, -10, 26, 20)
				_pillar(g, fp, at, H - DECK)
			var e := d * 14
			var nn := n * (HALF - 4)
			g.quad(p - at - nn - e, p - at + nn - e, p - at + nn + e, p - at - nn + e, Vector2(0, H - DECK), Vector2(0, H - DECK), Vector2(0, H - DECK), Vector2(0, H - DECK), Color(.035, .042, .064, 1))
			x += 300
		for s in [-1.0, 1.0]:
			var o: Vector2 = n * s * W
			g.quad(A + o, B + o, B + o, A + o, Vector2(0, H - DECK), Vector2(0, H - DECK), Vector2(0, H), Vector2(0, H), Color(.085, .105, .16, 1))
			flat.call(s * W, 2.5, H - DECK, Color(.30, .36, .46))
		flat.call(0.0, W * 2, H, Color(.030, .038, .060))
		flat.call(0.0, HALF * 2, H, Color(.054, .066, .097))
		for s in [-1.0, 1.0]:
			flat.call(s * (HALF - 5), 2.0, H, Color(.19, .20, .23))
		flat.call(0.0, 2.5, H, Color(.35, .29, .18))
		x = 0
		while x < L - 26:
			for s in [-37.5, 37.5]:
				var o: Vector2 = A + d * x + n * s
				g.quad(o - n * 1.2, o + d * 26 - n * 1.2, o + d * 26 + n * 1.2, o + n * 1.2, Vector2(0, H), Vector2(0, H), Vector2(0, H), Vector2(0, H), Color(.20, .21, .24, 1))
			x += 74
		for s in [-1.0, 1.0]:
			var o: Vector2 = n * s * (HALF + 6)
			g.quad(A + o, B + o, B + o, A + o, Vector2(0, H), Vector2(0, H), Vector2(0, H + 9), Vector2(0, H + 9), Color(.075, .095, .145, 1))
			flat.call(s * (HALF + 6), 3.0, H + 9, Color(.36, .43, .52))
	if Geometry2D.is_polygon_clockwise(hull):
		hull.reverse()
	chunk(at).b.append(buildings.size())
	buildings.append({"at": at, "hull": hull, "high": H + 9, "z": H, "c": gold, "name": "", "s": "", "w": 0.0, "h": 0.0, "v": g.v, "uv": g.uv, "col": g.col, "fp": hull, "far": false, "deck": mi + 1})

func _pillar(g: Build, p: PackedVector2Array, at: Vector2, h: float) -> void:
	if Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	var u := 0.0
	var w := PackedVector2Array()
	for i in 4:
		var a := p[i]
		var b := p[(i + 1) % 4]
		var l := a.distance_to(b)
		g.quad(a, b, b, a, Vector2(u, 0), Vector2(u + l, 0), Vector2(u + l, h), Vector2(u, h), [Color(.24, .28, .38, .75), Color(.17, .20, .28, .75)][i % 2])
		u += l + 21
		w.append(a + at)
	if inside(mid(w)):
		solids.append(w)

func _in_the_way(p: Vector2, n: Vector2, streets: Array, d: Vector2) -> bool:
	for rd in streets:
		for s in [-66.0, 0.0, 66.0]:
			var q = p + n * s
			for i in rd[0].size() - 1:
				var e: Vector2 = (rd[0][i + 1] - rd[0][i]).normalized()
				if absf(e.dot(d)) > .97:
					continue        # the one it runs along
				if Geometry2D.get_closest_point_to_segment(q, rd[0][i], rd[0][i + 1]).distance_to(q) < rd[1] / 2 + 40:
					return true
	return false

# ------------------------------------------------------------------ the monorail

func _rail() -> void:
	var pts := D.RAIL.map(func(q): return Vector2(q[0], q[1]))
	var n: int = pts.size()
	for i in n:
		var p0: Vector2 = pts[(i + n - 1) % n]
		var p1: Vector2 = pts[i]
		var p2: Vector2 = pts[(i + 1) % n]
		var p3: Vector2 = pts[(i + 2) % n]
		if D.RAIL[i].size() > 2:
			stops[D.RAIL[i][2]] = rail.size()
		for k in 16:
			rail.append(p1.cubic_interpolate(p2, p0, p3, k / 16.0))
	rail.append(rail[0])

## Says so when something is built where it can't be: in a street, in the water, or with its door off the wall.
func _verify() -> void:
	var bands := []
	for k in ids:
		for q in band(roads[k][0], roads[k][1] / 2 + 8):
			bands.append([k, q, box(q)])
	for i in buildings.size():
		var b: Dictionary = buildings[i]
		if b.far or b.deck:
			continue
		for q in bands:
			if q[2].intersects(box(b.fp)):
				var a := 0.0
				for x in Geometry2D.intersect_polygons(b.fp, q[1]):
					a += area(x)
				if a > 40:
					print("  ! in the road: %s %s at %s, %d of %d in %s" % [i, b.name, b.at.round(), a, area(b.fp), q[0]])
		if b.name != "" and b.id != "kernel":
			var d: Array = doors[b.id]
			var near := INF
			var off := 0.0
			for j in b.fp.size():
				var u: Vector2 = b.fp[j]
				var v: Vector2 = b.fp[(j + 1) % b.fp.size()]
				var c := Geometry2D.get_closest_point_to_segment(d[0], u, v)
				if c.distance_to(d[0]) < near:
					near = c.distance_to(d[0])
					off = absf((v - u).normalized().dot(d[1]))
			if near > 8 or off > .1:
				print("  ! door of %s is %d from its wall, skew %.2f" % [b.id, near, off])

# ------------------------------------------------------------------ lamps, bins, alleys, holes

func _solid_near(p: Vector2, r: float) -> bool:
	for k in solid_grid.get(Vector2i((p / 200).floor()), []):
		var s: PackedVector2Array = solids[k]
		if Geometry2D.is_point_in_polygon(p, s):
			return true
		for i in s.size():
			if Geometry2D.get_closest_point_to_segment(p, s[i], s[(i + 1) % s.size()]).distance_to(p) < r:
				return true
	return not inside(p)

var solid_grid := {}

func _index() -> void:
	solid_grid = {}
	for k in solids.size():
		var b := box(solids[k]).grow(30)
		for x in range(int(floor(b.position.x / 200)), int(floor(b.end.x / 200)) + 1):
			for y in range(int(floor(b.position.y / 200)), int(floor(b.end.y / 200)) + 1):
				var key := Vector2i(x, y)
				if not solid_grid.has(key):
					solid_grid[key] = PackedInt32Array()
				solid_grid[key].append(k)

func _furniture() -> void:
	_index()
	for r in alleys:
		var x := _axis(r)
		if x.is_empty() or x[3] < 40:
			continue
		var c := tint(x[0])
		fill(r, Color(.030, .034, .054, .9))
		var a: Vector2 = x[0] - x[1] * x[2] / 2
		var k := 6.0
		while k < x[2] - 12:
			seg(a + x[1] * k, a + x[1] * (k + 12), Color(c, .13), 5)
			k += 22
		k = rng.randf_range(20, 60)
		while k < x[2] - 24:
			var s := 1.0 if rng.randf() < .5 else -1.0
			var q: Vector2 = a + x[1] * k + x[1].orthogonal() * s * (x[3] / 2 - 13)
			match rng.randi() % 3:
				0:
					rect(Rect2(-9, -9, 18, 18), Color(.07, .08, .12), 0, q)
					line(Build.rect(q.x - 9, q.y - 9, 18, 18), Color(c, .35), 1.5, true)
				1: oval(q, Vector2(17, 9), Color(c, .10))
				_: seg(q - x[1] * 14, q + x[1] * 14, Color(c, .22), 2)
			k += rng.randf_range(46, 90)
		for e in ([18.0, x[2] - 18] if x[2] < 400 else [x[2] * .2, x[2] * .5, x[2] * .8]):
			halo(a + x[1] * e, 62, Color(D.GOLD.lerp(c, .4), .20))
	# lamps, inside the city and past it
	for i in P.all.size():
		var p: PackedVector2Array = P.all[i][0]
		if P.all[i][1] < 60:
			continue
		var side := 1.0
		var carry := 90.0
		for j in p.size() - 1:
			var L := p[j].distance_to(p[j + 1])
			var d := (p[j + 1] - p[j]).normalized()
			while carry < L:
				var q = p[j] + d * carry + d.orthogonal() * side * (P.all[i][1] / 2 + 13)
				side = -side
				carry += 235 if i < ids.size() else 310
				if i < ids.size() and _solid_near(q, 6):
					continue
				var c := tint(q).lerp(Color("ffdca8"), .55)
				halo(q, 200, Color(c, .17))
				if i < ids.size():
					dot(q + Vector2(2, 3), 7, Color(0, 0, 0, .5), 10)
					dot(q, 6, Color(.10, .12, .17), 10)
					dot(q, 3, Color(1, .93, .8), 8)
			carry -= L
	# bits and pieces against the walls
	for b in buildings:
		if b.far or b.deck or b.name == "" and b.z <= 90 and b.w < 100 and b.h < 60:
			continue
		var fp: PackedVector2Array = b.fp
		for k in fp.size():
			var a := fp[k]
			var e := fp[(k + 1) % fp.size()]
			var l := a.distance_to(e)
			if l < 70:
				continue
			var d := (e - a) / l
			var n := d.orthogonal()
			for j in int(l / 120.0) + 1:
				var q := a + d * rng.randf_range(20, l - 20) + n * 16
				if _solid_near(q, 9):
					q -= n * 32
					if _solid_near(q, 9):
						continue
				if not doors.values().any(func(o): return o[0].distance_to(q) < 50):
					_clutter(q, d.angle(), b.c)

func _clutter(q: Vector2, a: float, c: Color) -> void:
	var box_ := func(r: Rect2, f: Color, e: float) -> void:
		var p := Transform2D(a, q) * Build.rect(r.position.x, r.position.y, r.size.x, r.size.y)
		tri(chunk(q), p, f)
		if e > 0: line(p, Color(c, e), 1.2, true)
	var to := func(x: float, y: float) -> Vector2: return q + Vector2(x, y).rotated(a)
	match rng.randi() % 8:
		0:
			box_.call(Rect2(-14, -8, 16, 16), Color(.07, .08, .11), .35)
			box_.call(Rect2(4, -5, 12, 12), Color(.06, .07, .10), .25)
		1:
			box_.call(Rect2(-16, -6, 32, 12), Color(.05, .06, .09), 0.0)
			for i in 6:
				seg(to.call(-13 + i * 5, -4), to.call(-13 + i * 5, 4), Color(1, .75, .45, .35), 1.6)
		2:
			dot(q, 8, Color(.06, .07, .10), 12)
			ring(q, 8, Color(c, .45), 1.4, 12)
		3:
			halo(q, 46, Color(c, .22))
			box_.call(Rect2(-18, -4, 36, 8), Color(c, .5), 0.0)
		4:
			for w in [[4.0, Color(.10, .12, .17)], [1.2, Color(c, .18)]]:
				line(PackedVector2Array([to.call(-40, -7), to.call(-18, 3), to.call(8, -2), to.call(38, -7)]), w[1], w[0])
		5: box_.call(Rect2(-22, -5, 44, 9), Color(.08, .09, .13), .12)
		6:
			box_.call(Rect2(-8, -7, 16, 12), Color(.05, .07, .10), 0.0)
			box_.call(Rect2(-6, -5, 12, 7), Color(c, .45), 0.0)
			halo(q, 34, Color(c, .16))

## Bad sectors: black holes in the paving. [centre, radius, from which chapter, sector]
func _holes() -> void:
	for s in D.sectors():
		if s in ["5", "6"]:
			continue
		var spots := []
		for k in ids:
			var p: PackedVector2Array = roads[k][0]
			var L := Crowd._len(p)
			for i in int(L / 300):
				var a := Crowd.at(p, rng.randf_range(100, L - 100))
				var q: Vector2 = a[0] + a[1].orthogonal() * rng.randf_range(-.25, .25) * roads[k][1]
				if D.sector(q) == s and roads[k][1] > 70 and inside(q) and not doors.values().any(func(o): return o[0].distance_to(q) < 150) and not D.RAIL.any(func(o): return Vector2(o[0], o[1]).distance_to(q) < 230):
					spots.append([q, roads[k][1]])
		for i in 14 if s == "9" else 8:
			for tries in 60:
				var q: Array = spots[rng.randi() % spots.size()]
				if bad.any(func(b): return b[0].distance_to(q[0]) < 420):
					continue
				bad.append([q[0], clampf(q[1] * rng.randf_range(.34, .52), 32, 76), 0 if i < 5 else rng.randi_range(5, 10), s])
				break

# ------------------------------------------------------------------ out

func _save() -> void:
	var st := Stack.new()
	for b in buildings:
		st.shapes.append([b.hull, b.high, null])
	st.find_rows()
	# decks that cross have no line between them: the higher one is always on top. That is the one down the middle
	# (the last), also for its ramps, which are only low where nothing crosses
	var rows := []
	for r in st.rows:
		var a: Dictionary = buildings[r[0]]
		var b: Dictionary = buildings[r[1]]
		if a.deck and b.deck and a.deck != b.deck:
			var up: int = D.motorways().size()
			if not Geometry2D.intersect_polygons(a.hull, b.hull).is_empty() or a.at.distance_to(b.at) < 900:
				r = [r[0], r[1], Vector2.ZERO, -1.0] if b.deck == up or a.deck != up and b.z > a.z else [r[1], r[0], Vector2.ZERO, -1.0]
		rows.append(r)
	var ra := PackedInt32Array()
	var rn := PackedVector3Array()
	for r in rows:
		ra.append_array([r[0], r[1]])
		rn.append(Vector3(r[2].x, r[2].y, r[3]))
	for q in D.PIERS.slice(0, 3):
		solids.append(Build.rect(q[0] + 165, q[1], 85, 510))
	_index()
	# a board with arrows wherever a street meets the motorway
	var gates := []
	for k in ids:
		if k.begins_with("ring"):
			continue
		for e in [roads[k][0][0], roads[k][0][-1]]:
			var on := Vector2.ZERO
			if e.x == 190: on = Vector2.LEFT
			elif e.y == 190: on = Vector2.UP
			elif e.y == 13010: on = Vector2.DOWN
			if on != Vector2.ZERO:
				gates.append([e + on * 86, on, roads[k][1] / 2])
			if k in D.TEES and e.x == 5400:
				gates.append([Vector2(5496, e.y), Vector2.RIGHT, roads[k][1] / 2])
	# the sea is solid: everything that isn't land, cut into cells
	for x in range(0, 27):
		for y in range(0, 23):
			var cell := Build.rect(x * 600, y * 600, 600, 600)
			var left := [cell]
			for l in land:
				left = minus_all(left, l)
			solids.append_array(left)
	for q in [Rect2(-400, -400, 17000, 500), Rect2(-400, 13100, 17000, 500), Rect2(-400, -400, 500, 14000), Rect2(16200, -400, 500, 14000)]:
		solids.append(Build.rect(q.position.x, q.position.y, q.size.x, q.size.y))
	_index()
	var out := {"rows": ra, "rown": rn, "solids": solids, "grid": solid_grid, "doors": doors, "bad": bad, "rail": rail, "stops": stops, "alleys": alleys.map(func(a): return mid(a)).filter(func(p): return City.BOUNDS.grow(-40).has_point(p) and not _solid_near(p, 17)),
		"roads": ids.map(func(k): return [k, roads[k][0], roads[k][1], D.sector(roads[k][0][roads[k][0].size() / 2])]), "land": land, "trees": trees,
		"names": names, "gates": gates, "motorways": D.motorways(), "sectors": D.sectors()}
	out.b = buildings.map(func(b): return {"at": b.at, "high": b.high, "z": b.z, "c": b.c, "name": b.name, "s": b.s, "w": b.w, "h": b.h, "deck": b.deck, "sign": b.sign, "fp": b.fp} if not b.deck else {"at": b.at, "high": b.high, "z": b.z, "c": b.c, "name": "", "s": "", "w": 0.0, "h": 0.0, "deck": b.deck, "fp": b.hull, "reach": _reach(b)})
	out.map = buildings.filter(func(b): return not b.far and not b.deck).map(func(b): return [b.fp, b.c, b.name != ""])
	out.zones = D.ZONES.filter(func(z): return z[0] in ["park", "lake", "pool", "blank"]).map(func(z): return [z[0], poly_of(z[1])])
	var keys := []
	var blobs := PackedByteArray()
	for k in chunks:
		var c: Dictionary = chunks[k]
		c.low = [c.low.v, c.low.uv, c.low.col]
		c.mesh = c.b.map(func(i): return [buildings[i].v, buildings[i].uv, buildings[i].col])
		var raw := var_to_bytes(c)
		var z := raw.compress(FileAccess.COMPRESSION_ZSTD)
		keys.append([k, blobs.size(), z.size(), raw.size()])
		blobs.append_array(z)
	out.chunks = keys
	var head := var_to_bytes(out)
	var hz := head.compress(FileAccess.COMPRESSION_ZSTD)
	var f := FileAccess.open("res://data/city.dat", FileAccess.WRITE)
	f.store_32(hz.size())
	f.store_32(head.size())
	f.store_buffer(hz)
	f.store_buffer(blobs)
	f.close()
	print("%d buildings, %d rows, %d solids, %d chunks, %.1f MB, head %.1f MB raw" % [buildings.size(), rows.size(), solids.size(), chunks.size(), (hz.size() + blobs.size()) / 1e6, head.size() / 1e6])
