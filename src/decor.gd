class_name Decor
extends Node2D
## Street lamps, small clutter against the walls, and the slow moving set pieces.

var world
var lamps: Array = []
var t := 0.0
var live: Node2D

static func tree(ci: CanvasItem, r: float, c: Color) -> void:
	# a syntax tree, seen from above
	Art.halo(ci, Vector2.ZERO, r * 2.2, Color(c, .16))
	ci.draw_circle(Vector2.ZERO, r, Color(c.r * .07, c.g * .09, c.b * .08, .9))
	for i in 5:
		var a := TAU * i / 5 + r
		var p := Vector2.from_angle(a) * r * .55
		ci.draw_line(Vector2.ZERO, p, Color(c, .6), 2, true)
		for k in [-.45, .45]:
			var q := Vector2.from_angle(a + k) * r * .95
			ci.draw_line(p, q, Color(c, .45), 1.4, true)
			ci.draw_circle(q, 3.2, Color(c, .85))
		ci.draw_circle(p, 3.6, Color(c, .9))
	ci.draw_circle(Vector2.ZERO, 4.5, c)

func _ready() -> void:
	var add := CanvasItemMaterial.new()
	add.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	var pools := Node2D.new()
	pools.material = add
	add_child(pools)
	for rd in City.roads():
		if not rd[3]:
			continue
		var p: PackedVector2Array = rd[0]
		var carry := 90.0
		var side := 1.0
		for i in p.size() - 1:
			var d := (p[i + 1] - p[i]).normalized()
			var l := p[i].distance_to(p[i + 1])
			while carry < l:
				var q: Vector2 = p[i] + d * carry + d.orthogonal() * side * (rd[1] / 2 + 13)
				side = -side
				carry += 235
				if world.walkable(q, 6):
					lamps.append(q)
			carry -= l
	for q in lamps:
		var c: Color = City.district(q)[2].lerp(Color("ffdca8"), .55)
		var s := Sprite2D.new()
		s.texture = G.glow
		s.modulate = Color(c, .17)
		s.scale = Vector2(3.6, 3.2)
		s.position = q
		pools.add_child(s)
	live = Node2D.new()
	live.draw.connect(_draw_live)
	add_child(live)

func _process(dt: float) -> void:
	t += dt
	live.queue_redraw()

func _draw() -> void:
	for q in lamps:
		draw_circle(q + Vector2(2, 3), 7, Color(0, 0, 0, .5))
		draw_circle(q, 6, Color(.10, .12, .17))
		draw_circle(q, 3, Color(1, .93, .8))
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	var i := 0
	for b in City.buildings():
		i += 1
		if b.get("plain", false):
			continue
		var fp := Build.footprint(b)
		if Geometry2D.is_polygon_clockwise(fp):
			fp.reverse()
		var c: Color = b.c
		for k in fp.size():
			var a := fp[k]
			var e := fp[(k + 1) % fp.size()]
			var l := a.distance_to(e)
			if l < 70:
				continue
			var d := (e - a) / l
			var n := d.orthogonal()
			for j in int(l / 105.0) + 1:
				var q := Vector2(b.x, b.y) + a + d * rng.randf_range(20, l - 20) + n * 16
				if not world.walkable(q, 9):
					n = -n
					q += n * 32
					if not world.walkable(q, 9):
						continue
				_clutter(q, d.angle(), rng, c)

func _clutter(q: Vector2, a: float, rng: RandomNumberGenerator, c: Color) -> void:
	draw_set_transform(q, a)
	match rng.randi() % 8:
		0:  # crates
			draw_rect(Rect2(-14, -8, 16, 16), Color(.07, .08, .11))
			draw_rect(Rect2(-14, -8, 16, 16), Color(c, .35), false, 1.2)
			draw_rect(Rect2(4, -5, 12, 12), Color(.06, .07, .10))
			draw_rect(Rect2(4, -5, 12, 12), Color(c, .25), false, 1.2)
		1:  # vent with a warm grille
			draw_rect(Rect2(-16, -6, 32, 12), Color(.05, .06, .09))
			for i in 6:
				draw_line(Vector2(-13 + i * 5, -4), Vector2(-13 + i * 5, 4), Color(1, .75, .45, .35), 1.6)
		2:  # recycling
			draw_circle(Vector2.ZERO, 8, Color(.06, .07, .10))
			draw_arc(Vector2.ZERO, 8, 0, TAU, 14, Color(c, .45), 1.4, true)
		3:  # small lit shop sign on the pavement
			Art.halo(self, Vector2.ZERO, 46, Color(c, .22))
			draw_rect(Rect2(-18, -4, 36, 8), Color(c, .5))
		4:  # cable run
			draw_polyline(PackedVector2Array([Vector2(-40, -9), Vector2(-18, 3), Vector2(8, -2), Vector2(38, -9)]), Color(.10, .12, .17), 4)
			draw_polyline(PackedVector2Array([Vector2(-40, -9), Vector2(-18, 3), Vector2(8, -2), Vector2(38, -9)]), Color(c, .18), 1.2)
		5:  # bench
			draw_rect(Rect2(-22, -5, 44, 9), Color(.08, .09, .13))
			draw_line(Vector2(-22, -1), Vector2(22, -1), Color(1, 1, 1, .08), 1)
		6:  # terminal
			draw_rect(Rect2(-8, -7, 16, 12), Color(.05, .07, .10))
			draw_rect(Rect2(-6, -5, 12, 7), Color(c, .45))
			Art.halo(self, Vector2(0, 8), 34, Color(c, .16))
		7: pass
	draw_set_transform(Vector2.ZERO)

func _draw_live() -> void:
	# the disk, turning. The dark wedge grows with the story.
	var d := Vector2(4910, 600)
	if world.on_screen(d, 320):
		live.draw_circle(d, 268, Color(.055, .06, .09))
		for r in [262, 214, 166, 118]:
			live.draw_arc(d, r, 0, TAU, 72, Color(City.MAG, .16), 1.5, true)
		var spin := t * .9
		for i in 5:
			live.draw_arc(d, 240 - i * 30, spin + i, spin + i + 1.1, 20, Color(1, 1, 1, .05), 14, true)
		if G.stage < 13:
			var n := 4 + G.stage * 2
			var rng := RandomNumberGenerator.new()
			rng.seed = 77
			for i in n:
				var a := spin + rng.randf() * TAU
				var r := rng.randf_range(90, 240)
				live.draw_arc(d, r, a, a + rng.randf_range(.12, .4), 8, Color(0, 0, 0, .95), rng.randf_range(12, 26))
				live.draw_arc(d, r + 12, a, a + .1, 4, Color("ff3b52", .5), 2)
		live.draw_circle(d, 52, Color(.09, .10, .14))
		live.draw_arc(d, 52, 0, TAU, 32, Color(City.MAG, .6), 2, true)
		var arm := d + Vector2(230, 210)
		var tip := d + Vector2.from_angle(.35 + .22 * sin(t * 1.7)) * 150
		live.draw_line(arm, tip, Color(.35, .38, .46), 12, true)
		live.draw_line(arm, tip, Color(.6, .65, .75), 3, true)
		live.draw_circle(arm, 24, Color(.16, .18, .24))
	var nl := Vector2(4270, 880)
	if world.on_screen(nl, 200):
		for i in 3:
			var k := fmod(t * .16 + i / 3.0, 1.0)
			live.draw_arc(nl, 92 * (1 - k), 0, TAU, 40, Color(.6, .6, .9, .16 * k), 2, true)
	# the lighthouse beam
	var bl := Vector2(5250, 3540)
	if world.on_screen(bl, 900):
		var a := t * .5
		for i in 5:
			var w := .05 + i * .035
			live.draw_colored_polygon(PackedVector2Array([bl, bl + Vector2.from_angle(a - w) * 900, bl + Vector2.from_angle(a + w) * 900]), Color(1, .9, .6, .018))
