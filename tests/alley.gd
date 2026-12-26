extends Node
# The opening alley: wherever the hero walks in it, on any shape of screen, the camera sees no name, no door, no train
# station, nobody to talk to but the scene's own, no trouble, nothing to pick up and no passers-by.
# godot --headless --path . res://tests/alley.tscn
const SCENE := ["body", "tag", "badge", "auditd"]
const SCREENS := [Vector2(720, 1280), Vector2(720, 1440), Vector2(720, 1600), Vector2(720, 1680), Vector2(720, 1760), Vector2(800, 1280), Vector2(960, 1280)]

func _ready() -> void:
	G.testing = true
	var m = load("res://main.tscn").instantiate()
	add_child(m)
	G.reset()
	m._swap("city", G.START)
	var w = m.world
	var bad := {}
	for v in SCREENS:
		for x in range(int(World.ALLEY.position.x) + 20, int(World.ALLEY.end.x), 24):
			for y in range(int(World.ALLEY.position.y) + 20, int(World.ALLEY.end.y), 24):
				var c: Vector2 = w.cam_clamp(Vector2(x, y))
				_look(w, Rect2(c - v / World.ALLEY_ZOOM / 2, v / World.ALLEY_ZOOM), c, bad)
	for i in 300:
		await get_tree().process_frame
		for p in w.crowd.peds:
			if Rect2(w.cam.position - w.view_size() / 2, w.view_size()).grow(20).has_point(p.pos): bad["a passer-by"] = 1
	if w.near != null: bad["a bubble before the first step: " + w.near.d.id] = 1
	if not w.crowd.saying.is_empty(): bad["somebody talking"] = 1
	G.step = 1
	for i in 900:
		await get_tree().process_frame
	if not w.crowd.peds.any(func(p): return p.pos.distance_to(w.cam.position) < 1200): bad["nobody comes back to the streets"] = 1
	for b in bad: print("  BAD ", b)
	print("ALLEY TEST ", "ok" if bad.is_empty() else "failed")
	get_tree().quit(0 if bad.is_empty() else 1)

func _look(w, r: Rect2, c: Vector2, bad: Dictionary) -> void:
	for q in City.d.names:
		var half: Vector2 = Vector2.from_angle(q[4]).abs() * G.disp.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, q[2]).x / 2 + Vector2(q[2], q[2]) / 2
		if r.intersects(Rect2(q[0] - half, half * 2)): bad["the street name " + q[1]] = 1
	for b in City.d.b:
		if b.name == "": continue
		# a roof leans away from the camera, and the name lies somewhere on it
		var k: float = 1 + b.high * .00105
		var box := Rect2(c + (b.fp[0] - c) * k, Vector2.ZERO)
		for p in b.fp: box = box.expand(c + (p - c) * k)
		if r.intersects(box): bad["the roof of " + b.name] = 1
	for id in City.d.doors:
		if r.grow(40).has_point(City.door(id)[0]): bad["the door of " + id] = 1
	for id in City.stops():
		if r.grow(120).has_point(City.stop(id)): bad["station " + id] = 1
	for e in w.ents:
		if G.cond(e.d.c) and r.grow(24).has_point(e.position) and not e.d.id in SCENE: bad["%s %s" % [e.d.t, e.d.id]] = 1
	for h in City.d.bad:
		if r.grow(h[1]).has_point(h[0]): bad["a hole at %s" % h[0]] = 1
	for h in City.d.hazards:
		if r.grow(h[2]).has_point(h[0]): bad["road works at %s" % h[0]] = 1
	for l in City.d.loaf:
		if r.grow(20).has_point(l[0]): bad["somebody sitting at %s" % l[0]] = 1
