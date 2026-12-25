class_name Boats
extends Node2D
## The party boats of Root Hills. Some take guests on at the pier, cruise along the shore or right out on the ocean, and
## bring them back. One has people on board for a while and never casts off, one never stops dancing, one never ties up,
## and a few belong to somebody who is never here.

const L := 110.0                 # half as long as a boat is
const W := 36.0
const SPEED := 62.0
## What they do: "tour" goes out and comes back, "stay" fills up and empties at the pier, "always" is full and stays,
## "roam" is full and never comes in, "empty" lies there.
const FLEET := [
	{"name": "WHILE TRUE", "c": City.ROSE, "do": "always", "at": [12456, 6050, -PI / 2]},
	{"name": "SEA SHARP", "c": City.CYAN, "do": "tour", "at": [12644, 6050, -PI / 2], "pier": [12550, 5700], "out": [12644, 6238], "laps": 2,
		"way": [12644, 6238, 13100, 6242, 13460, 6190, 13490, 5980, 13300, 5880, 12950, 5920, 12790, 6040, 12840, 6220]},
	{"name": "KNOT A NUMBER", "c": City.GOLD, "do": "stay", "at": [13656, 5950, -PI / 2], "pier": [13750, 5650]},
	{"name": "PIER TO PIER", "c": City.GREEN, "do": "tour", "at": [13844, 5950, -PI / 2], "pier": [13750, 5650], "out": [13844, 6150], "laps": 1,
		"way": [13844, 6150, 14600, 6180, 15300, 6080, 15850, 5700, 16250, 5050, 16480, 4680, 16620, 5200, 16480, 5900, 15700, 6210, 14700, 6235, 14100, 6200]},
	{"name": "IDLE HANDS", "c": City.ICE, "do": "empty", "at": [16170, 2006, PI]},
	{"name": "FULL BACKUP", "c": City.VIOLET, "do": "tour", "at": [16170, 2194, PI], "pier": [15900, 2100], "out": [16410, 2194], "laps": 1,
		"way": [16410, 2194, 16400, 2800, 16260, 3400, 16230, 3800, 16260, 4300, 16450, 4400, 16600, 3900, 16620, 3000, 16500, 2400]},
	{"name": "NO RETURN VALUE", "c": City.WARM, "do": "roam", "laps": 1, "way": [16310, 400, 16300, 1000, 16330, 1500, 16480, 1720, 16610, 1400, 16610, 500, 16470, 260]},
	{"name": "", "c": City.GREEN, "do": "small", "at": [12210, 6090, 3.0]},
	{"name": "", "c": City.WARM, "do": "small", "at": [13140, 6050, .3]},
	{"name": "", "c": City.TEAL, "do": "small", "at": [16010, 4350, 1.4]},
	{"name": "", "c": City.GOLD, "do": "small", "at": [14390, 5960, .1]},
]
const ROOM := 12                 # how many fit on the deck

## Kept between visits: they sail on while you are indoors.
static var fleet: Array = []
static var paths: Array = []
static var prom: Array = []      # the promenade: [points, distance along at each]
static var view := Rect2()       # what the player sees. Nobody may come out of nowhere in there
static var rng := RandomNumberGenerator.new()

var world
var feet: Node2D                 # guests on the pier walk over the ground, the boats lie under it
var t := 0.0

static func start() -> void:
	rng.seed = 2049
	view = Rect2()
	fleet = []
	paths = []
	for w in City.d.walks:
		if w[2] == "prom" and w[0][0].y < 7000:
			prom = Port.curve(Array(w[0]), 1)
	for f in FLEET:
		var way := []
		if f.has("way"):
			var ring := []
			for i in range(0, f.way.size(), 2):
				ring.append(Vector2(f.way[i], f.way[i + 1]))
			for i in int(f.laps):
				way.append_array(ring if i == 0 else ring.slice(1))
			if f.do == "roam":
				# round and round: start half way along a side, so that the ends meet in a straight line
				var mid: Vector2 = (ring[0] + ring[1]) / 2
				way = [mid] + ring.slice(1) + [ring[0], mid]
			else:
				way.append(ring[0])
		paths.append(Port.curve(way, 170) if way.size() else [])
		var b := {"i": fleet.size(), "phase": f.do, "wait": 0.0, "s": 0.0, "v": 0.0, "guests": [], "party": 0.0, "p": Vector2.ZERO, "a": 0.0}
		if f.has("at"):
			b.p = Vector2(f.at[0], f.at[1])
			b.a = f.at[2]
		if f.do in ["always", "roam"]:
			for k in ROOM:
				b.guests.append(_guest(k, "on"))
			b.party = 1.0
		elif f.do in ["tour", "stay"]:
			b.phase = "quiet"
			b.wait = 5.0 + 23 * fleet.size()
		fleet.append(b)
	for i in 1600:
		step(.1)

static func _guest(k: int, does: String) -> Dictionary:
	return {"k": k, "do": does, "s": 0.0, "wait": 0.0, "v": rng.randf_range(44, 62), "o": rng.randf_range(-22, 22), "way": [],
		"shape": ["circle", "tri", "square", "hex", "pent", "diamond", "trap"][rng.randi() % 7], "c": Crowd.colour("3", rng.randi() % 4), "r": rng.randf_range(8.5, 10.5), "pos": Vector2.ZERO}

## A place on the deck, seen from the middle of the boat.
static func seat(k: int) -> Vector2:
	return Vector2(-78 + int(k / 3) * 33, (k % 3 - 1) * 20.0 + (5 if int(k / 3) % 2 else -3))

## From some way along the promenade to the foot of the pier, down the pier and over the side.
static func _way(f: Dictionary, g: Dictionary, side: float) -> Array:
	var head := Vector2(f.pier[0], f.pier[1])
	var s0 := 0.0
	var best := INF
	for i in range(0, int(prom[1][-1]), 40):
		var d: float = Port.on(prom, i)[0].distance_squared_to(head)
		if d < best:
			best = d
			s0 = i
	var pts := []
	for k in range(10, 0, -1):
		var s := s0 + side * k * 105
		if s > 0 and s < prom[1][-1]:
			var q := Port.on(prom, s)
			pts.append(q[0] + Vector2.from_angle(q[1]).orthogonal() * g.o)
	var berth := Vector2(f.at[0], f.at[1])
	var along := Vector2(0, 1) if absf(f.at[0] - f.pier[0]) < 120 else Vector2(1, 0)
	var foot := head + along * (berth - head).dot(along)
	pts.append(head + along.orthogonal() * g.o * .8)
	pts.append(foot + along.orthogonal() * g.o * .4 + along * g.o * .5)
	pts.append(berth + seat(g.k).rotated(f.at[2]))
	return Port.curve(pts, 30)

static func _out_of_sight(p: Vector2) -> bool:
	return not view.has_point(p)

static func step(dt: float) -> void:
	for b in fleet:
		var f: Dictionary = FLEET[b.i]
		var way: Array = paths[b.i]
		for g in b.guests:
			_walk(b, g, dt)
		b.guests = b.guests.filter(func(g): return g.do != "gone")
		var on_board: int = b.guests.filter(func(g): return g.do == "on").size()
		b.party = move_toward(b.party, 1.0 if on_board >= 3 and b.phase != "land" else 0.0, dt * .5)
		if b.phase not in ["small", "empty", "always", "roam"]:
			b.wait -= dt
		match b.phase:
			"quiet":
				if b.wait <= 0:
					b.phase = "board"
					for k in ROOM - rng.randi() % 4:
						var g := _guest(k, "come")
						g.wait = rng.randf_range(0, 22)
						b.guests.append(g)
			"board":
				if b.guests.all(func(g): return g.do == "on"):
					b.phase = "party"
					b.wait = 6.0 if f.do == "tour" else rng.randf_range(45, 80)
			"party":
				if b.wait <= 0:
					b.phase = "back" if f.do == "tour" else "land"
					b.v = 0.0
					if b.phase == "land":
						_send_home(b)
			"back":
				var out := Vector2(f.out[0], f.out[1])
				b.v = move_toward(b.v, clampf(sqrt(2 * 9.0 * b.p.distance_to(out)), 5, 34), 9 * dt)
				b.p = b.p.move_toward(out, b.v * dt)
				if b.p.distance_to(out) < .5:
					b.phase = "turn"
					b.s = 0.0
			"turn":
				var to: float = Port.on(way, 1)[1]
				b.s = minf(1, b.s + dt / 6)
				b.a = lerp_angle(f.at[2], to, smoothstep(0, 1, b.s))
				if b.s >= 1:
					b.phase = "tour"
					b.s = 0.0
					b.v = 0.0
			"tour", "roam":
				var left: float = way[1][-1] - b.s
				b.v = move_toward(b.v, SPEED if b.phase == "roam" else clampf(sqrt(2 * 9.0 * left), 5, SPEED), 14 * dt)
				b.s += b.v * dt
				if b.phase == "roam":
					b.s = fposmod(b.s, way[1][-1])
				var q := Port.on(way, b.s)
				b.p = q[0]
				b.a = rotate_toward(b.a, q[1], dt * 1.2)
				if b.phase == "tour" and b.s >= way[1][-1] - .5:
					b.phase = "swing"
					b.s = 0.0
			"swing":
				var from: float = Port.on(way, way[1][-1])[1]
				b.s = minf(1, b.s + dt / 6)
				b.a = lerp_angle(from, f.at[2], smoothstep(0, 1, b.s))
				if b.s >= 1:
					b.phase = "in"
					b.v = 0.0
			"in":
				var home := Vector2(f.at[0], f.at[1])
				b.v = move_toward(b.v, clampf(sqrt(2 * 7.0 * b.p.distance_to(home)), 4, 34), 9 * dt)
				b.p = b.p.move_toward(home, b.v * dt)
				if b.p.distance_to(home) < .5:
					b.p = home
					b.v = 0.0
					b.phase = "land"
					_send_home(b)
			"land":
				if not b.guests.any(func(g): return g.do == "leave" and g.s < 200):
					b.phase = "quiet"
					b.wait = rng.randf_range(12, 40)

static func _send_home(b: Dictionary) -> void:
	for g in b.guests:
		g.do = "leave"
		g.s = 0.0
		g.wait = rng.randf_range(1, 16)
		g.way = _way(FLEET[b.i], g, 1.0 if rng.randf() < .5 else -1.0)
		g.pos = g.way[0][-1]

static func _walk(b: Dictionary, g: Dictionary, dt: float) -> void:
	if g.do == "on":
		g.pos = b.p + seat(g.k).rotated(b.a)
		return
	g.wait -= dt
	if g.wait > 0:
		return
	if g.way.is_empty():
		# comes from whichever side nobody is looking at
		var side := 1.0 if rng.randf() < .5 else -1.0
		for s in [side, -side]:
			var w := _way(FLEET[b.i], g, s)
			if _out_of_sight(w[0][0]):
				g.way = w
				break
		if g.way.is_empty():
			g.wait = 3.0
			return
	g.s += g.v * dt
	var all: float = g.way[1][-1]
	if g.do == "come":
		g.pos = Port.on(g.way, g.s)[0]
		if g.s >= all:
			g.do = "on"
	else:
		g.pos = Port.on(g.way, all - g.s)[0]
		if g.s >= all:
			g.do = "gone" if _out_of_sight(g.pos) else "leave"

## Where every boat is now, and how far it reaches.
static func hulls() -> Array:
	return fleet.map(func(b): return [b.p, L if FLEET[b.i].do != "small" else 60.0])

## Everybody who could have something to say: {pos, c}
func people() -> Array:
	var l := []
	for b in fleet:
		if world.on_screen(b.p, 100):
			for g in b.guests:
				if g.do == "on" or not g.way.is_empty():
					l.append(g)
	return l

func _ready() -> void:
	z_index = -213
	if fleet.is_empty():
		start()
	feet = Node2D.new()
	feet.z_as_relative = false
	feet.z_index = -1
	feet.draw.connect(_draw_feet)
	add_child(feet)

func _process(dt: float) -> void:
	t += dt
	var v: Vector2 = world.view_size() + Vector2(80, 80)
	view = Rect2(world.cam.position - v / 2, v)
	step(dt)
	var near := view.grow(1100).intersects(Rect2(12000, 0, 4800, 6400))
	visible = near
	if near:
		queue_redraw()
		feet.queue_redraw()

func _exit_tree() -> void:
	view = Rect2()

func _body(ci: CanvasItem, g: Dictionary, p: Vector2, r: float) -> void:
	var poly := Art.shape(g.shape, r)
	for i in poly.size():
		poly[i] += p
	ci.draw_circle(p + Vector2(0, r * .8), r * .7, Color(0, 0, 0, .3))
	ci.draw_colored_polygon(poly, Color(g.c.r * .2, g.c.g * .2, g.c.b * .22))
	ci.draw_polyline(Art.closed(poly), Color(g.c, .85), 1.6, true)

func _draw_feet() -> void:
	for b in fleet:
		for g in b.guests:
			if g.do == "on" or g.way.is_empty() or not view.has_point(g.pos):
				continue
			_body(feet, g, g.pos + Vector2(0, sin(t * 7 + g.o) * 1.5 if g.wait <= 0 else 0.0), g.r)

func _draw() -> void:
	for b in fleet:
		if world.on_screen(b.p, 330):
			if b.phase == "small":
				_dinghy(b)
			else:
				_boat(b)
	draw_set_transform(Vector2.ZERO)

func _hull(l: float, w: float) -> PackedVector2Array:
	return PackedVector2Array([Vector2(-l, -w * .82), Vector2(-l + 12, -w), Vector2(l * .42, -w), Vector2(l * .80, -w * .55), Vector2(l, 0), Vector2(l * .80, w * .55), Vector2(l * .42, w), Vector2(-l + 12, w), Vector2(-l, w * .82)])

## Tied to a buoy, with a cover over it. It moves with the water and that's all it does.
func _dinghy(b: Dictionary) -> void:
	var c: Color = FLEET[b.i].c
	var p: Vector2 = b.p + Vector2(sin(t * .6 + b.i), cos(t * .47 + b.i * 2)) * 4
	draw_set_transform(p, b.a + sin(t * .33 + b.i) * .09)
	Art.halo(self, Vector2.ZERO, 95, Color(c, .10))
	var h := _hull(52, 17)
	draw_colored_polygon(h, Color(.06, .07, .10))
	draw_polyline(Art.closed(h), Color(c, .6), 1.8, true)
	for i in 5:
		draw_line(Vector2(-40 + i * 17, -13), Vector2(-34 + i * 17, 13), Color(c, .22), 1.5)
	draw_line(Vector2(52, 0), Vector2(74, 3), Color(.8, .85, .95, .4), 1.2, true)
	draw_circle(Vector2(78, 3), 5, Color(City.ORANGE, .8))

func _boat(b: Dictionary) -> void:
	var f: Dictionary = FLEET[b.i]
	var c: Color = f.c
	var moored: bool = b.v < 2
	var q: Vector2 = b.p + (Vector2(sin(t * .6 + b.i), cos(t * .47 + b.i)) * 1.5 if moored else Vector2.ZERO)
	var k: float = b.party
	draw_set_transform(q, b.a)
	if b.v > 12 and b.phase in ["tour", "roam"]:
		var u: float = b.v / SPEED
		for s in [-1.0, 1.0]:
			for i in 3:
				draw_line(Vector2(L - 40 - i * 24, s * (W * .6 + i * 7)), Vector2(-L - 90 * u - i * 24, s * (W + 34 + i * 10)), Color(.6, .95, 1, (.17 - i * .045) * u), 3)
		draw_primitive(PackedVector2Array([Vector2(-L + 4, -W * .7), Vector2(-L - 130 * u, -W * .3), Vector2(-L - 130 * u, W * .3), Vector2(-L + 4, W * .7)]),
			PackedColorArray([Color(.6, .95, 1, .2 * u), Color(.6, .95, 1, 0), Color(.6, .95, 1, 0), Color(.6, .95, 1, .2 * u)]), PackedVector2Array())
	var beat := pow(.5 + .5 * cos(t * TAU * 1.9), 3)          # they dance to the same 114 beats a minute
	var mood := Color.from_hsv(fposmod(t * .09 + b.i * .23, 1), .6, 1)
	Art.halo(self, Vector2.ZERO, 190, Color(c, .12 + .10 * k))
	if k > 0:
		Art.halo(self, Vector2(-30, 0), 150 + 40 * beat, Color(mood, .30 * k))
	var h := _hull(L, W)
	draw_colored_polygon(h, Color(.055, .066, .095))
	draw_polyline(Art.closed(h), Color(c, .45 + .5 * k), 2.4, true)
	# the dance floor lights up square by square
	for i in 8:
		for j in 4:
			var on: float = (.05 + .22 * k * (.3 + .7 * beat)) if (i + j + int(t * 3.8)) % 2 else .05
			draw_rect(Rect2(-96 + i * 16.5, -29 + j * 14.5, 15, 13), Color(mood.lerp(c, .4), on))
	# wheelhouse
	var cab := PackedVector2Array([Vector2(44, -21), Vector2(66, -16), Vector2(76, 0), Vector2(66, 16), Vector2(44, 21)])
	draw_colored_polygon(cab, Color(c.r * .2, c.g * .2, c.b * .22))
	draw_polyline(Art.closed(cab), Color(c, .5 + .3 * k), 1.6, true)
	draw_line(Vector2(66, -13), Vector2(73, 0), Color(1, .92, .7, .25 + .6 * k), 3)
	draw_line(Vector2(66, 13), Vector2(73, 0), Color(1, .92, .7, .25 + .6 * k), 3)
	for g in b.guests:
		if g.do == "on":
			var d := Vector2(sin(t * 5.97 + g.k * 1.9) * 2.5, -absf(sin(t * 5.97 + g.k)) * 3.5) * k
			_body(self, g, seat(g.k) + d.rotated(-b.a), g.r)
	# a string of lamps round the rail
	for i in 9:
		for s in [-1.0, 1.0]:
			var lit := .25 + .7 * k * (1.0 if (i + int(t * 3.8)) % 3 else .35)
			draw_circle(Vector2(-98 + i * 17, s * (W - 1)), 2.4, Color([City.GOLD, City.ROSE, City.CYAN][i % 3].lerp(Color.WHITE, .3), lit))
	if k > .5:
		for i in 2:
			var u := fposmod(t * .95 + i * .5, 1.0)
			draw_arc(Vector2(-30, 0), 60 + u * 130, 0, TAU, 48, Color(mood, .16 * (1 - u) * k), 2, true)
	draw_circle(Vector2(62, -W * .72), 3, Color(1, .2, .25, .9))
	draw_circle(Vector2(62, W * .72), 3, Color(.25, 1, .5, .9))
	# its name, always the right way up, on the side away from the pier
	var pier := _pier_side(f) if f.has("at") else -1.0
	var flip := absf(wrapf(b.a, -PI, PI)) > PI / 2 + .02
	draw_set_transform(q, b.a + (PI if flip else 0.0))
	Art.text(self, G.disp, Vector2(18 if flip else -18, W + 16 if (pier < 0) != flip else -W - 7), f.name, 13, Color(c, .75), 1)
	draw_set_transform(q, b.a)
	if f.has("at") and moored and b.p.distance_to(Vector2(f.at[0], f.at[1])) < 1:
		for x in [-70.0, 40.0]:
			draw_line(Vector2(x, pier * W), Vector2(x + 10, pier * (W + 12)), Color(.8, .85, .95, .5), 1.5, true)

## Which side of a boat its pier is on: 1 for starboard.
static func _pier_side(f: Dictionary) -> float:
	var x: float = f.at[0]
	var pier: Vector2 = Vector2(12550, 6050) if x < 13000 else (Vector2(13750, 5950) if x < 14000 else Vector2(16170, 2100))
	return signf((pier - Vector2(x, f.at[1])).rotated(-f.at[2]).y)
