class_name Content
## Everything the story is made of, read from data/*.txt: people, rooms, what stands where, cases and every line.
##
##   @who NAME shape rrggbb inner t:# ts:.6            what somebody looks like
##   @bark 4 ? cond | text                             said by passers-by in a sector (most are in barks.txt)
##   @room id | Name | colour | floor | music | door | options     then the map, or "like other", or "gen ..."
##       door: a named building, room.marker for a room inside a room, or wall@x,y / alley@x,y for a door / a hatch in
##       the wall of the nearest building without a name
##   @npc place LOOK =id name:Some_Name r:26 hidden ? cond          then what is said
##       is:Some_Name  a name of their own, with the look of LOOK in a slightly different colour
##   @folk sector LOOK Some_Name ? cond             somebody in the street, stood where tools/folk.tscn found room; then what is said
##   @obj place icon ...    @gate place colour ? cond    @foe place encounter ? cond    @col collection place ...
##       place: room.marker  room.4,7  building+along,out  sector@x,y  alley:4:12  alley@x,y (the nearest one) station:7+60,40
##   @lock building ? cond                             then what happens at the door while the condition holds
##   @script label                                     lines without an owner
##   @chapter 1 NAME
##   @main id | what to do | who or what to find | what the log says afterwards      "+ part | done when"
##   @recap, @pin, @string                             the case board, see data/board.txt
##   @case id | Title | WHO | sector | opens when | about      "+ step | done when | where"     "= ending | paid"
##   @collect id | Title | WHO | sector | opens when | about | one of them | many of them
## Lines:  "said by the owner   T: TRACE   M: TEMP (not said while TEMP is away)   MT: TEMP, or TRACE while TEMP is away
##   NAME: others   * narration   !command
##   if cond / elif / else / once    with an indented block
##   ? question, then "- answer ?? cond" or "-* answer" (comes back to the question), each with an indented block
##   ?clue question, then "- clue" blocks and "- else"

const FILES := ["people", "city", "main1", "main2", "main3", "main4", "s4", "s7", "s8", "s9", "s1", "s2", "s3", "bounty", "deep", "doors4", "doors8", "doors1", "doors0", "b4", "b7", "b8", "b9", "b1", "b2", "b3", "ward", "folk", "board"]

static var looks := {}
static var rooms := {}           # id -> {name, col, floor, music, map, door, ...}
static var order: Array = []
static var ents: Array = []
static var by_id := {}           # entity id -> entity
static var blocks := {}          # label -> raw lines
static var trees := {}
static var owner_of := {}        # label -> LOOK that says the quoted lines
static var steps: Array = []     # the main case: {id, ch, name, todo, find, log, parts}
static var step_at := {}
static var chapters := {}
static var recaps := {}          # chapter -> what happened before it, in a few sentences
static var pins: Array = []      # what hangs on the case board: {id, note, at, c, what, name, text}
static var strings: Array = []   # [pin, pin]
static var cases := {}           # side cases and collections
static var case_ids: Array = []
static var bark := {}
static var clues := {}
static var locks := {}
static var totals := {}          # collection -> how many there are
static var folk := {}            # sector -> how many people in the street so far
static var errors: Array = []
static var rests := {}           # rooms where you can lie down whenever you like, for the map
const ONCE := ["office", "dentist", "crates", "tower", "cabin", "latentspace", "ring1", "ring2", "ring3"]     # yours, only once, or not a place to rest

static func read() -> void:
	if not rooms.is_empty():
		return
	City.read()
	for f in FILES:
		var path := "res://data/%s.txt" % f
		if FileAccess.file_exists(path):
			_file(f, FileAccess.get_file_as_string(path))
	_barks(FileAccess.get_file_as_string("res://data/barks.txt"))
	for id in rooms:
		_room_done(id)
	for e in ents:
		if by_id.has(e.id):
			bad("two things in the world are called %s" % e.id)
		by_id[e.id] = e
	_signs()

## What a door's sign says there is behind it: somewhere to buy, to rest, to fight, to puzzle, or just somebody to talk to.
static func _signs() -> void:
	const RANK := ["talk", "puzzle", "fight", "rest", "shop"]
	for e in ents:
		if not rooms.has(e.m) or e.t == "door":
			continue
		var k := 0
		if e.t == "enemy":
			k = 2
		for l in blocks.get(e.s, []):
			var s: String = l.strip_edges()
			if s.begins_with("!shop"): k = 4
			elif s.begins_with("!heal"):
				k = maxi(k, 3)
				if not e.m in ONCE:
					rests[e.m] = true
			elif s.begins_with("!battle"): k = maxi(k, 2)
			elif s.begins_with("!puzzle"): k = maxi(k, 1)
		var r: Dictionary = rooms[e.m]
		if k >= RANK.find(r.get("inside", "talk")):
			r.inside = RANK[k]

## Two of the same name: the second would quietly take the place of the first.
static func _new(all: Dictionary, id: String, what: String, f: String, n: int) -> void:
	if all.has(id):
		bad("%s:%d there is already a %s called %s" % [f, n, what, id])

## What has no name of its own is called after the place where it stands. It used to be the number of its line in the file,
## and every line added above it gave its neighbours' memories to somebody else: boxes of an old save were empty before
## they had been opened. `moved` says what everything was called in saves from before 0.9.30 (data/moved.txt).
static var _names := {}
static func _named(f: String, place: String, _n: int) -> String:
	var id := "%s_%s" % [f, place]
	_names[id] = int(_names.get(id, 0)) + 1
	return id if _names[id] == 1 else "%s_%d" % [id, _names[id]]

## Flags of an old save under the names things have now.
static func rename(flags: Dictionary) -> Dictionary:
	var to := {}
	for l in FileAccess.get_file_as_string("res://data/moved.txt").split("\n", false):
		if not l.begins_with("#"):
			to[l.get_slice(" ", 0)] = l.get_slice(" ", 1)
	var out := {}
	for k: String in flags:
		var id := k
		if k.begins_with("gone_") and to.has(k.substr(5)):
			id = "gone_" + to[k.substr(5)]
		elif k.begins_with("o_"):
			var cut := k.rfind("_")
			var who := k.substr(2, cut - 2)
			if to.has(who):
				id = "o_" + to[who] + k.substr(cut)
		out[id] = flags[k]
	return out

## Something that happens only once and leaves a flag behind has not happened if the flag is not there. Without this, a
## box that a save wrongly calls empty could hold up a case for good.
static var _onces := []
static func mend(flags: Dictionary) -> void:
	if _onces.is_empty():
		_onces = blocks.keys().filter(func(label): return blocks[label].any(func(l): return l.strip_edges() == "once"))
	for label in _onces:
		_mend(tree(label), flags)

static func _mend(b: Array, flags: Dictionary) -> void:
	for x in b:
		if x[0] == "ask":
			for a in x[2]: _mend(a[3], flags)
		if x[0] != "if":
			continue
		var c: String = x[1][0][0]
		if c.begins_with("!o_") and flags.has(c.substr(1)):
			for y in x[1][0][1].slice(1):
				if y[0] == "cmd" and y[1] == "set" and not flags.has(y[2][1]):
					flags.erase(c.substr(1))
		for arm in x[1]: _mend(arm[1], flags)

static func bad(s: String) -> void:
	errors.append(s)
	push_error("content: " + s)

static func _file(f: String, txt: String) -> void:
	var label := ""
	var into := ""               # what the lines that follow belong to
	var room := ""
	var case_ = null
	var n := 0
	for raw in txt.split("\n"):
		n += 1
		var s: String = raw.rstrip("\r ").replace("\t", "  ")
		if s.strip_edges() == "" or s.begins_with("#") and into != "room":
			if into == "room" and s.strip_edges() == "":
				into = ""
			continue
		if not s.begins_with("@"):
			match into:
				"script": blocks[label].append(s)
				"room": rooms[room].map.append(s)
				"case":
					if s.begins_with("+"):
						var q := _bars(s.substr(1))
						if case_.has("todo"):
							case_.parts.append([q[0], q[1]])
						else:
							case_.steps.append([q[0], q[1], q[2].split(" ", false) if q.size() > 2 else PackedStringArray()])
					elif s.begins_with("="):
						var q := _bars(s.substr(1))
						case_.end = q[0]
						case_.pays = q[1] if q.size() > 1 else ""
				_: bad("%s:%d belongs to nothing: %s" % [f, n, s])
			continue
		var cond := ""
		var head := s.substr(1)
		var kind := head.get_slice(" ", 0)
		var rest := head.substr(kind.length() + 1).strip_edges()
		if kind in ["npc", "obj", "gate", "foe", "col", "lock", "door", "folk"]:
			var k := rest.find(" ? ")
			if k >= 0:
				cond = rest.substr(k + 3).strip_edges()
				rest = rest.substr(0, k)
		into = ""
		if kind == "folk":
			var a := rest.split(" ", false)
			var k := int(folk.get(a[0], 0))
			folk[a[0]] = k + 1
			var at := City.folk(a[0], k)
			if at == Vector2.INF:
				# more people than places
				label = "nowhere"
				blocks[label] = []
				into = "script"
				continue
			kind = "npc"
			rest = "%s@%d,%d %s =folk%s_%d is:%s" % [a[0], at.x, at.y, a[1], a[0], k + 1, a[2]]
		match kind:
			"who":
				var a := rest.split(" ", false)
				var d := {"shape": a[1], "col": Color(a[2]), "in": a[3] if a.size() > 3 and a[3] != "-" else ""}
				for x in a.slice(4):
					d[x.get_slice(":", 0)] = float(x.get_slice(":", 1)) if x.begins_with("ts:") else x.get_slice(":", 1)
				_new(looks, a[0].replace("_", " "), "look", f, n)
				looks[a[0].replace("_", " ")] = d
			"clue":
				var q := _bars(rest)
				_new(clues, q[0], "clue", f, n)
				clues[q[0]] = [q[1], q[2]]
			"bark":
				var q := _bars(rest)
				var k = q[0].find("?")
				var sec = (q[0] if k < 0 else q[0].substr(0, k)).strip_edges()
				if not bark.has(sec):
					bark[sec] = []
				bark[sec].append([q[1], "" if k < 0 else q[0].substr(k + 1).strip_edges()])
			"room":
				var q := _bars(rest)
				room = q[0]
				into = "room"
				_new(rooms, room, "room", f, n)
				rooms[room] = {"name": q[1], "col": q[2], "floor": q[3], "music": q[4], "door": q[5] if q.size() > 5 else "", "map": []}
				if q.size() > 6:
					for x in q[6].split(" ", false):
						rooms[room][x.get_slice(":", 0)] = x.substr(x.find(":") + 1) if ":" in x else "1"
				order.append(room)
			"npc", "obj", "gate", "foe", "col", "door":
				var a := rest.split(" ", false)
				var e := {"t": kind, "c": cond, "look": "", "s": ""}
				var from := 2
				if kind == "col":
					totals[a[0]] = int(totals.get(a[0], 0)) + 1
					e.t = "bit"
					e.col = a[0]
					e.id = "%s_%d" % [a[0], totals[a[0]]]
					e.c = ("!" + e.id + " " + cond).strip_edges()
					_place(e, a[1], "%s:%d" % [f, n])
				else:
					_place(e, a[0], "%s:%d" % [f, n])
					if a.size() < 2:
						bad("%s:%d too short" % [f, n])
						continue
					match kind:
						"npc":
							e.look = a[1].replace("_", " ")
							e.id = a[1].to_lower()
						"obj":
							e.look = a[1]
							e.id = _named(f, a[0], n)
						"gate":
							e.col = a[1]
							e.id = "gate_" + _named(f, a[0], n)
						"foe":
							e.t = "enemy"
							e.enc = a[1]
							e.id = "foe_" + _named(f, a[0], n)
						"door":
							e.to = a[1]
							e.at = a[2]
							from = 3
							e.id = "door_" + _named(f, a[0], n)
				for x in a.slice(from):
					if x.begins_with("="): e.id = x.substr(1)
					elif x.begins_with("is:"):
						# a face of their own, so that the name over what they say is theirs too
						e.name = x.substr(3).replace("_", " ")
						var d: Dictionary = looks.get(e.look, {}).duplicate()
						if d.is_empty():
							bad("%s:%d nobody looks like %s" % [f, n, e.look])
							continue
						if not looks.has(e.name):
							d.col = Color.from_hsv(fposmod(d.col.h + (hash(e.name) % 90 - 45) / 600.0, 1.0), clampf(d.col.s, .12, .7), maxf(.7, d.col.v))
							looks[e.name] = d
						e.look = e.name
					elif x.begins_with("name:"): e.name = x.substr(5).replace("_", " ")
					elif x.begins_with("r:"): e.r = float(x.substr(2))
					elif x.begins_with("s:"): e.s = x.substr(2)
					elif x.begins_with("auto:"): e.auto = x.substr(5).replace(",", " ")
					elif ":" in x: e[x.get_slice(":", 0)] = x.get_slice(":", 1)
					else: e[x] = true
				if kind in ["npc", "obj", "col"]:
					label = e.id
					if e.s == "":
						e.s = label
					if kind != "col" and not e.has("mute"):
						if blocks.has(label) and e.s == label:
							bad("%s:%d the label %s is taken" % [f, n, label])
						if not blocks.has(label):
							blocks[label] = []
						owner_of[label] = e.look if kind == "npc" else e.get("as", "").replace("_", " ")
						into = "script"
					elif kind == "col":
						blocks[label] = []
						into = "script"
				ents.append(e)
			"lock":
				label = "lock_" + rest
				locks[rest] = [cond, label]
				blocks[label] = []
				owner_of[label] = ""
				into = "script"
			"script":
				label = rest.get_slice(" ", 0)
				if blocks.has(label):
					bad("%s:%d the label %s is taken" % [f, n, label])
				blocks[label] = []
				owner_of[label] = rest.substr(label.length() + 1).replace("_", " ")
				into = "script"
			"chapter":
				chapters[int(rest.get_slice(" ", 0))] = rest.substr(rest.get_slice(" ", 0).length() + 1)
			"recap":
				var q := _bars(rest)
				recaps[int(q[0])] = q[1]
			"pin":
				var q := _bars(rest)
				pins.append({"id": q[0], "note": q[1] == "note", "at": Vector2(float(q[2].get_slice(",", 0)), float(q[2].get_slice(",", 1))), "c": q[3], "what": q[4], "name": q[5], "text": q[6]})
			"string": strings.append(rest.split(" ", false))
			"main":
				var q := _bars(rest)
				case_ = {"id": q[0], "ch": chapters.size(), "todo": q[1], "find": q[2].split(" ", false), "log": q[3] if q.size() > 3 else "", "parts": []}
				_new(step_at, q[0], "step", f, n)
				step_at[q[0]] = steps.size()
				steps.append(case_)
				into = "case"
			"case", "collect":
				var q := _bars(rest)
				case_ = {"id": q[0], "title": q[1], "who": q[2], "sec": q[3], "open": q[4], "about": q[5], "steps": [], "end": "", "pays": "", "col": kind == "collect"}
				if kind == "collect":
					case_.one = q[6]
					case_.many = q[7]
				_new(cases, q[0], "case", f, n)
				cases[q[0]] = case_
				case_ids.append(q[0])
				into = "case"
			_: bad("%s:%d unknown: %s" % [f, n, kind])

static func _bars(s: String) -> Array:
	return Array(s.split("|")).map(func(x): return x.strip_edges())

## Where a thing is: fills in m (the map) and p (a marker, a cell, or a point in the city).
static func _place(e: Dictionary, s: String, at: String) -> void:
	if s.begins_with("alley:"):
		e.m = "city"
		e.p = alley(s.get_slice(":", 1), int(s.get_slice(":", 2)))
	elif s.begins_with("alley@"):
		e.m = "city"
		var q := s.substr(6)
		e.p = _alley_at(Vector2(float(q.get_slice(",", 0)), float(q.get_slice(",", 1))))
	elif "@" in s:
		e.m = "city"
		var q := s.get_slice("@", 1)
		e.p = _free(Vector2(float(q.get_slice(",", 0)), float(q.get_slice(",", 1))))
	elif "+" in s:
		e.m = "city"
		var q := s.get_slice("+", 1)
		var b := s.get_slice("+", 0)
		var off := Vector2(float(q.get_slice(",", 0)), float(q.get_slice(",", 1)))
		if b.begins_with("station:"):
			e.p = City.stop(b.get_slice(":", 1)) + off
		else:
			var d := City.door(b)
			if d.is_empty():
				bad("%s there is no building %s" % [at, b])
				d = [Vector2.ZERO, Vector2.DOWN]
			e.p = d[0] + d[1].orthogonal() * off.x + d[1] * off.y
	else:
		e.m = s.get_slice(".", 0)
		var q := s.substr(e.m.length() + 1)
		if "," in q:
			e.p = Vector2(float(q.get_slice(",", 0)) + .5, float(q.get_slice(",", 1)) + .5)
		else:
			e.p = q

## The nearest spot to p where somebody can stand.
static func _free(p: Vector2) -> Vector2:
	for ring in 14:
		for k in maxi(1, ring * 6):
			var q := p + Vector2.from_angle(TAU * k / maxi(1, ring * 6)) * ring * 24
			if City.roomy(q, 24) and not City.shut(q):
				return q
	return p

static var _alleys := {}

## The n-th alley of a sector, counted from 1. Each one is as far as can be from all the ones before it, so whatever is
## numbered from 1 upwards ends up spread over the whole sector.
static func alley(sec: String, n: int) -> Vector2:
	if not _alleys.has(sec):
		var from: Array = City.d.alleys.filter(func(p): return City.sector(p) == sec and not City.shut(p) and not World.QUIET.grow(30).has_point(p))
		var far: Array = from.map(func(p): return p.distance_to(City.stop(sec)))
		var a := []
		while a.size() < mini(16, from.size()):
			var best := 0
			for i in from.size():
				if far[i] > far[best]:
					best = i
			a.append(from[best])
			for i in from.size():
				far[i] = minf(far[i], from[i].distance_to(a[-1]))
		_alleys[sec] = a
	var a: Array = _alleys[sec]
	return a[(n - 1) % a.size()] if not a.is_empty() else Vector2.ZERO

## The nearest place to p where a door can be: [a point on the wall of a building without a name, the way out of it].
static func wall_at(p: Vector2) -> Array:
	var best := []
	var bd := INF
	for b in City.d.map:
		var fp: PackedVector2Array = b[0]
		if b[2] or fp[0].distance_squared_to(p) > 1000000:
			continue
		for i in fp.size():
			var u := fp[i]
			var v := fp[(i + 1) % fp.size()]
			var al := (v - u).normalized()
			for s in range(40, int(u.distance_to(v)) - 39, 10):
				var q := u + al * s
				if q.distance_to(p) >= bd:
					continue
				var out := al.orthogonal()
				if Geometry2D.is_point_in_polygon(q + out * 4, fp):
					out = -out
				if City.roomy(q + out * 26, 21) and City.roomy(q + out * 60, 17.5) and not City.shut(q + out * 30):
					bd = q.distance_to(p)
					best = [q, out]
	return best if not best.is_empty() else [_alley_at(p), Vector2.DOWN]

## The alley nearest to p that you can walk into.
static func _alley_at(p: Vector2) -> Vector2:
	var best := Vector2.ZERO
	for a in City.d.alleys:
		if a.distance_squared_to(p) < best.distance_squared_to(p) and not City.shut(a):
			best = a
	return best

static func _room_done(id: String) -> void:
	var r: Dictionary = rooms[id]
	if r.map.size() > 0 and (r.map[0].begins_with("like ") or r.map[0].begins_with("gen ")):
		r.map = RoomGen.make(id, r.map[0].split(" ", false))
		var k := 0
		for q in RoomGen.foes.get(id, []):
			k += 1
			ents.append({"t": "enemy", "id": "foe_%s_%d" % [id, k], "m": id, "p": Vector2(q[1]) + Vector2(.5, .5), "enc": q[0], "c": "", "look": "", "s": ""})
	if r.map.is_empty():
		bad("room %s has no map" % id)
		r.map = ["###", "#@#", "#X#"]
	var d: String = r.door
	if d == "":
		return
	if d.begins_with("alley@") or d.begins_with("wall@"):
		# in the wall of whatever building without a name stands nearest; "alley@" makes it a hatch, low down
		var q := wall_at(Vector2(float(d.get_slice("@", 1).get_slice(",", 0)), float(d.get_slice(",", 1))))
		ents.append({"t": "door", "id": "to_" + id, "m": "city", "p": q[0], "out": q[1], "to": id, "at": "@", "name": r.get("sign", r.name).replace("_", " "), "c": r.get("when", "").replace(",", " "), "look": "", "s": ""})
		if d.begins_with("alley@"):
			ents[-1].hatch = true
	elif "+" in d or ":" in d or "@" in d:
		# not a building: a boat at the quay
		var e := {"t": "door", "id": "to_" + id, "to": id, "at": "@", "name": r.get("sign", r.name).replace("_", " "), "c": r.get("when", "").replace(",", " "), "look": "", "s": ""}
		_place(e, d, "room " + id)
		ents.append(e)
	elif "." in d:
		var at := {}
		_place(at, d, "room " + id)
		ents.append({"t": "door", "id": "to_" + id, "m": at.m, "p": at.p, "to": id, "at": "@", "name": r.name, "c": r.get("when", "").replace(",", " "), "look": "", "s": ""})
	else:
		var q := City.door(d)
		if q.is_empty():
			bad("room %s: there is no building %s" % [id, d])
			return
		ents.append({"t": "door", "id": "to_" + id, "m": "city", "p": q[0], "out": q[1], "to": id, "at": "@", "name": r.name, "c": r.get("when", "").replace(",", " "), "look": "", "s": "", "b": d})

## Where walking out of a room takes you: [map, place]
static func way_out(id: String) -> Array:
	var r: Dictionary = rooms[id]
	var e = by_id.get("to_" + id)
	if e == null:
		return ["city", City.stop("4") + Vector2(0, 90)]
	return [e.m, e.p]

## The rooms you walk through from the street to get to this one, the nearest to the street first.
static func chain(id: String) -> Array:
	var a := []
	while id != "city" and a.size() < 6:
		a.push_front(id)
		id = way_out(id)[0]
	return a

## What to walk towards on map `here` to reach something: an entity, or "X" for the way out.
static func towards(here: String, e: Dictionary) -> Variant:
	if e.m == here:
		return e
	var c := chain(e.m)
	if here != "city":
		var k := c.find(here)
		if k < 0:
			return "X"
		c = c.slice(k + 1)
	return by_id.get("to_" + c[0], "X") if not c.is_empty() else "X"

## data/barks.txt: a heading with a place and a condition, and under it one line for each thing they say.
static func _barks(text: String) -> void:
	var to := []
	var need := ""
	for l in text.split("\n"):
		l = l.strip_edges()
		if l.begins_with("=="):
			var k := l.find("?")
			var where := l.substr(2, -1 if k < 0 else k - 2).strip_edges()
			need = "" if k < 0 else l.substr(k + 1).strip_edges()
			if not bark.has(where):
				bark[where] = []
			to = bark[where]
		elif l != "" and not l.begins_with("#"):
			to.append([l, need])

## What can be heard somewhere at this point of the story.
static func barks(sec: String) -> Array:
	return bark.get(sec, []).filter(func(b): return G.cond(b[1])).map(func(b): return b[0])

# ------------------------------------------------------------------ scripts

static func tree(label: String) -> Array:
	if not trees.has(label):
		var lines: Array = blocks[label]
		var at := [0]
		trees[label] = _block(lines, at, _ind(lines[0]) if not lines.is_empty() else 0, label)
		if at[0] < lines.size():
			bad("%s: lost at \"%s\"" % [label, lines[at[0]]])
	return trees[label]

static func _ind(s: String) -> int:
	return s.length() - s.lstrip(" ").length()

static func _under(lines: Array, at: Array, ind: int, label: String) -> Array:
	if at[0] < lines.size() and _ind(lines[at[0]]) > ind:
		return _block(lines, at, _ind(lines[at[0]]), label)
	return []

static func _block(lines: Array, at: Array, ind: int, label: String) -> Array:
	var out := []
	while at[0] < lines.size():
		var s: String = lines[at[0]]
		var i := _ind(s)
		if i < ind:
			break
		if i > ind:
			bad("%s: too far in: %s" % [label, s])
		s = s.strip_edges()
		var line: int = at[0]
		at[0] += 1
		if s.begins_with("- ") or s.begins_with("-* "):
			bad("%s: an answer without a question: %s" % [label, s])
		elif s.begins_with("\""):
			out.append(["say", "", s.substr(1).trim_suffix("\"").strip_edges()])
		elif s.begins_with("* "):
			out.append(["say", "*", s.substr(2)])
		elif s.begins_with("!"):
			var a := s.substr(1).split(" ", false)
			out.append(["cmd", a[0], a, s.substr(a[0].length() + 2)])
		elif s.begins_with("if "):
			var arms := [[s.substr(3), _under(lines, at, ind, label)]]
			while at[0] < lines.size() and _ind(lines[at[0]]) == ind:
				var q: String = lines[at[0]].strip_edges()
				if q.begins_with("elif "):
					at[0] += 1
					arms.append([q.substr(5), _under(lines, at, ind, label)])
				elif q == "else":
					at[0] += 1
					arms.append(["", _under(lines, at, ind, label)])
					break
				else:
					break
			out.append(["if", arms])
		elif s == "once":
			var a := _under(lines, at, ind, label)
			var b := []
			if at[0] < lines.size() and _ind(lines[at[0]]) == ind and lines[at[0]].strip_edges() == "else":
				at[0] += 1
				b = _under(lines, at, ind, label)
			out.append(["if", [["!o_%s_%d" % [label, line], [["cmd", "set", ["set", "o_%s_%d" % [label, line]], ""]] + a], ["", b]]])
		elif s.begins_with("?"):
			var clue := s.begins_with("?clue")
			var ask := ["clue" if clue else "ask", s.substr(5 if clue else 1).strip_edges(), []]
			while at[0] < lines.size() and _ind(lines[at[0]]) == ind and lines[at[0]].strip_edges().begins_with("-"):
				var q: String = lines[at[0]].strip_edges()
				at[0] += 1
				var back := q.begins_with("-*")
				q = q.substr(2 if back else 1).strip_edges()
				var c := ""
				var k := q.rfind(" ?? ")
				if k >= 0:
					c = q.substr(k + 4).strip_edges()
					q = q.substr(0, k).strip_edges()
				ask[2].append([q, c, back, _under(lines, at, ind, label), "%s_%d" % [label, at[0]]])
			if ask[2].is_empty():
				bad("%s: a question without answers: %s" % [label, s])
			out.append(ask)
		else:
			var k := s.find(": ")
			if k < 1:
				bad("%s: who says this? %s" % [label, s])
				continue
			var w := s.substr(0, k)
			if w == "MT":
				# the player has to hear this one: TRACE says it, in his calmer way, when TEMP isn't there to
				var said := s.substr(k + 2)
				out.append(["if", [["temp", [["say", "TEMP", said]]], ["", [["say", "TRACE", said.replace("!", ".")]]]]])
				continue
			w = {"T": "TRACE", "M": "TEMP"}.get(w, w)
			if not Data.LOOK.has(w):
				bad("%s: nobody is called %s" % [label, w])
			out.append(["say", w, s.substr(k + 2)])
	return out

static func total(id: String) -> int:
	return int(totals.get(id, 0))

static func index_of(step_id: String) -> int:
	if not step_at.has(step_id):
		bad("there is no step " + step_id)
		return 0
	return step_at[step_id]
