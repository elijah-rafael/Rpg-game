extends Node
# The button to talk, look or enter may not reach through a wall, but over a table or a counter it does. Everybody and
# everything must still have a place to stand from where the button comes up.
# godot --headless --path . res://tests/nowall.tscn
var bad := 0

func _ready() -> void:
	G.testing = true
	G.reset()
	G.step = 30
	Content.read()
	var main = load("res://main.tscn").instantiate()
	add_child(main)
	main.set_process(false)
	var spots := 0
	var shut := 0
	var things := 0
	var behind := 0
	var over := 0
	for id in ["city"] + Content.rooms.keys():
		var w := World.new()
		add_child(w)
		w.build(id)
		await get_tree().process_frame
		for e: Ent in w.ents:
			if not e.d.t in ["npc", "obj", "door", "station"] or e.d.get("mute", false): continue
			things += 1
			var all := 0
			var cut := 0
			for x in range(-10, 11):
				for y in range(-10, 11):
					var p := e.position + Vector2(x, y) * 12
					if p.distance_to(e.position) - (e.r - 21) >= 112 or not w.walkable(p, 17): continue
					all += 1
					if not w.reaches(p, e): cut += 1
			spots += all
			shut += cut
			if cut:
				behind += 1
				if OS.get_cmdline_user_args().has("log"): print("  wall ", id, " ", e.d.id, " ", e.d.t, " ", cut, " of ", all)
			if all > 0 and all - cut < mini(all, 6):
				bad += 1
				print("BAD ", id, " ", e.d.id, " ", e.d.t, " ", e.position.round(), " only from ", all - cut, " of ", all, " places")
		remove_child(w)
		w.free()
	print("NOWALL TEST ", "ok" if bad == 0 else "%d bad" % bad, ": ", things, " to use, ", behind, " could be reached through a wall before, ", shut, " of ", spots, " places")
	get_tree().quit(bad)
