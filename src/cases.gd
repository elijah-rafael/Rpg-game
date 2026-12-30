class_name Cases
## The case log: the main case, side cases, and collections. What they say comes from the content files, and how far
## they are is worked out from the story flags, so the log can't disagree with what happened.

const TITLE := "Optimized out"
const ABOUT := "People are missing, and nobody remembers them. Find out who took them, and get them back."

static func is_col(id: String) -> bool:
	return id != "main" and Content.cases[id].col

static func title(id: String) -> String:
	return TITLE if id == "main" else Content.cases[id].title

## "" not heard of yet, "open" or "closed".
static func state(id: String) -> String:
	if id == "main":
		return "closed" if G.step >= Content.steps.size() else "open"
	var c: Dictionary = Content.cases[id]
	if not any(c.open) and step(id) == 0:
		# one of them in your pocket is enough to put the collection in the log
		return "open" if c.col and G.n(id) > 0 else ""
	return "open" if step(id) < c.steps.size() else "closed"

## You have found some of these, but not yet who collects them.
static func unclaimed(id: String) -> bool:
	return is_col(id) and state(id) == "open" and not any(Content.cases[id].open) and step(id) < steps(id)

## "3 / 10 pictures"
static func tally(id: String) -> String:
	return "%d / %d %s" % [G.n(id), Content.total(id), Content.cases[id].many]

static func about(id: String) -> String:
	if id == "main":
		return ABOUT
	var c: Dictionary = Content.cases[id]
	if unclaimed(id):
		return "You keep coming across these %s. Somebody must be collecting them, but you haven't met whoever it is." % ("all over the city" if id == "parity" else "in " + City.info(c.sec)[0])
	return c.about

static func any(s: String) -> bool:
	for x in s.split("/"):
		if G.cond(x.strip_edges()):
			return true
	return false

## How many steps are done, which is also the number of the one you are on.
static func step(id: String) -> int:
	if id == "main":
		return mini(G.step, Content.steps.size())
	var st: Array = Content.cases[id].steps
	# a later step being done settles the ones before it
	for i in range(st.size() - 1, -1, -1):
		if any(st[i][1]):
			return i + 1
	return 0

static func steps(id: String) -> int:
	return Content.steps.size() if id == "main" else Content.cases[id].steps.size()

## Everything important so far in a few sentences: one recap for each chapter that has begun.
static func story() -> Array:
	var a := []
	for ch in range(1, mini(G.ch(), 12) + 1):
		if Content.recaps.has(ch):
			a.append([ch, Content.recaps[ch]])
	return a

static func now(id: String) -> String:
	if id == "main":
		return Content.steps[G.step].todo if G.step < Content.steps.size() else "Closed. The city stays open."
	var c: Dictionary = Content.cases[id]
	var k := step(id)
	if unclaimed(id):
		if G.n(id) >= Content.total(id):
			return "That's every one of them. Word has got round: %s has been asking for you." % c.who
		return "Nobody has asked for these yet. Keep looking, and find out who collects them."
	return c.end if k >= c.steps.size() else c.steps[k][0]

## The small jobs inside the current step: [text, done].
static func parts(id: String) -> Array:
	if id == "main":
		return Content.steps[G.step].parts.map(func(p): return [p[0], any(p[1])]) if G.step < Content.steps.size() else []
	if is_col(id) and state(id) == "open":
		return [[tally(id) + " found", G.n(id) >= Content.total(id)]]
	return []

## The people and things a case is waiting for, as entities.
static func points(id: String) -> Array:
	if state(id) != "open" or unclaimed(id) and G.n(id) < Content.total(id):
		return []
	var ids: Array
	if id == "main":
		ids = Array(Content.steps[G.step].find)
	else:
		ids = Array(Content.cases[id].steps[step(id)][2])
	var out := []
	if is_col(id) and G.n(id) < Content.total(id):
		# whoever collects them has nothing new to say before you have them all: the way to one you haven't got
		out = _missing(id)
		if not out.is_empty():
			return out
	for x in ids:
		var c: String = x.get_slice("?", 1).replace(",", " ") if "?" in x else ""
		if not G.cond(c):
			continue
		var e = Content.by_id.get(x.get_slice("?", 0))
		if e != null and (G.cond(e.c) or e.t == "door"):
			out.append(e)
	return out

## The nearest thing of a collection that is still out there, somewhere you can get to.
static var _by_col := {}
static func _missing(id: String) -> Array:
	if _by_col.is_empty():
		for e in Data.entities():
			if e.t == "bit":
				_by_col.get_or_add(e.col, []).append(e)
	var w = G.main.world if G.main else null
	var here := G.pos
	if w:
		here = w.player.position if w.id == "city" else _street(w.id)
	var best := []
	var bd := INF
	for e in _by_col.get(id, []):
		if not G.cond(e.c) or not open_to(e.m):
			continue
		var d := here.distance_to(e.p if e.m == "city" else _street(e.m))
		if w and e.m == w.id and e.m != "city":
			d = -1.0
		if d < bd:
			bd = d
			best = [e]
	return best

## Where a room is in the city: its door, or the door of the house it is in.
static func _street(room: String) -> Vector2:
	var o: Dictionary = Content.by_id.get("to_" + Content.chain(room)[0], {})
	return o.p if o.get("p") is Vector2 else City.stop("4")

## Can you walk in there at this point of the story?
static func open_to(room: String) -> bool:
	if room == "city":
		return true
	for r in Content.chain(room):
		var d = Content.by_id.get("to_" + r)
		if d == null or not G.cond(d.c):
			return false
		var l: String = d.get("b", d.to)
		if d.m == "city" and Content.locks.has(l) and G.cond(Content.locks[l][0]):
			return false
	return true

## What the arrows point to: the main case unless it is switched off, and at most one other.
static func followed() -> Array:
	var a := []
	if G.follow_main and state("main") == "open":
		a.append("main")
	if G.follow != "" and Content.cases.has(G.follow) and state(G.follow) == "open":
		a.append(G.follow)
	return a

## Cases on one shelf ("main", "side", "col") in this state, whatever moved last at the top.
static func list(shelf: String, st: String) -> Array:
	if shelf == "main":
		return ["main"] if state("main") == st else []
	var a := []
	for i in range(G.case_order.size() - 1, -1, -1):
		var id: String = G.case_order[i]
		if Content.cases.has(id) and is_col(id) == (shelf == "col") and state(id) == st:
			a.append(id)
	return a

static func unheard(shelf: String) -> int:
	return Content.case_ids.filter(func(i): return is_col(i) == (shelf == "col") and state(i) == "").size()

static func mark(id: String) -> String:
	return "%s %d%s" % [state(id), step(id), "?" if unclaimed(id) else ""]

static func is_new(id: String) -> bool:
	return G.case_seen.get(id, "") != mark(id)

## Notices cases that opened, moved or closed. Quiet when a save is being loaded.
static func check(quiet := false) -> void:
	for id in Content.case_ids:
		var m := mark(id)
		var was: String = G.case_at.get(id, " 0")
		if m == was:
			continue
		G.case_at[id] = m
		var st := state(id)
		if st != "" and (not quiet or not G.case_order.has(id)):
			G.case_order.erase(id)
			G.case_order.append(id)
		if quiet:
			continue
		if st == "closed":
			G.main.toast(("Collection complete: " if is_col(id) else "Case closed: ") + title(id))
			if G.follow == id:
				G.follow = ""
		elif st == "open" and was.ends_with("?"):
			G.main.toast("You know now who collects the %s" % Content.cases[id].many)
			Snd.play("clue", -5)
		elif st == "open" and not was.begins_with("open"):
			G.main.toast(("New collection: " if is_col(id) else "New side case: ") + title(id))
			Snd.play("clue", -5)
		if G.follow == id:
			G.main.hud.objective_pulse()
