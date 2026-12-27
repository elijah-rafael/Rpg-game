class_name Cheer
extends RefCounted
## A small party for a new level: light turning behind the heroes, rings, and bits thrown in the air. Drawn by the
## fight's level screen and by the street (hud.gd), `s` seconds after it went off.

const GOLD := Color("ffd76a")

static func behind(ci: CanvasItem, c: Vector2, r: float, s: float, cols: Array, a := 1.0) -> void:
	var on := smoothstep(0, .35, s) * a
	Art.halo(ci, c, r * 1.9, Color(GOLD, .26 * on))
	for i in 14:
		var d := Vector2.from_angle(TAU * i / 14 + s * .35)
		var n := d.orthogonal() * r * .13
		var far := r * (1.25 + .25 * sin(s * 2.3 + i * 1.9)) * on
		var col: Color = cols[i % cols.size()].lerp(GOLD, .35)
		ci.draw_polygon(PackedVector2Array([c + d * r * .2 - n * .2, c + d * r * .2 + n * .2, c + d * far + n, c + d * far - n]),
			PackedColorArray([Color(col, .34 * on), Color(col, .34 * on), Color(col, 0), Color(col, 0)]))
	for i in 3:
		var k := clampf((s - i * .16) / .8, 0, 1)
		if k > 0 and k < 1:
			ci.draw_arc(c, r * (.3 + 1.5 * sqrt(k)), 0, TAU, 56, Color(cols[i % cols.size()].lerp(Color.WHITE, .4), (1 - k) * a), 7 * (1 - k) + 1, true)

## Bits in the colours of whoever it is for: up, and down again.
static func bits(ci: CanvasItem, c: Vector2, r: float, s: float, cols: Array, n := 46) -> void:
	if s > 3.2:
		return
	for i in n:
		var x := fposmod(i * .6180, 1.0)
		var y := fposmod(i * .7549, 1.0)
		var z := fposmod(i * .3819, 1.0)
		var u := s - z * .22
		if u <= 0:
			continue
		var p := c + Vector2((x - .5) * r * 3.4 * (1 - exp(-u * 1.7)) + sin(u * 4 + i) * 7, -(1.6 + 2.2 * y) * r * u + 1.75 * r * u * u)
		var col: Color = GOLD if i % 3 == 2 else cols[i % cols.size()]
		var z2 := 4.0 + 6.0 * z
		# they turn over as they fall
		var q := Transform2D(u * (3 + 5 * y) + i, Vector2(1, maxf(.15, absf(cos(u * (5 + 4 * x) + i)))), 0, p)
		ci.draw_colored_polygon(q * (Art.poly(3, z2) if i % 4 == 1 else Build.rect(-z2 / 2, -z2 / 2, z2, z2)), Color(col, clampf((3.0 - u) * 1.4, 0, 1)))

## How high somebody has jumped, and how they are squeezed: [up, scale]. Two hops, then still.
static func hop(s: float, late := 0.0) -> Array:
	var u := s - .1 - late
	if u <= 0 or u > 1.3:
		return [0.0, Vector2.ONE]
	var k := fposmod(u, .65) / .65
	var up := sin(k * PI)
	var sq := .12 * (1 - up) * sin(minf(1, u * 8) * PI / 2)
	return [up * (1.0 if u < .65 else .55), Vector2(1 + sq - .06 * up, 1 - sq + .08 * up)]

## Slams in from large, a little past its size and back.
static func slam(s: float, at := 0.0) -> float:
	var u := clampf((s - at) / .38, 0, 1)
	return 1.0 + pow(1 - u, 3) * 1.6 - sin(u * PI) * .12

static func words(ci: CanvasItem, f: Font, p: Vector2, txt: String, size: int, s: float, at: float, col: Color) -> void:
	if s < at:
		return
	var a := clampf((s - at) / .12, 0, 1)
	Art.swell(ci, f, p + Vector2(0, 4), txt, size, slam(s, at), Color(0, 0, 0, .6 * a))
	Art.swell(ci, f, p, txt, size, slam(s, at), Color(col, col.a * a))
