extends Node
# Floods the city and every room from where you start: everybody, every door and every pickup has to be reachable,
# nobody may close a way with their body, and the view may never run off the edge of what is drawn.
# godot --headless --path . res://tests/walk.tscn
var S := 24.0
const SCENE := Rect2(-2400, -2400, 22900, 18000)   # what the city, its outskirts and the sea cover
var bad := 0

func say(s: String) -> void:
	bad += 1
	print("BAD ", s)

func _ready() -> void:
	G.testing = true
	G.reset()
	G.step = 30
	Content.read()
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	for id in ["city"] + Content.rooms.keys():
		var w := World.new()
		add_child(w)
		w.build(id)
		await get_tree().process_frame
		_reach(w, id, false)
		if id == "city":
			_block(w, id)
			await _holes(w)
		else:
			_reach(w, id, true)
		remove_child(w)
		w.free()
	print("WALK TEST ", "ok" if bad == 0 else "%d problems" % bad)
	get_tree().quit(bad)

## Holes open in the paving as the story goes on: still everything within reach in every chapter, and whoever stood where
## one opens can walk away from it.
func _holes(w: World) -> void:
	var was := G.step
	var ch := 0
	for s in Content.steps.size():
		G.step = s
		if G.ch() == ch: continue
		ch = G.ch()
		w.refresh()
		print("chapter ", ch)
		_reach(w, "city", false)
	G.step = Content.steps.size() - 2
	var n := 0
	for b in City.d.bad:
		if not City.is_bad(b): continue
		for i in 25:
			var p: Vector2 = b[0] + (Vector2.ZERO if i == 24 else Vector2.from_angle(i * TAU / 24) * b[1] * (.95 if i % 2 else .5))
			# only where one could have stood before it opened
			G.step = 1
			var stood: bool = b[2] > 1 and w.walkable(p, 17)
			G.step = Content.steps.size() - 2
			if not stood: continue
			n += 1
			var far := 0.0
			for k in 8:
				w.player.position = p
				w.move = Vector2.from_angle(k * TAU / 8)
				for j in 40: w._walk(1 / 30.0)
				far = maxf(far, w.player.position.distance_to(p))
			if far < 60: say("held by a hole that opened: %s at %s" % [b[0].round(), p.round()])
	w.move = Vector2.ZERO
	print(n, " spots where a hole opens")
	G.step = was

## Can this spot be walked on? With bodies, the people standing around count as well.
func _open(w: World, p: Vector2, wide: Array) -> bool:
	return w.walkable(p, 17 if _inside(w) else 19) and not wide.any(func(b): return b[0].distance_to(p) < b[1])

func _reach(w: World, id: String, bodies: bool) -> void:
	S = 24.0 if _inside(w) else 14.0
	var wide := []
	if bodies:
		for e in w.ents:
			if e.wide > 0 and e.visible and e.d.t != "gate":
				wide.append([e.position, e.wide + 15])
	var start: Vector2 = Vector2(1338, 5290) if id == "city" else w.default_spawn()
	var q := [Vector2i((start / S).round())]
	if not w.walkable(Vector2(q[0]) * S, 17):
		q[0] = Vector2i((w.free_spot(start, 17) / S).round())
	if id == "city":
		# the boat goes to the Kernel
		q.append(Vector2i((Vector2(8200, 7200) / S).round()))
	var seen := {q[0]: true, q[-1]: true}
	var i := 0
	while i < q.size():
		var c: Vector2i = q[i]
		i += 1
		for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n: Vector2i = c + d
			if not seen.has(n) and _open(w, Vector2(n) * S, wide):
				seen[n] = true
				q.append(n)
				if q.size() > 900000:
					return say("%s has no edge" % id)
	if id == "city":
		print("city: ", seen.size(), " open cells")
		var far := {}
		for c in seen:
			var p := Vector2(c) * S
			if not City.BOUNDS.grow(-10).merge(Rect2(15000, 1000, 1300, 11800)).has_point(p):
				far[Vector2i(p / 400)] = p
			for v in [Vector2(400, 890), Vector2(850, 712)]:
				if not SCENE.encloses(Rect2(w.cam_clamp(p) - v, v * 2)):
					far[Vector2i(p / 400)] = p
		for c in far:
			say("edge of the world at %s" % far[c])
	for e in w.ents:
		var near: float = {"bit": 32.0, "enemy": 40.0}.get(e.d.t, 88.0)
		var ok := false
		var r := int(near / S) + 1
		var c := Vector2i((e.position / S).round())
		for x in range(-r, r + 1):
			for y in range(-r, r + 1):
				var n := c + Vector2i(x, y)
				if seen.has(n) and (Vector2(n) * S).distance_to(e.position) < near:
					ok = true
		if not ok:
			say("unreachable: %s %s %s%s" % [id, e.d.id, e.position, " because of who stands there" if bodies else ""])
		if id == "city" and e.d.t == "npc" and not w.walkable(e.position, 4):
			say("inside something: %s %s" % [e.d.id, e.position])
		if e.d.t == "enemy" and not w.walkable(e.position, 18):
			say("stuck: %s %s %s" % [id, e.d.id, e.position])

func _block(w: World, id: String) -> void:
	var g := 11.0
	for e in w.ents:
		if e.wide <= 0 or e.d.t == "gate":
			continue
		var n := 12
		var free := {}
		for x in range(-n, n + 1):
			for y in range(-n, n + 1):
				if w.walkable(e.position + Vector2(x, y) * g, 17):
					free[Vector2i(x, y)] = true
		var cut := {}
		for c in free:
			if (Vector2(c) * g).length() >= e.wide + 17:
				cut[c] = true
		var a := _pieces(free)
		var b := _pieces(cut)
		var per := {}
		for l in b:
			if l.size() < 14:
				continue
			for k in a.size():
				if a[k].has(l[0]):
					per[k] = per.get(k, 0) + 1
		for k in per:
			if per[k] > 1:
				say("%s stands in the way: %s %s" % [e.d.id, id, e.position])

func _pieces(f: Dictionary) -> Array:
	var seen := {}
	var out := []
	for s in f:
		if seen.has(s):
			continue
		var l := [s]
		seen[s] = true
		var i := 0
		while i < l.size():
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = l[i] + d
				if f.has(n) and not seen.has(n):
					seen[n] = true
					l.append(n)
			i += 1
		out.append(l)
	return out

## The hero is 17 wide; in the city a little more room is asked for, so nothing lies at the end of a crack.
func _inside(w: World) -> bool:
	return w.id != "city"
