class_name RoomGen
## Rooms that are not drawn by hand: "like bar" borrows a floor plan, "like bar flip" its mirror image, and
## "gen ..." lays out a longer place to fight through, always the same one for the same name.
##   gen kind:works len:5 marks:abcdq        five halls one above the other, markers from the way in to the far end
##   ... foes:usr1,usr2*8                    eight fights spread along the way, the later kinds further in

static var plans := {}
static var foes := {}            # room -> [[encounter, cell], ...]

static func _plans() -> void:
	if not plans.is_empty():
		return
	var id := ""
	for s in FileAccess.get_file_as_string("res://data/plans.txt").split("\n"):
		s = s.rstrip("\r")
		if s.begins_with("== "):
			id = s.substr(3)
			plans[id] = []
		elif s.strip_edges() != "" and not s.begins_with("# --"):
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
	if o.has("foes"):
		foes[id] = _foes(g, o.foes, rng)
	_furnish(g, kind, rng)
	for q in foes.get(id, []):
		g[q[1].y][q[1].x] = "."
	return g.map(func(r): return "".join(r))

## Trouble along the way: one after another from the way in, never right at the door.
static func _foes(g: Array, what: String, rng: RandomNumberGenerator) -> Array:
	var kinds := what.get_slice("*", 0).split(",")
	var n := int(what.get_slice("*", 1))
	var out := []
	var from: float = g.size() - 11.0
	for i in n:
		var y0 := from - (from - 5.0) * i / maxf(1, n - 1)
		for tries in 40:
			var c := Vector2i(rng.randi_range(2, g[0].size() - 3), clampi(int(y0) + rng.randi_range(-2, 2), 3, int(from)))
			var free := true
			for dx in [-1, 0, 1]:
				for dy in [-1, 0, 1]:
					free = free and g[c.y + dy][c.x + dx] == "."
			if free:
				g[c.y][c.x] = "e"     # keeps the furniture away
				out.append([kinds[mini(kinds.size() - 1, i * kinds.size() / n)], c])
				break
	return out

## What stands about in each kind of place: [how it looks from above, how often].
const PIECES := {
	"works": [["CC/CC", 3], ["O", 2], ["===", 2], ["C", 2], ["S.S", 1], ["CCC", 1]],
	"belt": [["CC", 3], ["C/C", 2], ["===", 2], ["O", 1]],
	"stairs": [["O...O", 3], ["TT", 1], ["hh", 2], ["O", 1], ["P", 1]],
	"latent": [["**/**", 4], ["***", 3], ["P", 3], ["*", 5], ["O", 1], ["*P*", 2]],
	"wood": [["P", 8], ["PP", 3], ["P/P", 3], ["P.P", 3], ["**", 1], ["PP/.P", 2]],
	"gallery": [["O", 3], ["===", 3], ["T", 2], ["==/==", 1], ["B", 1], ["h/h", 1]],
	"server": [["SSS", 4], ["SS/SS", 3], ["hhh", 2], ["C", 1], ["SSSS", 2]],
	"ring": [["O", 3], ["O.O", 3], ["**/**", 2], ["*O*", 2], ["SS", 1]],
}

## Fills the empty floor. A piece is only put where whoever walks round it can still get everywhere they could before.
static func _furnish(g: Array, kind: String, rng: RandomNumberGenerator) -> void:
	var bag := []
	for x in PIECES.get(kind, PIECES.works):
		for i in x[1]:
			bag.append(x[0].split("/"))
	var W: int = g[0].size()
	var floor_ := ".*"
	for tries in g.size() * 7:
		var pc: PackedStringArray = bag[rng.randi() % bag.size()]
		var w := pc[0].length()
		var h := pc.size()
		var x := rng.randi_range(1, W - 1 - w)
		var y := rng.randi_range(1, g.size() - 5 - h)
		var ok := true
		for dy in h:
			for dx in w:
				ok = ok and g[y + dy][x + dx] == "."
		# nobody gets boxed in: keep off people, things and doorways
		for dy in range(-2, h + 2):
			for dx in range(-2, w + 2):
				var c := Vector2i(x + dx, y + dy)
				if ok and c.y >= 0 and c.y < g.size() and c.x >= 0 and c.x < W:
					var ch: String = g[c.y][c.x]
					ok = not (ch >= "a" and ch <= "z" and ch != "h" and ch != "v") and ch != "@"
		if not ok:
			continue
		# walk once round it: floor and wall may take turns only once
		var ring := []
		for dx in range(-1, w + 1): ring.append(g[y - 1][x + dx])
		for dy in range(0, h): ring.append(g[y + dy][x + w])
		for dx in range(w, -2, -1): ring.append(g[y + h][x + dx])
		for dy in range(h - 1, -1, -1): ring.append(g[y + dy][x - 1])
		var turns := 0
		var free := 0
		for i in ring.size():
			var a: bool = ring[i] in floor_
			free += 1 if a else 0
			if a != (ring[(i + 1) % ring.size()] in floor_):
				turns += 1
		if turns > 2 or free < 4:
			continue
		# doorways are three wide and stay that way
		var door := false
		for yy in range(y - 2, y + h + 2):
			if yy < 0 or yy >= g.size(): continue
			var walls: int = g[yy].count("#")
			if walls > 4:
				for dx in range(-1, w + 1):
					door = door or g[yy][x + dx] in floor_
		if door:
			continue
		for dy in h:
			for dx in w:
				if pc[dy][dx] != ".":
					g[y + dy][x + dx] = pc[dy][dx]
