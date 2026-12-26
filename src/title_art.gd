class_name TitleArt
extends Node2D
## What is behind the title: a wet street at night, the monorail over it, and the name of the game as a neon sign with
## one letter hanging loose. The street is drawn once; only the light on it moves.

const SIGNS := ["EXIT 0", "/bin", "BAR", "404", "ROOT", "NULL", "PORT 80", "OPEN 24/7", "GREP", "SUDO"]
const HOLD := .7                 # how long the emblem of the splash stays

var t := 0.0
var size := Vector2.ZERO
var pair := false
var still := Node2D.new()        # sky, houses, street
var over := Node2D.new()         # rain, hero, sign: every frame
var seen := false                # the emblem comes only once
var emblem: Texture2D = preload("res://assets/splash.png")

func _ready() -> void:
	still.draw.connect(_still)
	over.draw.connect(_live)
	add_child(still)
	add_child(over)

func start(v: Vector2, p: bool) -> void:
	pair = p
	fit(v)
	t = HOLD + .5 if seen else 0.0
	seen = true

## A phone may change the size of the view while the title is up. That is no reason to start again.
func fit(v: Vector2) -> void:
	if size != v:
		size = v
		still.queue_redraw()

func _process(dt: float) -> void:
	if visible:
		t += minf(dt, .05)
		over.queue_redraw()

## Along the street: x to the right, y up from the paving, z away from you.
func at(x: float, y: float, z: float) -> Vector2:
	return Vector2(size.x / 2 + x * 520 / z, size.y * .545 + (190 - y) * 520 / z)

func _face(a: Vector3, b: Vector3, h: float, c: Color) -> void:
	still.draw_colored_polygon(PackedVector2Array([at(a.x, 0, a.z), at(b.x, 0, b.z), at(b.x, h, b.z), at(a.x, h, a.z)]), c)

func _still() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	var v := size
	var eye := at(0, 190, 1000000)
	# the sky: night above, the glow of the city low down
	var bands := [[0.0, Color("05071a")], [.40, Color("151040")], [.80, Color("4a1b60")], [1.0, Color("a5386f")]]
	for i in 3:
		var y0: float = eye.y * bands[i][0]
		var y1: float = eye.y * bands[i + 1][0] + 2
		still.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(v.x, y0), Vector2(v.x, y1), Vector2(0, y1)]), PackedColorArray([bands[i][1], bands[i][1], bands[i + 1][1], bands[i + 1][1]]))
	Art.halo(still, eye - Vector2(0, 60), 420, Color(1, .45, .6, .45))
	still.draw_circle(eye - Vector2(0, 96), 104, Color(1, .62, .60, .85))
	for i in 7:
		still.draw_rect(Rect2(eye.x - 110, eye.y - 128 + i * 20, 220, 3.0 + i * 1.6), Color(.45, .14, .36, .8))
	# far away
	var x := -20.0
	while x < v.x + 20:
		var w := rng.randf_range(16, 44)
		var h := rng.randf_range(30, 150) * (.5 + absf(x - v.x / 2) / v.x)
		still.draw_rect(Rect2(x, eye.y - h, w, h + 6), Color(.10, .055, .18))
		for i in int(w * h / 300):
			still.draw_rect(Rect2(x + rng.randf_range(2, w - 4), eye.y - rng.randf_range(4, h - 3), 2, 3), Color(1, .75, .5, .5))
		x += w
	# the street, wet
	still.draw_polygon(PackedVector2Array([Vector2(0, eye.y), Vector2(v.x, eye.y), Vector2(v.x, v.y), Vector2(0, v.y)]), PackedColorArray([Color("4b1f4e"), Color("4b1f4e"), Color("070817"), Color("070817")]))
	for z in range(150, 2400, 90):
		var y := at(0, 0, z).y
		still.draw_line(Vector2(0, y), Vector2(v.x, y), Color(.6, .7, 1, .05), 1.5)
	for k in [-1, 1]:
		still.draw_line(at(k * 215, 0, 60), at(k * 215, 0, 9000), Color(City.CYAN, .55), 2.5, true)
		still.draw_line(at(k * 222, 0, 60), at(k * 222, 0, 9000), Color(City.CYAN, .12), 9, true)
	for i in 16:
		var z := 170.0 * pow(1.27, i)
		still.draw_colored_polygon(PackedVector2Array([at(-5, 0, z), at(5, 0, z), at(5, 0, z * 1.12), at(-5, 0, z * 1.12)]), Color(1, .9, .75, .30))
	# houses on both sides, the far ones first
	var rows := []
	for k in [-1, 1]:
		var z := 120.0 if k < 0 else 150.0
		while z < 5200:
			var deep := rng.randf_range(170, 330)
			rows.append([k, z, z + deep, rng.randf_range(420, 1000), [City.VIOLET, City.CYAN, City.ROSE, City.TEAL, City.ORANGE, City.GOLD][rng.randi() % 6], rng.randi() % SIGNS.size()])
			z += deep + rng.randf_range(4, 46)
	rows.sort_custom(func(a, b): return a[1] > b[1])
	for r in rows:
		_house(r[0], r[1], r[2], r[3], r[4], SIGNS[r[5]], rng)
	# it is darker where the sign hangs and where the buttons are
	for q in [[0.0, .40, .62, 0.0], [.80, 1.0, 0.0, .72]]:
		var y0: float = v.y * q[0]
		var y1: float = v.y * q[1]
		still.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(v.x, y0), Vector2(v.x, y1), Vector2(0, y1)]), PackedColorArray([Color(.015, .02, .06, q[2]), Color(.015, .02, .06, q[2]), Color(.015, .02, .06, q[3]), Color(.015, .02, .06, q[3])]))

func _house(k: int, z0: float, z1: float, h: float, c: Color, sign_: String, rng: RandomNumberGenerator) -> void:
	var x := k * 262.0
	var far := clampf(1 - z0 / 5200, 0, 1)
	var haze := Color(.30, .11, .30)
	var wall := haze.lerp(Color(.040, .046, .095), .35 + .65 * far)
	_face(Vector3(x, 0, z0), Vector3(x + k * 700, 0, z0), h, wall.darkened(.35))
	_face(Vector3(x, 0, z0), Vector3(x, 0, z1), h, wall)
	var line := Color(c, .25 + .65 * far)
	for q in [[at(x, 0, z0), at(x, h, z0)], [at(x, h, z0), at(x, h, z1)], [at(x, h, z0), at(x + k * 700, h, z0)]]:
		still.draw_line(q[0], q[1], Color(line, line.a * .22), 9 * far + 1, true)
		still.draw_line(q[0], q[1], line, 2.2 * far + .6, true)
	# windows
	var n := int((z1 - z0) / 34)
	for i in n:
		for j in range(3, int(h / 44)):
			if rng.randf() < .42:
				var a := z0 + 12 + i * 34
				var y := j * 44.0
				var w := Color([Color(1, .78, .45), Color(1, .55, .6), Color(.55, .85, 1), c][rng.randi() % 4], rng.randf_range(.25, .85) * (.35 + .65 * far))
				still.draw_colored_polygon(PackedVector2Array([at(x, y, a), at(x, y, a + 17), at(x, y + 24, a + 17), at(x, y + 24, a)]), w)
	# the shop at the bottom, and its light on the paving
	var s0 := z0 + 18
	var s1 := z1 - 18
	still.draw_colored_polygon(PackedVector2Array([at(x, 8, s0), at(x, 8, s1), at(x, 74, s1), at(x, 74, s0)]), Color(c.lerp(Color(1, .85, .6), .4), .16 + .3 * far))
	still.draw_line(at(x, 82, s0), at(x, 82, s1), Color(c, .9 * far), 4 * far + 1, true)
	still.draw_polygon(PackedVector2Array([at(x, 0, s0), at(x, 0, s1), at(x - k * 190, 0, s1), at(x - k * 190, 0, s0)]), PackedColorArray([Color(c, .30 * far), Color(c, .30 * far), Color(c, 0), Color(c, 0)]))
	# a sign that sticks out over the pavement
	if z0 > (620 if k < 0 else 330) and z0 < 2600 and rng.randf() < .8:
		var q := at(x - k * 34, 250, z0)
		var f := 520 / z0
		var w := 46 * f
		var hh := sign_.length() * 30 * f + 14 * f
		var r := Rect2(q.x - w / 2, q.y - hh, w, hh)
		Art.halo(still, r.get_center(), hh * .9, Color(c, .28))
		still.draw_rect(r, Color(.03, .03, .07, .95))
		still.draw_rect(r, Color(c, .95), false, maxf(1, 2.4 * f))
		for i in sign_.length():
			Art.text(still, G.bold, Vector2(q.x, r.position.y + (30 + i * 30) * f), sign_[i], maxi(6, int(28 * f)), c.lerp(Color.WHITE, .35), 1)

# ------------------------------------------------------------------ what moves

func _live() -> void:
	var v := size
	if v == Vector2.ZERO:
		return
	var on := clampf((t - HOLD) / .7, 0, 1)
	_lights()
	_rail()
	_hero()
	_rain()
	_name()
	if on < 1:
		# out of the splash: the lights of the city come on behind the emblem
		over.draw_rect(Rect2(Vector2.ZERO, v), Color(.02, .022, .06, 1 - on * on))
		var s := 1 + on * on * .5
		var box := Vector2(720, 1280) * s
		over.draw_texture_rect(emblem, Rect2(v / 2 - box / 2, box), false, Color(1, 1, 1, 1 - smoothstep(0, .8, on)))

## Everything that travels along the street comes out of the distance and leaves behind you, or the other way round, and
## starts again only where it can't be seen: closer than this, or so far off that it is smaller than a dot.
const CLOSE := 42.0

## How far away something is after so many seconds. It slows down as it comes near, so that it can be seen going by.
static func way(secs: float, from: float, ease_: float, k: float) -> float:
	return (from + ease_) * exp(k * secs) - ease_

## Light running along the paving, as in the city: a small bright head, and a tail that fades out behind it. The lanes on
## the left lead away from you, those on the right towards you.
func _lights() -> void:
	const EASE := 420.0
	const K := .24
	const FAR := 14000.0
	var secs := log((FAR + EASE) / (CLOSE - 10 + EASE)) / K
	for i in 14:
		var k := -1 if i % 2 else 1
		var lane := i / 2 % 3
		var u := fposmod(t + i * secs * .381966, secs)
		var z := way(u if k < 0 else secs - u, CLOSE - 10, EASE, K)
		var x: float = k * [62, 112, 162][lane]
		var c: Color = [City.CYAN, City.ROSE, City.GOLD, City.TEAL][i * 3 % 4]
		var dim := 1 - smoothstep(2500, 9000, z)
		# the tail is behind it, whichever way it goes
		for j in 10:
			var a := maxf(CLOSE, z + k * 14.0 * j)
			var b := maxf(CLOSE, z + k * 14.0 * (j + 1))
			if a != b:
				var w := 2.4 - .12 * j
				var ca := Color(c, .8 * dim * (1 - j / 10.0))
				var cb := Color(c, .8 * dim * (1 - (j + 1) / 10.0))
				over.draw_primitive(PackedVector2Array([at(x - w, 0, a), at(x + w, 0, a), at(x + w, 0, b), at(x - w, 0, b)]), PackedColorArray([ca, ca, cb, cb]), PackedVector2Array())
		if z > CLOSE:
			var f := 520 / z
			over.draw_set_transform(at(x, 0, z), 0, Vector2(1, .55))
			over.draw_circle(Vector2.ZERO, 2.9 * f, Color(c.lerp(Color.WHITE, .6), dim))
			over.draw_set_transform(Vector2.ZERO)

## The line over the street, with one train at a time: one comes in over your head, and when it is gone another leaves.
## From down here the rail is in front of the train that rides on it, so it is drawn last.
func _rail() -> void:
	const X := -92.0
	const Y := 470.0
	const EASE := 1500.0
	const K := .16
	const FAR := 20000.0
	const LONG := CARS * 122.0
	const REST := 2.5
	for z: float in [2600.0, 1500.0, 860.0, 480.0]:
		var a := at(X, Y, z)
		var f := 520 / z
		over.draw_line(a, at(-232, Y, z), Color(.09, .08, .17), 13 * f)
		over.draw_line(at(-232, Y, z), at(-232, 0, z), Color(.09, .08, .17), 17 * f)
		over.draw_line(at(-226, Y, z), at(-226, 0, z), Color(City.CYAN, .35), maxf(1, 1.6 * f))
	var secs := log((FAR + EASE) / (CLOSE - LONG + EASE)) / K
	var now := t + secs * .62
	var n := int(now / (secs + REST))
	var u := fmod(now, secs + REST)
	if u < secs:
		_train(way(u if n % 2 else secs - u, CLOSE - LONG, EASE, K), n % 2 == 0, [City.ROSE, City.GOLD, City.CYAN][n % 3], X, Y)
	const END := 60000.0
	over.draw_colored_polygon(PackedVector2Array([at(X - 10, Y, CLOSE), at(X + 10, Y, CLOSE), at(X + 10, Y, END), at(X - 10, Y, END)]), Color(.08, .075, .16))
	over.draw_colored_polygon(PackedVector2Array([at(X + 10, Y, CLOSE), at(X + 10, Y + 18, CLOSE), at(X + 10, Y + 18, END), at(X + 10, Y, END)]), Color(.12, .11, .23))
	over.draw_line(at(X + 10, Y, CLOSE), at(X + 10, Y, END), Color(City.CYAN, .9), 2, true)
	over.draw_line(at(X - 10, Y, CLOSE), at(X - 10, Y, END), Color(City.CYAN, .35), 1.5, true)

const CARS := 4

## A train astride the rail, its nearest end at z. Coming, it shows its lamps; leaving, its tail lights.
func _train(z: float, coming: bool, c: Color, x: float, y: float) -> void:
	const W := 34.0
	var y0 := y + 5
	var y1 := y0 + 66
	for i in range(CARS - 1, -1, -1):
		var z1 := z + i * 122 + 112
		if z1 <= CLOSE:
			continue
		var z0 := maxf(CLOSE, z + i * 122)
		var f := 520 / z0
		var thin := minf(1, 3 * f) * (1 - smoothstep(14000, 20000, z0))          # a line can't be thinner than a dot, so far off it gets fainter instead
		var body := Color(.10, .10, .19)
		_quad([at(x + W, y0, z0), at(x + W, y0, z1), at(x + W, y1, z1), at(x + W, y1, z0)], body)
		_quad([at(x - W, y0, z0), at(x + W, y0, z0), at(x + W, y0, z1), at(x - W, y0, z1)], Color(.05, .05, .11))
		var g0 := z0 + minf(8, (z1 - z0) * .2)
		var g1 := z1 - minf(8, (z1 - z0) * .2)
		_quad([at(x + W, y0 + 24, g0), at(x + W, y0 + 24, g1), at(x + W, y1 - 12, g1), at(x + W, y1 - 12, g0)], Color(1, .84, .56, .9 * thin))
		_quad([at(x - W, y0, z0), at(x + W, y0, z0), at(x + W, y1, z0), at(x - W, y1, z0)], body.lightened(.05))
		var edge := Color(c, thin)
		over.draw_polyline(PackedVector2Array([at(x - W, y1, z0), at(x + W, y1, z0), at(x + W, y0, z0), at(x - W, y0, z0), at(x - W, y1, z0)]), edge, clampf(2 * f, 1, 7), true)
		for k in [-W, W]:
			over.draw_line(at(x + k, y0, z0), at(x + k, y0, z1), edge, clampf(2.4 * f, 1, 8), true)
		if i == 0 and z > CLOSE:
			_quad([at(x - W + 7, y0 + 32, z0), at(x + W - 7, y0 + 32, z0), at(x + W - 7, y1 - 9, z0), at(x - W + 7, y1 - 9, z0)], Color(1, .84, .56, .55 * thin))
			var lamp := Color(1, .95, .8) if coming else Color(1, .22, .30)
			for k in [-23, 23]:
				Art.halo(over, at(x + k, y0 + 15, z0), 34 * f, Color(lamp, .8 * thin))
				over.draw_circle(at(x + k, y0 + 15, z0), 4.5 * f, lamp.lerp(Color.WHITE, .7 if coming else .15))

## Four corners filled in. Unlike a polygon, it does not mind being too small to see.
func _quad(q: Array, c: Color) -> void:
	over.draw_primitive(PackedVector2Array(q), PackedColorArray([c, c, c, c]), PackedVector2Array())

func _hero() -> void:
	var p := Vector2(size.x / 2, size.y * .725)
	Art.halo(over, p, 250, Color(Art.BLUE, .20))
	for i in 2:
		var k := fmod(t * .28 + i * .5, 1.0)
		over.draw_set_transform(p + Vector2(0, 40), 0, Vector2(1, .30))
		over.draw_arc(Vector2.ZERO, 50 + k * 420, 0, TAU, 80, Color(Art.BLUE, (1 - k) * .55 * smoothstep(0, .12, k)), 3, true)
	over.draw_set_transform(Vector2.ZERO)
	var who := [["TRACE", p, 50.0]]
	if pair:
		who = [["TRACE", p - Vector2(66, 0), 50.0], ["TEMP", p + Vector2(78, 8), 42.0]]
	for w in who:
		var lk: Dictionary = Data.LOOK[w[0]].duplicate()
		if w[0] == "TEMP": lk.ctx = .4
		# standing on its own light in the wet street
		var c: Color = lk.col
		for i in 5:
			over.draw_rect(Rect2(w[1].x - w[2] * (.9 - i * .1), w[1].y + w[2] + 8 + i * 13, w[2] * (1.8 - i * .2), 6), Color(c, .24 - i * .042))
		Art.actor(over, w[1] + Vector2(0, sin(t * 1.6 + w[2]) * 3), lk, w[2], t)

func _rain() -> void:
	for i in 70:
		var s := fmod(i * 73.13, 1.0) * .8 + .5
		var x := fposmod(i * 97.7 - t * 60 * s, size.x + 60) - 20
		var y := fposmod(i * 211.3 + t * 1050 * s, size.y + 80) - 60
		over.draw_line(Vector2(x, y), Vector2(x - 3 * s, y + 34 * s), Color(.75, .86, 1, .10 + .10 * s), 1.2 * s)

## The name, a letter at a time. The R has come off its screw.
func _name() -> void:
	var top := size.y * .115
	var s := 118
	var k := t - HOLD - .35
	for row in 2:
		var word: String = ["DANGLING", "POINTER"][row]
		var w := G.disp.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
		var x := (size.x - w - 14 * row) / 2
		var y := top + 78 + row * 118
		for i in word.length():
			var lw := G.disp.get_string_size(word[i], HORIZONTAL_ALIGNMENT_LEFT, -1, s).x
			var on := _lit(k - (row * 8 + i) * .055, row * 8 + i)
			var c: Color = City.CYAN if row == 0 else Color(1, .42, .62)
			if row == 1 and i == 6:
				# swings, less and less, and never quite stops
				var u := maxf(0, k - 1.0)
				var a := 0.0 if u <= 0 else .21 - cos(u * 3.1) * (.17 * exp(-u * .5) + .04)
				x += 14
				var pin := Vector2(x + 9, y - 80)
				_letter(word[i], pin, Vector2(-9, 80), a * minf(1, u * 6), s, c, on * (1 - .35 * maxf(0, sin(t * 1.7) * sin(t * 2.9))))
				over.draw_circle(pin, 4.5, Color(.75, .8, .95, on))
				over.draw_circle(pin, 2, Color(.2, .2, .3, on))
			else:
				_letter(word[i], Vector2(x, y), Vector2.ZERO, 0, s, c, on)
			x += lw

## A tube that stutters before it burns.
func _lit(k: float, i: int) -> float:
	if k <= 0: return 0.0
	if k < .28: return .9 if int(k * 34 + i) % 3 == 0 else .15
	return 1.0

func _letter(ch: String, p: Vector2, o: Vector2, a: float, s: int, c: Color, on: float) -> void:
	over.draw_set_transform(p, a)
	var mid := o + Vector2(G.disp.get_string_size(ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s).x / 2, -s * .36)
	Art.halo(over, mid, 105, Color(c, .26 * on))
	over.draw_string(G.disp, o + Vector2(5, 7), ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(.01, .01, .04, .85))
	over.draw_string_outline(G.disp, o, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 16, Color(c, .20 * on))
	over.draw_string_outline(G.disp, o, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s, 7, Color(c, .25 + .75 * on))
	over.draw_string(G.disp, o, ch, HORIZONTAL_ALIGNMENT_LEFT, -1, s, Color(.12, .11, .22).lerp(c.lerp(Color.WHITE, .82), on))
	over.draw_set_transform(Vector2.ZERO)
