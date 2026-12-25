class_name Build
## Turns footprints into extruded building meshes (see shaders/building.gdshader).

const ROOF := .95
const WALL := .6
const TRIM := .3

var v := PackedVector2Array()
var uv := PackedVector2Array()
var col := PackedColorArray()

func quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, cl: Color) -> void:
	for x in [[a, ua], [b, ub], [c, uc], [a, ua], [c, uc], [d, ud]]:
		v.append(x[0])
		uv.append(x[1])
		col.append(cl)

func prism(p: PackedVector2Array, h0: float, h1: float, neon: Color, seed_u: float, trim := 7.0, base_trim := 0.0) -> void:
	if Geometry2D.is_polygon_clockwise(p):
		p = p.duplicate()
		p.reverse()
	if base_trim > 0:
		outline(p, 0.0, Color(neon.r * .7, neon.g * .7, neon.b * .7), base_trim)
	var n := p.size()
	var u := seed_u
	var w := Color(neon, WALL)
	for i in n:
		var a := p[i]
		var b := p[(i + 1) % n]
		var l := a.distance_to(b)
		quad(a, b, b, a, Vector2(u, h0), Vector2(u + l, h0), Vector2(u + l, h1), Vector2(u, h1), w)
		u += l + 21.0
	var tri := Geometry2D.triangulate_polygon(p)
	for i in tri:
		v.append(p[i])
		uv.append(Vector2(0, h1))
		col.append(Color(neon, ROOF))
	if trim > 0:
		# kept inside the edge, so it never lies across the neighbour it shares a wall with
		var ins := Geometry2D.offset_polygon(p, -trim, Geometry2D.JOIN_MITER)
		outline(ins[0] if ins.size() == 1 and ins[0].size() == p.size() else p, h1, neon, trim)

func outline(p: PackedVector2Array, h: float, neon: Color, w: float) -> void:
	var o := Geometry2D.offset_polygon(p, w, Geometry2D.JOIN_MITER)
	var q := Geometry2D.offset_polygon(p, -w, Geometry2D.JOIN_MITER)
	var c := Color(neon, TRIM)
	if o.size() != 1 or q.size() != 1 or o[0].size() != p.size() or q[0].size() != p.size():
		for i in p.size():
			var a := p[i]
			var b := p[(i + 1) % p.size()]
			var nn := (b - a).orthogonal().normalized() * w
			quad(a + nn, b + nn, b - nn, a - nn, Vector2(1, h), Vector2(1, h), Vector2(-1, h), Vector2(-1, h), c)
		return
	var oo: PackedVector2Array = o[0]
	var qq: PackedVector2Array = q[0]
	# offset_polygon may rotate the start index: match by nearest vertex
	var so := _near(oo, p[0])
	var sq := _near(qq, p[0])
	var n := p.size()
	for i in n:
		quad(oo[(so + i) % n], oo[(so + i + 1) % n], qq[(sq + i + 1) % n], qq[(sq + i) % n], Vector2(1, h), Vector2(1, h), Vector2(-1, h), Vector2(-1, h), c)

static func _near(a: PackedVector2Array, p: Vector2) -> int:
	var best := 0
	for i in a.size():
		if a[i].distance_squared_to(p) < a[best].distance_squared_to(p):
			best = i
	return best

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

static func rect(x: float, y: float, w: float, h: float, cut := 0.0) -> PackedVector2Array:
	if cut <= 0:
		return PackedVector2Array([Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)])
	return PackedVector2Array([Vector2(x + cut, y), Vector2(x + w - cut, y), Vector2(x + w, y + cut), Vector2(x + w, y + h - cut),
		Vector2(x + w - cut, y + h), Vector2(x + cut, y + h), Vector2(x, y + h - cut), Vector2(x, y + cut)])

## Footprint (local to centre) for a building record.
static func footprint(b: Dictionary) -> PackedVector2Array:
	var w: float = b.w
	var h: float = b.h
	var p: PackedVector2Array
	match b.get("s", "rect"):
		"cut": p = rect(-w / 2, -h / 2, w, h, minf(w, h) * .18)
		"round": p = Art.poly(int(b.get("n", 14)), w / 2, PI / 14)
		"L":
			p = PackedVector2Array([Vector2(-w / 2, -h / 2), Vector2(w * .1, -h / 2), Vector2(w * .1, h * .02), Vector2(w / 2, h * .02), Vector2(w / 2, h / 2), Vector2(-w / 2, h / 2)])
		"J":
			p = PackedVector2Array([Vector2(-w * .05, -h / 2), Vector2(w / 2, -h / 2), Vector2(w / 2, h / 2), Vector2(-w / 2, h / 2), Vector2(-w / 2, h * .0), Vector2(-w * .05, h * .0)])
		"U":
			p = PackedVector2Array([Vector2(-w / 2, -h / 2), Vector2(w / 2, -h / 2), Vector2(w / 2, h / 2), Vector2(w * .2, h / 2), Vector2(w * .2, h * .12), Vector2(-w * .2, h * .12), Vector2(-w * .2, h / 2), Vector2(-w / 2, h / 2)])
		"wedge":
			p = PackedVector2Array([Vector2(-w / 2, -h / 2), Vector2(w / 2, -h * .28), Vector2(w / 2, h / 2), Vector2(-w / 2, h / 2)])
		"poly": p = b.poly
		_: p = rect(-w / 2, -h / 2, w, h)
	var rot: float = b.get("rot", 0.0)
	if rot != 0.0:
		p = Transform2D(rot, Vector2.ZERO) * p
	return p

## The glow where a building meets the street. Drawn on the ground, under every building.
static func foot(b: Dictionary) -> ArrayMesh:
	var g := Build.new()
	var c: Color = b.c
	g.outline(footprint(b), 0.0, Color(c.r * .7, c.g * .7, c.b * .7), 9.0)
	return g.mesh()

static func building(b: Dictionary, idx: int) -> ArrayMesh:
	var g := Build.new()
	var p := footprint(b)
	var c: Color = b.c
	var ht: float = b.z
	var s := (idx * 137) % 3000 + 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = idx * 7919 + 13
	g.prism(p, 0, ht, c, s, 7.0)
	if b.get("plain", false):
		return g.mesh()
	# stepped upper storey on the taller ones
	if ht > 125 and b.get("s", "rect") != "U":
		var ins := Geometry2D.offset_polygon(p, -minf(b.w, b.h) * .16, Geometry2D.JOIN_MITER)
		if ins.size() == 1 and ins[0].size() >= 3:
			var top := ht * rng.randf_range(1.18, 1.45)
			g.prism(ins[0], ht, top, c, s + 900, 5.0)
			ht = top
			p = ins[0]
	else:
		var inn := Geometry2D.offset_polygon(p, -12.0, Geometry2D.JOIN_MITER)
		if inn.size() == 1:
			g.outline(inn[0], ht, Color(c.r * .35, c.g * .35, c.b * .35), 3.0)
	# rooftop plant: vents, tanks, access huts
	var bb := Rect2(p[0], Vector2.ZERO)
	for q in p:
		bb = bb.expand(q)
	var want := int(clampf(bb.get_area() / 11000.0, 1, 5))
	var tries := 0
	while want > 0 and tries < 24:
		tries += 1
		var sz := Vector2(rng.randf_range(18, 44), rng.randf_range(16, 36))
		var o := Vector2(rng.randf_range(bb.position.x, bb.end.x - sz.x), rng.randf_range(bb.position.y, bb.end.y - sz.y))
		var r := rect(o.x, o.y, sz.x, sz.y) if rng.randf() < .7 else Art.poly(8, sz.y * .55, 0, o + sz / 2)
		var ok := true
		for q in r:
			if not Geometry2D.is_point_in_polygon(q, p):
				ok = false
		if ok:
			g.prism(r, ht, ht + rng.randf_range(10, 30), Color(c.r * .5, c.g * .5, c.b * .5), 5.0, 2.5)
			want -= 1
	return g.mesh()
