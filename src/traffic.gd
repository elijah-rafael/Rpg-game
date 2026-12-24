class_name Traffic
extends Node2D
## Cars and the tram run on their own level, under roads made of glass. Nobody up here can touch them,
## and they can never cover anyone. Boats, out on the water, live here too.

const DROP := .05                # how much smaller, and nearer the middle, the lower level looks
const HW := .36                  # half the glass, as a share of the road's width
const GLASS := [0, 16, 1, 2, 3, 4, 8, 9, 10, 11, 13, 14]
const BUSES := [1, 2]
const FLOOR := Color(.014, .021, .037)

var world
var cars: Array = []
var boats: Array = []
var roads: Array = []
var boxes := {}                  # road -> rectangle around its glass, to skip far ones quickly
var walls: ShaderMaterial
var live: Node2D                 # redrawn every frame; everything else is drawn once

func _ready() -> void:
	z_index = -14
	roads = City.roads()
	var rng := RandomNumberGenerator.new()
	rng.seed = 31337
	for q in [[0, 4], [3, 3], [4, 3], [9, 4], [8, 1], [10, 1], [11, 1], [13, 1], [14, 1]]:  # road, cars each way
		var rd: Array = roads[q[0]]
		var L := Crowd._len(rd[0])
		for dir in [1, -1]:
			# one speed per lane, so nobody drives through the car in front
			var v := rng.randf_range(120, 190)
			var start := rng.randf() * L
			for i in q[1]:
				cars.append({"p": rd[0], "len": L, "s": fposmod(start + (i + rng.randf() * .6) * L / q[1], L), "v": v * dir, "w": rd[1], "c": [City.CYAN, City.ORANGE, City.ROSE, City.ICE, City.GOLD][rng.randi() % 5], "tram": false})
	for ri in BUSES:
		cars.append({"p": roads[ri][0], "len": Crowd._len(roads[ri][0]), "s": 400.0, "v": 170.0, "w": roads[ri][1], "c": City.CYAN, "tram": true})
	for i in 4:
		boats.append({"s": rng.randf() * 3140, "v": rng.randf_range(40, 70) * (1 if i % 2 else -1)})
	for ri in GLASS:
		var r := Rect2(roads[ri][0][0], Vector2.ZERO)
		for q in roads[ri][0]:
			r = r.expand(q)
		boxes[ri] = r.grow(roads[ri][1] * HW)
	var kerbs := _kerbs()
	var wall := MeshInstance2D.new()
	wall.mesh = _wall_mesh(kerbs)
	walls = ShaderMaterial.new()
	walls.shader = load("res://shaders/underpass.gdshader")
	walls.set_shader_parameter("drop", DROP)
	wall.material = walls
	add_child(wall)
	live = Node2D.new()
	live.draw.connect(_draw_live)
	add_child(live)
	var glass := Node2D.new()
	glass.draw.connect(_draw_glass.bind(glass, kerbs))
	add_child(glass)

func _process(dt: float) -> void:
	for c in cars:
		c.s = fposmod(c.s + c.v * dt, c.len)
	for b in boats:
		b.s = fposmod(b.s + b.v * dt, 3140.0)
	walls.set_shader_parameter("cam", world.cam.position)
	live.queue_redraw()

func _draw() -> void:
	for ri in GLASS:
		draw_polyline(roads[ri][0], FLOOR, roads[ri][1] * HW * 2)

# ------------------------------------------------------------------ the openings

## Is p over the glass of any road except `skip`?
func _over(p: Vector2, skip: int) -> bool:
	for ri in GLASS:
		if ri == skip or not boxes[ri].has_point(p):
			continue
		var hw: float = roads[ri][1] * HW - .5
		var l: PackedVector2Array = roads[ri][0]
		for i in l.size() - 1:
			if Geometry2D.get_closest_point_to_segment(p, l[i], l[i + 1]).distance_squared_to(p) < hw * hw:
				return true
	return false

## Edges of the glass as [from, to, direction inwards, colour], leaving gaps where roads meet.
func _kerbs() -> Array:
	var out := []
	for ri in GLASS:
		var l: PackedVector2Array = roads[ri][0]
		var hw: float = roads[ri][1] * HW
		var n := l.size()
		var loop := l[0].distance_to(l[n - 1]) < 1.0
		var tint: Color = City.CYAN if ri in BUSES else City.district(l[n / 2])[2]
		for side in [-1.0, 1.0]:
			var edge := PackedVector2Array()
			for i in n:
				var before := (l[i] - l[i - 1]).normalized() if i > 0 else ((l[0] - l[n - 2]).normalized() if loop else (l[1] - l[0]).normalized())
				var after := (l[i + 1] - l[i]).normalized() if i < n - 1 else ((l[1] - l[0]).normalized() if loop else before)
				var m := (before.orthogonal() + after.orthogonal()).normalized()
				edge.append(l[i] + m * side * hw / maxf(.4, m.dot(after.orthogonal())))
			for i in n - 1:
				_split(out, edge[i], edge[i + 1], -(l[i + 1] - l[i]).normalized().orthogonal() * side, tint, ri)
		if not loop:
			for e in [[l[0], (l[1] - l[0]).normalized()], [l[n - 1], (l[n - 2] - l[n - 1]).normalized()]]:
				var o: Vector2 = e[1].orthogonal() * hw
				_split(out, e[0] - o, e[0] + o, e[1], tint, ri)
	return out

func _split(out: Array, a: Vector2, b: Vector2, inward: Vector2, tint: Color, ri: int) -> void:
	var steps := maxi(1, int(a.distance_to(b) / 4))
	var from := -1
	for i in steps + 1:
		var open := i < steps and not _over(a.lerp(b, (i + .5) / steps), ri)
		if open and from < 0:
			from = i
		elif not open and from >= 0:
			out.append([a.lerp(b, float(from) / steps), a.lerp(b, float(i) / steps), inward, tint])
			from = -1

func _wall_mesh(kerbs: Array) -> ArrayMesh:
	var v := PackedVector2Array()
	var uv := PackedVector2Array()
	var col := PackedColorArray()
	for k in kerbs:
		var c := Color(k[2].x * .5 + .5, k[2].y * .5 + .5, 0)
		for q in [[k[0], 0], [k[1], 0], [k[1], 1], [k[0], 0], [k[1], 1], [k[0], 1]]:
			v.append(q[0])
			uv.append(Vector2(0, q[1]))
			col.append(c)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_COLOR] = col
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m

func _draw_glass(ci: Node2D, kerbs: Array) -> void:
	for ri in GLASS:
		var rd: Array = roads[ri]
		var hw: float = rd[1] * HW
		var x := 70.0
		var L := Crowd._len(rd[0])
		while x < L:
			var a := Crowd.at(rd[0], x)
			var d: Vector2 = a[1]
			var n := d.orthogonal()
			if not _over(a[0] + n * hw, ri) and not _over(a[0] - n * hw, ri):
				# a seam between two panes, and the sky sliding off one of them
				ci.draw_line(a[0] - n * hw, a[0] + n * hw, Color(.5, .7, 1, .12), 2)
				ci.draw_line(a[0] - n * hw * .75 + d * 20, a[0] - n * hw * .1 + d * 46, Color(.7, .85, 1, .05), 9)
			x += 130
	for k in kerbs:
		ci.draw_line(k[0], k[1], Color(k[3], .38), 2)
	for ri in GLASS:
		Streets.names(ci, roads[ri])

# ------------------------------------------------------------------ the lower level

func _draw_live() -> void:
	var cam: Vector2 = world.cam.position
	for ri in BUSES:
		# the system bus really is eight parallel lines
		var l: PackedVector2Array = roads[ri][0]
		var hw: float = roads[ri][1] * HW
		for i in l.size() - 1:
			var n := (l[i + 1] - l[i]).normalized().orthogonal()
			var lat := ((cam - l[i]) * DROP).dot(n)
			for k in 8:
				var o := lat + (k - 3.5) * hw * .2
				if absf(o) < hw:
					live.draw_line(l[i] + n * o, l[i + 1] + n * o, Color(City.CYAN, .13), 1.5)
	for c in cars:
		var a := Crowd.at(c.p, c.s)
		if world.on_screen(a[0], 340):
			_vehicle(c, a, cam)
	for b in boats:
		var p := Vector2(2260 + b.s, 4274 if b.v > 0 else 4206)
		if world.on_screen(p, 80):
			live.draw_set_transform(p, 0.0 if b.v > 0 else PI)
			live.draw_colored_polygon(PackedVector2Array([Vector2(26, 0), Vector2(10, -11), Vector2(-24, -9), Vector2(-24, 9), Vector2(10, 11)]), Color(.07, .08, .11))
			live.draw_circle(Vector2(-6, 0), 4, Color(City.GOLD, .9))
			Art.halo(live, Vector2(-6, 0), 50, Color(City.GOLD, .25))
	live.draw_set_transform(Vector2.ZERO)

func _vehicle(c: Dictionary, a: Array, cam: Vector2) -> void:
	var d: Vector2 = a[1]
	var shift: Vector2 = (cam - a[0]) * DROP
	var lat := shift.dot(d.orthogonal())
	live.draw_set_transform(a[0] + d * shift.dot(d), d.angle())
	var hw: float = c.w * HW - 1
	if c.tram:
		for j in 3:
			var x := -j * 88.0
			_part(Rect2(x - 41, lat - 21, 82, 42), hw, Color(.045, .072, .10))
			_part(Rect2(x - 41, lat - 21, 82, 2), hw, Color(City.CYAN, .42))
			_part(Rect2(x - 41, lat + 19, 82, 2), hw, Color(City.CYAN, .42))
			for i in 4:
				_part(Rect2(x - 35 + i * 18, lat - 15, 13, 30), hw, Color(1, .93, .75, .20))
		return
	var f := signf(c.v)
	var o: float = lat + f * c.w * .15
	var bx := func(x: float, w: float) -> float: return x if f > 0 else -x - w
	_part(Rect2(-14, o - 7.5, 28, 15), hw, Color(c.c, .30))
	_part(Rect2(-12, o - 5.5, 24, 11), hw, Color(.045, .055, .085))
	_part(Rect2(bx.call(-6, 9), o - 5, 9, 10), hw, Color(c.c, .12))
	_part(Rect2(bx.call(12, 3), o - 6.5, 3, 13), hw, Color(1, .97, .85, .6))
	_part(Rect2(bx.call(-15, 3), o - 6.5, 3, 13), hw, Color(1, .2, .25, .5))
	for i in 6:
		_part(Rect2(bx.call(15 + i * 12, 12), o - 7 - i, 12, 14 + i * 2), hw, Color(1, .97, .85, .075 - i * .012))

## Draws the piece of a rectangle that shows through the glass; the rest is under the pavement.
func _part(r: Rect2, hw: float, c: Color) -> void:
	var y0 := maxf(r.position.y, -hw)
	var y1 := minf(r.end.y, hw)
	if y1 > y0:
		live.draw_rect(Rect2(r.position.x, y0, r.size.x, y1 - y0), c)
