extends Node
# Can everybody and everything be got at? Whoever is nearest has the speech bubble, so two things on one spot hide one
# of them. For every person, thing and door: on how much of the ground around it does it have the bubble?
# godot --headless --path . res://tests/share.tscn
const LEAST := .3

func _ready() -> void:
	G.testing = true
	var m = load("res://main.tscn").instantiate()
	add_child(m)
	G.reset()
	G.step = 3
	var maps := {}
	for e in Data.entities():
		if e.t in ["npc", "obj", "door", "station"] and not e.get("mute", false): maps.get_or_add(e.m, []).append(e)
	var bad := 0
	var n := 0
	for id in maps:
		m._swap(id, "@" if id != "city" else City.stop("4"))
		var w = m.world
		var at := {}
		for e in w.ents: at[e.d.id] = [e.position, e.r - 21]
		for d in maps[id]:
			if not at.has(d.id): continue
			n += 1
			var p: Vector2 = at[d.id][0]
			var by := {}
			var close: Array = maps[id].filter(func(o): return o != d and at.has(o.id) and at[o.id][0].distance_squared_to(p) < 90000 and not never(o.c, d.c))
			var all := 0
			var own := 0
			for ring in [30, 45, 60, 80, 100]:
				for i in 24:
					var q: Vector2 = p + Vector2.from_angle(i * TAU / 24) * (ring + at[d.id][1])
					if not w.walkable(q, 17): continue
					all += 1
					var best := ""
					var bd: float = q.distance_to(p) - at[d.id][1]
					for o in close:
						var dd: float = q.distance_to(at[o.id][0]) - at[o.id][1]
						if dd < bd:
							bd = dd
							best = o.id
					if best == "": own += 1
					else: by[best] = by.get(best, 0) + 1
			if all == 0:
				bad += 1
				print("  %s: nowhere to stand near %s %s" % [id, d.id, p])
			elif own < all * LEAST:
				bad += 1
				print("  %s: %s %s has %d%% of its ground, %s" % [id, d.id, p.round(), own * 100 / all, by])
	# things to find: never two in one place, and never where trouble or somebody else stands
	var out: Array = Data.entities().filter(func(e): return e.m == "city" and e.p is Vector2)
	for a in out:
		if a.get("col", "") == "": continue
		for o in out:
			if o == a or never(a.c, o.c): continue
			var d: float = a.p.distance_to(o.p)
			if d < (200.0 if o.get("col", "") != "" else 60.0):
				bad += 1
				print("  city: %s lies %d from %s" % [a.id, d, o.id])
	# nobody stands on the mat in front of a door
	for a in out:
		if a.t != "door" or not a.has("out"): continue
		for o in out:
			if o.t in ["npc", "obj"] and not never(a.c, o.c) and o.p.distance_to(a.p + a.out * 44) < 45:
				bad += 1
				print("  city: %s %s stands in front of %s, whose mat is at %s" % [o.id, o.p.round(), a.id, (a.p + a.out * 44).round()])
	print("SHARE TEST %s, %d looked at" % ["ok" if bad == 0 else "%d problems" % bad, n])
	get_tree().quit(bad)

## Are these two never there at the same time? Only sees what one asks for and the other rules out, and steps of the story.
static func never(a: String, b: String) -> bool:
	for k in 2:
		for t in a.split(" ", false):
			if t.begins_with("!") and b.split(" ").has(t.substr(1)): return true
		var x := span(a)
		var y := span(b)
		if x[0] >= y[1] or y[0] >= x[1]: return true
		var c := a
		a = b
		b = c
	return false

static func span(c: String) -> Array:
	var o := [0, 999]
	for t in c.split(" ", false):
		if t.begins_with("at:"): o = [maxi(o[0], Content.index_of(t.substr(3))), mini(o[1], Content.index_of(t.substr(3)) + 1)]
		elif t.begins_with("from:"): o[0] = maxi(o[0], Content.index_of(t.substr(5)))
		elif t.begins_with("past:"): o[0] = maxi(o[0], Content.index_of(t.substr(5)) + 1)
		elif t.begins_with("pre:"): o[1] = mini(o[1], Content.index_of(t.substr(4)))
	return o
