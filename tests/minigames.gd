extends Node
## Five kinds of player at every minigame, by touch:  minigames.tscn -- SEED [part/of] [only one board or kind, or all] [hints]
##   puzzler   likes these things, sees far ahead          careful   slow, thinks first, seldom wrong
##   casual    plays on the sofa, tries things             hurried   taps first, misses, hardly reads
##   beginner  never saw the like of it, short memory, tries what looks best right now
## Without "hints" they never take help; with it they ask for one now and then once they are tired of a board.
## Nobody lets TEMP do it. Prints one line per game: ROW board | kind | player | seconds | slips | taps | done | hints
## The seconds are thinking and tapping time as set in WHO, not the clock.

const WHO := {
	"puzzler":  {"think": 1.0, "miss": .005, "wrong": .02, "deep": 9, "span": 8.0, "paths": 40},
	"careful":  {"think": 1.8, "miss": .01, "wrong": .04, "deep": 4, "span": 6.5, "paths": 12},
	"casual":   {"think": 1.2, "miss": .03, "wrong": .10, "deep": 2, "span": 6.0, "paths": 5},
	"hurried":  {"think": .6, "miss": .08, "wrong": .20, "deep": 1, "span": 5.0, "paths": 2},
	"beginner": {"think": 2.0, "miss": .04, "wrong": .25, "deep": 1, "span": 4.5, "paths": 2},
}
const PATIENCE := 420.0

var M
var z: Puzzle
var w := {}                 # who is playing
var mem := {}               # what they remember of this board
var rng := RandomNumberGenerator.new()
var spent := 0.0
var taps := 0
var idle := 0
var ask := false            # may they ask for hints
var hints := 0

func _ready() -> void:
	G.testing = true
	var a := OS.get_cmdline_user_args()
	var seed_ := int(a[0]) if a.size() > 0 else 1
	var part: Array = [0, 1]
	if a.size() > 1: part = [int(a[1].get_slice("/", 0)), int(a[1].get_slice("/", 1))]
	ask = "hints" in a
	M = load("res://main.tscn").instantiate()
	add_child(M)
	await get_tree().process_frame
	G.reset()
	M.set_meta("look", true)
	M.screens.visible = false
	M.process_mode = Node.PROCESS_MODE_DISABLED
	Puzzle.read()
	var ids := Puzzle.all.keys()
	var bad := 0
	var n := 0
	for i in ids.size():
		if i % part[1] != part[0] or a.size() > 2 and not a[2] in ["all", ids[i], Puzzle.all[ids[i]].kind]: continue
		for who in WHO:
			rng.seed = hash("%s %s %d" % [ids[i], who, seed_])
			var r: Array = await _play(ids[i], who)
			n += 1
			if not r[3]: bad += 1
			print("ROW %s | %s | %s | %d | %d | %d | %s | %d" % [ids[i], z.kind, who, r[0], r[1], r[2], "done" if r[3] else "stuck", hints])
			z.queue_free()
			await get_tree().process_frame
	print("MINIGAMES %d games, %d not finished" % [n, bad])
	get_tree().quit(1 if bad else 0)

func _play(id: String, who: String) -> Array:
	w = WHO[who]
	mem = {}
	spent = 0
	taps = 0
	idle = 0
	hints = 0
	z = Puzzle.new()
	var layer := CanvasLayer.new()
	layer.layer = 50
	add_child(layer)
	layer.add_child(z)
	z.start(id, [])
	z.set_process(false)
	await _pass(1.0)
	# reading what to do, and the board
	await _pass(w.think * 2)
	while z.over <= 0 and spent < PATIENCE:
		var what: Array = []
		if not z.glow.is_empty() and rng.randf() > w.miss:
			var g: Array = z.glow
			await _pass(.8)
			for h in g:
				# a hint can name two things, one after the other
				if z.over <= 0: await _tap(h[0], h[1])
			mem.erase("path")
			mem.go = -1
			continue
		if ask and spent > (60 if hints == 0 else mem.get("asked", 0) + {"graph": 0, "bits": 0, "lights": 0, "echo": 45}.get(z.kind, 8)) and z.hits.any(func(h): return h[1].is_valid() and h[1].get_method() == "hint"):
			hints += 1
			mem.asked = spent
			if z.kind == "sort": mem.erase("want")
			await _tap("hint", null)
			continue
		what = call("_do_" + z.kind)
		if what.is_empty():
			await _pass(.25)
			continue
		if what[0] == "think":
			await _pass(what[1])
			continue
		await _pass(what[2] if what.size() > 2 else w.think)
		await _tap(what[0], what[1])
	layer.tree_exited.connect(func(): pass)
	return [spent, z.slips, taps, z.over > 0]

func _pass(s: float) -> void:
	spent += s
	var k := s
	while k > 0 and z.over <= 0:
		z._process(minf(k, .1))
		k -= .1
	await get_tree().process_frame
	await get_tree().process_frame

## By finger, on what the board has drawn: sometimes it lands on the thing beside it.
func _tap(m: String, arg) -> void:
	var same := []
	var it = null
	for h in z.hits:
		if not h[1].is_valid(): continue
		if str(h[1].get_method()) == m:
			same.append(h[0])
			if arg == null or h[1].get_bound_arguments() == [arg]: it = h[0]
	if it == null:
		idle += 1
		if idle > 20:
			print("BUG %s: nothing to tap for %s %s" % [z.id, m, arg])
			spent = PATIENCE
		return
	idle = 0
	taps += 1
	var p: Vector2 = it.get_center()
	if rng.randf() < w.miss and same.size() > 1 and m != "leave":
		same.sort_custom(func(a, b): return a.get_center().distance_to(p) < b.get_center().distance_to(p))
		p = same[1].get_center()
	var v := z.view()
	if not Rect2(Vector2.ZERO, v).has_point(p): print("BUG %s: %s %s is off the screen" % [z.id, m, arg])
	for on in [true, false]:
		var e := InputEventScreenTouch.new()
		e.pressed = on
		e.position = p
		z.get_viewport().push_input(e, true)
	await _pass(.3)

func _again() -> Array:
	return ["_again", null]

func _any(a: Array):
	return a[rng.randi() % a.size()]

# ---- one way of thinking for each kind of board

## Pieces are looked at one after the other from the edge in; a wrong turn is noticed on the next round.
func _do_route() -> Array:
	if not mem.has("sol"):
		mem.sol = _route_solution()
		mem.left = []
	if mem.left.is_empty():
		mem.left = z.s.g.keys().filter(func(c): return z.s.g[c] != mem.sol[c])
		if mem.left.is_empty(): return []
		mem.left.sort_custom(func(a, b): return a.y > b.y or a.y == b.y and a.x < b.x)
	var c: Vector2i = mem.left[0]
	if z.s.g[c] == mem.sol[c]:
		mem.left.pop_front()
		return ["think", w.think * .3]
	if not mem.get("on", null) == c:
		mem.on = c
		if rng.randf() < w.wrong * 2:
			mem.left.pop_front()                 # left as it is for now
			if rng.randf() < .5: return ["_rot", c]
			return ["think", w.think]
		return ["think", w.think]
	return ["_rot", c, .1]

func _route_solution() -> Dictionary:
	var can := {}
	for c in z.s.g:
		var l := []
		var m: int = z.s.g[c]
		for i in 4:
			if not m in l: l.append(m)
			m = Puzzle._turn(m)
		can[c] = l
	var out := _route_try(can)
	if out.is_empty(): print("BUG %s has no solution" % z.id)
	return out

func _route_try(can: Dictionary) -> Dictionary:
	var again := true
	while again:
		again = false
		for c in can:
			var keep: Array = can[c].filter(func(m):
				for d in 4:
					var e: Vector2i = c + Puzzle.DIRS[d]
					var on: bool = m & 1 << d
					if not can.has(e):
						if on: return false
					elif not can[e].any(func(o): return bool(o & 1 << (d + 2) % 4) == on): return false
				return true)
			if keep.is_empty(): return {}
			if keep.size() < can[c].size():
				can[c] = keep
				again = true
	for c in can:
		if can[c].size() > 1:
			for m in can[c]:
				var k := can.duplicate(true)
				k[c] = [m]
				var r := _route_try(k)
				if not r.is_empty(): return r
			return {}
	var g := {}
	for c in can: g[c] = can[c][0]
	var old: Dictionary = z.s.g
	z.s.g = g
	var ok: bool = z._live().size() == g.size()
	z.s.g = old
	return g if ok else {}

func _lamps() -> int:
	var b := 0
	for i in z.s.n * z.s.n:
		if not z.s.on[i]: b |= 1 << i
	return b

func _lamp_mask(i: int) -> int:
	var b := 0
	var c := Vector2i(i % z.s.n, i / z.s.n)
	for d in Puzzle.DIRS + [Vector2i.ZERO]:
		var e: Vector2i = c + d
		if Rect2i(0, 0, z.s.n, z.s.n).has_point(e): b |= 1 << e.y * z.s.n + e.x
	return b

static func _bits(b: int) -> int:
	var k := 0
	while b:
		b &= b - 1
		k += 1
	return k

## The fewest switches that light everything (chasing the first row through the board).
func _lamp_best(b: int) -> Array:
	var n: int = z.s.n
	var best = null
	for first in 1 << n:
		var x := b
		var l := []
		for i in n:
			if first >> i & 1:
				l.append(i)
				x ^= _lamp_mask(i)
		for i in range(n, n * n):
			if x >> (i - n) & 1:
				l.append(i)
				x ^= _lamp_mask(i)
		if x == 0 and (best == null or l.size() < best.size()): best = l
	return best if best != null else []

func _do_lights() -> Array:
	var b := _lamps()
	var best := _lamp_best(b)
	if best.size() <= w.deep:
		if rng.randf() > w.wrong: return ["_press", best[0], w.think * (1 + best.size() * .5)]
	mem.n = mem.get("n", 0) + 1
	if mem.n > 14:
		mem.n = 0
		return _again()
	var l := []
	for i in z.s.n * z.s.n:
		if i != mem.get("last", -1): l.append([_bits(b ^ _lamp_mask(i)) + rng.randf() * 1.5, i])
	l.sort()
	mem.last = l[0][1]
	return ["_press", l[0][1]]

func _do_bits() -> Array:
	if z.s.left <= 0:
		# back a few, or all the way
		mem.back = 1 + rng.randi() % 4 if rng.randf() < .5 else 99
	if mem.get("back", 0) > 0 and not z.past.is_empty():
		mem.back -= 1
		return ["_undo", null, .2]
	mem.back = 0
	# everything within reach of the eye; otherwise whatever comes nearer
	var best = null
	var seen := {z.s.v: ""}
	var q := [[z.s.v, null, 0]]
	var far := mini(z.s.left, 12 if w.deep > 8 else w.deep)
	while not q.is_empty() and best == null:
		var x: Array = q.pop_front()
		if x[2] >= far: continue
		for o in z.s.ops:
			var v := Puzzle.op(x[0], o)
			if seen.has(v): continue
			seen[v] = o
			var f = x[1] if x[1] != null else o
			if v == z.s.to:
				best = f
				break
			q.append([v, f, x[2] + 1])
	if best != null and rng.randf() > w.wrong: return ["_op", best]
	var l := []
	for o in z.s.ops:
		var v := Puzzle.op(z.s.v, o)
		if mem.has("%d %d" % [v, z.s.left]) and rng.randf() < .8: continue       # that one led nowhere
		# by the lamps, or by the number
		var d: float = _bits(v ^ z.s.to) if w.deep > 1 else absf(v - z.s.to) / 12.0
		l.append([d + rng.randf() * 2.5, o, v])
	if l.is_empty(): return ["_op", _any(z.s.ops)]
	l.sort()
	mem["%d %d" % [l[0][2], z.s.left]] = true
	if l.size() == 1 and mem.size() > 30: mem = {"back": 0}         # all tried and forgotten again
	return ["_op", l[0][1]]

func _do_stack() -> Array:
	var c: Array = z.s.c
	var cap: int = z.ints("cap", "5")[0]
	if z.s.pick >= 0:
		var to: int = mem.get("to", -1)
		if to < 0 or c[to].size() >= cap or to == z.s.pick:
			to = _any(range(c.size()).filter(func(i): return c[i].size() < cap or i == z.s.pick))
		return ["_col", to, .4]
	var mv := []
	if w.deep > 2:
		mv = _stack_best(c, z.s.next, cap, 60000 if w.deep > 8 else 4000)
	if mv.is_empty() or rng.randf() < w.wrong * .5:
		# dig for the next one, and put what is on top wherever it does least harm
		var from := 0
		for i in c.size():
			if c[i].has(z.s.next): from = i
		var l := []
		for i in c.size():
			if i == from or c[i].size() >= cap: continue
			var harm: float = rng.randf() * (4 if w.deep < 2 else 1.5)
			for k in c[i]:
				if k < c[from][-1]: harm += 1
			l.append([harm, i])
		if l.is_empty(): mv = [_any(range(c.size()).filter(func(i): return not c[i].is_empty())), 0]
		else:
			l.sort()
			mv = [from, l[0][1]]
	mem.to = mv[1]
	return ["_col", mv[0]]

func _stack_best(c: Array, next: int, cap: int, most: int) -> Array:
	var q := [[c.duplicate(true), next, []]]
	var seen := {}
	var k := 0
	while k < q.size() and k < most:
		var x: Array = q[k]
		k += 1
		for i in c.size():
			if x[0][i].is_empty(): continue
			for j in c.size():
				if i == j or x[0][j].size() >= cap: continue
				var d: Array = x[0].duplicate(true)
				d[j].append(d[i].pop_back())
				var n: int = x[1]
				var again := true
				while again:
					again = false
					for l in d:
						if not l.is_empty() and l[-1] == n:
							l.pop_back()
							n += 1
							again = true
				var f: Array = x[2] if not x[2].is_empty() else [i, j]
				if n > z.s.n: return f
				var key := str(d)
				if seen.has(key): continue
				seen[key] = true
				q.append([d, n, f])
	return []

func _do_echo() -> Array:
	if z.s.show > 0 or z.s.i < z.s.round: return []
	if z.s.at == 0 and mem.get("round", []) != [z.s.round, z.slips]:
		mem.round = [z.s.round, z.slips]
		mem.tries = mem.get("tries", 0) + 1
		# the start has been heard often by now, so it sticks better; hearing the same again helps as well
		var more: float = z.s.round - w.span - 1.5 - mem.get("lost", 0) * .4
		mem.slip = rng.randi() % int(z.s.round) if rng.randf() < 1 / (1 + exp(-more * 1.4)) else -1
		if mem.slip >= 0: mem.lost = mem.get("lost", 0) + 1
	var k: int = z.s.seq[z.s.at]
	if z.s.at == mem.get("slip", -1): k = (k + 1) % int(z.s.keys)
	return ["_key", k, .3]

func _do_pack() -> Array:
	var free := range(z.s.size.size()).filter(func(i): return not z.s.in.has(i))
	var room := func(b): return z.s.bins[b] - z._used(b)
	if z.s.pick >= 0:
		var l := range(z.s.bins.size()).filter(func(b): return room.call(b) >= z.s.size[z.s.pick])
		if l.is_empty():
			# no room for this one: take out something as big or bigger, or start again
			mem.stuck = mem.get("stuck", 0) + 1
			if mem.stuck % 4 == 0: return _again()
			return ["_out", _any(z.s.in.keys())]
		if w.deep > 2 or rng.randf() < .5:
			# where it fits exactly, or else where the rest can still work out
			for b in l:
				if room.call(b) == z.s.size[z.s.pick]: return ["_bin", b, .5]
			if w.deep > 2:
				for b in l:
					var r := range(z.s.bins.size()).map(func(x): return room.call(x) - (z.s.size[z.s.pick] if x == b else 0))
					if _fits(free.filter(func(i): return i != z.s.pick).map(func(i): return z.s.size[i]), r) and rng.randf() > w.wrong: return ["_bin", b, .8]
		return ["_bin", _any(l), .5]
	if free.is_empty(): return []
	if w.deep > 1: free.sort_custom(func(a, b): return z.s.size[a] > z.s.size[b])
	var f: int = free[0] if w.deep > 1 else _any(free)
	return ["_take", f]

func _fits(l: Array, r: Array) -> bool:
	if l.is_empty(): return true
	var x: int = l.max()
	var k := l.duplicate()
	k.erase(x)
	for b in r.size():
		if r[b] >= x:
			var q := r.duplicate()
			q[b] -= x
			if _fits(k, q): return true
	return false

func _do_graph() -> Array:
	if z.s.path.size() == 1 and (mem.get("path", []).is_empty() or mem.get("go", -1) != z.slips):
		mem.go = z.slips
		mem.seen = z.slips
		# add up as many ways as they have the patience for, and take the cheapest that has not failed yet
		var l := []
		for i in w.paths:
			var at := 0
			var path := [0]
			var cost := 0
			while at != z.s.pt.size() - 1 and path.size() < 9:
				var o := range(z.s.pt.size()).filter(func(j): return not j in path and z._edge(at, j) > 0 and (z.s.pt[j].y < z.s.pt[at].y + .12))
				if o.is_empty(): break
				# cheap links draw the eye
				o.sort_custom(func(a, b): return z._edge(at, a) < z._edge(at, b))
				var k: int = o[0] if rng.randf() < .55 else _any(o)
				cost += z._edge(at, k)
				at = k
				path.append(k)
			if at == z.s.pt.size() - 1: l.append([cost + (100 if mem.has(str(path)) else 0) + rng.randf() * w.wrong * 6, path])
		if l.is_empty():
			mem.go = -1
			return ["think", w.think]
		l.sort()
		mem.path = l[0][1]
		mem[str(mem.path)] = true
		return ["think", w.think * mini(w.paths, 14) * .8]
	return _graph_go()

func _graph_go() -> Array:
	if not mem.has("path") or z.slips > mem.get("seen", 0):
		# too dear: start the adding up again from the beginning
		mem.seen = z.slips
		mem.path = []
	if mem.path.is_empty() and not z.past.is_empty(): return ["_undo", null, .4]
	var i: int = z.s.path.size()
	if i < mem.path.size() and mem.path[i - 1] == z.s.at: return ["_hop", mem.path[i], .4]
	var o := range(z.s.pt.size()).filter(func(j): return z._edge(z.s.at, j) > 0)
	return ["_hop", _any(o)]

func _do_grep() -> Array:
	if not mem.has("look"):
		mem.look = range(z.s.a.size())
		mem.no = {}
	if mem.look.is_empty():
		mem.look = range(z.s.a.size()).filter(func(i): return not z.s.got.has(i) and not mem.no.has(i))
	var i: int = mem.look.pop_front()
	var fits: bool = z.s.a[i][1]
	if rng.randf() < w.wrong: fits = not fits
	if z.s.got.has(i) or not fits: return ["think", w.think * .8]
	if not z.s.a[i][1]: mem.no[i] = true
	return ["_line", i]

func _do_rules() -> Array:
	if z.s.fx > 0 or z.s.i >= z.s.a.size(): return []
	var yes: bool = z.s.a[z.s.i][1]
	return ["_judge", yes if rng.randf() > w.wrong else not yes, w.think * 1.5]

func _do_sort() -> Array:
	var n: int = z.s.a.size()
	if z.s.pick >= 0: return ["_swap", mem.to, .4]
	if not mem.has("want"):
		# what they believe the order is
		mem.want = range(n)
		for i in n - 1:
			if rng.randf() < w.wrong * 1.5: _flip(mem.want, i, i + 1)
	for i in n:
		if z.s.a[i] != mem.want[i]:
			mem.to = z.s.a.find(mem.want[i])
			return ["_swap", i, w.think * 1.5]
	# all as they think it should be, and nothing happened: change their mind about two of them
	var ok := range(n).filter(func(i): return z.s.a[i] == i).size()
	if z.has_method("_placed") and z._placed() >= 0:
		if mem.has("was") and ok < mem.was[0]: mem.want = mem.was[1].duplicate()
		else: mem.was = [ok, mem.want.duplicate()]
	var i := rng.randi() % (n - 1)
	_flip(mem.want, i, i + 1 if rng.randf() < .8 else rng.randi() % n)
	return ["think", w.think * 2]

func _flip(a: Array, i: int, j: int) -> void:
	var x = a[i]
	a[i] = a[j]
	a[j] = x
