extends Node
# Saves at many points of the story, loads each save into a fresh game and compares.
# Overwrites user://save.json, so only run it on a test machine.
# godot --headless --fixed-fps 60 --path . res://tests/save.tscn

func state() -> String:
	return JSON.stringify([G.step, G.vars, G.flags, G.items, G.clues, G.flag_gear, G.equipped, G.tokens, G.party, G.has_temp, G.map,
		[G.pos.x, G.pos.y], G.beaten, G.follow, G.follow_main, G.case_order, G.case_seen], "", true)

func _ready() -> void:
	G.testing = true
	Content.read()
	var bad := 0
	var rooms: Array = Content.rooms.keys()
	for i in 24:
		G.reset()
		G.step = 1 + i * (Content.steps.size() - 2) / 23   # in the opening you always start at the same spot
		G.has_temp = i > 3
		G.map = "city" if i % 2 == 0 else rooms[i * 5 % rooms.size()]
		G.flags = {"alley_clear": true, "seen_body": true}
		G.vars = {"cats": i, "parity": i * 2}
		G.items["servicepack"] = 2
		G.clues = Content.clues.keys().slice(0, i)
		G.follow_main = i % 3 > 0
		G.follow = Content.case_ids[i]
		G.case_order = [Content.case_ids[i], Content.case_ids[i + 1]]
		G.case_seen = {Content.case_ids[i]: "open 0"}
		G.pos = City.stop(City.stops().keys()[i % 7]) if G.map == "city" else Maps.marker(G.map, "@")
		G.party.trace.hp = 11
		G.case_at.clear()
		Cases.check(true)
		var a := state()
		G.testing = false
		G.save_game()
		G.reset()
		var ok: bool = G.load_game()
		G.testing = true
		var b := state()
		if not ok or a.replace(".0", "") != b.replace(".0", ""):
			bad += 1
			print("BAD ", i, "\n ", a, "\n ", b)
		var where := G.pos
		var at := G.map
		var m = load("res://main.tscn").instantiate()
		add_child(m)
		m.begin(true)
		for k in 90:
			await get_tree().process_frame
		if m.world == null or m.world.id != at or m.world.busy or m.world.player.position.distance_to(where) > 90:
			bad += 1
			print("BAD resume ", i, " ", at, " ", m.world.player.position if m.world else Vector2.ZERO, " ", where, " busy ", m.world and m.world.busy)
		if m.world and not m.world.walkable(m.world.player.position, 10):
			bad += 1
			print("BAD resumes inside a wall ", i, " ", at)
		m.queue_free()
		await get_tree().process_frame
	bad += _old() + _broken() + _short()
	print("SAVE TEST ", "ok" if bad == 0 else "%d problems" % bad)
	get_tree().quit(bad)

## A save from before 0.9.30 calls nameless things after their line numbers: they keep their memories.
func _old() -> int:
	var bad := 0
	var moved := {}
	for l in FileAccess.get_file_as_string("res://data/moved.txt").split("\n", false):
		if not l.begins_with("#"): moved[l.get_slice(" ", 0)] = l.get_slice(" ", 1)
	for k in moved:
		if not Content.by_id.has(moved[k]):
			bad += 1
			print("BAD moved.txt: there is nothing called ", moved[k])
	G.reset()
	G.step = 20
	for k in moved: G.flags["gone_" + k] = true
	G.flags["o_b1_53_0"] = true
	G.flags["p_loophouse_z"] = true
	# a box that says it is empty, and never gave what it holds: that is what line numbers did
	var lost := ""
	for label in Content._onces:
		for x in Content.tree(label):
			if x[0] == "if" and x[1][0][0].begins_with("!o_") and lost == "":
				for y in x[1][0][1].slice(1):
					if y[0] == "cmd" and y[1] == "set": lost = x[1][0][0].substr(1)
	G.flags[lost] = true
	G.testing = false
	G.save_game()
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(G.SAVE))
	d.v = 1
	FileAccess.open(G.SAVE, FileAccess.WRITE).store_string(JSON.stringify(d))
	G.reset()
	var ok := G.load_game()
	G.testing = true
	if not ok or not G.flags.has("o_loopbox_0") or G.flags.has("o_b1_53_0"):
		bad += 1
		print("BAD an old save forgets a box")
	for k in moved:
		if not G.flags.has("gone_" + moved[k]):
			bad += 1
			print("BAD an old save forgets ", k)
	if G.flags.has(lost):
		bad += 1
		print("BAD stays empty for good: ", lost)
	return bad

## A damaged save: the one before it is used.
func _broken() -> int:
	G.reset()
	G.step = 7
	G.save_game()
	G.step = 8
	G.save_game()
	for junk in ["", "{\"v\":2,\"step\":", "[]", "null"]:
		FileAccess.open(G.SAVE, FileAccess.WRITE).store_string(junk)
		G.reset()
		if not G.load_game() or G.step != 7:
			print("BAD a damaged save is lost: ", junk)
			return 1
	return 0

## What runs out in a minute is not saved: nothing would make it run out any more.
func _short() -> int:
	G.reset()
	G.step = 20
	var m = load("res://main.tscn").instantiate()
	add_child(m)
	m._swap("office", "@")
	m.world.timer("sea1", 14.0)
	G.save_game()
	var here := G.flags.has("sea1")
	G.reset()
	G.load_game()
	m.queue_free()
	if not here or G.flags.has("sea1"):
		print("BAD a flag that runs out is in the save")
		return 1
	return 0
