extends Node
## What the heroes mutter while they are hurt (src/ache.gd): how often, whether anything repeats too soon, whether it
## fits on a phone, that nobody speaks who isn't there, and that it stops when they are well.
## godot --headless --path . res://tests/hurt.tscn
var bad := 0

func say(s: String) -> void:
	bad += 1
	print("BAD ", s)

func _ready() -> void:
	G.testing = true
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	G.reset()
	G.step = 3
	G.flags["alley_clear"] = true
	main.set_process(false)
	main._swap("city", Vector2(1500, 6980))
	main.world.busy = false
	main.moving = false
	var a: Ache = main.world.ache
	Ache.read()
	for k in Ache.pools:
		for l in Ache.pools[k]:
			for q in l:
				if q[1].length() > 74: say("too long: " + q[1])
				for s in Crowd.in_two(q[1]):
					if G.font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 18).x > 560: say("too wide: " + s)
	for part in [[false, .4, ""], [false, .2, ""], [true, .4, ""], [true, .2, ""], [true, 1.0, "well"], [true, .51, "well"]]:
		G.has_temp = part[0]
		for p in G.who():
			G.party[p].hp = maxi(1, ceili(G.party[p].mhp * part[1]))
		Ache.level = {}
		Ache.wait = 0.0
		Ache.said = []
		var heard := []
		var first := -1.0
		var was := ""
		for i in 36000:              # half an hour
			main.world.busy = false
			a.step(.05)
			var s: String = "" if a.now.is_empty() else a.now[0] + " ".join(PackedStringArray(a.now[1]))
			if s != "" and s != was:
				if first < 0: first = i * .05
				if s in heard.slice(-14): say("again too soon: " + s)
				if a.now[0] == "temp" and not G.has_temp: say("not here: " + s)
				heard.append(s)
			was = s
		print("%s at %d%%: %d bubbles in 30 min, the first after %.1f s, %d different" % ["both" if part[0] else "TRACE", part[1] * 100, heard.size(), first, heard.reduce(func(d, x): d[x] = 1; return d, {}).size()])
		if (part[2] == "well") != heard.is_empty(): say("speaks when well, or not when hurt")
	print("HURT TEST ", "ok" if bad == 0 else "%d problems" % bad)
	get_tree().quit(bad)
