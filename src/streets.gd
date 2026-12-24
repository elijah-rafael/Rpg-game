class_name Streets
extends Node2D
## Road surfaces, kerbs, markings, crossings, the plaza, piers, the disk and /dev/null. Drawn once.

static func trees() -> Array:
	return [Vector2(2560, 1640), Vector2(2480, 1800), Vector2(2470, 2190), Vector2(2570, 2250), Vector2(3060, 1640), Vector2(3150, 1980), Vector2(3130, 2130), Vector2(3040, 2280),
		Vector2(4120, 1660), Vector2(4580, 1660), Vector2(3960, 1660), Vector2(4740, 1660),
		Vector2(1450, 470), Vector2(1620, 470), Vector2(1790, 470), Vector2(1900, 500), Vector2(1900, 690),
		Vector2(2170, 860)]

static func stalls() -> Array:  # market south of the bar: [where, colour]
	return [[Vector2(980, 2235), City.ORANGE], [Vector2(1320, 2210), City.ROSE], [Vector2(1520, 2230), City.GOLD], [Vector2(1100, 2255), City.TEAL]]

func _draw() -> void:
	var asphalt := Color(.044, .056, .088)
	# plaza first, streets over it
	var pc := Vector2(2800, 1950)
	draw_circle(pc, 405, Color(.054, .068, .104))
	for r in [404, 380, 250, 170]:
		draw_arc(pc, r, 0, TAU, 96, Color(City.CYAN, .22 if r != 380 else .08), 2, true)
	for i in 24:
		var a := TAU * i / 24
		draw_line(pc + Vector2.from_angle(a) * 250, pc + Vector2.from_angle(a) * 380, Color(City.CYAN, .07), 2)
	Art.halo(self, pc, 480, Color(City.CYAN, .07))
	draw_circle(Vector2(2800, 640), 550, Color(.048, .062, .098))
	for r in [540, 420, 300]:
		draw_arc(Vector2(2800, 640), r, 0, TAU, 96, Color(City.ICE, .10), 2, true)
	# one joined surface: all the kerbs, then all the asphalt, then paint that stops at every junction
	for q in Pave.surfaces(Pave.KERB):
		draw_colored_polygon(q, Color(.072, .092, .138))
	for q in Pave.surfaces(0):
		draw_colored_polygon(q, asphalt)
	var all := City.roads()
	for o in [[-2.0, .22, 2.0], [11.0, .07, 1.0]]:
		for l in Pave.outline(o[0]):
			var p: PackedVector2Array = all[l[1]][0]
			draw_polyline(l[0], Color(City.district(p[p.size() / 2])[2], o[1]), o[2])
	for i in all.size():
		_road(all[i], i)
	# market square
	draw_rect(Rect2(892, 2125, 728, 200), Color(.062, .052, .076))
	for x in range(892, 1620, 40):
		draw_line(Vector2(x, 2125), Vector2(x, 2325), Color(City.ROSE, .05), 1)
	for y in range(2125, 2326, 40):
		draw_line(Vector2(892, y), Vector2(1620, y), Color(City.ROSE, .05), 1)
	# forecourt of the archive
	draw_rect(Rect2(4060, 1600, 580, 26), Color(City.GREEN, .04))
	# connection pool
	draw_rect(Rect2(1310, 500, 520, 190), City.CYAN, false, 3)
	draw_rect(Rect2(1296, 486, 548, 218), Color(City.CYAN, .18), false, 8)
	for i in range(1, 5):
		draw_line(Vector2(1310, 500 + i * 38), Vector2(1830, 500 + i * 38), Color(1, 1, 1, .10), 2)
	Art.text(self, G.disp, Vector2(1570, 768), "CONNECTION POOL  /  max 100", 18, Color(City.CYAN, .85), 1)
	# docks
	draw_rect(Rect2(2230, 3395, 3190, 330), Color(.058, .064, .084))
	for x in range(2260, 5420, 80):
		draw_line(Vector2(x, 3395), Vector2(x, 3725), Color(1, .7, .4, .035), 2)
	for x in range(2230, 5420, 44):
		draw_line(Vector2(x, 3712), Vector2(x + 22, 3724), Color(City.GOLD, .4), 4)
	# /dev/sda: the platter's recess (the platter itself turns, see Decor)
	draw_circle(Vector2(4910, 600), 296, Color(.03, .035, .055))
	draw_arc(Vector2(4910, 600), 296, 0, TAU, 80, Color(City.MAG, .4), 3, true)
	for i in 36:
		var a := TAU * i / 36
		draw_line(Vector2(4910, 600) + Vector2.from_angle(a) * 276, Vector2(4910, 600) + Vector2.from_angle(a) * 290, Color(City.MAG, .3), 2)
	Art.text(self, G.disp, Vector2(4910, 926), "/dev/sda", 24, Color(City.MAG, .8), 1)
	for i in 14:
		draw_circle(Vector2(4270, 880), 112 - i * 6, Color(.02 - i * .0015, .02 - i * .0015, .035 - i * .0025))
	draw_arc(Vector2(4270, 880), 104, 0, TAU, 50, Color(.6, .6, .8, .35), 2, true)
	Art.text(self, G.disp, Vector2(4270, 1010), "/dev/null", 20, Color(.7, .7, .9, .6), 1)
	# leaks pooling in the heap
	var rng := RandomNumberGenerator.new()
	rng.seed = 9
	for i in 16:
		var p := Vector2(rng.randf_range(300, 2050), rng.randf_range(2960, 4240))
		draw_set_transform(p, rng.randf() * 3, Vector2(1, rng.randf_range(.4, .8)))
		draw_circle(Vector2.ZERO, rng.randf_range(24, 58), Color(City.VIOLET, .12))
		draw_circle(Vector2(12, 6), rng.randf_range(14, 30), Color(City.ACID, .08))
		draw_set_transform(Vector2.ZERO)
	# the alley, close up
	draw_rect(Rect2(362, 1580, 166, 520), Color(.050, .050, .078))
	for y in range(1600, 2100, 34):
		draw_line(Vector2(362, y), Vector2(528, y + 6), Color(1, 1, 1, .02), 1)
	for q in [[385, 1840, 26], [505, 1990, 34], [430, 1760, 40]]:
		draw_set_transform(Vector2(q[0], q[1]), 0, Vector2(1, .5))
		draw_circle(Vector2.ZERO, q[2], Color(City.ROSE, .10))
		draw_circle(Vector2(4, 4), q[2] * .6, Color(City.BLUE, .10))
		draw_set_transform(Vector2.ZERO)
	for y in [1610, 1690]:
		for x in range(366, 526, 18):
			draw_line(Vector2(x, y), Vector2(x + 9, y), Color("ffe27a", .55), 3)
	_alleys(rng)
	# where a street runs out of the city, under a building
	for p in City.PORTALS:
		var e: float = City.BOUNDS.position.x + p[3] if p[0] == "w" else City.BOUNDS.end.x - p[3]
		var d := 1.0 if p[0] == "w" else -1.0
		draw_primitive(PackedVector2Array([Vector2(e, p[4] - p[5] / 2), Vector2(e + d * 90, p[4] - p[5] / 2), Vector2(e + d * 90, p[4] + p[5] / 2), Vector2(e, p[4] + p[5] / 2)]),
			PackedColorArray([Color(0, 0, 0, .75), Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, .75)]), PackedVector2Array())
		for y in range(int(p[4] - p[5] / 2) + 6, int(p[4] + p[5] / 2) - 6, 16):
			draw_line(Vector2(e + d * 6, y), Vector2(e + d * 15, y + 9), Color(City.GOLD, .6), 4)
	# past the edge there is only unmapped address space
	var B := City.BOUNDS
	for i in 260:
		var q: Vector2 = [Vector2(rng.randf_range(B.position.x - 700, B.position.x - 120), rng.randf_range(B.position.y - 300, B.end.y + 300)), Vector2(rng.randf_range(B.end.x + 30, B.end.x + 640), rng.randf_range(B.position.y - 300, B.end.y + 300)),
			Vector2(rng.randf_range(B.position.x, B.end.x), rng.randf_range(B.position.y - 360, B.position.y - 20)), Vector2(rng.randf_range(B.position.x, B.end.x), rng.randf_range(B.end.y + 30, B.end.y + 380))][i % 4]
		q = (q / 24).round() * 24
		if Traffic.beyond(q):
			continue
		Art.text(self, G.font, q, "0x%08x" % (rng.randi() % 0x7fffffff), 14, Color(.45, .55, .85, rng.randf_range(.05, .17)))
	for tr in trees():
		draw_set_transform(tr)
		Decor.tree(self, 34, City.district(tr)[2])
		draw_set_transform(Vector2.ZERO)
	for s in stalls():
		var o: Vector2 = s[0]
		var c: Color = s[1]
		Art.halo(self, o, 110, Color(c, .18))
		draw_rect(Rect2(o + Vector2(-44, -22), Vector2(88, 40)), Color(.05, .05, .08))
		for i in 6:
			draw_rect(Rect2(o + Vector2(-44 + i * 88 / 6.0, -26), Vector2(88 / 6.0, 20)), Color(c, .75 if i % 2 else .25))
		for i in 5:
			draw_circle(o + Vector2(-34 + i * 17, 6), 4.5, Color(c.lerp(Color.WHITE, .3), .8))
		draw_rect(Rect2(o + Vector2(-44, -26), Vector2(88, 44)), Color(c, .7), false, 1.5)

## The gaps between buildings: darker, a gutter down the middle, puddles, bins and one lamp each.
func _alleys(rng: RandomNumberGenerator) -> void:
	for r in City.alleys:
		var c: Color = City.district(r.get_center())[2]
		var down: bool = r.size.y > r.size.x
		var o: Vector2 = r.position + (Vector2(r.size.x / 2, 0) if down else Vector2(0, r.size.y / 2))
		var d := Vector2.DOWN if down else Vector2.RIGHT
		var l: float = maxf(r.size.x, r.size.y)
		var w: float = minf(r.size.x, r.size.y)
		draw_rect(r, Color(.030, .034, .054, .9))
		var x := 6.0
		while x < l - 12:
			draw_line(o + d * x, o + d * (x + 12), Color(c, .13), 5)
			x += 22
		x = rng.randf_range(20, 60)
		while x < l - 24:
			var side := 1.0 if rng.randf() < .5 else -1.0
			var q := o + d * x + d.orthogonal() * side * (w / 2 - 13)
			match rng.randi() % 3:
				0:
					draw_rect(Rect2(q - Vector2(9, 9), Vector2(18, 18)), Color(.07, .08, .12))
					draw_rect(Rect2(q - Vector2(9, 9), Vector2(18, 18)), Color(c, .35), false, 1.5)
				1:
					draw_set_transform(q, 0, Vector2(1, .55))
					draw_circle(Vector2.ZERO, rng.randf_range(12, 20), Color(c, .10))
					draw_set_transform(Vector2.ZERO)
				_: draw_line(q - d * 14, q + d * 14, Color(c, .22), 2)
			x += rng.randf_range(46, 90)
		for e in [18.0, l - 18] if l < 400 else [l * .2, l * .5, l * .8]:
			Art.halo(self, o + d * e, 62, Color(City.GOLD.lerp(c, .4), .20))

## Centre dashes, the same on every street, and a zebra on each arm of a junction.
func _road(rd: Array, ri: int) -> void:
	var p: PackedVector2Array = rd[0]
	var w: float = rd[1]
	for l in Pave.along(ri, p):
		var n := Crowd._len(l)
		# whole dashes only, spread so that both ends of the street look alike
		var many := int((n + 26) / 48)
		var step := (n + 26) / maxi(1, many)
		for i in many:
			var a := Crowd.at(l, i * step)
			draw_line(a[0], a[0] + a[1] * 22, Color(1, 1, 1, .17), 2.5)
		if w < 60:
			continue
		for e in [[l[0], l[1]], [l[-1], l[-2]]]:
			if Pave.open_end(p, e[0]):
				continue
			var d: Vector2 = (e[0] - e[1]).normalized()
			var bars := int((w - 14) / 11)
			for i in bars:
				var q: Vector2 = e[0] + d * 8 + d.orthogonal() * (i - (bars - 1) / 2.0) * 11
				draw_line(q, q + d * 15, Color(1, 1, 1, .085), 5)
	if not Traffic.LIT.has(ri):
		names(self, rd)

static func names(ci: CanvasItem, rd: Array) -> void:
	var p: PackedVector2Array = rd[0]
	if rd[2] == "" or rd[2] == "RING ROAD":
		return
	for i in p.size() - 1:
		var d := (p[i + 1] - p[i]).normalized()
		var x := 330.0
		while x < p[i].distance_to(p[i + 1]) - 100:
			ci.draw_set_transform(p[i] + d * x, d.angle() if absf(d.x) > absf(d.y) else 0.0)
			Art.text(ci, G.disp, Vector2(0, rd[1] * .32), rd[2], int(minf(30, rd[1] * .26)), Color(City.district(p[p.size() / 2])[2], .30), 1)
			x += 1000
	ci.draw_set_transform(Vector2.ZERO)
