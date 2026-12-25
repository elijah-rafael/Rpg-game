class_name Port
extends Node2D
## Everything that floats. Cargo ships come in off the ocean, through the Bottleneck and across the Buffer, tie up at
## the Docks, are unloaded box by box, loaded again, back out and sail away. Others just pass by.

const QUAY := 8420.0             # where the land stops; the piers run north from here
const END := 7680.0              # and where the piers stop
const DOCK := 7900.0             # the middle of a ship at its berth
const LINE := 7480.0             # the channel along the ends of the piers
const PIERS := [6480.0, 7680.0, 8960.0]
const ROWS := 12
const PAL := [City.ORANGE, City.TEAL, City.BLUE, City.ROSE, City.GOLD, City.VIOLET]
const HULLS := [City.ORANGE, City.CYAN, City.TEAL, City.ROSE, City.GOLD, City.BLUE]
const LIFT := 96.0               # height of a crane's beam
const BACK := 150.0              # how tightly they turn when they back out

## Kept between visits, so the harbour carries on while you are indoors.
static var berths: Array = []
static var channel := -1         # only one ship at a time is on the move near the piers
static var passing: Array = []
static var paths := {}

var world
var deck: Node2D                 # ships, boats and boxes
var cranes: Node2D               # over them
var t := 0.0

## A line with its corners rounded off: [points, distance along at each]
static func curve(pts: Array, r: float) -> Array:
	var p := PackedVector2Array([pts[0]])
	for i in range(1, pts.size() - 1):
		var a: Vector2 = pts[i] + (pts[i - 1] - pts[i]).limit_length(r)
		var b: Vector2 = pts[i] + (pts[i + 1] - pts[i]).limit_length(r)
		for k in 13:
			var u := k / 12.0
			p.append(a.lerp(pts[i], u).lerp(pts[i].lerp(b, u), u))
	p.append(pts[-1])
	var al := PackedFloat32Array([0.0])
	for i in range(1, p.size()):
		al.append(al[-1] + p[i].distance_to(p[i - 1]))
	return [p, al]

static func on(c: Array, s: float) -> Array:
	s = clampf(s, 0, c[1][-1])
	var i := clampi(c[1].bsearch(s), 1, c[0].size() - 1)
	var d: Vector2 = (c[0][i] - c[0][i - 1]).normalized()
	return [c[0][i - 1] + d * (s - c[1][i - 1]), d.angle()]

static func start() -> void:
	seed_rng().seed = 443
	var r := seed_rng()
	channel = -1
	berths = []
	paths = {}
	for i in 3:
		var x: float = PIERS[i] + 250 + 58
		var b := {"i": i, "kind": "cargo", "x": x, "pad": PIERS[i] + 165.0, "phase": "away", "wait": 0.0, "s": 0.0, "v": 0.0, "n": 0,
			"in": [], "out": [], "hold": [], "col": HULLS[i], "cy": 7820.0 + i * 60, "tx": PIERS[i] + 250, "low": 0.0, "job": {}, "box": null}
		for k in ROWS:
			b["in"].append(null)
			b["out"].append(pick(r))
			b["hold"].append(null)
		berths.append(b)
		paths["in%d" % i] = curve([Vector2(18600, 6460), Vector2(15000, 6460), Vector2(11800, 6560), Vector2(10350, 7100), Vector2(9900, LINE), Vector2(x, LINE), Vector2(x, DOCK)], 260)
		paths["back%d" % i] = curve([Vector2(x, DOCK), Vector2(x, LINE + 40), Vector2(x - 330, LINE + 40)], 200)
		paths["out%d" % i] = curve([Vector2(x - 330, LINE + 40), Vector2(9900, LINE + 40), Vector2(10600, 7230), Vector2(12000, 6860), Vector2(15000, 6800), Vector2(18600, 6800)], 260)
	passing = []
	paths["sea1"] = curve([Vector2(16790, -1500), Vector2(16790, 14700)], 10)
	paths["sea2"] = curve([Vector2(17130, 14700), Vector2(17130, -1500)], 10)
	paths["ferry"] = curve([Vector2(6260, 5420), Vector2(6260, 7000), Vector2(7100, 7430), Vector2(9400, 7360), Vector2(9900, 6500), Vector2(9500, 5420), Vector2(8200, 5290), Vector2(6700, 5250), Vector2(6260, 5420)], 300)
	paths["skiff1"] = curve([Vector2(18000, 6630), Vector2(14000, 6630), Vector2(11900, 6700), Vector2(10500, 6400), Vector2(9900, 5500), Vector2(11300, 6250), Vector2(12000, 6330), Vector2(18000, 6330)], 260)
	for q in [["sea1", 46.0, "cargo", 3], ["sea2", 40.0, "ferry", 2], ["ferry", 58.0, "ferry", 1], ["skiff1", 74.0, "boat", 6]]:
		for j in q[3]:
			var h := []
			for k in ROWS:
				h.append(pick(r))
			passing.append({"path": q[0], "v": q[1], "kind": q[2], "s": paths[q[0]][1][-1] * (j + .3) / q[3], "hold": h, "col": HULLS[(passing.size() * 5 + 1) % 6]})
	_stock(berths[0])
	berths[0].phase = "unload"
	for i in 2500:
		step(.1)

static var _r: RandomNumberGenerator
static func seed_rng() -> RandomNumberGenerator:
	if _r == null:
		_r = RandomNumberGenerator.new()
	return _r

static func pick(r: RandomNumberGenerator) -> Color:
	return PAL[r.randi() % PAL.size()]

static func _stock(b: Dictionary) -> void:
	var r := seed_rng()
	b.col = HULLS[r.randi() % HULLS.size()]
	if b.kind == "cargo":
		for k in ROWS:
			b.hold[k] = pick(r)

func _ready() -> void:
	z_index = -214
	if berths.is_empty():
		start()
	deck = Node2D.new()
	deck.draw.connect(_draw_deck)
	add_child(deck)
	cranes = Node2D.new()
	cranes.z_as_relative = false
	cranes.z_index = 12
	cranes.draw.connect(_draw_cranes)
	add_child(cranes)

func _process(dt: float) -> void:
	t += dt
	step(dt)
	var near: bool = world.cam.position.x + world.view_size().x / 2 > 5600
	deck.visible = near
	cranes.visible = near
	if near:
		deck.queue_redraw()
		cranes.queue_redraw()

# ------------------------------------------------------------------ what happens

static func half(kind: String) -> Vector2:
	return Vector2(150, 44) if kind == "cargo" else Vector2(118, 32)

static func step(dt: float) -> void:
	for p in passing:
		p.s = fposmod(p.s + p.v * dt, paths[p.path][1][-1])
	for b in berths:
		var cargo: bool = b.kind == "cargo"
		if cargo:
			_crane(b, dt)
		match b.phase:
			"away":
				b.wait -= dt
				if cargo and b.job.is_empty() and b.n < ROWS:
					# yesterday's arrivals become tomorrow's departures
					if b["in"][b.n] != null and b["out"][b.n] == null:
						_haul(b, "in", b.n, "out", b.n)
					b.n += 1
				elif b.wait <= 0 and channel < 0 and (not cargo or b.n >= ROWS and b.job.is_empty()):
					channel = b.i
					b.phase = "arrive"
					b.s = 0.0
					b.v = 130.0
					_stock(b)
			"arrive":
				var left: float = paths["in%d" % b.i][1][-1] - float(b.s)
				b.v = clampf(sqrt(2 * 16.0 * maxf(0, left)), 5, 130)
				b.s += b.v * dt
				if b.s >= paths["in%d" % b.i][1][-1]:
					b.s = paths["in%d" % b.i][1][-1]
					b.v = 0.0
					b.n = 0
					b.wait = 9.0
					b.phase = "unload"
					channel = -1
			"unload":
				if not cargo:
					b.wait -= dt
					if b.wait <= 0:
						b.phase = "load"
						b.wait = 9.0
				elif b.job.is_empty():
					if b.n < ROWS:
						_haul(b, "hold", b.n, "in", b.n)
						b.n += 1
					else:
						b.phase = "load"
						b.n = 0
			"load":
				if not cargo:
					b.wait -= dt
				elif b.job.is_empty() and b.n < ROWS:
					_haul(b, "out", b.n, "hold", b.n)
					b.n += 1
					b.wait = 2.0
				elif b.job.is_empty():
					b.wait -= dt
				if b.wait <= 0 and channel < 0 and (not cargo or b.n >= ROWS and b.job.is_empty()):
					channel = b.i
					b.phase = "leave"
					b.s = 0.0
					b.v = 0.0
			"leave":
				# back out and round, stop, then ahead and away
				var back: float = paths["back%d" % b.i][1][-1]
				var want: float
				if b.s < back:
					want = clampf(sqrt(2 * 14.0 * (back - b.s)), 6, 62)
				else:
					want = 140.0
					if b.s < back + 1.0:
						b.v = 0.0
						b.s = back + 1.0
				b.v = move_toward(b.v, want, 16 * dt)
				b.s += b.v * dt
				if channel == b.i and b.s > back + paths["out%d" % b.i][1][-1] * .45:
					channel = -1
				if b.s > back + paths["out%d" % b.i][1][-1]:
					b.phase = "away"
					b.n = 0
					b.wait = seed_rng().randf_range(4, 16)

## [where, which way it points, is it pushing forwards]
static func pose(b: Dictionary) -> Array:
	match b.phase:
		"arrive":
			return on(paths["in%d" % b.i], b.s) + [true]
		"leave":
			var back: Array = paths["back%d" % b.i]
			if b.s < back[1][-1]:
				var q := on(back, b.s)
				return [q[0], q[1] + PI, false]
			return on(paths["out%d" % b.i], b.s - back[1][-1]) + [true]
	return [Vector2(b.x, DOCK), PI / 2, false]

## Where every ship is now, and how far it reaches: [middle, half its length]
static func hulls() -> Array:
	var l := passing.map(func(p): return [on(paths[p.path], p.s)[0], 26.0 if p.kind == "boat" else half(p.kind).x])
	for b in berths:
		if b.phase != "away":
			l.append([pose(b)[0], half(b.kind).x])
	return l

## Where box k stands: on the pier in two rows, or in the hold three across and four along.
static func spot(b: Dictionary, where: String, k: int) -> Vector2:
	match where:
		"out": return Vector2(b.pad + 16, END + 34 + k * 38)
		"in": return Vector2(b.pad + 44, END + 34 + k * 38)
	return Vector2(b.x, DOCK) + hold_at(k).rotated(PI / 2)

static func hold_at(k: int) -> Vector2:
	return Vector2(-150 + 80 + int(k / 3) * 37, (k % 3 - 1) * 26)

static func _haul(b: Dictionary, a: String, i: int, z: String, j: int) -> void:
	b.job = {"a": a, "i": i, "z": z, "j": j, "step": 0}

static func _crane(b: Dictionary, dt: float) -> void:
	var j: Dictionary = b.job
	if j.is_empty():
		return
	var to := spot(b, j.a, j.i) if j.step < 2 else spot(b, j.z, j.j)
	match int(j.step):
		0, 2:
			b.low = move_toward(b.low, 0, dt * 2.4)
			if b.low > .3:
				return
			b.cy = move_toward(b.cy, to.y, 150 * dt)
			b.tx = move_toward(b.tx, to.x, 110 * dt)
			if absf(b.cy - to.y) < .5 and absf(b.tx - to.x) < .5:
				j.step += 1
		1, 3:
			b.low = move_toward(b.low, 1, dt * 2.4)
			if b.low >= 1:
				if j.step == 1:
					b.box = b[j.a][j.i]
					b[j.a][j.i] = null
					j.step = 2
				else:
					b[j.z][j.j] = b.box
					b.box = null
					b.job = {}

# ------------------------------------------------------------------ what you see

## Piers, rails and paint: drawn once.
func _draw() -> void:
	for i in 3:
		var x: float = PIERS[i]
		for y in range(int(END) + 26, int(QUAY), 26):
			draw_line(Vector2(x, y), Vector2(x + 165, y), Color(0, 0, 0, .30), 2)
		draw_polyline(PackedVector2Array([Vector2(x, QUAY), Vector2(x, END), Vector2(x + 250, END), Vector2(x + 250, QUAY)]), Color(City.TEAL, .45), 2.5)
		Art.text(self, G.disp, Vector2(x + 82, 8330), ["22", "80", "443"][i], 60, Color(City.TEAL, .28), 1)
		for y in range(int(END) + 40, int(QUAY) - 20, 80):
			for q in [x + 5, x + 245]:
				draw_circle(Vector2(q, y), 5, Color(.11, .13, .18))
				draw_arc(Vector2(q, y), 5, 0, TAU, 12, Color(City.GOLD, .5), 1.5, true)
		# the crane's side: rails and a painted slot for every box, behind a fence of light
		var a := Rect2(x + 165, END, 85, 510)
		draw_rect(a, Color(.034, .038, .054))
		draw_polyline(PackedVector2Array([a.position + Vector2(1, 0), Vector2(a.position.x + 1, a.end.y), a.end]), Color(City.GOLD, .55), 3)
		for y in range(int(a.position.y), int(a.end.y), 24):
			draw_line(Vector2(a.position.x - 7, y + 10), Vector2(a.position.x + 1, y), Color(City.GOLD, .30), 3)
		for q in [a.position.x + 2.0, a.end.x - 12.0]:
			draw_line(Vector2(q, a.position.y + 6), Vector2(q, a.end.y - 6), Color(.45, .52, .66, .5), 2)
		for w in ["in", "out"]:
			for k in ROWS:
				var p := spot(berths[i], w, k)
				draw_rect(Rect2(p - Vector2(13, 18), Vector2(26, 36)), Color(1, 1, 1, .07), false, 1)

func _draw_deck() -> void:
	for p in passing:
		var q := on(paths[p.path], p.s)
		if world.on_screen(q[0], 420):
			if p.kind == "boat":
				deck.draw_set_transform(q[0], q[1])
				deck.draw_colored_polygon(PackedVector2Array([Vector2(26, 0), Vector2(10, -11), Vector2(-24, -9), Vector2(-24, 9), Vector2(10, 11)]), Color(.07, .08, .11))
				for s in [-1.0, 1.0]:
					deck.draw_line(Vector2(-10, s * 8), Vector2(-90, s * 26), Color(.6, .95, 1, .14), 3)
				deck.draw_circle(Vector2(-6, 0), 4, Color(City.GOLD, .9))
				Art.halo(deck, Vector2(-6, 0), 50, Color(City.GOLD, .25))
			else:
				_ship(deck, q[0], q[1], p, p.v, true)
	deck.draw_set_transform(Vector2.ZERO)
	for b in berths:
		if b.phase != "away":
			var q := pose(b)
			if world.on_screen(q[0], 420):
				_ship(deck, q[0], q[1], b, b.v, q[2])
			deck.draw_set_transform(Vector2.ZERO)
			if b.phase in ["unload", "load"]:
				_ropes(b)
		for w in ["in", "out"]:
			for k in ROWS:
				if b[w][k] != null and world.on_screen(spot(b, w, k), 40):
					_box(deck, spot(b, w, k), b[w][k])

static func _box(ci: CanvasItem, p: Vector2, c: Color, f := 1.0) -> void:
	var r := Rect2(p - Vector2(11.5, 17), Vector2(23, 34))
	ci.draw_rect(Rect2(r.position + Vector2(4, 4), r.size), Color(0, 0, 0, .4 * f))
	ci.draw_rect(r, Color(c.r * .30, c.g * .30, c.b * .30, f))
	for i in 3:
		ci.draw_line(r.position + Vector2(3, 8.5 + i * 8.5), r.position + Vector2(20, 8.5 + i * 8.5), Color(c, .25 * f), 1)
	ci.draw_rect(r, Color(c, .8 * f), false, 1.5)

func _ropes(b: Dictionary) -> void:
	var h := half(b.kind)
	var s := -1.0 if b.kind == "cargo" else 1.0
	for y in [-h.x * .62, h.x * .80]:
		var a := Vector2(b.x + s * h.y, DOCK + y)
		deck.draw_line(a, a + Vector2(s * (22 if b.kind == "cargo" else 20), 14 * signf(y)), Color(.8, .85, .95, .5), 1.5, true)

static func _ship(ci: CanvasItem, p: Vector2, ang: float, b: Dictionary, v: float, ahead: bool) -> void:
	var cargo: bool = b.kind == "cargo"
	var h := half(b.kind)
	var l := h.x
	var w := h.y
	ci.draw_set_transform(p, ang)
	if v > 12 and ahead:
		# wake: lines of foam opening out behind the bow, and churned water astern
		var f := clampf((v - 12) / 60, 0, 1)
		for s in [-1.0, 1.0]:
			for i in 3:
				var k := i * 26.0
				ci.draw_line(Vector2(l - 34 - k, s * (w * .5 + i * 9)), Vector2(-l - 150 * f - k, s * (w + 56 + i * 12)), Color(.6, .95, 1, (.17 - i * .045) * f), 3)
		ci.draw_primitive(PackedVector2Array([Vector2(-l + 4, -w * .7), Vector2(-l - 200 * f, -w * .35), Vector2(-l - 200 * f, w * .35), Vector2(-l + 4, w * .7)]),
			PackedColorArray([Color(.6, .95, 1, .20 * f), Color(.6, .95, 1, 0), Color(.6, .95, 1, 0), Color(.6, .95, 1, .20 * f)]), PackedVector2Array())
	elif v > 4:
		# engines astern: the water boils along both sides
		for s in [-1.0, 1.0]:
			ci.draw_line(Vector2(-l + 10, s * (w + 5)), Vector2(l * .3, s * (w + 9)), Color(.6, .95, 1, .16), 6)
	var hull := PackedVector2Array([Vector2(-l, -w * .8), Vector2(-l + 14, -w), Vector2(l - 58, -w), Vector2(l - 18, -w * .52), Vector2(l, 0), Vector2(l - 18, w * .52), Vector2(l - 58, w), Vector2(-l + 14, w), Vector2(-l, w * .8)])
	var col: Color = b.col
	Art.halo(ci, Vector2.ZERO, l * 1.6, Color(col, .15))
	ci.draw_colored_polygon(hull, Color(.045, .056, .084))
	ci.draw_polyline(Art.closed(hull), Color(col, .9), 2.5, true)
	if cargo:
		for k in ROWS:
			var r := Rect2(hold_at(k) - Vector2(17, 11.5), Vector2(34, 23))
			ci.draw_rect(r, Color(1, 1, 1, .08), false, 1)
			if b.hold[k] != null:
				var q: Color = b.hold[k]
				ci.draw_rect(r, Color(q.r * .30, q.g * .30, q.b * .30))
				ci.draw_rect(r, Color(q, .75), false, 1.5)
		ci.draw_rect(Rect2(-l + 14, -w + 9, 34, w * 2 - 18), Color(.09, .11, .15))
		ci.draw_rect(Rect2(-l + 39, -w + 13, 6, w * 2 - 26), Color(1, .9, .62, .85))
	else:
		ci.draw_rect(Rect2(-l + 20, -w + 9, l * 2 - 84, w * 2 - 18), Color(.085, .105, .15))
		for i in 11:
			for s in [-1.0, 1.0]:
				ci.draw_rect(Rect2(-l + 27 + i * 13, s * (w - 14) - 3, 8, 6), Color(1, .88, .6, .85))
		ci.draw_rect(Rect2(l - 72, -w + 13, 8, w * 2 - 26), Color(.65, .88, 1, .8))
	# red to port, green to starboard, white at the stern
	ci.draw_circle(Vector2(l - 56, -w), 4, Color(1, .2, .25))
	ci.draw_circle(Vector2(l - 56, w), 4, Color(.25, 1, .5))
	ci.draw_circle(Vector2(-l + 6, 0), 4, Color(1, 1, .9))

## Where a point z above the ground appears, leaning like the buildings do.
func up(p: Vector2, z: float) -> Vector2:
	return p + (p - world.cam.position) * z * Traffic.K

func _draw_cranes() -> void:
	var c := City.GOLD
	for b in berths:
		if b.kind != "cargo" or not world.on_screen(Vector2(b.x - 40, b.cy), 260):
			continue
		var y: float = b.cy
		var x0: float = b.pad + 2
		var x1: float = b.pad + 73
		var x2: float = b.x + 52
		Art.halo(cranes, Vector2(b.tx, y), 130, Color(1, .86, .6, .20))
		# four legs on the rails, two beams out over the ship
		for s in [-19.0, 19.0]:
			for x in [x0, x1]:
				cranes.draw_line(Vector2(x, y + s), up(Vector2(x, y + s), LIFT), Color(.20, .19, .16), 7)
				cranes.draw_line(Vector2(x, y + s), up(Vector2(x, y + s), LIFT), Color(c, .55), 1.5, true)
		var hook := Vector2(b.tx, y)
		var z: float = lerpf(66, 4, b.low)
		cranes.draw_rect(Rect2(hook - Vector2(9, 14), Vector2(22, 32)), Color(0, 0, 0, .22))
		for s in [-9.0, 9.0]:
			cranes.draw_line(up(hook + Vector2(s, 0), LIFT), up(hook + Vector2(s, 0), z), Color(.8, .86, 1, .6), 1.3, true)
		if b.box != null:
			_box(cranes, up(hook, z), b.box)
		else:
			cranes.draw_rect(Rect2(up(hook, z) - Vector2(11, 4), Vector2(22, 8)), Color(.75, .7, .5))
		for s in [-19.0, 19.0]:
			var p := up(Vector2(x0 - 4, y + s), LIFT)
			var q := up(Vector2(x2, y + s), LIFT)
			cranes.draw_line(p, q, Color(.13, .13, .13), 9)
			cranes.draw_line(p, q, Color(c, .9), 2, true)
		for x in [x0 - 4, x1, x2]:
			cranes.draw_line(up(Vector2(x, y - 19), LIFT), up(Vector2(x, y + 19), LIFT), Color(c, .8), 3, true)
		# the trolley, with its little cabin
		var tr := up(hook, LIFT)
		cranes.draw_rect(Rect2(tr - Vector2(12, 21), Vector2(24, 42)), Color(.10, .11, .14))
		cranes.draw_rect(Rect2(tr - Vector2(12, 21), Vector2(24, 42)), Color(c, .8), false, 1.5)
		cranes.draw_rect(Rect2(tr - Vector2(7, 6), Vector2(14, 12)), Color(1, .92, .7, .85))
		for q in [Vector2(x2, y - 19), Vector2(x2, y + 19)]:
			cranes.draw_circle(up(q, LIFT), 3.5, Color(1, .25, .3, .5 + .5 * sin(t * 3)))

