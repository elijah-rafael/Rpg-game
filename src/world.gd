class_name World
extends Node2D
## One map: the city, or an interior. Builds itself from City / Maps, runs movement, pings and meetings.

const SPEED := 250.0
const WALL_H := 74.0
const ALLEY := Rect2(358, 1575, 176, 530)          # where the game starts
const GATE := Rect2(531, 1790, 12, 95)             # its one way out, shut until the scene is done
const ALLEY_ZOOM := 1.75
var veil: ColorRect

var id := "city"
var m := {}
var player: CharacterBody2D
var hero: Node2D
var cam: Camera2D
var zoom := .9                   # a tall screen is narrow, so pull back a little
var ents: Array[Ent] = []
var solids: Array = []           # polygons, for cheap point tests
var grid := {}                   # coarse buckets into solids
var bmat: ShaderMaterial
var bnodes: Array = []
var roofs: Array = []
var ents_root: Node2D
var fx: Node2D
var crowd: Node2D
var t := 0.0
var move := Vector2.ZERO         # wanted direction, 0..1, from the joystick
var facing := Vector2(0, 1)
var trail: Array[Vector2] = []
var pings: Array = []
var ping_cd := 0.0
var safe_t := 0.0                # no encounters just after a fight or a door
var shake := 0.0
var near: Ent = null
var district_name := ""
var busy := false                # a script, menu or battle is running
var shapes: Array = []           # per building: outline, how high it reaches, roof sign
var rows: Array = []             # who can hide whom: [a, b, normal, offset]; past the line, b is the nearer one
var rows_was := PackedByteArray()
var bad: Node2D
var accent := Color.WHITE
var sweep_y := -400.0
var sweep_wait := 3.0
var steps := 0.0
var cam_to := Vector2.INF
var gate: StaticBody2D
var gate_t := 0.0                # time since somebody last leaned on it

## Nobody moves, chases or talks while a script runs or a door is taking you somewhere.
func frozen() -> bool:
	return busy or G.main.moving

func build(map_id: String) -> void:
	id = map_id
	bmat = ShaderMaterial.new()
	bmat.shader = load("res://shaders/building.gdshader")
	ents_root = Node2D.new()
	ents_root.y_sort_enabled = true
	if id == "city":
		_build_city()
	else:
		_build_room()
	add_child(ents_root)
	_build_player()
	fx = Node2D.new()
	fx.z_index = 6
	fx.draw.connect(_draw_fx)
	add_child(fx)
	for d in Data.entities():
		if d.m == id:
			var e := Ent.new()
			var p: Vector2
			if d.p is String:
				p = Maps.marker(id, d.p)
			else:
				p = d.p if id == "city" else d.p * Maps.CELL
			e.setup(d, self, p)
			ents.append(e)
			ents_root.add_child(e)
	refresh()

# ------------------------------------------------------------------ building the place

func _build_city() -> void:
	accent = Color("4fe0e6")
	var bounds := City.BOUNDS
	var gmat := ShaderMaterial.new()
	gmat.shader = load("res://shaders/ground.gdshader")
	var ground := Node2D.new()
	ground.material = gmat
	ground.z_index = -20
	ground.draw.connect(func():
		for d in City.DISTRICTS:
			ground.draw_rect(d[1], d[2]))
	add_child(ground)
	var wat := ShaderMaterial.new()
	wat.shader = load("res://shaders/water.gdshader")
	var water := Node2D.new()
	water.material = wat
	water.z_index = -19
	water.draw.connect(func():
		water.draw_rect(Rect2(1310, 500, 520, 190), Color.WHITE)
		# the harbour is the sea: one sheet of water from the quay to the horizon
		water.draw_rect(Rect2(2230, Port.QUAY, 5600, 2600), Color.WHITE))
	add_child(water)
	var streets := Streets.new()
	streets.z_index = -15
	add_child(streets)
	var i := 0
	for b in City.buildings():
		i += 1
		_add_building(b, i)
	for v in City.voids():
		solids.append(Build.rect(v.position.x, v.position.y, v.size.x, v.size.y))
	for v in City.aprons():
		solids.append(Build.rect(v.position.x, v.position.y, v.size.x, v.size.y))
	for p in City.pits():
		solids.append(Art.poly(20, p[1], 0, p[0]))
	for tr in Streets.trees():
		solids.append(Art.poly(8, 15, 0, tr))
	for s in Streets.stalls():
		solids.append(Build.rect(s[0].x - 44, s[0].y - 22, 88, 40))
	var b := bounds
	for w in [Rect2(b.position.x - 200, b.position.y - 200, b.size.x + 400, 200), Rect2(b.position.x - 200, b.end.y, b.size.x + 400, 200),
		Rect2(b.position.x - 200, b.position.y - 200, 200, b.size.y + 400), Rect2(b.end.x, b.position.y - 200, 200, b.size.y + 400)]:
		solids.append(Build.rect(w.position.x, w.position.y, w.size.x, w.size.y))
	_index_solids(true)
	bad = Node2D.new()
	bad.z_index = -4
	bad.draw.connect(_draw_bad)
	add_child(bad)
	var decor := Decor.new()
	decor.world = self
	decor.z_index = -6
	add_child(decor)
	var traffic := Traffic.new()
	traffic.world = self
	add_child(traffic)
	var port := Port.new()
	port.world = self
	add_child(port)
	_add_gate()
	crowd = Crowd.new()
	crowd.world = self
	crowd.z_index = -1
	add_child(crowd)

func _add_gate() -> void:
	gate = StaticBody2D.new()
	gate.position = GATE.get_center()
	var cs := CollisionShape2D.new()
	var rs := RectangleShape2D.new()
	rs.size = GATE.size
	cs.shape = rs
	gate.add_child(cs)
	gate.z_index = 7
	gate.draw.connect(_draw_gate)
	add_child(gate)

func in_alley() -> bool:
	return id == "city" and G.stage == 0

func _draw_gate() -> void:
	# a cordon of light, brighter when you lean on it
	var c := Art.AMBER
	var h := GATE.size.y / 2
	for i in 4:
		var x := (i - 1.5) * 4.0
		gate.draw_line(Vector2(x, -h), Vector2(x, h), Color(c, .25 + .2 * sin(t * 3 + i) + .4 * maxf(0, 1 - gate_t)), 1.5)
	for y in [-h, h]:
		gate.draw_circle(Vector2(0, y), 7, Color(.06, .07, .1))
		gate.draw_arc(Vector2(0, y), 7, 0, TAU, 20, c, 2, true)
	Art.halo(gate, Vector2.ZERO, 90, Color(c, .22))

func _add_building(b: Dictionary, i: int) -> void:
	var n := MeshInstance2D.new()
	n.mesh = Build.building(b, i)
	n.material = bmat
	n.position = Vector2(b.x, b.y)
	n.z_index = 10
	add_child(n)
	bnodes.append(n)
	var foot := MeshInstance2D.new()
	foot.mesh = Build.foot(b)
	foot.material = bmat
	foot.position = n.position
	foot.z_index = 9
	add_child(foot)
	var fp := Build.footprint(b)
	var wp := PackedVector2Array()
	for q in fp:
		wp.append(q + n.position)
	solids.append(wp)
	shapes.append([Geometry2D.convex_hull(wp), b.z * (1.5 if b.z > 125 else 1.0) + 30, null])
	if b.name != "":
		var l := RoofSign.new()
		l.setup(b)
		l.z_index = 11
		add_child(l)
		shapes[-1][2] = l
		roofs.append(l)

func _index_solids(bodies: bool) -> void:
	var sb := StaticBody2D.new()
	for k in solids.size():
		var p: PackedVector2Array = solids[k]
		var bb := Rect2(p[0], Vector2.ZERO)
		for q in p:
			bb = bb.expand(q)
		bb = bb.grow(30)
		for gx in range(int(floor(bb.position.x / 200)), int(floor(bb.end.x / 200)) + 1):
			for gy in range(int(floor(bb.position.y / 200)), int(floor(bb.end.y / 200)) + 1):
				var key := Vector2i(gx, gy)
				if not grid.has(key):
					grid[key] = []
				grid[key].append(k)
		if bodies:
			var c := CollisionPolygon2D.new()
			c.polygon = p
			sb.add_child(c)
	add_child(sb)

func _build_room() -> void:
	m = Maps.ALL[id]
	accent = Color(m.col)
	var sz := Maps.size(m)
	var room := Room.new()
	room.m = m
	room.z_index = -20
	add_child(room)
	# walls: merge runs of cells into low extruded blocks
	var i := 0
	var sb := StaticBody2D.new()
	var cs := Maps.CELL
	for y in range(-1, sz.y + 1):
		var x := -1
		while x <= sz.x:
			var ch := Maps.at(m, Vector2i(x, y))
			if not Maps.solid(ch):
				x += 1
				continue
			var x1 := x
			while x1 + 1 <= sz.x and Maps.at(m, Vector2i(x1 + 1, y)) == ch:
				x1 += 1
			var rect := Rect2(x * cs, y * cs, (x1 - x + 1) * cs, cs)
			var shape := RectangleShape2D.new()
			shape.size = rect.size
			var c := CollisionShape2D.new()
			c.shape = shape
			c.position = rect.get_center()
			sb.add_child(c)
			solids.append(Build.rect(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
			i += 1
			_room_block(ch, rect, i)
			x = x1 + 1
	add_child(sb)
	var e := Build.new()
	for y in sz.y:
		for x in sz.x:
			if not Maps.at(m, Vector2i(x, y)) in ["#", "w"]:
				continue
			for d in [Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 0), Vector2i(-1, 0)]:
				if Maps.at(m, Vector2i(x, y) + d) in ["#", "w", " "]:
					continue
				var n := Vector2(d)
				var mid := (Vector2(x, y) + Vector2(.5, .5) + n * .5) * cs
				var along := n.orthogonal() * cs * .5
				var ec := Color(accent.r * .8, accent.g * .8, accent.b * .8, Build.TRIM)
				e.quad(mid - along + n * 6, mid + along + n * 6, mid + along - n * 6, mid - along - n * 6, Vector2(1, WALL_H), Vector2(1, WALL_H), Vector2(-1, WALL_H), Vector2(-1, WALL_H), ec)
	var en := MeshInstance2D.new()
	en.mesh = e.mesh()
	en.material = bmat
	en.z_index = 395
	add_child(en)
	_index_solids(false)

func _room_block(ch: String, r: Rect2, i: int) -> void:
	var g := Build.new()
	var c := accent
	var half := r.size / 2
	var dimc := Color(c.r * .55, c.g * .55, c.b * .55)
	match ch:
		"#", "w":
			g.prism(Build.rect(-half.x, -half.y, r.size.x, r.size.y), 0, WALL_H, Color(c.r * .75, c.g * .75, c.b * .75), 4000.0 if ch == "#" else i * 61.0, 0.0)
			for k in g.col.size():
				if g.col[k].a > .8:
					g.col[k].a = .86
		"=": g.prism(Build.rect(-half.x, -half.y + 5, r.size.x, r.size.y - 10), 0, 26, c, 4000.0, 3.5)
		"T": g.prism(Build.rect(-half.x + 3, -half.y + 3, r.size.x - 6, r.size.y - 6), 0, 20, dimc, 4000.0, 3.0)
		"h": g.prism(Build.rect(-half.x, -half.y + 4, r.size.x, r.size.y - 8), 0, 58, dimc, i * 37.0, 3.5)
		"B": g.prism(Build.rect(-half.x + 4, -half.y + 2, r.size.x - 8, r.size.y - 4), 0, 14, dimc, 4000.0, 3.0)
		"S": g.prism(Build.rect(-half.x + 5, -half.y + 14, r.size.x - 10, 16), 0, 40, c, i * 37.0, 3.5)
		"C": g.prism(Build.rect(-half.x + 2, -half.y + 2, r.size.x - 4, r.size.y - 4), 0, 42, [Color("ff944d"), Color("36b8b0"), Color("4aa8ff"), Color("9a7bff")][i % 4].lerp(c, .3), 4000.0, 4.0)
		"O": g.prism(Art.poly(8, 21, PI / 8), 0, 92, dimc, 4000.0, 4.0)
		_: return
	var n := MeshInstance2D.new()
	n.mesh = g.mesh()
	n.material = bmat
	n.position = r.get_center()
	n.z_index = 10
	add_child(n)
	bnodes.append(n)
	shapes.append([Build.rect(r.position.x, r.position.y, r.size.x, r.size.y), 100.0, null])

func _build_player() -> void:
	player = CharacterBody2D.new()
	player.motion_mode = CharacterBody2D.MOTION_MODE_FLOATING
	var c := CollisionShape2D.new()
	var s := CircleShape2D.new()
	s.radius = 17
	c.shape = s
	player.add_child(c)
	ents_root.add_child(player)
	hero = Node2D.new()
	hero.draw.connect(_draw_hero)
	player.add_child(hero)
	cam = Camera2D.new()
	_fit_zoom()
	add_child(cam)

## Small rooms come closer, so they fill the width of the phone.
func _fit_zoom() -> void:
	zoom = ALLEY_ZOOM if in_alley() else .9
	if id != "city":
		var v := G.main.get_viewport().get_visible_rect().size as Vector2
		var sz := Vector2(Maps.size(m)) * Maps.CELL
		zoom = clampf(minf(v.x / (sz.x + 24), (v.y - 300) / sz.y), .9, 1.3)
	cam.zoom = Vector2(zoom, zoom)

func place(p: Vector2) -> void:
	_fit_zoom()
	player.position = p
	trail.clear()
	for i in 60:
		trail.append(p)
	cam.position = cam_clamp(p) if is_inside_tree() else p
	cam.reset_smoothing()
	safe_t = 1.6
	near = null

## The opening: nothing but the hero on black, until street() brings the city up around them.
func alone() -> void:
	veil = ColorRect.new()
	veil.color = Color(.004, .006, .012)
	veil.size = Vector2(4000, 4000)
	veil.position = player.position - veil.size / 2
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	veil.z_index = 3000
	player.z_index = 3001
	add_child(veil)
	G.main.weather.modulate.a = 0
	G.main.hud.modulate.a = 0

func street(s: float) -> void:
	if veil == null:
		return
	var tw := create_tween().set_parallel()
	tw.tween_property(veil, "color:a", 0.0, s).set_trans(Tween.TRANS_SINE)
	tw.tween_property(G.main.weather, "modulate:a", 1.0, s)
	tw.tween_property(G.main.hud, "modulate:a", 1.0, s * .5).set_delay(s * .6)
	await tw.finished
	veil.queue_free()
	veil = null
	player.z_index = 0

func default_spawn() -> Vector2:
	return Maps.marker(id, "@") + Vector2(0, -8)

## Re-evaluates which people and things should be here right now.
func refresh() -> void:
	for e in ents:
		var on: bool = G.cond(e.d.c) and not e.has_meta("gone")
		if e.has_meta("force"):
			on = true
		e.visible = on
		e.process_mode = Node.PROCESS_MODE_INHERIT if on else Node.PROCESS_MODE_DISABLED
		if e.body:
			e.body.collision_layer = 1 if on else 0
	if bad:
		bad.queue_redraw()
	if gate:
		var shut: bool = G.stage == 0 and not G.flags.has("alley_clear")
		gate.visible = shut
		gate.collision_layer = 1 if shut else 0
	if id == "city":
		bmat.set_shader_parameter("power", .55 if G.stage >= 9 and G.stage < 13 else 1.0)

func find(eid: String) -> Ent:
	for e in ents:
		if e.d.id == eid:
			return e
	return null

func door_color(e: Ent) -> Color:
	var best := accent
	var bd := 1e9
	if id == "city":
		for r in roofs:
			var dd: float = r.base.distance_to(e.position)
			if dd < bd:
				bd = dd
				best = r.col
	return best

# ------------------------------------------------------------------ queries

func walkable(p: Vector2, r := 17.0) -> bool:
	var ks = grid.get(Vector2i(int(floor(p.x / 200)), int(floor(p.y / 200))), [])
	for k in ks:
		var poly: PackedVector2Array = solids[k]
		if Geometry2D.is_point_in_polygon(p, poly):
			return false
		for i in poly.size():
			if Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()]).distance_squared_to(p) < r * r:
				return false
	return true

## How much of the world fits on the screen.
func view_size() -> Vector2:
	return get_viewport_rect().size / zoom

func on_screen(p: Vector2, margin := 0.0) -> bool:
	var half := view_size() / 2 + Vector2(margin, margin)
	return absf(p.x - cam.position.x) < half.x and absf(p.y - cam.position.y) < half.y

func to_screen(p: Vector2) -> Vector2:
	return get_viewport_rect().size / 2 + (p - cam.position - cam.offset) * zoom

func goal_pos(all := false) -> Vector2:
	## Nearest objective on this map, or the way out towards it.
	var g := Data.goal_points(true) if all else Cases.points()
	var best := Vector2.INF
	for x in g:
		if x[0] != id:
			continue
		if x[1] is String and x[1] == "":
			return Vector2.INF   # here, but the player has to look for it
		var p: Vector2 = Maps.marker(id, x[1]) if x[1] is String else x[1]
		if p.distance_to(player.position) < best.distance_to(player.position):
			best = p
	if best == Vector2.INF and id != "city" and not g.is_empty():
		best = Maps.marker(id, "Y" if id == "gc" and G.flags.has("gc_done") else "X")
	if id == "city" and best != Vector2.INF:
		# lost+found sits behind a fence: point at the gate in it first
		var yard := Rect2(200, 3890, 380, 430)
		if yard.has_point(player.position) != yard.has_point(best) and player.position.distance_to(Vector2(581, 4040)) > 70:
			best = Vector2(545, 4040) if yard.has_point(player.position) else Vector2(617, 4040)
	return best

func cam_clamp(p: Vector2) -> Vector2:
	## Rooms smaller than the screen sit still in the middle of it.
	if in_alley():
		return Vector2(clampf(p.x, 435, 465), clampf(p.y, 1740, 1960))
	if id == "city":
		return p
	var sz := Vector2(Maps.size(m)) * Maps.CELL
	var full := view_size()
	# taller margins, so the top of a big room clears the objective and the notch
	var half := full / 2 - Vector2(44, 180)
	for i in 2:
		if sz[i] <= full[i] - (0 if i == 0 else 200):
			p[i] = sz[i] / 2
		else:
			p[i] = clampf(p[i], half[i], sz[i] - half[i])
	return p

# ------------------------------------------------------------------ running

func _process(dt: float) -> void:
	t += dt
	safe_t = maxf(0, safe_t - dt)
	ping_cd = maxf(0, ping_cd - dt)
	if not frozen():
		_walk(dt)
	else:
		player.velocity = Vector2.ZERO
	var want := player.position + facing * 26 * minf(1, move.length()) if cam_to == Vector2.INF else cam_to
	cam.position = cam.position.lerp(cam_clamp(want), 1 - exp(-dt * 6))
	if id == "city":
		# the city opens up as you step out of the alley
		var z := ALLEY_ZOOM if in_alley() else .9
		if absf(z - zoom) > .001:
			zoom = lerpf(zoom, z, 1 - exp(-dt * 1.6)) if z < zoom else z
			cam.zoom = Vector2(zoom, zoom)
	gate_t += dt
	if in_alley():
		gate.queue_redraw()
		if not busy and move.x > .3 and gate_t > 4 and GATE.grow(24).has_point(player.position):
			gate_t = 0
			Snd.play("block", -10)
			G.main.toast("Not yet. The scene isn't done.")
	shake = maxf(0, shake - dt * 14)
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake if G.settings.shake else Vector2.ZERO
	bmat.set_shader_parameter("cam", cam.position)
	for r in roofs:
		r.follow(cam.position)
	_sort_buildings()
	for p in pings:
		p.r += dt * 520
		_ping_hits(p)
	pings = pings.filter(func(p): return p.r < G.PING_RANGE)
	if m.get("sweep", false) and not frozen():
		_sweep(dt)
	hero.queue_redraw()
	fx.queue_redraw()

## Buildings lean away from the camera, so whichever of two stands nearer to it has to be drawn later.
## Any two that don't overlap have a straight line between them, and the camera's side of that line says which
## is nearer. When the camera crosses the line neither of them covers the other, so the swap can't be seen.
func _find_rows() -> void:
	for i in shapes.size():
		for j in range(i + 1, shapes.size()):
			var best := -INF
			var row := []
			for side in 2:
				var p: PackedVector2Array = shapes[i if side == 0 else j][0]
				var o: PackedVector2Array = shapes[j if side == 0 else i][0]
				var mid := Vector2.ZERO
				for q in p:
					mid += q / p.size()
				for k in p.size():
					var a := p[k]
					var b := p[(k + 1) % p.size()]
					if a.distance_squared_to(b) < 1:
						continue
					var n := (b - a).orthogonal().normalized()
					if n.dot(mid - a) > 0:
						n = -n
					var gap := INF
					for q in o:
						gap = minf(gap, n.dot(q - a))
					if gap > best:
						best = gap
						row = [i, j, n, n.dot(a) + maxf(0, gap) / 2] if side == 0 else [j, i, n, n.dot(a) + maxf(0, gap) / 2]
			# further apart than the taller one can lean on any screen
			if best < 1.1 * maxf(shapes[i][1], shapes[j][1]):
				rows.append(row)
	rows_was.resize(rows.size())
	rows_was.fill(2)

func _sort_buildings() -> void:
	if rows.is_empty():
		if shapes.size() < 2:
			return
		_find_rows()
	var c := cam.position
	var same := true
	for i in rows.size():
		var r: Array = rows[i]
		var s := 1 if r[2].dot(c) > r[3] else 0
		if s != rows_was[i]:
			rows_was[i] = s
			same = false
	if same:
		return
	# layers, from the far ones up
	var n := shapes.size()
	var over := []
	var waits := PackedInt32Array()
	var layer := PackedInt32Array()
	waits.resize(n)
	layer.resize(n)
	for i in n:
		over.append([])
	for i in rows.size():
		var r: Array = rows[i]
		var far: int = r[0] if rows_was[i] == 1 else r[1]
		var by: int = r[1] if rows_was[i] == 1 else r[0]
		over[far].append(by)
		waits[by] += 1
	var todo := []
	for i in n:
		if waits[i] == 0:
			todo.append(i)
	var left := n
	var k := 0
	while left > 0:
		if k == todo.size():
			# a ring of buildings, each in front of the next: start with the farthest one
			var pick := -1
			var bd := -1.0
			for i in n:
				if waits[i] > 0 and bnodes[i].position.distance_squared_to(c) > bd:
					bd = bnodes[i].position.distance_squared_to(c)
					pick = i
			waits[pick] = 0
			todo.append(pick)
		var a: int = todo[k]
		k += 1
		left -= 1
		waits[a] = -1
		for b in over[a]:
			if waits[b] < 0:
				continue
			layer[b] = maxi(layer[b], layer[a] + 1)
			waits[b] -= 1
			if waits[b] == 0:
				todo.append(b)
	for i in n:
		bnodes[i].z_index = 10 + mini(layer[i], 188) * 2
		if shapes[i][2]:
			shapes[i][2].z_index = bnodes[i].z_index + 1

func _walk(dt: float) -> void:
	player.velocity = move * SPEED
	player.move_and_slide()
	for i in player.get_slide_collision_count():
		var hit = player.get_slide_collision(i).get_collider()
		var e = hit.get_parent() if hit is StaticBody2D else null
		if e is Ent and e.d.t == "npc" and e.hidden_now() and e.bark_t <= 0:
			e.bark = "Ow. Somebody's standing here."
			e.bark_t = 2.0
	if move.length() > .1:
		facing = facing.lerp(move.normalized(), 1 - exp(-dt * 14))
		steps += dt * move.length()
		if steps > .30:
			steps = 0
			Snd.play("step", -22, randf_range(.9, 1.15))
	if trail.is_empty() or trail[0].distance_to(player.position) > 3:
		trail.push_front(player.position)
		if trail.size() > 60:
			trail.resize(60)
	G.pos = player.position
	# nearest thing worth a bubble
	near = null
	var bd := 112.0
	for e in ents:
		if e.can_use():
			var dd := e.position.distance_to(player.position) - (e.r - 21)
			if dd < bd:
				bd = dd
				near = e
			if dd < 230 and e.d.has("auto") and not e.used_auto and G.cond(e.d.auto):
				e.used_auto = true
				interact(e)
				return
		elif e.d.t == "bit" and e.visible and e.revealed > 0 and e.position.distance_to(player.position) < 34:
			_take_bit(e)
	if id == "city":
		var d := City.district(player.position)
		if d[0] != district_name:
			district_name = d[0]
			G.main.enter_district(d)

func _take_bit(e: Ent) -> void:
	G.flags[e.d.id] = true
	G.bits += 1
	G.tokens += 3
	Snd.play("coin")
	G.main.toast("Parity bit %d of %d   +3 tokens" % [G.bits, G.BITS])
	refresh()

func ping() -> void:
	if ping_cd > 0 or frozen():
		return
	ping_cd = .7
	G.flags["pinged"] = true
	pings.append({"p": player.position, "r": 14.0, "hit": {}})
	Snd.play("ping", -4)

func _ping_hits(p: Dictionary) -> void:
	for e in ents:
		if not e.visible or p.hit.has(e):
			continue
		if e.position.distance_to(p.p) < p.r + 12 and p.r < G.PING_RANGE:
			p.hit[e] = true
			if e.d.get("hidden", false):
				if e.revealed <= 0:
					Snd.play("reveal", -4)
				e.revealed = 9.0
			elif e.d.t == "enemy":
				e.stun = 2.2
				Snd.play("stun", -6)

func touch_enemy(e: Ent) -> void:
	if frozen() or safe_t > 0:
		return
	var to := (e.position - player.position).normalized()
	var how := ""
	if e.stun > 0:
		how = "first"
	elif move.length() > .3 and facing.dot(to) < -.35:
		how = "ambush"
	_fight(e, how)

func _fight(e: Ent, how: String) -> void:
	busy = true
	G.main.field_fight(e, how)

func bump_check() -> void:
	for e in ents:
		if e.visible and e.d.t == "enemy" and e.stun > 0 and e.position.distance_to(player.position) < 42:
			touch_enemy(e)

func _physics_process(_dt: float) -> void:
	if not frozen():
		bump_check()

func interact(e: Ent) -> void:
	if frozen() or e == null:
		return
	busy = true
	move = Vector2.ZERO
	facing = (e.position - player.position).normalized()
	Snd.play("open", -8)
	match e.d.t:
		"door":
			busy = false
			if e.d.to == id:
				G.main.go(id, e.d.at)
			elif e.d.to == "city":
				G.main.leave_room(true)
			else:
				G.main.go(e.d.to, e.d.at)
			return
	G.main.use(e)

## Stepping onto an exit cell leaves the room: "X" by the front, "Y" by the back once it is open.
func exit_check() -> String:
	if id == "city" or busy:
		return ""
	var c := Maps.at(m, Vector2i((player.position / Maps.CELL).floor()))
	return c if c == "X" or (c == "Y" and G.flags.has("gc_done")) else ""

## The closest place to stand: doors are set into walls, and old saves can sit where a wall is now.
func free_spot(p: Vector2, r := 24.0) -> Vector2:
	if walkable(p, minf(r, 17.0)):
		return p
	for ring in range(1, 40):
		for i in 24:
			var q := p + Vector2.from_angle(PI / 2 + i * TAU / 24) * ring * 8
			if walkable(q, r) and (id == "city" or not Maps.at(m, Vector2i((q / Maps.CELL).floor())) in [" ", "X", "Y"]):
				return q
	return p

func _sweep(dt: float) -> void:
	var len_ := Maps.size(m).y * Maps.CELL
	var cell := Maps.at(m, Vector2i((player.position / Maps.CELL).floor()))
	if sweep_wait > 0:
		sweep_wait -= dt
		if sweep_wait <= 0:
			sweep_y = maxf(-100, cam.position.y - 1100)
			Snd.play("sweep", -8)
		return
	var was := sweep_y
	sweep_y += dt * 420
	if was < player.position.y and sweep_y >= player.position.y and cell != "*" and safe_t <= 0:
		Snd.play("hurt")
		shake = 8
		for p in G.who():
			G.party[p].hp = maxi(1, G.party[p].hp - 5)
		G.main.toast("Marked and swept: -5 HP. Wait on the lit pads.")
	if sweep_y > minf(len_ + 100, cam.position.y + 1100):
		sweep_wait = 4.2

# ------------------------------------------------------------------ drawing

func _draw_hero() -> void:
	var mv := minf(1.0, player.velocity.length() / SPEED)
	var bob := sin(t * 13) * 2.0 * mv
	# followers are drawn relative to the hero
	if G.flags.has("orphan_with") and trail.size() > 34:
		Art.actor(hero, trail[34] - player.position + Vector2(0, sin(t * 15) * 2 * mv), Data.LOOK["CHILD"], 12, t)
	if G.has_temp and trail.size() > 17:
		var lk: Dictionary = Data.LOOK["TEMP"].duplicate()
		lk.ctx = .99 if G.stage >= 13 and not G.flags.has("compacted") else (.08 if G.flags.has("compacted") else clampf(.3 + (G.stage - 4) * .07, .3, .95))
		Art.actor(hero, trail[17] - player.position + Vector2(0, -bob * 1.4), lk, 19, t)
	Art.halo(hero, Vector2.ZERO, 150, Color(Art.BLUE, .10))
	var tilt := facing.x * .10 * mv
	Art.actor(hero, Vector2(0, bob), Data.LOOK["TRACE"], 22, t, {"rot": tilt, "scale": Vector2(1 + .04 * mv, 1 - .04 * mv)})

func _draw_fx() -> void:
	for p in pings:
		var a: float = 1.0 - p.r / G.PING_RANGE
		fx.draw_arc(p.p, p.r, 0, TAU, 64, Color(Art.BLUE, a * .8), 2.5, true)
		fx.draw_arc(p.p, p.r * .93, 0, TAU, 64, Color(Art.BLUE, a * .25), 7, true)
	if m.get("sweep", false):
		if sweep_wait <= 0:
			var w := Maps.size(m).x * Maps.CELL
			var c := Color("b9e04f")
			for i in 6:
				fx.draw_rect(Rect2(0, sweep_y - 20 - i * 22, w, 22), Color(c, .16 - i * .025))
			Art.line(fx, Vector2(0, sweep_y), Vector2(w, sweep_y), c, 3)

func _draw_bad() -> void:
	var rng := RandomNumberGenerator.new()
	const C := 14.0
	for b in City.BAD:
		if not City.is_bad(b):
			continue
		rng.seed = int(b[0].x)
		var gone := {}
		for i in int(b[1] / 2.2):
			var o: Vector2 = (Vector2.from_angle(rng.randf() * TAU) * (b[1] - 12) * rng.randf() / C).round()
			var s := rng.randi_range(1, 4)
			for x in s:
				for y in s:
					gone[Vector2i(o) + Vector2i(x - s / 2, y - s / 2)] = true
		var red := Color("ff3b52")
		for c in gone:
			var p: Vector2 = b[0] + Vector2(c) * C - Vector2(C, C) / 2
			bad.draw_rect(Rect2(p, Vector2(C, C)), Color(0, 0, .008))
		for c in gone:
			var p: Vector2 = b[0] + Vector2(c) * C - Vector2(C, C) / 2
			# the cut edge of the paving: you look down on the far side of it
			if not gone.has(c + Vector2i.UP):
				bad.draw_rect(Rect2(p, Vector2(C, 7)), Color(.13, .16, .25))
				bad.draw_line(p, p + Vector2(C, 0), Color(red, .55), 1.5)
			if not gone.has(c + Vector2i.DOWN):
				bad.draw_line(p + Vector2(0, C), p + Vector2(C, C), Color(red, .28), 1)
			for e in [[Vector2i.LEFT, 0.0], [Vector2i.RIGHT, C]]:
				if not gone.has(c + e[0]):
					bad.draw_line(p + Vector2(e[1], 0), p + Vector2(e[1], C), Color(red, .28), 1)
		# tiles that are about to go
		for i in 10:
			var o2: Vector2 = (Vector2.from_angle(rng.randf() * TAU) * b[1] * rng.randf_range(1, 1.35) / C).round()
			if not gone.has(Vector2i(o2)):
				bad.draw_rect(Rect2(b[0] + o2 * C - Vector2(5, 5), Vector2(10, 10)), Color(red, .3), false, 1)
