extends Node
# Saves at several points of the story, loads each save into a fresh game and
# compares. Overwrites user://save.json, so only run it on a test machine.
# godot --headless --fixed-fps 60 --path . res://tests/save.tscn

func state() -> String:
	return JSON.stringify([G.stage, G.flags, G.items, G.clues, G.flag_gear, G.equipped, G.tokens, G.party, G.has_temp, G.map, [G.pos.x, G.pos.y], G.bits, G.beaten, G.follow, G.case_order, G.case_seen], "", true)

func _ready() -> void:
	G.testing = true
	var bad := 0
	for c in [[0, "city"], [3, "bar"], [6, "stacks"], [9, "office"], [12, "kernel"], [13, "city"]]:
		G.reset()
		G.stage = c[0]
		G.has_temp = c[0] >= 5
		G.map = c[1]
		G.flags = {"tut": true, "n": 3, "compacted": true}
		G.items["servicepack"] = 2
		G.clues = Data.CLUES.keys().slice(0, 4)
		G.flag_gear = ["polite"]
		G.equipped = ["polite"]
		G.bits = 21
		if c[0] > 2:
			G.flags["phil_known"] = true
			G.flags["tcp_job"] = true
			G.follow = "phil"
			G.case_order = ["tcp", "phil"]
			G.case_seen = {"tcp": "open 0"}
		if c[1] != "city":
			G.pos = Vector2(300, 300)
		G.party.trace.hp = 11
		var a := state()
		G.testing = false
		G.save_game()
		G.reset()
		var ok: bool = G.load_game()
		G.testing = true
		var b := state()
		if not ok or a.replace(".0", "") != b.replace(".0", ""):
			bad += 1
			print("BAD ", c, "\n ", a, "\n ", b)
		var m = load("res://main.tscn").instantiate()
		add_child(m)
		m.begin(true)
		for i in 200:
			await get_tree().process_frame
		if m.world == null or m.world.id != c[1] or m.world.busy:
			bad += 1
			print("BAD resume ", c, " world ", m.world.id if m.world else "none")
		m.queue_free()
		await get_tree().process_frame
	# a save made by 1.0, standing where a wall is now
	G.reset()
	G.stage = 4
	G.map = "stacks"
	G.pos = Vector2(1300, 200)
	G.save_game()
	var old := FileAccess.get_file_as_string(G.SAVE).replace('"v":2', '"v":1')
	var f := FileAccess.open(G.SAVE, FileAccess.WRITE)
	f.store_string(old)
	f.close()
	G.load_game()
	if G.pos != Maps.marker("stacks", "@"):
		bad += 1
		print("BAD old save lands at ", G.pos)
	print("SAVE TEST ", "ok" if bad == 0 else "%d problems" % bad)
	get_tree().quit(bad)
