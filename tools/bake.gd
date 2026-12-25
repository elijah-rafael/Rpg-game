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
var late := 0
var hazards: Array = []          # yellow and black boards: [centre, which way they face, half their width]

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
	for z in D.ZONES:
		if z[0] == "plaza":
			P.open.append(Geometry2D.offset_polygon(poly_of(z[1]), 6)[0])
	for q in band(_front(D.SEAFRONT3, 95), 92):
		P.open.append(q)
	_rail()
	_ground()
	_water_edges()
	_streets()
	_zones()
	_sector3_sea()
	_sector9_sea()
	_loiter()
	print("streets ", Time.get_ticks_msec() - t0)
	_strip()
	_blocks()
	print("blocks ", Time.get_ticks_msec() - t0, "  buildings ", buildings.size())
	_island()
	_motorways()
	_ends()
	_put_props()
	_plug()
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
	if dry:
		return nowhere
	var k := Vector2i((p / CH).floor())
	if not chunks.has(k):
		chunks[k] = _empty()
	return chunks[k]

func _empty() -> Dictionary:
	return {"v": PackedVector2Array(), "c": PackedColorArray(), "hv": PackedVector2Array(), "hu": PackedVector2Array(), "hc": PackedColorArray(),
		"text": [], "g": PackedVector2Array(), "gc": PackedColorArray(), "b": [], "low": Build.new(), "lanes": [], "live": []}

# ------------------------------------------------------------------ things that stand about

const GAP := 56.0                  # nobody has to look twice at a way this wide: the hero is 34
var props: Array = []              # [what you bump into, how it is drawn, the dice before it, where it may be pushed]
var dry := false                   # nothing is really drawn: only the dice are rolled
var nowhere := _empty()

## Something that stands in the open. It is drawn once every wall is up, and only where it leaves an easy way round it on
## every side. `back`: slide it this way until it stands against a wall. `draw` gets how far it was moved.
func _prop(hit: PackedVector2Array, draw: Callable, back := Vector2.ZERO) -> void:
	var dice := rng.state
	if not dry:
		dry = true
		draw.call(Vector2.ZERO)
		dry = false
		props.append([hit, draw, dice, back])

func _put_props() -> void:
	_index()
	var dice := rng.state
	var out := {}
	var kept := 0
	for q in props:
		var o := Vector2.ZERO
		if q[3] != Vector2.ZERO:
			for i in 44:
				var to: Vector2 = q[3] * i * 3
				if _gap(Transform2D(0, to) * q[0]) < 4:
					o = to
					break
		var hit: PackedVector2Array = Transform2D(0, o) * q[0]
		var g := _gap(hit)
		if g > 5 and g < GAP:
			var s := D.sector(hit[0])
			out[s] = out.get(s, 0) + 1
			continue
		kept += 1
		rng.state = q[2]
		q[1].call(o)
		_solid(hit)
	rng.state = dice
	# nobody sits inside a wall
	loaf = loaf.filter(func(l): return not _solid_near(l[0], 9))
	print("  %d things stand about, left out because they were in the way: %s" % [kept, out])

## The last cracks: whatever is still too narrow to walk into without thinking gets filled up to the walls, so it no
## longer looks like a way.
func _plug() -> void:
	const H := 14.0
	const W := int(16240 / H)
	const N := int(13200 / H)
	const FAR := 38.0
	var easy := PackedByteArray()
	easy.resize(W * N)
	for y in range(8, N - 5):
		for x in range(8, W):
			easy[y * W + x] = int(not _solid_near(Vector2(x, y) * H, GAP / 2 - 1))
	# only what hangs together with the rest of the city counts
	var main_ := PackedByteArray()
	main_.resize(W * N)
	var q := PackedInt32Array([int(round(5290 / H)) * W + int(round(1338 / H))])
	main_[q[0]] = 1
	var i := 0
	while i < q.size():
		for d in [1, -1, W, -W]:
			var n: int = q[i] + d
			if easy[n] and not main_[n]:
				main_[n] = 1
				q.append(n)
		i += 1
	var near := PackedByteArray()
	near.resize(W * N)
	var disc := []
	for y in range(-3, 4):
		for x in range(-3, 4):
			if Vector2(x, y).length() * H < FAR:
				disc.append(y * W + x)
	for k in q:
		for d in disc:
			near[k + d] = 1
	var left := {}
	for y in range(8, N - 7):
		for x in range(8, W):
			var k := y * W + x
			var p := Vector2(x, y) * H
			if not near[k] and p.distance_to(D.ISLE) > 1300 and p.y < 13095 and not _solid_near(p, 7):
				left[k] = true
	var many := 0
	while not left.is_empty():
		var c := [left.keys()[0]]
		left.erase(c[0])
		var j := 0
		while j < c.size():
			for d in [1, -1, W, -W]:
				if left.erase(c[j] + d):
					c.append(c[j] + d)
			j += 1
		if c.size() < 3:
			continue
		var at := Vector2(c[0] % W, c[0] / W) * H
		if c.size() > 420:
			print("  ! narrow way to %d cells at %s" % [c.size(), at])
			continue
		var bars := {}
		for k in c:
			bars[k] = true
		many += 1
		var first := plugs.size()
		# row by row, then cut to fit between the walls
		for k in c:
			if bars.has(k - 1):
				continue
			var e: int = k
			while bars.has(e + 1):
				e += 1
			var o := Vector2(k % W, k / W) * H
			var parts := [Build.rect(o.x - 13, o.y - 7, (e - k) * H + 26, H)]
			var seen := {}
			for x in range(int(o.x / 200), int((o.x + (e - k) * H) / 200) + 1):
				for s in solid_grid.get(Vector2i(x, int(o.y / 200)), []):
					if not seen.has(s):
						seen[s] = true
						parts = minus_all(parts, solids[s])
			for p in parts:
				if area(p) < 60:
					continue
				if doors.values().any(func(z): return z[0].distance_to(mid(p)) < 70):
					print("  ! a door in a crack at ", mid(p))
					continue
				var grown := Geometry2D.offset_polygon(p, .6)
				if grown.size() != 1:
					continue
				p = grown[0]
				var z := first
				while z < plugs.size():
					var both := Geometry2D.merge_polygons(plugs[z], p)
					if both.size() == 1:
						p = both[0]
						plugs.remove_at(z)
						z = first
					else:
						z += 1
				plugs.append(p)
	for p in plugs:
		_solid(p)
		var t := tint(p[0])
		chunk(mid(p)).low.prism(p, 0, 20, Color(t.r * .42, t.g * .42, t.b * .42), 4000.0, 2.0)
	print("  filled up %d cracks" % many)

var plugs: Array = []

## Adds something solid after the index was made.
func _solid(p: PackedVector2Array) -> void:
	solids.append(p)
	var b := box(p).grow(60)
	for x in range(int(floor(b.position.x / 200)), int(floor(b.end.x / 200)) + 1):
		for y in range(int(floor(b.position.y / 200)), int(floor(b.end.y / 200)) + 1):
			var key := Vector2i(x, y)
			if not solid_grid.has(key):
				solid_grid[key] = PackedInt32Array()
			solid_grid[key].append(solids.size() - 1)

## How much room there is between this and the nearest thing you can't walk through, up to GAP.
func _gap(p: PackedVector2Array) -> float:
	var best := GAP
	var b := box(p).grow(GAP)
	var seen := {}
	for x in range(int(floor(b.position.x / 200)), int(floor(b.end.x / 200)) + 1):
		for y in range(int(floor(b.position.y / 200)), int(floor(b.end.y / 200)) + 1):
			for k in solid_grid.get(Vector2i(x, y), []):
				if seen.has(k):
					continue
				seen[k] = true
				var s: PackedVector2Array = solids[k]
				if not box(s).intersects(b):
					continue
				if not Geometry2D.intersect_polygons(s, p).is_empty():
					return 0.0
				for i in p.size():
					for j in s.size():
						var e := Geometry2D.get_closest_points_between_segments(p[i], p[(i + 1) % p.size()], s[j], s[(j + 1) % s.size()])
						best = minf(best, e[0].distance_to(e[1]))
	var c := mid(p)
	for v in p:
		var d := (v - c).normalized()
		for k in [2.0, 14.0, 26.0, 38.0, 50.0]:
			if k < best and not inside(v + d * k):
				best = k
	return best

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
	var n := (b - a).orthogonal() / l * w / 2
	_quad(a - n, b - n, b + n, a + n, c)

## Four corners. What reaches over into the next chunk is cut there: each chunk is painted by itself, so whatever one
## leaves lying on its neighbour ends up under the neighbour's ground.
func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, col: Color) -> void:
	var k := (a / CH).floor()
	if (b / CH).floor() == k and (c / CH).floor() == k and (d / CH).floor() == k:
		var ch := chunk(a)
		for q in [a, b, c, a, c, d]:
			ch.v.append(q)
			ch.c.append(col)
		return
	var p := PackedVector2Array([a, b, c, d])
	if Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	fill(p, col)

## A line with proper corners: where it bends, both halves end on the same slant, with no notch and no overlap.
func line(p: PackedVector2Array, c: Color, w: float, closed := false) -> void:
	var l := PackedVector2Array()
	for v in p:
		if l.is_empty() or l[-1].distance_to(v) > .01:
			l.append(v)
	if closed and l.size() > 1 and l[0].distance_to(l[-1]) < .01:
		l.remove_at(l.size() - 1)
	var n := l.size()
	if n < 2:
		return
	if n == 2:
		closed = false
	var cuts := []                # at every point: the slant, as seen from the piece before and from the piece after
	for i in n:
		var u := (l[i] - l[(i + n - 1) % n]).normalized()
		var v := (l[(i + 1) % n] - l[i]).normalized()
		if not closed and i == 0: u = v
		if not closed and i == n - 1: v = u
		var m := (u + v).normalized().orthogonal()
		var k := m.dot(u.orthogonal())
		cuts.append([m * w / 2 / k, m * w / 2 / k] if k > .35 else [u.orthogonal() * w / 2, v.orthogonal() * w / 2])
	for i in n if closed else n - 1:
		var j := (i + 1) % n
		var o0: Vector2 = cuts[i][1]
		var o1: Vector2 = cuts[j][0]
		_quad(l[i] - o0, l[j] - o1, l[j] + o1, l[i] + o0, c)

func ring(at: Vector2, r: float, c: Color, w: float, n := 48) -> void:
	line(Art.poly(n, r, 0, at), c, w, true)

func dot(at: Vector2, r: float, c: Color, n := 14) -> void:
	fill(Art.poly(n, r, 0, at), c)

func oval(at: Vector2, r: Vector2, c: Color, rot := 0.0) -> void:
	fill(Transform2D(rot, r, 0, at) * Art.poly(18, 1), c)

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

## The whole outline of everything you can stand on, piers and the ground past the edge included: closed rings.
func _shores() -> Array:
	var rings := [Build.rect(-OUT, -OUT, 16000 + OUT, OUT + 101), Build.rect(-OUT, 13099, 16000 + OUT, OUT), Build.rect(-OUT, 99, OUT + 102, 13002)] + land
	var again := true
	while again:
		again = false
		for i in rings.size():
			for j in range(i + 1, rings.size()):
				var m := Geometry2D.merge_polygons(rings[i], rings[j]).filter(func(q): return not Geometry2D.is_polygon_clockwise(q))
				if m.size() == 1:
					rings[i] = m[0]
					rings.remove_at(j)
					again = true
					break
			if again:
				break
	return rings.map(func(r):
		var out := PackedVector2Array()
		for v in r:
			if out.is_empty() or out[-1].distance_to(v) > 3:
				out.append(v)
		return out)

## The colour of the shore at a point: that of the land behind it, running over into the next one where two meet.
func _shore_tint(p: Vector2, n: Vector2) -> Color:
	for l in land:
		if l.size() == 4 and Geometry2D.is_point_in_polygon(p - n * 4, l):
			# a pier has the colour of the place it belongs to
			for v in l:
				for o in [land[0], land[-1]]:
					if Geometry2D.is_point_in_polygon(v, o):
						return tint(v)
	var c := Color(0, 0, 0, 0)
	for k in [-240, -160, -80, 0, 80, 160, 240]:
		c += tint(p - n * 160 + n.orthogonal() * k) / 7.0
	return Color(c, 1)

func _water_edges() -> void:
	for r in _shores():
		var N: int = r.size()
		var out_ := []               # which way the water is, from each side
		for i in N:
			var n: Vector2 = (r[(i + 1) % N] - r[i]).normalized().orthogonal()
			out_.append(-n if Geometry2D.is_point_in_polygon((r[i] + r[(i + 1) % N]) / 2 + n * 2, r) else n)
		for i in N:
			var a: Vector2 = r[i]
			var b: Vector2 = r[(i + 1) % N]
			var n: Vector2 = out_[i]
			if minf(a.x, b.x) < -OUT + 1 or absf(a.y - b.y) < 1 and (a.y < -OUT + 1 or a.y > 13098 + OUT):
				continue
			var L := a.distance_to(b)
			var d := (b - a) / L
			var steps := int(L / 150) + 1
			var c0 := _shore_tint(a + d * minf(20, L / 3), n)
			for s in steps:
				var u := float(s) / steps
				var v := float(s + 1) / steps
				var c1 := _shore_tint(a + d * minf(L * v, L - minf(20, L / 3)), n)
				# the quay wall, then light on the water that fades out
				for k in [[0.0, 14.0, 0], [14.0, 120.0, 1]]:
					var a0 := _reach(r, out_, i, k[0])
					var a1 := _reach(r, out_, i, k[1])
					var p := [a0[0].lerp(a0[1], u), a0[0].lerp(a0[1], v), a1[0].lerp(a1[1], v), a1[0].lerp(a1[1], u)]
					var c := [_wet(c0, k[2], 0), _wet(c1, k[2], 0), _wet(c1, k[2], 1), _wet(c0, k[2], 1)]
					_shade([p[0], p[1], p[2]], [c[0], c[1], c[2]])
					_shade([p[0], p[2], p[3]], [c[0], c[2], c[3]])
				# the edge itself; the shore of /tmp has only its rocks
				if D.sector(a.lerp(b, (u + v) / 2)) == "9":
					seg(a.lerp(b, u), a.lerp(b, v), Color(c0, .22), 2)
				else:
					seg(a.lerp(b, u), a.lerp(b, v), Color(c0.lerp(Color.WHITE, .2), .75), 3)
					var e := _reach(r, out_, i, -12.0)
					seg(e[0].lerp(e[1], u), e[0].lerp(e[1], v), Color(c0, .18), 8)
				c0 = c1
			var x := 40.0
			while x < L - 20 and D.sector((a + b) / 2) != "9":
				dot(a + d * x - n * 14, 5, Color(.12, .14, .2))
				dot(a + d * x - n * 14, 2.5, Color(1, .9, .7, .8))
				x += 170
			var m: Vector2 = out_[(i + 1) % N]
			if m.dot(d) < .0001:
				continue
			# round the outside of a corner the light goes in an arc
			var bend := n.angle_to(m)
			var many := maxi(1, int(absf(bend) / .16))
			for j in many:
				var n0 := n.rotated(bend * j / many)
				var n1 := n.rotated(bend * (j + 1) / many)
				_shade([b, b + n0 * 14, b + n1 * 14], [_wet(c0, 0, 0), _wet(c0, 0, 1), _wet(c0, 0, 1)])
				_shade([b + n0 * 14, b + n0 * 120, b + n1 * 120], [_wet(c0, 1, 0), _wet(c0, 1, 1), _wet(c0, 1, 1)])
				_shade([b + n0 * 14, b + n1 * 120, b + n1 * 14], [_wet(c0, 1, 0), _wet(c0, 1, 1), _wet(c0, 1, 0)])

func _wet(c: Color, light: int, far: int) -> Color:
	if light == 0:
		return [Color(.075, .095, .14, 1), Color(.03, .04, .065, 1)][far]
	return [Color(c.r * .36, c.g * .36, c.b * .36, .62), Color(c.r * .7, c.g * .7, c.b * .7, 0)][far]

## Both ends of side `i`, moved `k` out over the water. In an inner corner it meets the next side halfway.
func _reach(r: PackedVector2Array, out_: Array, i: int, k: float) -> Array:
	var N := r.size()
	var got := []
	for e in 2:
		var at: Vector2 = r[(i + e) % N]
		var n: Vector2 = out_[i]
		var m: Vector2 = out_[(i + (1 if e else N - 1)) % N]
		var to: Vector2 = r[(i + 1 - e) % N] - at
		var h := (n + m).normalized()
		if n.dot(m) > .9999 or k > 0 and m.dot(to) <= 0:
			got.append(at + n * k)
		else:
			# not further than half of the shorter side
			var other: Vector2 = r[(i + (2 if e else N - 1)) % N] - at
			var side := absf(k) * tan(absf(n.angle_to(m)) / 2)
			got.append(at + h * k / maxf(h.dot(n), .3) * minf(1, minf(to.length(), other.length()) * .5 / side))
	return got

## A triangle that runs from one colour into another, cut along the chunks.
func _shade(p: Array, c: Array) -> void:
	var t := PackedVector2Array(p)
	var full: float = (t[1] - t[0]).cross(t[2] - t[0])
	if absf(full) < .01:
		return
	var b := box(t)
	for x in range(int(floor(b.position.x / CH.x)), int(floor(b.end.x / CH.x)) + 1):
		for y in range(int(floor(b.position.y / CH.y)), int(floor(b.end.y / CH.y)) + 1):
			for q in Geometry2D.intersect_polygons(t, Build.rect(x * CH.x, y * CH.y, CH.x, CH.y)):
				var ch := chunk((Vector2(x, y) + Vector2(.5, .5)) * CH)
				for i in Geometry2D.triangulate_polygon(q):
					var u: float = (q[i] - p[0]).cross(p[2] - p[0]) / full
					var v: float = (p[1] - p[0]).cross(q[i] - p[0]) / full
					ch.v.append(q[i])
					ch.c.append(c[0] * (1 - u - v) + c[1] * u + c[2] * v)

func _streets() -> void:
	var asphalt := Color(.044, .056, .088)
	for q in P.surfaces(P.KERB):
		fill(q, Color(.072, .092, .138))
	for q in P.surfaces(0):
		fill(q, asphalt)
	for o in [[-2.0, .22, 2.0], [11.0, .07, 1.0]]:
		for l in P.outline(o[0]):
			# one stretch for each colour
			var from := 0
			for i in range(1, l[0].size()):
				if i == l[0].size() - 1 or tint(l[0][i]) != tint(l[0][from]):
					line(l[0].slice(from, i + 1), Color(tint(l[0][from]), o[1]), o[2])
					from = i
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
			if P.open_end(p, e[0]) or P.open.any(func(q): return Geometry2D.is_point_in_polygon(e[0] + (e[0] - e[1]).normalized() * 3, q)):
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
	# light runs in the streets of the city only, and stops at the kerb where a street ends at the motorway
	if outer:
		return
	var kerb := Build.rect(170, 170, (5430 if ids[ri] in D.TEES else 20000) - 170, 13030 - 170)
	for o in offs:
		for l0 in P.along(ri, Traffic.offset(p, o)):
			var l := _within(l0, kerb)
			if l.size() < 2:
				continue
			var c := D.CYAN if wide else tint(l[l.size() / 2])
			line(l, Color(.012, .018, .032), 5)
			line(l, Color(c, .16), 1.5)
			for e in [l[0], l[-1]]:
				dot(e, 3.5, Color(.012, .018, .032), 8)
				dot(e, 2, Color(c, .30), 8)
			var L := Crowd._len(l)
			if L > 150:
				# pulses only need the middle of the line to know where they belong
				chunk(Crowd.at(l, L / 2)[0]).lanes.append([l, L, c, 1.0 if o > 0 else -1.0, rng.randf_range(150, 260), rng.randf() * 900, 620.0 if wide else 900.0])

## The part of a line inside a box, still running the same way.
func _within(l: PackedVector2Array, b: PackedVector2Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for q in Geometry2D.intersect_polyline_with_polygon(l, b):
		if Crowd._len(q) > Crowd._len(out):
			out = q
	if out.size() > 1 and l[0].distance_to(out[0]) > l[0].distance_to(out[-1]):
		out.reverse()
	return out

var names: Array = []            # the same again, for src/labels.gd

## The nearest spot along this stretch where a name `half` long each way lies clear of junctions, squares and the motorway.
func _clear(a: Vector2, d: Vector2, x: float, L: float, half: float) -> Vector2:
	for o in [0, 60, -60, 120, -120, 180, -180, 240, -240]:
		if x + o < half or x + o > L - half:
			continue
		var ok := true
		for k in [-1.0, -.5, 0.0, .5, 1.0]:
			var q: Vector2 = a + d * (x + o + k * half)
			if q.x < 170 or q.y < 170 or q.y > 13030 or absf(q.x - 5530) < 34 and absf(d.x) > .9 and a.y > 4900 and a.y < 8400:
				ok = false
			if P.open.any(func(z): return Geometry2D.is_point_in_polygon(q, z)):
				ok = false
			for r in P.parts:
				if not (r[0] is PackedVector2Array and _holds(r[0], a, d)) and (q.distance_to(r[0]) if r[0] is Vector2 else P._dist(q, r[0])) < r[1] + 14:
					ok = false
		if ok:
			return a + d * (x + o)
	return Vector2.INF

## Does this street hold the stretch that starts at `a` and runs along `d`?
func _holds(p: PackedVector2Array, a: Vector2, d: Vector2) -> bool:
	for i in p.size() - 1:
		if p[i].distance_to(a) < 1 and (p[i + 1] - p[i]).normalized().dot(d) > .999:
			return true
	return false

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
			var q := _clear(p[i], d, x, L, rd[2].length() * clampf(rd[1] * .26, 20, 30) * .3 + 12)
			if q == Vector2.INF:
				x += 900 if rd[1] > 125 else 640
				continue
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
				for i in n * 2:
					# two rows, with room to stroll between them
					var q := Vector2(lerpf(b.position.x + 106, b.end.x - 106, (i % n) / float(n - 1)), b.position.y + (26 if i < n else 164))
					_prop(Build.rect(q.x - 44, q.y - 26, 88, 44), func(o): _stall(q + o, pal[(i + i / n) % 4]))
			"stacks":
				fill(p, Color(.050, .056, .076))
				line(p, Color(D.GOLD, .3), 3, true)
				_containers(b)
			"site": _site(b, z[2])
			"ward": _ward(b)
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
				# where the wrecking machine is still at it: fenced off on every side
				var f := Rect2(b.position + Vector2(8, 8), Vector2(104, 104))
				for i in 9:
					_scrap(_in(f, 24), rng.randf_range(4, 9))
				solids.append(Build.rect(f.position.x, f.position.y, f.size.x, f.size.y))
				for s in [Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2.RIGHT]:
					_hazard(f.get_center() + s * 52, s, 46)

## A yellow and black board across something nobody should walk into.
func _hazard(at: Vector2, on: Vector2, w: float) -> void:
	hazards.append([at, on, w])
	var al := on.orthogonal() * w
	var p := PackedVector2Array([at - al - on * 5, at + al - on * 5, at + al + on * 5, at - al + on * 5])
	if Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	solids.append(p)

## A building site: a pit with the steel already in it, boards round it, what they build with, and a promise.
func _site(b: Rect2, promise: String) -> void:
	var c := D.GOLD
	var p := Build.rect(b.position.x, b.position.y, b.size.x, b.size.y)
	fill(p, Color(.052, .048, .052))
	for i in int(b.get_area() / 5000):
		oval(_in(b, 24), Vector2(rng.randf_range(14, 40), rng.randf_range(6, 16)), Color(.09, .075, .06, .5), rng.randf_range(-.3, .3))
	var mx := maxf(b.size.x * .24, GAP + 22)
	var my := maxf(b.size.y * .22, GAP + 22)
	var pit := b.grow_individual(-mx, -my, -mx, -my)
	var h := Build.rect(pit.position.x, pit.position.y, pit.size.x, pit.size.y)
	fill(h, Color(.012, .012, .018))
	line(h, Color(c, .35), 2.5, true)
	for x in range(int(pit.position.x) + 18, int(pit.end.x) - 6, 26):
		seg(Vector2(x, pit.position.y + 8), Vector2(x, pit.end.y - 8), Color(c, .16), 1.6)
	for y in range(int(pit.position.y) + 18, int(pit.end.y) - 6, 26):
		seg(Vector2(pit.position.x + 8, y), Vector2(pit.end.x - 8, y), Color(c, .16), 1.6)
	for x in [.2, .5, .8]:
		for y in [.25, .75]:
			var q := pit.position + pit.size * Vector2(x, y)
			chunk(q).low.prism(Build.rect(q.x - 9, q.y - 9, 18, 18), 0, 26, Color(c, .8), 4000.0, 2.0)
	halo(pit.get_center(), pit.size.x * .6, Color(D.ORANGE, .10))
	solids.append(h)
	for s in [-1, 1]:
		for k in maxi(1, int(pit.size.x / 120)):
			var n := maxi(1, int(pit.size.x / 120))
			_hazard(Vector2(pit.position.x + (k + .5) * pit.size.x / n, pit.get_center().y + s * (pit.size.y / 2 + 12)), Vector2(0, s), pit.size.x / n * .42)
		for k in maxi(1, int(pit.size.y / 120)):
			var n := maxi(1, int(pit.size.y / 120))
			_hazard(Vector2(pit.get_center().x + s * (pit.size.x / 2 + 12), pit.position.y + (k + .5) * pit.size.y / n), Vector2(s, 0), pit.size.y / n * .42)
	text(Vector2(b.get_center().x, b.position.y + b.size.y * .12), promise, 22 if b.size.x > 400 else 17, Color(c, .55))
	# beams and pipes, along the edge
	for i in 3:
		var q := Vector2(b.position.x + 34 + i * 7, b.end.y - 60 - i * 9)
		seg(q, q + Vector2(70, 0), Color(D.ORANGE, .55), 5)
	for i in 4:
		ring(Vector2(b.end.x - 30 - i * 21, b.end.y - 26), 10, Color(D.TEAL, .6), 2.5, 16)

## The quarantine: a few houses in /tmp with a wall round them, and one way in.
func _ward(b: Rect2) -> void:
	fill(Build.rect(b.position.x, b.position.y, b.size.x, b.size.y), Color(.040, .036, .050))
	var r := b.grow(-62)
	fill(Build.rect(r.position.x, r.position.y, r.size.x, r.size.y), Color(.062, .052, .062))
	var gx := b.get_center().x
	var bars := [[r.position, Vector2(r.end.x, r.position.y)], [Vector2(r.end.x, r.position.y), r.end], [r.end, Vector2(gx + 64, r.end.y)], [Vector2(gx - 64, r.end.y), Vector2(r.position.x, r.end.y)], [Vector2(r.position.x, r.end.y), r.position]]
	for q in bars:
		var a: Vector2 = q[0]
		var e: Vector2 = q[1]
		var al := (e - a).normalized()
		var o := al.orthogonal() * 8
		var n := maxi(1, int(a.distance_to(e) / 150))
		for k in n:
			var u := a.lerp(e, k / float(n)) - al * (8 if k == 0 else 0)
			var v := a.lerp(e, (k + 1) / float(n)) + al * (8 if k == n - 1 else 0)
			var w := PackedVector2Array([u - o, v - o, v + o, u + o])
			if Geometry2D.is_polygon_clockwise(w):
				w.reverse()
			solids.append(w)
			chunk((u + v) / 2).low.prism(w, 0, 52, D.RED, 4000.0, 3.0)
			halo((u + v) / 2, 90, Color(D.RED, .07))
		# what people have written on it, on the inside
		for k in int(a.distance_to(e) / 200):
			var at := a.lerp(e, (k + .5) / int(a.distance_to(e) / 200)) + (b.get_center() - (a + e) / 2).normalized() * 26
			text(at, ["we are fine", "I remember", "still here", "23 of us", "who is ill?"][rng.randi() % 5], 15, Color(D.WARM, .38), 0.0)
	# lamps that look inwards
	for q in [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]:
		var to: Vector2 = q + (r.get_center() - q).normalized() * 190
		var o: Vector2 = (to - q).orthogonal().normalized() * 62
		fill(PackedVector2Array([q, to - o, to + o]), Color(1, .9, .75, .05))
		halo(q, 60, Color(1, .8, .6, .30))
		dot(q, 7, Color(1, .92, .8), 12)
	# houses, and the well they all drink from
	for h in [[30, 28, 170, 130, D.TEAL], [236, 28, 140, 104, D.ORANGE], [414, 28, 150, 150, D.VIOLET], [30, 214, 128, 150, D.ROSE], [430, 236, 134, 140, D.ACID], [30, 422, 170, 118, D.GOLD], [412, 432, 152, 108, D.TEAL]]:
		var fp := Build.rect(r.position.x + h[0], r.position.y + h[1], h[2], h[3])
		_building(fp, rng.randf_range(26, 44), h[4], {"far": false, "k": "shack"})
	var well := r.get_center() + Vector2(0, -20)
	ring(well, 24, Color(D.CYAN, .8), 3, 24)
	dot(well, 20, Color(.01, .03, .05), 24)
	halo(well, 90, Color(D.CYAN, .16))
	solids.append(Art.poly(10, 24, 0, well))
	text(Vector2(gx, r.end.y - 34), "QUARANTINE", 24, Color(D.RED, .7))
	for s in [-1, 1]:
		_hazard(Vector2(gx + s * 104, r.end.y + 13), Vector2.DOWN, 34)

func _in(b: Rect2, m: float) -> Vector2:
	return Vector2(rng.randf_range(b.position.x + m, b.end.x - m), rng.randf_range(b.position.y + m, b.end.y - m))

func _near_road(p: Vector2, m: float) -> bool:
	for k in ids:
		if P._dist(p, roads[k][0]) < roads[k][1] / 2 + m:
			return true
	return false

func _tree(at: Vector2, r: float, c: Color, back := Vector2.ZERO) -> void:
	_prop(Art.poly(8, 15, 0, at), func(o): _draw_tree(at + o, r, c), back)

func _draw_tree(at: Vector2, r: float, c: Color) -> void:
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
	if not dry:
		trees.append(at)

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
		if got.any(func(o): return o.distance_to(q) < 118) or _taken(q, 60) or P._dist(q, _front(D.SEAFRONT3, 95)) < 130:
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

# ------------------------------------------------------------------ the two seafronts, and people who stay put

var walks: Array = []            # [points, width, "prom" or "shore"]: where people walk that is no street
var loaf: Array = []             # [where, which way they look]: people who sit or stand about
var fires: Array = []

## The line `o` inland of a stretch of coast.
static func _front(c: Array, o: float) -> PackedVector2Array:
	var l := D.P(c)
	var side := 1.0 if c[1] < 7000 else -1.0
	return DeckCars.offset(l, -o * (1.0 if c == D.SEAFRONT3 else side * -1.0))

## Is there room here: on land, off every street, and nothing else in the way?
func _room(q: Vector2, r: float) -> bool:
	return inside(q) and not _near_road(q, r * .5) and solids.all(func(s): return s.size() > 60 or Geometry2D.get_closest_point_to_segment(q, s[0], s[s.size() / 2]).distance_to(q) > r)

func _sits(q: Vector2, look: Vector2) -> void:
	if not dry:
		loaf.append([q, look])

func _bench(q: Vector2, d: Vector2, n: Vector2, c: Color) -> void:
	# n: the way you look when you sit on it
	fill(PackedVector2Array([q - d * 27 - n * 7, q + d * 27 - n * 7, q + d * 27 + n * 7, q - d * 27 + n * 7]), Color(.10, .085, .075))
	for k in [-4.0, 0.0, 4.0]:
		seg(q - d * 26 + n * k, q + d * 26 + n * k, Color(c, .34), 1.5)
	seg(q - d * 28 - n * 9, q + d * 28 - n * 9, Color(c, .75), 2.5)

func _globe(q: Vector2, c: Color) -> void:
	halo(q, 170, Color(c, .26))
	dot(q + Vector2(3, 4), 8, Color(0, 0, 0, .5), 10)
	dot(q, 8, Color(.13, .14, .2), 12)
	dot(q, 5, Color(1, .95, .84), 12)
	ring(q, 10, Color(c, .8), 1.5, 14)

func _table(q: Vector2, c: Color) -> void:
	dot(q + Vector2(4, 6), 27, Color(0, 0, 0, .35), 16)
	for i in 8:
		var a := TAU * i / 8
		fill(PackedVector2Array([q, q + Vector2.from_angle(a) * 27, q + Vector2.from_angle(a + TAU / 8) * 27]), Color(c.r, c.g, c.b, 1) * (.42 if i % 2 else .16) + Color(0, 0, 0, .55))
	ring(q, 27, Color(c, .85), 1.8, 8)
	dot(q, 3, Color.WHITE, 8)

func _flowers(q: Vector2, d: Vector2, n: Vector2) -> void:
	var p := PackedVector2Array([q - d * 40 - n * 11, q + d * 40 - n * 11, q + d * 40 + n * 11, q - d * 40 + n * 11])
	fill(p, Color(.03, .075, .055))
	line(p, Color(D.GREEN, .5), 1.6, true)
	for i in 15:
		dot(q + d * rng.randf_range(-36, 36) + n * rng.randf_range(-8, 8), rng.randf_range(2, 3.6), Color([D.ROSE, D.GOLD, D.MAG, D.ICE, D.GREEN][rng.randi() % 5], .85), 6)

func _fountain(q: Vector2, r: float) -> void:
	dot(q, r + 26, Color(.085, .09, .125), 40)
	for k in [r + 25, r + 12]:
		ring(q, k, Color(D.GOLD, .4), 2, 48)
	dot(q, r, Color(.03, .10, .15), 32)
	ring(q, r, Color(D.CYAN, .85), 3, 32)
	for k in [.75, .5]:
		ring(q, r * k, Color(D.CYAN, .3), 1.5, 32)
	for i in 12:
		var a := Vector2.from_angle(TAU * i / 12)
		seg(q + a * 8, q + a * r * .8, Color(D.ICE, .28), 1.6)
		dot(q + a * r * .8, 2.6, Color(D.ICE, .8), 6)
	dot(q, 8, D.ICE, 12)
	halo(q, r * 3, Color(D.CYAN, .22))
	for i in 7:
		var a := Vector2.from_angle(TAU * i / 7 + .4)
		_sits(q + a * (r + 17), -a)

func _yacht(q: Vector2, a: float, c: Color, s := 1.0) -> void:
	var hull := Transform2D(a, Vector2(s, s), 0, q) * PackedVector2Array([Vector2(-58, -17), Vector2(18, -19), Vector2(70, 0), Vector2(18, 19), Vector2(-58, 17)])
	halo(q, 130 * s, Color(c, .18))
	fill(hull, Color(.10, .115, .15))
	line(hull, Color(c, .95), 2.4, true)
	fill(Transform2D(a, Vector2(s, s), 0, q) * PackedVector2Array([Vector2(-34, -9), Vector2(12, -10), Vector2(24, 0), Vector2(12, 10), Vector2(-34, 9)]), Color(c.r * .3, c.g * .3, c.b * .3))
	seg(q + Vector2(-50, 0).rotated(a) * s, q + Vector2(-38, 0).rotated(a) * s, Color(1, .9, .7, .8), 5)

## THE SCROLLBAR: mosaic, globe lamps on strings, benches, cafes, flowers, fountains where it bends.
func _sector3_sea() -> void:
	var mid_ := _front(D.SEAFRONT3, 95)
	walks.append([mid_, 120.0, "prom"])
	for q in band(mid_, 86):
		fill(q, Color(.082, .083, .118))
	var L := Crowd._len(mid_)
	# waves in the paving
	var x := 10.0
	while x < L - 10:
		var a := Crowd.at(mid_, x)
		var d: Vector2 = a[1]
		var n := -d.orthogonal()            # inland
		var at: Vector2 = a[0]
		for k in 6:
			var u0 := -80 + k * 27.0
			var w0 := sin(k * 1.05) * 13
			var w1 := sin((k + 1) * 1.05) * 13
			seg(at + n * u0 + d * w0, at + n * (u0 + 27) + d * w1, Color(D.GOLD.lerp(D.ICE, .5 + .5 * sin(x * .004)), .10), 9)
		x += 30
	for o in [-84.0, 84.0]:
		line(_front(D.SEAFRONT3, 95 + o), Color(D.GOLD, .5), 2.4)
		line(_front(D.SEAFRONT3, 95 + o * .9), Color(D.GOLD, .16), 1.5)
	# fountains in the bends, and one looking out from every way down
	var spots := []
	for i in [3, 5, 6, 8, 10]:
		var q := mid_[i].lerp(_front(D.SEAFRONT3, 175)[i], .35)
		if not _near_road(q, 60):
			spots.append(q)
			_prop(Art.poly(12, 40, 0, q), func(o): _fountain(q + o, 40), _inland(q, (mid_[i + 1] - mid_[i - 1]).normalized()))
	var last := Vector2.INF
	x = 70.0
	var k := 0
	while x < L - 60:
		var a := Crowd.at(mid_, x)
		var d: Vector2 = a[1]
		var n := -d.orthogonal()
		var at: Vector2 = a[0]
		var free: bool = spots.all(func(s): return s.distance_to(at) > 150)
		# towards the sea: the balustrade with its lamps, and benches between them
		var g := at - n * 74
		_globe(g, D.GOLD.lerp(D.WARM, .5))
		if last != Vector2.INF:
			for j in 9:
				var u := (j + .5) / 9
				var q := last.lerp(g, u) - n * (8 - 32 * u * (1 - u))
				dot(q, 2.8, Color([D.GOLD, D.ROSE, D.CYAN, D.GREEN, D.ICE][j % 5], .95), 6)
				halo(q, 22, Color([D.GOLD, D.ROSE, D.CYAN, D.GREEN, D.ICE][j % 5], .30))
		last = g
		if free:
			var b := at + d * 85 - n * 50
			_bench(b, d, -n, D.WARM)
			for s in [-13.0, 13.0]:
				if rng.randf() < .55:
					_sits(b + d * s, -n)
			# a telescope now and then
			if k % 4 == 1:
				var q := at + d * 30 - n * 66
				dot(q, 7, Color(.12, .14, .19), 10)
				seg(q, q - n * 17, Color(D.ICE, .8), 5)
				_sits(q + n * 20, -n)
		# towards the houses
		var m := at + n * 58
		if free and not _near_road(m, 56) and inside(m):
			match k % 6:
				0, 3: _tree(m, 34, [D.GREEN, D.TEAL, D.ACID][k % 3], n)
				1:
					# a cafe: one row of tables along the wall
					var c: Color = [D.ROSE, D.CYAN, D.GOLD, D.MAG][(k / 6) % 4]
					_prop(PackedVector2Array([m - d * 89 - n * 27, m + d * 89 - n * 27, m + d * 89 + n * 27, m - d * 89 + n * 27]), func(o):
						for s in [-62.0, 0.0, 62.0]:
							var q: Vector2 = m + d * s + o
							_table(q, c)
							for j in 3:
								if rng.randf() < .72:
									var e := -n.rotated((j - 1) * 1.1)
									_sits(q + e * 32, -e), n)
				2, 5: _flowers(m, d, n)
				4:
					var c: Color = [D.ORANGE, D.ROSE, D.TEAL, D.GOLD][(k / 6) % 4]
					_prop(Build.rect(m.x - 44, m.y - 26, 88, 44), func(o):
						_stall(m + o, c)
						for j in rng.randi_range(2, 4):
							_sits(m + o + Vector2(-34 + j * 27, 44 + (j % 2) * 10), Vector2.UP), n)
		k += 1
		x += 170
	# what it is called
	for u in [.08, .24, .4, .55, .7, .86]:
		var a := Crowd.at(mid_, L * u)
		var ang: float = a[1].angle()
		if ang > PI / 2 + .01: ang -= PI
		if ang < -PI / 2 + .01: ang += PI
		text(a[0], "THE SCROLLBAR", 24, Color(D.GOLD, .5), ang)
		names.append([a[0], "THE SCROLLBAR", 24, D.GOLD, ang])
	for q in [[13880, 5950, .2, D.ICE, 1.1], [13900, 6110, -.1, D.ROSE, .9], [13590, 5860, 2.9, D.GOLD, 1.0], [13580, 6040, 3.2, D.CYAN, 1.2], [12690, 6010, .1, D.WARM, 1.0], [12390, 6060, 3.0, D.GREEN, .85], [16220, 2280, 1.4, D.ICE, 1.2], [16180, 1950, 1.7, D.GOLD, 1.0]]:
		_yacht(Vector2(q[0], q[1]), q[2], q[3], q[4])

## Rocks lie in the water or right at its edge, where nobody walks. One on land is as solid as it looks.
func _rock(q: Vector2, r: float, wet := false, back := Vector2.ZERO) -> void:
	var p := PackedVector2Array()
	var n := rng.randi_range(6, 8)
	for i in n:
		p.append(q + Vector2.from_angle(TAU * i / n + rng.randf_range(-.25, .25)) * r * rng.randf_range(.72, 1.08))
	if back == Vector2.ZERO:
		_draw_rock(q, r, p, wet)
	else:
		_prop(p, func(o): _draw_rock(q + o, r, Transform2D(0, o) * p, wet), back)

func _draw_rock(q: Vector2, r: float, p: PackedVector2Array, wet: bool) -> void:
	fill(Transform2D(0, Vector2(4, 6)) * p, Color(0, 0, 0, .45))
	fill(p, Color(.075, .07, .085) if not wet else Color(.045, .05, .065))
	var top := PackedVector2Array()
	for v in p:
		top.append(q + (v - q) * .55 + Vector2(-r, -r) * .10)
	fill(top, Color(.115, .105, .125) if not wet else Color(.07, .075, .095))
	line(p, Color(D.ROSE.lerp(Color(.6, .6, .7), .6), .5 if not wet else .28), 1.6, true)
	seg(p[0], top[1], Color(1, 1, 1, .08), 1.2)
	if wet:
		ring(q, r * 1.35, Color(.7, .85, 1, .10), 2, 14)

func _heap(q: Vector2, r: float, back: Vector2) -> void:
	_prop(Art.poly(8, r * .8, 0, q), func(o): _scrap(q + o, r), back)

## A heap of what used to be something.
func _scrap(q: Vector2, r: float) -> void:
	halo(q, r * 2, Color(D.VIOLET, .10))
	for i in int(r * .55):
		var o := q + Vector2.from_angle(rng.randf() * TAU) * sqrt(rng.randf()) * r
		var c: Color = [D.ORANGE, D.ROSE, D.TEAL, D.VIOLET, Color(.5, .55, .65)][rng.randi() % 5]
		var a := rng.randf() * TAU
		match rng.randi() % 5:
			0: # a dead screen, one of them not quite dead
				var p := Transform2D(a, o) * Build.rect(-13, -9, 26, 18)
				fill(p, Color(.05, .06, .09))
				fill(Transform2D(a, o) * Build.rect(-10, -6, 20, 12), Color(D.CYAN, .10 if rng.randf() < .8 else .55))
				line(p, Color(c, .6), 1.5, true)
			1: # a wheel with teeth
				dot(o, 10, Color(.08, .08, .10), 8)
				ring(o, 10, Color(c, .55), 3, 8)
				dot(o, 3.5, Color(.02, .02, .03), 8)
			2:
				line(PackedVector2Array([o, o + Vector2(16, 5).rotated(a), o + Vector2(22, -8).rotated(a), o + Vector2(38, 2).rotated(a)]), Color(c, .5), 2.4)
			3:
				var p := Transform2D(a, o) * Build.rect(-17, -4, 34, 8)
				fill(p, Color(.10, .095, .11))
				line(p, Color(c, .35), 1.2, true)
			4:
				var p := Transform2D(a, o) * Build.rect(-9, -9, 18, 18)
				fill(p, Color(c.r * .16, c.g * .16, c.b * .16))
				line(p, Color(c, .55), 1.5, true)

func _fire(q: Vector2, d: Vector2, n: Vector2) -> void:
	halo(q, 250, Color(D.ORANGE, .30))
	halo(q, 110, Color(D.GOLD, .30))
	dot(q + Vector2(3, 5), 16, Color(0, 0, 0, .5), 12)
	dot(q, 14, Color(.10, .07, .06), 12)
	ring(q, 14, Color(D.ORANGE, .9), 2.5, 12)
	if not dry:
		fires.append(q)
	for i in 9:
		var a := Vector2.from_angle(TAU * i / 9 + .2) * 26
		dot(q + a, 6.5, Color(.10, .09, .105), 6)
		ring(q + a, 6.5, Color(.5, .45, .5, .5), 1.2, 6)
	# they all sit with their backs to the sea
	var many := rng.randi_range(3, 4)
	for i in many:
		var a := lerpf(-1.35, 1.35, i / float(many - 1))
		var e := (d * sin(a) - n * cos(a)) * rng.randf_range(47, 53)
		var c: Color = [D.TEAL, D.VIOLET, D.ROSE, D.ORANGE][rng.randi() % 4]
		# whatever there is to sit on: a crate, a tyre, half a sofa
		match rng.randi() % 3:
			0:
				var p := Transform2D(e.angle(), q + e) * Build.rect(-11, -11, 22, 22)
				fill(p, Color(.10, .08, .07))
				line(p, Color(c, .5), 1.4, true)
			1:
				dot(q + e, 14, Color(.045, .045, .055), 14)
				ring(q + e, 12, Color(.3, .3, .36), 3, 14)
			2:
				var p := Transform2D(e.angle(), q + e * 1.08) * Build.rect(-10, -22, 22, 44)
				fill(p, Color(c.r * .2, c.g * .2, c.b * .2))
				line(p, Color(c, .55), 1.6, true)
		if rng.randf() < .85:
			_sits(q + e, -e.normalized())

## The shore of /tmp: rocks, rubble, whatever was washed up, and people round the fires.
func _sector9_sea() -> void:
	var mid_ := _front(D.SEAFRONT9, 85)
	walks.append([mid_, 70.0, "shore"])
	var L := Crowd._len(mid_)
	var x := 6.0
	# trodden earth, slabs that have come loose, puddles
	while x < L - 6:
		var a := Crowd.at(mid_, x)
		var n := (_inland(a[0], a[1]))
		var q: Vector2 = a[0] + n * rng.randf_range(-80, 78)
		if inside(q):
			var p := PackedVector2Array()
			var r := rng.randf_range(16, 44)
			for i in 6:
				p.append(q + Vector2.from_angle(TAU * i / 6 + rng.randf_range(-.3, .3)) * r * Vector2(1.2, .8))
			fill(p, [Color(.062, .052, .058), Color(.048, .046, .058), Color(.075, .066, .072)][rng.randi() % 3])
			if rng.randf() < .3:
				line(p, Color(1, 1, 1, .06), 1.2, true)
			if rng.randf() < .14:
				oval(q, Vector2(30, 14), Color(D.ROSE, .10), a[1].angle())
		x += 7
	# rocks where the land stops, and out in the water
	var edge := D.P(D.SEAFRONT9)
	var E := Crowd._len(edge)
	x = 8.0
	while x < E:
		var a := Crowd.at(edge, x)
		var n := _inland(a[0] + _inland(a[0], a[1]) * 20, a[1])
		if D.PIERS.any(func(q): return absf(a[0].x - q[0] - q[2] / 2) < q[2] / 2 + 26 and absf(a[0].y - q[1] - q[3]) < 200):
			x += 24
			continue
		_rock(a[0] - n * rng.randf_range(10, 24), rng.randf_range(10, 23), rng.randf() < .35)
		if rng.randf() < .38:
			_rock(a[0] - n * rng.randf_range(26, 120), rng.randf_range(6, 20), true)
		x += rng.randf_range(20, 36)
	x = 120.0
	var k := 0
	while x < L - 100:
		var a := Crowd.at(mid_, x)
		var d: Vector2 = a[1]
		var n := _inland(a[0], d)
		var at: Vector2 = a[0]
		match k % 5:
			0: _prop(Art.poly(10, 34, 0, at), func(o): _fire(at + o, d, n), n)
			1:
				_heap(at + n * 40, 34, n)
				_sits(at - n * 60, -n)
			2: # a sheet on poles, and somebody at home
				var q := at + n * 46
				var c: Color = [D.TEAL, D.ORANGE, D.VIOLET, D.ROSE][(k / 5) % 4]
				var p := PackedVector2Array([q - d * 44 - n * 24, q + d * 40 - n * 28, q + d * 46 + n * 24, q - d * 38 + n * 26])
				if Geometry2D.is_polygon_clockwise(p):
					p.reverse()
				_prop(p, func(o):
					var s: PackedVector2Array = Transform2D(0, o) * p
					fill(Transform2D(0, Vector2(6, 9)) * s, Color(0, 0, 0, .4))
					fill(s, Color(c.r * .15, c.g * .15, c.b * .17))
					line(s, Color(c, .7), 1.8, true)
					seg(s[0], s[2], Color(c, .3), 1.4)
					seg(s[1], s[3], Color(c, .3), 1.4)
					_sits(q + o - n * 44 + d * 12, -n)
					if rng.randf() < .6: _sits(q + o - n * 47 - d * 20, -n), n)
			3:
				_heap(at + n * 44, 24, n)
				_rock(at + n * 40 + d * 40, 26, false, n)
				_rock(at + n * 50 - d * 34, 18, false, n)
				if rng.randf() < .7: _sits(at + n * 24 + d * 26, -n)
			4: # washing between two posts
				var p0 := at + n * 34 - d * 62
				var p1 := at + n * 40 + d * 62
				for e in [p0, p1]:
					dot(e, 5, Color(.16, .15, .18), 8)
				seg(p0, p1, Color(1, 1, 1, .35), 1.4)
				for j in 6:
					var q := p0.lerp(p1, (j + .7) / 6.6)
					fill(PackedVector2Array([q - d * 7, q + d * 7, q + d * 6 - n * 17, q - d * 6 - n * 15]), Color([D.ROSE, D.TEAL, D.GOLD, D.VIOLET, D.ICE][(j + k) % 5], .5))
				_sits(at - n * 34, -n)
		# not every lamp was stolen
		if k % 3 == 1 and _room(at + n * 74 + d * 80, 20):
			var q := at + n * 74 + d * 80
			halo(q, 150, Color(D.ORANGE, .16))
			dot(q, 6, Color(.12, .11, .13), 8)
			dot(q, 3, Color(1, .8, .5), 8)
		k += 1
		x += 185
	for u in [.12, .36, .6, .85]:
		var a := Crowd.at(mid_, L * u)
		var ang: float = a[1].angle()
		if ang > PI / 2 + .01: ang -= PI
		if ang < -PI / 2 + .01: ang += PI
		text(a[0], ["leftover beach", "no swimming, no reading, no writing", "leftover beach", "WE WERE HERE"][int(u * 4)], 22, Color(D.ROSE, .4), ang)

## Of the two directions across a line, the one that leads away from the water.
func _inland(p: Vector2, d: Vector2) -> Vector2:
	var n := d.orthogonal()
	return n if Geometry2D.is_point_in_polygon(p + n * 130, D.land()) and not Geometry2D.is_point_in_polygon(p - n * 130, D.land()) else -n

## People who stay put in other places: under the stations, at the stalls, on benches round the lake.
func _loiter() -> void:
	for r in D.RAIL:
		if r.size() > 2:
			for i in {"1": 9, "4": 10, "9": 8, "3": 3, "2": 6}.get(r[2], 6):
				var a := Vector2.from_angle(TAU * i / 9.0 + .3)
				_sits(Vector2(r[0], r[1]) + a * rng.randf_range(125, 165), -a)
	for z in D.ZONES:
		if z[0] == "market":
			var b := box(poly_of(z[1]))
			var n := int(b.size.x / 170)
			for i in n * 2:
				var q := Vector2(lerpf(b.position.x + 106, b.end.x - 106, (i % n) / float(n - 1)), b.position.y + (26 if i < n else 164))
				for j in rng.randi_range(2, 4):
					_sits(q + Vector2(-32 + j * 24, 42 + (j % 2) * 9), Vector2.UP)
	# round the lake
	for i in 26:
		var a := TAU * i / 26 + .07
		var q := Vector2(8200, 2500) + Vector2(cos(a) * 1690, sin(a) * 1025)
		var to := (Vector2(8200, 2500) - q).normalized()
		if _near_road(q, 14) and not _near_road(q, -20) or not _near_road(q, 8):
			_bench(q, to.orthogonal(), to, D.GREEN)
			if rng.randf() < .6: _sits(q, to)

func _stall(o: Vector2, c: Color) -> void:
	halo(o, 110, Color(c, .18))
	rect(Rect2(o + Vector2(-44, -22), Vector2(88, 40)), Color(.05, .05, .08))
	for i in 6:
		rect(Rect2(o + Vector2(-44 + i * 88 / 6.0, -26), Vector2(88 / 6.0, 20)), Color(c, .75 if i % 2 else .25))
	for i in 5:
		dot(o + Vector2(-34 + i * 17, 6), 4.5, Color(c.lerp(Color.WHITE, .3), .8), 8)
	line(Build.rect(o.x - 44, o.y - 26, 88, 44), Color(c, .7), 1.5, true)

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
	for q in D.BUILDINGS + load("res://tools/city_more.gd").BUILDINGS:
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
		named_.append({"id": q[0], "name": q[1], "lot": lot, "fp": fp, "z": float(q[7]), "c": q[8], "door": f - n * 6, "n": -n, "s": q[9]})
	return named_

## How much of p lies in any of these.
static func shared(p: PackedVector2Array, these: Array) -> float:
	var a := 0.0
	for q in these:
		for x in Geometry2D.intersect_polygons(p, q):
			a += area(x)
	return a

## A help for laying out the city: finds places for buildings you can enter, until there is one in every block and
## two on every phone screen. Prints lines for CityDef.BUILDINGS (FIT=1, see README).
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
	# what counts is what you see: from every spot in every street there should be two of these doors on a phone screen
	var see := []                # [where you stand, how many doors are still missing there]
	for k in ids:
		var L := Crowd._len(roads[k][0])
		for s in range(90, int(L) - 80, 60):
			var p: Vector2 = Crowd.at(roads[k][0], s)[0]
			if SIZE.has(D.sector(p)):
				see.append([p, 2 - at.filter(func(q): return absf(q.x - p.x) < 330 and absf(q.y - p.y) < 520).size()])
	var worth := func(q) -> float:
		var n := 0.0
		for s in see:
			if s[1] > 0 and absf(s[0].x - q[0].x) < 330 and absf(s[0].y - q[0].y) < 520:
				n += s[1]
		return n
	var filled := {}
	for b in free.size():
		if area(free[b]) < 30000 or _named().any(func(q): return Geometry2D.is_point_in_polygon(mid(q.lot), free[b])):
			filled[b] = true
	var good := func(q): return at.all(func(x): return x.distance_to(q[0]) > 190) and taken.all(func(l): return shared(q[2], [l]) < 1)
	var w := spots.map(func(q): return worth.call(q))
	while true:
		var best := -1
		var top := 4.0
		for i in spots.size():
			var v: float = w[i] * (.7 + .3 * spots[i][4]) + (0 if filled.has(spots[i][1]) else 25)
			if w[i] >= 0 and v > top:
				if good.call(spots[i]):
					top = v
					best = i
				else:
					w[i] = -1.0
		if best < 0:
			break
		var q: Array = spots[best]
		taken.append(q[2])
		at.append(q[0])
		filled[q[1]] = true
		print("FIT ", q[3])
		for s in see:
			if absf(s[0].x - q[0].x) < 330 and absf(s[0].y - q[0].y) < 520:
				s[1] -= 1
		for i in spots.size():
			if w[i] >= 0 and absf(spots[i][0].x - q[0].x) < 660 and absf(spots[i][0].y - q[0].y) < 1040:
				w[i] = worth.call(spots[i])
	print("FITTED: ", see.filter(func(s): return s[1] >= 2).size(), " spots without a door on the screen, ", see.filter(func(s): return s[1] == 1).size(), " with one, of ", see.size())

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
	for q in band(D.motorways()[0], 104):
		outer = minus_all(outer, q)
	print("  blocks: ", free.size())
	for s in _coast():
		if s[0].distance_to(s[1]) < 4:
			continue
		var m: float = {"9": 175.0, "8": 120.0, "3": 205.0}.get(D.sector((s[0] + s[1]) / 2), 100.0)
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
		var b := {"fp": q.fp, "z": q.z, "c": q.c, "name": q.name, "id": q.id, "s": q.s}
		_building(q.fp, q.z, q.c, b)
		doors[q.id] = [q.door, q.n]
	if OS.has_environment("FIT"):
		_fit(free0)
	for f in free:
		if area(f) > 300:
			var s := D.sector(mid(f))
			_split(f, D.style(s), f, false)
	# the way to the gate of the quarantine
	for z in D.ZONES:
		if z[0] == "ward":
			_lane(PackedVector2Array([Vector2(z[1][0] + z[1][2] / 2, z[1][1] + z[1][3] - 10), Vector2(z[1][0] + z[1][2] / 2, z[1][1] + z[1][3] + 150)]))
	_open_up()
	for q in lots:
		_lot(q[0], q[1], q[2], false)
	# what is still too narrow gets a low wall in it
	for g in fills:
		var al: Vector2 = (g[1] - g[0]).normalized()
		_building(band(PackedVector2Array([g[0] - al * 8, g[1] + al * 8]), 9)[0], 26.0, D.style(D.sector(g[0])).pal[0].darkened(.35), {"plain": true, "bar": true})
	late = solids.size()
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
		if far:
			_lot(q, st, block, far)
		else:
			lots.append([q, st, block])

var fills: Array = []            # gaps too narrow to walk through
var lots: Array = []             # the nameless buildings to come: [outline, style, block]

## If it looks as if you could walk there, you can: finds the yards and alleys nobody can get into, before the nameless
## buildings go up, and cuts an alley to each of them through whatever nameless building is in the way.
func _open_up(turn_ := 0) -> int:
	const H := 14.0
	var W := int(16240 / H)
	var N := int(13200 / H)
	var keep := solids
	# where nothing may be cut: named buildings, water, trees, the motorway
	_index()
	var hard := PackedByteArray()
	hard.resize(W * N)
	for y in range(8, N):
		for x in range(8, W):
			if _solid_near(Vector2(x, y) * H, GAP / 2):
				hard[y * W + x] = 1
			if x < 11 or y < 11 or y * H > 13030:
				hard[y * W + x] = 1
	solids = lots.map(func(q): return q[0])
	_index()
	var soft := PackedByteArray()        # 1: you can stand here as things are
	soft.resize(W * N)
	for y in N:
		for x in W:
			var k := y * W + x
			soft[k] = int(x >= 8 and y >= 8 and not hard[k] and not _solid_near(Vector2(x, y) * H, GAP / 2))
	# gaps that look like an alley and are too narrow for one: made into one, whatever else happens to them
	var disc := []
	for y in range(-3, 4):
		for x in range(-3, 4):
			if Vector2(x, y).length() * H < 38:
				disc.append(y * W + x)
	var near := func(k: int, m: PackedByteArray) -> bool:
		for d in disc:
			if m[k + d]:
				return true
		return false
	var tight := {}
	for y in range(12, N - 12):
		for x in range(12, W - 1):
			var k := y * W + x
			if not near.call(k, soft) and not _solid_near(Vector2(x, y) * H, 11):
				tight[k] = true
	solids = keep
	_index()
	for k in tight.keys():
		if _solid_near(Vector2(k % W, k / W) * H, 11):
			tight.erase(k)
	var gaps := []
	while not tight.is_empty():
		var q := [tight.keys()[0]]
		tight.erase(q[0])
		var i := 0
		while i < q.size():
			for d in [1, -1, W, -W, W + 1, W - 1, -W + 1, -W - 1]:
				if tight.erase(q[i] + d):
					q.append(q[i] + d)
			i += 1
		if q.size() >= 5:
			var pts := q.map(func(k): return Vector2(k % W, k / W) * H)
			var a: Vector2 = pts[0]
			for turn in 2:
				for p in pts:
					if p.distance_to(pts[0]) > a.distance_to(pts[0]):
						a = p
			var e: Vector2 = a
			for p in pts:
				if p.distance_to(a) > e.distance_to(a):
					e = p
			gaps.append(PackedVector2Array([a, e]))
	if turn_ < 4:
		for g in gaps:
			_lane(g)
	fills = gaps
	if gaps.size() > 0 and turn_ < 4:
		print("  widened ", gaps.size(), " gaps")
		return _open_up(turn_ + 1)
	var been := PackedByteArray()
	been.resize(W * N)
	var flood := func(from: int) -> PackedInt32Array:
		var q := PackedInt32Array([from])
		been[from] = 1
		var i := 0
		while i < q.size():
			for d in [1, -1, W, -W]:
				var n: int = q[i] + d
				if soft[n] and not been[n]:
					been[n] = 1
					q.append(n)
			i += 1
		return q
	flood.call(int(5290 / H) * W + int(1338 / H))
	var home := been.duplicate()
	var pockets := []
	for k in soft.size():
		if soft[k] and not been[k]:
			var q: PackedInt32Array = flood.call(k)
			if q.size() >= 4 and Vector2(k % W, k / W).distance_to(D.ISLE / H) * H > 1300:
				pockets.append(q)
	pockets.sort_custom(func(a, b): return a.size() > b.size())
	var cut := 0
	for q in pockets:
		var first := Vector2.INF
		for turn in 2 if q.size() > 250 else 1:
			var from := {}
			var todo := PackedInt32Array()
			for k in q:
				from[k] = -1
				todo.append(k)
			var i := 0
			var hit := -1
			while i < todo.size() and hit < 0 and todo.size() < 200000:
				for d in [1, -1, W, -W]:
					var n: int = todo[i] + d
					if from.has(n) or hard[n]:
						continue
					from[n] = todo[i]
					todo.append(n)
					if home[n] and (first == Vector2.INF or (Vector2(n % W, n / W) * H).distance_to(first) > 420):
						hit = n
						break
				i += 1
			if hit < 0:
				if turn == 0:
					print("  ! no way to open up ", Vector2(q[0] % W, q[0] / W) * H, " ", q.size())
				continue
			var way := PackedVector2Array()
			var k := hit
			while k >= 0:
				way.append(Vector2(k % W, k / W) * H)
				k = from[k]
			first = way[0]
			# as straight as it will go
			var line_ := PackedVector2Array([way[0]])
			var at := 0
			while at < way.size() - 1:
				var to := way.size() - 1
				while to > at + 1:
					var ok := true
					var L := way[at].distance_to(way[to])
					for s in int(L / 7):
						var p := way[at].lerp(way[to], s * 7 / L)
						if hard[int(round(p.y / H)) * W + int(round(p.x / H))]:
							ok = false
							break
					if ok:
						break
					to = at + int((to - at) / 2) if to - at > 2 else at + 1
				line_.append(way[to])
				at = to
			_lane(line_)
			cut += 1
			for p in way:
				home[int(round(p.y / H)) * W + int(round(p.x / H))] = 1
		for k in q:
			home[k] = 1
	print("  opened up ", cut, " places, of ", pockets.size())
	return cut

## An alley cut through nameless buildings.
func _lane(l: PackedVector2Array) -> void:
	if l.size() < 2:
		return
	var a := l.duplicate()
	a[0] += (a[0] - a[1]).normalized() * 20
	a[-1] += (a[-1] - a[-2]).normalized() * 20
	for b in band(a, 35):
		var out := []
		for q in lots:
			if not box(q[0]).intersects(box(b)):
				out.append(q)
				continue
			for p in minus(q[0], b):
				if area(p) > 500:
					out.append([p, q[1], q[2]])
		lots = out
	for i in l.size() - 1:
		if l[i].distance_to(l[i + 1]) > 60:
			alleys.append(band(PackedVector2Array([l[i], l[i + 1]]), 35)[0])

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
		"v": g.v, "uv": g.uv, "col": g.col, "fp": fp, "far": far, "id": ex.get("id", "")})

## Where the name goes on a roof, how big and in how many lines: as big as fits inside the walls, clear of the monorail,
## and all of it on the screen when you stand at the door. [from the middle, size, lines]
func _sign(b: Dictionary) -> Array:
	var bb := box(b.fp)
	var k: float = 1 + b.z * (1.22 if b.z > 125 else 1.0) * .00105
	var words: PackedStringArray = b.name.split(" ")
	var ways := [[b.name]]
	for i in range(1, words.size()):
		ways.append([" ".join(words.slice(0, i)), " ".join(words.slice(i))])
		for j in range(i + 1, words.size()):
			ways.append([" ".join(words.slice(0, i)), " ".join(words.slice(i, j)), " ".join(words.slice(j))])
	var door: Vector2 = doors[b.id][0] + doors[b.id][1] * 70
	# a hut may have a board a little wider than its roof
	var over := Vector2.ZERO
	for strict in [2, 1, 0]:
		if strict == 0:
			over = Vector2(17, 0)
		for size in range(38, 11, -2):
			if size < [12, 14, 18][strict]:
				break
			var best := []
			var bd := INF
			for l in ways:
				var r := RoofSign.room(l, size) / 2 - over
				if r.x * 2 > bb.size.x or r.y * 2 > bb.size.y:
					continue
				for x in range(int(bb.position.x + r.x), int(bb.end.x - r.x) + 1, 12):
					for y in range(int(bb.position.y + r.y), int(bb.end.y - r.y) + 1, 12):
						var p := Vector2(x, y)
						var d: float = p.distance_to(bb.get_center()) + l.size() * 8
						if d >= bd or not _on_roof(p, r + Vector2(3, 3), b.fp):
							continue
						if strict > 0 and (absf(p.x - door.x) + r.x) * k > 335 and b.id != "kernel":
							continue
						if strict > 1 and _by_rail(p, r + Vector2(46, 46)):
							continue
						bd = d
						best = [p - b.at, size, l]
			if not best.is_empty():
				if size < 18:
					print("  ! small name on the roof: ", b.name, " ", size)
				return best
	print("  ! no room on the roof for ", b.name)
	return [Vector2.ZERO, 14, [b.name]]

func _on_roof(p: Vector2, r: Vector2, fp: PackedVector2Array) -> bool:
	for x in [-1.0, 0.0, 1.0]:
		for y in [-1.0, 0.0, 1.0]:
			if not Geometry2D.is_point_in_polygon(p + r * Vector2(x, y), fp):
				return false
	return true

func _by_rail(p: Vector2, r: Vector2) -> bool:
	var q := Rect2(p - r, r * 2)
	for i in rail.size() - 1:
		if q.grow(120).has_point(rail[i]):
			for j in 5:
				if q.has_point(rail[i].lerp(rail[i + 1], j / 4.0)):
					return true
	return false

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
	for way in D.motorways():
		_ground_way(way)
	for q in D.TUNNELS:
		_portal(q[0], q[1])

## Where a motorway goes under the city: it runs down between two walls into the dark, and the street above goes on as if
## nothing had happened. (The dark itself is drawn over the cars, by src/deck_cars.gd.)
func _portal(at: Vector2, on: Vector2) -> void:
	var al := on.orthogonal()
	var W := HALF + 22
	var r := Rect2(at - al * W, Vector2.ZERO).expand(at + al * W).expand(at + on * 146 + al * W)
	_building(Build.rect(r.position.x, r.position.y, r.size.x, r.size.y), 54.0, Color("8fa6c8"), {"plain": true, "far": true})
	for s in [-1.0, 1.0]:
		for k in 7:
			var q: Vector2 = at + al * s * (HALF + 2) - on * (20 + k * 44)
			halo(q, 70, Color(D.GOLD, .34 - k * .04))
			dot(q, 3, Color(1, .9, .68), 8)
	text(at - on * 420, "TUNNEL", 30, Color(1, 1, 1, .34))

## Points beside a line, with the corners mitred.
static func _beside(l: PackedVector2Array, o: float) -> PackedVector2Array:
	return DeckCars.offset(l, o)

## A motorway: paint, and a wall on each side.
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
			var o := (b - a).orthogonal().normalized() * 6
			var p := PackedVector2Array([a - o, b - o, b + o, a + o])
			if Geometry2D.is_polygon_clockwise(p):
				p.reverse()
			chunk((a + b) / 2).low.prism(p, 0, 34, Color(.42, .50, .62), 4000.0, 3.0)

## The shut-off ground of the motorway beside the sea.
func _strip() -> void:
	var r := Build.rect(D.STRIP[0], D.STRIP[1], D.STRIP[2], D.STRIP[3])
	fill(r, Color(.034, .042, .064))
	for i in int(D.STRIP[3] / 40):
		var y: float = D.STRIP[1] + 20 + i * 40
		if absf(y - 6600) > 1100:
			seg(Vector2(D.STRIP[0] + 8, y), Vector2(D.STRIP[0] + D.STRIP[2] - 8, y - 12), Color(1, 1, 1, .025), 2)
	_rails(PackedVector2Array([Vector2(5701, 4502), Vector2(5503, 4502), Vector2(5503, 8698), Vector2(5701, 8698)]))
	solids.append(r)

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
		if b.far:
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
				carry += 235 if i < ids.size() else 150
				if i < ids.size() and _solid_near(q, 6):
					continue
				var c := tint(q).lerp(Color("ffdca8"), .55)
				halo(q, 200, Color(c, .17))
				if true:
					dot(q + Vector2(2, 3), 7, Color(0, 0, 0, .5), 10)
					dot(q, 6, Color(.10, .12, .17), 10)
					dot(q, 3, Color(1, .93, .8), 8)
			carry -= L
	# bits and pieces against the walls
	for b in buildings:
		if b.far or b.name == "" and b.z <= 90 and b.w < 100 and b.h < 60:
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
		fill(p, f)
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

## Where a street meets the motorway it simply ends: a kerb, a pavement across it, and a row of trees in tubs along the
## wall. Outside, the same.
func _ends() -> void:
	for k in ids:
		for e in [roads[k][0][0], roads[k][0][-1]]:
			var on := Vector2.ZERO
			if e.x == 40: on = Vector2.LEFT
			elif e.y == 40: on = Vector2.UP
			elif e.y == 13160: on = Vector2.DOWN
			if on != Vector2.ZERO:
				_end(e - on * 64, on, roads[k][1] / 2 + PAVE)
			if k in D.TEES and e.x == 5560:
				_end(Vector2(5496, e.y), Vector2.RIGHT, roads[k][1] / 2 + PAVE)

func _end(at: Vector2, on: Vector2, w: float) -> void:
	var al := on.orthogonal()
	var c := tint(at - on * 60)
	fill(PackedVector2Array([at - al * w - on * 58, at + al * w - on * 58, at + al * w, at - al * w]), Color(.066, .078, .110))
	for i in 3:
		seg(at - al * w - on * (14 + i * 15), at + al * w - on * (14 + i * 15), Color(1, 1, 1, .03), 1)
	seg(at - al * w - on * 58, at + al * w - on * 58, Color(c, .55), 3.5)
	seg(at - al * w - on * 64, at + al * w - on * 64, Color(0, 0, 0, .5), 7)
	var n := maxi(2, int(w * 2 / 62))
	# they stand in one row right against the wall, so nobody has to try the gaps between them
	var row := PackedVector2Array([at - al * w - on * 29, at + al * w - on * 29, at + al * w, at - al * w])
	if Geometry2D.is_polygon_clockwise(row):
		row.reverse()
	solids.append(row)
	for i in n:
		var q := at + al * w * ((i + .5) / n * 2 - 1) - on * 17
		var box_p := Build.rect(q.x - 15, q.y - 11, 30, 22) if on.x == 0 else Build.rect(q.x - 11, q.y - 15, 22, 30)
		chunk(q).low.prism(box_p, 0, 12, Color(c, .7), 4000.0, 2.0)
		for j in 5:
			dot(q + Vector2.from_angle(TAU * j / 5 + i) * 8, 6, Color(.14, .46, .26), 10)
			dot(q + Vector2.from_angle(TAU * j / 5 + i) * 8 + Vector2(-1.5, -1.5), 2, Color(D.GREEN, .7), 6)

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
				# against one wall, or in the very middle of a wide street: either way there is an easy way past
				var half: float = roads[k][1] / 2 + PAVE
				var r: float = clampf(roads[k][1] * rng.randf_range(.34, .52), 30, minf(70, half - GAP * .75))
				var s_: float = [-1, 1][rng.randi() % 2]
				var off: float = half - r if half - r < GAP + 16 or rng.randf() < .5 else 0.0
				var q: Vector2 = a[0] + a[1].orthogonal() * s_ * off
				if D.sector(q) == s and roads[k][1] > 70 and inside(q) and not doors.values().any(func(o): return o[0].distance_to(q) < 150) and not D.RAIL.any(func(o): return Vector2(o[0], o[1]).distance_to(q) < 230) and _round(q, r, a[1], a[1].orthogonal() * s_, off > 0):
					spots.append([q, r, a[1]])
		for i in 14 if s == "9" else 8:
			for tries in 60:
				if spots.is_empty():
					break
				var q: Array = spots[rng.randi() % spots.size()]
				if bad.any(func(b): return b[0].distance_to(q[0]) < 420):
					continue
				bad.append([q[0], q[1], 0 if i < 5 else rng.randi_range(5, 10), s])
				if i in [0, 2, 4]:
					# somebody has at least put a board in front of it
					for e in [-1, 1]:
						_hazard(q[0] + q[2] * e * (q[1] + 14), q[2] * e, q[1])
				break

## Is there an easy way past a hole here? d: along the street, n: to the wall it lies against, if it does.
func _round(q: Vector2, r: float, d: Vector2, n: Vector2, at_wall: bool) -> bool:
	for u in range(int(-r) - 60, int(r) + 61, 12):
		for v in range(int(r) + 9, int(r + GAP) + 9, 12):
			if _solid_near(q + d * u - n * v, 8) or not at_wall and _solid_near(q + d * u + n * v, 8):
				return false
		if at_wall and absf(u) < r + 24 and not _solid_near(q + d * u + n * (r + 6), 8):
			return false
	return true

# ------------------------------------------------------------------ out

func _save() -> void:
	var st := Stack.new()
	for b in buildings:
		st.shapes.append([b.hull, b.high, null])
	st.find_rows()
	var ra := PackedInt32Array()
	var rn := PackedVector3Array()
	for r in st.rows:
		ra.append_array([r[0], r[1]])
		rn.append(Vector3(r[2].x, r[2].y, r[3]))
	for q in D.PIERS.slice(0, 3):
		solids.append(Build.rect(q[0] + 165, q[1], 85, 510))
	_index()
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
		"names": names, "hazards": hazards, "late": late, "walks": walks, "loaf": loaf, "fires": fires, "life": [D.LIFE, D.PLACES], "outer": D.outer_roads(), "motorways": D.motorways(), "tunnels": D.TUNNELS, "sectors": D.sectors()}
	out.b = buildings.map(func(b): return {"at": b.at, "high": b.high, "z": b.z, "c": b.c, "name": b.name, "s": b.s, "w": b.w, "h": b.h, "sign": _sign(b) if b.name != "" else [], "fp": b.fp})
	out.map = buildings.filter(func(b): return not b.far).map(func(b): return [b.fp, b.c, b.name != ""])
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
	print("%d buildings, %d rows, %d solids, %d chunks, %.1f MB, head %.1f MB raw" % [buildings.size(), st.rows.size(), solids.size(), chunks.size(), (hz.size() + blobs.size()) / 1e6, head.size() / 1e6])
