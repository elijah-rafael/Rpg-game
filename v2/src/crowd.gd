class_name Crowd
extends Node2D
## People on the pavements near the hero, and what they say. The same few dozen walk on whichever streets are close by:
## many where a lot is going on, hardly anybody where there isn't. Some sit or stand about (City.d.loaf).

var world
var peds: Array = []
var t := 0.0
var saying := {}
var say_cd := 4.0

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
	many = int(lerpf(6, MANY, life(c)))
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
	say_cd -= dt
	if say_cd <= 0 and not world.busy:
		say_cd = randf_range(5, 9)
		for p in peds:
			if p.pos.distance_to(pl) < 330 and world.on_screen(p.pos, -60):
				if p.kind == "outer":
					continue
				var pool := Content.barks(p.kind if p.kind != "" else City.sector(pl))
				if pool.is_empty():
					break
				saying = {"p": p, "s": pool[randi() % pool.size()], "t": 3.8}
				p.wait = 3.8
				break
	if not saying.is_empty():
		saying.t -= dt
		if saying.t <= 0:
			saying = {}
	queue_redraw()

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
	for k in [[13.0, City.ORANGE], [8.0, City.GOLD], [4.0, Color(1, .97, .85)]]:
		var p := PackedVector2Array()
		for i in 7:
			var a := TAU * i / 7
			p.append(q + Vector2(cos(a), sin(a) * .8) * k[0] * (.72 + .28 * sin(t * (7 + i) + i * 2.1 + q.x)) + Vector2(0, -k[0] * .15))
		draw_colored_polygon(p, Color(k[1], .8))
	for i in 3:
		var u := fposmod(t * .5 + i / 3.0 + q.x * .01, 1.0)
		draw_circle(q + Vector2(sin(t * 2 + i * 2) * 9, -u * 62), 1.8 * (1 - u) + .5, Color(1, .75, .4, 1 - u))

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
	if not saying.is_empty():
		var a := clampf(saying.t, 0, 1)
		var s: String = saying.s
		var w := G.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
		var o: Vector2 = world.fit(saying.p.pos + Vector2(0, -36), w / 2 + 16)
		ci.draw_rect(Rect2(o.x - w / 2 - 10, o.y - 19, w + 20, 27), Color(.02, .03, .06, .88 * a))
		ci.draw_rect(Rect2(o.x - w / 2 - 10, o.y - 19, w + 20, 27), Color(saying.p.c, .45 * a), false, 1)
		Art.text(ci, G.font, o, s, 17, Color(.88, .93, 1, .95 * a), 1)
