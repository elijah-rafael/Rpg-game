extends "res://tests/players.gd"
## Two and three taps in the same instant, on every minigame: a second finger, or a double tap before the board is drawn
## again, must not break it. Buttons are taken from what is on the screen and pressed without a frame in between.
##   godot --headless --fixed-fps 60 --path . res://tests/playtest/twice.tscn

func _ready() -> void:
	OS.add_logger(ears)
	set_process(false)
	G.testing = true
	M = load("res://main.tscn").instantiate()
	add_child(M)
	M.set_meta("look", true)
	G.reset()
	Content.read()
	Puzzle.read()
	rng.seed = 4
	var bad := {}
	var taps := 0
	var solved := 0
	for id: String in Puzzle.all:
		for go in 3:
			var z := Puzzle.new()
			add_child(z)
			z.start(id, [])
			await get_tree().process_frame
			await get_tree().process_frame
			for i in 40:
				if z.over > 0: solved += 1
				if z.over > 0 or not is_instance_valid(z): break
				var hs: Array = z.hits.filter(func(h): return h[1].is_valid() and not str(h[1].get_method()) in ["leave", "back"])
				if hs.is_empty(): 
					await get_tree().process_frame
					continue
				var h: Array = hs[rng.randi() % hs.size()]
				for k in rng.randi_range(2, 3):
					z.tap(h[0].get_center())
					taps += 1
					if rng.randf() < .5: h = hs[rng.randi() % hs.size()]
				await get_tree().process_frame
				while not ears.heard.is_empty(): bad[z.kind + ": " + ears.heard.pop_front().left(160)] = id
			z.queue_free()
			await get_tree().process_frame
	for b in bad: print("FAIL %s (%s)" % [b, bad[b]])
	print("TWICE TEST %s, %d taps on %d minigames, solved by accident %d times" % ["ok" if bad.is_empty() else "%d problems" % bad.size(), taps, Puzzle.all.size(), solved])
	get_tree().quit(1 if not bad.is_empty() else 0)
