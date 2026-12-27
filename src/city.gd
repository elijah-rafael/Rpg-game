class_name City
## The city as tools/bake.gd left it in data/city.dat: the part you need all the time is read once,
## the rest comes in chunks (see cityview.gd).

const ROSE := Color("ff5f8f")
const MAG := Color("d66bff")
const CYAN := Color("4fe0e6")
const ICE := Color("cfe6ff")
const GREEN := Color("4fe39a")
const TEAL := Color("36b8b0")
const ORANGE := Color("ff944d")
const VIOLET := Color("9a7bff")
const ACID := Color("b9e04f")
const GOLD := Color("ffcf6b")
const BLUE := Color("4aa8ff")
const WARM := Color("ffc98a")
const SKY := Color("8fc4ff")

const BOUNDS := Rect2(100, 100, 15900, 13000)
const ISLE := Vector2(8200, 6500)
const CH := Vector2(1350, 1100)
const Z_RAIL := 350.0

static var d := {}               # what the baker saved, except the chunks
static var blob := PackedByteArray()
static var where := {}           # chunk -> [offset, packed size, size]

static func read() -> void:
	if not d.is_empty():
		return
	var f := FileAccess.open("res://data/city.dat", FileAccess.READ)
	if f == null:
		return            # only the baker runs without it
	var n := f.get_32()
	var raw := f.get_32()
	d = bytes_to_var(f.get_buffer(n).decompress(raw, FileAccess.COMPRESSION_ZSTD))
	blob = f.get_buffer(f.get_length() - f.get_position())
	for c in d.chunks:
		where[c[0]] = [c[1], c[2], c[3]]

## One chunk, unpacked. Safe to call from a worker thread.
static func chunk(k: Vector2i) -> Dictionary:
	var w: Array = where[k]
	return bytes_to_var(blob.slice(w[0], w[0] + w[1]).decompress(w[2], FileAccess.COMPRESSION_ZSTD))

## The Kernel's island and its landing. Only a boat goes there.
static func on_isle(p: Vector2) -> bool:
	return p.distance_to(ISLE) < 900

static func sector(p: Vector2) -> String:
	if p.distance_to(ISLE) < 1000:
		return "5"
	var c := clampi(int(floor(p.x / 5400.0)), 0, 2)
	var r := clampi(int(floor(p.y / 4400.0)), 0, 2)
	if r == 1:
		if c == 0 or p.x < 6400:
			return "4"
		if c == 1:
			return "2" if p.y < 5400 else ("8" if p.y > 7500 else "6")
		return "3" if p.y < 6100 else ("9" if p.y > 7000 else "6")
	return ["123", "", "789"][r][c]

## [name, what it says under the name, colour, lowest level, highest level]
static func info(s: String) -> Array:
	read()
	return d.sectors[s]

## More than you can take on yet. The levels themselves are never shown.
static func dangerous(s: String) -> bool:
	return G.party.trace.lv < info(s)[3]

static func tint(p: Vector2) -> Color:
	return info(sector(p))[2]

## The street door of a named building: where it is, and which way is out.
static func door(id: String) -> Array:
	read()
	return d.doors.get(id, [])

static func stops() -> Dictionary:
	read()
	return d.stops

## Where you stand under the line to take the train.
static func stop(s: String) -> Vector2:
	return d.rail[d.stops[s]]

static func is_bad(b: Array) -> bool:
	return b[2] == 0 or (G.ch() >= b[2] and G.ch() < 13)

## What tools/street.gd worked out from the finished city: which ground you can get to, and good places for
## people and for trouble.  reach: one bit for every STEP x STEP of the map; folk, wild: sector -> places
static var street := {}
const STEP := 28.0
const WIDE := 584

static func read_street() -> void:
	if street.is_empty():
		var f := FileAccess.open("res://data/street.dat", FileAccess.READ)
		street = f.get_var() if f != null else {"folk": {}, "wild": {}}

## Is this somewhere nobody can walk to, a yard without a way in?
static func shut(p: Vector2) -> bool:
	read_street()
	if not street.has("reach"):
		return false
	var c := Vector2i((p / STEP).round())
	for x in [0, -1, 1]:
		for y in [0, -1, 1]:
			var k: int = (c.y + y) * WIDE + c.x + x
			if k >= 0 and k < street.reach.size() * 8 and street.reach[k >> 3] >> (k & 7) & 1:
				return false
	return true

## Where the k-th person in the streets of a sector stands. INF once every stretch of street has somebody.
static func folk(s: String, k: int) -> Vector2:
	read_street()
	var a: Array = street.folk.get(s, [])
	return a[k] if k < a.size() else Vector2.INF

## Can somebody this big stand here?
static func roomy(p: Vector2, r := 17.0) -> bool:
	for k in d.grid.get(Vector2i((p / 200).floor()), []):
		var poly: PackedVector2Array = d.solids[k]
		if Geometry2D.is_point_in_polygon(p, poly):
			return false
		for i in poly.size():
			if Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()]).distance_squared_to(p) < r * r:
				return false
	return true
