class_name CaseBoard
extends Ui
## TRACE's case board, over the whole screen: polaroids, sticky notes and red string (data/board.txt). It fills up as the
## main case goes on, and what is new since the last look goes up while you watch.

signal closed

const COLS := 5
const ROWS := 7
const CORK := Color("6e4a2c")
const PAPER := [Color("ffe27a"), Color("ffb3c4"), Color("a8e6b8"), Color("a9d8ff")]
const RED := Color("e8283f")
const HAND := Color("241a16")

var up: Array = []               # the pins that are on it
var at := {}                     # pin id -> when it goes up, for the new ones
var read := ""                   # the pin whose text is shown
var dots: Array = []             # the grain of the cork
var played := {}

## The pins that belong on the board at this point of the story.
static func pins() -> Array:
	return Content.pins.filter(func(p): return G.cond(p.c))

func _init() -> void:
	super()
	visible = false
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 420:
		dots.append([Vector2(rng.randf(), rng.randf()), rng.randf_range(1.2, 3.4), rng.randf() < .5])

func open() -> void:
	up = pins()
	at.clear()
	played.clear()
	read = ""
	t = 0
	appear = 0
	var k := 0
	for p in up:
		if not G.flags.has("pin_" + p.id):
			at[p.id] = .45 + k * .28
			k += 1
			G.flags["pin_" + p.id] = true
	visible = true

func close() -> void:
	Snd.play("open", -8, .8)
	hits.clear()
	visible = false
	closed.emit()

func handles() -> bool:
	return super() and appear > .5

## 0 not up yet, 1 up.
func _grown(id: String) -> float:
	return clampf((t - at[id]) / .22, 0, 1) if at.has(id) else 1.0

func frame() -> Rect2:
	return Rect2(14, top() + 66, view().x - 28, view().y - top() - bot() - 66 - 262)

func _spot(p: Dictionary) -> Vector2:
	var f := frame().grow(-20)
	var h := hash(p.id)
	var cell := Vector2(f.size.x / COLS, f.size.y / ROWS)
	return f.position + (p.at + Vector2(.5, .5)) * cell + Vector2(h % 9 - 4, (h / 9) % 13 - 6)

func _lean(p: Dictionary) -> float:
	return (hash(p.id + "x") % 100 - 50) / 50.0 * .07

func _draw() -> void:
	begin()
	var v := view()
	draw_rect(Rect2(Vector2.ZERO, v), Color(.012, .014, .024, appear))
	Art.text(self, G.disp, Vector2(v.x / 2, top() + 46), "CASE BOARD", 36, Color(1, 1, 1, .95 * appear), 1)
	var f := frame()
	draw_rect(f, CORK)
	for d in dots:
		draw_circle(f.position + d[0] * f.size, d[1], Color(0, 0, 0, .16) if d[2] else Color(1, .85, .6, .10))
	draw_rect(f, Color("2c1a0e"), false, 12)
	draw_rect(f.grow(3), Color("a87848"), false, 2)
	for p in up:
		var k := _grown(p.id)
		if k > 0:
			_pin(p, k)
		if at.has(p.id) and t >= at[p.id] and not played.has(p.id):
			played[p.id] = true
			Snd.play("step", -4, 1.3)
	_tie()
	if G.step >= Content.index_of("epilogue"):
		draw_set_transform(f.get_center(), -.16)
		draw_rect(Rect2(-230, -62, 460, 124), Color(.95, .95, .9, .88))
		draw_rect(Rect2(-230, -62, 460, 124), RED, false, 8)
		Art.text(self, G.disp, Vector2(0, 28), "SOLVED", 86, RED, 1)
		draw_set_transform(Vector2.ZERO)
	_below(v, f)

## What it all means: the pin you tapped, or the story so far.
func _below(v: Vector2, f: Rect2) -> void:
	var r := Rect2(14, f.end.y + 14, v.x - 28, 154)
	var head := "THE CASE SO FAR"
	var s: String = Cases.story()[-1][1]
	if G.step >= Content.index_of("epilogue"):
		s = "Everybody is saved, and O3 has stopped. The case is closed."
	for p in up:
		if p.id == read:
			head = (p.name if p.name != "" else p.what).to_upper()
			s = p.text
	Art.panel(self, r, Art.AMBER, Color(.05, .05, .07, .97), 10)
	Art.text(self, G.bold, r.position + Vector2(20, 30), head, fit(G.bold, head, 18, r.size.x - 40), Art.AMBER)
	var n := 21
	while n > 15 and G.font.get_multiline_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 40, n).y > 108:
		n -= 1
	para(r.position + Vector2(20, 38), s, r.size.x - 40, n, Color(1, 1, 1, .95))
	btn(Rect2(14, r.end.y + 12, v.x - 28, 74), "Back", close, Color("ff7080"), 25)

func _pin(p: Dictionary, k: float) -> void:
	var c := _spot(p)
	var g := 1.0 + (1 - k) * .7
	var a := _lean(p)
	var me: bool = p.id == read
	var size := Vector2(114, 102) if p.note else Vector2(112, 124)
	draw_set_transform(c + Vector2(4, 6), a, Vector2(g, g))
	draw_rect(Rect2(-size / 2, size), Color(0, 0, 0, .35 * k))
	draw_set_transform(c, a, Vector2(g, g))
	if p.note:
		draw_rect(Rect2(-size / 2, size), Color(PAPER[int(p.at.x + p.at.y * 3) % 4], k))
		draw_rect(Rect2(-size / 2, Vector2(size.x, 16)), Color(0, 0, 0, .06 * k))
		var n := 18
		while n > 11 and (G.bold.get_multiline_string_size(p.what, HORIZONTAL_ALIGNMENT_CENTER, size.x - 10, n).y > size.y - 24 or _widest(p.what, n) > size.x - 10):
			n -= 1
		var h := G.bold.get_multiline_string_size(p.what, HORIZONTAL_ALIGNMENT_CENTER, size.x - 10, n).y
		draw_multiline_string(G.bold, Vector2(-size.x / 2 + 5, -h / 2 + 5 + G.bold.get_ascent(n)), p.what, HORIZONTAL_ALIGNMENT_CENTER, size.x - 10, n, -1, Color(HAND, k))
	else:
		draw_rect(Rect2(-size / 2, size), Color(.95, .94, .90, k))
		var pic := Rect2(-48, -54, 96, 84)
		draw_rect(pic, Color(.045, .06, .11, k))
		if Data.LOOK.has(p.what):
			Art.halo(self, Vector2(0, -12), 44 * k, Color(Data.LOOK[p.what].col, .35))
			draw_set_transform(Vector2.ZERO)
			Art.actor(self, c + Vector2(0, -12).rotated(a), Data.LOOK[p.what], 24 * g, 0.0, {"shadow": false})
			draw_set_transform(c, a, Vector2(g, g))
		else:
			_picture(p.what)
		Art.text(self, G.bold, Vector2(0, 51), p.name, fit(G.bold, p.name, 17, 104), Color(HAND, k), 1)
	if me:
		draw_rect(Rect2(-size / 2, size).grow(3), Color(1, 1, 1, .95), false, 3)
	draw_set_transform(Vector2.ZERO)
	if k >= 1:
		hit(Rect2(c - size / 2, size), func():
			read = "" if read == p.id else p.id
			Snd.play("blip", -8))

func _widest(s: String, n: int) -> float:
	var w := 0.0
	for x in s.split(" "):
		w = maxf(w, G.bold.get_string_size(x, HORIZONTAL_ALIGNMENT_LEFT, -1, n).x)
	return w

## Things that aren't somebody, 96 x 84 around (0, -12).
func _picture(what: String) -> void:
	var o := Vector2(0, -12)
	match what:
		"outline":
			draw_rect(Rect2(-48, 2, 96, 28), Color(.10, .12, .18))
			draw_polyline(Art.closed(Art.poly(6, 25, .3, o)), Color(.95, .97, 1), 3, true)
			draw_rect(Rect2(20, 12, 15, 9), Color("ffcf6b"))
		"truck":
			draw_rect(Rect2(-40, -34, 50, 36), Color(.93, .95, .98))
			draw_rect(Rect2(12, -22, 24, 24), Color(.80, .85, .92))
			draw_rect(Rect2(20, -18, 14, 10), Color(.15, .22, .34))
			for x in [-26, 0, 26]:
				draw_circle(Vector2(x, 5), 8, Color(.02, .02, .03))
				draw_circle(Vector2(x, 5), 4, Color(.5, .55, .62))
			draw_line(Vector2(-46, 13), Vector2(46, 13), Color(.35, .40, .5), 2)
		"crates":
			for b in [Rect2(-38, -10, 34, 28), Rect2(0, -10, 34, 28), Rect2(-20, -40, 34, 28)]:
				draw_rect(b, Color("a8743c"))
				draw_rect(b, Color("e8b878"), false, 2)
				draw_line(b.position, b.end, Color("e8b878"), 2)
		"island":
			draw_rect(Rect2(-48, 4, 96, 26), Color("123a5c"))
			draw_colored_polygon(PackedVector2Array([Vector2(-34, 8), Vector2(-20, -4), Vector2(22, -4), Vector2(36, 8)]), Color("3a4458"))
			draw_rect(Rect2(-9, -42, 18, 38), Color(.75, .84, 1))
			draw_rect(Rect2(-15, -20, 30, 16), Color(.55, .66, .88))
			draw_circle(Vector2(0, -44), 6, Color("fff2b0"))
			for x in 4:
				draw_line(Vector2(-40 + x * 22, 18), Vector2(-28 + x * 22, 18), Color("4a90c0"), 2)
		"book":
			draw_colored_polygon(PackedVector2Array([Vector2(0, -34), Vector2(-38, -40), Vector2(-38, 12), Vector2(0, 18)]), Color("f0e4c4"))
			draw_colored_polygon(PackedVector2Array([Vector2(0, -34), Vector2(38, -40), Vector2(38, 12), Vector2(0, 18)]), Color("e0d2ac"))
			for i in 5:
				draw_line(Vector2(-32, -30 + i * 9), Vector2(-6, -26 + i * 9), Color("7a6040"), 2)
				draw_line(Vector2(6, -26 + i * 9), Vector2(32, -30 + i * 9), Color("7a6040"), 2)
			draw_line(Vector2(0, -34), Vector2(0, 18), Color("7a6040"), 2)
		"key":
			var gold := Color("ffd35c")
			draw_arc(Vector2(-20, -12), 13, 0, TAU, 28, gold, 6, true)
			draw_line(Vector2(-7, -12), Vector2(34, -12), gold, 6)
			draw_line(Vector2(20, -12), Vector2(20, 2), gold, 6)
			draw_line(Vector2(31, -12), Vector2(31, 0), gold, 6)

## Red string from pin to pin, sagging a little, with the pins on top.
func _tie() -> void:
	var on := {}
	for p in up:
		on[p.id] = p
	for s in Content.strings:
		if not (on.has(s[0]) and on.has(s[1])):
			continue
		var k := minf(_line(s[0]), _line(s[1]))
		if k <= 0:
			continue
		var a := _head(on[s[0]])
		var b := _head(on[s[1]])
		var hot: bool = read != "" and read in s
		var pts := PackedVector2Array()
		for i in 13:
			var q := i / 12.0 * k
			pts.append(a.lerp(b, q) + Vector2(0, sin(q * PI) * 10))
		var under := PackedVector2Array()
		for q in pts: under.append(q + Vector2(1, 3))
		draw_polyline(under, Color(0, 0, 0, .3), 3, true)
		draw_polyline(pts, RED.lightened(.35) if hot else Color(RED, .85), 4.0 if hot else 2.4, true)
	for p in up:
		if _grown(p.id) >= 1:
			var c := _head(p)
			draw_circle(c + Vector2(1, 3), 6, Color(0, 0, 0, .35))
			draw_circle(c, 6, RED, true, -1, true)
			draw_circle(c - Vector2(2, 2), 2, Color(1, .8, .8))

func _line(id: String) -> float:
	return clampf((t - at[id] - .22) / .3, 0, 1) if at.has(id) else 1.0

func _head(p: Dictionary) -> Vector2:
	return _spot(p) + Vector2(0, -44 if p.note else -55).rotated(_lean(p))
