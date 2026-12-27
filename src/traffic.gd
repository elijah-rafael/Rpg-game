class_name Traffic
extends Node2D
## What moves in the city without being anybody: light running through channels in the paving, and the monorail
## far overhead, which is also how you get about. Cars keep to the motorways (deck_cars.gd), ships to the sea (port.gd).

const K := .00105                # how much things lean with height, as in building.gdshader
const Z := City.Z_RAIL
const HALF := 10.0
const NEAR := 250.0              # the monorail thins out this close to the hero
const TRAINS := 9                # one way round
const BACK := 6                  # and the other way
const CARS := 4
const STEP := 104.0              # from one car to the next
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

## 1 far from the hero, close to 0 right over them, so the monorail never hides them. Wider still at a station.
func clear_of_hero(p: Vector2) -> float:
	if not ride.is_empty():
		return 1.0
	var h: Vector2 = world.player.position
	var near := NEAR
	for s in City.stops():
		near = maxf(near, NEAR + 330 * (1 - smoothstep(200, 420, h.distance_to(City.stop(s)))))
	return lerpf(.10, 1.0, smoothstep(near * .45, near, p.distance_to(h)))

## Every train on the line: [where its first car is, how fast, colour, is the hero on it?]
func trains() -> Array:
	var out := []
	for i in TRAINS:
		var s := _front(i, world.clock)
		if _home(TRAINS + i, s):
			continue
		out.append([s, SPEED, [City.CYAN, City.ROSE, City.ORANGE][i % 3], false])
	for i in BACK:
		var s := _back(i, world.clock)
		if not _home(i, s):
			out.append([s, -SPEED * .9, [City.GOLD, City.CYAN][i % 2], false])
	if not ride.is_empty():
		out.append([ride.s, ride.get("speed", 0.0) * ride.v, Art.BLUE, true])
	return out

var gone := {}                   # trains that stay in the depot while the hero rides

func _back(i: int, clock: float) -> float:
	return -clock * SPEED * .9 + (i + .37) * L / BACK

func _front(i: int, clock: float) -> float:
	return clock * SPEED + i * L / TRAINS

## Is this one in the depot? It comes back when the ride is over and nobody would see it appear.
func _home(i: int, s: float) -> bool:
	if gone.has(i) and not world.riding and up(at(s)[0], Z).distance_to(world.cam.position) > 1800:
		gone.erase(i)
	return gone.has(i)

func apart(a: float, b: float) -> float:
	return absf(fposmod(a - b + L / 2, L) - L / 2)

## There is one place on top and one underneath. Before a ride, a train that would make three of them in one spot is
## sent home, as long as nobody is looking at it. s(t): where the hero's train is after so many seconds. False if that
## can't be done, and the hero's train had better wait a moment.
func clear_way(s: Callable, secs: float, from := 0.0) -> bool:
	var before := gone.duplicate()
	for i in BACK:
		var seen: bool = up(at(_back(i, world.clock))[0], Z).distance_to(world.cam.position) < 1500
		var k := from
		while k < secs and not gone.has(i):
			var b := _back(i, world.clock + k)
			var h: float = s.call(k)
			if apart(b, h) < 2800:
				for j in TRAINS:
					var f := _front(j, world.clock + k)
					if gone.has(TRAINS + j) or gone.has(i):
						continue
					if apart(f, h) < 2100 and apart(f, b) < 1100:
						if not seen:
							gone[i] = true
						elif up(at(_front(j, world.clock))[0], Z).distance_to(world.cam.position) > 1500:
							gone[TRAINS + j] = true
						else:
							gone = before
							return false
			k += .1
	return true

## How far a car has swung under the rail, 0 to 1. Of two trains that meet, one hangs from the rail until the other has
## gone over it: the hero's always stays on top, and otherwise the ones that go round the other way give way.
func hanging(all: Array, k: int, s: float) -> float:
	var me: Array = all[k]
	if me[3]:
		return 0.0
	var u := 0.0
	for o in all:
		if o == me or not (o[3] or me[1] < 0 and o[1] > 0):
			continue
		# the way to the nearest car of the other train, along the line
		var mid: float = o[0] - signf(o[1] if o[1] != 0 else 1.0) * STEP * (CARS - 1) / 2.0
		if o[3]:
			mid = o[0] - ride.v * STEP * (CARS - 1) / 2.0
		var gap := absf(fposmod(s - mid + L / 2, L) - L / 2) - STEP * (CARS - 1) / 2.0 - STEP
		var fast := maxf(300, absf(o[1] - me[1]))
		u = maxf(u, 1 - smoothstep(fast * .12, fast * .12 + maxf(170, fast * .5), gap))
	return u

func _draw_sky() -> void:
	var c: Vector2 = world.cam.position
	var half: Vector2 = world.view_size() / 2 + Vector2(200, 200)
	var a := Vector2i(((c - half) / 800).floor())
	var b := Vector2i(((c + half) / 800).floor())
	var over := []
	var all := trains()
	for k in all.size():
		var t: Array = all[k]
		var v: float = ride.v if t[3] else signf(t[1])
		for car in CARS:
			var s: float = t[0] - v * car * STEP
			var q := at(s)
			if world.on_screen(up(q[0], Z), 200):
				var row := [q[0], q[1], v, t[2], car, t[3], hanging(all, k, s)]
				if row[6] > .5:
					_tram(row)
				else:
					over.append(row)
	for x in range(a.x, b.x + 1):
		for y in range(a.y, b.y + 1):
			for i in near_seg.get(Vector2i(x, y), []):
				_beam(i)
	for row in over:
		_tram(row)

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

## One car. It rides on the rail, or has rolled round it and hangs underneath.
func _tram(row: Array) -> void:
	var p: Vector2 = row[0]
	var d: Vector2 = row[1]
	var v: float = row[2]
	var c: Color = row[3]
	var car: int = row[4]
	var u: float = row[6]
	var f := clear_of_hero(up(p, Z))
	if f < .02:
		return
	var n := d.orthogonal()
	var turn := PI * u
	# the middle of the car, going round the rail: 19 above it, 47 below, and clear of its side on the way
	var arm := lerpf(19, 47, u) + 22 * sin(turn)
	var o := Vector2(sin(turn), cos(turn))            # across the line, and up
	var side := Vector2(o.y, -o.x)
	var put := func(x: float, y: float, z: float) -> Vector2:
		var w := o * (arm + z) + side * y
		return up(p + d * x + n * w.x, Z + w.y)
	var body := Color(.10, .125, .18, f)
	var warm := Color(1, .86, .60, .9 * f)
	# the four sides, the roof and the floor, each only if it faces us
	for q: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.DOWN, Vector2.UP]:
		var x0 := 47.0 * q.x
		var y0 := 19.0 * q.y
		var a := Vector2(x0, -19 * q.x) if q.x != 0 else Vector2(47 * q.y, y0)
		var b := Vector2(x0, 19 * q.x) if q.x != 0 else Vector2(-47 * q.y, y0)
		var face := PackedVector2Array([put.call(a.x, a.y, -15.0), put.call(b.x, b.y, -15.0), put.call(b.x, b.y, 15.0), put.call(a.x, a.y, 15.0)])
		if _faces(face):
			_quad(face[0], face[1], face[2], face[3], body, body)
			if q.y != 0:
				# a strip of lit windows along the side
				var e := a.lerp(b, .06)
				var g := a.lerp(b, .94)
				_quad(put.call(e.x, e.y, -6.0), put.call(g.x, g.y, -6.0), put.call(g.x, g.y, 8.0), put.call(e.x, e.y, 8.0), warm, warm)
	for z in [15.0, -15.0]:
		var top := PackedVector2Array([put.call(-47, -19 * signf(z), z), put.call(47, -19 * signf(z), z), put.call(47, 19 * signf(z), z), put.call(-47, 19 * signf(z), z)])
		if not _faces(top):
			continue
		_quad(top[0], top[1], top[2], top[3], Color(.075, .095, .14, f), Color(.075, .095, .14, f))
		top.append(top[0])
		sky.draw_polyline(top, Color(c, .95 * f), 2.5, true)
		if not row[5] or car != 1:
			sky.draw_line(put.call(-33, 0, z), put.call(33, 0, z), Color(c, .5 * f), 5)
	if u > .05:
		# the arm that holds it
		sky.draw_line(up(p, Z - 13), put.call(0, 0, -15.0), Color(c, .6 * f), 4)
	if row[5] and car == 1:
		# a glass roof, so you can see who is on board
		var z1 := Z + 34
		var e := up(p, z1)
		var k := 1 + z1 * K
		Art.halo(sky, e, 120, Color(Art.BLUE, .3))
		if G.has_temp:
			Art.actor(sky, e - d * v * 24, Data.LOOK["TEMP"], 13 * k, world.t, {"shadow": false, "hurt": G.hurt("temp")})
		Art.actor(sky, e + d * v * 12, Data.LOOK["TRACE"], 15 * k, world.t, {"shadow": false, "hurt": G.hurt("trace")})
	if car == 0:
		Art.halo(sky, put.call(47 * v, 0, 0), 90, Color(1, .95, .8, .45 * f))

## Is this side of a box turned towards us? The corners go round one way if it is, and the other way if not.
static func _faces(q: PackedVector2Array) -> bool:
	return (q[2] - q[0]).cross(q[3] - q[1]) > 0
