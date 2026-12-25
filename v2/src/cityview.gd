class_name CityView
extends Node2D
## Draws the city around the camera. Chunks are read and unpacked on worker threads, and turned into nodes a few
## at a time, well before they come into view.

const AHEAD := 620.0             # how far past the screen everything is ready
const KEEP := 1300.0             # and how far before it is dropped again

var world
var bmat: ShaderMaterial
var gmat: ShaderMaterial
var glow: CanvasItemMaterial
var stack := Stack.new()
var chunks := {}                 # key -> {root, ids, data, todo}
var jobs := {}                   # key -> worker task
var got := {}                    # key -> data, from the workers
var lock := Mutex.new()
var stale := true                # the set of buildings changed
var lanes: Array = []            # of light, in the chunks that are loaded
var rows_of := {}
var decks := {}                  # building -> its cars
var roofs := {}
var where: Array = []            # chunks that are not all there yet

func _ready() -> void:
	bmat = world.bmat
	gmat = ShaderMaterial.new()
	gmat.shader = load("res://shaders/ground.gdshader")
	glow = CanvasItemMaterial.new()
	glow.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	stack.low = 20
	var B: Array = City.d.b
	stack.nodes.resize(B.size())
	stack.shapes.resize(B.size())
	var ra: PackedInt32Array = City.d.rows
	var rn: PackedVector3Array = City.d.rown
	for i in rn.size():
		var r := [ra[i * 2], ra[i * 2 + 1], Vector2(rn[i].x, rn[i].y), rn[i].z]
		for k in 2:
			if not rows_of.has(r[k]):
				rows_of[r[k]] = []
			rows_of[r[k]].append(r)

func _span(m: float) -> Rect2i:
	var half: Vector2 = world.view_size() / 2 + Vector2(m, m)
	var a := Vector2i(((world.cam.position - half) / City.CH).floor())
	var b := Vector2i(((world.cam.position + half) / City.CH).floor())
	return Rect2i(a, b - a + Vector2i.ONE)

func _process(_dt: float) -> void:
	update(4000)

## now: do everything at once, because the screen is black anyway
func update(budget: int, now := false) -> void:
	var t0 := Time.get_ticks_usec()
	var near := _span(AHEAD)
	var far := _span(KEEP)
	for k in chunks.keys():
		if not far.has_point(k):
			_drop(k)
	where.clear()
	for x in range(near.position.x, near.end.x):
		for y in range(near.position.y, near.end.y):
			var k := Vector2i(x, y)
			if City.where.has(k) and not (chunks.has(k) and chunks[k].todo.is_empty()):
				where.append(k)
	if not where.is_empty():
		var c: Vector2 = world.cam.position
		where.sort_custom(func(p, q): return ((Vector2(p) + Vector2(.5, .5)) * City.CH).distance_squared_to(c) < ((Vector2(q) + Vector2(.5, .5)) * City.CH).distance_squared_to(c))
		for k in where:
			if not chunks.has(k) and not jobs.has(k):
				if now:
					_open(k, City.chunk(k))
				else:
					jobs[k] = WorkerThreadPool.add_task(_fetch.bind(k))
	for k in jobs.keys():
		if now or WorkerThreadPool.is_task_completed(jobs[k]):
			WorkerThreadPool.wait_for_task_completion(jobs[k])
			jobs.erase(k)
			lock.lock()
			var data: Dictionary = got[k]
			got.erase(k)
			lock.unlock()
			if near.has_point(k) and not chunks.has(k):
				_open(k, data)
				if not now and Time.get_ticks_usec() - t0 > budget:
					break
	for k in where:
		if not chunks.has(k):
			continue
		var ch: Dictionary = chunks[k]
		while not ch.todo.is_empty() and (now or Time.get_ticks_usec() - t0 < budget):
			_put(ch, ch.todo.pop_back())
	if stale:
		stale = false
		_resort()
	stack.sort(world.cam.position)

func _exit_tree() -> void:
	for k in jobs:
		WorkerThreadPool.wait_for_task_completion(jobs[k])
	jobs.clear()

func _fetch(k: Vector2i) -> void:
	var data := City.chunk(k)
	lock.lock()
	got[k] = data
	lock.unlock()

func _node(p: Node2D, z: int) -> Node2D:
	p.z_as_relative = false
	p.z_index = z
	return p

func _mesh(v: PackedVector2Array, uv: PackedVector2Array, col: PackedColorArray, mat: Material, z: int) -> MeshInstance2D:
	var m := MeshInstance2D.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	if not uv.is_empty():
		arr[Mesh.ARRAY_TEX_UV] = uv
	arr[Mesh.ARRAY_COLOR] = col
	var am := ArrayMesh.new()
	if not v.is_empty():
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.mesh = am
	m.material = mat
	_node(m, z)
	return m

func _open(k: Vector2i, data: Dictionary) -> void:
	var root := Node2D.new()
	add_child(root)
	root.add_child(_mesh(data.g, PackedVector2Array(), data.gc, gmat, -220))
	root.add_child(_mesh(data.v, PackedVector2Array(), data.c, null, -215))
	var h := _mesh(data.hv, data.hu, data.hc, glow, -213)
	h.texture = G.glow
	root.add_child(h)
	if not data.low[0].is_empty():
		root.add_child(_mesh(data.low[0], data.low[1], data.low[2], bmat, 9))
	if not data.text.is_empty():
		var tx: Array = data.text
		var n := _node(Node2D.new(), -214)
		n.draw.connect(func():
			for q in tx:
				n.draw_set_transform(q[0], q[4])
				Art.text(n, G.disp, Vector2(0, q[2] * .35), q[1], q[2], q[3], 1))
		root.add_child(n)
	var todo := range(data.b.size())
	chunks[k] = {"root": root, "ids": [], "data": data, "todo": todo}
	_lanes()

func _put(ch: Dictionary, j: int) -> void:
	var i: int = ch.data.b[j]
	var b: Dictionary = City.d.b[i]
	var ms: Array = ch.data.mesh[j]
	ch.data.mesh[j] = null
	var n := _mesh(ms[0], ms[1], ms[2], bmat, 20)
	n.position = b.at
	ch.root.add_child(n)
	ch.ids.append(i)
	stack.nodes[i] = n
	stack.shapes[i] = [null, b.high, null]
	if b.name != "":
		var l := RoofSign.new()
		l.z_as_relative = false
		l.setup(b)
		l.z_index = Labels.Z - 1
		ch.root.add_child(l)
		stack.shapes[i][2] = l
		roofs[i] = l
	if b.deck:
		var c := DeckCars.new()
		c.world = world
		c.b = b
		c.z_index = 1
		n.add_child(c)
		c.position = -b.at
	stale = true

func _drop(k: Vector2i) -> void:
	for i in chunks[k].ids:
		stack.nodes[i] = null
		roofs.erase(i)
	chunks[k].root.queue_free()
	chunks.erase(k)
	stale = true
	_lanes()

func _lanes() -> void:
	lanes.clear()
	for k in chunks:
		lanes.append_array(chunks[k].data.lanes)

func _resort() -> void:
	var ids := PackedInt32Array()
	var rows := []
	for k in chunks:
		for i in chunks[k].ids:
			ids.append(i)
			for r in rows_of.get(i, []):
				if r[0] == i and stack.nodes[r[1]] != null:
					rows.append(r)
	stack.use(ids, rows)

func follow(c: Vector2) -> void:
	for i in roofs:
		roofs[i].follow(c)

## Is everything on the screen really there?
func ready_here() -> bool:
	var s := _span(0)
	for x in range(s.position.x, s.end.x):
		for y in range(s.position.y, s.end.y):
			var k := Vector2i(x, y)
			if City.where.has(k) and not (chunks.has(k) and chunks[k].todo.is_empty()):
				return false
	return true
