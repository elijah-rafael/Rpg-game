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
	print("SAVE TEST ", "ok" if bad == 0 else "%d problems" % bad)
	get_tree().quit(bad)
