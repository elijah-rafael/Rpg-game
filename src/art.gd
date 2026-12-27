class_name Art
## Everything visible is drawn from geometry. These helpers give it one consistent neon look.

const BLUE := Color("4aa8ff")
const AMBER := Color("ffb545")
const INK := Color("070a12")

static func poly(n: int, r: float, rot := 0.0, c := Vector2.ZERO) -> PackedVector2Array:
	var p := PackedVector2Array()
	for i in n:
		p.append(c + Vector2.from_angle(rot + TAU * i / n) * r)
	return p

static func closed(p: PackedVector2Array) -> PackedVector2Array:
	var q := p.duplicate()
	q.append(p[0])
	return q

static func neon(ci: CanvasItem, p: PackedVector2Array, col: Color, w := 2.0, glow := 1.0) -> void:
	if glow > 0:
		ci.draw_polyline(p, Color(col, .07 * glow * col.a), w * 6)
		ci.draw_polyline(p, Color(col, .16 * glow * col.a), w * 3)
	ci.draw_polyline(p, Color(col.lerp(Color.WHITE, .25), col.a), w, true)

static func line(ci: CanvasItem, a: Vector2, b: Vector2, col: Color, w := 2.0, glow := 1.0) -> void:
	neon(ci, PackedVector2Array([a, b]), col, w, glow)

static func halo(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	ci.draw_texture_rect(G.glow, Rect2(c - Vector2(r, r), Vector2(r, r) * 2), false, col)

static func text(ci: CanvasItem, f: Font, p: Vector2, s: String, size: int, col: Color, align := 0, w := -1.0) -> void:
	# align: 0 left, 1 centred on p.x, 2 ends at p.x
	if align > 0:
		var tw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		p.x -= tw * .5 * align
	ci.draw_string(f, p, s, HORIZONTAL_ALIGNMENT_LEFT, w, size, col)

## Big words that swell and shrink. Every size a font is ever drawn in keeps a picture of its letters in memory, so these
## are drawn in one size and scaled. Leaves the transform of ci at zero.
static func swell(ci: CanvasItem, f: Font, p: Vector2, s: String, size: int, k: float, col: Color) -> void:
	ci.draw_set_transform(p, 0, Vector2(k, k))
	text(ci, f, Vector2.ZERO, s, size, col, 1)
	ci.draw_set_transform(Vector2.ZERO)

static func panel(ci: CanvasItem, r: Rect2, col: Color, fill := Color(.025, .035, .065, .94), cut := 12.0) -> void:
	var p := PackedVector2Array([r.position + Vector2(cut, 0), Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y - cut),
		r.end - Vector2(cut, 0), Vector2(r.position.x, r.end.y), r.position + Vector2(0, cut)])
	ci.draw_colored_polygon(p, fill)
	neon(ci, closed(p), Color(col, .85), 1.6, .8)

static func shape(kind: String, r: float) -> PackedVector2Array:
	match kind:
		"square":
			var k := r * .86
			var c := r * .2
			return PackedVector2Array([Vector2(-k + c, -k), Vector2(k - c, -k), Vector2(k, -k + c), Vector2(k, k - c), Vector2(k - c, k), Vector2(-k + c, k), Vector2(-k, k - c), Vector2(-k, -k + c)])
		"tri": return poly(3, r * 1.12, -PI / 2)
		"tri_down": return poly(3, r * 1.12, PI / 2)
		"diamond": return poly(4, r * 1.08, 0)
		"pent": return poly(5, r, -PI / 2)
		"hex": return poly(6, r, 0)
		"hexv": return poly(6, r, PI / 6)
		"oct": return poly(8, r, PI / 8)
		"circle": return poly(28, r * .95)
		"bar":
			return PackedVector2Array([Vector2(-r * .55, -r * 1.1), Vector2(r * .55, -r * 1.1), Vector2(r * .55, r * 1.1), Vector2(-r * .55, r * 1.1)])
		"wide":
			return PackedVector2Array([Vector2(-r * 1.2, -r * .6), Vector2(r * 1.2, -r * .6), Vector2(r * 1.2, r * .6), Vector2(-r * 1.2, r * .6)])
		"cross":
			var a := r * .36
			return PackedVector2Array([Vector2(-a, -r), Vector2(a, -r), Vector2(a, -a), Vector2(r, -a), Vector2(r, a), Vector2(a, a), Vector2(a, r), Vector2(-a, r), Vector2(-a, a), Vector2(-r, a), Vector2(-r, -a), Vector2(-a, -a)])
		"chevron":
			return PackedVector2Array([Vector2(r, 0), Vector2(-r * .1, r * .9), Vector2(-r * .8, r * .9), Vector2(r * .15, 0), Vector2(-r * .8, -r * .9), Vector2(-r * .1, -r * .9)])
		"star":
			var p := PackedVector2Array()
			for i in 16:
				p.append(Vector2.from_angle(TAU * i / 16) * (r if i % 2 == 0 else r * .7))
			return p
		"trap":
			return PackedVector2Array([Vector2(-r * .6, -r * .8), Vector2(r * .6, -r * .8), Vector2(r, r * .8), Vector2(-r, r * .8)])
		"cat":
			return PackedVector2Array([Vector2(-r * .75, -r), Vector2(-r * .3, -r * .5), Vector2(r * .3, -r * .5), Vector2(r * .75, -r), Vector2(r * .8, r * .35), Vector2(r * .35, r * .8), Vector2(-r * .35, r * .8), Vector2(-r * .8, r * .35)])
		"shield":
			return PackedVector2Array([Vector2(-r, -r * .8), Vector2(0, -r), Vector2(r, -r * .8), Vector2(r * .85, r * .3), Vector2(0, r * 1.05), Vector2(-r * .85, r * .3)])
	return poly(6, r, 0)

## look = {shape, col, in: inner glyph, col2}
static func actor(ci: CanvasItem, c: Vector2, look: Dictionary, r: float, t: float, o := {}) -> void:
	var col: Color = look.get("col", Color.WHITE)
	var dim: float = o.get("dim", 1.0)
	var flash: float = o.get("flash", 0.0)
	var rot: float = o.get("rot", 0.0)
	var sq: Vector2 = o.get("scale", Vector2.ONE)
	col = col.lerp(Color.WHITE, flash)
	col = Color(col.r * dim, col.g * dim, col.b * dim, col.a)
	if o.get("shadow", true):
		ci.draw_set_transform(c + Vector2(0, r * .95), 0, Vector2(1, .35))
		ci.draw_circle(Vector2.ZERO, r * .95, Color(0, 0, 0, .45))
		ci.draw_set_transform(Vector2.ZERO)
	halo(ci, c, r * 2.7, Color(col, .30 * dim))
	ci.draw_set_transform(c, rot, sq)
	var p := shape(look.get("shape", "circle"), r)
	var hurt: int = o.get("hurt", 0)
	if hurt > 0:
		_wreck(ci, look, p, r, t, col, hurt)
		ci.draw_set_transform(Vector2.ZERO)
		return
	ci.draw_colored_polygon(p, INK.lerp(col, .13 + flash * .5))
	inner(ci, look, r, t, col)
	neon(ci, closed(p), col, maxf(1.8, r * .085), 1.0)
	ci.draw_set_transform(Vector2.ZERO)

const WARN := Color("ffd23a")    # half gone
const DIRE := Color("ff4457")    # a quarter left

## Somebody who has been hit too often: a corner is broken off and the pieces hang about, and cracks run through what
## is left. 1 is half their health, 2 a quarter: then there is more missing, and they flicker.
static func _wreck(ci: CanvasItem, look: Dictionary, p: PackedVector2Array, r: float, t: float, col: Color, hurt: int) -> void:
	var bad := hurt > 1
	var hot := DIRE if bad else WARN
	var w := maxf(1.8, r * .085)
	halo(ci, Vector2.ZERO, r * 2.2, Color(hot, (.34 + .16 * sin(t * 6)) if bad else .20))
	if bad and (fmod(t, 2.3) < .09 or absf(fmod(t, 2.3) - .2) < .05):
		col = Color(col.r * .35, col.g * .35, col.b * .35, col.a)
	# what has broken off, as a jagged bite out of the outline
	var bites := [PackedVector2Array([Vector2(1.6, -1.6), Vector2(.18, -1.6), Vector2(.30, -.92), Vector2(.52, -.78), Vector2(.46, -.44), Vector2(.80, -.36), Vector2(.92, -.05), Vector2(1.6, -.1)])]
	var tri: bool = look.get("shape", "") == "tri"
	if tri:
		# its corners are at the bottom
		bites[0] = Transform2D(0, Vector2(1, -1), 0, Vector2(.05, 0)) * bites[0]
	if bad:
		bites.append(PackedVector2Array([Vector2(-1.6, 1.6), Vector2(-.22, 1.6), Vector2(-.28, .98), Vector2(-.50, .84), Vector2(-.42, .56), Vector2(-.74, .50), Vector2(-.84, .16), Vector2(-1.6, .2)]))
	var left := [p]
	for b in bites:
		var out: Array = Geometry2D.clip_polygons(left[0], Transform2D(0, Vector2(r, r), 0, Vector2.ZERO) * b)
		if not out.is_empty():
			out.sort_custom(func(x, y): return _size(x) > _size(y))
			left = [out[0]]
	var body: PackedVector2Array = left[0]
	ci.draw_colored_polygon(body, INK.lerp(col, .10))
	inner(ci, look, r * .96, t * (.4 if bad else .8), Color(col, col.a * (.65 if bad else .85)))
	# cracks, from the breaks inwards
	var cracks := [[Vector2(.48, -.50), Vector2(.20, -.34), Vector2(.26, -.06), Vector2(-.06, .10), Vector2(-.02, .42)], [Vector2(.20, -.34), Vector2(-.12, -.48), Vector2(-.30, -.34)]]
	if bad:
		cracks.append_array([[Vector2(-.44, .54), Vector2(-.30, .22), Vector2(-.52, -.02), Vector2(-.34, -.34), Vector2(-.50, -.62)], [Vector2(-.06, .10), Vector2(.28, .30), Vector2(.36, .66)]])
	for c in cracks:
		var q := Transform2D(0, Vector2(r, r), 0, Vector2.ZERO) * PackedVector2Array(c)
		ci.draw_polyline(q, Color(.01, .01, .02, .9), maxf(3, r * .13), true)
		ci.draw_polyline(q, Color(hot.lerp(Color.WHITE, .25), .95), maxf(1.3, r * .05), true)
	neon(ci, closed(body), col, w, 1.0)
	# the pieces: they drift off, blink out and start again
	for i in (7 if bad else 4):
		var k := fposmod(t * (.42 if bad else .28) + i * .371, 1.0)
		var from := Vector2(.72, .5 if tri else -.66) if i % 2 == 0 or not bad else Vector2(-.66, .74)
		var d := (from + Vector2(sin(i * 2.4) * .3, cos(i * 1.7) * .3)) * r + from.normalized() * r * .75 * k
		var z := maxf(2.2, r * (.15 - .015 * i)) * (1 - k * .4)
		ci.draw_rect(Rect2(d - Vector2(z, z) / 2, Vector2(z, z)), Color(hot if i % 3 == 0 else col, 1 - k))

static func _size(p: PackedVector2Array) -> float:
	var a := 0.0
	for i in p.size():
		a += p[i].cross(p[(i + 1) % p.size()])
	return absf(a)

## The colour of somebody's health, wherever it is shown.
static func hp_col(hurt: int) -> Color:
	return [Color("62e08a"), WARN, DIRE][hurt]

static func arc(ci: CanvasItem, r: float, a0: float, a1: float, col: Color, w: float, c := Vector2.ZERO) -> void:
	ci.draw_arc(c, r, a0, a1, 24, col, w, true)

static func inner(ci: CanvasItem, look: Dictionary, r: float, t: float, col: Color) -> void:
	var w := maxf(1.2, r * .055)
	var soft := Color(col, .55 * col.a)
	var hot := Color(col.lerp(Color.WHITE, .45), col.a)
	match look.get("in", ""):
		"radar":
			ci.draw_circle(Vector2.ZERO, r * .6, Color(col, .10))
			arc(ci, r * .6, 0, TAU, soft, w)
			arc(ci, r * .3, 0, TAU, Color(col, .3), w * .8)
			var a := fmod(t * 2.2, TAU)
			for i in 7:
				var a1 := a - i * .16
				ci.draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2.from_angle(a1) * r * .6, Vector2.from_angle(a1 - .17) * r * .6]), Color(col, .42 - i * .055))
			ci.draw_line(Vector2.ZERO, Vector2.from_angle(a) * r * .6, hot, w * 1.2, true)
			var pr := fmod(t * .55, 1.0)
			arc(ci, r * .6 * pr, 0, TAU, Color(hot, (1 - pr) * .8), w)
			var b := Vector2(r * .26, -r * .24)
			var fade := clampf(1.0 - fposmod(a - b.angle(), TAU) / TAU * 1.4, 0, 1)
			ci.draw_circle(b, r * .07, Color(1, 1, 1, fade))
		"prompt":  # TEMP: a blinking cursor, and a context window that fills up
			var full: float = look.get("ctx", .4)
			ci.draw_rect(Rect2(-r * .42, r * .36, r * .84 * full, r * .1), soft)
			ci.draw_rect(Rect2(-r * .42, r * .36, r * .84, r * .1), Color(col, .5), false, 1)
			ci.draw_polyline(PackedVector2Array([Vector2(-r * .25, -r * .25), Vector2(-r * .02, -r * .03), Vector2(-r * .25, r * .19)]), hot, w * 1.5, true)
			if fmod(t, 1.0) < .55:
				ci.draw_rect(Rect2(r * .06, r * .1, r * .26, r * .09), hot)
		"echo":
			for i in 3:
				var k := fmod(t * .4 + i / 3.0, 1.0)
				arc(ci, r * .9 * k, 0, TAU, Color(hot, (1 - k) * .75), w)
			ci.draw_circle(Vector2.ZERO, r * .12, hot)
		"clock":
			for i in 12:
				var d := Vector2.from_angle(TAU * i / 12)
				ci.draw_line(d * r * .72, d * r * .82, soft, w)
			ci.draw_line(Vector2.ZERO, Vector2.from_angle(-PI / 2 + t * .5) * r * .62, hot, w * 1.2, true)
			ci.draw_line(Vector2.ZERO, Vector2.from_angle(-PI / 2 + t * .042) * r * .4, hot, w * 1.8, true)
		"hash":
			for i in 2:
				var k := (i * 2 - 1) * r * .2
				ci.draw_line(Vector2(k + r * .08, -r * .5), Vector2(k - r * .08, r * .5), hot, w * 1.3, true)
				ci.draw_line(Vector2(-r * .5, k), Vector2(r * .5, k), hot, w * 1.3, true)
		"one":
			ci.draw_polyline(PackedVector2Array([Vector2(-r * .2, -r * .28), Vector2(0, -r * .48), Vector2(0, r * .45)]), hot, w * 2, true)
			ci.draw_line(Vector2(-r * .25, r * .45), Vector2(r * .25, r * .45), hot, w * 2, true)
		"lines":
			for i in 5:
				var y := -r * .62 + i * r * .3
				ci.draw_line(Vector2(-r * .34, y), Vector2(-r * .34 + r * (.68 if i % 2 == 0 else .42), y), soft, w * 1.2)
			var k := int(fmod(t * 1.5, 5))
			ci.draw_line(Vector2(-r * .34, -r * .62 + k * r * .3), Vector2(r * .3, -r * .62 + k * r * .3), hot, w * 1.6)
		"steward":  # calm: a level line that lifts slightly at the ends
			var lift := r * .1 * (1.0 + .2 * sin(t * .8))
			ci.draw_polyline(PackedVector2Array([Vector2(-r * .42, -lift + r * .1), Vector2(-r * .2, r * .12), Vector2(r * .2, r * .12), Vector2(r * .42, -lift + r * .1)]), hot, w * 1.6, true)
			ci.draw_circle(Vector2(0, -r * .28), r * .09, hot)
			arc(ci, r * .62, 0, TAU, Color(col, .22), w * .8)
		"skull":
			ci.draw_line(Vector2(-r * .3, -r * .3), Vector2(r * .3, r * .3), hot, w * 2, true)
			ci.draw_line(Vector2(r * .3, -r * .3), Vector2(-r * .3, r * .3), hot, w * 2, true)
			ci.draw_polyline(closed(shape("diamond", r * .7)), Color(col, .4), w, true)
		"z":
			ci.draw_polyline(PackedVector2Array([Vector2(-r * .2, -r * .15), Vector2(r * .2, -r * .15), Vector2(-r * .2, r * .32), Vector2(r * .2, r * .32)]), hot, w * 1.8, true)
		"cross":
			ci.draw_line(Vector2(0, -r * .35), Vector2(0, r * .35), hot, w * 2.4)
			ci.draw_line(Vector2(-r * .35, 0), Vector2(r * .35, 0), hot, w * 2.4)
		"x":
			ci.draw_line(Vector2(-r * .32, -r * .32), Vector2(r * .32, r * .32), hot, w * 2, true)
			ci.draw_line(Vector2(r * .32, -r * .32), Vector2(-r * .32, r * .32), hot, w * 2, true)
		"eye":
			ci.draw_circle(Vector2(sin(t) * r * .15, 0), r * .2, hot)
			arc(ci, r * .42, 0, TAU, soft, w)
		"cat":
			ci.draw_circle(Vector2(-r * .3, 0), r * .09, hot)
			ci.draw_circle(Vector2(r * .3, 0), r * .09, hot)
			for s in [-1, 1]:
				ci.draw_line(Vector2(s * r * .3, r * .3), Vector2(s * r * .95, r * .2), soft, w * .7)
				ci.draw_line(Vector2(s * r * .3, r * .4), Vector2(s * r * .95, r * .45), soft, w * .7)
		"chain":
			for i in 3:
				ci.draw_rect(Rect2(-r * .4, -r * .62 + i * r * .45, r * .8, r * .32), soft if i != int(fmod(t, 3)) else hot, false, w * 1.2)
		"arrow":
			ci.draw_line(Vector2(-r * .4, 0), Vector2(r * .35, 0), soft, w * 1.4)
		"grid":
			for i in 3:
				for j in 3:
					var on := int(t * 1.3 + i * 5 + j * 3) % 4 != 0
					ci.draw_rect(Rect2(-r * .48 + i * r * .36, -r * .48 + j * r * .36, r * .25, r * .25), Color(hot, .85 if on else .18))
		"spin":
			for i in 3:
				var a := t * 1.8 + TAU * i / 3
				arc(ci, r * .55, a, a + 1.3, hot, w * 2)
			ci.draw_circle(Vector2.ZERO, r * .14, soft)
		"bars":
			for i in 4:
				var h := r * (.25 + .28 * absf(sin(t * 2 + i * 1.4)))
				ci.draw_rect(Rect2(-r * .45 + i * r * .25, r * .4 - h, r * .15, h), hot)
		"q":
			text(ci, G.bold, Vector2(0, r * .32), "?", int(r * .95), hot, 1)
		"slash":
			ci.draw_line(Vector2(-r * .2, r * .45), Vector2(r * .2, -r * .45), hot, w * 2, true)
		"dots":
			for i in 3:
				ci.draw_circle(Vector2((i - 1) * r * .32, 0), r * (.09 + .04 * sin(t * 4 + i)), hot)
		"wall":
			for j in 4:
				ci.draw_line(Vector2(-r * .8, -r * .5 + j * r * .33), Vector2(r * .8, -r * .5 + j * r * .33), soft, w)
				for i in 3:
					var x := -r * .5 + i * r * .5 + (r * .25 if j % 2 else 0.0)
					if absf(x) < r * .8 and j < 3:
						ci.draw_line(Vector2(x, -r * .5 + j * r * .33), Vector2(x, -r * .17 + j * r * .33), soft, w)
		"txt":
			text(ci, G.bold, Vector2(0, r * .28), look.get("t", ""), int(r * look.get("ts", .7)), hot, 1)

## One thing out of a collection, as it lies in the city and as the case log shows it. `s`: how big, `pick`: which cat.
static func thing(ci: CanvasItem, kind: String, at: Vector2, s: float, t: float, f := 1.0, pick := 0) -> void:
	ci.draw_set_transform(at, 0, Vector2(s, s))
	match kind:
		"cats":
			actor(ci, at, {"shape": "cat", "col": Color(["ffb070", "c9a0ff", "8fd0ff", "ff9fb5", "b9e04f", "e8e0c8", "80ffb0", "ffcf6b"][pick % 8]), "in": "cat"}, 14 * s, t)
		"semis":
			text(ci, G.disp, Vector2(0, 14), ";", 44, Color("b9e04f", f), 1)
		"packets":
			# a message in a bottle
			ci.draw_set_transform(at, .5, Vector2(s, s))
			ci.draw_colored_polygon(PackedVector2Array([Vector2(-14, -7), Vector2(6, -7), Vector2(10, -3), Vector2(18, -3), Vector2(18, 3), Vector2(10, 3), Vector2(6, 7), Vector2(-14, 7)]), Color("4fe0e6", .30 * f))
			ci.draw_rect(Rect2(-10, -4, 14, 8), Color(1, .95, .8, .9 * f))
		"thumbs":
			ci.draw_rect(Rect2(-Vector2(12, 14), Vector2(24, 28)), Color(.92, .9, .84, f))
			ci.draw_rect(Rect2(-Vector2(9, 11), Vector2(18, 17)), Color(Color("ff9fb5"), f))
			ci.draw_circle(Vector2(-3, -3), 3.5, Color(1, 1, 1, .8 * f))
			ci.draw_circle(Vector2(4, -1), 3, Color(1, 1, 1, .8 * f))
		"eggs":
			ci.draw_set_transform(at, 0, Vector2(.78, 1) * s)
			ci.draw_circle(Vector2.ZERO, 14, Color("d66bff", .85 * f))
			for i in 3:
				ci.draw_line(Vector2(-13 + i, -5 + i * 5), Vector2(13 - i, -5 + i * 5), Color([Color("ffcf6b"), Color("4fe0e6"), Color("ff8fd0")][i], f), 2.5)
		"bugs":
			var c := Color("b9e04f", f)
			for i in 3:
				for k in [-1.0, 1.0]:
					ci.draw_line(Vector2(0, -5 + i * 5), Vector2(k * 14, -9 + i * 8 + sin(t * 9 + i) * 2), c, 1.8, true)
			ci.draw_set_transform(at, 0, Vector2(.7, 1) * s)
			ci.draw_circle(Vector2.ZERO, 11, Color(.05, .09, .05, f))
			ci.draw_arc(Vector2.ZERO, 11, 0, TAU, 24, c, 2, true)
		"keys":
			var c := Color("ffcf6b", f)
			ci.draw_arc(Vector2(-8, 0), 7, 0, TAU, 20, c, 3, true)
			ci.draw_line(Vector2(-1, 0), Vector2(16, 0), c, 3)
			ci.draw_line(Vector2(11, 0), Vector2(11, 7), c, 3)
			ci.draw_line(Vector2(15, 0), Vector2(15, 6), c, 3)
		"parity":
			text(ci, G.bold, Vector2(0, 9), "1" if int(t * 2) % 2 else "0", 26, Color("a0f0d0", f), 1)
	ci.draw_set_transform(Vector2.ZERO)
