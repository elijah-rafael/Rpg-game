class_name Outskirts
extends Node2D
## Everything past the edge of the map: the motorway up on its pillars, and the city that goes on behind it.
## Seen from inside, all of it is farther away than any building in town, so it is drawn under them, and the
## motorway over what lies beyond. None of it is solid or alive; the edge of the map is what stops you.

const RISE := 160.0              # height of the motorway: about level with the roofs
const DECK := 16.0               # how thick it is

var world
var far := Stack.new()

func _ready() -> void:
	far.low = -205
	far.step = 1
	far.most = 190
	var i := 1000
	for b in City.outer_buildings():
		i += 1
		var at := Vector2(b.x, b.y)
		_mesh(Build.foot(b), at, -206)
		var fp := Build.footprint(b)
		for k in fp.size():
			fp[k] += at
		far.add(_mesh(Build.building(b, i), at, -205), Geometry2D.convex_hull(fp), b.z * (1.5 if b.z > 125 else 1.0) + 30)
	_lamps()
	_mesh(_motorway(), Vector2.ZERO, -3)

func _mesh(m: ArrayMesh, at: Vector2, z: int) -> MeshInstance2D:
	var n := MeshInstance2D.new()
	n.mesh = m
	n.material = world.bmat
	n.position = at
	n.z_index = z
	add_child(n)
	return n

## Is the camera close enough to the edge to see out?
func sort(c: Vector2) -> void:
	var v: Vector2 = world.view_size() / 2 + Vector2(80, 80)
	if not City.BOUNDS.grow_individual(-v.x, -v.y, -v.x, -v.y).has_point(c) or far.rows.is_empty():
		far.sort(c)

func _lamps() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var pools := Node2D.new()
	pools.material = add
	pools.z_index = -207
	add_child(pools)
	for rd in City.all_roads():
		var L := Crowd._len(rd[0])
		var x := 120.0
		var side := 1.0
		while x < L - 60:
			var a := Crowd.at(rd[0], x)
			x += 310
			if City.BOUNDS.grow(-60).has_point(a[0]):
				continue
			var s := Sprite2D.new()
			s.texture = G.glow
			s.position = a[0] + a[1].orthogonal() * side * (rd[1] / 2 + 8)
			s.modulate = Color(City.district(s.position)[2].lerp(Color("ffdca8"), .55), .25)
			s.scale = Vector2(3.6, 3.2)
			pools.add_child(s)
			side = -side

# ------------------------------------------------------------------ the motorway

## A strip along `line`, from height h0 on one edge to h1 on the other. Flat when they are the same.
static func _ribbon(g: Build, one: PackedVector2Array, two: PackedVector2Array, h0: float, h1: float, c: Color) -> void:
	for i in one.size() - 1:
		g.quad(one[i], one[i + 1], two[i + 1], two[i], Vector2(0, h0), Vector2(0, h0), Vector2(0, h1), Vector2(0, h1), Color(c, 1))

static func _stripe(g: Build, line: PackedVector2Array, o: float, w: float, h: float, c: Color) -> void:
	_ribbon(g, Traffic.offset(line, o - w / 2), Traffic.offset(line, o + w / 2), h, h, c)

static func _motorway() -> ArrayMesh:
	var g := Build.new()
	var ring := PackedVector2Array(Traffic.RING)
	var H := Traffic.RING_HALF
	var L := Crowd._len(ring)
	# pillars, two and two with a beam across, clear of every street that passes below
	var streets := _crossing()
	var x := 90.0
	while x < L:
		var a := Crowd.at(ring, x)
		var ok := true
		for q in Traffic.RING:
			if q.distance_to(a[0]) < 150:
				ok = false
		if ok and _blocks_street(a[0], a[1], streets):
			x += 20
			continue
		if ok:
			for s in [-60.0, 60.0]:
				var c: Vector2 = a[0] + a[1].orthogonal() * s
				var p := Transform2D(a[1].angle(), c) * Build.rect(-13, -10, 26, 20)
				g.outline(p, 0.0, Color(City.GOLD, 1).darkened(.45), 7)
				_pillar(g, p, RISE - DECK)
			var n: Vector2 = a[1].orthogonal() * (H - 4)
			var d: Vector2 = a[1] * 14
			g.quad(a[0] - n - d, a[0] + n - d, a[0] + n + d, a[0] - n + d, Vector2(0, RISE - DECK), Vector2(0, RISE - DECK), Vector2(0, RISE - DECK), Vector2(0, RISE - DECK), Color(.035, .042, .064, 1))
		x += 230
	# four at every corner
	for q in Traffic.RING.slice(1, -1):
		for s in [Vector2(-60, -60), Vector2(60, -60), Vector2(60, 60), Vector2(-60, 60)]:
			_pillar(g, Build.rect(q.x + s.x - 13, q.y + s.y - 13, 26, 26), RISE - DECK)
	# both sides first: the far one ends up behind the deck
	for s in [-1.0, 1.0]:
		var e := Traffic.offset(ring, s * (H + 8))
		_ribbon(g, e, e, RISE - DECK, RISE, Color(.085, .105, .16))
		_stripe(g, ring, s * (H + 8), 2.5, RISE - DECK, Color(.30, .36, .46))
	_stripe(g, ring, 0, H * 2 + 16, RISE, Color(.030, .038, .060))
	_stripe(g, ring, 0, H * 2, RISE, Color(.054, .066, .097))
	for s in [-1.0, 1.0]:
		_stripe(g, ring, s * (H - 5), 2, RISE, Color(.19, .20, .23))
	_stripe(g, ring, 0, 2.5, RISE, Color(.35, .29, .18))
	x = 0
	while x < L:
		var a := Crowd.at(ring, x)
		if not Traffic.RING.any(func(q): return q.distance_to(a[0]) < H + 24):
			for s in [-37.5, 37.5]:
				var o: Vector2 = a[0] + a[1].orthogonal() * s
				_stripe(g, PackedVector2Array([o, o + a[1] * 26]), 0, 2.5, RISE, Color(.20, .21, .24))
		x += 74
	# parapets with a line of light on top
	for s in [-1.0, 1.0]:
		var e := Traffic.offset(ring, s * (H + 6))
		_ribbon(g, e, e, RISE, RISE + 9, Color(.075, .095, .145))
		_stripe(g, ring, s * (H + 6), 3, RISE + 9, Color(.36, .43, .52))
	return g.mesh()

static func _pillar(g: Build, p: PackedVector2Array, h: float) -> void:
	if Geometry2D.is_polygon_clockwise(p):
		p.reverse()
	var u := 0.0
	for i in 4:
		var a := p[i]
		var b := p[(i + 1) % 4]
		var l := a.distance_to(b)
		var c := [Color(.24, .28, .38, .75), Color(.17, .20, .28, .75)][i % 2] as Color
		g.quad(a, b, b, a, Vector2(u, 0), Vector2(u + l, 0), Vector2(u + l, h), Vector2(u, h), c)
		u += l + 21

## Every street but the one that runs along underneath.
static func _crossing() -> Array:
	var a := City.all_roads()
	a.remove_at(City.roads().size())
	return a

## Would a pair of pillars here stand in a street that crosses under the motorway?
static func _blocks_street(p: Vector2, d: Vector2, streets: Array) -> bool:
	for rd in streets:
		for s in [-60.0, 60.0]:
			var q: Vector2 = p + d.orthogonal() * s
			for i in rd[0].size() - 1:
				if Geometry2D.get_closest_point_to_segment(q, rd[0][i], rd[0][i + 1]).distance_to(q) < rd[1] / 2 + 30:
					return true
	return false
