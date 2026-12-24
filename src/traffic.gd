class_name Traffic
extends Node2D
## Nothing drives on the streets, because the streets are for walking. What moves down here is data: light
## running through channels in the paving. Trams run far overhead on a monorail that crosses from
## roof to roof, drawn with the same lean as the buildings so it plainly sits above them.
## Boats, out on the water, live here too.

const K := .00105                # how much things lean with height, as in building.gdshader
const Z := 330.0                 # height of the monorail: over every roof it crosses
const HALF := 9.0                # half the width of its single beam, slim so the roofs still show
const LIT := [0, 16, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 14]   # streets with channels
const BUSES := [1, 2]
const NEAR := 250.0              # the monorail thins out this close to the hero

## Lines are laid over blocks of buildings, never along a street.
const LINES := [
	[Vector2(-400, 2636), Vector2(6000, 2636)],
	[Vector2(-400, 1308), Vector2(2280, 1308), Vector2(2440, 1380), Vector2(3160, 1380), Vector2(3320, 1308), Vector2(6000, 1308)],
]

var world
var pulses: Array = []
var trams: Array = []
var boats: Array = []
var roads: Array = []
var lines: Array = []
var live: Node2D                 # the moving light, redrawn every frame
var sky: Node2D

func _ready() -> void:
	z_index = -14
	roads = City.roads()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	for ri in LIT:
		var L := Crowd._len(roads[ri][0])
		var many: bool = ri in BUSES
		for lane in lanes(ri):
			for i in maxi(1, int(L / (1500.0 if many else 900.0))):
				pulses.append({"p": roads[ri][0], "len": L, "o": lane, "s": rng.randf() * L, "v": rng.randf_range(150, 260) * (1 if lane > 0 else -1),
					"l": rng.randf_range(46, 120), "c": City.CYAN if many else City.district(roads[ri][0][roads[ri][0].size() / 2])[2]})
	for l in LINES:
		lines.append(PackedVector2Array(l))
	for i in lines.size():
		var L := Crowd._len(lines[i])
		for j in 6:
			trams.append({"p": lines[i], "len": L, "s": L * (j + rng.randf() * .3) / 6, "v": 190.0 * (1 if j % 2 else -1), "c": [City.CYAN, City.ROSE, City.ORANGE][i]})
	for i in 4:
		boats.append({"s": rng.randf() * 3140, "v": rng.randf_range(40, 70) * (1 if i % 2 else -1)})
	live = Node2D.new()
	live.draw.connect(_draw_live)
	add_child(live)
	sky = Node2D.new()
	sky.z_as_relative = false
	sky.z_index = 392
	sky.draw.connect(_draw_sky)
	add_child(sky)

## Where the channels run, as distances from the middle of the street.
func lanes(ri: int) -> Array:
	var w: float = roads[ri][1]
	if ri in BUSES:
		# the system bus really is eight parallel lines
		var a := []
		for k in 8:
			a.append((k - 3.5) * w * .075)
		return a
	return [-w * .16, w * .16]

func _process(dt: float) -> void:
	for c in pulses + trams:
		c.s = fposmod(c.s + c.v * dt, c.len)
	for b in boats:
		b.s = fposmod(b.s + b.v * dt, 3140.0)
	live.queue_redraw()
	sky.queue_redraw()

# ------------------------------------------------------------------ in the paving

func _draw() -> void:
	for ri in LIT:
		var tint: Color = City.CYAN if ri in BUSES else City.district(roads[ri][0][roads[ri][0].size() / 2])[2]
		for o in lanes(ri):
			var p := offset(roads[ri][0], o)
			draw_polyline(p, Color(.012, .018, .032), 5)
			draw_polyline(p, Color(tint, .16), 1.5)

static func offset(l: PackedVector2Array, o: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	var n := l.size()
	var loop := l[0].distance_to(l[n - 1]) < 1.0
	for i in n:
		var before := (l[i] - l[i - 1]).normalized() if i > 0 else ((l[0] - l[n - 2]).normalized() if loop else (l[1] - l[0]).normalized())
		var after := (l[i + 1] - l[i]).normalized() if i < n - 1 else ((l[1] - l[0]).normalized() if loop else before)
		var m := (before.orthogonal() + after.orthogonal()).normalized()
		out.append(l[i] + m * o / maxf(.4, m.dot(after.orthogonal())))
	return out

func _draw_live() -> void:
	for c in pulses:
		var a := Crowd.at(c.p, c.s)
		if not world.on_screen(a[0], 160):
			continue
		var n: Vector2 = a[1].orthogonal() * c.o
		var back: float = -signf(c.v) * c.l
		# the tail follows the street round a corner
		var last: Vector2 = a[0] + n
		for i in range(1, 5):
			var b := Crowd.at(c.p, clampf(c.s + back * i / 4, 0, c.len))
			var q: Vector2 = b[0] + b[1].orthogonal() * c.o
			live.draw_line(last, q, Color(c.c, .62 * (1 - (i - 1) / 4.0)), 3)
			last = q
		live.draw_circle(a[0] + n, 2.6, c.c.lerp(Color.WHITE, .6))
	for b in boats:
		var p := Vector2(2260 + b.s, 4274 if b.v > 0 else 4206)
		if world.on_screen(p, 80):
			live.draw_set_transform(p, 0.0 if b.v > 0 else PI)
			live.draw_colored_polygon(PackedVector2Array([Vector2(26, 0), Vector2(10, -11), Vector2(-24, -9), Vector2(-24, 9), Vector2(10, 11)]), Color(.07, .08, .11))
			live.draw_circle(Vector2(-6, 0), 4, Color(City.GOLD, .9))
			Art.halo(live, Vector2(-6, 0), 50, Color(City.GOLD, .25))
	live.draw_set_transform(Vector2.ZERO)

# ------------------------------------------------------------------ overhead

## Where a point z above the street appears.
func up(p: Vector2, z: float) -> Vector2:
	return p + (p - world.cam.position) * z * K

## 1 far from the hero, close to 0 right over them, so the monorail never hides them.
func clear_of_hero(p: Vector2) -> float:
	return lerpf(.10, 1.0, smoothstep(NEAR * .45, NEAR, p.distance_to(world.player.position)))

func _draw_sky() -> void:
	for l in lines:
		for i in l.size() - 1:
			var d: Vector2 = (l[i + 1] - l[i]).normalized()
			var n := d.orthogonal() * HALF
			var L: float = l[i].distance_to(l[i + 1])
			var steps := int(ceil(L / 60))
			for j in steps:
				var a: Vector2 = l[i] + d * L * j / steps
				var b: Vector2 = l[i] + d * L * (j + 1) / steps
				var ua := up(a, Z)
				if not world.on_screen(ua, 140):
					continue
				var f := clear_of_hero(ua)
				var g := clear_of_hero(up(b, Z))
				_slab(a, b, n, f, g)
				if j % 4 == 0:
					# a pylon going down to the roof below
					for s in [-.5, .5]:
						sky.draw_line(up(a + n * s, Z - 16), up(a + n * s, 170), Color(.10, .13, .19, f), 5)
	for c in trams:
		for car in 4:
			var s: float = c.s - signf(c.v) * car * 104
			if s < 60 or s > c.len - 60:
				continue
			var a := Crowd.at(c.p, s)
			if world.on_screen(up(a[0], Z), 160):
				_tram(a[0], a[1], c, car)

func _quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ca: Color, cb: Color) -> void:
	if ca.a > .01 or cb.a > .01:
		sky.draw_primitive(PackedVector2Array([a, b, c, d]), PackedColorArray([ca, cb, cb, ca]), PackedVector2Array())

func _slab(a: Vector2, b: Vector2, n: Vector2, f: float, g: float) -> void:
	# the side we can see is the one facing the middle of the view
	var side := n if (world.cam.position - a).dot(n) > 0 else -n
	var under := Color(.035, .05, .08)
	_quad(up(a + side, Z - 26), up(b + side, Z - 26), up(b + side, Z), up(a + side, Z), Color(under, f), Color(under, g))
	var top := Color(.085, .11, .16)
	_quad(up(a - n, Z), up(b - n, Z), up(b + n, Z), up(a + n, Z), Color(top, f), Color(top, g))
	for s in [-1.0, 1.0]:
		sky.draw_line(up(a + n * s, Z), up(b + n * s, Z), Color(City.ICE, .55 * minf(f, g)), 2)

func _tram(p: Vector2, d: Vector2, c: Dictionary, car: int) -> void:
	var f := clear_of_hero(up(p, Z + 30))
	var n := d.orthogonal() * 19
	var h := d * 47
	var z1 := Z + 34
	var body := Color(.10, .125, .18, f)
	var box := [p - h - n, p + h - n, p + h + n, p - h + n]
	for i in 4:
		var a: Vector2 = box[i]
		var b: Vector2 = box[(i + 1) % 4]
		var out := ((a + b) / 2 - p)
		if out.dot(world.cam.position - (a + b) / 2) > 0:
			_quad(up(a, Z + 4), up(b, Z + 4), up(b, z1), up(a, z1), body, body)
			if i % 2 == 0:
				# a strip of lit windows along the side
				var warm := Color(1, .86, .60, .9 * f)
				_quad(up(a.lerp(b, .06), Z + 13), up(a.lerp(b, .94), Z + 13), up(a.lerp(b, .94), Z + 27), up(a.lerp(b, .06), Z + 27), warm, warm)
	var roof := PackedVector2Array()
	for q in box:
		roof.append(up(q, z1))
	sky.draw_colored_polygon(roof, Color(.075, .095, .14, f))
	roof.append(roof[0])
	sky.draw_polyline(roof, Color(c.c, .95 * f), 2.5, true)
	sky.draw_line(up(p - h * .7, z1), up(p + h * .7, z1), Color(c.c, .5 * f), 5)
	if car == 0:
		var e := up(p + h * signf(c.v), Z + 12)
		Art.halo(sky, e, 90, Color(1, .95, .8, .45 * f))
