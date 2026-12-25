class_name Traffic
extends Node2D
## What moves in the city without being anybody: light running through channels in the paving, and the monorail
## far overhead, which is also how you get about. Cars keep to the motorways (deck_cars.gd), ships to the sea (port.gd).

const K := .00105                # how much things lean with height, as in building.gdshader
const Z := City.Z_RAIL
const HALF := 10.0
const NEAR := 250.0              # the monorail thins out this close to the hero
const TRAINS := 9
const SPEED := 210.0

var world
var rail: PackedVector2Array
var along := PackedFloat32Array([0.0])
var L := 0.0
var near_seg := {}               # coarse buckets of the line
var live: Node2D
var sky: Node2D
var ride := {}                   # the train the hero is on: {s, v}

func _ready() -> void:
	rail = City.d.rail
	for i in range(1, rail.size()):
		along.append(along[-1] + rail[i].distance_to(rail[i - 1]))
		var k := Vector2i((rail[i] / 800).floor())
		if not near_seg.has(k):
			near_seg[k] = []
		near_seg[k].append(i - 1)
	L = along[-1]
	live = Node2D.new()
	live.z_as_relative = false
	live.z_index = -212
	live.draw.connect(_draw_live)
	add_child(live)
	sky = Node2D.new()
	sky.z_as_relative = false
	sky.z_index = 3900
	sky.draw.connect(_draw_sky)
	add_child(sky)

func _process(_dt: float) -> void:
	live.queue_redraw()
	sky.queue_redraw()

## [where, which way] at a distance s along the line, which is a loop.
func at(s: float) -> Array:
	s = fposmod(s, L)
	var i := clampi(along.bsearch(s), 1, rail.size() - 1)
	return [rail[i - 1].lerp(rail[i], (s - along[i - 1]) / maxf(.01, along[i] - along[i - 1])), (rail[i] - rail[i - 1]).normalized()]

static func offset(l: PackedVector2Array, o: float) -> PackedVector2Array:
	return DeckCars.offset(l, o)

func _draw_live() -> void:
	var now: float = world.clock
	for q in world.view.lanes:
		var p: PackedVector2Array = q[0]
		var n := int(q[1] / q[6]) + 1
		for i in n:
			var s := fposmod(now * q[4] + q[5] + i * q[6], maxf(q[1], n * q[6]))
			if s > q[1]:
				continue
			if q[3] < 0:
				s = q[1] - s
			var a := Crowd.at(p, s)
			if not world.on_screen(a[0], 160):
				continue
			var last: Vector2 = a[0]
			for k in range(1, 5):
				var e: Vector2 = Crowd.at(p, clampf(s - q[3] * 22 * k, 0, q[1]))[0]
				live.draw_line(last, e, Color(q[2], .62 * (1 - (k - 1) / 4.0)), 3)
				last = e
			live.draw_circle(a[0], 2.6, q[2].lerp(Color.WHITE, .6))

## Where a point z above the street appears.
func up(p: Vector2, z: float) -> Vector2:
	return p + (p - world.cam.position) * z * K

## 1 far from the hero, close to 0 right over them, so the monorail never hides them.
func clear_of_hero(p: Vector2) -> float:
	if not ride.is_empty():
		return 1.0
	return lerpf(.10, 1.0, smoothstep(NEAR * .45, NEAR, p.distance_to(world.player.position)))

func _draw_sky() -> void:
	var c: Vector2 = world.cam.position
	var half: Vector2 = world.view_size() / 2 + Vector2(200, 200)
	var a := Vector2i(((c - half) / 800).floor())
	var b := Vector2i(((c + half) / 800).floor())
	for s in City.stops():
		var q: Vector2 = City.stop(s)
		if world.on_screen(up(q, Z), 420):
			_station(s, City.d.stops[s])
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for i in near_seg.get(Vector2i(x, y), []):
				_beam(i)
	for i in TRAINS:
		_train(world.clock * SPEED + i * L / TRAINS, 1.0, [City.CYAN, City.ROSE, City.ORANGE][i % 3], false)
	if not ride.is_empty():
		_train(ride.s, ride.v, Art.BLUE, true)

func _beam(i: int) -> void:
	var p := rail[i]
	var q := rail[i + 1]
	var n := (q - p).normalized().orthogonal() * HALF
	var steps := maxi(1, int(p.distance_to(q) / 60))
	for j in steps:
		var u := p.lerp(q, j / float(steps))
		var v := p.lerp(q, (j + 1) / float(steps))
		_slab(u, v, n, clear_of_hero(up(u, Z)), clear_of_hero(up(v, Z)))
	if i % 5 == 0:
		# a pylon, going down out of sight between the roofs
		var f := clear_of_hero(up(p, Z))
		for s in [-.5, .5]:
			sky.draw_line(up(p + n * s, Z - 16), up(p + n * s, 190), Color(.10, .13, .19, f * .9), 5)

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

## Platforms either side of the line, hung from it. You go up in a shaft of light from the street.
func _station(s: String, i: int) -> void:
	var p := rail[i]
	var d := (rail[(i + 1) % (rail.size() - 1)] - rail[(i - 1 + rail.size() - 1) % (rail.size() - 1)]).normalized()
	var n := d.orthogonal()
	var c: Color = City.info(s)[2]
	var f := clear_of_hero(up(p, Z))
	for k in [-1.0, 1.0]:
		var a = p + n * k * 24 - d * 150
		var b = p + n * k * 24 + d * 150
		var o: Vector2 = n * k * 38
		var side := o if (world.cam.position - a - o).dot(o) > 0 else Vector2.ZERO
		_quad(up(a + side, Z - 14), up(b + side, Z - 14), up(b + side, Z + 2), up(a + side, Z + 2), Color(.03, .04, .06, f), Color(.03, .04, .06, f))
		_quad(up(a, Z + 2), up(b, Z + 2), up(b + o, Z + 2), up(a + o, Z + 2), Color(.07, .09, .13, f), Color(.07, .09, .13, f))
		sky.draw_line(up(a, Z + 2), up(b, Z + 2), Color(City.GOLD, .7 * f), 2)
		sky.draw_line(up(a + o, Z + 2), up(b + o, Z + 2), Color(c, .8 * f), 2.5)
		for j in 5:
			var q := up(a.lerp(b, (j + .5) / 5) + o * .6, Z + 6)
			sky.draw_circle(q, 3.5, Color(1, .92, .75, .9 * f))

func _train(s: float, v: float, c: Color, hero: bool) -> void:
	for car in 4:
		var a := at(s - signf(v) * car * 104)
		if world.on_screen(up(a[0], Z), 160):
			_tram(a[0], a[1], signf(v), c, car, hero)

func _tram(p: Vector2, d: Vector2, v: float, c: Color, car: int, hero: bool) -> void:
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
	sky.draw_polyline(roof, Color(c, .95 * f), 2.5, true)
	if hero and car == 1:
		# a glass roof, so you can see who is on board
		var e := up(p, z1)
		var k := 1 + z1 * K
		Art.halo(sky, e, 120, Color(Art.BLUE, .3))
		if G.has_temp:
			Art.actor(sky, e - d * v * 24, Data.LOOK["TEMP"], 13 * k, world.t, {"shadow": false})
		Art.actor(sky, e + d * v * 12, Data.LOOK["TRACE"], 15 * k, world.t, {"shadow": false})
	else:
		sky.draw_line(up(p - h * .7, z1), up(p + h * .7, z1), Color(c, .5 * f), 5)
	if car == 0:
		Art.halo(sky, up(p + h * v, Z + 12), 90, Color(1, .95, .8, .45 * f))
