extends Node
# Reads every line of the story and looks for mistakes: names nobody has, commands that do not exist, flags that are
# asked about but never set, people standing in walls, places nobody can get to.
# godot --headless --path . res://tests/content.tscn

const CMDS := {"set": 1, "clr": 1, "next": 0, "add": 2, "ending": 1, "puzzle": 1, "timer": 2, "xp": 1, "upgrade": 1, "follower": 0, "part": 0, "obj": 0, "clue": 1, "give": 2, "gear": 1, "tokens": 1, "hint": 1, "board": 0,
	"fade": 2, "alone": 0, "street": 1, "wait": 1, "sfx": 1, "music": 0, "shake": 1, "flash": 0, "heal": 0, "save": 0, "join": 0, "battle": 1, "warp": 2, "spawn": 1, "shop": 1, "roll": 1, "end": 0, "run": 1, "learn": 1, "friend": 1}
var bad := []
var sets := {}
var asks := {}
var words := 0
var used_puz := {}
var used_enc := {}
var nexts := {}

func _ready() -> void:
	Content.read()
	Data.entities()
	Puzzle.read()
	for l in Content.blocks:
		_block(Content.tree(l), l)
	for e in Content.ents:
		_cond(e.c, e.id)
		if e.has("enc"):
			used_enc[e.enc] = 1
			if not Data.ENC.has(e.enc): bad.append("%s: no encounter %s" % [e.id, e.enc])
		if e.t == "npc" and not Data.LOOK.has(e.look): bad.append("%s: no look %s" % [e.id, e.look])
		if e.has("flag"): asks[e.flag] = e.id
		if e.m != "city" and not Content.rooms.has(e.m):
			bad.append("%s: no room %s" % [e.id, e.m])
		elif e.m != "city":
			_place(e)
		elif not City.roomy(e.p, 16) and e.t != "door":
			bad.append("%s: stands in something at %s" % [e.id, e.p])
	_hidden()
	for id in Content.rooms:
		# a line that is no part of the plan makes the room as wide as itself, and the camera looks past it
		var sz := Maps.size(Content.rooms[id])
		if sz.x > 24: bad.append("room %s has an odd plan, %d wide" % [id, sz.x])
	for id in Content.cases:
		var c: Dictionary = Content.cases[id]
		_cond(c.open, id)
		if not Data.LOOK.has(c.who): bad.append("case %s: no look %s" % [id, c.who])
		if c.steps.is_empty(): bad.append("case %s has no steps" % id)
		for s in c.steps:
			_cond(s[1], id)
			_finds(s[2], id)
		if c.pays != "" : words += c.pays.split(" ").size()
	for s in Content.steps:
		_finds(s.find, s.id)
		for p in s.parts: _cond(p[1], s.id)
	for b in Content.locks: _cond(Content.locks[b][0], b)
	var heard := {}
	var n := 0
	for s in Content.bark:
		for b in Content.bark[s]:
			_cond(b[1], "bark")
			n += 1
			if heard.has(b[0].to_lower()) and b[0].length() > 4: bad.append("said twice: " + b[0])
			heard[b[0].to_lower()] = 1
			for l in Crowd.in_two(b[0]):
				if l.length() > 44: bad.append("too long to say: " + b[0])
	print("%d things for passers-by to say" % n)
	for w in Data.WILD:
		for q in Data.WILD[w]: _cond(q[2], "wild")
	for e in Content.ents:
		if e.t == "bit": sets[e.id] = "found"
	for f in asks:
		if not sets.has(f) and not f in ["roll", "won", "rode", "temp"]: bad.append("%s asks about %s, which nothing sets" % [asks[f], f])
	for i in range(1, Content.steps.size()):
		if not nexts.has(Content.steps[i].id): bad.append("nothing leads to step " + Content.steps[i].id)
	var doors := {}
	for r in Content.rooms.values():
		doors[r.door] = 1
	for b in City.d.doors:
		if not doors.has(b) and b != "kernel": bad.append("building %s has a door but no room" % b)
	for id in Content.rooms:
		if not Content.ents.any(func(e): return e.m == id and e.t in ["npc", "enemy"]) and id != "ines": bad.append("room %s has nobody in it" % id)
	for p in Puzzle.all:
		if not used_puz.has(p): bad.append("puzzle %s is not used" % p)
	for e in Data.ENC:
		if not used_enc.has(e) and not Data.WILD.values().any(func(w): return w.any(func(q): return q[0] == e)): bad.append("encounter %s is not used" % e)
	print("\n".join(Content.errors + bad))
	print("%d words, %d rooms, %d people, %d side cases, %d collections, %d steps, %d puzzles, %d mistakes" % [words, Content.rooms.size(), Content.ents.filter(func(e): return e.t == "npc").size(),
		Content.cases.values().filter(func(c): return not c.col).size(), Content.cases.values().filter(func(c): return c.col).size(), Content.steps.size(), Puzzle.all.size(), bad.size() + Content.errors.size()])
	print("collections: ", Content.totals)
	print("look but never seen: ", Content.looks.keys().filter(func(l): return not Content.ents.any(func(e): return e.look == l)))
	print("set, never asked: ", sets.keys().filter(func(f): return not asks.has(f) and not f.begins_with("o_")))
	get_tree().quit()

## Two things in one spot: the bubble of the first covers the second, so nobody can ever tap it.
func _hidden() -> void:
	var by := {}
	for e in Content.ents:
		if e.t == "bit" or e.t == "enemy": continue
		if not by.has(e.m): by[e.m] = []
		for o in by[e.m]:
			if _at(o).distance_to(_at(e)) < 40 and not _never_both(o.c, e.c) and not _never_both(e.c, o.c):
				bad.append("%s and %s are in the same spot in %s" % [o.id, e.id, e.m])
		by[e.m].append(e)

## In pixels: people in rooms stand on a letter of the map, or on a cell.
func _at(e: Dictionary) -> Vector2:
	if e.m == "city": return e.p if e.p is Vector2 else Maps.marker("city", e.p)
	if e.p is Vector2: return e.p * Maps.CELL
	var map: Array = Content.rooms[e.m].map
	for y in map.size():
		if e.p in map[y]: return Vector2(map[y].find(e.p) + .5, y + .5) * Maps.CELL
	return Vector2(-9999, -9999)

func _never_both(a: String, b: String) -> bool:
	if "/" in a or "/" in b: return false
	if a == "at:crossing" and b == "crossed": return true     # the same talk sets one and ends the other
	for x in a.split(" ", false):
		if "!" + x in b.split(" ", false): return true
		if x.begins_with("ch") or not ":" in x: continue
		# at, pre, past and from speak of steps, which only go one way
		var i: int = Content.step_at.get(x.get_slice(":", 1), -1)
		for y in b.split(" ", false):
			if y.begins_with("ch") or not ":" in y: continue
			var j: int = Content.step_at.get(y.get_slice(":", 1), -1)
			if i < 0 or j < 0: continue
			var early := {"at": i, "pre": i - 1}
			var late := {"at": j, "past": j + 1, "from": j}
			if early.get(x.get_slice(":", 0), 999) < late.get(y.get_slice(":", 0), -999): return true
	return false

func _finds(a, who: String) -> void:
	for x in a:
		var id: String = x.get_slice("?", 0)
		if not Content.by_id.has(id): bad.append("%s points to %s, which does not exist" % [who, id])
		if "?" in x: _cond(x.get_slice("?", 1).replace(",", " "), who)

func _cond(c: String, who: String) -> void:
	for t in c.replace("/", " ").split(" ", false):
		t = t.trim_prefix("!")
		if ">=" in t or "<" in t:
			var v: String = t.get_slice(">=", 0) if ">=" in t else t.get_slice("<", 0)
			if not v in ["ch", "lv", "tokens"] and not Content.totals.has(v): asks[v] = who
		elif ":" in t:
			var v: String = t.get_slice(":", 1)
			match t.get_slice(":", 0):
				"clue":
					if not Content.clues.has(v): bad.append("%s: no clue %s" % [who, v])
					else: asks["clue " + v] = who
				"item":
					if not Data.ITEMS.has(v): bad.append("%s: no item %s" % [who, v])
				_:
					if not Content.step_at.has(v): bad.append("%s: no step %s" % [who, v])
		else: asks[t] = who

func _block(b: Array, l: String) -> void:
	for x in b:
		match x[0]:
			"say":
				words += x[2].split(" ").size()
				if x[2].length() > 420: bad.append("%s: too long: %s" % [l, x[2].left(40)])
				if "—" in x[2]: bad.append("%s: a long dash: %s" % [l, x[2].left(40)])
				if x[1] == "" and Content.owner_of.get(l, "") == "" : bad.append("%s: nobody says \"%s\"" % [l, x[2].left(30)])
			"cmd": _cmd(x[2], l)
			"if":
				for arm in x[1]:
					_cond(arm[0], l)
					_block(arm[1], l)
			"ask", "clue":
				for a in x[2]:
					words += a[0].split(" ").size()
					if x[0] == "ask": _cond(a[1], l)
					elif a[0] != "else":
						for c in a[0].split(" "):
							if not Content.clues.has(c): bad.append("%s: no clue %s" % [l, c])
					_block(a[3], l)

func _cmd(a: PackedStringArray, l: String) -> void:
	if not CMDS.has(a[0]): bad.append("%s: no command %s" % [l, a[0]]); return
	if a.size() - 1 < CMDS[a[0]]: bad.append("%s: too little: %s" % [l, " ".join(a)]); return
	match a[0]:
		"set", "timer", "add": sets[a[1]] = 1
		"next": if a.size() > 1: nexts[a[1]] = 1
		"clue":
			sets["clue " + a[1]] = 1
			if not Content.clues.has(a[1]): bad.append("%s: no clue %s" % [l, a[1]])
		"give": if not Data.ITEMS.has(a[1]): bad.append("%s: no item %s" % [l, a[1]])
		"gear":
			sets["gear " + a[1]] = 1
			if not Data.FLAGS.has(a[1]): bad.append("%s: no flag %s" % [l, a[1]])
		"battle":
			used_enc[a[1]] = 1
			if a.size() > 2: sets[a[2]] = 1
			if not Data.ENC.has(a[1]): bad.append("%s: no encounter %s" % [l, a[1]])
		"puzzle":
			used_puz[a[1]] = 1
			if not Puzzle.all.has(a[1]): bad.append("%s: no puzzle %s" % [l, a[1]])
		"shop": if not Data.SHOPS.has(a[1]): bad.append("%s: no shop %s" % [l, a[1]])
		"run": if not Content.blocks.has(a[1]): bad.append("%s: no script %s" % [l, a[1]])
		"learn": sets["m_" + a[1]] = 1
		"friend":
			sets["f_" + a[1]] = 1
			if not Battle.FRIENDS.has(a[1]): bad.append("%s: no friend %s" % [l, a[1]])

## Rooms: on a floor cell, and with a way there from the entrance.
var _floods := {}
func _place(e: Dictionary) -> void:
	var m: Dictionary = Content.rooms[e.m]
	var c := Vector2i(-1, -1)
	if e.p is String:
		for y in m.map.size():
			var x: int = m.map[y].find(e.p)
			if x >= 0:
				c = Vector2i(x, y)
				break
		if c.x < 0:
			bad.append("%s: room %s has no marker %s" % [e.id, e.m, e.p])
			return
	else: c = Vector2i(e.p.floor())
	if Maps.solid(Maps.at(m, c)): bad.append("%s: stands in a wall in %s" % [e.id, e.m])
	if not _floods.has(e.m):
		var seen := {}
		var q := []
		for y in m.map.size():
			var x: int = m.map[y].find("@")
			if x >= 0: q.append(Vector2i(x, y))
		if q.is_empty(): bad.append("room %s has no way in" % e.m); q.append(Vector2i(1, 1))
		seen[q[0]] = 1
		while not q.is_empty():
			var p: Vector2i = q.pop_back()
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if not seen.has(p + d) and not Maps.solid(Maps.at(m, p + d)):
					seen[p + d] = 1
					q.append(p + d)
		_floods[e.m] = seen
	var near := false
	for dx in range(-2, 3):
		for dy in range(-2, 3):
			near = near or _floods[e.m].has(c + Vector2i(dx, dy)) and Vector2(dx, dy).length() * 48 < 105
	if not near: bad.append("%s: cannot be reached in %s" % [e.id, e.m])
	if e.t == "npc" and _floods[e.m].has(c):
		# does anybody have to walk through them to get somewhere?
		var from: Vector2i = _floods[e.m].keys()[0]
		if from == c: bad.append("%s: stands in the entrance of %s" % [e.id, e.m]); return
		var seen := {from: 1}
		var q := [from]
		while not q.is_empty():
			var p: Vector2i = q.pop_back()
			for d in [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT]:
				if p + d != c and not seen.has(p + d) and not Maps.solid(Maps.at(m, p + d)):
					seen[p + d] = 1
					q.append(p + d)
		if seen.size() < _floods[e.m].size() - 6: bad.append("%s: blocks the way in %s (%d cells)" % [e.id, e.m, _floods[e.m].size() - 1 - seen.size()])
