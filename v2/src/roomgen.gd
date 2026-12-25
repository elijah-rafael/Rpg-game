class_name RoomGen
## Rooms that are not drawn by hand: "like bar" borrows a floor plan, "like bar flip" its mirror image, and
## "gen ..." lays out a longer place to fight through, always the same one for the same name.
##   gen kind:works len:5 marks:abcdq        five halls one above the other, markers from the way in to the far end

static var plans := {}

static func _plans() -> void:
	if not plans.is_empty():
		return
	var id := ""
	for s in FileAccess.get_file_as_string("res://data/plans.txt").split("\n"):
		s = s.rstrip("\r")
		if s.begins_with("== "):
			id = s.substr(3)
			plans[id] = []
		elif s.strip_edges() != "":
			plans[id].append(s)

static func make(id: String, a: PackedStringArray) -> Array:
	_plans()
	if a[0] == "like":
		var src: Array = plans.get(a[1], [])
		if src.is_empty():
			Content.bad("room %s: there is no plan %s" % [id, a[1]])
			return []
		var m := src.duplicate()
		if a.size() > 2 and a[2] == "flip":
			for i in m.size():
				var s: String = m[i]
				var o := ""
				for k in s.length():
					o = s[k] + o
				m[i] = o
		return m
	var o := {"kind": "plain", "len": "4", "marks": "abc", "wide": "15"}
	for x in a.slice(1):
		o[x.get_slice(":", 0)] = x.get_slice(":", 1)
	return _dungeon(id, o)

## Halls stacked upwards. Each is split into chambers; doors alternate, so the way winds. Every chamber is reachable.
static func _dungeon(id: String, o: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id + o.get("seed", ""))
	var W := int(o.wide)
	var n := int(o.len)
	var kind: String = o.kind
	var g := []                   # rows from the top
	var row := func(ch: String) -> Array:
		var r := []
		for i in W:
			r.append(ch if i > 0 and i < W - 1 else "#")
		return r
	var spots := []               # good places for markers, from the way in upwards
	var last_door := W / 2
	var halls := []
	for h in n:
		var H := rng.randi_range(8, 11)
		var hall := []
		for y in H:
			hall.append(row.call("."))
		# the way up: a gap in the wall above, away from the one we came in by
		var door := W / 2 if h == n - 1 else (rng.randi_range(2, 4) if last_door >= W / 2 else rng.randi_range(W - 6, W - 4))
		var split := rng.randf() < .75 and h < n - 1
		if split:
			# a wall across the middle with a gap on the far side
			var y := H / 2
			for x in W:
				hall[y][x] = "#"
			var gap := W - 5 if last_door < W / 2 else 3
			for k in 3:
				hall[y][gap + k] = "."
			spots.append([h, Vector2i(3 if gap > W / 2 else W - 4, y + 2)])
			spots.append([h, Vector2i(3 if gap > W / 2 else W - 4, y - 2)])
			if kind == "belt":
				for x in range(1, W - 1):
					hall[y + 1][x] = ">" if gap < W / 2 else "<"
		else:
			spots.append([h, Vector2i(W / 2, H / 2)])
			for q in [[3, 2], [W - 4, 2], [3, H - 3], [W - 4, H - 3]]:
				if rng.randf() < .8:
					hall[q[1]][q[0]] = {"works": "O", "office": "T", "stacks": "h", "yard": "C", "wood": "P", "vault": "O", "belt": "O"}.get(kind, "O")
			if kind == "belt":
				for y in range(2, H - 2):
					hall[y][W / 2 - 3] = "^" if h % 2 else "v"
					hall[y][W / 2 + 3] = "v" if h % 2 else "^"
		# furniture that leaves the middle and the gaps alone
		for tries in int({"stacks": 22, "yard": 20, "wood": 18, "office": 14}.get(kind, 9)):
			var x := rng.randi_range(1, W - 2)
			var y := rng.randi_range(1, H - 2)
			if hall[y][x] != "." or absi(x - door) < 3 or absi(x - last_door) < 3:
				continue
			var ok := true
			for q in spots:
				if q[0] == h and absi(q[1].x - x) < 3 and absi(q[1].y - y) < 3:
					ok = false
			# never close a way through: keep things one cell apart unless they touch in a row
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					if (dy != 0 or dx != 0) and hall[y + dy][x + dx] != ".":
						ok = ok and (dy == 0 and hall[y][x + dx] == hall[y + dy][x + dx] and hall[y][x + dx] in ["h", "C"])
			if ok:
				hall[y][x] = {"works": ["O", "C", "S"], "office": ["T", "S", "h"], "stacks": ["h"], "yard": ["C"], "wood": ["P"], "vault": ["O", "S"], "belt": ["C", "S"]}.get(kind, ["C", "T"])[rng.randi() % {"works": 3, "office": 3, "vault": 2, "belt": 2}.get(kind, 1)]
		if o.has("pads"):
			for q in spots:
				if q[0] == h:
					for dx in [-1, 0]:
						hall[q[1].y - 1][q[1].x + dx] = "*"
		halls.append([hall, door])
		last_door = door
	for h in range(n - 1, -1, -1):
		var top: Array = row.call("#")
		if h < n - 1:
			for k in 3:
				top[halls[h][1] - 1 + k] = "."
		g.append(top)
		g.append_array(halls[h][0])
	g.append(row.call("#"))
	# the way in
	var H: int = g.size()
	g[H - 1][W / 2] = "X"
	g[H - 3][W / 2] = "@"
	g[H - 2][W / 2] = "."
	g[H - 4][W / 2] = "."
	# markers, spread evenly over the spots; the last one goes to the far end
	var marks: String = o.marks
	var at := func(q: Array) -> Vector2i:
		var y := 0
		for h in range(n - 1, q[0], -1):
			y += halls[h][0].size() + 1
		return Vector2i(q[1].x, y + 1 + q[1].y)
	var pts := spots.map(func(q): return at.call(q))
	pts.pop_back()
	var end := Vector2i(W / 2, 3)
	for i in marks.length():
		var p: Vector2i = end
		if i < marks.length() - 1:
			if pts.is_empty():
				p = Vector2i(rng.randi_range(2, W - 3), rng.randi_range(4, H - 6))
				while g[p.y][p.x] != ".":
					p = Vector2i(rng.randi_range(2, W - 3), rng.randi_range(4, H - 6))
			else:
				p = pts[int(i * float(pts.size()) / maxi(1, marks.length() - 1))]
				if g[p.y][p.x] != ".":
					for q in [Vector2i(2, 0), Vector2i(-2, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(3, 0), Vector2i(-3, 0), Vector2i(4, 0), Vector2i(-4, 0)]:
						if p.x + q.x > 0 and p.x + q.x < W - 1 and g[p.y + q.y][p.x + q.x] == ".":
							p += q
							break
		g[p.y][p.x] = marks[i]
	return g.map(func(r): return "".join(r))
