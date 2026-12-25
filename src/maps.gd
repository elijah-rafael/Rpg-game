class_name Maps
## Interiors, drawn as text. One character = one 48px cell.
## # wall  . floor  (space) void  = counter  T table  h shelf  B bed  S screen  ~ stage  P syntax tree  C crate
## O pillar  * lit pad  w window wall  < > ^ v conveyor belts  X way out  @ arrival  lower-case letters: markers

const CELL := 48.0

static func room(id: String) -> Dictionary:
	return Content.rooms[id]

static func size(m: Dictionary) -> Vector2i:
	var w := 0
	for r in m.map:
		w = maxi(w, r.length())
	return Vector2i(w, m.map.size())

static func at(m: Dictionary, c: Vector2i) -> String:
	if c.y < 0 or c.y >= m.map.size() or c.x < 0 or c.x >= m.map[c.y].length():
		return " "
	return m.map[c.y][c.x]

static func solid(ch: String) -> bool:
	return ch in ["#", "w", " ", "=", "T", "h", "B", "S", "P", "C", "O"]

static func belt(ch: String) -> Vector2:
	match ch:
		"<": return Vector2.LEFT
		">": return Vector2.RIGHT
		"^": return Vector2.UP
		"v": return Vector2.DOWN
	return Vector2.ZERO

static func marker(id: String, ch: String) -> Vector2:
	var m: Dictionary = room(id)
	for y in m.map.size():
		var x: int = m.map[y].find(ch)
		if x >= 0:
			return Vector2(x + .5, y + .5) * CELL
	if ch != "@":
		push_error("room %s has no marker %s" % [id, ch])
	return Vector2(2, 2) * CELL
