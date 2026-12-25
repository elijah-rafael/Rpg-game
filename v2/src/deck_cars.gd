class_name DeckCars
extends Node2D
## The cars on one stretch of the motorway. They belong to the stretch, so they are hidden by what hides it.

const K := .00105
const TURN := 48.0
const LANES := [-54.0, -21.0, 21.0, 54.0]

static var ways := {}            # [motorway, lane] -> [points, distance along at each point, distance at each corner, speed]
static var cars := {}            # motorway -> its cars, the same every time

var world
var b: Dictionary
var mine: Array = []             # [car, lane] that ever come past here
var a0 := {}                     # lane -> where this stretch begins and ends along it

func _ready() -> void:
	var m: int = b.deck - 1
	for o in LANES:
		var w := way(m, o)
		var lo := INF
		var hi := -INF
		for i in w[0].size() - 1:
			# only the part of the lane within reach of the stretch
			var q := Geometry2D.get_closest_point_to_segment(b.at, w[0][i], w[0][i + 1])
			if q.distance_to(b.at) < 420:
				var s: float = w[1][i] + w[0][i].distance_to(q)
				lo = minf(lo, s - 420)
				hi = maxf(hi, s + 420)
		a0[o] = [lo, hi]

static func way(m: int, o: float) -> Array:
	if not ways.has([m, o]):
		var l := offset(City.d.motorways[m][0], o)
		var pts := PackedVector2Array([l[0]])
		for i in range(1, l.size() - 1):
			var a: Vector2 = l[i] + (l[i - 1] - l[i]).normalized() * TURN
			var c: Vector2 = l[i] + (l[i + 1] - l[i]).normalized() * TURN
			var mid := a + c - l[i]
			var from := (a - mid).angle()
			var sweep := angle_difference(from, (c - mid).angle())
			for j in 17:
				pts.append(mid + Vector2.from_angle(from + sweep * j / 16.0) * TURN)
		pts.append(l[-1])
		var along := PackedFloat32Array([0.0])
		for i in range(1, pts.size()):
			along.append(along[-1] + pts[i].distance_to(pts[i - 1]))
		ways[[m, o]] = [pts, along]
	return ways[[m, o]]

static func on(w: Array, s: float) -> Vector2:
	s = clampf(s, 0, w[1][-1])
	var i := clampi(w[1].bsearch(s), 1, w[0].size() - 1)
	return w[0][i - 1].lerp(w[0][i], (s - w[1][i - 1]) / maxf(.01, w[1][i] - w[1][i - 1]))

static func offset(l: PackedVector2Array, o: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := l.size()
	var loop := l[0].distance_to(l[n - 1]) < 1.0
	for i in n:
		var before := (l[i] - l[i - 1]).normalized() if i > 0 else ((l[0] - l[n - 2]).normalized() if loop else (l[1] - l[0]).normalized())
		var after := (l[i + 1] - l[i]).normalized() if i < n - 1 else ((l[1] - l[0]).normalized() if loop else before)
		var m := (before.orthogonal() + after.orthogonal()).normalized()
		out.append(l[i] + m * o / maxf(.4, m.dot(after.orthogonal())))
	return out

func _process(_dt: float) -> void:
	if world.on_screen(b.at, 700):
		queue_redraw()

## Where a point on the deck appears.
func up(p: Vector2, z: float) -> Vector2:
	return p + (p - world.cam.position) * z * K

func _draw() -> void:
	var m: int = b.deck - 1
	var z: float = b.z
	var tilt := Vector2.ONE * (1 + z * K)
	var now: float = world.clock
	for li in LANES.size():
		var o: float = LANES[li]
		var w := way(m, o)
		var L: float = w[1][-1]
		var v := (330.0 if absf(o) < 40 else 240.0) * -signf(o)
		# the cars of a lane come by at uneven distances, but always the same ones in the same order
		var s0: float = a0[o][0]
		var s1: float = a0[o][1]
		var gap := 430.0
		var n := int(floor((s0 - now * v) / gap))
		while n * gap + now * v < s1:
			var h := absi(hash(n * 7 + li * 1009 + m * 5003))
			n += 1
			if h % 100 < 22:
				continue
			var s := (n - 1) * gap + (h % 170) + now * v
			if s < 60 or s > L - 60:
				continue
			var kind: String = ["car", "car", "car", "van", "car", "truck", "van", "car"][(h / 100) % 8]
			var axle: float = {"car": 18.0, "van": 21.0, "truck": 40.0}[kind] * signf(v)
			var f := on(w, s + axle)
			var r := on(w, s - axle)
			var at := (f + r) / 2
			if not Geometry2D.is_point_in_polygon(at, b.reach):
				continue
			var p := up(at, z)
			if not world.on_screen(p, 200):
				continue
			modulate.a = 1.0
			var see := clampf(remap(p.distance_to(world.cam.position), 210, 380, .0, 1), 0, 1)
			if see > .02:
				_car({"k": kind, "c": [City.CYAN, City.ROSE, City.ICE, City.GOLD, City.ORANGE, City.VIOLET][(h / 1000) % 6]}, p, (f - r).angle(), tilt, see)
	draw_set_transform(Vector2.ZERO)

func _car(c: Dictionary, p: Vector2, ang: float, tilt: Vector2, see := 1.0) -> void:
	var l: float = {"car": 27.0, "van": 31.0, "truck": 56.0}[c.k]
	var w: float = {"car": 11.0, "van": 12.5, "truck": 13.0}[c.k]
	var col: Color = c.c
	draw_set_transform(p, ang, tilt)
	if see < 1:
		# close to the hero the motorway thins out, and so does what is on it
		draw_rect(Rect2(-l, -w, l * 2, w * 2), Color(col, .5 * see), false, 1.5)
		return
	draw_set_transform(p, ang, tilt)
	# headlights on the road ahead, colour on the road beneath
	draw_primitive(PackedVector2Array([Vector2(l, -w * .8), Vector2(l + 105, -w * 2.3), Vector2(l + 105, w * 2.3), Vector2(l, w * .8)]),
		PackedColorArray([Color(1, .96, .82, .30), Color(1, .96, .82, 0), Color(1, .96, .82, 0), Color(1, .96, .82, .30)]), PackedVector2Array())
	Art.halo(self, Vector2.ZERO, l * 2.1, Color(col, .30))
	var body := PackedVector2Array([Vector2(-l, -w * .8), Vector2(-l * .86, -w), Vector2(l * .72, -w), Vector2(l, -w * .55), Vector2(l, w * .55), Vector2(l * .72, w), Vector2(-l * .86, w), Vector2(-l, w * .8)])
	draw_colored_polygon(body, Color(.05, .06, .09).lerp(col, .16))
	draw_polyline(Art.closed(body), Color(col, .95), 2, true)
	if c.k == "truck":
		draw_rect(Rect2(-l + 5, -w + 3, l * 1.42, w * 2 - 6), Color(col, .22))
		for i in 4:
			draw_line(Vector2(-l + 16 + i * 17, -w + 3), Vector2(-l + 16 + i * 17, w - 3), Color(col, .35), 1.5)
		draw_rect(Rect2(l * .56, -w + 3, 8, w * 2 - 6), Color(.62, .82, 1, .55))
	else:
		# roof, with glass in front and behind
		var back := -l * (.55 if c.k == "car" else .85)
		draw_rect(Rect2(back, -w + 3, l * .30 - back, w * 2 - 6), Color(.03, .04, .065))
		draw_rect(Rect2(l * .16, -w + 3, l * .24, w * 2 - 6), Color(.62, .82, 1, .55))
		draw_rect(Rect2(back, -w + 4, 4, w * 2 - 8), Color(.62, .82, 1, .3))
	for s in [-1.0, 1.0]:
		draw_circle(Vector2(l - 3, s * w * .62), 2.8, Color(1, .98, .9))
		draw_rect(Rect2(-l - 1, s * w * .62 - 3, 4, 6), Color(1, .18, .24))

