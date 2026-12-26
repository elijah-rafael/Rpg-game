extends Node
# Talks to everybody who isn't part of a case, three times over, picking answers at random: every line has to play
# through to its end. Conversations that lead to a fight, a shop or the next step of the story are left to the bot.
# godot --headless --path . res://tests/talk.tscn
const SKIP := ["battle", "shop", "warp", "ending", "next", "street", "title", "fade", "part", "join", "alone", "upgrade"]

func _skips(b: Array) -> bool:
	for x in b:
		if x[0] == "cmd" and (x[1] in SKIP or x[1] == "run" and _skips(Content.tree(x[2][1]))):
			return true
		if x[0] in ["if", "ask", "clue"]:
			for a in x[1] if x[0] == "if" else x[2]:
				if _skips(a[-1] if x[0] == "if" else a[3]):
					return true
	return false

func _ready() -> void:
	G.testing = true
	var M = load("res://main.tscn").instantiate()
	add_child(M)
	G.reset()
	G.step = 30
	G.has_temp = true
	G.tokens = 500
	M._swap("city", City.stop("4"))
	seed(7)
	var said := 0
	var talks := 0
	for e in Content.ents:
		if not e.t in ["npc", "obj"] or e.s == "" or not Content.blocks.has(e.s) or _skips(Content.tree(e.s)):
			continue
		for again in 3:
			talks += 1
			var over := [false]
			M.dlg.finished.connect(func(): over[0] = true, CONNECT_ONE_SHOT)
			M.dlg.run(e.s)
			var n := 0
			while not over[0]:
				n += 1
				if n > 400:
					print("BAD ", e.id, " never ends")
					get_tree().quit(1)
					return
				if M.dlg.mode == "say":
					said += 1
					M.dlg.mode = ""
					M.dlg.advanced.emit()
				elif M.dlg.mode == "pick":
					M.dlg.pick(randi() % M.dlg.choices.size())
				else:
					await get_tree().process_frame
	print("TALK TEST ok: %d conversations, %d lines" % [talks, said])
	get_tree().quit()
