class_name Puzzle
extends Ui
## Things to work out. data/puzzles.txt has them all:
##   @puzzle id | kind | Title | what to do, in one line
##   key: value            size: 5 5 / seed: 3 / start: 12 ...
##   + line    - line      right and wrong ones (grep, rules, diff), or the things to put in order (sort)
## Anybody can leave. Once it has gone wrong a couple of times, or taken a while, there is a hint: the next thing to tap
## lights up. A bit later TEMP offers to do it. tests/minigames.tscn has five kinds of player at every board.

signal done(ok: bool)

static var all := {}

var id := ""
var p := {}
var kind := ""
var s := {}                 # the state of the board
var slips := 0
var time := 0.0
var over := 0.0             # counts down after it is solved
var msg := ""
var msg_t := 0.0
var rng := RandomNumberGenerator.new()
var past := []              # boards to go back to, where a step can be taken back
var glow := []              # what the hint points at: [method, argument] of things to tap

const BACK := ["bits", "graph", "stack"]
const HOW := {
	"route": "tap a piece to turn it", "lights": "a tap flips a lamp and the ones beside it", "bits": "every button changes your number",
	"stack": "tap a stack to lift its top one, then where to put it", "pack": "tap a number, then the row it goes in",
	"graph": "you are at the bright ring: tap the next stop"}

const OK := Color("62e08a")
const BAD := Color("ff6070")
const COL := Color("4fe0e6")

static func read() -> void:
	if not all.is_empty():
		return
	var cur := {}
	for raw in FileAccess.get_file_as_string("res://data/puzzles.txt").split("\n"):
		var l := raw.rstrip("\r ")
		if l.strip_edges() == "" or l.begins_with("#"):
			continue
		if l.begins_with("@puzzle "):
			var q := Array(l.substr(8).split("|")).map(func(x): return x.strip_edges())
			cur = {"kind": q[1], "title": q[2], "rule": q[3], "yes": [], "no": [], "rows": []}
			all[q[0]] = cur
		elif l.begins_with("+ "):
			cur.yes.append(l.substr(2))
			cur.rows.append([l.substr(2), true])
		elif l.begins_with("- "):
			cur.no.append(l.substr(2))
			cur.rows.append([l.substr(2), false])
		else:
			cur[l.get_slice(":", 0).strip_edges()] = l.substr(l.find(":") + 1).strip_edges()

func start(which: String, _args: Array) -> void:
	read()
	id = which
	if not all.has(id):
		push_error("no puzzle " + id)
		done.emit.call_deferred(true)
		return
	p = all[id]
	kind = p.kind
	setup()
	if G.testing and not G.main.has_meta("look"):
		done.emit.call_deferred(true)

func setup() -> void:
	rng.seed = int(p.get("seed", hash(id)))
	s = {}
	past = []
	glow = []
	call("_new_" + kind)

func ints(k: String, def: String) -> Array:
	return Array(str(p.get(k, def)).split(" ", false)).map(func(x): return int(x))

func win() -> void:
	if over > 0:
		return
	over = 1.3
	Snd.play("quest", -2)

func slip(why := "") -> void:
	slips += 1
	say(why if why != "" else "Not that.")
	Snd.play("whiff", -6)

func say(t_: String) -> void:
	msg = t_
	msg_t = 2.6

func _process(dt: float) -> void:
	super(dt)
	time += dt
	msg_t = maxf(0, msg_t - dt)
	if has_method("_tick_" + kind):
		call("_tick_" + kind, dt)
	if over > 0:
		over -= dt
		if over <= 0:
			over = 0
			set_process(false)
			done.emit(true)

func leave(ok: bool) -> void:
	if over > 0:
		return
	set_process(false)
	done.emit(ok)

func _draw() -> void:
	begin()
	var v := view()
	draw_rect(Rect2(Vector2.ZERO, v), Color(.008, .014, .026, .96))
	Art.halo(self, Vector2(v.x / 2, v.y * .45), v.x * .8, Color(COL, .06))
	var y := top() + 54
	Art.text(self, G.disp, Vector2(v.x / 2, y), p.title, fit(G.disp, p.title, 40, v.x - 40), COL.lerp(Color.WHITE, .4), 1)
	y += 12 + cpara(y + 14, p.rule, v.x - 70, 21, Color(1, 1, 1, .8))
	var foot := v.y - bot() - 86
	var half := (v.x - 52) / 2
	btn(Rect2(20, foot, half, 72), "Leave it", leave.bind(false), Color("90a0b8"), 22, over <= 0)
	btn(Rect2(32 + half, foot, half, 72), "Start over", _again, COL, 22, over <= 0)
	# a second row for whatever helps; its place is kept free, so nothing jumps when it comes
	var row := foot - 64
	if over <= 0:
		var l := []
		if kind in BACK: l.append(["Take one back", _undo, COL, not past.is_empty()])
		if slips >= 2 or time > 40: l.append(["Hint", hint, Art.AMBER, true])
		if slips >= 4 or time > 75: l.append(["Let TEMP do it" if G.has_temp else "Brute force it", leave.bind(true), Color("90a0b8"), true])
		var w := (v.x - 40 - 12 * (l.size() - 1)) / maxi(1, l.size())
		for i in l.size():
			btn(Rect2(20 + i * (w + 12), row, w, 54), l[i][0], l[i][1], l[i][2], 19, l[i][3])
	var box := Rect2(20, y + 34, v.x - 40, row - y - 34 - 40)
	call("_draw_" + kind, box)
	for g in glow:
		for h in hits:
			if h[1].is_valid() and h[1].get_method() == g[0] and (g[1] == null or h[1].get_bound_arguments() == [g[1]]):
				draw_rect(h[0].grow(3 + 3 * sin(t * 6)), Art.AMBER, false, 5)
	if over > 0:
		Art.text(self, G.disp, Vector2(v.x / 2, row + 40), "exit 0", 44, OK, 1)
		draw_rect(Rect2(Vector2(6, 6), v - Vector2(12, 12)), Color(OK, minf(1, over)), false, 6)
	elif msg_t > 0:
		Art.text(self, G.bold, Vector2(v.x / 2, row - 14), msg, fit(G.bold, msg, 24, v.x - 60), Art.AMBER, 1)
	elif HOW.has(kind):
		Art.text(self, G.font, Vector2(v.x / 2, row - 14), HOW[kind], 18, Color(1, 1, 1, .5), 1)

func _keep() -> void:
	past.append(s.duplicate(true))

func _undo() -> void:
	if past.is_empty(): return
	s = past.pop_back()
	Snd.play("tick", -4, .8)

## A step that turns out not to have been possible: the board as it was, and a word about it.
func _step_back(why: String) -> void:
	s = past.pop_back()
	slip(why)

func tap(p_: Vector2) -> void:
	var was := glow
	glow = []
	super(p_)
	# a piece of pipe may take more than one turn
	if kind == "route" and over <= 0 and glow.is_empty() and not was.is_empty() and s.g[was[0][1]] != s.sol[was[0][1]]: glow = was

func hint() -> void:
	glow = call("_hint_" + kind)
	if glow == [["_undo", null]]: say("Not from here. Take one back.")

func _again() -> void:
	slips += 1
	setup()

func tapped(cb: Callable) -> Callable:
	return cb if over <= 0 else Callable()

# ------------------------------------------------------------------ route: turn the pieces until everything is connected

const DIRS := [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

func _new_route() -> void:
	var sz := ints("size", "5 6")
	var w: int = sz[0]
	var h: int = sz[1]
	# a random tree over the whole board, then every piece gets a random turn
	var links := {}
	var seen := {Vector2i(w / 2, h - 1): true}
	var open := [Vector2i(w / 2, h - 1)]
	while seen.size() < w * h:
		var a: Vector2i = open[rng.randi() % open.size()] if rng.randf() < .35 else open[-1]
		var ds := range(4).filter(func(d): return Rect2i(0, 0, w, h).has_point(a + DIRS[d]) and not seen.has(a + DIRS[d]))
		if ds.is_empty():
			open.erase(a)
			continue
		var d: int = ds[rng.randi() % ds.size()]
		var b: Vector2i = a + DIRS[d]
		seen[b] = true
		open.append(b)
		links[a] = links.get(a, 0) | 1 << d
		links[b] = links.get(b, 0) | 1 << (d + 2) % 4
	s = {"w": w, "h": h, "g": {}, "ang": {}}
	for c in links:
		var n := rng.randi_range(1, 3)
		var m: int = links[c]
		for i in n: m = _turn(m)
		s.g[c] = m
		s.ang[c] = 0.0
	s.sol = links
	s.sinks = links.keys().filter(func(c): return links[c] in [1, 2, 4, 8] and c != Vector2i(w / 2, h - 1))

static func _turn(m: int) -> int:
	return (m << 1 | m >> 3) & 15

func _live() -> Dictionary:
	var a := Vector2i(s.w / 2, s.h - 1)
	var on := {a: true}
	var q := [a]
	while not q.is_empty():
		var c: Vector2i = q.pop_back()
		for d in 4:
			var e: Vector2i = c + DIRS[d]
			if s.g[c] & 1 << d and s.g.has(e) and s.g[e] & 1 << (d + 2) % 4 and not on.has(e):
				on[e] = true
				q.append(e)
	return on

func _rot(c: Vector2i) -> void:
	s.g[c] = _turn(s.g[c])
	s.ang[c] = -PI / 2
	Snd.play("tick", -4)
	if _live().size() == s.g.size():
		win()

func _hint_route() -> Array:
	var on := _live()
	var l: Array = s.g.keys().filter(func(c): return s.g[c] != s.sol[c])
	l.sort_custom(func(a, b): return on.has(a) and not on.has(b) or on.has(a) == on.has(b) and a.y > b.y)
	return [["_rot", l[0]]] if not l.is_empty() else []

func _tick_route(dt: float) -> void:
	for c in s.ang:
		s.ang[c] = move_toward(s.ang[c], 0, dt * 12)

func _draw_route(b: Rect2) -> void:
	var z: float = minf(b.size.x / s.w, b.size.y / s.h)
	var o := b.position + (b.size - Vector2(s.w, s.h) * z) / 2
	var on := _live()
	for c in s.g:
		var r := Rect2(o + Vector2(c) * z, Vector2(z, z)).grow(-2)
		var col: Color = COL if on.has(c) else Color("50627e")
		draw_rect(r, Color(col, .07))
		draw_rect(r, Color(col, .18), false, 1)
		draw_set_transform(r.get_center(), s.ang[c])
		for d in 4:
			if s.g[c] & 1 << d:
				draw_line(Vector2.ZERO, Vector2(DIRS[d]) * z * .48, Color(col, .3), z * .22)
				draw_line(Vector2.ZERO, Vector2(DIRS[d]) * z * .48, col, z * .10)
		draw_circle(Vector2.ZERO, z * .07, col)
		draw_set_transform(Vector2.ZERO)
		if c == Vector2i(s.w / 2, s.h - 1):
			draw_circle(r.get_center(), z * .24, OK)
		elif c in s.sinks:
			draw_circle(r.get_center(), z * .2, Color(.03, .04, .07))
			draw_arc(r.get_center(), z * .2, 0, TAU, 24, OK if on.has(c) else Color("ff944d"), 4, true)
		hit(r, tapped(_rot.bind(c)))

# ------------------------------------------------------------------ lights: each switch flips its neighbours too

func _new_lights() -> void:
	var n: int = ints("size", "4")[0]
	s = {"n": n, "on": {}}
	for i in n * n: s.on[i] = true
	var picks := {}
	while picks.size() < ints("moves", "5")[0]:
		picks[rng.randi() % (n * n)] = true
	for i in picks: _flip(i)

func _flip(i: int) -> void:
	var c := Vector2i(i % s.n, i / s.n)
	for d in DIRS + [Vector2i.ZERO]:
		var e: Vector2i = c + d
		if Rect2i(0, 0, s.n, s.n).has_point(e):
			s.on[e.y * s.n + e.x] = not s.on[e.y * s.n + e.x]

func _press(i: int) -> void:
	_flip(i)
	Snd.play("tick", -4, 1.0 + .03 * i)
	if s.on.values().all(func(x): return x): win()

## The fewest switches that light everything: try each way to press the first row, the rest follows from it.
func _hint_lights() -> Array:
	var n: int = s.n
	var was: Dictionary = s.on.duplicate()
	var best = null
	for first in 1 << n:
		var l := []
		s.on = was.duplicate()
		for i in n * n:
			if first >> i & 1 if i < n else not s.on[i - n]:
				_flip(i)
				l.append(i)
		if s.on.values().all(func(x): return x) and (best == null or l.size() < best.size()): best = l
	s.on = was
	return [["_press", best[0]]] if best else []

func _draw_lights(b: Rect2) -> void:
	var z: float = minf(b.size.x, b.size.y) / s.n
	var o := b.position + (b.size - Vector2(s.n, s.n) * z) / 2
	for i in s.n * s.n:
		var r := Rect2(o + Vector2(i % s.n, i / s.n) * z, Vector2(z, z)).grow(-7)
		var on: bool = s.on[i]
		if on: Art.halo(self, r.get_center(), z * .8, Color(Art.AMBER, .35))
		btn(r, "", tapped(_press.bind(i)), Art.AMBER if on else Color("3a4660"))
		draw_circle(r.get_center(), z * .2, Art.AMBER if on else Color(.1, .13, .2))

# ------------------------------------------------------------------ sort: put them in order, two at a time

func _new_sort() -> void:
	var a := range(p.yes.size())
	while a == range(p.yes.size()) or a[0] == 0:
		for i in range(a.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var x = a[i]
			a[i] = a[j]
			a[j] = x
	s = {"a": a, "pick": -1, "swaps": 0}

func _swap(i: int) -> void:
	if s.pick < 0:
		s.pick = i
		return
	if s.pick != i:
		var x = s.a[i]
		s.a[i] = s.a[s.pick]
		s.a[s.pick] = x
		s.swaps += 1
		Snd.play("tick", -4)
		if s.a == range(s.a.size()):
			win()
	s.pick = -1

## How many are where they belong. Only once there have been enough swaps to have done it.
func _placed() -> int:
	if s.swaps < s.a.size() - 1: return -1
	return range(s.a.size()).filter(func(i): return s.a[i] == i).size()

func _hint_sort() -> Array:
	s.pick = -1
	for i in s.a.size():
		if s.a[i] != i: return [["_swap", i], ["_swap", s.a.find(i)]]
	return []

func _draw_sort(b: Rect2) -> void:
	var n: int = s.a.size()
	if _placed() >= 0:
		Art.text(self, G.bold, Vector2(b.get_center().x, b.position.y + 14), "%d of %d in the right place" % [_placed(), n], 22, Art.AMBER, 1)
		b = b.grow_individual(0, -30, 0, 0)
	var h := minf(104, b.size.y / n)
	var y := b.position.y + (b.size.y - h * n) / 2
	for i in n:
		var r := Rect2(b.position.x, y + i * h, b.size.x, h - 10)
		var c := Art.AMBER if s.pick == i else COL
		btn(r, "", tapped(_swap.bind(i)), c)
		var txt: String = p.yes[s.a[i]]
		var fs := 21
		var th := G.font.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 90, fs).y
		Art.text(self, G.disp, r.position + Vector2(18, r.size.y / 2 + 10), str(i + 1), 28, Color(c, .8))
		para(Vector2(r.position.x + 62, r.get_center().y - th / 2 - 4), txt, r.size.x - 90, fs, Color.WHITE)
	if s.pick >= 0 and msg_t <= 0:
		say("Now tap the one to swap it with.")

# ------------------------------------------------------------------ grep, diff: tap every line that fits

func _new_grep() -> void:
	var a: Array = p.rows.duplicate()
	if not p.has("keep"):
		for i in range(a.size() - 1, 0, -1):
			var j := rng.randi() % (i + 1)
			var x = a[i]
			a[i] = a[j]
			a[j] = x
	s = {"a": a, "got": {}, "bad": {}}

func _line(i: int) -> void:
	if s.got.has(i): return
	if s.a[i][1]:
		s.got[i] = true
		Snd.play("good", -4)
		if s.got.size() == p.yes.size(): win()
	else:
		s.bad[i] = 1.0
		slip(p.get("wrong", "That line is not one of them."))

func _hint_grep() -> Array:
	for i in s.a.size():
		if s.a[i][1] and not s.got.has(i): return [["_line", i]]
	return []

func _tick_grep(dt: float) -> void:
	for i in s.bad.keys():
		s.bad[i] -= dt
		if s.bad[i] <= 0: s.bad.erase(i)

func _draw_grep(b: Rect2) -> void:
	var y := b.position.y
	if p.has("pattern"):
		var r := Rect2(b.position.x, y, b.size.x, 74)
		draw_rect(r, Color(.03, .05, .04))
		draw_rect(r, Color(OK, .5), false, 2)
		Art.text(self, G.bold, r.get_center() + Vector2(0, 10), p.pattern, fit(G.bold, p.pattern, 30, r.size.x - 30), OK, 1)
		y += 88
	if p.has("given"):
		var g: Array = p.given.split(";")
		var r := Rect2(b.position.x, y, b.size.x, g.size() * 33 + 46)
		draw_rect(r, Color(.03, .05, .04))
		draw_rect(r, Color(OK, .5), false, 2)
		Art.text(self, G.bold, r.position + Vector2(16, 28), p.get("label", ""), 19, OK)
		for i in g.size():
			Art.text(self, G.font, r.position + Vector2(16, 60 + i * 33), g[i].strip_edges(), fit(G.font, g[i].strip_edges(), 21, r.size.x - 30), Color(.8, .95, .85))
		y += r.size.y + 14
	var n: int = s.a.size()
	var h := minf(84, (b.end.y - y - 34) / n)
	for i in n:
		var r := Rect2(b.position.x, y + i * h, b.size.x, h - 7)
		var c := OK if s.got.has(i) else (BAD if s.bad.has(i) else Color("5a6e90"))
		btn(r, "", tapped(_line.bind(i)), c)
		var txt: String = s.a[i][0]
		var fs := fit(G.font, txt, 22, r.size.x - 34)
		if fs < 17:
			var th := G.font.get_multiline_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, r.size.x - 34, 18).y
			para(Vector2(r.position.x + 17, r.get_center().y - th / 2 - 3), txt, r.size.x - 34, 18, Color(1, 1, 1, .92))
		else:
			Art.text(self, G.font, Vector2(r.position.x + 17, r.get_center().y + fs * .35), txt, fs, Color(1, 1, 1, .92))
	Art.text(self, G.bold, Vector2(b.get_center().x, b.end.y - 4), "%d of %d" % [s.got.size(), p.yes.size()], 22, Color(1, 1, 1, .7), 1)

# ------------------------------------------------------------------ bits: get from one number to another

const OPS := {"<<1": "shift left", ">>1": "shift right", "+1": "add one", "-1": "take one", "~": "flip all"}

func _new_bits() -> void:
	s = {"v": ints("start", "1")[0], "to": ints("target", "8")[0], "left": ints("steps", "4")[0], "ops": p.ops.split(" ", false), "log": []}

static func op(v: int, o: String) -> int:
	if o == "<<1": return v << 1 & 255
	if o == ">>1": return v >> 1
	if o[0] in ["+", "-"]: return v + int(o) & 255
	if o == "~": return ~v & 255
	if o.begins_with("^"): return v ^ int(o.substr(1))
	return v

## The shortest way there in the cycles that are left.
func _hint_bits() -> Array:
	var seen := {s.v: null}
	var q := [[s.v, "", 0]]
	while not q.is_empty():
		var x: Array = q.pop_front()
		if x[2] >= s.left: break
		for o in s.ops:
			var v := op(x[0], o)
			var f: String = o if x[1] == "" else x[1]
			if v == s.to: return [["_op", f]]
			if not seen.has(v):
				seen[v] = null
				q.append([v, f, x[2] + 1])
	return [["_undo", null]]

func _op(o: String) -> void:
	if s.left <= 0:
		say("No cycles left. Take one back.")
		return
	_keep()
	s.v = op(s.v, o)
	s.left -= 1
	s.log.append(o)
	Snd.play("tick", -4)
	if s.v == s.to: win()
	elif s.left <= 0: slip("Out of cycles. Take some back.")

## The bits of v; those that are as they should be are green.
func _byte(c: Vector2, v: int, col: Color, w: float, want := -1) -> void:
	var z := w / 8
	for i in 8:
		var on := v >> (7 - i) & 1
		var r := Rect2(c.x - w / 2 + i * z, c.y - z / 2, z, z).grow(-4)
		if want >= 0: col = OK if want >> (7 - i) & 1 == on else Color("ff944d")
		draw_rect(r, Color(col, .65 if on else .06))
		draw_rect(r, Color(col, .8), false, 2)
		Art.text(self, G.bold, r.get_center() + Vector2(0, 11), str(on), 30, Color.WHITE if on else Color(1, 1, 1, .4), 1)

func _draw_bits(b: Rect2) -> void:
	var cx := b.get_center().x
	Art.text(self, G.bold, Vector2(cx, b.position.y + 34), "you have  %d" % s.v, 26, Color.WHITE, 1)
	_byte(Vector2(cx, b.position.y + 92), s.v, COL, b.size.x, s.to)
	Art.text(self, G.bold, Vector2(cx, b.position.y + 184), "you need  %d" % s.to, 26, Color.WHITE, 1)
	_byte(Vector2(cx, b.position.y + 242), s.to, OK, b.size.x)
	Art.text(self, G.disp, Vector2(cx, b.position.y + 342), "%d cycles left" % s.left, 30, Art.AMBER, 1)
	var n: int = s.ops.size()
	for i in n:
		var w := (b.size.x - 12) / 2
		var o: String = s.ops[i]
		var r := Rect2(b.position.x + (i % 2) * (w + 12), b.position.y + 384 + i / 2 * 106, w, 94)
		btn(r, "", tapped(_op.bind(o)), COL if s.left > 0 else Color("3a4660"))
		var nm: String = OPS.get(o, {"+": "add ", "-": "take "}.get(o[0], "xor: flips these, ") + o.substr(1))
		Art.text(self, G.disp, r.get_center() + Vector2(0, 2), o if not o.begins_with("^") else "^ %s" % String.num_int64(int(o.substr(1)), 2).lpad(8, "0"), 30, Color.WHITE, 1)
		Art.text(self, G.font, r.get_center() + Vector2(0, 32), nm, 18, Color(1, 1, 1, .6), 1)

# ------------------------------------------------------------------ stack: only the top one can move

func _new_stack() -> void:
	# cols: "3 1/2 4/" bottom first; the numbers leave in order
	s = {"c": Array(p.cols.split("/")).map(func(x): return Array(x.split(" ", false)).map(func(y): return int(y))), "pick": -1, "next": 1, "moves": 0}
	s.n = 0
	for c in s.c: s.n += c.size()
	_ship()

func _ship() -> void:
	var again := true
	while again:
		again = false
		for c in s.c:
			if not c.is_empty() and c[-1] == s.next:
				c.pop_back()
				s.next += 1
				again = true
				Snd.play("coin", -5)
	if s.next > s.n: win()

func _col(i: int) -> void:
	var cap: int = ints("cap", "5")[0]
	if s.pick < 0:
		if not s.c[i].is_empty(): s.pick = i
		return
	if s.pick != i:
		if s.c[i].size() >= cap:
			say("That one is full.")
		else:
			var from: int = s.pick
			s.pick = -1
			_keep()
			s.c[i].append(s.c[from].pop_back())
			s.moves += 1
			Snd.play("tick", -4)
			_ship()
			if s.moves == ints("moves", "99")[0] and over <= 0:
				slip("The ship has sailed. Start again.")
				_new_stack()
	s.pick = -1

func _hint_stack() -> Array:
	s.pick = -1
	var cap: int = ints("cap", "5")[0]
	var q := [[s.c.duplicate(true), s.next, -1, -1, 0]]
	var seen := {}
	var k := 0
	while k < q.size() and k < 9000:
		var x: Array = q[k]
		k += 1
		if x[4] >= ints("moves", "99")[0] - s.moves: break
		for i in x[0].size():
			if x[0][i].is_empty(): continue
			for j in x[0].size():
				if i == j or x[0][j].size() >= cap: continue
				var d: Array = x[0].duplicate(true)
				d[j].append(d[i].pop_back())
				var n: int = x[1]
				var c := 0
				while c < d.size():
					if not d[c].is_empty() and d[c][-1] == n:
						d[c].pop_back()
						n += 1
						c = 0
					else: c += 1
				var a: int = x[2] if x[2] >= 0 else i
				var b: int = x[3] if x[3] >= 0 else j
				if n > s.n: return [["_col", a], ["_col", b]]
				var key := str(d)
				if not seen.has(key):
					seen[key] = true
					q.append([d, n, a, b, x[4] + 1])
	return [["_undo", null]]

func _draw_stack(b: Rect2) -> void:
	var cap: int = ints("cap", "5")[0]
	var n: int = s.c.size()
	var w := b.size.x / n
	var h := minf(86, (b.size.y - 110) / cap)
	var base := b.end.y - 8
	Art.text(self, G.disp, Vector2(b.get_center().x, b.position.y + 30), "next out: %d" % s.next if over <= 0 else "all aboard", 34, Art.AMBER, 1)
	if p.has("moves"):
		Art.text(self, G.bold, Vector2(b.get_center().x, b.position.y + 66), "%d moves left" % (ints("moves", "99")[0] - s.moves), 21, Color(1, 1, 1, .7), 1)
	for i in n:
		var x := b.position.x + i * w
		var r := Rect2(x + 4, base - cap * h - 14, w - 8, cap * h + 14)
		draw_rect(r, Color(COL, .10 if s.pick == i else .04))
		draw_rect(r, Color(Art.AMBER if s.pick == i else COL, .5), false, 2)
		hit(r, tapped(_col.bind(i)))
		for j in s.c[i].size():
			var k: int = s.c[i][j]
			var up := 16.0 if s.pick == i and j == s.c[i].size() - 1 else 0.0
			var q := Rect2(x + 10, base - (j + 1) * h - up, w - 20, h - 5)
			var c := Color.from_hsv(fposmod(.52 + k * .11, 1.0), .5, .95)
			draw_rect(q, Color(c.r * .2, c.g * .2, c.b * .2))
			Art.neon(self, Art.closed(Build.rect(q.position.x, q.position.y, q.size.x, q.size.y)), c, 2, .5)
			Art.text(self, G.disp, q.get_center() + Vector2(0, 13), str(k), 36, Color.WHITE, 1)

# ------------------------------------------------------------------ echo: repeat after me

func _new_echo() -> void:
	s = {"seq": [], "at": 0, "show": .8, "lit": -1, "lit_t": 0.0, "n": ints("len", "6")[0], "keys": ints("keys", "4")[0], "i": 0}
	while s.seq.size() < s.n:
		var k: int = rng.randi() % s.keys
		if s.seq.is_empty() or s.seq[-1] != k: s.seq.append(k)
	s.round = 3

func _tick_echo(dt: float) -> void:
	s.lit_t = maxf(0, s.lit_t - dt)
	if s.lit_t <= 0: s.lit = -1
	if s.show > 0:
		s.show -= dt
		if s.show <= 0 and s.i < s.round:
			_light(s.seq[s.i])
			s.i += 1
			s.show = .62 if s.i < s.round else 0.0

func _light(k: int) -> void:
	s.lit = k
	s.lit_t = .38
	Snd.play("ping", -5, [1.0, 1.26, 1.5, 1.89, 2.25, 2.52][k])

func _key(k: int) -> void:
	if s.show > 0 or s.i < s.round: return
	_light(k)
	if s.seq[s.at] == k:
		s.at += 1
		if s.at == s.round:
			if s.round >= s.n:
				win()
				return
			s.round += 1
			s.at = 0
			s.i = 0
			s.show = 1.0
	else:
		slip("No. Listen again.")
		s.at = 0
		s.i = 0
		s.show = 1.2

## Once more, from the start.
func _hint_echo() -> Array:
	s.at = 0
	s.i = 0
	s.show = .8
	return []

func _draw_echo(b: Rect2) -> void:
	var c := b.get_center()
	var R := minf(b.size.x, b.size.y) * .36
	var mine: bool = s.show <= 0 and s.i >= s.round
	for k in s.keys:
		var q := c + Vector2.from_angle(-PI / 2 + TAU * k / s.keys) * R
		var col := Color.from_hsv(fposmod(.55 + float(k) / s.keys, 1.0), .55, 1)
		var on: bool = s.lit == k
		if on: Art.halo(self, q, 170, Color(col, .8))
		draw_circle(q, 70, Color(col, .8 if on else .12))
		draw_arc(q, 70, 0, TAU, 48, col, 4, true)
		hit(Rect2(q - Vector2(78, 78), Vector2(156, 156)), tapped(_key.bind(k)))
	Art.text(self, G.disp, c + Vector2(0, 2), "your turn" if mine else "listen", 36, Color.WHITE if mine else Color(1, 1, 1, .5), 1)
	Art.text(self, G.bold, c + Vector2(0, 38), "%d of %d" % [s.round, s.n], 20, Color(1, 1, 1, .6), 1)

# ------------------------------------------------------------------ pack: everything has to fit

func _new_pack() -> void:
	s = {"size": ints("sizes", "3 2 1"), "bins": ints("bins", "4 2"), "in": {}, "pick": -1}

func _used(b: int) -> int:
	var n := 0
	for i in s.in:
		if s.in[i] == b: n += s.size[i]
	return n

func _bin(b: int) -> void:
	if s.pick < 0:
		say("Pick a tenant first.")
		return
	if _used(b) + s.size[s.pick] > s.bins[b]:
		say("%d will not go in there." % s.size[s.pick])
		Snd.play("whiff", -8)
		return
	s.in[s.pick] = b
	s.pick = -1
	Snd.play("tick", -4)
	if s.in.size() == s.size.size(): win()

func _take(i: int) -> void:
	s.pick = i

## A number in a row was tapped: with one in hand that means the row, else it comes out again.
func _out(i: int) -> void:
	if s.pick >= 0:
		_bin(s.in[i])
		return
	s.in.erase(i)
	s.pick = i

static func fits(l: Array, room: Array) -> bool:
	if l.is_empty(): return true
	var k := l.duplicate()
	var x: int = k.max()
	k.erase(x)
	for b in room.size():
		if room[b] >= x:
			var q := room.duplicate()
			q[b] -= x
			if fits(k, q): return true
	return false

func _hint_pack() -> Array:
	var room := range(s.bins.size()).map(func(b): return s.bins[b] - _used(b))
	var left := range(s.size.size()).filter(func(i): return not s.in.has(i))
	left.sort_custom(func(a, b): return s.size[a] > s.size[b])
	for i in left:
		for b in room.size():
			if room[b] < s.size[i]: continue
			var q := room.duplicate()
			q[b] -= s.size[i]
			if fits(left.filter(func(x): return x != i).map(func(x): return s.size[x]), q):
				s.pick = i
				return [["_bin", b]]
	# something has to come out first
	s.pick = -1
	for i in s.in:
		var q := room.duplicate()
		q[s.in[i]] += s.size[i]
		if fits(left.map(func(x): return s.size[x]) + [s.size[i]], q): return [["_out", i]]
	return [["_out", s.in.keys()[-1]]]

func _draw_pack(b: Rect2) -> void:
	var most: int = s.bins.max()
	var z := (b.size.x - 16) / most
	var n: int = s.bins.size()
	var h := minf(82, b.size.y * .55 / n)
	for k in n:
		var r := Rect2(b.position.x, b.position.y + k * h, s.bins[k] * z + 8, h - 12)
		draw_rect(r, Color(COL, .06))
		draw_rect(r, Color(COL, .6), false, 2)
		hit(r, tapped(_bin.bind(k)))
		for j in range(1, s.bins[k]):
			draw_line(r.position + Vector2(4 + j * z, 4), r.position + Vector2(4 + j * z, r.size.y - 4), Color(COL, .15), 1)
		var x := r.position.x + 4
		for i in s.in:
			if s.in[i] == k:
				_block(Rect2(x, r.position.y + 5, s.size[i] * z - 3, r.size.y - 10), i, _out.bind(i))
				x += s.size[i] * z
		var room: int = s.bins[k] - _used(k)
		if room > 0: Art.text(self, G.bold, Vector2(r.end.x - 10 - room * z / 2, r.get_center().y + 8), str(room) if room < 2 else "%d free" % room, 20, Color(COL, .6), 1)
	var y := b.position.y + n * h + 20
	var x := b.position.x
	for i in s.size.size():
		if s.in.has(i): continue
		var w: float = s.size[i] * z - 3
		if x + w > b.end.x:
			x = b.position.x
			y += 68
		_block(Rect2(x, y, w, 56), i, _take.bind(i))
		x += w + 10

func _block(r: Rect2, i: int, cb: Callable) -> void:
	var c := Color.from_hsv(fposmod(i * .137, 1.0), .5, 1)
	draw_rect(r, Color(c, .5 if s.pick == i else .2))
	draw_rect(r, Color.WHITE if s.pick == i else c, false, 3 if s.pick == i else 2)
	Art.text(self, G.disp, r.get_center() + Vector2(0, 10), str(s.size[i]), 28, Color.WHITE, 1)
	hit(r, tapped(cb))

# ------------------------------------------------------------------ rules: let them through or don't

func _new_rules() -> void:
	var a: Array = p.rows.duplicate()
	for i in range(a.size() - 1, 0, -1):
		var j := rng.randi() % (i + 1)
		var x = a[i]
		a[i] = a[j]
		a[j] = x
	s = {"a": a, "i": 0, "fx": 0.0, "ok": true}

func _judge(yes: bool) -> void:
	if s.fx > 0: return
	s.ok = s.a[s.i][1] == yes
	s.fx = .5
	if s.ok:
		Snd.play("good", -4)
	else:
		# it goes to the back of the queue
		slip(p.get("wrong", "No. The first rule that fits decides."))
		s.a.append(s.a[s.i])

func _hint_rules() -> Array:
	return [["_judge", s.a[s.i][1]]] if s.fx <= 0 and s.i < s.a.size() else []

func _tick_rules(dt: float) -> void:
	if s.fx > 0:
		s.fx -= dt
		if s.fx <= 0:
			s.i += 1
			if s.i >= s.a.size(): win()

func _draw_rules(b: Rect2) -> void:
	var y := b.position.y
	var list: Array = p.rules.split(";")
	for i in list.size():
		var th := para(Vector2(b.position.x + 46, y), list[i].strip_edges(), b.size.x - 56, 22, Color(.85, .93, 1))
		Art.text(self, G.bold, Vector2(b.position.x + 8, y + 22), str(i + 1), 22, Art.AMBER)
		y += th + 14
	var yes: String = p.get("allow", "Allow")
	var no: String = p.get("deny", "Deny")
	var w := (b.size.x - 14) / 2
	btn(Rect2(b.position.x, b.end.y - 104, w, 96), no, tapped(_judge.bind(false)), BAD, 28)
	btn(Rect2(b.position.x + w + 14, b.end.y - 104, w, 96), yes, tapped(_judge.bind(true)), OK, 28)
	if s.i >= s.a.size(): return
	var c := Color.WHITE if s.fx <= 0 else (OK if s.ok else BAD)
	var r := Rect2(b.position.x + 20, maxf(y + 16, b.end.y - 330), b.size.x - 40, 180)
	Art.panel(self, r, c, Color(.05, .07, .12, .97))
	var th := G.bold.get_multiline_string_size(s.a[s.i][0], HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 50, 25).y
	cpara(r.get_center().y - th / 2 - 4, s.a[s.i][0], r.size.x - 50, 25, Color.WHITE, G.bold)
	Art.text(self, G.font, Vector2(r.get_center().x, r.end.y - 14), "%d left" % (s.a.size() - s.i), 17, Color(1, 1, 1, .5), 1)

# ------------------------------------------------------------------ graph: the cheapest way across

func _new_graph() -> void:
	var n: int = ints("size", "9")[0]
	s = {"pt": [], "e": {}, "at": 0, "cost": 0, "path": [0]}
	var rows := int(ceil((n - 2) / 3.0))
	s.pt.append(Vector2(.5, .97))
	for i in n - 2:
		var row := i / 3
		var cnt := mini(3, n - 2 - row * 3)
		s.pt.append(Vector2((i % 3 + .5) / cnt + rng.randf_range(-.07, .07), 1 - (row + 1.0) / (rows + 1) + rng.randf_range(-.04, .04)))
	s.pt.append(Vector2(.5, .03))
	for i in n:
		for j in range(i + 1, n):
			var d: float = s.pt[i].distance_to(s.pt[j])
			if d < .43 and (i == 0 and j <= 3 or j == n - 1 and i >= n - 4 or i > 0 and j < n - 1):
				# not where it would run through somebody else
				var clear := range(n).all(func(k): return k in [i, j] or Geometry2D.get_closest_point_to_segment(s.pt[k], s.pt[i], s.pt[j]).distance_to(s.pt[k]) > .075)
				if clear: s.e["%d-%d" % [i, j]] = rng.randi_range(1, 9)
	# what it costs at best
	var best := {0: 0}
	for k in n:
		for x in s.e:
			var a := int(x.get_slice("-", 0))
			var c := int(x.get_slice("-", 1))
			for q in [[a, c], [c, a]]:
				if best.has(q[0]) and best[q[0]] + s.e[x] < best.get(q[1], 999):
					best[q[1]] = best[q[0]] + s.e[x]
	s.best = best.get(n - 1, 0)

func _edge(a: int, b: int) -> int:
	return s.e.get("%d-%d" % [mini(a, b), maxi(a, b)], 0)

func _hop(i: int) -> void:
	var c := _edge(s.at, i)
	if c == 0:
		say("There is no link from here to there.")
		return
	_keep()
	s.cost += c
	s.at = i
	s.path.append(i)
	Snd.play("tick", -4)
	if i == s.pt.size() - 1 and s.cost <= s.best:
		win()
	elif s.cost > s.best or i == s.pt.size() - 1:
		_step_back("That costs too much. Another way?")

func _hint_graph() -> Array:
	# what it costs from everywhere to the end
	var far := {s.pt.size() - 1: 0}
	for k in s.pt.size():
		for x in s.e:
			var a := int(x.get_slice("-", 0))
			var b := int(x.get_slice("-", 1))
			for q in [[a, b], [b, a]]:
				if far.has(q[0]) and far[q[0]] + s.e[x] < far.get(q[1], 999): far[q[1]] = far[q[0]] + s.e[x]
	for j in s.pt.size():
		var c := _edge(s.at, j)
		if c > 0 and far.has(j) and s.cost + c + far[j] <= s.best: return [["_hop", j]]
	return [["_undo", null]]

func _draw_graph(b: Rect2) -> void:
	var g := Rect2(b.position + Vector2(40, 60), b.size - Vector2(80, 110))
	Art.text(self, G.disp, Vector2(b.get_center().x, b.position.y + 26), "spent %d of %d" % [s.cost, s.best], 32, Art.AMBER, 1)
	var at := func(i: int) -> Vector2: return g.position + s.pt[i] * g.size
	for x in s.e:
		var a := int(x.get_slice("-", 0))
		var c := int(x.get_slice("-", 1))
		var used := false
		for k in s.path.size() - 1:
			used = used or s.path[k] == a and s.path[k + 1] == c or s.path[k] == c and s.path[k + 1] == a
		draw_line(at.call(a), at.call(c), Color(COL if used else Color("50627e"), .9), 5 if used else 3, true)
	for x in s.e:
		var a := int(x.get_slice("-", 0))
		var c := int(x.get_slice("-", 1))
		# off the middle, so that crossing links do not share a number
		var m: Vector2 = at.call(a).lerp(at.call(c), .42)
		draw_circle(m, 17, Color(.02, .03, .06))
		Art.text(self, G.bold, m + Vector2(0, 8), str(s.e[x]), 23, Color.WHITE, 1)
	for i in s.pt.size():
		var q: Vector2 = at.call(i)
		var c := OK if i == s.pt.size() - 1 else (Art.BLUE if i == s.at else Color("8aa0c0"))
		draw_circle(q, 30, Color(.03, .05, .09))
		draw_arc(q, 30, 0, TAU, 32, c, 4 if i != s.at else 7, true)
		if i == s.at: Art.halo(self, q, 90, Color(Art.BLUE, .6))
		elif i == s.pt.size() - 1: Art.text(self, G.disp, q + Vector2(0, 9), "IN", 24, OK, 1)
		hit(Rect2(q - Vector2(42, 42), Vector2(84, 84)), tapped(_hop.bind(i)))
