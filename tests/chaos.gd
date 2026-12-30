extends Node
# Thousands of odd players against the story itself, without drawing, walking or fighting: only who can be reached, what
# they say, what one can answer, and what is remembered. A run takes a second, so every order of doing things gets its turn.
#   godot --headless --path . res://tests/chaos.tscn -- FIRST_SEED RUNS
# Every player starts by behaving badly for a while: a different habit each time (who they talk to, what they answer,
# whether they do the minigames, when the app is killed, what they buy). Then somebody sensible takes the phone and
# follows the case file until everything is closed. If that is not possible, the bad player has broken the game.
# Also written down: arrows that point at nobody, at a shut door, or at somebody who has nothing new.
# Prints a line for each kind of problem with how often, the first seed, and where; and "CHAOS ..." at the end.

const ORDER := ["story", "tourist", "wanderer", "ahead", "sides", "late", "loner"]
const ANSWER := ["any", "first", "last", "shy", "same"]
const LIMIT := 9000

var rng := RandomNumberGenerator.new()
var problems := {}
var heard := {}              # what was said
var order := ""
var answer := ""
var luck := 1.0              # how often a minigame is finished
var kills := 0.0             # how often the app dies in the middle of a talk
var spender := false
var run_id := 0
var saved := {}
var dead := false
var left := false
var wrong := false
var said := 0
var depth := 0
var by_look := {}
var parts_ := {}             # room -> marker cells that lie behind a gate
var sane := false
var where := ""
var last := []
var picked := {}
var totals := {"runs": 0, "done": 0, "talks": 0, "kills": 0}
var cov := {}                # answers and branches that were used
var solo := {}               # talks in which TEMP should have said something but was not there

func problem(kind: String, what: String) -> void:
	var k := kind + " | " + what
	if not problems.has(k): problems[k] = [0, run_id, "%s %s step %s | %s" % [order, answer, _step(), " / ".join(last)]]
	problems[k][0] += 1

func _step() -> String:
	return Content.steps[G.step].id if G.step < Content.steps.size() else "end"

func _ready() -> void:
	G.testing = true
	var a := OS.get_cmdline_user_args()
	Content.read()
	Data.entities()
	for e in Data.entities():
		if e.t == "npc": by_look[e.look] = by_look.get(e.look, []) + [e]
	for i in range(int(a[0]), int(a[0]) + int(a[1])):
		_run(i)
		if i % 10 == 9: print("... ", i + 1)
	var ks := problems.keys()
	ks.sort()
	for k in ks: print("PROBLEM %5d x  %s   (first in run %d: %s)" % [problems[k][0], k, problems[k][1], problems[k][2]])
	for k in solo: print("ALONE %s" % k)
	# everything that can be said, and never was
	for l in Content.blocks: _unheard(Content.tree(l), l)
	print("CHAOS %s, %d kinds of problem, %d different lines heard" % [totals, problems.size(), heard.size()])
	get_tree().quit()

func _unheard(b: Array, label: String) -> void:
	for x in b:
		match x[0]:
			"say": if not heard.has(label + ": " + x[1] + ": " + x[2]): print("NEVER HEARD %s: %s: %s" % [label, x[1], x[2]])
			"if": for arm in x[1]: _unheard(arm[1], label)
			"ask", "clue": for a in x[2]: _unheard(a[3], label)

# ------------------------------------------------------------------ one player

func _run(id: int) -> void:
	run_id = id
	rng.seed = id * 7919 + 13
	order = ORDER[id % ORDER.size()]
	answer = ANSWER[(id / ORDER.size()) % ANSWER.size()]
	luck = [1.0, .5, .15][rng.randi() % 3]
	kills = [0.0, 0.0, .01, .04][rng.randi() % 4]
	spender = rng.randf() < .4
	sane = false
	picked = {}
	last = []
	G.reset()
	totals.runs += 1
	_save()
	var talked := {}
	var mad := rng.randi_range(100, 2500)
	for i in mad:
		var e = _odd(talked)
		if e == null: break
		_use(e)
		if order == "story" and G.step >= Content.steps.size(): break
	# now somebody sensible
	sane = true
	kills = 0.0
	luck = 1.0
	_finish()

func _odd(talked: Dictionary):
	var pts := _reach(Cases.points("main"))
	if order == "story": return pts[rng.randi() % pts.size()] if not pts.is_empty() and rng.randf() < .8 else _anybody(talked)
	if order == "late":
		if G.step < Content.steps.size() and not pts.is_empty(): return pts[rng.randi() % pts.size()]
		return _anybody(talked)
	if order == "ahead" and rng.randf() < .7:
		# whoever the story needs next, or later: far too early
		var n := Content.steps.size()
		var s: Dictionary = Content.steps[mini(n - 1, G.step + rng.randi() % 8)]
		var a := []
		for x: String in s.find:
			var e = Content.by_id.get(x.get_slice("?", 0))
			if e and _there(e): a.append(e)
		if not a.is_empty(): return a[rng.randi() % a.size()]
	if order == "sides" and rng.randf() < .8:
		var a := []
		for c in Content.case_ids:
			if Cases.state(c) == "open": a.append_array(_reach(Cases.points(c)))
		if not a.is_empty(): return a[rng.randi() % a.size()]
	if order == "tourist":
		# everybody once, and only then the next step
		for k in 12:
			var e = _anybody(talked)
			if e and not talked.has([e.id, G.step]): return e
	if order == "loner" and G.step > 0 and G.step < 7: return _anybody(talked) if rng.randf() < .97 or pts.is_empty() else pts[0]
	if rng.randf() < .25 and not pts.is_empty(): return pts[rng.randi() % pts.size()]
	return _anybody(talked)

func _anybody(talked: Dictionary):
	var all := Data.entities()
	for k in 400:
		var e: Dictionary = all[rng.randi() % all.size()]
		if e.t in ["npc", "obj", "bit", "enemy"] and not e.get("mute", false) and not e.get("wild", false) and _there(e):
			talked[[e.id, G.step]] = true
			return e
	return null

# ------------------------------------------------------------------ who can be reached

func _there(e: Dictionary) -> bool:
	if G.flags.has("gone_" + e.id) or not G.cond(e.c) or not _open(e.m): return false
	if G.step == 0: return e.m == "city" and World.ALLEY.has_point(e.p)
	# the gate at the bottom of the sea
	if e.m == "seabed" and e.id in ["bellwire", "sharkletter"] and not G.flags.has("cable_power"): return false
	return true

func _open(room: String) -> bool:
	for r in Content.chain(room):
		var d = Content.by_id.get("to_" + r)
		if d == null or not G.cond(d.c): return false
		var l: String = d.get("b", d.to)
		if d.m == "city" and Content.locks.has(l) and G.cond(Content.locks[l][0]): return false
		if r == "farend" and not G.flags.has("cable_power"): return false
	return true

func _reach(a: Array) -> Array:
	return a.filter(func(e): return _there(e))

# ------------------------------------------------------------------ the sensible one

func _finish() -> void:
	var tried := {}
	var n := 0
	while n < LIMIT:
		n += 1
		var before := _print()
		var did := false
		for id in ["main"] + Content.case_ids:
			if Cases.state(id) != "open": continue
			var collecting: bool = Cases.is_col(id) and G.n(id) < Content.total(id)
			if collecting:
				var to := Cases.points(id)
				if not Cases.unclaimed(id) and (to.is_empty() or to[0].t != "bit" or not _there(to[0])): problem("the arrow does not lead to a missing piece", "%s -> %s" % [id, to.map(func(e): return e.id)])
				for e in Data.entities():
					if e.get("col", "") == id and _there(e):
						_use(e)
						did = true
				if did: break
				problem("collection cannot be completed", "%s %s of %s" % [id, G.n(id), Content.total(id)])
				continue
			var pts := Cases.points(id)
			var can := _reach(pts)
			if pts.is_empty(): problem("no arrow", "%s step %d (%s)" % [id, Cases.step(id), Cases.now(id)])
			elif can.is_empty(): problem("arrow to a place that is shut", "%s step %d -> %s" % [id, Cases.step(id), pts.map(func(e): return e.id)])
			if can.is_empty(): continue
			for e in can:
				for k in 10:
					var was := _print()
					_use(e)
					if _print() != was:
						did = true
						break
				if did: break
				if can.size() == 1: problem("arrow to somebody with nothing new", "%s step %d -> %s" % [id, Cases.step(id), e.id])
			if did: break
		if did: continue
		# nothing open moves: is there a case nobody has told us about?
		for id in Content.case_ids:
			if Cases.state(id) != "" and not Cases.unclaimed(id): continue
			for e in by_look.get(Content.cases[id].who, []) + (Data.entities() if tried.has(id) else []):
				if not e.t in ["npc", "obj"] or not _there(e): continue
				_use(e)
				if Cases.state(id) != "" and not Cases.unclaimed(id):
					did = true
					break
			if did: break
			tried[id] = true
		if did: continue
		if _print() == before: break
	var left := []
	for id in ["main"] + Content.case_ids:
		if Cases.state(id) != "closed":
			left.append(id)
			problem("CANNOT BE FINISHED", "%s %s step %d" % [id, Cases.state(id), Cases.step(id)])
	if left.is_empty(): totals.done += 1

func _print() -> String:
	var f := G.flags.keys().filter(func(k): return not k in ["won", "roll"])
	return "%d %d %s %s %s" % [G.step, f.size(), G.vars, G.clues.size(), G.items]

# ------------------------------------------------------------------ playing a script

func _use(e: Dictionary) -> void:
	totals.talks += 1
	where = e.id
	last.append("%s@%s" % [e.id, _step()])
	if last.size() > 5: last.pop_front()
	dead = false
	left = false
	depth = 0
	var before := G.snap()
	if e.m != "city" and not G.flags.has("been_" + e.m):
		G.flags["been_" + e.m] = true
		G.map = e.m
		_save()
	match e.t:
		"bit":
			if G.flags.has(e.id): return
			G.flags[e.id] = true
			G.vars[e.col] = G.n(e.col) + 1
			G.tokens += 3
		"enemy":
			G.flags["gone_" + e.id] = true
			G.earn(60 + G.party.trace.lv * 20)
			return
	if Content.blocks.has(e.s) and not Content.blocks[e.s].is_empty(): _play(Content.tree(e.s), e.s)
	if left:
		# a fight in the middle that was left: as if the talk had never been
		G.unsnap(before)
		_save()
		if G.snap().hash() != before.hash() and G.step != before.step: problem("the story moved in a talk that was called off", e.id)
	elif dead: _load()
	else:
		G.flags.erase("temp_near")
		if G.has_temp and G.step > Content.index_of("boardroom") and G.step < Content.index_of("latent"): problem("TEMP is here and should not be", e.id)
		_save()
	if spender and not sane: _waste()
	if G.tokens < 0: problem("negative tokens", e.id)
	G.vars = G.vars          # (kept as it is)

## Buys and uses up whatever there is.
func _waste() -> void:
	if G.tokens > 0 and rng.randf() < .2: G.tokens = 0
	for i in G.items.keys():
		if Data.HEALS.has(i) and rng.randf() < .3: G.items.erase(i)

func _play(b: Array, label: String) -> bool:
	depth += 1
	if depth > 60:
		problem("script runs in circles", label)
		depth -= 1
		return true
	for x in b:
		if dead: break
		var stop := false
		match x[0]:
			"say":
				said += 1
				var who: String = x[1]
				if who == "TEMP" and not G.has_temp and not G.flags.has("temp_near"):
					solo["%s: %s" % [label, x[2]]] = true
				else: heard[label + ": " + who + ": " + x[2]] = true
				if kills > 0 and rng.randf() < kills:
					dead = true
					totals.kills += 1
			"cmd": stop = _cmd(x[2], label)
			"if":
				for arm in x[1]:
					if arm[0] == "" or G.cond(arm[0]):
						stop = _play(arm[1], label)
						break
			"ask": stop = _ask(x, label)
			"clue": stop = _show(x, label)
		if stop:
			depth -= 1
			return true
	depth -= 1
	return false

func _ask(x: Array, label: String) -> bool:
	var used := {}
	for guard in 60:
		var arms: Array = x[2].filter(func(a): return G.cond(a[1]) and not used.has(a[4]))
		if arms.is_empty():
			problem("ran out of answers", label + " " + x[1])
			return false
		if not arms.any(func(a): return not a[2]) and arms.size() == 1 and sane and x[2].size() == 1: problem("only one answer, and it comes back", label + " " + x[1])
		var a: Array = arms[_choose(arms, label + x[1])]
		cov[a[4]] = true
		if _play(a[3], label): return true
		if dead or not a[2]: return false
		used[a[4]] = true
	return false

func _choose(arms: Array, key: String) -> int:
	if sane:
		# tries what has not been tried yet
		var best := 0
		for i in arms.size():
			if picked.get(arms[i][4], 0) < picked.get(arms[best][4], 0): best = i
		picked[arms[best][4]] = picked.get(arms[best][4], 0) + 1
		return best
	match answer:
		"first": return 0
		"last": return arms.size() - 1
		"shy": return arms.size() - 1 if rng.randf() < .8 else rng.randi() % arms.size()
		"same": return hash(key) % arms.size()
	return rng.randi() % arms.size()

func _show(x: Array, label: String) -> bool:
	for guard in 60:
		var ids: Array = G.clues.duplicate()
		ids.append("")
		var id: String = ids[rng.randi() % ids.size()]
		if sane:
			for a in x[2]:
				if not a[2]:
					for c in a[0].split(" "):
						if c in ids: id = c
		var arm = null
		for a in x[2]:
			if id in a[0].split(" ") or (a[0] == "else" and arm == null): arm = a
		if arm == null: return false
		if _play(arm[3], label): return true
		if dead or not arm[2] or id == "": return false
	return false

func _cmd(a: PackedStringArray, label: String) -> bool:
	match a[0]:
		"end": return true
		"run": return _play(Content.tree(a[1]), a[1])
		"set": G.flags[a[1]] = true
		"clr": G.flags.erase(a[1])
		"next":
			if a.size() > 1 and G.step + 1 != Content.index_of(a[1]): problem("the story would jump", "%s from %s to %s" % [label, _step(), a[1]])
			else:
				G.step += 1
				_save()
		"add": G.vars[a[1]] = G.n(a[1]) + int(a[2])
		"puzzle":
			G.flags.erase("won")
			if rng.randf() < luck: G.flags["won"] = true
		"timer": G.flags[a[1]] = true
		"xp": G.earn(int(int(a[1]) * G.pace()))
		"upgrade": G.upgrade(a[1])
		"part": G.has_temp = false
		"clue": if not G.clues.has(a[1]): G.clues.append(a[1])
		"give":
			if int(a[2]) < 0 and G.count(a[1]) == 0: problem("gives away what is not there", "%s %s" % [label, a[1]])
			G.add_item(a[1], int(a[2]))
		"gear": if not G.flag_gear.has(a[1]): G.flag_gear.append(a[1])
		"learn": G.flags["m_" + a[1]] = true
		"friend": G.flags["f_" + a[1]] = true
		"tokens": G.tokens = maxi(0, G.tokens + int(a[1]))
		"save": _save()
		"join":
			G.has_temp = true
			G.flags.erase("temp_near")
			G.level_with()
		"battle":
			if a.size() > 2: G.flags[a[2]] = true
			if kills > 0 and rng.randf() < kills * 3: dead = true
			elif not sane and rng.randf() < .3:
				dead = true
				left = true
				totals.left = totals.get("left", 0) + 1
		"warp":
			G.map = a[1]
			_save()
		"roll":
			G.flags.erase("roll")
			if rng.randi() % 100 < int(a[1]): G.flags["roll"] = true
	return dead

# ------------------------------------------------------------------ the save, as it would be on the phone

func _save() -> void:
	saved = {"step": G.step, "vars": G.vars.duplicate(), "flags": G.flags.duplicate(), "items": G.items.duplicate(), "clues": G.clues.duplicate(), "flag_gear": G.flag_gear.duplicate(), "tokens": G.tokens, "party": G.party.duplicate(true), "has_temp": G.has_temp, "map": G.map}

func _load() -> void:
	for k in saved: G.set(k, saved[k].duplicate(true) if saved[k] is Dictionary or saved[k] is Array else saved[k])
	Content.mend(G.flags)
