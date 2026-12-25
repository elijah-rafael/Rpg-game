class_name Traffic
extends Node2D
## Nothing drives on the streets, because the streets are for walking. What moves down here is data: light
## running through channels in the paving. Trams run far overhead on a monorail that crosses from
## roof to roof, drawn with the same lean as the buildings so it plainly sits above them.
## Cars keep to a motorway round the outside of the map, past the edge of anywhere you can walk.
## The motorway runs right behind the outermost buildings. The harbour has its own file, port.gd.

const K := .00105                # how much things lean with height, as in building.gdshader
const Z := 330.0                 # height of the monorail: over every roof it crosses
const HALF := 9.0                # half the width of its single beam, slim so the roofs still show
const LIT := [0, 16, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 14]   # streets with channels
const BUSES := [1, 2]
const NEAR := 250.0              # the monorail thins out this close to the hero

## Lines are laid over blocks of buildings, never along a street.
const LINES := [
	[Vector2(-1100, 2636), Vector2(6800, 2636)],
	[Vector2(-1100, 1308), Vector2(2280, 1308), Vector2(2440, 1380), Vector2(3160, 1380), Vector2(3320, 1308), Vector2(6800, 1308)],
]

## The motorway: up the west side, along the north, down the east, then away over the water.
const RING := [Vector2(2070, 6000), Vector2(2070, 4423), Vector2(97, 4423), Vector2(97, 27), Vector2(5523, 27), Vector2(5523, 3560), Vector2(7600, 3560)]
const RING_HALF := 76.0
const TURN := 48.0                # how tightly a car takes a corner

var world
var ring := PackedVector2Array()
var cars: Array = []
var lamps: Array = []            # [where, which way is out]
var ways := {}                   # lane offset -> its path
var pulses: Array = []
var trams: Array = []
var roads: Array = []
var lines: Array = []
var live: Node2D                 # the moving light, redrawn every frame
var sky: Node2D
var top: Node2D                  # the cars, up on the motorway
var shade: Node2D                # what the motorway keeps the light from

func _ready() -> void:
	z_index = -214
	roads = City.all_roads()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	for ri in lit():
		var L := Crowd._len(roads[ri][0])
		var many: bool = ri in BUSES
		var hid := Pave.hidden(ri, roads[ri][0])
		for lane in lanes(ri):
			for i in maxi(1, int(L / (1500.0 if many else 900.0))):
				pulses.append({"p": roads[ri][0], "hid": hid, "len": L, "o": lane, "s": rng.randf() * L, "v": rng.randf_range(150, 260) * (1 if lane > 0 else -1),
					"l": rng.randf_range(46, 120), "c": City.CYAN if many else City.district(roads[ri][0][roads[ri][0].size() / 2])[2]})
	for l in LINES:
		lines.append(PackedVector2Array(l))
	for i in lines.size():
		var L := Crowd._len(lines[i])
		for j in 6:
			trams.append({"p": lines[i], "len": L, "s": L * (j + rng.randf() * .3) / 6, "v": 190.0 * (1 if j % 2 else -1), "c": [City.CYAN, City.ROSE, City.ORANGE][i]})
	ring = PackedVector2Array(RING)
	var at := 0.0
	while at < Crowd._len(ring):
		var a := Crowd.at(ring, at)
		var n: Vector2 = a[1].orthogonal()
		if not RING.any(func(q): return q.distance_to(a[0]) < RING_HALF + 24):
			lamps.append([a[0] + n * (RING_HALF + 6), n])
		at += 370
	for lane in [-54.0, -21.0, 21.0, 54.0]:
		# everybody in a lane does the same speed, so nobody drives through the car in front
		var v := (330.0 if absf(lane) < 40 else 240.0) * -signf(lane)
		ways[lane] = _lane(lane)
		var ringL: float = ways[lane][1][-1]
		var s := rng.randf() * 300
		while s < ringL - 200:
			var kind := "car" if rng.randf() < .7 else ("van" if rng.randf() < .6 else "truck")
			cars.append({"s": s, "v": v, "o": lane, "k": kind, "c": [City.CYAN, City.ROSE, City.ICE, City.GOLD, City.ORANGE, City.VIOLET][rng.randi() % 6]})
			s += rng.randf_range(210, 620)
	live = Node2D.new()
	live.draw.connect(_draw_live)
	add_child(live)
	shade = Node2D.new()
	shade.z_as_relative = false
	shade.z_index = -4
	shade.draw.connect(_draw_shade)
	add_child(shade)
	top = Node2D.new()
	top.z_as_relative = false
	top.z_index = -2
	top.draw.connect(_draw_top)
	add_child(top)
	sky = Node2D.new()
	sky.z_as_relative = false
	sky.z_index = 392
	sky.draw.connect(_draw_sky)
	add_child(sky)

## The channels carry on where a wide street leaves town.
func lit() -> Array:
	var a := LIT.duplicate()
	for i in range(City.roads().size() + 1, roads.size()):
		if roads[i][1] >= 80:
			a.append(i)
	return a

## Where the channels run, as distances from the middle of the street.
func lanes(ri: int) -> Array:
	var w: float = roads[ri][1]
	if ri in BUSES or w == 160:
		# the system bus really is eight parallel lines
		var a := []
		for k in 4:
			a.append((k + 1.3) * w * .065)
			a.append(-(k + 1.3) * w * .065)
		return a
	return [-w * .16, w * .16]

func _process(dt: float) -> void:
	for c in pulses + trams:
		c.s = fposmod(c.s + c.v * dt, c.len)
	for c in cars:
		# ease off for the corner, then pick up again
		var way: Array = ways[c.o]
		var d := INF
		for x in way[2]:
			d = minf(d, absf(c.s - x))
		c.s = fposmod(c.s + c.v * dt * lerpf(.55, 1.0, smoothstep(30, 210, d)), way[1][-1])
	live.queue_redraw()
	top.queue_redraw()
	shade.queue_redraw()
	sky.queue_redraw()

# ------------------------------------------------------------------ in the paving

## One lane of the motorway: dead straight to each corner, then a tight turn and dead straight again.
## [points, distance along at each point, distance along at each corner]
static func _lane(o: float) -> Array:
	var l := offset(PackedVector2Array(RING), o)
	var pts := PackedVector2Array([l[0]])
	for i in range(1, l.size() - 1):
		var a: Vector2 = l[i] + (l[i - 1] - l[i]).normalized() * TURN
		var b: Vector2 = l[i] + (l[i + 1] - l[i]).normalized() * TURN
		var mid := a + b - l[i]
		var from := (a - mid).angle()
		var sweep := angle_difference(from, (b - mid).angle())
		for j in 17:
			pts.append(mid + Vector2.from_angle(from + sweep * j / 16.0) * TURN)
	pts.append(l[-1])
	var along := PackedFloat32Array([0.0])
	for i in range(1, pts.size()):
		along.append(along[-1] + pts[i].distance_to(pts[i - 1]))
	var bends := []
	for i in l.size() - 2:
		bends.append((along[1 + i * 17] + along[17 + i * 17]) / 2)
	return [pts, along, bends]

## [position, direction] a distance s along a lane.
static func _on_lane(lane: Array, s: float) -> Array:
	s = clampf(s, 0, lane[1][-1])
	var i := clampi(lane[1].bsearch(s), 1, lane[0].size() - 1)
	var a: Vector2 = lane[0][i - 1]
	var b: Vector2 = lane[0][i]
	return [a.lerp(b, (s - lane[1][i - 1]) / maxf(.01, lane[1][i] - lane[1][i - 1])), (b - a).normalized()]

func _draw() -> void:
	# the shadow of the motorway, soft at the edges
	for i in 6:
		draw_polyline(ring, Color(0, 0, .01, .13), RING_HALF * 2 + 70 - i * 18)
	for ri in lit():
		var tint: Color = City.CYAN if ri in BUSES else City.district(roads[ri][0][roads[ri][0].size() / 2])[2]
		for o in lanes(ri):
			for p in Pave.along(ri, offset(roads[ri][0], o)):
				draw_polyline(p, Color(.012, .018, .032), 5)
				draw_polyline(p, Color(tint, .16), 1.5)
				# the wire goes down through a pad and under the junction
				for e in [p[0], p[-1]]:
					draw_circle(e, 3.5, Color(.012, .018, .032))
					draw_circle(e, 2, Color(tint, .30))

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

func _draw_live() -> void:
	for c in pulses:
		var a := Crowd.at(c.p, c.s)
		if not world.on_screen(a[0], 160):
			continue
		var n: Vector2 = a[1].orthogonal() * c.o
		var back: float = -signf(c.v) * c.l
		# the tail follows the street round a corner
		var last: Vector2 = a[0] + n
		for i in range(1, 5):
			var s := clampf(c.s + back * i / 4, 0, c.len)
			var b := Crowd.at(c.p, s)
			var q: Vector2 = b[0] + b[1].orthogonal() * c.o
			if not c.hid[int(s / 8)] and not c.hid[int(clampf(c.s + back * (i - 1) / 4, 0, c.len) / 8)]:
				live.draw_line(last, q, Color(c.c, .62 * (1 - (i - 1) / 4.0)), 3)
			last = q
		if not c.hid[int(c.s / 8)]:
			live.draw_circle(a[0] + n, 2.6, c.c.lerp(Color.WHITE, .6))

## A soft shadow over the streets and roofs on both sides. It is what makes the deck look high up when the
## camera is straight above it and nothing leans.
func _draw_shade() -> void:
	var l := PackedVector2Array()
	for q in RING:
		l.append(up(q, Outskirts.RISE * .6))
	for i in 7:
		shade.draw_polyline(l, Color(0, 0, .01, .15), RING_HALF * 2 + 112 - i * 16)

## The cars, lifted to the height of the motorway, and its lamps.
func _draw_top() -> void:
	const H := Outskirts.RISE
	var tilt := Vector2.ONE * (1 + H * K)
	for q in lamps:
		var p := up(q[0], H + 9)
		if world.on_screen(p, 130):
			Art.halo(top, up(q[0] - q[1] * 40, H), 130, Color(City.WARM, .16))
			top.draw_circle(p, 4, Color(1, .92, .78))
	for c in cars:
		# both axles stay in the lane, so long trucks swing round instead of spinning on the spot
		var axle: float = {"car": 18.0, "van": 21.0, "truck": 40.0}[c.k] * signf(c.v)
		var front: Vector2 = _on_lane(ways[c.o], c.s + axle)[0]
		var back: Vector2 = _on_lane(ways[c.o], c.s - axle)[0]
		var p := up((front + back) / 2, H)
		if world.on_screen(p, 200):
			_car(c, p, (front - back).angle(), tilt)
	top.draw_set_transform(Vector2.ZERO)

func _car(c: Dictionary, p: Vector2, ang: float, tilt: Vector2) -> void:
	var l: float = {"car": 27.0, "van": 31.0, "truck": 56.0}[c.k]
	var w: float = {"car": 11.0, "van": 12.5, "truck": 13.0}[c.k]
	var col: Color = c.c
	top.draw_set_transform(p, ang, tilt)
	# headlights on the road ahead, colour on the road beneath
	top.draw_primitive(PackedVector2Array([Vector2(l, -w * .8), Vector2(l + 105, -w * 2.3), Vector2(l + 105, w * 2.3), Vector2(l, w * .8)]),
		PackedColorArray([Color(1, .96, .82, .30), Color(1, .96, .82, 0), Color(1, .96, .82, 0), Color(1, .96, .82, .30)]), PackedVector2Array())
	Art.halo(top, Vector2.ZERO, l * 2.1, Color(col, .30))
	var body := PackedVector2Array([Vector2(-l, -w * .8), Vector2(-l * .86, -w), Vector2(l * .72, -w), Vector2(l, -w * .55), Vector2(l, w * .55), Vector2(l * .72, w), Vector2(-l * .86, w), Vector2(-l, w * .8)])
	top.draw_colored_polygon(body, Color(.05, .06, .09).lerp(col, .16))
	top.draw_polyline(Art.closed(body), Color(col, .95), 2, true)
	if c.k == "truck":
		top.draw_rect(Rect2(-l + 5, -w + 3, l * 1.42, w * 2 - 6), Color(col, .22))
		for i in 4:
			top.draw_line(Vector2(-l + 16 + i * 17, -w + 3), Vector2(-l + 16 + i * 17, w - 3), Color(col, .35), 1.5)
		top.draw_rect(Rect2(l * .56, -w + 3, 8, w * 2 - 6), Color(.62, .82, 1, .55))
	else:
		# roof, with glass in front and behind
		var back := -l * (.55 if c.k == "car" else .85)
		top.draw_rect(Rect2(back, -w + 3, l * .30 - back, w * 2 - 6), Color(.03, .04, .065))
		top.draw_rect(Rect2(l * .16, -w + 3, l * .24, w * 2 - 6), Color(.62, .82, 1, .55))
		top.draw_rect(Rect2(back, -w + 4, 4, w * 2 - 8), Color(.62, .82, 1, .3))
	for s in [-1.0, 1.0]:
		top.draw_circle(Vector2(l - 3, s * w * .62), 2.8, Color(1, .98, .9))
		top.draw_rect(Rect2(-l - 1, s * w * .62 - 3, 4, 6), Color(1, .18, .24))

# ------------------------------------------------------------------ overhead

## Where a point z above the street appears.
func up(p: Vector2, z: float) -> Vector2:
	return p + (p - world.cam.position) * z * K

## 1 far from the hero, close to 0 right over them, so the monorail never hides them.
func clear_of_hero(p: Vector2) -> float:
	return lerpf(.10, 1.0, smoothstep(NEAR * .45, NEAR, p.distance_to(world.player.position)))

func _draw_sky() -> void:
	for l in lines:
		for i in l.size() - 1:
			var d: Vector2 = (l[i + 1] - l[i]).normalized()
			var n := d.orthogonal() * HALF
			var L: float = l[i].distance_to(l[i + 1])
			var steps := int(ceil(L / 60))
			for j in steps:
				var a: Vector2 = l[i] + d * L * j / steps
				var b: Vector2 = l[i] + d * L * (j + 1) / steps
				var ua := up(a, Z)
				if not world.on_screen(ua, 140):
					continue
				var f := clear_of_hero(ua)
				var g := clear_of_hero(up(b, Z))
				_slab(a, b, n, f, g)
				if j % 4 == 0:
					# a pylon going down to the roof below
					for s in [-.5, .5]:
						sky.draw_line(up(a + n * s, Z - 16), up(a + n * s, 170), Color(.10, .13, .19, f), 5)
	for c in trams:
		for car in 4:
			var s: float = c.s - signf(c.v) * car * 104
			if s < 60 or s > c.len - 60:
				continue
			var a := Crowd.at(c.p, s)
			if world.on_screen(up(a[0], Z), 160):
				_tram(a[0], a[1], c, car)

func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color) -> void:
	if ca.a > .01 or cb.a > .01:
		sky.draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([ca, cb, cb, ca]), PackedVector2Array())

func _slab(a: Vector2, b: Vector2, n: Vector2, f: float, g: float) -> void:
	# the side we can see is the one facing the middle of the view
	var side := n if (world.cam.position - a).dot(n) > 0 else -n
	var under := Color(.035, .05, .08)
	_quad(up(a + side, Z - 26), up(b + side, Z - 26), up(b + side, Z), up(a + side, Z), Color(under, f), Color(under, g))
	var top := Color(.085, .11, .16)
	_quad(up(a - n, Z), up(b - n, Z), up(b + n, Z), up(a + n, Z), Color(top, f), Color(top, g))
	for s in [-1.0, 1.0]:
		sky.draw_line(up(a + n * s, Z), up(b + n * s, Z), Color(City.ICE, .55 * minf(f, g)), 2)

func _tram(p: Vector2, d: Vector2, c: Dictionary, car: int) -> void:
	var f := clear_of_hero(up(p, Z + 30))
	var n := d.orthogonal() * 19
	var h := d * 47
	var z1 := Z + 34
	var body := Color(.10, .125, .18, f)
	var box := [p - h - n, p + h - n, p + h + n, p - h + n]
	for i in 4:
		var a: Vector2 = box[i]
		var b: Vector2 = box[(i + 1) % 4]
		var out := ((a + b) / 2 - p)
		if out.dot(world.cam.position - (a + b) / 2) > 0:
			_quad(up(a, Z + 4), up(b, Z + 4), up(b, z1), up(a, z1), body, body)
			if i % 2 == 0:
				# a strip of lit windows along the side
				var warm := Color(1, .86, .60, .9 * f)
				_quad(up(a.lerp(b, .06), Z + 13), up(a.lerp(b, .94), Z + 13), up(a.lerp(b, .94), Z + 27), up(a.lerp(b, .06), Z + 27), warm, warm)
	var roof := PackedVector2Array()
	for q in box:
		roof.append(up(q, z1))
	sky.draw_colored_polygon(roof, Color(.075, .095, .14, f))
	roof.append(roof[0])
	sky.draw_polyline(roof, Color(c.c, .95 * f), 2.5, true)
	sky.draw_line(up(p - h * .7, z1), up(p + h * .7, z1), Color(c.c, .5 * f), 5)
	if car == 0:
		var e := up(p + h * signf(c.v), Z + 12)
		Art.halo(sky, e, 90, Color(1, .95, .8, .45 * f))
