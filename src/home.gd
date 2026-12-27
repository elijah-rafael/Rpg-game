class_name Home
extends Node2D
## TTY3, second floor: the office in front, where clients come in, and behind the wall the room TRACE lives in.
## The plan (`home` in data/plans.txt) has only the walls; everything that stands in it is drawn here, seen from above.

const WOOD := Color("c9925a")
const STEEL := Color("7f9cc0")
const COUCH := Rect2(256, 243, 112, 42)
const BED := Rect2(475, 51, 51, 100)
## What you can't walk through.
const SOLID := [
	COUCH, BED,
	Rect2(50, 50, 170, 36),      # kitchen
	Rect2(228, 50, 38, 38),      # fridge
	Rect2(296, 50, 84, 26),      # television
	Rect2(440, 51, 30, 28),      # by the bed
	Rect2(298, 156, 28, 28),     # the low table
	Rect2(500, 194, 27, 88),     # books
	Rect2(262, 432, 172, 50),    # desk
	Rect2(436, 338, 88, 28),     # the board on the wall
	Rect2(290, 592, 126, 31),    # filing cabinets
	Rect2(486, 586, 34, 34),     # plant
	Rect2(196, 590, 28, 28),     # coat stand
]

var world
var t := 0.0
var panes: Node2D                # the windows are in the walls, above everything that stands on the floor

func _ready() -> void:
	z_index = -10
	panes = Node2D.new()
	panes.z_index = 405
	panes.draw.connect(_windows)
	add_child(panes)

func _process(dt: float) -> void:
	t += dt
	queue_redraw()
	panes.queue_redraw()

func box(r: Rect2, fill: Color, edge: Color, w := 1.6) -> void:
	draw_rect(Rect2(r.position + Vector2(3, 5), r.size), Color(0, 0, 0, .4))
	draw_rect(r, fill)
	draw_rect(r, edge, false, w)

func ink(c: Color, k := .16) -> Color:
	return Color(c.r * k + .015, c.g * k + .02, c.b * k + .035)

func _draw() -> void:
	_floors()
	_kitchen()
	_living()
	_bed()
	_couch()
	_desk()
	_rest()

func _floors() -> void:
	# boards in the back, a worn carpet in the front
	for i in 10:
		var y := 48 + i * 24
		draw_rect(Rect2(48, y, 480, 24), Color(WOOD, .055 if i % 2 else .085))
		draw_line(Vector2(48, y), Vector2(528, y), Color(WOOD, .16), 1)
		for k in 4:
			var x := 48 + fposmod(k * 137 + i * 71, 480)
			draw_line(Vector2(x, y), Vector2(x, y + 24), Color(WOOD, .14), 1)
	var rug := Rect2(236, 118, 152, 118)
	draw_rect(rug, Color("7a3148", .30))
	draw_rect(rug.grow(-7), Color("ff8fa8", .28), false, 1.5)
	draw_rect(rug.grow(-14), Color("ff8fa8", .12), false, 1)
	var mat := Rect2(226, 380, 244, 196)
	draw_rect(mat, Color("24506e", .34))
	draw_rect(mat.grow(-8), Color("7fc4ff", .24), false, 1.5)
	draw_rect(mat.grow(-16), Color("7fc4ff", .10), false, 1)
	# a doormat, and the way through to the back
	draw_rect(Rect2(98, 588, 44, 24), Color(WOOD, .22))
	draw_rect(Rect2(98, 588, 44, 24), Color(WOOD, .5), false, 1.2)
	# the sign across the street, through the blinds
	var on := 1.0 if fmod(t, 7.3) > .25 and absf(fmod(t, 7.3) - .4) > .06 else .35
	for i in 6:
		var y := 398.0 + i * 21
		draw_polygon(PackedVector2Array([Vector2(527, y), Vector2(527, y + 9), Vector2(268, y + 58), Vector2(268, y + 47)]),
			PackedColorArray([Color("ff9ac0", .20 * on), Color("ff9ac0", .20 * on), Color("ff9ac0", 0), Color("ff9ac0", 0)]))
	for i in 5:
		var x := 300.0 + i * 17
		draw_polygon(PackedVector2Array([Vector2(x, 78), Vector2(x + 8, 78), Vector2(x + 2, 200), Vector2(x - 8, 200)]),
			PackedColorArray([Color("9fd4ff", .16), Color("9fd4ff", .16), Color("9fd4ff", 0), Color("9fd4ff", 0)]))

func _kitchen() -> void:
	box(SOLID[2], ink(STEEL), Color(STEEL, .85))
	draw_line(Vector2(52, 82), Vector2(218, 82), Color(STEEL, .35), 1.5)
	# the sink, with a plate in it
	draw_rect(Rect2(60, 55, 40, 22), Color(.02, .03, .05))
	draw_rect(Rect2(60, 55, 40, 22), Color(STEEL, .7), false, 1.3)
	draw_line(Vector2(80, 53), Vector2(80, 63), Color(.85, .92, 1, .8), 2.5)
	draw_arc(Vector2(90, 68), 6, 0, TAU, 18, Color(1, 1, 1, .5), 1.3, true)
	# two rings, one of them always on
	for i in 2:
		var p := Vector2(168 + i * 30, 66)
		draw_arc(p, 11, 0, TAU, 24, Color("ff6a4a", .95) if i == 0 else Color(STEEL, .6), 2, true)
	Art.halo(self, Vector2(168, 66), 40, Color("ff6a4a", .35))
	draw_colored_polygon(Transform2D(0, Vector2(168, 66)) * Art.poly(8, 7.5), Color("cfd8e8"))
	draw_line(Vector2(174, 66), Vector2(183, 62), Color("30343c"), 3.5)
	for i in 3:
		var k := fposmod(t * .35 + i / 3.0, 1.0)
		draw_circle(Vector2(168 + sin(t * 1.6 + i * 2) * 4, 60 - k * 26), 3 + 5 * k, Color(1, 1, 1, .16 * (1 - k)))
	# mugs that never made it to the sink
	for p in [Vector2(116, 62), Vector2(130, 72), Vector2(144, 60)]:
		draw_circle(p, 5, Color("e8e0c8"))
		draw_circle(p, 3.2, Color("4a2c1a"))
	box(SOLID[3], ink(Color("9fe0d0"), .24), Color("9fe0d0", .85))
	draw_line(Vector2(228, 84), Vector2(266, 84), Color("9fe0d0", .5), 1.5)
	draw_line(Vector2(258, 86), Vector2(258, 91), Color("e8fff8"), 2.5)
	draw_rect(Rect2(236, 58, 9, 11), Color("ffe27a", .8))
	draw_rect(Rect2(249, 62, 8, 8), Color("ff8fd0", .7))

func _living() -> void:
	# the television, on with the sound off
	var flick := .5 + .25 * sin(t * 9) * sin(t * 2.3) + .15 * sin(t * 23)
	draw_polygon(PackedVector2Array([Vector2(302, 74), Vector2(374, 74), Vector2(406, 176), Vector2(270, 176)]),
		PackedColorArray([Color("8fd8ff", .20 * flick + .06), Color("8fd8ff", .20 * flick + .06), Color("8fd8ff", 0), Color("8fd8ff", 0)]))
	box(SOLID[4], Color(.03, .035, .05), Color(STEEL, .7))
	draw_rect(Rect2(302, 68, 72, 5), Color("bfe8ff", .55 + .4 * flick))
	for s in [-1, 1]:
		draw_line(Vector2(338, 62), Vector2(338 + s * 15, 52), Color(STEEL, .8), 1.5, true)
	# the low table: cards laid out, nobody winning
	var c := Vector2(312, 170)
	draw_circle(c + Vector2(3, 5), 17, Color(0, 0, 0, .4))
	draw_circle(c, 17, ink(WOOD, .3))
	draw_arc(c, 17, 0, TAU, 30, Color(WOOD, .9), 1.7, true)
	for i in 3:
		draw_rect(Rect2(c + Vector2(-12 + i * 8, -7 + (i % 2) * 4), Vector2(6, 9)), Color("e8e0c8", .85))
	# books, some lying down
	box(SOLID[7], ink(WOOD, .2), Color(WOOD, .85))
	var cols := ["ff8f6b", "8fd0ff", "ffe27a", "b9e04f", "c9a0ff", "ff8fd0"]
	for i in 11:
		var tilt := 3 if i in [4, 8] else 0
		draw_rect(Rect2(504 + tilt, 199 + i * 7.2, 18 - tilt, 5.2), Color(Color(cols[(i * 5 + i / 3) % 6]), .62))

func _bed() -> void:
	var c := Color("8fd0ff")
	Art.halo(self, BED.get_center(), 86, Color(c, .16))
	box(BED, ink(c), Color(c, .95), 2)
	draw_rect(Rect2(482, 57, 37, 19), Color(.90, .94, 1, .85))
	draw_line(Vector2(490, 67), Vector2(510, 65), Color(.5, .6, .75, .6), 1.5)
	# the blanket, thrown back at one corner
	draw_colored_polygon(PackedVector2Array([Vector2(477, 90), Vector2(504, 83), Vector2(524, 97), Vector2(524, 149), Vector2(477, 149)]), Color(c.r * .32, c.g * .36, c.b * .46))
	draw_polyline(PackedVector2Array([Vector2(477, 90), Vector2(504, 83), Vector2(524, 97)]), Color(c, .9), 2.5, true)
	for i in 3:
		draw_line(Vector2(478, 106 + i * 14), Vector2(523, 109 + i * 14), Color(c, .22), 1.5)
	box(SOLID[5], ink(WOOD, .26), Color(WOOD, .85))
	Art.halo(self, Vector2(455, 65), 84, Color(1, .82, .5, .34))
	draw_circle(Vector2(455, 65), 9, Color(1, .86, .58, .95))
	draw_arc(Vector2(455, 65), 9, 0, TAU, 20, Color(1, .95, .8), 1.5, true)

func _couch() -> void:
	var r := COUCH
	var hers: bool = G.cond("from:archive")
	var c := Color("ffb545") if hers else Color("a98a78")
	Art.halo(self, r.get_center(), 96, Color(c, .26 if hers else .10))
	box(r, ink(c, .2), Color(c, .95), 2)
	draw_rect(Rect2(r.position.x + 2, r.end.y - 11, r.size.x - 4, 9), Color(c, .38))       # the back
	for x in [r.position.x + 2, r.end.x - 12]:
		draw_rect(Rect2(x, r.position.y + 2, 10, r.size.y - 13), Color(c, .30))            # the arms
	for i in 2:
		draw_rect(Rect2(r.position.x + 14 + i * 43, r.position.y + 3, 41, r.size.y - 16), Color(c, .16))
		draw_rect(Rect2(r.position.x + 14 + i * 43, r.position.y + 3, 41, r.size.y - 16), Color(c, .4), false, 1)
	if not hers:
		# yesterday's paper
		draw_set_transform(Vector2(332, 257), .25)
		draw_rect(Rect2(-13, -9, 26, 18), Color("d8d8d0", .8))
		for i in 4:
			draw_line(Vector2(-10, -5 + i * 4), Vector2(10 - i * 2, -5 + i * 4), Color(.2, .22, .28), 1.2)
		draw_set_transform(Vector2.ZERO)
		return
	# TEMP has moved in: a pillow, a blanket with a prompt on it, notes, and a string of lights
	draw_rect(Rect2(271, 248, 19, 22), Color(1, .97, .88, .9))
	draw_colored_polygon(PackedVector2Array([Vector2(296, 247), Vector2(354, 245), Vector2(357, 273), Vector2(294, 272)]), Color("8a4a16"))
	draw_polyline(PackedVector2Array([Vector2(294, 272), Vector2(296, 247), Vector2(354, 245), Vector2(357, 273)]), Color("ffd08a"), 1.6, true)
	draw_polyline(PackedVector2Array([Vector2(315, 253), Vector2(322, 259), Vector2(315, 265)]), Color("ffe6b8"), 2.2, true)
	if fmod(t, 1.0) < .55:
		draw_line(Vector2(326, 266), Vector2(336, 266), Color("ffe6b8"), 2.2)
	for i in 8:
		var p := Vector2(r.position.x + 8 + i * 13.7, r.end.y - 6 + sin(i * 1.5) * 2)
		var k := .55 + .45 * sin(t * 2 + i * 1.9)
		var lc := Color(["ff8fd0", "8fd0ff", "ffe27a", "80ffb0"][i % 4])
		Art.halo(self, p, 13, Color(lc, .6 * k))
		draw_circle(p, 2.3, lc.lerp(Color.WHITE, .4 * k))
	for i in 4:
		draw_rect(Rect2(378 + (i % 2) * 11, 250 + i * 8, 9, 9), Color(Color(["ffe27a", "ffb0d0", "a8e8ff", "ffe27a"][i]), .75))

func _desk() -> void:
	# the chair is behind it; two more in front, for whoever comes in
	_chair(Vector2(360, 408), 0, Color("5aa6e8"), 1.25)
	_chair(Vector2(306, 512), PI + .22, WOOD, 1.0)
	_chair(Vector2(376, 514), PI - .16, WOOD, 1.0)
	var r: Rect2 = SOLID[8]
	box(r, ink(WOOD, .26), Color(WOOD, .95), 2)
	draw_rect(r.grow(-5), Color(WOOD, .22), false, 1)
	# the terminal, turned towards the chair
	Art.halo(self, Vector2(360, 440), 70, Color("7fe0ff", .28))
	draw_rect(Rect2(338, 450, 44, 17), Color(.05, .07, .10))
	draw_rect(Rect2(338, 450, 44, 17), Color(STEEL, .9), false, 1.4)
	draw_line(Vector2(342, 450), Vector2(378, 450), Color("9ff0ff", .8 + .2 * sin(t * 5)), 3)
	draw_rect(Rect2(341, 436, 38, 9), Color(STEEL, .5))
	for i in 6:
		draw_line(Vector2(344 + i * 6, 438), Vector2(344 + i * 6, 443), Color(0, 0, 0, .6), 1.5)
	# the lamp
	Art.halo(self, Vector2(281, 447), 96, Color(.6, 1, .72, .34))
	draw_line(Vector2(274, 471), Vector2(281, 448), Color("d8c070"), 2.5, true)
	draw_circle(Vector2(274, 471), 5, Color("d8c070"))
	draw_rect(Rect2(268, 442, 26, 11), Color("4fd08a"))
	draw_rect(Rect2(268, 442, 26, 11), Color("c8ffe0"), false, 1.3)
	# files, coffee, and where coffee has been
	for i in 3:
		draw_set_transform(Vector2(315, 462 - i * 3), -.12 + i * .13)
		draw_rect(Rect2(-13, -9, 26, 17), Color("caa66a").darkened(.35 - i * .15))
		draw_rect(Rect2(-13, -9, 26, 17), Color(.1, .08, .05, .7), false, 1)
	draw_set_transform(Vector2.ZERO)
	for p in [Vector2(421, 445), Vector2(389, 472), Vector2(410, 441)]:
		draw_arc(p, 6, .4, 5.6, 18, Color("6b3d1e", .9), 1.4, true)
	draw_circle(Vector2(393, 446), 6, Color("e8e0c8"))
	draw_circle(Vector2(393, 446), 4, Color("4a2c1a"))

func _chair(p: Vector2, a: float, c: Color, s: float) -> void:
	draw_set_transform(p + Vector2(2, 4), a, Vector2(s, s))
	draw_rect(Rect2(-13, -13, 26, 25), Color(0, 0, 0, .35))
	draw_set_transform(p, a, Vector2(s, s))
	draw_rect(Rect2(-12, -9, 24, 21), ink(c, .28))
	draw_rect(Rect2(-12, -9, 24, 21), Color(c, .8), false, 1.4)
	draw_rect(Rect2(-14, -15, 28, 7), Color(c, .75))
	draw_set_transform(Vector2.ZERO)

func _rest() -> void:
	# filing cabinets, one drawer that doesn't shut
	var r: Rect2 = SOLID[10]
	draw_rect(Rect2(333, 578, 40, 16), Color(.06, .08, .11))
	draw_rect(Rect2(333, 578, 40, 16), Color(STEEL, .8), false, 1.3)
	for i in 6:
		draw_line(Vector2(338 + i * 6, 582), Vector2(338 + i * 6, 593), Color("e8dcb0", .8), 2.5)
	box(r, ink(STEEL, .22), Color(STEEL, .9), 2)
	for i in 3:
		var q := Rect2(r.position.x + 3 + i * 41, r.position.y + 3, 38, r.size.y - 6)
		draw_rect(q, Color(STEEL, .16))
		draw_rect(q, Color(STEEL, .5), false, 1)
		draw_line(q.position + Vector2(12, 4), q.position + Vector2(26, 4), Color(.9, .95, 1, .8), 2)
	draw_rect(Rect2(296, 602, 18, 14), Color("caa66a", .8))
	draw_circle(Vector2(396, 608), 8, ink(Color("ff6a5a"), .5))
	draw_arc(Vector2(396, 608), 8, 0, TAU, 20, Color("ff6a5a"), 1.6, true)
	draw_circle(Vector2(396, 608), 3, Color("ffd0c8"))
	# the plant, in its corner
	draw_set_transform(Vector2(503, 603))
	draw_circle(Vector2(3, 5), 17, Color(0, 0, 0, .4))
	draw_circle(Vector2.ZERO, 14, ink(Color("ff9a6a"), .35))
	draw_arc(Vector2.ZERO, 14, 0, TAU, 26, Color("ff9a6a", .8), 1.5, true)
	for i in 7:
		var a := TAU * i / 7 + sin(t * .7 + i) * .04
		var d := Vector2.from_angle(a)
		draw_colored_polygon(PackedVector2Array([d * 3, d * 11 + d.orthogonal() * 4.5, d * 21, d * 11 - d.orthogonal() * 4.5]), Color("4fbf7a", .85))
		draw_line(d * 4, d * 19, Color("c0ffd4", .6), 1.2, true)
	draw_set_transform(Vector2.ZERO)
	# coat and hat, by the door
	var p := Vector2(210, 604)
	draw_circle(p + Vector2(4, 6), 15, Color(0, 0, 0, .4))
	draw_colored_polygon(Transform2D(.3, p + Vector2(1, 2)) * PackedVector2Array([Vector2(-15, -4), Vector2(-6, -13), Vector2(8, -12), Vector2(15, 0), Vector2(11, 13), Vector2(-8, 14)]), Color("6b5a42"))
	draw_circle(p + Vector2(-2, -2), 11, Color("2c3a52"))
	draw_arc(p + Vector2(-2, -2), 11, 0, TAU, 26, Color("8fb8e8"), 1.6, true)
	draw_circle(p + Vector2(-2, -2), 6, Color("3d5070"))
	draw_arc(p + Vector2(-2, -2), 6.5, 0, TAU, 22, Color("bcd8ff", .8), 1.8, true)

## A pane between two points of a wall, from one height to another, leaning the way the wall leans.
func _pane(a: Vector2, b: Vector2, c: Color, bars: int) -> void:
	var o: Vector2 = world.cam.get_screen_center_position() if world.cam.is_inside_tree() else world.cam.position
	var up := func(p: Vector2, h: float) -> Vector2: return o + (p - o) * (1 + h * .00105)
	panes.draw_colored_polygon(PackedVector2Array([up.call(a, 14), up.call(b, 14), up.call(b, 68), up.call(a, 68)]), Color(c, .5))
	for i in bars:
		var h := 14 + 54.0 * i / (bars - 1)
		panes.draw_line(up.call(a, h), up.call(b, h), Color(c.lerp(Color.WHITE, .5), .95), 1.4, true)
	for q in [a, b, (a + b) / 2]:
		panes.draw_line(up.call(q, 14), up.call(q, 68), Color(c.lerp(Color.WHITE, .5), .9), 1.6, true)

func _windows() -> void:
	_pane(Vector2(294, 48), Vector2(384, 48), Color("5ab0f0"), 5)
	_pane(Vector2(528, 396), Vector2(528, 512), Color("ff7fae"), 5)
