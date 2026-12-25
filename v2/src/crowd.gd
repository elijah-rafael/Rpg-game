class_name Crowd
extends Node2D
## People on the pavements near the hero, and what they say. The same few dozen walk on whichever streets are close by.

var world
var peds: Array = []
var t := 0.0
var saying := {}
var say_cd := 4.0

const MANY := 46
var rng := RandomNumberGenerator.new()
var lens: Array = []

func _ready() -> void:
	rng.seed = 31337
	for r in City.d.roads:
		lens.append(_len(r[1]))
	for i in MANY:
		peds.append({"shape": "circle", "c": Color.WHITE, "r": 12.0, "wait": 0.0, "ph": rng.randf() * 9, "pos": Vector2(-9999, -9999), "v": 30.0, "s": 0.0, "p": null})

## Puts somebody on a street near the hero, but out of sight unless everything is only just being set up.
func _spawn(p: Dictionary, first: bool) -> void:
	var c: Vector2 = world.cam.position
	for tries in 14:
		var i = rng.randi() % City.d.roads.size()
		var rd: Array = City.d.roads[i]
		var s := rng.randf_range(80, maxf(81, lens[i] - 80))
		var a := at(rd[1], s)
		if absf(a[0].x - c.x) > 1100 or absf(a[0].y - c.y) > 1500 or (not first and world.on_screen(a[0], 90)):
			continue
		var sec: String = City.sector(a[0])
		var rich := sec in ["1", "3"]
		p.p = rd[1]
		p.len = lens[i]
		p.s = s
		p.v = rng.randf_range(26, 58) * (1 if rng.randf() < .5 else -1)
		p.o = rng.randf_range(rd[2] / 2 - 13, rd[2] / 2 + 8) * (1 if rng.randf() < .5 else -1)
		p.shape = ["circle", "tri", "square", "hex", "pent", "diamond", "trap"][rng.randi() % 7]
		p.c = City.info(sec)[2].lerp([Color("8fa6c8"), Color("c8b090"), Color("a0c8b0"), Color("c090c0")][rng.randi() % 4], .55)
		p.r = rng.randf_range(12, 16) if rich else rng.randf_range(9, 14)
		p.wait = 0.0
		p.pos = a[0] + a[1].orthogonal() * p.o
		return

func reset() -> void:
	saying = {}
	for p in peds:
		p.pos = Vector2(-9999, -9999)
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
	for i in peds.size():
		var p: Dictionary = peds[i]
		if absf(p.pos.x - c.x) > 1200 or absf(p.pos.y - c.y) > 1600:
			if (Engine.get_process_frames() + i) % 8 == 0:
				_spawn(p, false)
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
				var pool := Content.barks(City.sector(pl))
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
