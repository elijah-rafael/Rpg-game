class_name DeckCars
extends Node2D
## The cars on the motorways, which all lie on the ground, and the dark they disappear into where one goes under the city.

const TURN := 48.0
const LANES := [-54.0, -21.0, 21.0, 54.0]

static var ways := {}            # [motorway, lane] -> [points, distance along at each point]

var world

static func way(m: int, o: float) -> Array:
	if not ways.has([m, o]):
		var l := offset(City.d.motorways[m], o)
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
	queue_redraw()

func _draw() -> void:
	var c: Vector2 = world.cam.position
	var far: float = world.view_size().length() / 2 + 150
	for m in City.d.motorways.size():
		for li in LANES.size():
			var w := way(m, LANES[li])
			for i in w[0].size() - 1:
				# the part of this straight that is on the screen
				var q := Geometry2D.get_closest_point_to_segment(c, w[0][i], w[0][i + 1])
				var off := q.distance_to(c)
				if off < far:
					var s: float = w[1][i] + w[0][i].distance_to(q)
					var r := sqrt(far * far - off * off)
					_lane(m, li, maxf(w[1][i], s - r), minf(w[1][i + 1], s + r))
	draw_set_transform(Vector2.ZERO)
	for q in City.d.tunnels:
		if world.on_screen(q[0], 460):
			_dark(q[0], q[1])

func _dark(at: Vector2, on_: Vector2) -> void:
	var al := on_.orthogonal() * 84
	var a := at - on_ * 330
	var b := at - on_ * 40
	var night := Color(.004, .006, .012, .96)
	draw_primitive(PackedVector2Array([a - al, a + al, b + al, b - al]), PackedColorArray([Color(night, 0), Color(night, 0), night, night]), PackedVector2Array())
	draw_primitive(PackedVector2Array([b - al, b + al, at + on_ * 20 + al, at + on_ * 20 - al]), PackedColorArray([night, night, night, night]), PackedVector2Array())

## The cars of one lane between two points along it.
func _lane(m: int, li: int, s0: float, s1: float) -> void:
	var o: float = LANES[li]
	var w := way(m, o)
	var L: float = w[1][-1]
	var now: float = world.clock
	var v := (330.0 if absf(o) < 40 else 240.0) * -signf(o)
	# the cars of a lane come by at uneven distances, but always the same ones in the same order
	var gap := 430.0
	var n := int(floor((s0 - now * v) / gap)) - 1
	while n * gap + now * v < s1:
		var h := absi(hash(n * 7 + li * 1009 + m * 5003))
		n += 1
		if h % 100 < 22:
			continue
		var s := (n - 1) * gap + (h % 170) + now * v
		if s < s0 or s >= s1 or s < 60 or s > L - 60:
			continue
		var kind: String = ["car", "car", "car", "van", "car", "truck", "van", "car"][(h / 100) % 8]
		var axle: float = {"car": 18.0, "van": 21.0, "truck": 40.0}[kind] * signf(v)
		var f := on(w, s + axle)
		var r := on(w, s - axle)
		if world.on_screen((f + r) / 2, 200):
			_car({"k": kind, "c": [City.CYAN, City.ROSE, City.ICE, City.GOLD, City.ORANGE, City.VIOLET][(h / 1000) % 6]}, (f + r) / 2, (f - r).angle())

func _car(c: Dictionary, p: Vector2, ang: float) -> void:
	var l: float = {"car": 27.0, "van": 31.0, "truck": 56.0}[c.k]
	var w: float = {"car": 11.0, "van": 12.5, "truck": 13.0}[c.k]
	var col: Color = c.c
	draw_set_transform(p, ang)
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

