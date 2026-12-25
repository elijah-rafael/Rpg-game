class_name CityMap
## The city drawn small, for the case file and the station. Drawing it once is enough, so it is kept as a mesh.

static var mesh: ArrayMesh
const SEA := Color(.022, .098, .165)
const ALL := Rect2(100, 100, 16200, 13000)

static func _make() -> void:
	City.read()
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var add := func(p: PackedVector2Array, col: Color) -> void:
		for i in Geometry2D.triangulate_polygon(p):
			v.append(p[i])
			c.append(col)
	# the shore, then the land on it, and what sticks out into the water a little lighter, because it is so narrow
	for l in City.d.land:
		for q in Geometry2D.offset_polygon(l, 34):
			add.call(q, Color(.17, .42, .50))
	for i in City.d.land.size():
		var l: PackedVector2Array = City.d.land[i]
		add.call(l, Color(.20, .25, .34) if l.size() == 4 else Color(.045, .058, .09))
	for z in City.d.zones:
		add.call(z[1], {"park": Color(.05, .16, .12), "lake": SEA, "pool": SEA}.get(z[0], Color(.02, .02, .03)))
	for r in City.d.roads:
		for q in Geometry2D.offset_polyline(r[1], maxf(24, r[2] * .5)):
			add.call(q, Color(.10, .13, .19))
	for b in City.d.map:
		var k: Color = b[1]
		add.call(b[0], Color(k.r * .42, k.g * .42, k.b * .42) if not b[2] else Color(k.r * .85, k.g * .85, k.b * .85))
	for m in City.d.motorways:
		for q in Geometry2D.offset_polyline(m, 34):
			for r in Geometry2D.intersect_polygons(q, Build.rect(-150, -150, 16500, 13500)):
				add.call(r, Color(.42, .37, .24))
	mesh = ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)

## Returns the scale and offset, so callers can add marks.
static func draw(ci: CanvasItem, at: Vector2, w: float) -> Transform2D:
	if mesh == null:
		_make()
	var k := w / ALL.size.x
	var tf := Transform2D(0, Vector2(k, k), 0, at - ALL.position * k)
	ci.draw_rect(Rect2(at, ALL.size * k), SEA)
	ci.draw_mesh(mesh, null, tf)
	var rail := PackedVector2Array()
	for q in City.d.rail:
		rail.append(tf * q)
	ci.draw_polyline(rail, Color(City.ICE, .75), 2.5, true)
	var lv: int = G.party.trace.lv
	for s in City.d.sectors:
		if s in ["5", "6"]:
			continue
		var d: Array = City.info(s)
		var o: Vector2 = tf * {"1": Vector2(2750, 3000), "2": Vector2(8100, 3180), "3": Vector2(13300, 3250), "4": Vector2(2750, 7850), "7": Vector2(2750, 10250), "8": Vector2(8100, 9500), "9": Vector2(13200, 9300)}[s]
		var tw := G.disp.get_string_size(d[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
		ci.draw_rect(Rect2(o + Vector2(-tw / 2 - 7, -19), Vector2(tw + 14, 41)), Color(.02, .025, .045, .78))
		Art.text(ci, G.disp, o, d[0], 20, d[2].lerp(Color.WHITE, .3), 1)
		Art.text(ci, G.bold, o + Vector2(0, 16), "Lv %d-%d" % [d[3], d[4]], 14, level_tint(d[3], d[4], lv), 1)
	# the Kernel: what it is, and whether you can go there. Once you can, the way there as well
	var open: bool = G.cond("from:crossing")
	var o: Vector2 = tf * (City.ISLE + Vector2(860, 0))
	var tw := G.disp.get_string_size("THE KERNEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
	ci.draw_rect(Rect2(o + Vector2(0, -21), Vector2(tw + 14, 41)), Color(.02, .025, .045, .78))
	Art.text(ci, G.disp, o + Vector2(7, -2), "THE KERNEL", 20, City.ICE)
	var d: Array = City.info("5")
	Art.text(ci, G.bold, o + Vector2(7, 14), "Lv %d-%d" % [d[3], d[4]] if open else "RESTRICTED", 14, level_tint(d[3], d[4], lv) if open else Color("ff5a68"))
	if open:
		var a: Vector2 = tf * Vector2(7600, 8420)
		var b: Vector2 = tf * Vector2(8200, 7380)
		for i in 5:
			ci.draw_line(a.lerp(b, i / 5.0), a.lerp(b, (i + .55) / 5.0), City.ICE, 2, true)
	return tf

## Green where you are past it, white where you belong, red where you are not ready yet.
static func level_tint(lo: int, hi: int, lv: int) -> Color:
	return Color("80e0a0") if lv > hi else (Color.WHITE if lv >= lo - 1 else Color("ff5a68"))
