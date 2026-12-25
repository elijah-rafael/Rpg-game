class_name SeaLife
extends Node2D
## What lives in the water. Shoals of bits, jellyfish that answer a ping, array rays, ethernet eels, and very few whales
## made of old backups. Everybody keeps near a coast, where somebody can see them, and swims in a loop of their own;
## the whales keep well away from the shore.

const COLS := [City.CYAN, City.TEAL, City.GREEN, City.BLUE, City.ROSE, City.GOLD, City.VIOLET]
const GAP := 300.0               # between one home and the next
const LAKE := Vector2(8200, 2500)

static var homes: Array = []     # {p, kind, a, b, w, ph, c, n}

var world
var lake := false                # the lake is painted on the ground, the sea shows from under it
var t := 100.0
var nodes: Array[Node2D] = []   # one for everybody who lives in this water
var mine: Array[int] = []

func _ready() -> void:
	z_index = -212 if lake else -221
	if homes.is_empty():
		_settle()
	for i in homes.size():
		if (homes[i].p.distance_squared_to(LAKE) < 4e6) == lake:
			var n := Node2D.new()
			n.visible = false
			n.draw.connect(_paint.bind(n, homes[i]))
			add_child(n)
			nodes.append(n)
			mine.append(i)

static func _shore(p: Vector2) -> float:
	var d := INF
	for l in City.d.land:
		if Geometry2D.is_point_in_polygon(p, l):
			return -1.0
		for i in l.size():
			d = minf(d, Geometry2D.get_closest_point_to_segment(p, l[i], l[(i + 1) % l.size()]).distance_to(p))
	return d

## The big ones stay out where it is deep, and clear of the port and the party boats: {middle, how far round it they go}.
const WHALES := [[6700, 5850, 110], [13450, 7015, 70], [15800, 6990, 90], [16440, 9900, 45], [16430, 11300, 40], [16440, 12500, 45]]
## Where ships and boats are always coming and going. Hardly anybody wants to live there.
const BUSY := [Rect2(5900, 7150, 4300, 1300), Rect2(12100, 5600, 2100, 800), Rect2(15900, 1500, 900, 1300)]

static func _settle() -> void:
	var r := RandomNumberGenerator.new()
	r.seed = 1983
	for w in WHALES:
		_add(r, Vector2(w[0], w[1]), "whale", w[2])
	var kinds := ["shoal", "shoal", "jelly", "ray", "shoal", "jelly", "eel"]
	for i in 2200:
		var p := Vector2(r.randf_range(5900, 16900), r.randf_range(4850, 8350)) if i % 5 < 3 else Vector2(r.randf_range(16050, 16700), r.randf_range(150, 13000))
		var busy := BUSY.any(func(b): return b.has_point(p))
		var gap := 900.0 if busy else GAP
		if homes.any(func(h): return h.p.distance_squared_to(p) < gap * gap):
			continue
		var d := _shore(p)
		if d < 95 or d > 480:
			continue
		var kind: String = kinds[homes.size() % kinds.size()]
		if kind == "ray" and (d < 220 or busy):
			kind = "shoal"
		_add(r, p, kind, minf(d - (150 if kind == "ray" else 60), 210))
	for q in [Vector2(-420, -120), Vector2(330, 160), Vector2(-60, 260), Vector2(480, -190), Vector2(-520, 190), Vector2(60, -290)]:
		_add(r, LAKE + q, ["shoal", "jelly", "shoal", "ray", "shoal", "eel"][homes.size() % 6], 90)

static func _add(r: RandomNumberGenerator, p: Vector2, kind: String, room: float) -> void:
	homes.append({"p": p, "kind": kind, "a": room * r.randf_range(.7, 1), "b": room * r.randf_range(.4, .9), "ph": r.randf() * TAU,
		"w": r.randf_range(24, 40) / maxf(60, room) * (1 if r.randf() < .5 else -1), "c": COLS[r.randi() % COLS.size()], "n": r.randi_range(6, 11), "tilt": r.randf() * TAU})

## Where somebody is at a moment: a loop that never quite repeats.
static func at(h: Dictionary, s: float) -> Vector2:
	var u: float = s * h.w + h.ph
	return h.p + Vector2(cos(u) * h.a, sin(u * 1.31 + .7) * h.b).rotated(h.tilt) * (.85 + .15 * sin(u * .37))

func _process(dt: float) -> void:
	t += dt
	var hulls := [] if lake else Port.hulls() + Boats.hulls()
	for i in nodes.size():
		var h: Dictionary = homes[mine[i]]
		var n: Node2D = nodes[i]
		n.visible = world.on_screen(h.p, 330)
		if n.visible:
			# whoever hears an engine goes down until it has passed
			var p := at(h, t * (.6 if h.kind == "whale" else 1.0))
			var room := INF
			for q in hulls:
				room = minf(room, p.distance_to(q[0]) - q[1])
			var want := clampf((room - 160) / 120, 0, 1) if h.kind == "whale" else clampf((room - 30) / 70, 0, 1)
			n.modulate.a = move_toward(n.modulate.a, want, dt * .7) if n.has_meta("seen") else want
			n.set_meta("seen", true)
			n.queue_redraw()
		elif n.has_meta("seen"):
			n.remove_meta("seen")

func _paint(n: Node2D, h: Dictionary) -> void:
	call("_" + h.kind, n, h)
	n.draw_set_transform(Vector2.ZERO)

func _face(h: Dictionary, s: float) -> float:
	return (at(h, s + .25) - at(h, s - .25)).angle()

## Little fish, each of them a one or a nought.
func _shoal(ci: Node2D, h: Dictionary) -> void:
	for i in h.n:
		var s = t - (i / 3) * .75 - (i % 3) * .3
		var p := at(h, s) + Vector2((i % 3 - 1) * 24, sin(i * 2.1) * 16) + Vector2(sin(t * .9 + i), cos(t * .7 + i * 2)) * 5
		var wag := sin(t * 9 + i * 1.7) * 4
		ci.draw_set_transform(p, _face(h, s))
		var body := PackedVector2Array([Vector2(12, 0), Vector2(3, -6), Vector2(-8, 0), Vector2(3, 6)])
		ci.draw_colored_polygon(body, Color(h.c.r * .22, h.c.g * .22, h.c.b * .25, .95))
		ci.draw_polyline(Art.closed(body), Color(h.c, .85), 1.5, true)
		ci.draw_polyline(PackedVector2Array([Vector2(-15, -5 + wag), Vector2(-8, 0), Vector2(-15, 5 + wag)]), Color(h.c, .7), 1.5, true)
		if i % 2:
			ci.draw_line(Vector2(2, -2.5), Vector2(2, 2.5), Color(1, 1, 1, .8), 1.3)
		else:
			ci.draw_arc(Vector2(2, 0), 2.2, 0, TAU, 10, Color(1, 1, 1, .8), 1.2)
	ci.draw_set_transform(at(h, t - .8))
	Art.halo(ci, Vector2.ZERO, 80, Color(h.c, .13))

## Now and then it sends a ping, and rings go out.
func _jelly(ci: Node2D, h: Dictionary) -> void:
	var p := at(h, t * .45)
	var beat := .5 + .5 * sin(t * 1.7 + h.ph)
	var r := 20.0 + 4 * beat
	ci.draw_set_transform(p)
	Art.halo(ci, Vector2.ZERO, 70 + 20 * beat, Color(h.c, .22))
	for i in 5:
		var l := PackedVector2Array()
		for k in 7:
			l.append(Vector2((i - 2) * 7 + sin(t * 2 + k * .8 + i) * (1.0 + k * .9), 6 + k * (7 - beat)))
		ci.draw_polyline(l, Color(h.c, .45), 1.4, true)
	var dome := PackedVector2Array()
	for i in 13:
		var a := PI + PI * i / 12
		dome.append(Vector2(cos(a) * r, sin(a) * (r * .85) + 7))
	ci.draw_colored_polygon(dome, Color(h.c.r * .2, h.c.g * .2, h.c.b * .25, .9))
	ci.draw_polyline(Art.closed(dome), Color(h.c, .85), 1.8, true)
	ci.draw_circle(Vector2(0, -3), 3.5 + 2 * beat, Color(1, 1, 1, .35 + .5 * beat))
	var k := fposmod(t * .16 + h.ph, 1.0)
	if k < .3:
		ci.draw_arc(Vector2.ZERO, 26 + k * 260, 0, TAU, 40, Color(h.c, .5 * (1 - k / .3)), 1.5, true)

## A ray, with everything it knows in neat cells.
func _ray(ci: Node2D, h: Dictionary) -> void:
	var p := at(h, t)
	var f := sin(t * 2.2 + h.ph) * 7
	ci.draw_set_transform(p, _face(h, t))
	var body := PackedVector2Array([Vector2(30, 0), Vector2(12, -16), Vector2(-10 - f * .5, -44 + f), Vector2(-14, -10), Vector2(-20, 0), Vector2(-14, 10), Vector2(-10 - f * .5, 44 - f), Vector2(12, 16)])
	ci.draw_colored_polygon(body, Color(h.c.r * .14, h.c.g * .14, h.c.b * .19, .95))
	ci.draw_polyline(Art.closed(body), Color(h.c, .8), 1.8, true)
	ci.draw_polyline(PackedVector2Array([Vector2(-20, 0), Vector2(-40, sin(t * 3) * 5), Vector2(-62, sin(t * 3 - 1) * 9)]), Color(h.c, .6), 1.5, true)
	for i in 4:
		ci.draw_rect(Rect2(-12 + i * 9, -4, 8, 8), Color(h.c, .75 if int(t * 1.5 + h.ph) % 4 == i else .2))

## A cable that got away, plug first.
func _eel(ci: Node2D, h: Dictionary) -> void:
	var l := PackedVector2Array()
	for i in 15:
		var s := t - i * .28
		l.append(at(h, s) + Vector2.from_angle(_face(h, s) + PI / 2) * sin(t * 5 - i * .75) * 7)
	ci.draw_set_transform(Vector2.ZERO)
	ci.draw_polyline(l, Color(h.c.r * .3, h.c.g * .3, h.c.b * .35), 9, true)
	ci.draw_polyline(l, Color(h.c, .75), 2, true)
	ci.draw_set_transform(l[0], (l[0] - l[1]).angle())
	ci.draw_rect(Rect2(-3, -8, 21, 16), Color(.10, .13, .18))
	ci.draw_rect(Rect2(-3, -8, 21, 16), Color(h.c, .9), false, 1.6)
	for i in 4:
		ci.draw_line(Vector2(9, -5 + i * 3.4), Vector2(17, -5 + i * 3.4), Color(City.GOLD, .9), 1.4)
	ci.draw_circle(Vector2(1, -4), 1.8, Color(.4, 1, .5, 1 if fposmod(t * 3, 1) < .6 else .2))

## Large, slow, and full of tapes.
func _whale(ci: Node2D, h: Dictionary) -> void:
	var p := at(h, t * .6)
	var f := sin(t * 1.1) * 6
	ci.draw_set_transform(p, _face(h, t * .6))
	Art.halo(ci, Vector2.ZERO, 190, Color(City.BLUE, .14))
	var body := PackedVector2Array([Vector2(92, 0), Vector2(80, -22), Vector2(40, -34), Vector2(-20, -28), Vector2(-74, -8), Vector2(-74, 8), Vector2(-20, 28), Vector2(40, 34), Vector2(80, 22)])
	ci.draw_colored_polygon(body, Color(.035, .055, .09, .97))
	ci.draw_polyline(Art.closed(body), Color(City.SKY, .8), 2.2, true)
	ci.draw_polyline(PackedVector2Array([Vector2(-74, 0), Vector2(-112, -30 + f), Vector2(-100, f * .5), Vector2(-112, 30 + f), Vector2(-74, 0)]), Color(City.SKY, .75), 2, true)
	for s in [-1.0, 1.0]:
		ci.draw_polyline(PackedVector2Array([Vector2(28, s * 34), Vector2(4, s * (58 + f)), Vector2(2, s * 31)]), Color(City.SKY, .65), 1.8, true)
		ci.draw_circle(Vector2(70, s * 17), 2.6, Color(1, 1, 1, .9))
	for i in 7:
		for s in [-1.0, 1.0]:
			ci.draw_rect(Rect2(-34 + i * 13, s * 9 - 4, 8, 8), Color(City.GREEN if (i * 3 + int(t * 2)) % 5 else City.GOLD, .7))
