class_name Crowd
extends Node2D
## People on the pavements, and what they say. Vehicles live in traffic.gd.

var world
var peds: Array = []
var t := 0.0
var saying := {}
var say_cd := 4.0

func _ready() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	var roads := City.roads()
	var shapes := ["circle", "tri", "square", "hex", "pent", "diamond", "trap"]
	for i in 84:
		var rd: Array = roads[rng.randi() % roads.size()]
		var L := _len(rd[0])
		var col: Color = City.district(rd[0][0])[2].lerp([Color("8fa6c8"), Color("c8b090"), Color("a0c8b0"), Color("c090c0")][rng.randi() % 4], .55)
		peds.append({"p": rd[0], "len": L, "s": rng.randf() * L, "v": rng.randf_range(26, 58) * (1 if rng.randf() < .5 else -1), "o": rng.randf_range(rd[1] / 2 - 15, rd[1] / 2 + 6),
			"side": 1 if rng.randf() < .5 else -1, "shape": shapes[rng.randi() % 7], "c": col, "r": rng.randf_range(10, 15), "wait": 0.0, "ph": rng.randf() * 9})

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
	for p in peds:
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
		p.pos = a[0] + a[1].orthogonal() * p.o * p.side
	say_cd -= dt
	if say_cd <= 0 and not world.busy:
		say_cd = randf_range(5, 9)
		for p in peds:
			if p.pos.distance_to(pl) < 260:
				var pool := Data.BARKS
				if G.stage >= 13: pool = Data.BARKS_AFTER
				elif G.stage >= 8 and randf() < .6: pool = Data.BARKS_DARK
				saying = {"p": p, "s": pool[randi() % pool.size()], "t": 3.6}
				p.wait = 3.6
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
		if not world.on_screen(p.pos, 40):
			continue
		var b := Vector2(0, sin(t * 7 + p.ph) * 1.5) if p.wait <= 0 else Vector2.ZERO
		var poly := Art.shape(p.shape, p.r)
		for i in poly.size():
			poly[i] += p.pos + b
		draw_circle(p.pos + Vector2(0, p.r * .8), p.r * .7, Color(0, 0, 0, .3))
		draw_colored_polygon(poly, Color(p.c.r * .16, p.c.g * .16, p.c.b * .18))
		draw_polyline(Art.closed(poly), Color(p.c, .75), 1.6, true)
	if not saying.is_empty():
		var a := clampf(saying.t, 0, 1)
		var s: String = saying.s
		var o: Vector2 = saying.p.pos + Vector2(0, -34)
		var w := G.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_rect(Rect2(o.x - w / 2 - 8, o.y - 15, w + 16, 22), Color(.02, .03, .06, .8 * a))
		Art.text(self, G.font, o, s, 14, Color(.85, .9, 1, .85 * a), 1)
