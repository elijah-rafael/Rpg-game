extends Node
# Checks that every move does what its button promises, that a tap anywhere counts, and that floating text never overlaps.
# xvfb-run godot --path . --resolution 720x1280 res://tests/combat.tscn -- OUT_DIR [defence]
var M
var b: Battle
var out := ""
var fails := 0
var how := 0              # 0 miss everything, 1 good presses, 2 perfect presses
var clash := 0
var shots := {}

func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
	print("ok   " if ok else "FAIL ", what)

func snap(n: String) -> void:
	if out == "" or shots.has(n):
		return
	shots[n] = true
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + "/combat_" + n + ".png")

func touch(p: Vector2, on: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = 0
	e.pressed = on
	e.position = get_viewport().get_screen_transform() * p
	Input.parse_input_event(e)

func _process(_dt: float) -> void:
	if b == null or not is_instance_valid(b):
		return
	if b.act.get("k", "") == "guess" and b.act.stop < 0 and how > 0 and b.beat > b.act.b0 + .5:
		if b.needle() > (.995 if how == 2 else .69) and (how == 2 or b.needle() < .74):
			b.act.stop = 1.0 if how == 2 else .7
	for c in b.cues:
		if c.res == "" and not c.feint and how > 0 and c.from < 0 and b.clock >= b.secs(c.b) + G.settings.offset + (.0 if how == 2 else .10):
			b.press()
	for i in b.pops.size():
		for j in i:
			var p: Dictionary = b.pops[i]
			var q: Dictionary = b.pops[j]
			if p.t > .15 and q.t > .15 and absf(p.p.x - q.p.x) < (p.w + q.w) / 2 - 1 and p.y > q.y - q.h + 6 and p.y - p.h + 6 < q.y:
				clash += 1

func begin(lv: int, enc := "dev2") -> void:
	if b and is_instance_valid(b):
		b.over = true
		b.queue_free()
		await get_tree().process_frame
	for p in G.party:
		M.level_to(p, lv)
		G.party[p].nice = -100
	G.heal_all()
	b = Battle.new()
	M._layer(7).add_child(b)
	b.start(enc, "", 1 if enc == "dev2" else 0)
	for f in b.foes:
		f.hp = 99999
		f.mhp = 99999
		f.d.pow = 1
		f.d.modes = []
		f.st = ""
		f.open = 0
	b.stats.miss = 0

func until_menu(who := "") -> void:
	while b.menu != "cmd" or (who != "" and b.actor != who):
		if b.menu == "cmd":
			var f: Dictionary = b.alive_foes()[0]
			b.choose("PING" if b.actor == "trace" else "PROMPT")
			await get_tree().process_frame
			await get_tree().process_frame
			if b.menu == "target": b.choose(f)
			await get_tree().create_timer(.3).timeout
		await get_tree().process_frame

func _ready() -> void:
	G.testing = true
	G.settings.merge({"cues": true, "offset": .03, "assist": false}, true)   # whatever was last played with
	Engine.time_scale = 1.0
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() else ""
	M = load("res://main.tscn").instantiate()
	add_child(M)
	await get_tree().process_frame
	M.fader.color.a = 0
	M.screens.visible = false
	G.stage = 12
	G.has_temp = true
	G.flags["tut_duo"] = true
	# every move at two levels, then every move against everything an enemy can be doing
	for run in ([[2, ""], [9, ""], [9, "shield"], [9, "run"], [9, "crypt"], [9, "charge"], [9, "open"]] if a.size() < 2 else []):
		var lv: int = run[0]
		for id in ["PING", "BREAK", "PROMPT", "GUESS", "pipe", "race", "fork", "kill", "patch"]:
			if id == "patch" and run[1] != "":
				continue
			for q in 3:
				await begin(lv)
				how = q
				await until_menu("temp" if id in ["PROMPT", "GUESS"] else "trace")
				var f: Dictionary = b.foes[0]
				b.mult = 1.3 if q == 1 else 1.0
				f.st = run[1] if run[1] != "open" else ""
				f.open = 1 if run[1] == "open" else 0
				var want: Array = b.forecast(id, f) if not b.forecast(id, f).is_empty() else [0, 0, 0]
				var hp: int = f.hp
				for p in G.party:
					G.party[p].cyc = 99
				if id == "patch":
					for p in G.party:
						G.party[p].mhp = 999
						G.party[p].hp = 1
					want = [0, 0, 0]
					for i in 3:
						var sc: float = [0.0, .7, 1.0][i]
						want[i] = 4 * b.heal_amount("trace", sc, false) + b.heal_amount("trace", sc, true)
				if id == id.to_upper():
					b.choose(id)
				else:
					b.choose("pipes")
					while b.menu != "pipes": await get_tree().process_frame
					b.choose(b.pipes().filter(func(x): return x[0] == id)[0])
				while b.menu != "": await get_tree().process_frame
				if q == 2 and lv == 9:
					await get_tree().create_timer(2.0).timeout
					await snap(id + run[1])
				while b.actor != "": await get_tree().process_frame
				var got: int = (G.party.trace.hp - 1) if id == "patch" else hp - f.hp
				check(absf(got - want[q]) <= want[q] * .075 + 4, "lv %d %s %s %s: promised %d, did %d" % [lv, id, run[1], ["missed", "good", "perfect"][q], want[q], got])
				if run[1] != "" and run[1] != "open":
					var gone: bool = f.st == ""
					check(gone == Battle.answers(id, run[1], q) , "   and the state %s" % ("ends" if gone else "holds"))
	# the turn order is a promise: everybody is in it, and they act in that order
	await begin(9, "subagents")
	how = 1
	for f in b.foes:
		f.d.modes = []
	var said := []
	var did := 0
	var wrong := 0
	while did < 15:
		while b.menu != "cmd" and b.atk.is_empty(): await get_tree().process_frame
		var who = b.actor if b.menu == "cmd" else b.atk.f
		if not is_same(b.order[0], who) and not (who is String and b.order[0] is String and who == b.order[0]) or b.order.size() != 5:
			wrong += 1
		if said.size() == 5:
			var next = said[0]
			if typeof(next) != typeof(who) or (next != who if who is String else not is_same(next, who)):
				wrong += 1
		said = b.order.slice(1) + [who]
		did += 1
		if who is String:
			var f: Dictionary = b.alive_foes()[0]
			b.choose("PING" if who == "trace" else "PROMPT")
			while b.menu == "cmd": await get_tree().process_frame
			if b.menu == "target": b.choose(f)
			while b.actor != "": await get_tree().process_frame
		else:
			while not b.atk.is_empty(): await get_tree().process_frame
	check(wrong == 0, "15 turns went exactly as the turn order showed, with all five always in it")
	# defence, for the words and the overlaps
	for q in 3:
		await begin(9, "steward")
		b.foes[0].d.pow = 9
		how = q
		await until_menu()
		b.choose("PING")
		await get_tree().create_timer(.4).timeout
		while b.fx.is_empty():
			if b.menu == "cmd":
				b.choose("PING" if b.actor == "trace" else "PROMPT")
				await get_tree().create_timer(.2).timeout
			await get_tree().process_frame
		await get_tree().create_timer(.2).timeout
		await snap("defend%d" % q)
		while not b.atk.is_empty(): await get_tree().process_frame
	check(clash == 0, "floating text never overlaps (%d frames did)" % clash)
	# a tap anywhere counts, and one tap is enough for both
	for corner in [Vector2(30, 60), Vector2(690, 700)]:
		await begin(9)
		how = 0
		await until_menu("trace")
		b.choose("pipes")
		while b.menu != "pipes": await get_tree().process_frame
		b.choose(b.pipes().filter(func(x): return x[0] == "race")[0])
		while b.cues.size() < 2: await get_tree().process_frame
		var c: Dictionary = b.cues[0]
		var c2: Dictionary = b.cues[1]
		while b.clock < b.secs(c.b): await get_tree().process_frame
		touch(corner, true)
		await get_tree().process_frame
		await get_tree().process_frame
		touch(corner, false)
		check(c.res in ["good", "perfect"] and c2.res == c.res, "one tap at %s counts for both of them" % corner)
		await snap("tap")
	# too early, then nothing at all
	await begin(3)
	await until_menu("trace")
	b.choose("PING")
	while b.cues.is_empty(): await get_tree().process_frame
	var d: Dictionary = b.cues[0]
	while b.clock < b.secs(d.b) - .2: await get_tree().process_frame
	touch(Vector2(360, 900), true)
	await get_tree().process_frame
	await get_tree().process_frame
	touch(Vector2(360, 900), false)
	check(d.res == "miss" and b.verdict.get("w", "") == "TOO EARLY", "an early tap says so")
	await snap("early")
	# practice: every drill, at every speed, and nothing is used up
	b.over = true
	b.queue_free()
	b = null
	how = 2
	for duo in [false, true]:
		G.reset()
		G.stage = 12 if duo else 2
		G.has_temp = duo
		M._swap("city", Vector2(2440, 2150))
		G.party.trace.hp = 7
		G.party.trace.cyc = 3
		var was := JSON.stringify([G.party, G.items, G.tokens, G.flags, G.beaten])
		M.open_menu()
		await get_tree().process_frame
		M.practice()
		while M.btl == null or M.btl.menu != "practice": await get_tree().process_frame
		b = M.btl
		await get_tree().create_timer(.4).timeout
		await snap("practice%d" % int(duo))
		var ids: Array = b.drills()
		var clean := 0
		for p in [0, 1, 2]:
			b.choose(p)
			await get_tree().process_frame
			await get_tree().process_frame
			for id in ids:
				b.choose(id)
				await get_tree().process_frame
				await get_tree().process_frame
				if b.menu == "coach":
					await get_tree().create_timer(.3).timeout
					await snap("coach_" + id)
					b.choose("ok")
				while b.menu != "practice":
					if b.frozen:
						await snap("frozen_" + id)
					await get_tree().process_frame
				if b.note.begins_with("Clean"):
					clean += 1
				else:
					print("     slipped on ", id, " at pace ", p, " ", b.stats)
		check(clean == ids.size() * 3, "practice %s: %d of %d drills clean with perfect taps" % ["with TEMP" if duo else "alone", clean, ids.size() * 3])
		b.choose("done")
		while M.btl != null or M.moving: await get_tree().process_frame
		check(JSON.stringify([G.party, G.items, G.tokens, G.flags, G.beaten]) == was and M.menu != null and M.menu.visible, "practice leaves everything as it was, and goes back to settings")
		M.menu.close()
		await get_tree().process_frame
		await get_tree().process_frame
	print("COMBAT TEST ", "ok" if fails == 0 else "%d problems" % fails)
	get_tree().quit(fails)
