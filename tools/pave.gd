class_name Pave
## The streets as one joined surface. Every line painted on a road is cut where another road takes over,
## so corners, T-junctions and crossings share a single outline instead of lying on top of each other.

const KERB := 13.0
const GAP := 36.0                # paint stops this far short of a junction, which leaves room for the zebra

static var all: Array = []        # [points, width] of every street, set by the baker
static var open: Array = []       # squares and the way along the sea, set by the baker: nothing is painted across them
static var parts: Array = []     # [points, half width, road] and for rounded ends [centre, radius, road]
static var boxes: Array = []     # the ground each part covers
static var kept := {}            # answers worked out before; the streets never change

static func _build() -> void:
	if not parts.is_empty():
		return
	for i in all.size():
		var p: PackedVector2Array = all[i][0]
		parts.append([p, all[i][1] / 2, i])
		for e in [p[0], p[-1]]:
			var joined := false
			for j in all.size():
				if j != i and _corner(e, all[j][0]):
					# two streets that meet end to end: one round outer corner for both
					parts.append([e, maxf(all[i][1], all[j][1]) / 2, i])
					joined = true
				elif j != i and _dist(e, all[j][0]) < all[j][1] / 2:
					joined = true
			if not joined:
				parts.append([e, all[i][1] / 2, i])

	for q in parts:
		var bb := Rect2(q[0], Vector2.ZERO) if q[0] is Vector2 else Rect2(q[0][0], Vector2.ZERO)
		if q[0] is PackedVector2Array:
			for v in q[0]:
				bb = bb.expand(v)
		boxes.append(bb.grow(q[1] + GAP + 4))

## The parts of other streets that come anywhere near road `ri`.
static func _near(ri: int) -> Array:
	if not kept.has(ri):
		var mine := []
		for i in parts.size():
			if parts[i][2] == ri:
				mine.append(boxes[i])
		var out := []
		for i in parts.size():
			if parts[i][2] != ri and mine.any(func(b): return b.intersects(boxes[i])):
				out.append(parts[i])
		kept[ri] = out
	return kept[ri]

static func _corner(e: Vector2, p: PackedVector2Array) -> bool:
	return e.distance_to(p[0]) < 12 or e.distance_to(p[-1]) < 12

static func _dist(e: Vector2, p: PackedVector2Array) -> float:
	var d := INF
	for i in p.size() - 1:
		d = minf(d, Geometry2D.get_closest_point_to_segment(e, p[i], p[i + 1]).distance_to(e))
	return d

## The outline of one part, grown past its edge by `more`.
static func _shape(part: Array, more: float) -> PackedVector2Array:
	var r: float = part[1] + more
	if part[0] is Vector2:
		var c := PackedVector2Array()
		for i in 28:
			c.append(part[0] + Vector2.from_angle(TAU * i / 28) * r)
		return c
	return Geometry2D.offset_polyline(part[0], r, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)[0]

static func _cut(lines: Array, by: PackedVector2Array) -> Array:
	var out := []
	for l in lines:
		out.append_array(Geometry2D.clip_polyline_with_polygon(l, by))
	return out

## Every surface, for filling in.
static func surfaces(more: float) -> Array:
	_build()
	return parts.map(func(q): return _shape(q, more))

## The line round the outside of all the streets together, `more` past the asphalt: [points, road].
static func outline(more: float) -> Array:
	_build()
	var key := "o%s" % more
	if kept.has(key):
		return kept[key]
	var s := surfaces(more)
	var out := []
	for i in s.size():
		var ring: PackedVector2Array = s[i].duplicate()
		ring.append(ring[0])
		var left := [ring]
		for j in s.size():
			if j != i and boxes[i].intersects(boxes[j]):
				left = _cut(left, s[j])
		for l in left:
			out.append([l, parts[i][2]])
	kept[key] = out
	return out

## A line that runs along road `ri`, stopped short of every junction.
static func along(ri: int, line: PackedVector2Array) -> Array:
	_build()
	var left := [line]
	for q in _near(ri):
		left = _cut(left, _shape(q, GAP))
	for q in open:
		left = _cut(left, q)
	return left.filter(func(l): return Crowd._len(l) > 24)

## Is a point on road `ri` inside a junction?
static func crossing(ri: int, p: Vector2) -> bool:
	_build()
	for q in _near(ri):
		if (p.distance_to(q[0]) if q[0] is Vector2 else _dist(p, q[0])) < q[1] + GAP:
			return true
	return false

## Every 8 units along road `ri`: 1 under a junction, 0 in the open.
static func hidden(ri: int, road: PackedVector2Array) -> PackedByteArray:
	var key := "h%d" % ri
	if not kept.has(key):
		var h := PackedByteArray()
		for i in int(Crowd._len(road) / 8) + 2:
			h.append(int(crossing(ri, Crowd.at(road, i * 8.0)[0])))
		kept[key] = h
	return kept[key]

## Does the painted line end here because the street itself does, and not because of a junction?
static func open_end(road: PackedVector2Array, p: Vector2) -> bool:
	return p.distance_to(road[0]) < 2 or p.distance_to(road[-1]) < 2
