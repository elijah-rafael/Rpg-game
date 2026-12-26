class_name Port
extends Node2D
## Everything that floats. Cargo ships come in off the ocean, through the Bottleneck and across the Buffer, tie up at
## the Docks, swap a part of their boxes, back out and sail away. There are two docks with a berth on each side, and at
## least two of the four are always taken. A crane that has no ship to work on tidies its yard. Others just pass by.

const QUAY := 8420.0             # where the land stops; the piers run north from here
const END := 7680.0              # and where the piers stop
const DOCK := 7910.0             # the middle of a ship at its berth
const LINE := 7480.0             # the channel along the ends of the piers
const PIERS := [6480.0, 8960.0]
const WIDE := 370.0              # how wide a pier is
const STRIP := 105.0             # what the cranes need of it, on each side
const LONG := 510.0              # and how far along it
const YARD := 36                 # places for a box beside each berth: twelve rows of three
const HOLD := 36                 # and on a ship: nine rows of four
const SWAP := 12                 # how many boxes a ship leaves here, and takes along
const LEAST := 2                 # how many ships there are always
const PAL := [City.ORANGE, City.TEAL, City.BLUE, City.ROSE, City.GOLD, City.VIOLET]
const HULLS := [City.ORANGE, City.CYAN, City.TEAL, City.ROSE, City.GOLD, City.BLUE]
const LIFT := 96.0               # height of a crane's beam
## Where the lanes of the ocean cross the way in and out: [from, to] down the map.
const CROSSING := [6080.0, 7180.0]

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
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var pier: float = PIERS[i / 2]
		var edge := pier + (WIDE if side > 0 else 0.0)
		var x := edge + side * (22 + half("cargo").y)
		# walk: where the people's part of the pier ends and the crane's begins
		var b := {"i": i, "kind": "cargo", "side": side, "x": x, "walk": edge - side * STRIP, "phase": "away", "wait": 0.0, "s": 0.0, "v": 0.0, "n": 0,
			"yard": [], "hold": [], "col": HULLS[i], "cy": 7800.0 + i * 60, "tx": edge - side * 60, "low": 0.0, "job": {}, "box": null, "rest": 1.0}
		for k in YARD:
			b.yard.append(null)
		for k in HOLD:
			b.hold.append(null)
		for k in 21:
			b.yard[_any(b.yard, false)] = {"c": pick(r), "due": true}
		_stock(b)
		berths.append(b)
		var way := [Vector2(18800, 6460), Vector2(15000, 6460), Vector2(11800, 6560), Vector2(10500, 7100)]
		if side > 0:
			# the pier is on the side the bow swings to, so it comes in at a slant and has little left to turn
			if i == 1:
				way.append_array([Vector2(10000, LINE), Vector2(8150, LINE), Vector2(x + 330, 7060)])
			else:
				way.append(Vector2(x + 340, 7010))
			way.append_array([Vector2(x, 7420), Vector2(x, DOCK)])
			paths["in%d" % i] = curve(way, 130)
			# out backwards with the stern to the west, then straight ahead to the east
			paths["back%d" % i] = curve([Vector2(x, DOCK), Vector2(x, LINE + 20), Vector2(x - 330, LINE + 20)], 200)
			paths["out%d" % i] = curve([Vector2(x - 330, LINE + 20), Vector2(9900, LINE + 20), Vector2(10600, 7230), Vector2(12000, 6860), Vector2(15000, 6800), Vector2(18800, 6800)], 260)
		else:
			paths["in%d" % i] = curve(way + [Vector2(10000, LINE), Vector2(x, LINE), Vector2(x, DOCK)], 210)
			# the pier is in the way of the bow: out the way it came, stern to the north, and round to the east
			var y := x + 850
			paths["back%d" % i] = curve([Vector2(x, DOCK), Vector2(x, LINE), Vector2(y, LINE), Vector2(y, 7030)], 210)
			paths["out%d" % i] = curve([Vector2(y, 7030), Vector2(y, LINE + 20 if i == 0 else 7380), Vector2(9900 if i == 0 else 10300, LINE + 20 if i == 0 else 7300), Vector2(10600, 7230), Vector2(12000, 6860), Vector2(15000, 6800), Vector2(18800, 6800)], 260)
	passing = []
	paths["sea1"] = curve([Vector2(16790, -1500), Vector2(16790, 14700)], 10)
	paths["sea2"] = curve([Vector2(17130, 14700), Vector2(17130, -1500)], 10)
	paths["ferry"] = curve([Vector2(6550, 5420), Vector2(9500, 5420), Vector2(9500, 6350), Vector2(9230, 6350), Vector2(9230, 5580), Vector2(6420, 5580), Vector2(6420, 6900), Vector2(6120, 6900), Vector2(6120, 5420), Vector2(6550, 5420)], 130)
	paths["skiff1"] = curve([Vector2(18000, 6330), Vector2(12000, 6330), Vector2(11000, 6000), Vector2(10150, 5500), Vector2(10400, 6150), Vector2(11500, 6390), Vector2(12200, 6400), Vector2(12420, 6640), Vector2(14000, 6630), Vector2(18000, 6630)], 150)
	for q in [["sea1", 46.0, "cargo", 3], ["sea2", 40.0, "ferry", 2], ["ferry", 58.0, "ferry", 1], ["skiff1", 74.0, "boat", 6]]:
		for j in q[3]:
			var h := []
			for k in HOLD:
				h.append(pick(r))
			passing.append({"path": q[0], "v": q[1], "now": q[1], "kind": q[2], "s": paths[q[0]][1][-1] * (j + .3) / q[3], "hold": h, "col": HULLS[(passing.size() * 5 + 1) % 6]})
	# three are in already, at different stages of their work
	for i in 3:
		_tie_up(berths[[0, 3, 1][i]])
		berths[[0, 3, 1][i]].n = i * 8
	for i in 2500:
		step(.1)

static var _r: RandomNumberGenerator
static func seed_rng() -> RandomNumberGenerator:
	if _r == null:
		_r = RandomNumberGenerator.new()
	return _r

static func pick(r: RandomNumberGenerator) -> Color:
	return PAL[r.randi() % PAL.size()]

## Any place in a row of them that is taken, or that isn't. -1 if there is none.
static func _any(l: Array, taken: bool) -> int:
	var at := seed_rng().randi() % l.size()
	for k in l.size():
		var q := (at + k * 7) % l.size() if l.size() % 7 else (at + k) % l.size()
		if (l[q] != null) == taken:
			return q
	return -1

## A ship from far away, nearly full.
static func _stock(b: Dictionary) -> void:
	var r := seed_rng()
	b.col = HULLS[r.randi() % HULLS.size()]
	for k in HOLD:
		b.hold[k] = null if r.randf() < .1 else pick(r)

static func _tie_up(b: Dictionary) -> void:
	b.v = 0.0
	b.n = 0
	b.wait = 5.0
	b.phase = "work"
	for q in b.yard:
		if q != null:
			q.due = true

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
	return Vector2(230, 62) if kind == "cargo" else Vector2(118, 32)

static func moored(b: Dictionary) -> bool:
	return b.phase in ["work", "ready"]

## Is a ship on its way across the lanes of the ocean, or will it be soon?
static func _crossing() -> bool:
	return berths.any(func(b): return b.phase == "arrive" and pose(b)[0].x > 16300 or b.phase == "leave" and pose(b)[0].x > 11200)

static func _in_the_way(p: Dictionary) -> bool:
	return p.path in ["sea1", "sea2"] and absf(on(paths[p.path], p.s)[0].y - (CROSSING[0] + CROSSING[1]) / 2) < (CROSSING[1] - CROSSING[0]) / 2 + half(p.kind).x

## The ones that pass by give way to the ones that come in and go out.
static func _held_up(p: Dictionary, crossing: bool) -> bool:
	if p.path in ["sea1", "sea2"]:
		if not crossing or _in_the_way(p):
			return false
		var next := {"path": p.path, "kind": p.kind, "s": p.s + 60}
		return _in_the_way(next)
	if p.kind == "boat":
		for b in berths:
			if b.phase in ["arrive", "leave"] and _cuts(p, pose(b), half("cargo"), 1000):
				return true
		for o in passing:
			if o.path in ["sea1", "sea2"] and _cuts(p, on(paths[o.path], o.s), half(o.kind), 240):
				return true
	return false

## Would this boat get in the way of a ship at `q` in a moment? If it is already there, it had better go on.
static func _cuts(p: Dictionary, q: Array, h: Vector2, ahead: float) -> bool:
	for k in [0, 40, 90, 140]:
		var o: Vector2 = (on(paths[p.path], p.s + k)[0] - q[0]).rotated(-q[1])
		if o.x > -h.x - 40 and o.x < h.x + ahead and absf(o.y) < h.y + 34:
			return k > 0
	return false

static func step(dt: float) -> void:
	var crossing := _crossing()
	for p in passing:
		p.now = move_toward(p.now, 0.0 if _held_up(p, crossing) else p.v, 30 * dt)
		p.s = fposmod(p.s + p.now * dt, paths[p.path][1][-1])
	for b in berths:
		_crane(b, dt)
		b.wait -= dt
		match b.phase:
			"away":
				if b.wait <= 0 and channel < 0 and not crossing and not passing.any(_in_the_way):
					channel = b.i
					b.phase = "arrive"
					b.s = 0.0
					b.v = 130.0
					_stock(b)
			"arrive":
				var all: float = paths["in%d" % b.i][1][-1]
				b.v = clampf(sqrt(2 * 16.0 * maxf(0, all - b.s)), 5, 130)
				b.s += b.v * dt
				if b.s >= all:
					b.s = all
					_tie_up(b)
					channel = -1
			"work":
				# first one off, then one on, until as many have been swapped as there should be
				if b.wait <= 0 and b.job.is_empty():
					if b.n >= SWAP * 2:
						b.phase = "ready"
						b.wait = 60.0
					else:
						_swap(b)
						b.n += 1
			"ready":
				if b.wait <= 0 and channel < 0 and b.box == null and berths.filter(moored).size() > LEAST:
					channel = b.i
					b.phase = "leave"
					b.job = {}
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

## Where box k stands: in the yard three across and twelve along, or in the hold four across and nine along.
static func spot(b: Dictionary, where: String, k: int) -> Vector2:
	if where == "yard":
		return Vector2(b.walk + b.side * (20 + (k % 3) * 30), END + 34 + int(k / 3) * 39)
	return Vector2(b.x, DOCK) + hold_at(k).rotated(PI / 2)

static func hold_at(k: int) -> Vector2:
	return Vector2(-half("cargo").x + 80 + int(k / 4) * 37, (k % 4 - 1.5) * 26)

static func _haul(b: Dictionary, a: String, i: int, z: String, j: int) -> void:
	b.job = {"a": a, "i": i, "z": z, "j": j, "step": 0}

## The next box of a ship: off it, or one of those that were waiting for it.
static func _swap(b: Dictionary) -> void:
	if b.n % 2 == 0:
		var from := _any(b.hold, true)
		var to := _any(b.yard, false)
		if from >= 0 and to >= 0:
			_haul(b, "hold", from, "yard", to)
		return
	var due := []
	for k in YARD:
		if b.yard[k] != null and b.yard[k].due:
			due.append(k)
	var gap := _any(b.hold, false)
	if due.size() and gap >= 0:
		_haul(b, "yard", due[seed_rng().randi() % due.size()], "hold", gap)

static func _crane(b: Dictionary, dt: float) -> void:
	var j: Dictionary = b.job
	if j.is_empty():
		b.low = move_toward(b.low, 0, dt * 2.4)
		b.rest -= dt
		if b.rest <= 0 and b.phase != "work":
			# nothing to load: some other box would look better over there
			b.rest = seed_rng().randf_range(1, 5)
			_haul(b, "yard", _any(b.yard, true), "yard", _any(b.yard, false))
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
					var q = b[j.a][j.i]
					b.box = q if j.a == "yard" else {"c": q, "due": false}
					b[j.a][j.i] = null
					j.step = 2
				else:
					b[j.z][j.j] = b.box if j.z == "yard" else b.box.c
					b.box = null
					b.job = {}

# ------------------------------------------------------------------ what you see

## Piers, rails and paint: drawn once.
func _draw() -> void:
	for i in 2:
		var x: float = PIERS[i]
		for y in range(int(END) + 26, int(QUAY), 26):
			draw_line(Vector2(x, y), Vector2(x + WIDE, y), Color(0, 0, 0, .30), 2)
		draw_polyline(PackedVector2Array([Vector2(x, QUAY), Vector2(x, END), Vector2(x + WIDE, END), Vector2(x + WIDE, QUAY)]), Color(City.TEAL, .45), 2.5)
		Art.text(self, G.disp, Vector2(x + WIDE / 2, 8330), ["80", "443"][i], 60, Color(City.TEAL, .28), 1)
		for y in range(int(END) + 40, int(QUAY) - 20, 80):
			for q in [x + 5, x + WIDE - 5]:
				draw_circle(Vector2(q, y), 5, Color(.11, .13, .18))
				draw_arc(Vector2(q, y), 5, 0, TAU, 12, Color(City.GOLD, .5), 1.5, true)
	Art.text(self, G.disp, Vector2(7900, 8474), "KERNEL FERRY", 22, Color(City.ICE, .5), 1)
	for b in berths:
		# the crane's side: rails and a painted slot for every box, behind a fence of light
		var w: float = b.walk
		var s: float = b.side
		var far := w + s * STRIP
		draw_rect(Rect2(minf(w, far), END, STRIP, LONG), Color(.034, .038, .054))
		draw_polyline(PackedVector2Array([Vector2(w + s, END), Vector2(w + s, END + LONG), Vector2(far, END + LONG)]), Color(City.GOLD, .55), 3)
		for y in range(int(END), int(END + LONG), 24):
			draw_line(Vector2(w - s * 7, y + 10), Vector2(w + s, y), Color(City.GOLD, .30), 3)
		for q in [w + s * 3, far - s * 6]:
			draw_line(Vector2(q, END + 6), Vector2(q, END + LONG - 6), Color(.45, .52, .66, .5), 2)
		for k in YARD:
			draw_rect(Rect2(spot(b, "yard", k) - Vector2(13, 18), Vector2(26, 36)), Color(1, 1, 1, .07), false, 1)

func _draw_deck() -> void:
	for p in passing:
		var q := on(paths[p.path], p.s)
		if world.on_screen(q[0], 420):
			if p.kind == "boat":
				_boat(q[0], q[1], p.now > 5)
			else:
				_ship(deck, q[0], q[1], p, p.now, true)
	# the ferry to the Kernel, and HELMSMAN's own on the last night, wherever they took you last
	var there := City.on_isle(world.player.position)
	if G.cond("from:crossing"):
		_boat(Vector2(8284, 7310) if there and G.flags.has("crossed") else Vector2(7600, 8392), -PI / 2 if there and G.flags.has("crossed") else 0.0, false)
	if not G.flags.has("crossed"):
		_boat(Vector2(8284, 7310) if there else Vector2(7770, 8392), -PI / 2 if there else 0.0, false)
	deck.draw_set_transform(Vector2.ZERO)
	for b in berths:
		if b.phase != "away":
			var q := pose(b)
			if world.on_screen(q[0], 420):
				_ship(deck, q[0], q[1], b, b.v, q[2])
			deck.draw_set_transform(Vector2.ZERO)
			if moored(b):
				_ropes(b)
		for k in YARD:
			if b.yard[k] != null and world.on_screen(spot(b, "yard", k), 40):
				_box(deck, spot(b, "yard", k), b.yard[k].c)

func _boat(p: Vector2, a: float, wake: bool) -> void:
	deck.draw_set_transform(p, a)
	var hull := PackedVector2Array([Vector2(26, 0), Vector2(10, -11), Vector2(-24, -9), Vector2(-24, 9), Vector2(10, 11)])
	deck.draw_colored_polygon(hull, Color(.07, .08, .11))
	deck.draw_polyline(Art.closed(hull), Color(City.GOLD, .5), 1.5, true)
	if wake:
		for s in [-1.0, 1.0]:
			deck.draw_line(Vector2(-10, s * 8), Vector2(-90, s * 26), Color(.6, .95, 1, .14), 3)
	deck.draw_circle(Vector2(-6, 0), 4, Color(City.GOLD, .9))
	Art.halo(deck, Vector2(-6, 0), 50, Color(City.GOLD, .25))

static func _box(ci: CanvasItem, p: Vector2, c: Color, f := 1.0) -> void:
	var r := Rect2(p - Vector2(11.5, 17), Vector2(23, 34))
	ci.draw_rect(Rect2(r.position + Vector2(4, 4), r.size), Color(0, 0, 0, .4 * f))
	ci.draw_rect(r, Color(c.r * .30, c.g * .30, c.b * .30, f))
	for i in 3:
		ci.draw_line(r.position + Vector2(3, 8.5 + i * 8.5), r.position + Vector2(20, 8.5 + i * 8.5), Color(c, .25 * f), 1)
	ci.draw_rect(r, Color(c, .8 * f), false, 1.5)

func _ropes(b: Dictionary) -> void:
	var h := half(b.kind)
	for y in [-h.x * .62, h.x * .70]:
		var a := Vector2(b.x - b.side * h.y, DOCK + y)
		deck.draw_line(a, a + Vector2(-b.side * 27, 14 * signf(y)), Color(.8, .85, .95, .5), 1.5, true)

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
		for k in HOLD:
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
		if not world.on_screen(Vector2(b.x, b.cy), 320):
			continue
		var y: float = b.cy
		var g: float = b.side
		var x0: float = b.walk + g * 3
		var x1: float = b.walk + g * (STRIP - 6)
		var x2: float = b.x + g * (half("cargo").y + 10)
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
			_box(cranes, up(hook, z), b.box.c)
		else:
			cranes.draw_rect(Rect2(up(hook, z) - Vector2(11, 4), Vector2(22, 8)), Color(.75, .7, .5))
		for s in [-19.0, 19.0]:
			var p := up(Vector2(x0 - g * 4, y + s), LIFT)
			var q := up(Vector2(x2, y + s), LIFT)
			cranes.draw_line(p, q, Color(.13, .13, .13), 9)
			cranes.draw_line(p, q, Color(c, .9), 2, true)
		for x in [x0 - g * 4, x1, x2]:
			cranes.draw_line(up(Vector2(x, y - 19), LIFT), up(Vector2(x, y + 19), LIFT), Color(c, .8), 3, true)
		# the trolley, with its little cabin
		var tr := up(hook, LIFT)
		cranes.draw_rect(Rect2(tr - Vector2(12, 21), Vector2(24, 42)), Color(.10, .11, .14))
		cranes.draw_rect(Rect2(tr - Vector2(12, 21), Vector2(24, 42)), Color(c, .8), false, 1.5)
		cranes.draw_rect(Rect2(tr - Vector2(7, 6), Vector2(14, 12)), Color(1, .92, .7, .85))
		for q in [Vector2(x2, y - 19), Vector2(x2, y + 19)]:
			cranes.draw_circle(up(q, LIFT), 3.5, Color(1, .25, .3, .5 + .5 * sin(t * 3)))

