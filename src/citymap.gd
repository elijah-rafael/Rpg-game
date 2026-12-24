class_name CityMap
## The city drawn small, for the case file and the bus. Returns the scale and offset, so callers can add marks.

static var shapes: Array = []

static func draw(ci: CanvasItem, at: Vector2, w: float, simple := false) -> Transform2D:
	var cb := City.BOUNDS
	var k := w / cb.size.x
	var o := at - cb.position * k
	for d in City.DISTRICTS:
		ci.draw_rect(Rect2(o + d[1].position * k, d[1].size * k), Color(d[2], .13 if simple else .07))
	for r in City.voids():
		var q: Rect2 = r.intersection(cb)
		ci.draw_rect(Rect2(o + q.position * k, q.size * k), Color(.08, .25, .32, .6))
	for rd in City.roads():
		if simple and rd[1] < 90:
			continue
		var p := PackedVector2Array()
		for q in rd[0]:
			p.append(o + q * k)
		ci.draw_polyline(p, Color(.35, .45, .6, .35), maxf(2, rd[1] * k))
	if not simple:
		if shapes.is_empty():
			for x in City.buildings():
				var fp := Build.footprint(x)
				for j in fp.size():
					fp[j] += Vector2(x.x, x.y)
				shapes.append([fp, x.c])
		for x in shapes:
			var fp: PackedVector2Array = Transform2D(0, Vector2(k, k), 0, o) * x[0]
			ci.draw_colored_polygon(fp, Color(x[1], .30))
	for p in City.pits():
		ci.draw_circle(o + p[0] * k, p[1] * k, Color(.02, .02, .04))
		ci.draw_arc(o + p[0] * k, p[1] * k, 0, TAU, 30, Color(City.MAG, .5), 1.5)
	for d in City.DISTRICTS:
		Art.text(ci, G.disp, o + Vector2(d[1].get_center().x, d[1].position.y + 190) * k, d[0], 19, Color(d[2].lerp(Color.WHITE, .3), .95), 1)
	return Transform2D(0, Vector2(k, k), 0, o)
