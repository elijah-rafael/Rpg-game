class_name Crowd
extends Node2D
## People on the pavements near the hero, and what they say. The same few dozen walk on whichever streets are close by:
## many where a lot is going on, hardly anybody where there isn't. Some sit or stand about (City.d.loaf). What they say is in data/barks.txt.

var world
var peds: Array = []
var t := 0.0
var saying := {}                 # {p: who (has pos and c), l: the lines, t: how long still, all: how long in all}
var say_cd := 1.5
var spoke: Array = []            # who spoke last, so that it isn't always the same one

## Places inside a sector where people talk about something else as well: [kind, middle, how far]
const SPOTS := [["market", Vector2(3220, 7630), 480], ["market", Vector2(13070, 10465), 460], ["park", Vector2(4160, 5200), 420], ["park", Vector2(1270, 1210), 360],
	["park", Vector2(12780, 1810), 460], ["park", Vector2(13300, 5390), 900], ["park", Vector2(8200, 2220), 3000]]
## Everything said lately, oldest first. Nothing is said again before most of the rest has been.
static var said: Array = []

const MANY := 78
var rng := RandomNumberGenerator.new()
var lines: Array = []            # everything people walk on: [points, how far from its middle: least, most, length, kind]
var near: Array = []             # the ones close by
var near_t := 0.0
var many := MANY                 # how many are about here
var sitting: Array = []          # those who stay put, near enough to be seen

func _ready() -> void:
	rng.seed = 31337
	for r in City.d.roads:
		lines.append([r[1], r[2] / 2 - 13, r[2] / 2 + 8, _len(r[1]), ""])
	for w in City.d.walks:
		lines.append([w[0], 0.0, w[1] / 2, _len(w[0]), w[2]])
	for r in City.d.outer:
		lines.append([r[0], r[1] / 2 - 13, r[1] / 2 + 10, minf(760, _len(r[0])), "outer"])
	for i in MANY:
		peds.append({"shape": "circle", "c": Color.WHITE, "r": 12.0, "wait": 0.0, "ph": rng.randf() * 9, "pos": Vector2(-9999, -9999), "v": 30.0, "s": 0.0, "p": null, "kind": ""})

## How much is going on at a place, 0 to 1 (CityDef.LIFE and PLACES).
static func life(p: Vector2) -> float:
	var v: float = City.d.life[0].get(City.sector(p), .3)
	var most := 0.0
	var least := 0.0
	for q in City.d.life[1]:
		var d: float = p.distance_to(Vector2(q[0], q[1])) / q[2]
		if d < 1:
			var k: float = q[3] * minf(1, 1.6 * (1 - d))
			most = maxf(most, k)
			least = minf(least, k)
	return clampf(v + most + least, .04, 1)

func _look_round() -> void:
	var c: Vector2 = world.cam.position
	var here := Rect2(c - Vector2(1100, 1500), Vector2(2200, 3000))
	near.clear()
	for l in lines:
		for i in l[0].size() - 1:
			if here.intersects(Rect2(l[0][i], Vector2.ZERO).expand(l[0][i + 1]).grow(1)):
				near.append(l)
				if l[4] == "prom":
					near.append(l)          # that's where they all want to be
				break
	# nobody walks past the opening scene: they come back into the streets when it is done
	many = 0 if world.in_alley() else int(lerpf(6, MANY, life(c)))
	sitting.clear()
	for i in City.d.loaf.size():
		if here.has_point(City.d.loaf[i][0]):
			sitting.append(i)

## Puts somebody on a street near the hero, but out of sight unless everything is only just being set up.
func _spawn(p: Dictionary, first: bool) -> void:
	var c: Vector2 = world.cam.position
	if near.is_empty():
		return
	for tries in 20:
		var l: Array = near[rng.randi() % near.size()]
		var s := rng.randf_range(80, maxf(81, l[3] - 80)) if l[4] != "outer" else 70 + 560 * rng.randf() * rng.randf()
		var a := at(l[0], s)
		if absf(a[0].x - c.x) > 1100 or absf(a[0].y - c.y) > 1500 or (not first and world.on_screen(a[0], 90)):
			continue
		# on the far side of the motorway there is always somebody about
		if rng.randf() > (.6 if l[4] == "outer" else (life(a[0]) + .1) * minf(1, l[3] / 1400)):
			continue
		var sec: String = City.sector(a[0])
		if sec == "5":
			continue                         # nobody goes for a walk round the Kernel
		var rich: bool = sec in ["1", "3"]
		p.p = l[0]
		p.kind = l[4]
		p.len = l[3]
		p.s = s
		p.v = rng.randf_range(26, 58) * (1 if rng.randf() < .5 else -1) * (.65 if l[4] in ["prom", "shore"] else 1.0)
		p.o = rng.randf_range(l[1], l[2]) * (1 if rng.randf() < .5 else -1)
		if l[4] == "prom":
			p.o = clampf(p.o, -36, 32)      # between the benches and the tables
		p.shape = ["circle", "tri", "square", "hex", "pent", "diamond", "trap"][rng.randi() % 7]
		p.c = colour(sec, rng.randi() % 4)
		p.r = rng.randf_range(12, 16) if rich else rng.randf_range(9, 14)
		p.wait = 0.0
		p.pos = a[0] + a[1].orthogonal() * p.o
		return

static func colour(sec: String, i: int) -> Color:
	return City.info(sec)[2].lerp([Color("8fa6c8"), Color("c8b090"), Color("a0c8b0"), Color("c090c0")][i], .55)

func reset() -> void:
	saying = {}
	_look_round()
	for p in peds:
		p.pos = Vector2(-9999, -9999)
		if peds.find(p) < many:
			_spawn(p, true)

static func _len(p: PackedVector2Array) -> float:
	var l := 0.0
	for i in p.size() - 1:
		l += p[i].distance_to(p[i + 1])
	return l

static func at(p: PackedVector2Array, s: float) -> Array:
	for i in p.size() - 1:
		var l := p[i].distance_to(p[i + 1])
		if s <= l or i == p.size() - 2:
			var d := (p[i + 1] - p[i]) / l
			return [p[i] + d * minf(s, l), d]
		s -= l
	return [p[0], Vector2.RIGHT]

func _process(dt: float) -> void:
	t += dt
	var pl: Vector2 = world.player.position
	var c: Vector2 = world.cam.position
	near_t -= dt
	if near_t <= 0:
		near_t = .7
		_look_round()
	for i in peds.size():
		var p: Dictionary = peds[i]
		if absf(p.pos.x - c.x) > 1200 or absf(p.pos.y - c.y) > 1600:
			if i < many and (Engine.get_process_frames() + i) % 8 == 0:
				_spawn(p, false)
			continue
		if i >= many and not world.on_screen(p.pos, 60):
			p.pos = Vector2(-9999, -9999)    # gone home, it has got quiet here
			continue
		if p.wait > 0:
			p.wait -= dt
		else:
			p.s += p.v * dt
			# at the end of the street they turn round and walk back along the same pavement
			if (p.s < 70 and p.v < 0) or (p.s > p.len - 70 and p.v > 0):
				p.v = -p.v
			if randf() < dt * .02:
				p.wait = randf_range(1.5, 5)
		var a := at(p.p, p.s)
		p.pos = a[0] + a[1].orthogonal() * p.o
	if not saying.is_empty():
		saying.t -= dt
		if saying.t <= 0 or (saying.t < saying.all - 1 and not world.on_screen(saying.p.pos, 40)):
			saying = {}
			say_cd = randf_range(2.0, 4.5)
	elif not world.busy:
		say_cd -= dt
		if say_cd <= 0:
			say_cd = .4                      # nobody about: look again soon
			_speak()
	queue_redraw()

## Somebody on the screen says something. Not everywhere at once: one at a time, with a pause after it.
func _speak() -> void:
	var who := []
	for p in peds:
		if p.p != null and p.kind != "outer":
			who.append([p, p.kind])
	for i in sitting:
		var q: Vector2 = City.d.loaf[i][0]
		who.append([{"pos": q, "c": colour(City.sector(q), absi(hash(i * 7919)) % 4), "sits": i}, ""])
	for g in world.boats.people():
		who.append([g, "boat" if g.do == "on" else "prom"])
	var c: Vector2 = world.cam.position
	var half: Vector2 = world.view_size() / 2
	who = who.filter(func(w):
		var d: Vector2 = w[0].pos - c
		# clear of the edges, the case at the top and the hero's own patch
		return absf(d.x) < half.x - 50 and d.y > 250 - half.y and d.y < half.y - 170 and not Rect2(w[0].pos - Vector2(200, 100), Vector2(400, 135)).has_point(world.player.position) and not spoke.has(_who(w[0])))
	if who.is_empty():
		if not spoke.is_empty():
			spoke.pop_front()
		if not peds.any(func(p): return p.p != null and p.kind != "outer" and world.on_screen(p.pos, -40)):
			_send_one()
			say_cd = 2.5
		return
	# two are drawn, and the nearer one speaks: mostly close by, but not always the closest
	var w: Array = who[randi() % who.size()]
	var v: Array = who[randi() % who.size()]
	if v[0].pos.distance_to(world.player.position) < w[0].pos.distance_to(world.player.position):
		w = v
	var s := line_for(w[0].pos, w[1])
	if s == "":
		return
	var secs := 2.4 + s.length() * .05
	saying = {"p": w[0], "l": in_two(s), "t": secs, "all": secs}
	if w[0].has("wait") and w[0].has("v") and w[1] != "boat" and not w[0].has("do"):
		w[0].wait = secs
	spoke.append(_who(w[0]))
	if spoke.size() > 6:
		spoke.pop_front()

## An empty street: somebody comes round the corner, from just outside the picture and towards the middle of it.
func _send_one() -> void:
	var c: Vector2 = world.cam.position
	for tries in 40:
		if near.is_empty():
			return
		var l: Array = near[rng.randi() % near.size()]
		if l[4] == "outer" or l[3] < 200:
			continue
		var s := rng.randf_range(80, l[3] - 80)
		var a := at(l[0], s)
		if world.on_screen(a[0], 45) or not world.on_screen(a[0], 260):
			continue
		var way := 1.0 if a[1].dot(c - a[0]) > 0 else -1.0
		if not world.on_screen(a[0] + a[1] * way * 400, -60):
			continue
		for p in peds:
			if peds.find(p) < many and not world.on_screen(p.pos, 400):
				p.p = l[0]
				p.kind = l[4]
				p.len = l[3]
				p.s = s
				p.v = 70.0 * way
				p.o = rng.randf_range(l[1], l[2]) * (1 if rng.randf() < .5 else -1)
				p.shape = ["circle", "tri", "square", "hex", "pent", "diamond", "trap"][rng.randi() % 7]
				p.c = colour(City.sector(a[0]), rng.randi() % 4)
				p.wait = 0.0
				p.pos = a[0] + a[1].orthogonal() * p.o
				return

static func _who(p: Dictionary) -> String:
	return "s%d" % p.sits if p.has("sits") else "%s%s" % [p.get("ph", ""), p.get("o", 0)] if not p.has("do") else "g%s" % p.o

## Something to say at a place that hasn't been heard for a long time. Most of it belongs to the place, and what has
## to do with how far the story has got comes up more often.
static func line_for(at_: Vector2, kind: String) -> String:
	var pools := [["any", 1.0]]
	if kind == "boat":
		pools = [["boat", 1.0]]
	else:
		pools.append([kind if kind != "" else City.sector(at_), 2.2])
		for q in SPOTS:
			if at_.distance_to(q[1]) < q[2]:
				pools.append([q[0], .5 if q[2] > 1000 else 1.5])
		for k in City.d.stops:
			if at_.distance_to(City.stop(k)) < 480:
				pools.append(["station", 1.5])
	var sum := 0.0
	for q in pools:
		sum += q[1]
	var r := randf() * sum
	var from := ""
	for q in pools:
		from = q[0]
		r -= q[1]
		if r <= 0:
			break
	var fresh := []
	var all := 0
	for b in Content.bark.get(from, []):
		if G.cond(b[1]):
			all += 1
			if not said.has(b[0]):
				for i in (3 if b[1] != "" else 1):
					fresh.append(b[0])
	if all == 0:
		return ""
	if fresh.is_empty():
		# everything has been said here: the older half may be said again
		var old := said.filter(func(x): return Content.bark[from].any(func(b): return b[0] == x))
		for x in old.slice(0, maxi(1, old.size() / 2)):
			said.erase(x)
			fresh.append(x)
	var s: String = fresh[randi() % fresh.size()]
	said.append(s)
	return s

## In two lines of about the same length when it is long.
static func in_two(s: String) -> Array:
	if s.length() <= 34:
		return [s]
	var best := -1
	for i in s.length():
		if s[i] == " " and (best < 0 or absf(i - s.length() * .5) < absf(best - s.length() * .5)):
			best = i
	return [s.substr(0, best), s.substr(best + 1)]

func _draw() -> void:
	if t == 0:
		return
	for q in City.d.fires:
		if world.on_screen(q, 120):
			_flames(q)
	for i in sitting:
		var q: Array = City.d.loaf[i]
		if world.on_screen(q[0], 30):
			_sitter(i, q[0], q[1])
	for p in peds:
		if p.p == null or not world.on_screen(p.pos, 40):
			continue
		var b := Vector2(0, sin(t * 7 + p.ph) * 1.5) if p.wait <= 0 else Vector2.ZERO
		var poly := Art.shape(p.shape, p.r)
		for i in poly.size():
			poly[i] += p.pos + b
		draw_circle(p.pos + Vector2(0, p.r * .8), p.r * .7, Color(0, 0, 0, .3))
		draw_colored_polygon(poly, Color(p.c.r * .16, p.c.g * .16, p.c.b * .18))
		draw_polyline(Art.closed(poly), Color(p.c, .75), 1.6, true)

func _flames(q: Vector2) -> void:
	var f := .75 + .15 * sin(t * 9 + q.x) + .10 * sin(t * 23 + q.y)
	Art.halo(self, q, 105 * f, Color(City.ORANGE, .35 * f))
	# drawn round its own middle: far out in the city the corners are too close together to tell apart
	draw_set_transform(q)
	for k in [[13.0, City.ORANGE], [8.0, City.GOLD], [4.0, Color(1, .97, .85)]]:
		var p := PackedVector2Array()
		for i in 7:
			var a := TAU * i / 7
			p.append(Vector2(cos(a), sin(a) * .8) * k[0] * (.72 + .28 * sin(t * (7 + i) + i * 2.1 + q.x)) + Vector2(0, -k[0] * .15))
		draw_colored_polygon(p, Color(k[1], .8))
	for i in 3:
		var u := fposmod(t * .5 + i / 3.0 + q.x * .01, 1.0)
		draw_circle(Vector2(sin(t * 2 + i * 2) * 9, -u * 62), 1.8 * (1 - u) + .5, Color(1, .75, .4, 1 - u))
	draw_set_transform(Vector2.ZERO)

## Somebody who sits, or stands and talks. The same people every time you come by.
func _sitter(i: int, q: Vector2, look: Vector2) -> void:
	var h := absi(hash(i * 7919))
	var c := colour(City.sector(q), h % 4)
	var r := 9.0 + h / 4 % 5
	var a := look.angle() + sin(t * .5 + h % 63) * .22
	q += Vector2.from_angle(a) * sin(t * 1.3 + h % 31) * .8
	var poly := Transform2D(a, q) * Art.shape(["circle", "tri", "square", "hex", "pent", "diamond", "trap"][h / 20 % 7], r)
	draw_circle(q + Vector2(0, r * .7), r * .7, Color(0, 0, 0, .3))
	draw_colored_polygon(poly, Color(c.r * .2, c.g * .2, c.b * .22))
	draw_polyline(Art.closed(poly), Color(c, .8), 1.6, true)

## What one of them says, drawn by labels.gd over everything else.
func draw_saying(ci: CanvasItem) -> void:
	if saying.is_empty():
		return
	var a := minf(clampf(saying.t * 2, 0, 1), clampf((saying.all - saying.t) * 5, 0, 1))
	var w := 0.0
	for l in saying.l:
		w = maxf(w, G.font.get_string_size(l, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x)
	var h: float = 8 + 21 * saying.l.size()
	var o: Vector2 = world.fit(saying.p.pos + Vector2(0, -28), w / 2 + 16)
	var box := Rect2(o.x - w / 2 - 10, o.y - h, w + 20, h)
	ci.draw_rect(box, Color(.02, .03, .06, .88 * a))
	ci.draw_rect(box, Color(saying.p.c, .45 * a), false, 1)
	for i in saying.l.size():
		Art.text(ci, G.font, Vector2(o.x, box.position.y + 20 + i * 21), saying.l[i], 17, Color(.88, .93, 1, .95 * a), 1)
