class_name World
extends Node2D
## One map: the city, or an interior. Builds itself from City / Content, runs movement, pings and meetings.

const SPEED := 250.0
const WALL_H := 74.0
const ALLEY := Rect2(1250, 5064, 176, 345)         # where the game starts
const GATE := Rect2(1250, 5402, 176, 12)           # its one way out, shut until the scene is done
const ALLEY_ZOOM := 1.75
## All that can be seen from the alley on any phone or tablet. Nothing in it has a name, a door or somebody in it, so
## that there is nothing but the scene to look at. tools/bake.gd and tools/street.gd keep it so, tests/alley.gd looks.
const QUIET := Rect2(1000, 4690, 680, 1140)
const SHADE_Z := 4000            # over everything there is in the city: names, door signs, trains
var shade: ColorRect             # the black of the opening, only there while it is needed

var id := "city"
var m := {}
var player: Node2D
var speed := Vector2.ZERO        # how the hero is actually moving
var hero: Node2D
var cam: Camera2D
var zoom := .9                   # a tall screen is narrow, so pull back a little
var ents: Array[Ent] = []
var solids: Array = []           # polygons, for cheap point tests
var grid := {}                   # coarse buckets into solids
var bmat: ShaderMaterial
var stack := Stack.new()          # what hides what
var view: CityView               # the part of the city that is loaded
var traffic: Traffic
var clock := 0.0                 # what the traffic goes by
var awake_t := 0.0
var timers := {}                 # flags that run out
var riding := false
var ents_root: Node2D
var fx: Node2D
var crowd: Node2D
var boats: Boats
var labels: Labels
var ache := Ache.new()
var t := 0.0
var move := Vector2.ZERO         # wanted direction, 0..1, from the joystick
var facing := Vector2(0, 1)
var trail: Array[Vector2] = []
var pings: Array = []
var ping_cd := 0.0
var safe_t := 0.0                # no encounters just after a fight or a door
var shake := 0.0
var near: Ent = null
var sector := ""
var busy := false                # a script, menu or battle is running
var bad: Node2D
var accent := Color.WHITE
var sweep_y := -400.0
var sweep_wait := 3.0
var steps := 0.0
var cam_to := Vector2.INF
var gate: Node2D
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
			var p := spot(d)
			e.setup(d, self, p)
			ents.append(e)
			ents_root.add_child(e)
	ache.world = self
	labels = Labels.new()
	labels.world = self
	labels.z_index = Labels.Z
	add_child(labels)
	refresh()

# ------------------------------------------------------------------ building the place

## Where something stands on this map, in pixels.
func spot(d: Dictionary) -> Vector2:
	if id == "city":
		return d.p if d.p is Vector2 else Maps.marker(id, d.p)
	var p: Vector2 = Maps.marker(id, d.p) if d.p is String else d.p * Maps.CELL
	return p if d.t in ["door", "gate"] else _clear_of_walls(p)

## Walls lean away from the middle of the room, over whoever stands right behind them. Those take a small step back.
func _clear_of_walls(p: Vector2) -> Vector2:
	var c := Vector2i((p / Maps.CELL).floor())
	var out := (p - Vector2(Maps.size(m)) * Maps.CELL / 2).sign()
	var tall := func(o: Vector2) -> bool: return Maps.at(m, c + Vector2i(o)) in ["#", "O", "h", "w"]
	var open_ := func(o: Vector2) -> bool: return not Maps.solid(Maps.at(m, c + Vector2i(o))) and Maps.at(m, c + Vector2i(o)) != "X"
	for o in [Vector2(out.x, 0), Vector2(0, out.y)]:
		if o != Vector2.ZERO and tall.call(-o) and open_.call(o):
			p += o * 15
	return p

func _build_city() -> void:
	accent = City.CYAN
	City.read()
	solids = City.d.solids
	grid = City.d.grid
	var wat := ShaderMaterial.new()
	wat.shader = load("res://shaders/water.gdshader")
	var water := Node2D.new()
	water.material = wat
	water.z_index = -222
	water.draw.connect(func():
		water.draw_rect(Rect2(5000, 4000, 6500, 4600), Color.WHITE)
		water.draw_rect(Rect2(11500, 4000, 9000, 4600), Color.WHITE)
		water.draw_rect(Rect2(15000, -2400, 5500, 6400), Color.WHITE)
		water.draw_rect(Rect2(15000, 8600, 5500, 7000), Color.WHITE))
	add_child(water)
	view = CityView.new()
	view.world = self
	add_child(view)
	bad = Node2D.new()
	bad.z_index = -4
	bad.draw.connect(_draw_bad)
	add_child(bad)
	traffic = Traffic.new()
	traffic.world = self
	add_child(traffic)
	var port := Port.new()
	port.world = self
	add_child(port)
	boats = Boats.new()
	boats.world = self
	add_child(boats)
	for lake in [false, true]:
		var life := SeaLife.new()
		life.world = self
		life.lake = lake
		add_child(life)
	var cars := DeckCars.new()
	cars.world = self
	cars.z_index = -205
	add_child(cars)
	var bars := Barriers.new()
	bars.world = self
	add_child(bars)
	_add_gate()
	crowd = Crowd.new()
	crowd.world = self
	crowd.z_index = -1
	add_child(crowd)

func _add_gate() -> void:
	gate = Node2D.new()
	gate.position = GATE.get_center()
	gate.z_index = 7
	gate.draw.connect(_draw_gate)
	add_child(gate)

func in_alley() -> bool:
	return id == "city" and G.step == 0

func _draw_gate() -> void:
	# a cordon of light, brighter when you lean on it
	var c := Art.AMBER
	var h := GATE.size.x / 2
	for i in 4:
		var x := (i - 1.5) * 4.0
		gate.draw_line(Vector2(-h, x), Vector2(h, x), Color(c, .25 + .2 * sin(t * 3 + i) + .4 * maxf(0, 1 - gate_t)), 1.5)
	for y in [-h, h]:
		gate.draw_circle(Vector2(y, 0), 7, Color(.06, .07, .1))
		gate.draw_arc(Vector2(y, 0), 7, 0, TAU, 20, c, 2, true)
	Art.halo(gate, Vector2.ZERO, 90, Color(c, .22))

func _index_solids() -> void:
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

func _build_room() -> void:
	m = Content.rooms[id]
	accent = Color(m.col)
	var sz := Maps.size(m)
	var room := Room.new()
	room.m = m
	room.z_index = -20
	add_child(room)
	# walls: merge runs of cells into low extruded blocks
	var i := 0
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
			solids.append(Build.rect(rect.position.x, rect.position.y, rect.size.x, rect.size.y))
			i += 1
			_room_block(ch, rect, i)
			x = x1 + 1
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
	if id == "office":
		var home := Home.new()
		home.world = self
		add_child(home)
		for r in Home.SOLID:
			solids.append(Build.rect(r.position.x, r.position.y, r.size.x, r.size.y))
	_index_solids()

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
	stack.add(n, Build.rect(r.position.x, r.position.y, r.size.x, r.size.y), 100.0)

func _build_player() -> void:
	player = Node2D.new()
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
	speed = Vector2.ZERO
	if view and is_inside_tree():
		view.update(0, true)
		view.follow(cam.position)
		crowd.reset()
		_wake()

## The opening: nothing but the hero on black, until street() brings the city up around them.
func alone() -> void:
	if shade == null:
		shade = ColorRect.new()
		shade.size = Vector2(5000, 5000)
		shade.position = player.position - shade.size / 2
		shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shade.z_index = SHADE_Z
		add_child(shade)
	shade.color = Color(.004, .006, .012)
	player.z_index = SHADE_Z + 1
	G.main.weather.modulate.a = 0
	G.main.hud.modulate.a = 0

func street(s: float) -> void:
	if shade == null:
		return
	var tw := create_tween().set_parallel()
	tw.tween_property(shade, "color:a", 0.0, s).set_trans(Tween.TRANS_SINE)
	tw.tween_property(G.main.weather, "modulate:a", 1.0, s)
	tw.tween_property(G.main.hud, "modulate:a", 1.0, s * .5).set_delay(s * .6)
	await tw.finished
	shade.queue_free()
	shade = null
	player.z_index = 0

func default_spawn() -> Vector2:
	return Maps.marker(id, "@") + Vector2(0, -8)

## Re-evaluates which people and things should be here right now.
func refresh() -> void:
	for e in ents:
		var on: bool = G.cond(e.d.c) and not e.has_meta("gone")
		if e.has_meta("force"):
			on = true
		e.on = on
	if id == "city":
		_wake()
	else:
		for e in ents:
			e.wake(e.on)
	if bad:
		bad.queue_redraw()
	if gate:
		gate.visible = gate_shut()

func gate_shut() -> bool:
	return G.step == 0 and not G.flags.has("alley_clear")

## In the city only what is close by is awake.
func _wake() -> void:
	var c := cam.position
	for e in ents:
		var p := e.position
		var here := absf(p.x - c.x) < 900 and absf(p.y - c.y) < 1350
		if e.gone_t > 0 and not here and t > e.gone_t:
			# trouble comes back to a street, but never while you are looking
			e.gone_t = 0
			e.remove_meta("gone")
			e.position = e.home
			e.on = G.cond(e.d.c)
		e.wake(e.on and here)

func find(eid: String) -> Ent:
	for e in ents:
		if e.d.id == eid:
			return e
	return null

func door_color(e: Ent) -> Color:
	if e.d.t == "door" and Content.rooms.has(e.d.to):
		return Color(Content.rooms[e.d.to].col)
	return City.tint(e.position) if id == "city" else accent

# ------------------------------------------------------------------ queries

## The hole in the paving that somebody this wide would step into, or an empty array.
func hole(p: Vector2, r: float) -> Array:
	if id == "city":
		for b in City.d.bad:
			if absf(b[0].x - p.x) < 100 and b[0].distance_to(p) < b[1] - 8 + r and City.is_bad(b):
				return b
	return []

## Geometry2D says "inside" for a few exact spots that lie far outside (a ray through a corner). Asked again a hair further on, it knows better.
static func inside(p: Vector2, poly: PackedVector2Array) -> bool:
	return Geometry2D.is_point_in_polygon(p, poly) and Geometry2D.is_point_in_polygon(p + Vector2(.013, .017), poly)

func walkable(p: Vector2, r := 17.0) -> bool:
	if not hole(p, r - 1).is_empty():
		return false
	var ks = grid.get(Vector2i(int(floor(p.x / 200)), int(floor(p.y / 200))), [])
	for k in ks:
		var poly: PackedVector2Array = solids[k]
		if inside(p, poly):
			return false
		for i in poly.size():
			if Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()]).distance_squared_to(p) < r * r:
				return false
	return true

const THIN := 24.0               # so much of a wall may be in the way: the corner of one, or the frame a door sits in

## Is there no wall between p and somebody or something? Tables, counters and shelves are no walls.
func reaches(p: Vector2, e: Ent) -> bool:
	var q := e.position
	var far := p.distance_to(q)
	if far <= THIN:
		return true
	var walls := 0.0
	if id != "city":
		# somebody by a wall, or something in it: their own square doesn't count
		var own := Vector2i((q / Maps.CELL).floor())
		var n := int(ceil(far / 4))
		for i in n:
			var c := Vector2i((p.lerp(q, (i + .5) / n) / Maps.CELL).floor())
			if c != own and Maps.at(m, c) in ["#", "w", " "]:
				walls += far / n
		return walls <= THIN
	var line := PackedVector2Array([p, q])
	var done := {}
	for c in [p, (p + q) / 2, q]:
		for k in grid.get(Vector2i((c / 200).floor()), []):
			if done.has(k): continue
			done[k] = true
			for s in Geometry2D.intersect_polyline_with_polygon(line, solids[k]):
				walls += s[0].distance_to(s[-1])
	return walls <= THIN

## How much of the world fits on the screen.
func view_size() -> Vector2:
	return (get_viewport_rect().size if is_inside_tree() else Vector2(720, 1280)) / zoom

func on_screen(p: Vector2, margin := 0.0) -> bool:
	var half := view_size() / 2 + Vector2(margin, margin)
	return absf(p.x - cam.position.x) < half.x and absf(p.y - cam.position.y) < half.y

## The same place, or as far to the side as it takes for something this wide to be on the screen.
func fit(p: Vector2, half: float) -> Vector2:
	var room := maxf(0, view_size().x / 2 - half)
	return Vector2(clampf(p.x, cam.position.x - room, cam.position.x + room), p.y)

func to_screen(p: Vector2) -> Vector2:
	return get_viewport_rect().size / 2 + (p - cam.position - cam.offset) * zoom

## Where an arrow for this case points on this map, and what to call it if it is only a stop on the way.
## [place, note], or an empty array when there is nothing to point to.
func goal(id_: String) -> Array:
	var best := []
	var bd := INF
	for d in Cases.points(id_):
		if d.get("hidden", false) and d.m == id:
			var h := find(d.id)
			if h == null or h.revealed <= 0:
				continue
		var to = Content.towards(id, d)
		var p: Vector2 = Maps.marker(id, "X") if to is String else spot(to)
		var e := find(to.id) if to is Dictionary else null
		if e:
			p = e.position
		var dd := p.distance_to(player.position)
		if dd < bd:
			bd = dd
			best = [p, ""]
	if id == "city" and not best.is_empty():
		# to the Kernel and back there is only the boat
		var here := City.sector(player.position) == "5"
		if here != (City.sector(best[0]) == "5"):
			var over := G.flags.has("crossed")
			var boat := find(("islequay" if over else "isleboat") if here else ("quay2" if over else "cityboat"))
			if boat and boat.position.distance_to(best[0]) > 1:
				best = [boat.position, "boat to %s" % City.info("8" if here else "5")[0]]
		var there := by_train(best[0])
		if there != "":
			return [City.stop(_nearest_stop(player.position)), "train to %s" % City.info(there)[0]]
	return best

## The station to get off at, if the train is the quicker way to p. Walking towards the station never changes the answer.
func by_train(p: Vector2) -> String:
	var here := _nearest_stop(player.position)
	var there := _nearest_stop(p)
	var feet := City.stop(here).distance_to(player.position) + City.stop(there).distance_to(p)
	return there if here != there and feet + 900 < p.distance_to(player.position) * .75 else ""

func _nearest_stop(p: Vector2) -> String:
	var b := "4"
	for s in City.stops():
		if City.stop(s).distance_to(p) < City.stop(b).distance_to(p):
			b = s
	return b

func cam_clamp(p: Vector2) -> Vector2:
	## Rooms smaller than the screen sit still in the middle of it.
	if in_alley():
		return Vector2(clampf(p.x, 1320, 1356), clampf(p.y, 5190, 5300))
	if id == "city":
		# close to the east or west edge the view leans out, because a phone is narrow and there is a lot to see
		return p + Vector2(-80 * smoothstep(620, 130, p.x - City.BOUNDS.position.x), 0)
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
	clock = Time.get_ticks_msec() / 1000.0 if not G.testing else clock + dt
	safe_t = maxf(0, safe_t - dt)
	ping_cd = maxf(0, ping_cd - dt)
	speed = Vector2.ZERO
	# in short steps, so that a slow phone, or one that has just woken up, never carries the hero through a wall
	var left := minf(dt, .25)
	while left > .0001 and not frozen():
		_walk(minf(left, .034))
		left -= .034
	if riding:
		_ride(dt)
	else:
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
		if not busy and move.y > .3 and gate_t > 4 and GATE.grow(24).has_point(player.position):
			gate_t = 0
			Snd.play("block", -10)
			G.main.toast("Not yet. The scene isn't done.")
	shake = maxf(0, shake - dt * 14)
	cam.offset = Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake if G.settings.shake else Vector2.ZERO
	bmat.set_shader_parameter("cam", cam.position)
	if view:
		bmat.set_shader_parameter("hero", player.position if not riding else Vector2(-99999, 0))
		view.follow(cam.position)
		awake_t -= dt
		if awake_t <= 0:
			awake_t = .25
			_wake()
	else:
		stack.sort(cam.position)
	for f in timers.keys():
		timers[f] -= dt
		if timers[f] <= 0:
			timers.erase(f)
			G.flags.erase(f)
			Snd.play("block", -10)
			refresh()
	for p in pings:
		p.r += dt * 520
		_ping_hits(p)
	pings = pings.filter(func(p): return p.r < G.PING_RANGE)
	ache.step(dt)
	if m.get("sweep", "") != "" and not frozen():
		_sweep(dt)
	hero.queue_redraw()
	fx.queue_redraw()

func _exit_tree() -> void:
	for f in timers:
		G.flags.erase(f)
	timers.clear()

## A flag that only holds for a while, such as a door on a relay.
func timer(f: String, s: float) -> void:
	G.flags[f] = true
	timers[f] = s
	refresh()

## Moves a circle out of everything it touches.
func push_out(p: Vector2, r := 17.0) -> Vector2:
	for pass_ in 3:
		var hit := false
		for k in grid.get(Vector2i(int(floor(p.x / 200)), int(floor(p.y / 200))), []):
			var poly: PackedVector2Array = solids[k]
			var best := Vector2.ZERO
			var bd := INF
			for i in poly.size():
				var q := Geometry2D.get_closest_point_to_segment(p, poly[i], poly[(i + 1) % poly.size()])
				var dd := q.distance_squared_to(p)
				if dd < bd:
					bd = dd
					best = q
			var inside := bd < 90000 and inside(p, poly)
			if inside or bd < r * r - .01:
				var d := sqrt(bd)
				var n := (p - best) / d if d > .01 else Vector2.UP
				p = best + (-n if inside else n) * r
				hit = true
		if not hit:
			break
	return p

func _walk(dt: float) -> void:
	var was := player.position
	var step := move * SPEED * dt
	if id != "city":
		step += Maps.belt(Maps.at(m, Vector2i((was / Maps.CELL).floor()))) * 130 * dt
	var p := push_out(was + step)
	if p.distance_to(was) > step.length() + 14:
		# nobody is ever pushed further than they went: not by one wall into the next, not by a wall that is wrong about where it is
		p = was + step if walkable(was + step, 12) else was
	var h := hole(p, 17)
	if not h.is_empty():
		p = push_out(h[0] + (p - h[0]).normalized() * (h[1] + 9))
	for e in ents:
		if e.visible and e.d.t == "npc":
			# nobody blocks the way: they step aside. Only somebody you can't see yet says so
			if e.hidden_now() and e.bark_t <= 0 and p.distance_squared_to(e.position) < 1500:
				e.bark = "Ow. Somebody's standing here."
				e.bark_t = 2.0
		elif e.visible and e.wide > 0:
			var far := e.wide + 17
			if e.d.t == "gate":
				# a square one, so nobody squeezes past
				var q := (p - e.position)
				if absf(q.x) < 41 and absf(q.y) < 41:
					if absf(q.x) > absf(q.y): p.x = e.position.x + 41 * signf(q.x)
					else: p.y = e.position.y + 41 * signf(q.y)
			elif p.distance_squared_to(e.position) < far * far:
				p = e.position + (p - e.position).normalized() * far
	if gate and gate_shut() and p.y > GATE.position.y - 17 and p.y < GATE.end.y + 40:
		p.y = GATE.position.y - 17
	if not walkable(p, 12):
		p = was            # squeezed between a person and a wall
		if not walkable(was, 12):
			p = free_spot(was, 17)     # a hole has opened between here and the wall: nobody is held there for good
	player.position = p
	speed = (p - was) / maxf(dt, .0001)
	if move.length() > .1:
		facing = facing.lerp(move.normalized(), 1 - exp(-dt * 14))
		steps += dt * move.length()
		if steps > .34:
			steps = 0
			Snd.play("step", randf_range(-29, -26), randf_range(.9, 1.15))
	if trail.is_empty() or trail[0].distance_to(player.position) > 3:
		trail.push_front(player.position)
		if trail.size() > 60:
			trail.resize(60)
	G.pos = player.position
	# nearest thing worth a bubble
	near = null
	var bd := 112.0
	for e in ents:
		if not e.visible:
			continue
		if e.can_use():
			var dd := e.position.distance_to(player.position) - (e.r - 21)
			if dd >= 230 or not reaches(player.position, e):
				continue
			if dd < bd:
				bd = dd
				near = e
			if dd < 230 and e.d.has("auto") and not e.used_auto and G.cond(e.d.auto):
				e.used_auto = true
				interact(e)
				return
		elif e.d.t == "bit" and (e.revealed > 0 or not e.d.get("hidden", false)) and e.position.distance_to(player.position) < 34:
			_take_bit(e)
			return
	if id == "city" and not in_alley():
		var s := City.sector(player.position)
		# the lines run down the middle of avenues, so it only counts once you are across
		if s != sector and [Vector2(100, 0), Vector2(-100, 0), Vector2(0, 100), Vector2(0, -100)].all(func(o): return City.sector(player.position + o) == s):
			sector = s
			G.main.enter_sector(s)

# ------------------------------------------------------------------ the train

var rides := {}                  # {from, to, s0, s1, v, t, stage}

## Up to the train, along the real line to the other station, and down again. A tap skips it.
func ride(from: String, to: String) -> void:
	var a: float = traffic.along[City.d.stops[from]]
	var b: float = traffic.along[City.d.stops[to]]
	var d := fposmod(b - a, traffic.L)
	if d > traffic.L / 2:
		d -= traffic.L
	rides = {"a": a, "d": d, "t": 0.0, "to": to, "skip": false, "said": ""}
	riding = true
	near = null
	crowd.visible = false
	for wait in 9:
		rides.wait = float(wait)
		if traffic.clear_way(func(k): return a + signf(d) * _along(k - 1.1 - wait, absf(d)), _go(absf(d)) + 1.5 + wait, wait):
			break
	while riding:
		await get_tree().process_frame
	crowd.visible = true
	crowd.reset()

const TOP := 1500.0
const RAMP := 1.6

func _go(way: float) -> float:
	return way / TOP + RAMP

## How far the train has come after k seconds; it eases in and out of the stations.
func _along(k: float, way: float) -> float:
	var go := _go(way)
	if k <= 0: return 0.0
	if k < RAMP: return TOP * k * k / (2 * RAMP)
	if k < go - RAMP: return TOP * (k - RAMP / 2)
	return way - TOP * pow(maxf(0, go - k), 2) / (2 * RAMP)

func _ride(dt: float) -> void:
	var r := rides
	r.t += dt * (12.0 if r.skip else 1.0)
	var way := absf(r.d)
	var UP: float = 1.1 + r.wait
	var go := _go(way)
	var k: float = r.t - UP
	var s := _along(k, way)
	var v := signf(r.d)
	# the train comes in once there is room for it
	traffic.ride = {} if r.t < r.wait else {"s": r.a + v * s, "v": v, "speed": 0.0 if k < 0 else TOP * minf(1, minf(k, maxf(0, go - k)) / RAMP)}
	var at: Array = traffic.at(r.a + v * (s - 104.0 * 1))
	var end: float = UP + go
	var wide := .58
	if r.t < UP:
		zoom = lerpf(zoom, wide, 1 - exp(-dt * 3))
	elif r.t > end:
		zoom = lerpf(zoom, .9, 1 - exp(-dt * 4))
	else:
		zoom = lerpf(zoom, wide, 1 - exp(-dt * 3))
	cam.zoom = Vector2(zoom, zoom)
	var target: Vector2 = at[0]
	cam.position = cam.position.lerp(target, 1 - exp(-dt * (4.0 if r.t < UP else 14.0)))
	player.visible = r.t < r.wait + .35
	if r.skip and not view.ready_here():
		view.update(20000)
	var sec := City.sector(at[0])
	if sec != r.said and k > .4:
		r.said = sec
		G.main.hud.show_place(City.info(sec)[0], City.info(sec)[1])
	if r.t > end + .7:
		traffic.ride = {}
		riding = false
		player.visible = true
		player.position = free_spot(City.stop(r.to) + Vector2(0, 74))
		trail.clear()
		for i in 60:
			trail.append(player.position)
		sector = r.to
		safe_t = 2.0
		G.pos = player.position
		if City.dangerous(r.to):
			G.main.enter_sector(r.to)     # the name went by on the way, but not the warning

func _take_bit(e: Ent) -> void:
	G.flags[e.d.id] = true
	var c: Dictionary = Content.cases[e.d.col]
	G.vars[e.d.col] = G.n(e.d.col) + 1
	G.tokens += 3
	Snd.play("coin")
	G.main.toast("%s: %d of %d   +3 tokens" % [c.one, G.n(e.d.col), Content.total(e.d.col)])
	refresh()
	Cases.check()
	if not Content.blocks.get(e.d.s, []).is_empty():
		busy = true
		move = Vector2.ZERO
		G.main.use(e)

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
			else:
				var b: String = e.d.get("b", e.d.to)
				if Content.locks.has(b) and G.cond(Content.locks[b][0]):
					busy = true
					G.main.locked(Content.locks[b][1])
				else:
					G.main.go(e.d.to, e.d.at)
			return
	G.main.use(e)

## Stepping onto an exit cell leaves the room: "X" by the front, "Y" by the back once it is open.
func exit_check() -> String:
	if id == "city" or busy:
		return ""
	var c := Maps.at(m, Vector2i((player.position / Maps.CELL).floor()))
	return c if c == "X" else ""

## The closest place to stand: doors are set into walls, and old saves can sit where a wall is now.
func free_spot(p: Vector2, r := 24.0) -> Vector2:
	if walkable(p, minf(r, 17.0)) and not (id == "city" and City.shut(p)):
		return p
	# nobody is washed up on the Kernel's island, or from there on the mainland
	var isle := id == "city" and City.on_isle(p)
	for ring in range(1, 130):
		for i in 24:
			var q := p + Vector2.from_angle(PI / 2 + i * TAU / 24) * ring * 8
			if id == "city" and (City.on_isle(q) != isle or not City.BOUNDS.has_point(q)):
				continue
			if walkable(q, r) and (not City.shut(q) if id == "city" else not Maps.at(m, Vector2i((q / Maps.CELL).floor())) in [" ", "X"]):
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
	var mv := minf(1.0, speed.length() / SPEED)
	var bob := sin(t * 13) * 2.0 * mv
	# followers are drawn relative to the hero
	if G.vars.has("follower") and trail.size() > 34:
		Art.actor(hero, trail[34] - player.position + Vector2(0, sin(t * 15) * 2 * mv), Data.LOOK[G.vars.follower], 14, t)
	if G.has_temp and trail.size() > 17:
		var lk: Dictionary = Data.LOOK["TEMP"].duplicate()
		lk.ctx = clampf(.12 + G.ch() * .07, .12, .95)
		Art.actor(hero, trail[17] - player.position + Vector2(0, -bob * 1.4), lk, 19, t, {"hurt": G.hurt("temp")})
	Art.halo(hero, Vector2.ZERO, 150, Color(Art.BLUE, .10))
	var tilt := facing.x * .10 * mv
	Art.actor(hero, Vector2(0, bob), Data.LOOK["TRACE"], 22, t, {"rot": tilt, "scale": Vector2(1 + .04 * mv, 1 - .04 * mv), "hurt": G.hurt("trace")})

func _draw_fx() -> void:
	for p in pings:
		var a: float = 1.0 - p.r / G.PING_RANGE
		fx.draw_arc(p.p, p.r, 0, TAU, 64, Color(Art.BLUE, a * .8), 2.5, true)
		fx.draw_arc(p.p, p.r * .93, 0, TAU, 64, Color(Art.BLUE, a * .25), 7, true)
	if m.get("sweep", "") != "":
		if sweep_wait <= 0:
			var w := Maps.size(m).x * Maps.CELL
			var c := Color("b9e04f")
			for i in 6:
				fx.draw_rect(Rect2(0, sweep_y - 20 - i * 22, w, 22), Color(c, .16 - i * .025))
			Art.line(fx, Vector2(0, sweep_y), Vector2(w, sweep_y), c, 3)

func _draw_bad() -> void:
	var rng := RandomNumberGenerator.new()
	const C := 14.0
	for b in City.d.bad:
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
