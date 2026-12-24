class_name Crowd
extends Node2D
## Background life: people on the pavements, packets on the roads, the tram, boats.

var world
var peds: Array = []
var cars: Array = []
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
			"shape": shapes[rng.randi() % 7], "c": col, "r": rng.randf_range(10, 15), "wait": 0.0, "ph": rng.randf() * 9})
	for ri in [0, 0, 0, 0, 3, 3, 3, 4, 4, 4, 9, 9, 9, 9, 8, 10, 11, 13, 14]:
		var rd: Array = roads[ri]
		var L := _len(rd[0])
		for dir in [1, -1]:
			cars.append({"p": rd[0], "len": L, "s": rng.randf() * L, "v": rng.randf_range(120, 190), "dir": dir, "o": rd[1] * .22, "c": [City.CYAN, City.ORANGE, City.ROSE, City.ICE, City.GOLD][rng.randi() % 5], "tram": false, "cur": 0.0})
	for ri in [1, 2]:
		cars.append({"p": roads[ri][0], "len": _len(roads[ri][0]), "s": 400.0, "v": 170.0, "dir": 1, "o": 0.0, "c": City.CYAN, "tram": true, "cur": 0.0})
	var sea := PackedVector2Array([Vector2(2260, 4240), Vector2(5400, 4240)])
	for i in 4:
		cars.append({"p": sea, "len": 3140.0, "s": rng.randf() * 3140, "v": rng.randf_range(40, 70), "dir": 1 if i % 2 else -1, "o": 34.0, "c": City.GOLD, "tram": false, "boat": true, "cur": 0.0})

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
	for c in cars:
		var a := at(c.p, c.s)
		var d: Vector2 = a[1] * c.dir
		var pos: Vector2 = a[0] + d.orthogonal() * c.o
		c.pos = pos
		c.d = d
		# brake for the detective, and pull away smoothly afterwards
		var to := pl - pos
		var ahead := to.dot(d)
		var block := ahead > -20 and ahead < (150 if c.tram else 90) and absf(to.dot(d.orthogonal())) < (60 if c.tram else 34)
		c.cur = move_toward(c.cur, 0.0 if block else c.v, dt * (520 if block else 130))
		c.s = fposmod(c.s + c.cur * dt * c.dir, c.len)
	for p in peds:
		if p.wait > 0:
			p.wait -= dt
		else:
			p.s = fposmod(p.s + p.v * dt, p.len)
			if randf() < dt * .02:
				p.wait = randf_range(1.5, 5)
		var a := at(p.p, p.s)
		p.pos = a[0] + a[1].orthogonal() * p.o * (1 if p.v > 0 else -1)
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
	for c in cars:
		if not world.on_screen(c.pos, 260):
			continue
		var ang: float = c.d.angle()
		draw_set_transform(c.pos, ang)
		if c.tram:
			for k in 3:
				var x := -k * 104.0
				Art.halo(self, Vector2(x, 0), 90, Color(City.CYAN, .16))
				draw_rect(Rect2(x - 48, -26, 96, 52), Color(.055, .07, .10))
				draw_rect(Rect2(x - 48, -26, 96, 52), Color(City.CYAN, .75), false, 2)
				for i in 4:
					draw_rect(Rect2(x - 40 + i * 21, -19, 15, 38), Color(1, .93, .75, .32))
			draw_colored_polygon(PackedVector2Array([Vector2(50, -14), Vector2(260, -70), Vector2(260, 70), Vector2(50, 14)]), Color(1, .97, .85, .05))
		elif c.has("boat"):
			draw_colored_polygon(PackedVector2Array([Vector2(26, 0), Vector2(10, -11), Vector2(-24, -9), Vector2(-24, 9), Vector2(10, 11)]), Color(.07, .08, .11))
			draw_circle(Vector2(-6, 0), 4, Color(c.c, .9))
			Art.halo(self, Vector2(-6, 0), 50, Color(c.c, .25))
		else:
			draw_colored_polygon(PackedVector2Array([Vector2(18, -7), Vector2(150, -34), Vector2(150, 34), Vector2(18, 7)]), Color(1, .97, .85, .05))
			draw_rect(Rect2(-19, -10, 38, 20), Color(.06, .07, .10))
			draw_rect(Rect2(-19, -10, 38, 20), Color(c.c, .7), false, 1.6)
			draw_rect(Rect2(-8, -7, 13, 14), Color(c.c, .22))
			draw_rect(Rect2(16, -8, 4, 5), Color(1, .97, .85))
			draw_rect(Rect2(16, 3, 4, 5), Color(1, .97, .85))
			draw_rect(Rect2(-20, -8, 3, 5), Color(1, .2, .25))
			draw_rect(Rect2(-20, 3, 3, 5), Color(1, .2, .25))
	draw_set_transform(Vector2.ZERO)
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
