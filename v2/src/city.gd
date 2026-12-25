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

## Yards without a way in. Nothing may be put there; tests/walk.tscn finds new ones.
const SHUT := [Vector2(3242, 8568), Vector2(15451, 8229), Vector2(6974, 259), Vector2(13536, 412), Vector2(14796, 2133),
	Vector2(3368, 305), Vector2(1853, 1395), Vector2(12751, 1483), Vector2(14482, 5535), Vector2(15279, 4921),
	Vector2(7216, 467), Vector2(8855, 12833), Vector2(11026, 8301), Vector2(7308, 12910), Vector2(14040, 10645), Vector2(10806, 8524), Vector2(15563, 8046), Vector2(11324, 1598), Vector2(15596, 4078), Vector2(14927, 8175)]

static func shut(p: Vector2) -> bool:
	return SHUT.any(func(q): return q.distance_squared_to(p) < 22500)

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
